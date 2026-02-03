@echo off
REM Fix Gradle lock issues and build APK

echo ========================================
echo Fixing Gradle Lock Issues
echo ========================================
echo.

echo Stopping Gradle daemons...
call gradle --stop 2>nul

echo.
echo Stopping Java/Gradle processes...
taskkill /F /IM java.exe 2>nul
taskkill /F /IM gradle.exe 2>nul

echo.
echo Waiting 3 seconds for processes to close...
timeout /t 3 /nobreak >nul

echo.
echo Cleaning Flutter build...
call flutter clean

echo.
echo Getting dependencies...
call flutter pub get

echo.
echo ========================================
echo Building Release APK
echo ========================================
echo.

REM Set your Supabase credentials here
set SUPABASE_URL=https://jkwsfjnlmcwusiycvglt.supabase.co
set SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imprd3Nmam5sbWN3dXNpeWN2Z2x0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTY2MzcyMjYsImV4cCI6MjA3MjIxMzIyNn0.OLAzr9q0z-tvHl1jgPo5MYC6UFaPg2CtNE1iiui8X0M

echo Building with Supabase credentials...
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
    echo If you still see file lock errors:
    echo 1. Close Android Studio / VS Code / any IDE
    echo 2. Close all terminal windows
    echo 3. Restart your computer
    echo 4. Run this script again
    echo.
)

pause



















