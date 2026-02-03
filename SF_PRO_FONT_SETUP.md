# SF Pro Font Setup Instructions

## ✅ Code Changes Applied

The code has been updated to use **SF Pro Display** font for the "Select EMI Plan" heading in:
- `product_detail_screen.dart`
- `cart_screen.dart`

The `pubspec.yaml` has been configured with SF Pro font families.

## 📥 Download and Add Font Files

### Step 1: Download SF Pro Font

1. Visit: https://developer.apple.com/fonts/
2. Download the SF Pro font package
3. Unzip the downloaded file

### Step 2: Create Font Folders

Create these folders in your project:
```
assets/fonts/SFProDisplay/
assets/fonts/SFProText/
```

### Step 3: Add Font Files

Copy the following font files to the respective folders:

**To `assets/fonts/SFProDisplay/`:**
- `SF-Pro-Display-Regular.otf`
- `SF-Pro-Display-Medium.otf`
- `SF-Pro-Display-Semibold.otf`
- `SF-Pro-Display-Bold.otf`

**To `assets/fonts/SFProText/`:**
- `SF-Pro-Text-Regular.otf`
- `SF-Pro-Text-Medium.otf`
- `SF-Pro-Text-Semibold.otf`
- `SF-Pro-Text-Bold.otf`

### Step 4: Run Flutter

After adding the font files, run:
```bash
flutter pub get
flutter clean
flutter run
```

## ✅ Verification

The "Select EMI Plan" heading will now use SF Pro Display font. If the font files are not found, Flutter will fall back to the system default font, so the app will still work without errors.

## 📝 Notes

- The font change only affects the "Select EMI Plan" heading
- All other functionality remains unchanged
- If SF Pro fonts are not available, the app will use the system default font (no errors)

