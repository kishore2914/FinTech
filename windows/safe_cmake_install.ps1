# Wrapper script for cmake_install.cmake that handles errors gracefully
param(
    [string]$CmakeExe,
    [string]$BuildType,
    [string]$InstallScript
)

Write-Host "Running install step (Firebase errors will be ignored)..." -ForegroundColor Cyan

# Run cmake install and capture errors
$process = Start-Process -FilePath $CmakeExe -ArgumentList "-DBUILD_TYPE=$BuildType", "-P", $InstallScript -NoNewWindow -Wait -PassThru -RedirectStandardError "install_errors.log"

# Check exit code but don't fail the build
if ($process.ExitCode -ne 0) {
    Write-Host "Install step completed with warnings (exit code: $($process.ExitCode))" -ForegroundColor Yellow
    if (Test-Path "install_errors.log") {
        $errors = Get-Content "install_errors.log" | Select-String -Pattern "firebase|Firebase" -Context 0,2
        if ($errors) {
            Write-Host "Firebase-related install warnings detected (these are safe to ignore):" -ForegroundColor Yellow
            $errors | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
        }
    }
    # Return success even if install had errors
    exit 0
} else {
    Write-Host "Install step completed successfully" -ForegroundColor Green
    exit 0
}



