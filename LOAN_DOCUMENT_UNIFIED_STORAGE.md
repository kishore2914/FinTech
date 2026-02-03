# Unified Loan Document Storage - Complete Guide

## Overview

When a user buys a product through the finance option, **ALL** details and documents (required + additional) are stored under **ONE single loan_id** for that specific user.

## Complete Flow

### Step 1: User Buys Product via Finance
1. User selects a product
2. Chooses finance option
3. Fills loan application form
4. Uploads **required documents** (Aadhaar, PAN, Salary Slip, Bank Statement, Passport Photo)

### Step 2: Initial Loan Application Submission
- **User Details** → Saved to `product_loans` table
  - Creates a new record with unique `id` (UUID)
  - This `id` becomes the `loan_id` for all documents
- **Required Documents** → Saved to `loan_documents` table
  - Each document linked to the same `loan_id`
  - `loan_type` = 'product'
  - Documents stored in Supabase Storage bucket `loan_documents`

### Step 3: Additional Documents Upload (Later)
- User navigates to "Upload Documents" screen
- Uploads **additional documents** (Appraisal Slip, Utility Bill, Income Proof, Address Proof, Other)
- **All additional documents** → Saved to `loan_documents` table
  - **Same `loan_id`** as required documents
  - **Same `loan_type`** = 'product'
  - Documents stored in Supabase Storage bucket `loan_documents`

## Database Structure

### `product_loans` Table
```sql
id (UUID) - PRIMARY KEY (this is the loan_id used everywhere)
user_id (TEXT)
product_name
loan_amount
... (all user details)
```

### `loan_documents` Table
```sql
id (UUID) - PRIMARY KEY
loan_id (UUID) - FOREIGN KEY → product_loans.id (SAME for all documents)
loan_type (TEXT) - 'product' for product loans
document_type (TEXT) - 'aadhaar', 'pan', 'salary_slip', etc.
file_path (TEXT) - Supabase Storage URL
file_name (TEXT)
uploaded_at (TIMESTAMP)
```

## Key Guarantees

✅ **Single Loan ID**: All documents (required + additional) use the **SAME** `loan_id`  
✅ **Single Loan Type**: All documents have `loan_type = 'product'`  
✅ **Unified Storage**: All documents in same Supabase Storage bucket  
✅ **Unified Table**: All documents in same `loan_documents` table  
✅ **User Details**: All user details in `product_loans` table with matching `id`

## Code Safeguards

### 1. Loan ID Validation
- Validates `loan_id` exists before saving documents
- Throws error if `loan_id` is missing

### 2. Consistency Checks
- Verifies all documents use the same `loan_id` before insert
- Logs warnings if existing documents have different `loan_id`

### 3. Post-Upload Verification
- Queries database after upload to verify document was saved with correct `loan_id`
- Logs error if `loan_id` mismatch detected

### 4. Enhanced Logging
- Logs `loan_id` for every document operation
- Shows which `loan_id` is being used at each step

## Verification Queries

### Check All Documents for a Loan
```sql
SELECT 
    loan_id::text,
    loan_type,
    document_type,
    file_name,
    uploaded_at
FROM loan_documents
WHERE loan_id = 'YOUR_LOAN_ID'
ORDER BY document_type, uploaded_at;
```

### Verify Single Loan ID Usage
```sql
SELECT 
    loan_id::text,
    COUNT(DISTINCT document_type) as document_types,
    COUNT(*) as total_documents
FROM loan_documents
WHERE loan_id = 'YOUR_LOAN_ID'
GROUP BY loan_id;
```

## Troubleshooting

### Issue: Documents showing "Not uploaded yet"
**Cause**: Documents weren't saved during initial application  
**Solution**: Re-upload documents via "Upload Documents" screen

### Issue: Documents linked to wrong loan_id
**Cause**: Loan ID mismatch during save  
**Solution**: Code now validates and ensures consistency

### Issue: Additional documents not showing
**Cause**: Documents saved with different loan_id  
**Solution**: Code now verifies loan_id matches before saving

## Summary

✅ **One Loan** = One `loan_id` in `product_loans` table  
✅ **All Documents** = Same `loan_id` in `loan_documents` table  
✅ **All Details** = Same `loan_id` linking everything together  
✅ **All Storage** = Same bucket, organized by user_id

















