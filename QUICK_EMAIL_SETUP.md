# Quick Email Setup - 5 Minutes

Follow these steps to get password reset emails working in 5 minutes.

## 🚀 Quick Setup (Using Supabase Built-in Email)

### Step 1: Enable Email Template (2 minutes)

1. Open [Supabase Dashboard](https://supabase.com/dashboard)
2. Select your project
3. Go to **Authentication** → **Email Templates**
4. Click on **"Reset Password"** template
5. Ensure **"Enabled"** toggle is ON
6. Click **"Save"**

✅ **Done!** Emails should now work with Supabase's built-in service.

### Step 2: Test It (1 minute)

1. Open your Flutter app
2. Go to **Forgot Password** screen
3. Enter your email
4. Click **"Send Reset Link"**
5. Check your email inbox (and spam folder)

### Step 3: If Email Not Received (2 minutes)

**Check these:**

1. **Supabase Logs:**
   - Dashboard → **Logs** → **Auth Logs**
   - Look for errors

2. **Spam Folder:**
   - Check spam/junk folder
   - Emails from `noreply@mail.app.supabase.io`

3. **Project Status:**
   - Dashboard → **Settings** → **General**
   - Ensure project is **Active** (not paused)

4. **Rate Limit:**
   - Free tier has daily limits
   - Wait 5-10 minutes and try again

---

## 🔧 Advanced Setup (Custom SMTP - Optional)

Only needed if you want:
- Custom sender email
- Better deliverability
- Higher email limits

### Using Gmail SMTP:

1. **Get App Password:**
   - Go to https://myaccount.google.com/apppasswords
   - Generate app password for "Mail"

2. **Configure in Supabase:**
   - Dashboard → **Settings** → **Auth** → **SMTP Settings**
   - Enable **"Custom SMTP"**
   - Fill in:
     - Host: `smtp.gmail.com`
     - Port: `587`
     - Username: `your-email@gmail.com`
     - Password: `your-app-password` (16 characters)
     - Sender: `your-email@gmail.com`
   - Click **"Save"**

3. **Test:**
   - Supabase will send test email
   - Check inbox for test email

---

## ✅ Verification Checklist

- [ ] Reset Password template is enabled
- [ ] Tested password reset in app
- [ ] Email received (check spam too)
- [ ] Reset link works

---

## 🆘 Still Not Working?

1. **Check Supabase Status:**
   - Dashboard → Project status should be "Active"

2. **Check Email Address:**
   - User must exist in `users` table
   - Email must be valid format

3. **Check Logs:**
   - Dashboard → Logs → Auth Logs
   - Look for password reset events

4. **Try Again:**
   - Wait 5 minutes
   - Try different email address
   - Check spam folder again

---

**That's it!** Your password reset emails should now work. 🎉












