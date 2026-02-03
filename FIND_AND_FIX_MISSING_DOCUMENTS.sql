-- Find Your Loan and Check/Fix Missing Documents
-- Run this to find your loan and see if documents need to be linked

-- ============================================
-- STEP 1: Find your loan in product_loans (most likely)
-- ============================================
SELECT 
    '🔍 Your Product Loan' as info,
    pl.id::text as loan_id,
    pl.product_name,
    pl.loan_amount,
    pl.status,
    pl.user_id,
    pl.created_at,
    -- Count documents for this loan
    (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = pl.id) as document_count,
    -- Show if documents exist
    CASE 
        WHEN (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = pl.id) > 0 
        THEN '✅ Has Documents'
        ELSE '❌ NO DOCUMENTS - This is the problem!'
    END as document_status
FROM product_loans pl
WHERE pl.id::text = '7fe8021c-3131-47dc-b106-252d1e2e8f28'  -- Your loan ID
   OR pl.product_name LIKE '%Dazzling Heritage%'  -- Or find by product name
ORDER BY pl.created_at DESC
LIMIT 5;

-- ============================================
-- STEP 2: Check if loan exists in loans table
-- ============================================
SELECT 
    '🔍 Your General Loan' as info,
    l.id::text as loan_id,
    l.name as applicant_name,
    l.product_name,
    l.loan_amount,
    l.status,
    l.user_id,
    l.created_at,
    (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = l.id) as document_count,
    CASE 
        WHEN (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = l.id) > 0 
        THEN '✅ Has Documents'
        ELSE '❌ NO DOCUMENTS - This is the problem!'
    END as document_status
FROM loans l
WHERE l.id::text = '7fe8021c-3131-47dc-b106-252d1e2e8f28'  -- Your loan ID
ORDER BY l.created_at DESC
LIMIT 5;

-- ============================================
-- STEP 3: Check ALL documents in storage (by user_id)
-- ============================================
-- This shows documents that might be in storage but not linked
-- Replace 'YOUR_USER_ID' with your actual user_id from the loan record above
/*
SELECT 
    '📄 Documents in Storage (may be unlinked)' as info,
    ld.id,
    ld.loan_id::text as loan_id,
    ld.loan_type,
    ld.document_type,
    ld.file_name,
    LEFT(ld.file_path, 80) as file_path_preview,
    ld.uploaded_at
FROM loan_documents ld
WHERE ld.file_path LIKE '%YOUR_USER_ID%'  -- Replace with your user_id
ORDER BY ld.uploaded_at DESC;
*/

-- ============================================
-- STEP 4: If documents exist but are linked to wrong loan_id, you can update them
-- ============================================
-- UNCOMMENT ONLY IF YOU NEED TO FIX THE LINKING
-- Replace OLD_LOAN_ID with the loan_id that has documents
-- Replace NEW_LOAN_ID with your actual loan_id (7fe8021c-3131-47dc-b106-252d1e2e8f28)
/*
UPDATE loan_documents
SET loan_id = '7fe8021c-3131-47dc-b106-252d1e2e8f28'::uuid  -- Your correct loan ID
WHERE loan_id = 'OLD_LOAN_ID'::uuid  -- The loan_id that incorrectly has your documents
  AND loan_type = 'product';  -- Or 'general' depending on your loan type
*/

-- ============================================
-- STEP 5: Summary - All loans with document counts
-- ============================================
SELECT 
    '📊 Summary: All Loans with Document Counts' as info,
    'product_loans' as source_table,
    pl.id::text as loan_id,
    pl.product_name,
    pl.user_id,
    (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = pl.id) as document_count
FROM product_loans pl
WHERE pl.id::text = '7fe8021c-3131-47dc-b106-252d1e2e8f28'
   OR pl.product_name LIKE '%Dazzling Heritage%'
ORDER BY pl.created_at DESC
LIMIT 5;

















