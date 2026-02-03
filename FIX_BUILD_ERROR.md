# Fix APK Build Error - File Lock Issue

## Problem
The build is failing because files in the Flutter SDK directory are locked. This happens because:
- Flutter SDK is in OneDrive (`C:\Users\kisho\OneDrive\Documents\flutter\`)
- OneDrive sync can lock files during build
- Gradle cannot delete build directories

## Solution 1: Pause OneDrive Sync (Quick Fix)

1. **Right-click the OneDrive icon** in your system tray (bottom-right)
2. Click **"Pause syncing"** → Select **"2 hours"**
3. **Close all IDEs** (VS Code, Android Studio, etc.)
4. **Kill any Java processes:**
   ```powershell
   Get-Process | Where-Object {$_.ProcessName -match "java|gradle"} | Stop-Process -Force
   ```
5. **Manually delete the locked directory:**
   - Open File Explorer
   - Navigate to: `C:\Users\kisho\OneDrive\Documents\flutter\packages\flutter_tools\gradle\build\`
   - Delete the entire `build` folder (if it exists)
   - If it says "file in use", restart your computer
6. **Build the APK:**
   ```powershell
   cd D:\FinTech\jewel_finance_app
   flutter clean
   flutter pub get
   flutter build apk --release
   ```
7. **Resume OneDrive sync** after build completes

## Solution 2: Move Flutter SDK Out of OneDrive (Recommended)

This prevents the issue from happening again:

1. **Create a new location** for Flutter SDK (outside OneDrive):
   - Example: `C:\src\flutter` or `C:\flutter`

2. **Move Flutter SDK:**
   - Copy `C:\Users\kisho\OneDrive\Documents\flutter` to `C:\src\flutter`
   - **DO NOT** delete the original until you verify the new location works

3. **Update your PATH:**
   - Open System Properties → Environment Variables
   - Edit the `Path` variable
   - Remove: `C:\Users\kisho\OneDrive\Documents\flutter\bin`
   - Add: `C:\src\flutter\bin`
   - Click OK

4. **Restart your terminal/IDE** and verify:
   ```powershell
   flutter --version
   ```

5. **Update Flutter SDK path in your IDE** (if needed)

6. **Build APK:**
   ```powershell
   cd D:\FinTech\jewel_finance_app
   flutter clean
   flutter pub get
   flutter build apk --release
   ```

## Solution 3: Exclude Flutter SDK from OneDrive Sync

1. **Right-click OneDrive icon** → Settings
2. Go to **"Sync and backup"** → **"Advanced settings"**
3. Click **"Choose folders"** to sync
4. **Uncheck** the `flutter` folder under `Documents`
5. This will stop OneDrive from syncing Flutter SDK

## Solution 4: Use WSL or Different Build Method

If the above don't work, try building in WSL (Windows Subsystem for Linux) or use Android Studio's build feature instead of command line.

## Quick Command Reference

```powershell
# Kill Java/Gradle processes
Get-Process | Where-Object {$_.ProcessName -match "java|gradle"} | Stop-Process -Force

# Clean Flutter build
flutter clean

# Get dependencies
flutter pub get

# Build APK
flutter build apk --release

# Build App Bundle (for Play Store)
flutter build appbundle --release
```

## After Fixing

Once the build succeeds, your APK will be located at:
```
jewel_finance_app\build\app\outputs\flutter-apk\app-release.apk
```














