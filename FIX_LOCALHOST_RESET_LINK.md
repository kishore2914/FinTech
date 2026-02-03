# Fix: Reset Password Link Shows localhost:3000

## Problem
When you click the reset password link in the email, it shows `localhost:3000` error instead of opening your app.

## Root Cause
The **Site URL** in Supabase Dashboard is set to `http://localhost:3000`, which is used as the base URL in email templates.

## Solution: Update Supabase Dashboard Configuration

### Step 1: Update Site URL

1. Go to **Supabase Dashboard** → **Authentication** → **URL Configuration**

2. Find the **"Site URL"** field

3. **Change it from:**
   ```
   http://localhost:3000
   ```
   
   **To:**
   ```
   jewelfinance://
   ```
   
   Or if you prefer a more specific format:
   ```
   jewelfinance://reset-password
   ```

4. Click **"Save"**

### Step 2: Add Redirect URLs

1. In the same **URL Configuration** page, scroll to **"Redirect URLs"**

2. Click **"Add URL"** and add:
   ```
   jewelfinance://reset-password
   ```

3. Also add (for web fallback, if needed):
   ```
   https://yourapp.com/reset-password
   ```

4. Click **"Save"**

### Step 3: Update Email Template (Optional but Recommended)

1. Go to **Supabase Dashboard** → **Authentication** → **Email Templates**

2. Click on **"Reset password"** template

3. In the email template, find the reset link. It should look like:
   ```html
   <a href="{{ .ConfirmationURL }}">Reset Password</a>
   ```

4. **Option A: Use the redirect URL directly** (if Supabase supports it):
   ```html
   <a href="jewelfinance://reset-password?token={{ .Token }}">Reset Password</a>
   ```

5. **Option B: Keep using ConfirmationURL** (Supabase will use the redirect URL we pass in code)

6. Click **"Save"**

## Step 4: Verify Configuration

After updating:

1. **Request a new password reset** from your app
2. **Check the email** - the link should now use `jewelfinance://reset-password` instead of `localhost:3000`
3. **Click the link** - it should open your app

## Alternative: Use a Web URL with Redirect

If deep links don't work reliably, you can:

1. Set **Site URL** to your web app URL (if you have one):
   ```
   https://yourapp.com
   ```

2. Create a web page at `https://yourapp.com/reset-password` that:
   - Extracts the token from the URL
   - Redirects to the app using deep link: `jewelfinance://reset-password?token=...`

3. Add both URLs to **Redirect URLs**:
   ```
   https://yourapp.com/reset-password
   jewelfinance://reset-password
   ```

## Quick Fix Summary

**Minimum required changes:**
1. ✅ Set **Site URL** to `jewelfinance://` (not `localhost:3000`)
2. ✅ Add `jewelfinance://reset-password` to **Redirect URLs**
3. ✅ The code already passes `redirectTo: 'jewelfinance://reset-password'`

After these changes, new password reset emails will use the deep link instead of localhost.

---

**Last Updated:** 2025-01-11









