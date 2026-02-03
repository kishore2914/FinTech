# Building Release APK with Supabase Connection

This guide explains how to build a release APK that properly connects to Supabase for user signup and login.

## Prerequisites

1. **Get Your Supabase Credentials**
   - Go to [https://supabase.com](https://supabase.com) and sign in
   - Select your project (or create a new one)
   - Go to **Settings** → **API**
   - Copy:
     - **Project URL** (e.g., `https://xxxxx.supabase.co`)
     - **anon/public key** (the `anon` key under "Project API keys")

2. **Verify Supabase Project is Active**
   - In Supabase Dashboard, ensure your project status is **Active**
   - If paused, click **Resume** to activate it

3. **Run Database Setup Scripts**
   - Run `FIX_USER_PROFILES_RLS.sql` in Supabase SQL Editor
   - This ensures users can sign up and login properly

## Method 1: Update Default Values (Recommended for Quick Setup)

1. Open `lib/main.dart`
2. Find lines 27-28 and replace with your credentials:
   ```dart
   const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'YOUR_PROJECT_URL_HERE');
   const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'YOUR_ANON_KEY_HERE');
   ```
3. Build release APK:
   ```bash
   flutter build apk --release
   ```

## Method 2: Use Environment Variables (Recommended for Production)

This method keeps credentials out of source code.

### Windows PowerShell:
```powershell
$env:SUPABASE_URL="https://your-project.supabase.co"
$env:SUPABASE_ANON_KEY="your-anon-key-here"
flutter build apk --release --dart-define=SUPABASE_URL=$env:SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=$env:SUPABASE_ANON_KEY
```

### Windows CMD:
```cmd
set SUPABASE_URL=https://your-project.supabase.co
set SUPABASE_ANON_KEY=your-anon-key-here
flutter build apk --release --dart-define=SUPABASE_URL=%SUPABASE_URL% --dart-define=SUPABASE_ANON_KEY=%SUPABASE_ANON_KEY%
```

### Linux/Mac:
```bash
export SUPABASE_URL="https://your-project.supabase.co"
export SUPABASE_ANON_KEY="your-anon-key-here"
flutter build apk --release --dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY
```

## Method 3: Direct Build Command (One-liner)

Replace the values directly in the command:

### Windows PowerShell:
```powershell
flutter build apk --release --dart-define=SUPABASE_URL="https://your-project.supabase.co" --dart-define=SUPABASE_ANON_KEY="your-anon-key-here"
```

### Windows CMD:
```cmd
flutter build apk --release --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-anon-key-here
```

### Linux/Mac:
```bash
flutter build apk --release --dart-define=SUPABASE_URL="https://your-project.supabase.co" --dart-define=SUPABASE_ANON_KEY="your-anon-key-here"
```

## Verify the Build

After building, the APK will be at:
```
build/app/outputs/flutter-apk/app-release.apk
```

## Testing the Connection

1. Install the APK on your device
2. Try to sign up a new user
3. Try to login with an existing user
4. If you see connection errors, check:
   - Internet connection on device
   - Supabase project is active
   - Credentials are correct
   - RLS policies are set up correctly

## Troubleshooting

### Error: "Failed host lookup" or "Cannot connect to Supabase"
- **Cause**: Wrong Supabase URL or project is paused
- **Fix**: 
  1. Verify Supabase URL is correct
  2. Check Supabase Dashboard → Project is Active
  3. Test URL in browser: `https://your-project.supabase.co/rest/v1/`

### Error: "User not found" during login
- **Cause**: User doesn't exist in Supabase database
- **Fix**: 
  1. Sign up the user first
  2. Or migrate existing users to Supabase

### Error: "Signup failed: Failed to create user"
- **Cause**: RLS policies blocking user creation
- **Fix**: Run `FIX_USER_PROFILES_RLS.sql` in Supabase SQL Editor

### Build succeeds but app doesn't connect
- **Cause**: Credentials not passed correctly during build
- **Fix**: 
  1. Check build logs for Supabase initialization messages
  2. Verify credentials using Method 2 or 3 above
  3. Check `lib/main.dart` default values are correct

## Security Note

⚠️ **Important**: The `anon` key is safe to include in the app as it's designed for client-side use. However:
- Never commit your actual credentials to version control
- Use environment variables for production builds
- Consider using a secrets management service for large teams

## Next Steps

After building and testing:
1. Verify signup works - create a new user
2. Verify login works - login with existing user
3. Test all Supabase features (cart, addresses, etc.)
4. If everything works, you're ready to distribute the APK!



















