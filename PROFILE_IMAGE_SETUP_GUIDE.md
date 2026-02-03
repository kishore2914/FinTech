# Profile Image Setup Guide

This guide will help you set up profile image uploads in your Jewel Finance app.

## Quick Setup (2 Steps)

### Step 1: Create the Storage Bucket

1. Go to your **Supabase Dashboard**
2. Navigate to **Storage** > **Buckets**
3. Click **"Create a new bucket"**
4. Configure the bucket:
   - **Bucket name**: `avatars`
   - **Public bucket**: ✅ Yes (recommended)
   - **File size limit**: 5MB
   - **Allowed MIME types**: `image/*`
5. Click **"Create bucket"**

### Step 2: Run the SQL Script

1. In your **Supabase Dashboard**, go to **SQL Editor**
2. Open the file `fix_storage_buckets.sql` from your project
3. Copy the entire contents
4. Paste into the SQL Editor
5. Click **"Run"** to execute the script

That's it! Profile image uploads should now work correctly.

## Verification

After completing the setup:

1. ✅ Check **Storage** > **Buckets** - you should see the `avatars` bucket
2. ✅ Check **Storage** > **Policies** - you should see policies for the `avatars` bucket
3. ✅ Test in the app - try uploading a profile picture

## Troubleshooting

### Error: "Bucket not found"
- **Solution**: Make sure you created the `avatars` bucket in Step 1

### Error: "Row Level Security policy" or "Unauthorized"
- **Solution**: Make sure you ran the SQL script in Step 2

### Still having issues?
- Check that the bucket name is exactly `avatars` (lowercase)
- Verify the SQL script ran without errors
- Check the Supabase logs for more details

## What the SQL Script Does

The SQL script (`fix_storage_buckets.sql`) creates Row Level Security (RLS) policies that:
- Allow authenticated users to upload profile images
- Allow authenticated users to update their profile images
- Allow authenticated users to read profile images
- Allow public read access (so images can be displayed)
- Allow authenticated users to delete their profile images
- Also fixes policies for the `loan_documents` bucket (fallback)

These policies work with local authentication (no `auth.uid()` required).

