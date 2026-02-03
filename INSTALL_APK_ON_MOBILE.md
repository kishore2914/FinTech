# How to Install APK on Mobile Device

This guide will help you build and install the APK on your Android mobile device.

## 📱 Method 1: Build and Install APK (Recommended)

### Step 1: Build the APK

1. **Open terminal/command prompt** in your project directory:
   ```bash
   cd jewel_finance_app
   ```

2. **Build the APK:**
   ```bash
   flutter build apk
   ```
   
   Or for a release build (optimized):
   ```bash
   flutter build apk --release
   ```

3. **Wait for the build to complete**. The APK will be located at:
   ```
   jewel_finance_app/build/app/outputs/flutter-apk/app-release.apk
   ```

### Step 2: Transfer APK to Mobile

**Option A: Using USB Cable (Recommended)**
1. Connect your Android phone to your computer via USB
2. Enable **USB File Transfer** on your phone (you'll see a notification)
3. Copy the APK file from:
   ```
   build/app/outputs/flutter-apk/app-release.apk
   ```
4. Paste it to your phone's **Downloads** folder or any accessible location

**Option B: Using Email/Cloud**
1. Upload the APK to Google Drive, Dropbox, or email it to yourself
2. Download it on your phone

**Option C: Using ADB (Advanced)**
```bash
adb install build/app/outputs/flutter-apk/app-release.apk
```

### Step 3: Install on Mobile

1. **Enable Unknown Sources:**
   - Go to **Settings** → **Security** (or **Apps** → **Special Access**)
   - Enable **"Install Unknown Apps"** or **"Unknown Sources"**
   - Select the app you'll use to install (File Manager, Chrome, etc.)

2. **Open the APK file:**
   - Use a file manager app (Files, ES File Explorer, etc.)
   - Navigate to where you saved the APK
   - Tap on `app-release.apk`

3. **Install:**
   - Tap **"Install"**
   - Wait for installation to complete
   - Tap **"Open"** to launch the app

## 📱 Method 2: Direct Install via USB (ADB)

### Prerequisites:
- Enable **Developer Options** on your phone
- Enable **USB Debugging**
- Install **ADB** (Android Debug Bridge)

### Steps:

1. **Enable Developer Options:**
   - Go to **Settings** → **About Phone**
   - Tap **"Build Number"** 7 times
   - Go back to **Settings** → **Developer Options**
   - Enable **"USB Debugging"**

2. **Connect phone via USB** and allow USB debugging when prompted

3. **Build and install:**
   ```bash
   flutter build apk --release
   adb install build/app/outputs/flutter-apk/app-release.apk
   ```

## 📱 Method 3: Build App Bundle (For Google Play)

If you want to publish to Google Play Store:

```bash
flutter build appbundle --release
```

This creates an `.aab` file for Google Play Store upload.

## 🔧 Troubleshooting

### Issue: "Install blocked" or "Unknown Sources"

**Solution:**
- Enable "Install Unknown Apps" in Settings → Security
- Or use ADB to install directly

### Issue: "App not installed" error

**Possible causes:**
1. **Existing app with different signature:**
   - Uninstall the existing app first
   - Then install the new APK

2. **Insufficient storage:**
   - Free up space on your phone

3. **Corrupted APK:**
   - Rebuild the APK: `flutter clean && flutter build apk --release`

### Issue: ADB not found

**Solution:**
- Install Android SDK Platform Tools
- Or use Android Studio (includes ADB)
- Add ADB to your system PATH

### Issue: Build fails

**Solution:**
```bash
flutter clean
flutter pub get
flutter build apk --release
```

## 📋 Quick Commands Reference

```bash
# Build APK (Debug)
flutter build apk

# Build APK (Release - Optimized)
flutter build apk --release

# Build APK (Split by ABI - Smaller size)
flutter build apk --split-per-abi

# Install via ADB
adb install build/app/outputs/flutter-apk/app-release.apk

# Install and replace existing
adb install -r build/app/outputs/flutter-apk/app-release.apk

# Uninstall app
adb uninstall com.example.jewel_finance_app
```

## 📱 Testing on Physical Device

### Option 1: USB Debugging
```bash
flutter devices  # List connected devices
flutter run      # Run on connected device
```

### Option 2: Wireless Debugging (Android 11+)
1. Connect via USB first
2. Run: `adb tcpip 5555`
3. Disconnect USB
4. Connect wirelessly: `adb connect <phone-ip>:5555`
5. Run: `flutter run`

## ✅ Verify Installation

After installation:
1. Open the app from your app drawer
2. Check the profile screen - version should display correctly
3. Test all features to ensure everything works

---

**Note:** The APK file size will be around 30-50 MB (or larger with all assets). For production, consider using `--split-per-abi` to create smaller APKs for different architectures.

**Last Updated:** 2025-01-11









