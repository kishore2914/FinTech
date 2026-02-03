# Fix Gradle Lock Issues - PowerShell Script
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Fixing Gradle Lock Issues" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Stop Gradle daemons
Write-Host "1. Stopping Gradle daemons..." -ForegroundColor Yellow
try {
    & gradle --stop 2>$null
    Write-Host "   ✓ Gradle daemons stopped" -ForegroundColor Green
} catch {
    Write-Host "   ⚠ Could not stop Gradle (may not be installed globally)" -ForegroundColor Yellow
}

# Step 2: Kill Java/Gradle processes
Write-Host ""
Write-Host "2. Stopping Java/Gradle processes..." -ForegroundColor Yellow
$processes = Get-Process | Where-Object {
    $_.ProcessName -like "*java*" -or 
    $_.ProcessName -like "*gradle*" -or
    $_.ProcessName -like "*dart*"
}
if ($processes) {
    $processes | Stop-Process -Force -ErrorAction SilentlyContinue
    Write-Host "   ✓ Stopped $($processes.Count) processes" -ForegroundColor Green
} else {
    Write-Host "   ✓ No processes to stop" -ForegroundColor Green
}

# Step 3: Wait for processes to fully close
Write-Host ""
Write-Host "3. Waiting for processes to close..." -ForegroundColor Yellow
Start-Sleep -Seconds 5

# Step 4: Navigate to project
Write-Host ""
Write-Host "4. Navigating to project directory..." -ForegroundColor Yellow
Set-Location "D:\FinTech\jewel_finance_app"
Write-Host "   ✓ Current directory: $(Get-Location)" -ForegroundColor Green

# Step 5: Clean Flutter build
Write-Host ""
Write-Host "5. Cleaning Flutter build..." -ForegroundColor Yellow
flutter clean
Write-Host "   ✓ Flutter clean completed" -ForegroundColor Green

# Step 6: Get dependencies
Write-Host ""
Write-Host "6. Getting dependencies..." -ForegroundColor Yellow
flutter pub get
Write-Host "   ✓ Dependencies fetched" -ForegroundColor Green

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "Ready to build!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "1. Close Android Studio / VS Code if open" -ForegroundColor White
Write-Host "2. Update Supabase credentials in build script" -ForegroundColor White
Write-Host "3. Run: .\build_release.ps1" -ForegroundColor White
Write-Host ""



















