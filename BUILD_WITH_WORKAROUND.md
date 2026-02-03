# Building APK with Gradle Lock Workaround

If you're getting "Unable to delete directory" errors, follow these steps:

## Quick Fix (Try This First)

### Method 1: Close Everything and Restart

1. **Close ALL applications:**
   - Android Studio
   - VS Code / Cursor
   - All terminal windows
   - Any running Flutter/Dart processes

2. **Stop OneDrive Sync (Temporarily):**
   - Right-click OneDrive icon in system tray
   - Click "Pause syncing" → "2 hours"
   - This prevents OneDrive from locking Flutter SDK files

3. **Run the fix script:**
   ```powershell
   cd D:\FinTech\jewel_finance_app
   .\fix_gradle_lock.ps1
   ```

4. **Build the APK:**
   ```powershell
   .\build_release.ps1
   ```

### Method 2: Exclude Flutter from OneDrive (Permanent Fix)

The Flutter SDK is in OneDrive (`C:\Users\kisho\OneDrive\Documents\flutter`), which causes file locks.

**Solution:** Exclude Flutter from OneDrive sync:

1. Right-click OneDrive icon → Settings
2. Go to "Account" tab → "Choose folders"
3. Uncheck the "Documents" folder (or specifically exclude the `flutter` folder)
4. Restart your computer
5. Try building again

### Method 3: Move Flutter SDK (Best Long-term Solution)

1. Move Flutter SDK outside OneDrive:
   ```powershell
   # Create new location
   New-Item -ItemType Directory -Path "C:\flutter" -Force
   
   # Move Flutter (if you have admin access)
   # Or reinstall Flutter to C:\flutter
   ```

2. Update PATH environment variable to point to new location

3. Restart terminal and try building

## Manual Build (If Scripts Don't Work)

```powershell
cd D:\FinTech\jewel_finance_app

# Stop processes
Get-Process | Where-Object {$_.ProcessName -like "*java*" -or $_.ProcessName -like "*gradle*"} | Stop-Process -Force

# Wait
Start-Sleep -Seconds 5

# Clean and build
flutter clean
flutter pub get

# Build with credentials
$SUPABASE_URL = "https://your-project.supabase.co"
$SUPABASE_ANON_KEY = "your-anon-key-here"

flutter build apk --release --dart-define=SUPABASE_URL="$SUPABASE_URL" --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY"
```

## If Nothing Works

1. **Restart your computer** (this releases all file locks)
2. **Don't open Android Studio or VS Code**
3. **Open a fresh CMD window** (not PowerShell)
4. **Run:**
   ```cmd
   cd D:\FinTech\jewel_finance_app
   fix_and_build.bat
   ```

## Why This Happens

- OneDrive syncs files in real-time
- Gradle tries to delete/rebuild files
- OneDrive locks the files during sync
- Result: Build fails

**Best Solution:** Exclude Flutter SDK from OneDrive or move it outside OneDrive.



















