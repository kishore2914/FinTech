# Troubleshooting Password Reset Email Not Received

If you're seeing "Password reset link sent!" but not receiving the email, follow these steps:

## 🔍 Step 1: Check Supabase Project Status

**Most Common Issue: Project is Paused**

1. Go to [Supabase Dashboard](https://supabase.com/dashboard)
2. Select your project
3. Check **Settings** → **General**
4. If project shows **"Paused"**, click **"Resume"** to activate it
5. Wait 1-2 minutes for the project to fully resume

**Why this happens:**
- Free tier projects auto-pause after 7 days of inactivity
- Paused projects cannot send emails

---

## 📧 Step 2: Enable Email Template

1. In Supabase Dashboard, go to **Authentication** → **Email Templates**
2. Click on **"Reset Password"** template
3. Ensure the **"Enabled"** toggle is **ON** (green)
4. Click **"Save"**

**If template is disabled:**
- Emails will not be sent
- You'll see success message but no email arrives

---

## 📬 Step 3: Check Your Email

### Check These Locations:
1. **Inbox** - Look for email from `noreply@mail.app.supabase.io`
2. **Spam/Junk Folder** - Supabase emails often go to spam
3. **Promotions Tab** (Gmail) - Sometimes emails land here
4. **All Mail** - Search for "reset password" or "supabase"

### Email Details:
- **From:** `noreply@mail.app.supabase.io`
- **Subject:** "Reset Your Password" (or custom subject)
- **Contains:** A link to reset your password

---

## 🔍 Step 4: Check Supabase Logs

1. Go to **Logs** → **Auth Logs** in Supabase Dashboard
2. Look for recent "password_reset" events
3. Check for errors like:
   - `Email rate limit exceeded`
   - `SMTP connection failed`
   - `Template not enabled`
   - `Project paused`

**What to look for:**
- ✅ Green checkmark = Email sent successfully
- ❌ Red X = Error occurred (check error message)

---

## ⚙️ Step 5: Verify Email Configuration

### Option A: Using Supabase Built-in Email (Default)

**No configuration needed**, but verify:
1. **Authentication** → **Email Templates** → **Reset Password** is enabled
2. Project is **Active** (not paused)
3. You haven't exceeded daily email limits (free tier: ~3-4 emails/day)

### Option B: Using Custom SMTP (Recommended for Production)

If using custom SMTP:

1. Go to **Settings** → **Auth** → **SMTP Settings**
2. Verify:
   - ✅ **"Enable Custom SMTP"** is ON
   - ✅ Host, Port, Username, Password are correct
   - ✅ Test email was sent successfully

**Common SMTP Providers:**
- **Gmail:** `smtp.gmail.com:587`
- **SendGrid:** `smtp.sendgrid.net:587`
- **Mailgun:** `smtp.mailgun.org:587`

---

## 🚫 Step 6: Check Rate Limits

**Free Tier Limits:**
- ~3-4 emails per day
- If exceeded, wait 24 hours or upgrade plan

**If rate limited:**
- Wait 5-10 minutes and try again
- Check **Logs** → **Auth Logs** for rate limit errors
- Consider upgrading to Pro plan for higher limits

---

## 🐛 Step 7: Debug in App

The app now shows detailed error messages. When you click "Send Reset Link":

1. **If you see a green success message:**
   - Check your email (inbox + spam)
   - Check Supabase Logs → Auth Logs
   - Verify project is active

2. **If you see an orange/red error message:**
   - Read the error message carefully
   - Follow the troubleshooting steps shown
   - Check the debug console for detailed logs

**Debug Console Output:**
Look for these messages:
- `📧 Attempting password reset via Supabase Auth for: [email]`
- `✅ User found: [email]`
- `✅ Password reset email sent via Supabase Auth`
- `❌ Supabase Auth password reset error: [error]`

---

## ✅ Quick Checklist

Before reporting an issue, verify:

- [ ] Supabase project is **Active** (not paused)
- [ ] **Reset Password** email template is **Enabled**
- [ ] Checked **spam/junk folder**
- [ ] Checked **Supabase Logs** → **Auth Logs** for errors
- [ ] Email address is correct and exists in database
- [ ] Not exceeded daily email rate limits
- [ ] Waited 5-10 minutes and tried again

---

## 🔧 Common Error Messages & Solutions

### "Too many requests"
- **Solution:** Wait 5-10 minutes and try again
- **Cause:** Rate limit exceeded

### "Email service not configured"
- **Solution:** Enable Reset Password template in Dashboard
- **Cause:** Email template is disabled

### "Supabase project is paused"
- **Solution:** Resume project in Dashboard → Settings → General
- **Cause:** Project auto-paused due to inactivity

### "User not found"
- **Solution:** Verify email exists in `user_profiles` table
- **Note:** App shows success for security (doesn't reveal if user exists)

---

## 📞 Still Not Working?

If you've tried all steps above:

1. **Check Supabase Status Page:**
   - https://status.supabase.com
   - Look for email service outages

2. **Verify Database:**
   - Check if user exists in `user_profiles` table
   - Verify email is correct (no typos)

3. **Test with Different Email:**
   - Try with a different email address
   - Use a Gmail account (best deliverability)

4. **Contact Support:**
   - Include:
     - Screenshot of Supabase Logs → Auth Logs
     - Error message from app
     - Email address you're trying to use

---

## 🎯 Quick Fix Summary

**Most likely issues (in order):**
1. ⚠️ **Project is paused** → Resume in Dashboard
2. ⚠️ **Email template disabled** → Enable in Authentication → Email Templates
3. ⚠️ **Email in spam folder** → Check spam/junk
4. ⚠️ **Rate limit exceeded** → Wait and try again

---

**Last Updated:** 2025-01-11
**App Version:** Jewel Finance App









