# Extract and Add SF Pro Fonts

## ✅ Folders Created

The following folders have been created:
- `assets/fonts/SFProDisplay/`
- `assets/fonts/SFProText/`

## 📦 Extract SF-Pro.dmg File

You have `SF-Pro.dmg` in your `assets/fonts/` folder. This is a macOS disk image file.

### Option 1: Using 7-Zip (Windows)

1. Install 7-Zip if you don't have it: https://www.7-zip.org/
2. Right-click on `SF-Pro.dmg` → **7-Zip** → **Extract Here**
3. Navigate through the extracted folders to find:
   - `SF-Pro-Display/` folder
   - `SF-Pro-Text/` folder

### Option 2: Using Online DMG Extractor

1. Use an online tool like: https://www.ezyzip.com/convert-dmg-to-zip-online.html
2. Upload `SF-Pro.dmg`
3. Download the extracted ZIP
4. Extract the ZIP to find the font folders

### Option 3: Download Fresh from Apple (Recommended)

If extraction is difficult, download directly:

1. Visit: https://developer.apple.com/fonts/
2. Sign in with your Apple Developer account (free account works)
3. Download "SF Pro" font family
4. Extract the downloaded file

## 📁 Copy Font Files

After extracting, copy these files:

### To `assets/fonts/SFProDisplay/`:
- `SF-Pro-Display-Regular.otf`
- `SF-Pro-Display-Medium.otf`
- `SF-Pro-Display-Semibold.otf`
- `SF-Pro-Display-Bold.otf`

### To `assets/fonts/SFProText/`:
- `SF-Pro-Text-Regular.otf`
- `SF-Pro-Text-Medium.otf`
- `SF-Pro-Text-Semibold.otf`
- `SF-Pro-Text-Bold.otf`

## ✅ Verify Files Are in Place

After copying, your folder structure should look like:

```
assets/fonts/
├── SFProDisplay/
│   ├── SF-Pro-Display-Regular.otf
│   ├── SF-Pro-Display-Medium.otf
│   ├── SF-Pro-Display-Semibold.otf
│   └── SF-Pro-Display-Bold.otf
├── SFProText/
│   ├── SF-Pro-Text-Regular.otf
│   ├── SF-Pro-Text-Medium.otf
│   ├── SF-Pro-Text-Semibold.otf
│   └── SF-Pro-Text-Bold.otf
└── (other font files...)
```

## 🚀 Next Steps

After adding the font files:

```bash
cd jewel_finance_app
flutter pub get
flutter clean
flutter run
```

The "Select EMI Plan" heading will now use SF Pro Display font!

## ⚠️ Note

If font files are missing, the app will still work but will use the system default font (no errors will occur).

