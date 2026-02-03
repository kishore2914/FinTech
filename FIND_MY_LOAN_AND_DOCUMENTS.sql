-- Find Your Loan and Check for Documents
-- This will help identify why documents aren't showing

-- ============================================
-- STEP 1: Find your loan in product_loans table
-- ============================================
-- This will find loans by product name or loan ID pattern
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
        ELSE '❌ No Documents'
    END as document_status
FROM product_loans pl
WHERE pl.product_name LIKE '%Dazzling Heritage%'  -- Replace with your product name
   OR pl.id::text LIKE '%7fe8021c%'  -- Or use your loan ID pattern
   OR pl.id::text = '7fe8021c-3131-47dc-b106-252d1e2e8f28'  -- Exact match
ORDER BY pl.created_at DESC
LIMIT 5;

-- ============================================
-- STEP 2: Find your loan in loans table (if it's a general loan)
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
    -- Count documents for this loan
    (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = l.id) as document_count
FROM loans l
WHERE l.id::text LIKE '%7fe8021c%'  -- Replace with your loan ID pattern
   OR l.product_name LIKE '%Dazzling Heritage%'  -- Or use product name
ORDER BY l.created_at DESC
LIMIT 5;

-- ============================================
-- STEP 3: Check ALL documents for your loan ID
-- ============================================
-- Replace '7fe8021c-3131-47dc-b106-252d1e2e8f28' with your actual loan ID
SELECT 
    '📄 All Documents for Your Loan' as info,
    id,
    loan_id::text as loan_id,
    loan_type,
    document_type,
    file_name,
    LEFT(file_path, 80) as file_path_preview,
    uploaded_at
FROM loan_documents
WHERE loan_id::text = '7fe8021c-3131-47dc-b106-252d1e2e8f28'  -- Replace with your loan ID
ORDER BY document_type, uploaded_at DESC;

-- ============================================
-- STEP 4: If Step 3 returns no results, try pattern matching
-- ============================================
SELECT 
    '📄 Documents Matching Pattern' as info,
    id,
    loan_id::text as loan_id,
    loan_type,
    document_type,
    file_name,
    uploaded_at
FROM loan_documents
WHERE loan_id::text LIKE '%7fe8021c%'  -- Matches any loan_id containing this
ORDER BY uploaded_at DESC;

-- ============================================
-- STEP 5: Check if documents exist but with different loan_id
-- ============================================
-- This shows all unique loan_ids that have documents
SELECT 
    '📊 All Loans with Documents' as info,
    loan_id::text as loan_id,
    loan_type,
    COUNT(*) as document_count,
    STRING_AGG(DISTINCT document_type, ', ' ORDER BY document_type) as document_types,
    MAX(uploaded_at) as last_upload
FROM loan_documents
GROUP BY loan_id, loan_type
ORDER BY last_upload DESC
LIMIT 20;

-- ============================================
-- STEP 6: Find your user's loans (replace with your user_id)
-- ============================================
-- Uncomment and replace 'YOUR_USER_ID' with your actual user_id
/*
SELECT 
    '🔍 Your Product Loans' as info,
    pl.id::text as loan_id,
    pl.product_name,
    pl.loan_amount,
    pl.status,
    pl.created_at,
    (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = pl.id) as document_count
FROM product_loans pl
WHERE pl.user_id = 'YOUR_USER_ID'  -- Replace with your user_id
ORDER BY pl.created_at DESC;

SELECT 
    '🔍 Your General Loans' as info,
    l.id::text as loan_id,
    l.product_name,
    l.loan_amount,
    l.status,
    l.created_at,
    (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = l.id) as document_count
FROM loans l
WHERE l.user_id = 'YOUR_USER_ID'  -- Replace with your user_id
ORDER BY l.created_at DESC;
*/

