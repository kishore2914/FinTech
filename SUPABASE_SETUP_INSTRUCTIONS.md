# Supabase Setup Instructions

## Issue
The app is showing "Failed host lookup" or "Cannot connect to Supabase" errors. This means the app cannot reach your Supabase backend.

## Solution

### Step 1: Get Your Supabase Credentials

1. Go to [https://supabase.com](https://supabase.com) and sign in
2. Select your project (or create a new one)
3. Go to **Settings** → **API**
4. Copy the following:
   - **Project URL** (e.g., `https://xxxxx.supabase.co`)
   - **anon/public key** (the `anon` key under "Project API keys")

### Step 2: Update Supabase Configuration

1. Open `lib/main.dart` in your project
2. Find these lines (around line 24-25):
   ```dart
   const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://jkwsfjnlmcwusiycvglt.supabase.co');
   const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...');
   ```

3. Replace the `defaultValue` with your actual Supabase credentials:
   ```dart
   const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'YOUR_PROJECT_URL_HERE');
   const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'YOUR_ANON_KEY_HERE');
   ```

### Step 3: Verify Your Supabase Project is Active

1. In Supabase Dashboard, check if your project status is **Active**
2. If it shows "Paused", click **Resume** to activate it
3. Free tier projects may pause after inactivity

### Step 4: Check Network Connection

- Ensure your device/emulator has internet access
- Try accessing your Supabase URL in a browser to verify it's reachable

### Step 5: Run Database Setup Scripts

After connecting, run these SQL scripts in your Supabase SQL Editor:

1. `FIX_USER_PROFILES_RLS.sql` - Fixes user signup/login permissions
2. `CREATE_PASSWORD_RESETS_TABLE.sql` - Creates password reset table (optional)

### Alternative: Use Environment Variables

Instead of hardcoding credentials, you can use environment variables:

1. Create a `.env` file in the project root (don't commit this to git)
2. Add:
   ```
   SUPABASE_URL=https://your-project.supabase.co
   SUPABASE_ANON_KEY=your-anon-key-here
   ```
3. Build with:
   ```bash
   flutter build apk --dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY
   ```

## Troubleshooting

### Error: "Failed host lookup"
- **Cause**: Cannot resolve Supabase domain name
- **Fix**: Check internet connection, verify Supabase URL is correct, ensure project is active

### Error: "User not found" during login
- **Cause**: User exists in local storage but not in Supabase, or Supabase connection failed
- **Fix**: Ensure Supabase is connected, then try signing up again or migrate existing users

### Error: "Signup failed: Failed to create user"
- **Cause**: RLS policies blocking user creation
- **Fix**: Run `FIX_USER_PROFILES_RLS.sql` in Supabase SQL Editor

## Need Help?

1. Check Supabase Dashboard → Logs for detailed error messages
2. Verify your Supabase project is not paused
3. Ensure you're using the correct `anon` key (not the `service_role` key)
4. Check that your `users` table exists and has proper RLS policies



















