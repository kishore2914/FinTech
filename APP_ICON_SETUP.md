# App Icon Setup Guide

This guide explains how to replace the default Flutter logo with the FinTech logo for the app icon and splash screen.

## Steps to Replace App Icons

### 1. Prepare the Logo Image

You need to create the FinTech logo image file and save it as:
- `assets/images/fintech_logo.png` (for splash screen)
- The logo should be a PNG file with transparent background (if needed)
- Recommended size: 512x512 pixels or higher for best quality

### 2. Generate App Icons

You need to create app icons in multiple sizes for Android:

#### Android App Icons (ic_launcher.png)

Replace the following files with your FinTech logo in the appropriate sizes:

- `android/app/src/main/res/mipmap-mdpi/ic_launcher.png` (48x48 px)
- `android/app/src/main/res/mipmap-hdpi/ic_launcher.png` (72x72 px)
- `android/app/src/main/res/mipmap-xhdpi/ic_launcher.png` (96x96 px)
- `android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png` (144x144 px)
- `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png` (192x192 px)

**Quick Method:**
1. Use an online tool like [App Icon Generator](https://www.appicon.co/) or [Icon Kitchen](https://icon.kitchen/)
2. Upload your FinTech logo (512x512 or larger)
3. Generate all Android icon sizes
4. Replace the ic_launcher.png files in each mipmap folder

### 3. iOS App Icons (if building for iOS)

For iOS, you need to replace icons in:
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/`

You can use the same online tools to generate iOS icons.

### 4. Web Icons (if building for web)

Replace icons in:
- `web/icons/Icon-192.png` (192x192 px)
- `web/icons/Icon-512.png` (512x512 px)
- `web/icons/Icon-maskable-192.png` (192x192 px)
- `web/icons/Icon-maskable-512.png` (512x512 px)

### 5. Add Logo to Assets

1. Save your FinTech logo as `assets/images/fintech_logo.png`
2. The `pubspec.yaml` already includes `assets/images/` in the assets section
3. Run `flutter pub get` to ensure assets are recognized

### 6. Build the App

After replacing all icons:

```bash
# Clean previous builds
flutter clean

# Get dependencies
flutter pub get

# Build APK
flutter build apk --release
```

## Verification

After building:
1. Install the APK on a device
2. Check that the app icon shows the FinTech logo (not Flutter logo)
3. Check that the splash screen shows the FinTech logo

## Notes

- The splash screen code will automatically use the logo from `assets/images/fintech_logo.png`
- If the logo file is not found, it will show a fallback diamond icon with "FINTECH" text
- The Android launch_background.xml is configured to use the app icon (ic_launcher) as the splash screen image
- Make sure all icon files are properly named and in the correct folders

## Troubleshooting

If the logo doesn't appear:
1. Verify the file path: `assets/images/fintech_logo.png`
2. Run `flutter clean` and rebuild
3. Check that `pubspec.yaml` includes `assets/images/` in the assets section
4. For Android icons, ensure files are named exactly `ic_launcher.png`
5. For Android, you may need to delete the `build` folder and rebuild









