# Build Release APK with Supabase Configuration
# IMPORTANT: Replace the credentials below with your actual Supabase project credentials

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Building Release APK with Supabase" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "BEFORE BUILDING:" -ForegroundColor Yellow
Write-Host "1. Make sure you've run RUN_ALL_SETUP_SCRIPTS.sql in Supabase SQL Editor" -ForegroundColor Yellow
Write-Host "2. Update SUPABASE_URL and SUPABASE_ANON_KEY below with your credentials" -ForegroundColor Yellow
Write-Host "3. Get credentials from: Supabase Dashboard > Settings > API" -ForegroundColor Yellow
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# ========================================
# UPDATE THESE WITH YOUR SUPABASE CREDENTIALS
# ========================================
$SUPABASE_URL = "https://jkwsfjnlmcwusiycvglt.supabase.co"
$SUPABASE_ANON_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imprd3Nmam5sbWN3dXNpeWN2Z2x0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTY2MzcyMjYsImV4cCI6MjA3MjIxMzIyNn0.OLAzr9q0z-tvHl1jgPo5MYC6UFaPg2CtNE1iiui8X0M"

Write-Host "Current configuration:"
Write-Host "URL: $SUPABASE_URL"
Write-Host "Key: $($SUPABASE_ANON_KEY.Substring(0, [Math]::Min(50, $SUPABASE_ANON_KEY.Length)))..."
Write-Host ""
Read-Host "Press Enter to continue with build, or Ctrl+C to cancel and update credentials"

Write-Host ""
Write-Host "Cleaning build..." -ForegroundColor Green
flutter clean

Write-Host ""
Write-Host "Getting dependencies..." -ForegroundColor Green
flutter pub get

Write-Host ""
Write-Host "Building release APK..." -ForegroundColor Green
flutter build apk --release --dart-define=SUPABASE_URL="$SUPABASE_URL" --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY"

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "Build successful!" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "APK location: build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Cyan
    Write-Host ""
} else {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "Build failed!" -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "Check the error messages above." -ForegroundColor Yellow
    Write-Host ""
}

Read-Host "Press Enter to exit"

