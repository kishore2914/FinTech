# Script to fix Visual Studio path issue for Flutter Windows builds
# This cleans the CMake cache and configures the correct Visual Studio path

Write-Host "=== Fixing Visual Studio Path for Flutter Windows Builds ===" -ForegroundColor Cyan
Write-Host ""

# Find Visual Studio installation
$vsPaths = @(
    "D:\Program Files\Microsoft Visual Studio\2022\Community",
    "D:\Program Files\Microsoft Visual Studio\2022\Professional",
    "C:\Program Files\Microsoft Visual Studio\2022\Community",
    "C:\Program Files\Microsoft Visual Studio\2022\Professional"
)

$vsPath = $null
foreach ($path in $vsPaths) {
    if (Test-Path $path) {
        $vsPath = $path
        Write-Host "Found Visual Studio at: $vsPath" -ForegroundColor Green
        break
    }
}

if (-not $vsPath) {
    Write-Host "Error: Could not find Visual Studio 2022 installation." -ForegroundColor Red
    Write-Host "Please ensure Visual Studio 2022 is installed with C++ development tools." -ForegroundColor Red
    exit 1
}

# Set environment variable for CMake
$env:CMAKE_GENERATOR_INSTANCE = $vsPath
Write-Host "Set CMAKE_GENERATOR_INSTANCE to: $vsPath" -ForegroundColor Green

# Clean Flutter build cache to force CMake to re-detect Visual Studio
Write-Host ""
Write-Host "Cleaning Flutter build cache..." -ForegroundColor Cyan
if (Test-Path "build\windows") {
    Remove-Item -Path "build\windows" -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Removed build\windows directory" -ForegroundColor Green
}

# Also clean CMake cache if it exists
if (Test-Path "build\windows\.cmake") {
    Remove-Item -Path "build\windows\.cmake" -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Removed CMake cache" -ForegroundColor Green
}

Write-Host ""
Write-Host "Fix complete! You can now run:" -ForegroundColor Green
Write-Host "  .\run_windows.ps1" -ForegroundColor Yellow
Write-Host "  or" -ForegroundColor Yellow
Write-Host "  flutter run -d windows" -ForegroundColor Yellow
Write-Host ""
Write-Host "Note: The CMAKE_GENERATOR_INSTANCE environment variable is set for this session." -ForegroundColor Cyan
Write-Host "If you open a new terminal, run this script again or set the variable manually." -ForegroundColor Cyan

