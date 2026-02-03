# PowerShell script to build APK with Flutter
# This script handles Flutter PATH issues and OneDrive file locks

Write-Host "=== Flutter APK Build Script ===" -ForegroundColor Cyan

# Step 1: Find Flutter installation
$flutterPaths = @(
    "D:\flutter\bin",
    "D:\Desktop\flutter\bin",
    "C:\Users\kisho\OneDrive\Documents\flutter\bin",
    "C:\flutter\bin",
    "C:\src\flutter\bin",
    "$env:LOCALAPPDATA\flutter\bin",
    "$env:USERPROFILE\flutter\bin",
    "$env:ProgramFiles\flutter\bin"
)

$flutterFound = $false
$flutterBinPath = ""

foreach ($path in $flutterPaths) {
    if (Test-Path "$path\flutter.bat") {
        $flutterBinPath = $path
        $flutterFound = $true
        Write-Host "Found Flutter at: $path" -ForegroundColor Green
        break
    }
}

if (-not $flutterFound) {
    Write-Host "Flutter not found. Please install Flutter SDK or add it to PATH" -ForegroundColor Red
    exit 1
}

# Step 2: Add Flutter to PATH for this session
$env:Path = "$flutterBinPath;$env:Path"
Write-Host "Added Flutter to PATH" -ForegroundColor Green

# Step 3: Verify Flutter works
Write-Host ""
Write-Host "Checking Flutter installation..." -ForegroundColor Cyan
& flutter --version
if ($LASTEXITCODE -ne 0) {
    Write-Host "Flutter command failed" -ForegroundColor Red
    exit 1
}

# Step 4: Kill any Java/Gradle processes that might lock files
Write-Host ""
Write-Host "Killing Java/Gradle processes..." -ForegroundColor Cyan
Get-Process | Where-Object {$_.ProcessName -match "java|gradle"} | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

# Step 5: Navigate to project directory
$projectPath = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $projectPath
Write-Host ""
Write-Host "Project directory: $projectPath" -ForegroundColor Cyan

# Step 6: Clean build
Write-Host ""
Write-Host "Cleaning Flutter build..." -ForegroundColor Cyan
& flutter clean
if ($LASTEXITCODE -ne 0) {
    Write-Host "Flutter clean had issues, but continuing..." -ForegroundColor Yellow
}

# Step 7: Get dependencies
Write-Host ""
Write-Host "Getting Flutter dependencies..." -ForegroundColor Cyan
& flutter pub get
if ($LASTEXITCODE -ne 0) {
    Write-Host "Failed to get dependencies" -ForegroundColor Red
    exit 1
}

# Step 8: Build APK
Write-Host ""
Write-Host "Building APK (this may take a while)..." -ForegroundColor Cyan
Write-Host "If you see file lock errors, pause OneDrive sync and try again" -ForegroundColor Yellow
& flutter build apk --release

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "Build successful!" -ForegroundColor Green
    Write-Host "APK location: $projectPath\build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Cyan
} else {
    Write-Host ""
    Write-Host "Build failed!" -ForegroundColor Red
    Write-Host ""
    Write-Host "Troubleshooting:" -ForegroundColor Yellow
    Write-Host "1. Pause OneDrive sync (right-click OneDrive icon -> Pause syncing)" -ForegroundColor White
    Write-Host "2. Close all IDEs and editors" -ForegroundColor White
    Write-Host "3. Restart your computer if files are still locked" -ForegroundColor White
    Write-Host "4. See FIX_BUILD_ERROR.md for more solutions" -ForegroundColor White
    exit 1
}
