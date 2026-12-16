# ClearKarat backend setup (Windows PowerShell). Needs PHP 8.2+ and Composer on PATH.
# Run:  powershell -ExecutionPolicy Bypass -File setup.ps1
$ErrorActionPreference = "Stop"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $Here

if (-not (Test-Path (Join-Path $Here "artisan"))) {
    $Skel = Join-Path $env:TEMP ("ck_skel_" + [guid]::NewGuid().ToString("N"))
    Write-Host "==> Downloading Laravel 12 skeleton"
    composer create-project laravel/laravel $Skel "^12.0" --no-install --no-scripts --no-interaction
    if ($LASTEXITCODE -ne 0) { throw "composer create-project failed" }
    Write-Host "==> Merging (ClearKarat files win)"
    Get-ChildItem -Path $Skel -Recurse -Force -File | ForEach-Object {
        $rel = $_.FullName.Substring($Skel.Length + 1)
        $dest = Join-Path $Here $rel
        if (-not (Test-Path $dest)) {
            New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
            Copy-Item $_.FullName $dest
        }
    }
    Remove-Item -Recurse -Force $Skel
}

Write-Host "==> Installing PHP packages"
composer install --no-interaction
composer require "laravel/sanctum:^4.0" --no-interaction

if (-not (Test-Path ".env")) { Copy-Item ".env.example" ".env" }
if (-not (Select-String -Path ".env" -Pattern "^APP_KEY=base64" -Quiet)) { php artisan key:generate }
if (-not (Test-Path "database/database.sqlite")) { New-Item "database/database.sqlite" -ItemType File | Out-Null }

Write-Host "==> Creating tables and demo data"
php artisan migrate:fresh --seed --force

Write-Host "==> Running tests"
php tests/standalone/run.php
php artisan test

Write-Host ""
Write-Host "Done. Start the API with:  php artisan serve --host=0.0.0.0 --port=8000"
Write-Host "Jeweller login: 9000000001 / password   Karigar login: 9000000002 / password"
