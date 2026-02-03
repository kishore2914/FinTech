# How to Install APK on Android Device

## Method 1: Direct Transfer via USB (Recommended)

### Step 1: Enable USB Debugging on Your Android Device
1. Go to **Settings** → **About phone**
2. Tap **Build number** 7 times (you'll see "You are now a developer!")
3. Go back to **Settings** → **Developer options**
4. Enable **USB debugging**
5. Enable **Install via USB** (if available)

### Step 2: Connect Device to Computer
1. Connect your Android device to your computer using a USB cable
2. On your device, when prompted, tap **Allow USB debugging** and check **Always allow from this computer**

### Step 3: Transfer APK to Device
1. Copy the APK file from:
   ```
   D:\FinTech\jewel_finance_app\build\app\outputs\flutter-apk\app-release.apk
   ```
2. Paste it to your device's **Downloads** folder or any accessible location

### Step 4: Install on Device
1. On your Android device, open **File Manager** or **Files** app
2. Navigate to **Downloads** folder
3. Tap on `app-release.apk`
4. If prompted, allow **Install from Unknown Sources**
5. Tap **Install**
6. Wait for installation to complete
7. Tap **Open** to launch the app

---

## Method 2: Using ADB (Android Debug Bridge)

### Prerequisites
- Android SDK Platform Tools installed
- USB debugging enabled on device
- Device connected via USB

### Steps
1. **Open PowerShell/Command Prompt** on your computer
2. **Navigate to your project:**
   ```powershell
   cd D:\FinTech\jewel_finance_app
   ```

3. **Install using ADB:**
   ```powershell
   adb install build\app\outputs\flutter-apk\app-release.apk
   ```

4. If you get "device not found" error:
   ```powershell
   # Check if device is connected
   adb devices
   
   # If device shows as "unauthorized", check your device and allow USB debugging
   ```

---

## Method 3: Using Flutter Install Command

### Steps
1. **Connect your Android device** via USB with USB debugging enabled
2. **Open PowerShell** and navigate to project:
   ```powershell
   cd D:\FinTech\jewel_finance_app
   $env:Path = "D:\flutter\bin;$env:Path"
   ```

3. **Install directly:**
   ```powershell
   flutter install
   ```

   This will automatically detect your connected device and install the APK.

---

## Method 4: Transfer via Cloud/Email

### Steps
1. **Upload APK to cloud storage:**
   - Upload `app-release.apk` to Google Drive, Dropbox, or any cloud service
   - Or email it to yourself

2. **Download on Android device:**
   - Open the cloud storage app or email on your device
   - Download the APK file

3. **Install:**
   - Open **File Manager** on your device
   - Navigate to **Downloads**
   - Tap the APK file
   - Allow **Install from Unknown Sources** if prompted
   - Tap **Install**

---

## Method 5: Using Wireless ADB (No USB Cable)

### Steps
1. **Connect device and computer to same Wi-Fi network**

2. **Enable Wireless debugging:**
   - Go to **Settings** → **Developer options**
   - Enable **Wireless debugging**
   - Note the IP address and port shown

3. **Connect via ADB:**
   ```powershell
   adb connect <device-ip>:<port>
   # Example: adb connect 192.168.1.100:5555
   ```

4. **Install APK:**
   ```powershell
   cd D:\FinTech\jewel_finance_app
   adb install build\app\outputs\flutter-apk\app-release.apk
   ```

---

## Troubleshooting

### "Install blocked" or "Unknown sources" error
1. Go to **Settings** → **Security** (or **Apps** → **Special access**)
2. Enable **Install unknown apps** or **Unknown sources**
3. Select your file manager app and enable it

### "App not installed" error
- **Uninstall previous version** if app already exists
- Check if device has enough storage space
- Try restarting your device

### ADB "device not found"
- Check USB cable connection
- Enable USB debugging on device
- Try different USB port
- Install/update USB drivers for your device

### "Parse error" when installing
- APK might be corrupted - rebuild it:
  ```powershell
  cd D:\FinTech\jewel_finance_app
  $env:Path = "D:\flutter\bin;$env:Path"
  flutter clean
  flutter build apk --release
  ```

---

## Quick Command Reference

```powershell
# Navigate to project
cd D:\FinTech\jewel_finance_app

# Add Flutter to PATH
$env:Path = "D:\flutter\bin;$env:Path"

# Check connected devices
adb devices

# Install APK via ADB
adb install build\app\outputs\flutter-apk\app-release.apk

# Install via Flutter
flutter install

# Uninstall app (if needed)
adb uninstall com.example.jewel_finance_app
```

---

## After Installation

1. **Open the app** on your device
2. **Test authentication:**
   - Try signing up a new user
   - Try signing in with existing credentials
   - Verify data is saved to Supabase

3. **Test all features:**
   - Product browsing
   - EMI plan selection
   - Loan application
   - Document uploads

---

## Security Note

The APK is signed with a debug key. For production/release:
- Generate a release keystore
- Sign the APK with your release key
- This is required for Google Play Store submission














