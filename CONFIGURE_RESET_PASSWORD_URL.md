# Configure Reset Password URL in Supabase

This guide will help you configure the reset password redirect URL in Supabase and handle it in your Flutter app.

## 📋 Step 1: Configure URL in Supabase Dashboard

1. Go to **Supabase Dashboard** → **Authentication** → **URL Configuration**

2. In the **"Redirect URLs"** section, add your app's reset password URL:

   **For Mobile App (Deep Link):**
   ```
   jewelfinance://reset-password
   ```
   or
   ```
   com.yourcompany.jewelfinance://reset-password
   ```

   **For Web App:**
   ```
   https://yourapp.com/reset-password
   ```
   or
   ```
   http://localhost:3000/reset-password
   ```

3. In the **"Site URL"** field, set your app's base URL:
   - **Mobile (IMPORTANT):** `jewelfinance://` (NOT `localhost:3000`)
   - Web: `https://yourapp.com`
   
   ⚠️ **CRITICAL:** If Site URL is set to `localhost:3000`, the email will use that URL instead of the deep link!

4. Click **"Save"**

### ⚠️ Common Issue: localhost:3000 in Email

If you see `localhost:3000` in the reset password email:

1. **Check Site URL** - It must be `jewelfinance://` (not `localhost:3000`)
2. **Verify Redirect URLs** - Must include `jewelfinance://reset-password`
3. **Request a new reset email** - Old emails will still have the old URL

See `FIX_LOCALHOST_RESET_LINK.md` for detailed troubleshooting.

## 📱 Step 2: Configure Deep Linking in Flutter

### For Android:

1. Open `android/app/src/main/AndroidManifest.xml`

2. Add intent filter to your main activity:

```xml
<activity
    android:name=".MainActivity"
    android:launchMode="singleTop"
    android:theme="@style/LaunchTheme"
    android:exported="true">
    
    <!-- Existing intent filters -->
    
    <!-- Add this for deep linking -->
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data
            android:scheme="jewelfinance"
            android:host="reset-password" />
    </intent-filter>
</activity>
```

### For iOS:

1. Open `ios/Runner/Info.plist`

2. Add URL scheme:

```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleTypeRole</key>
        <string>Editor</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>jewelfinance</string>
        </array>
    </dict>
</array>
```

## 🔗 Step 3: Flutter Code (Already Updated)

The Flutter code has been updated to:
1. ✅ Handle deep links in `main.dart` using Supabase's `onAuthStateChange`
2. ✅ Parse reset password URL parameters automatically
3. ✅ Navigate to reset password screen when deep link is opened
4. ✅ Update password using Supabase's `updateUser` method
5. ✅ Android deep link intent filter added to `AndroidManifest.xml`

### How It Works:

1. **User requests password reset** → Email sent with deep link
2. **User clicks link in email** → Opens app via `jewelfinance://reset-password?token=...`
3. **Supabase handles the token** → Automatically creates a recovery session
4. **App detects recovery session** → Navigates to reset password screen
5. **User enters new password** → Password updated via Supabase Auth
6. **User signs out** → Redirected to login screen

## ✅ Testing

1. **Request password reset:**
   - Open the app
   - Go to "Forgot Password" screen
   - Enter your email
   - Click "Send Reset Link"

2. **Check your email:**
   - Look for email from Supabase
   - Subject: "Reset Your Password"
   - Click the reset link in the email

3. **App should open:**
   - The app should automatically open
   - You should see the "Reset Password" screen
   - Enter your new password
   - Confirm password
   - Click "Reset Password"

4. **Verify:**
   - You should see a success message
   - You should be redirected to the login screen
   - Try logging in with your new password

## 🔧 Troubleshooting

### Issue: App doesn't open when clicking reset link

**Solution:**
1. Verify the deep link is configured in Supabase Dashboard
2. Check AndroidManifest.xml has the intent filter
3. For iOS, add URL scheme to Info.plist (see iOS section below)

### Issue: "No active session" error

**Solution:**
1. The reset link may have expired (links expire after 1 hour by default)
2. Request a new password reset link
3. Make sure you click the link within the expiration time

### Issue: Email not received

**Solution:**
1. Check spam/junk folder
2. Verify email template is enabled in Supabase Dashboard
3. Check Supabase Dashboard → Logs → Auth Logs
4. Verify SMTP is configured (if using custom SMTP)

---

**Last Updated:** 2025-01-11

