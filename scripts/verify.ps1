[CmdletBinding()]
param([switch]$SkipRestore)

$ErrorActionPreference = 'Stop'
function Assert-NativeSuccess([string]$operation) {
    if ($LASTEXITCODE -ne 0) { throw "$operation failed with exit code $LASTEXITCODE." }
}
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$asciiWorkspace = Join-Path $env:LOCALAPPDATA 'MessengerWorkspace'
if ($repo -match '[^\x00-\x7F]') {
    if (-not (Test-Path -LiteralPath $asciiWorkspace)) {
        New-Item -ItemType Junction -Path $asciiWorkspace -Target $repo | Out-Null
    }
    $work = (Resolve-Path $asciiWorkspace).Path
} else { $work = $repo }

Push-Location $work
try {
    if (-not $SkipRestore) { dotnet restore Messenger.slnx; Assert-NativeSuccess 'dotnet restore' }
    dotnet format analyzers Messenger.slnx --verify-no-changes --no-restore --severity error
    Assert-NativeSuccess 'dotnet format analyzers'

    $shell = (Get-Process -Id $PID).Path
    & $shell -NoProfile -File (Join-Path $work 'scripts/prepare-dev.ps1')
    Assert-NativeSuccess 'Development dependencies and migrations'

    dotnet test Messenger.slnx --no-restore --verbosity minimal
    Assert-NativeSuccess 'dotnet test'
    dotnet build src/Messenger.Api/Messenger.Api.csproj -c Release --no-restore
    Assert-NativeSuccess 'API Release build'
    dotnet build src/Messenger.Maui/Messenger.Maui.csproj -f net10.0-android -c Debug --no-restore
    Assert-NativeSuccess 'Android Debug build'
    $debugManifest = Join-Path $work 'src/Messenger.Maui/obj/Debug/net10.0-android/android/AndroidManifest.xml'
    if (-not (Test-Path -LiteralPath $debugManifest)) { throw 'Merged Android Debug manifest was not produced.' }
    $debugManifestText = [IO.File]::ReadAllText($debugManifest)
    if ($debugManifestText -notmatch 'usesCleartextTraffic="true"' -or $debugManifestText -notmatch 'networkSecurityConfig="@xml/network_security_config"') {
        throw 'Android Debug transport policy does not permit the emulator host configured by network_security_config.'
    }
    dotnet build src/Messenger.Maui/Messenger.Maui.csproj -f net10.0-android -c Release --no-restore
    Assert-NativeSuccess 'Android Release build'
    $releaseManifest = Join-Path $work 'src/Messenger.Maui/obj/Release/net10.0-android/android/AndroidManifest.xml'
    if (-not (Test-Path -LiteralPath $releaseManifest)) { throw 'Merged Android Release manifest was not produced.' }
    $releaseManifestText = [IO.File]::ReadAllText($releaseManifest)
    if ($releaseManifestText -notmatch 'usesCleartextTraffic="false"' -or $releaseManifestText -match 'networkSecurityConfig') {
        throw 'Android Release transport policy permits or references development cleartext configuration.'
    }

    $adb = Get-Command adb -ErrorAction SilentlyContinue
    $adbPath = if ($adb) { $adb.Source } else { $null }
    if (-not $adbPath) {
        $localProps = Join-Path $work 'Directory.Build.local.props'
        if (Test-Path -LiteralPath $localProps) {
            $propsText = [IO.File]::ReadAllText($localProps)
            if ($propsText -match '<AndroidSdkDirectory>([^<]+)</AndroidSdkDirectory>') {
                $candidate = Join-Path $matches[1].Trim() 'platform-tools\adb.exe'
                if (Test-Path -LiteralPath $candidate) { $adbPath = $candidate }
            }
        }
    }
    $device = if ($adbPath) { (& $adbPath devices | Select-Object -Skip 1 | Where-Object { $_ -match "\tdevice$" } | Select-Object -First 1) } else { $null }
    if ($device) {
        $apk = Get-ChildItem (Join-Path $work 'src/Messenger.Maui/bin/Release/net10.0-android') -Filter '*-Signed.apk' -Recurse | Select-Object -First 1
        if (-not $apk) { throw 'Android Release APK was not produced.' }
        & $adbPath install -r $apk.FullName | Out-Host; Assert-NativeSuccess 'ADB install'
        & $adbPath shell monkey -p com.companyname.messenger.maui -c android.intent.category.LAUNCHER 1 | Out-Host; Assert-NativeSuccess 'Android launch smoke'
        Start-Sleep -Seconds 2
        $activities = & $adbPath shell dumpsys activity activities
        Assert-NativeSuccess 'Android activity inspection'
        if (-not ($activities -match 'com\.companyname\.messenger\.maui/.+MainActivity')) { throw 'Messenger MainActivity is not present after launch.' }
    } else {
        Write-Warning 'No running Android emulator/device was found; install/launch smoke remains unverified.'
    }

    $trackedOverrides = git ls-files -- '*.env.local'
    Assert-NativeSuccess 'Git index read for secret scan'
    if ($trackedOverrides) { throw '.env.local must never be tracked.' }
    $unsafeFiles = [System.Collections.Generic.List[string]]::new()
    foreach ($path in (git ls-files)) {
        $absolute = Join-Path $work $path
        if (-not (Test-Path -LiteralPath $absolute -PathType Leaf)) { continue }
        $text = [IO.File]::ReadAllText($absolute)
        if ($text -match '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----') { $unsafeFiles.Add($path); continue }
        foreach ($line in ($text -split "`r?`n")) {
            if ($line -match '^\s*Smtp__Password\s*=\s*(.+)$' -and $matches[1] -notmatch 'replace-with') { $unsafeFiles.Add($path); break }
        }
    }
    $historyText = git log -p --all -- .
    Assert-NativeSuccess 'Git history read for secret scan'
    foreach ($line in ($historyText -split "`r?`n")) {
        if ($line -match '^[+-]?\s*Smtp__Password\s*=\s*(.+)$' -and $matches[1] -notmatch 'replace-with') { $unsafeFiles.Add('git-history'); break }
        if ($line -match '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----') { $unsafeFiles.Add('git-history'); break }
    }
    foreach ($log in Get-ChildItem $work -Recurse -File -Filter '*.log' -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch '\\(bin|obj|\.git)\\' }) {
        $logText = [IO.File]::ReadAllText($log.FullName)
        if ($logText -match '-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----' -or $logText -match 'Smtp__Password\s*=\s*(?!replace-with)\S+') { $unsafeFiles.Add($log.FullName) }
    }
    if ($unsafeFiles.Count -gt 0) { throw "Potential tracked secret found in: $($unsafeFiles -join ', ')" }
    Write-Host 'Verification succeeded: formatting, migrations, tests, API/Android Debug+Release builds, Compose health, release transport policy, and secret scan.' -ForegroundColor Green
}
finally { Pop-Location }
