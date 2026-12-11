[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'dev-common.ps1')
$environmentFiles = @(Get-MessengerDevelopmentEnvironmentFiles -RepositoryRoot $repo)
$null = Import-MessengerDevelopmentEnvironment -EnvironmentFiles $environmentFiles
Push-Location $repo
try { dotnet run --project src/Messenger.Api }
finally { Pop-Location }
