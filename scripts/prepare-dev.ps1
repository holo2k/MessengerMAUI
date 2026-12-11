[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'dev-common.ps1')

Push-Location $repo
try {
    $environmentFiles = @(Get-MessengerDevelopmentEnvironmentFiles -RepositoryRoot $repo)
    $null = Import-MessengerDevelopmentEnvironment -EnvironmentFiles $environmentFiles
    $migrationProject = 'src/Messenger.Infrastructure'
    dotnet restore $migrationProject
    if ($LASTEXITCODE -ne 0) { throw "Migration project restore failed with exit code $LASTEXITCODE." }

    $composeArguments = foreach ($envPath in $environmentFiles) { '--env-file'; $envPath }
    Write-Host 'Starting PostgreSQL and MinIO...'
    docker compose @composeArguments up -d postgres minio
    if ($LASTEXITCODE -ne 0) { throw "Docker Compose failed with exit code $LASTEXITCODE." }
    Wait-MessengerComposeService -Service postgres -ComposeArguments $composeArguments
    Wait-MessengerComposeService -Service minio -ComposeArguments $composeArguments

    Write-Host 'Applying database migrations with local development settings...'
    dotnet ef database update --project $migrationProject --startup-project $migrationProject
    if ($LASTEXITCODE -ne 0) { throw "EF migration failed with exit code $LASTEXITCODE." }
    Write-Host 'Development dependencies and database are ready.' -ForegroundColor Green
}
finally { Pop-Location }
