# Fix Password Reset Deep Link - Blank Page Issue

## Problem
When clicking the password reset link, you see a blank page (`about:blank`) in the browser instead of the app opening.

## Root Cause
The `jewelfinance://` deep link scheme only works when:
1. The app is installed on the device
2. The link is clicked from a mobile device (not desktop browser)
3. The deep link is properly configured

If the link is opened in a desktop browser or the app isn't installed, the browser can't handle the custom scheme and shows a blank page.

## Solutions

### Option 1: Use Universal Links (Recommended for Production)

Universal links work on both web and mobile:
- On mobile: Opens the app if installed, otherwise opens a web page
- On desktop: Opens a web page that can redirect or show instructions

**Steps:**
1. Set up a web domain (e.g., `https://jewelfinance.app`)
2. Create a web page at `https://jewelfinance.app/reset-password` that handles the token
3. Configure Universal Links in Supabase to use `https://jewelfinance.app/reset-password`
4. The web page can then redirect to the app using the deep link

### Option 2: Fix Current Deep Link Setup (Quick Fix)

**For Mobile Users:**
1. Make sure the app is installed on your mobile device
2. Click the reset link from your mobile email app (not desktop browser)
3. The app should open automatically

**For Testing:**
1. Copy the reset link from the email
2. Open it directly in your mobile browser or email app
3. The app should launch automatically

### Option 3: Update Supabase Configuration

**Current Configuration (What you have):**
- Site URL: `jewelfinance://` ✅
- Redirect URL: `jewelfinance://reset-password` ✅

**This is correct for mobile deep links.**

**The blank page happens because:**
- You're clicking the link in a desktop browser
- Desktop browsers can't handle `jewelfinance://` scheme
- The browser shows a blank page because it doesn't know what to do with the custom scheme

## Immediate Fix

### For Mobile Testing:
1. **Open the email on your mobile device** (not desktop)
2. **Click the reset link from the mobile email app**
3. The app should open automatically

### For Desktop/Web Testing:
1. **Copy the token from the URL** when you see the blank page
2. The URL will look like: `jewelfinance://reset-password?token=...&type=recovery`
3. **Manually open the app** and navigate to reset password
4. Or **request a new reset link** and open it on mobile

## Better Solution: Add Web Fallback

If you want the link to work in browsers too, you need to:

1. **Create a web page** that can handle the reset token
2. **Update Supabase Redirect URLs** to include both:
   - `jewelfinance://reset-password` (for mobile app)
   - `https://yourdomain.com/reset-password` (for web/fallback)

3. **The web page can then:**
   - Show instructions to open the app
   - Or handle the password reset directly on web
   - Or redirect to the app using the deep link

## Current Status

Your configuration is **correct for mobile apps**. The blank page is expected behavior when:
- Opening the link in a desktop browser
- The app is not installed
- The device doesn't support the deep link scheme

**To test properly:**
- Use a mobile device
- Make sure the app is installed
- Click the link from the mobile email app






