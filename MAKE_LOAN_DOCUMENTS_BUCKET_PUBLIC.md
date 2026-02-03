# Make loan_documents Bucket Public

## Quick Fix Steps:

1. Go to **Supabase Dashboard → Storage → Buckets**
2. Find the **`loan_documents`** bucket in the list
3. Click the **three dots (⋮)** menu next to the bucket
4. Select **"Edit bucket"** or **"Settings"**
5. Find the **"Public bucket"** toggle/checkbox
6. **Enable it** (check the box or toggle ON)
7. Click **"Save"** or **"Update bucket"**

After making it public, you should see a yellow "Public" tag next to the bucket name, just like the other buckets (avatars, product-images, etc.).

## Why This is Needed:

- Private buckets require authentication to access files
- Public buckets allow direct access via URLs (which is what "View in Browser" needs)
- The `getPublicUrl()` method only works with public buckets

## Alternative: Use Signed URLs

If you prefer to keep the bucket private for security, we can update the code to use signed URLs instead. However, this requires the user to be authenticated when viewing documents.

















