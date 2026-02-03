# Quick Start: Build APK with Supabase

Follow these steps to build a working APK that connects to Supabase.

## Step 1: Run Database Setup (5 minutes)

1. Open your Supabase Dashboard
2. Go to **SQL Editor**
3. Copy and paste the entire contents of `RUN_ALL_SETUP_SCRIPTS.sql`
4. Click **Run**
5. Wait for "Setup Complete!" message

**This sets up:**
- ✅ User signup/login (no RLS errors)
- ✅ Cart operations (no RLS errors)
- ✅ Loan applications (no RLS errors)
- ✅ Loan documents (foreign key fixed)

## Step 2: Get Supabase Credentials (2 minutes)

1. In Supabase Dashboard, go to **Settings** → **API**
2. Copy:
   - **Project URL** (looks like: `https://xxxxx.supabase.co`)
   - **anon key** (long JWT token)

## Step 3: Update Build Script (1 minute)

1. Open `build_release.bat` (Windows CMD) or `build_release.ps1` (PowerShell)
2. Find these lines:
   ```batch
   set SUPABASE_URL=https://jkwsfjnlmcwusiycvglt.supabase.co
   set SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
   ```
3. Replace with your actual credentials
4. Save the file

## Step 4: Build APK (5-10 minutes)

**Windows CMD:**
```cmd
cd jewel_finance_app
build_release.bat
```

**PowerShell:**
```powershell
cd jewel_finance_app
.\build_release.ps1
```

**Manual Build:**
```bash
cd jewel_finance_app
flutter clean
flutter pub get
flutter build apk --release --dart-define=SUPABASE_URL="YOUR_URL" --dart-define=SUPABASE_ANON_KEY="YOUR_KEY"
```

## Step 5: Test the APK

1. Install `build/app/outputs/flutter-apk/app-release.apk` on your device
2. Test:
   - ✅ Sign up a new user → Should save to Supabase
   - ✅ Login with existing user → Should work
   - ✅ Add product to cart → Should work
   - ✅ Submit loan application → Should save to Supabase

## Troubleshooting

| Error | Solution |
|-------|----------|
| "Failed host lookup" | Check Supabase URL and project status |
| "User not found" | Run `RUN_ALL_SETUP_SCRIPTS.sql` |
| "RLS policy violation" | Run `RUN_ALL_SETUP_SCRIPTS.sql` |
| Build fails | Check Flutter/Dart version, run `flutter doctor` |

## APK Location

After successful build:
```
build/app/outputs/flutter-apk/app-release.apk
```

## That's It! 🎉

Your APK is ready. All users (new and existing) can:
- Sign up and login
- Add products to cart
- Submit loan applications
- Upload profile images
- All data saved to Supabase



















