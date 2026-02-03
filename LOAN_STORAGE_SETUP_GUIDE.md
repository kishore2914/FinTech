# Loan Storage Setup Guide

This guide ensures that all user details and documents are properly stored when a new user applies for loans.

## Overview

When a user applies for a loan:
1. **General Loan**: All user details → `loans` table, Documents → `loan_documents` table, Files → Supabase Storage
2. **Product Loan**: All user details → `product_loans` table, Documents → `loan_documents` table, Files → Supabase Storage

## Setup Steps

### Step 1: Run Database Schema Scripts

Run these SQL scripts in Supabase SQL Editor in order:

1. **ENSURE_COMPLETE_LOAN_STORAGE.sql** - Creates/updates all tables with proper schema
2. **ENSURE_LOAN_DOCUMENTS_SCHEMA.sql** - Ensures loan_documents table supports both loan types
3. **FIX_LOAN_DOCUMENTS_CONSTRAINT.sql** - Fixes document_type constraint (if needed)

### Step 2: Create Storage Bucket

1. Go to Supabase Dashboard → Storage
2. Click "Create Bucket"
3. Name: `loan_documents`
4. Public: **Yes** (so documents can be accessed via URL)
5. File size limit: Set appropriate limit (e.g., 10MB)
6. Allowed MIME types: `image/*, application/pdf` (or leave empty for all)

### Step 3: Verify Storage Permissions

Ensure the `loan_documents` bucket has proper permissions:
- Go to Storage → `loan_documents` → Policies
- Ensure there's a policy allowing uploads and reads

## How It Works

### For General Loans:

1. User fills loan application form
2. Documents are uploaded to Supabase Storage (`loan_documents` bucket)
3. Document URLs are returned
4. Loan details are saved to `loans` table with:
   - `user_id` (TEXT)
   - `name` or `first_name`/`last_name`
   - `email` or `email_id`
   - `phone` or `mobile_primary`
   - All other user details
5. Document URLs are saved to `loan_documents` table with:
   - `loan_id` (UUID) - links to loans table
   - `loan_type` = 'general'
   - `document_type` (aadhaar, pan, etc.)
   - `file_path` (Supabase Storage URL)

### For Product Loans:

1. User buys product via finance option
2. Documents are uploaded to Supabase Storage (`loan_documents` bucket)
3. Document URLs are returned
4. Loan details are saved to `product_loans` table with:
   - `user_id` (TEXT)
   - `first_name`, `last_name`
   - `email_id`, `mobile_primary`
   - Product-specific fields (product_id, product_name, etc.)
   - All other user details
5. Document URLs are saved to `loan_documents` table with:
   - `loan_id` (UUID) - links to product_loans table
   - `loan_type` = 'product'
   - `document_type` (aadhaar, pan, etc.)
   - `file_path` (Supabase Storage URL)

## Verification

Run `VERIFY_LOAN_DOCUMENTS.sql` to check:
- All documents are properly linked to loans
- Document URLs are stored correctly
- No orphaned documents

## Troubleshooting

### Documents show "Not uploaded yet" but were uploaded:

1. Check if documents exist in `loan_documents` table:
   ```sql
   SELECT * FROM loan_documents WHERE loan_id = 'YOUR_LOAN_ID';
   ```

2. Verify loan_id matches:
   ```sql
   SELECT id FROM loans WHERE user_id = 'YOUR_USER_ID';
   SELECT id FROM product_loans WHERE user_id = 'YOUR_USER_ID';
   ```

3. Check document URLs are valid:
   ```sql
   SELECT document_type, file_path FROM loan_documents 
   WHERE loan_id = 'YOUR_LOAN_ID' AND file_path IS NOT NULL;
   ```

### Documents not uploading to storage:

1. Verify `loan_documents` bucket exists in Supabase Storage
2. Check bucket permissions (should be public or have proper RLS policies)
3. Check file size limits
4. Verify network connectivity

## Important Notes

- Documents are stored in Supabase Storage bucket: `loan_documents`
- Storage path format: `loan_documents/{userId}/{fileName}`
- Document URLs are public URLs from Supabase Storage
- All user details are stored in the respective loan tables
- Documents are linked via `loan_id` and `loan_type` in `loan_documents` table

















