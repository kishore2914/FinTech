@echo off
REM Build Release APK with Supabase Configuration
REM IMPORTANT: Replace the credentials below with your actual Supabase project credentials

echo ========================================
echo Building Release APK with Supabase
echo ========================================
echo.
echo BEFORE BUILDING:
echo 1. Make sure you've run RUN_ALL_SETUP_SCRIPTS.sql in Supabase SQL Editor
echo 2. Update SUPABASE_URL and SUPABASE_ANON_KEY below with your credentials
echo 3. Get credentials from: Supabase Dashboard ^> Settings ^> API
echo.
echo ========================================
echo.

REM ========================================
REM UPDATE THESE WITH YOUR SUPABASE CREDENTIALS
REM ========================================
set SUPABASE_URL=https://jkwsfjnlmcwusiycvglt.supabase.co
set SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imprd3Nmam5sbWN3dXNpeWN2Z2x0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTY2MzcyMjYsImV4cCI6MjA3MjIxMzIyNn0.OLAzr9q0z-tvHl1jgPo5MYC6UFaPg2CtNE1iiui8X0M

echo Current configuration:
echo URL: %SUPABASE_URL%
echo Key: %SUPABASE_ANON_KEY:~0,50%...
echo.
echo Press any key to continue with build, or Ctrl+C to cancel and update credentials...
pause

echo.
echo Cleaning build...
call flutter clean

echo.
echo Getting dependencies...
call flutter pub get

echo.
echo Building release APK...
call flutter build apk --release --dart-define=SUPABASE_URL=%SUPABASE_URL% --dart-define=SUPABASE_ANON_KEY=%SUPABASE_ANON_KEY%

if %ERRORLEVEL% EQU 0 (
    echo.
    echo ========================================
    echo Build successful!
    echo ========================================
    echo APK location: build\app\outputs\flutter-apk\app-release.apk
    echo.
) else (
    echo.
    echo ========================================
    echo Build failed!
    echo ========================================
    echo Check the error messages above.
    echo.
)

pause

