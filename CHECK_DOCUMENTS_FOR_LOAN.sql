-- Quick Check: Find Documents for a Specific Loan
-- Replace 'YOUR_LOAN_ID_HERE' with your actual loan ID from the app

-- Step 1: Check if loan exists and get its ID
-- Replace '%7fe8021c%' with your actual loan ID pattern (e.g., '%your-loan-id%')
SELECT 
    '🔍 Checking Loans Table' as check_type,
    id::text as loan_id,
    'loans' as table_name,
    product_name,
    loan_amount,
    status,
    created_at
FROM loans
WHERE id::text LIKE '%7fe8021c%'  -- Replace with your loan ID pattern
ORDER BY created_at DESC
LIMIT 5;

-- Step 1b: Check by user_id (uncomment and replace with your user_id)
/*
SELECT 
    '🔍 Checking Loans Table by User ID' as check_type,
    id::text as loan_id,
    'loans' as table_name,
    product_name,
    loan_amount,
    status,
    created_at
FROM loans
WHERE user_id = 'your-actual-user-id-here'  -- Replace with your actual user_id
ORDER BY created_at DESC
LIMIT 5;
*/

-- Step 2: Check if loan exists in product_loans table
-- Replace '%7fe8021c%' with your actual loan ID pattern
SELECT 
    '🔍 Checking Product Loans Table' as check_type,
    id::text as loan_id,
    'product_loans' as table_name,
    product_name,
    loan_amount,
    status,
    created_at
FROM product_loans
WHERE id::text LIKE '%7fe8021c%'  -- Replace with your loan ID pattern
ORDER BY created_at DESC
LIMIT 5;

-- Step 2b: Check product_loans by user_id (uncomment and replace with your user_id)
/*
SELECT 
    '🔍 Checking Product Loans Table by User ID' as check_type,
    id::text as loan_id,
    'product_loans' as table_name,
    product_name,
    loan_amount,
    status,
    created_at
FROM product_loans
WHERE user_id = 'your-actual-user-id-here'  -- Replace with your actual user_id
ORDER BY created_at DESC
LIMIT 5;
*/

-- Step 3: Find ALL documents in loan_documents table (recent ones)
SELECT 
    '📄 All Recent Documents' as info,
    id,
    loan_id::text as loan_id,
    loan_type,
    document_type,
    file_name,
    LEFT(file_path, 80) as file_path_preview,
    uploaded_at
FROM loan_documents
ORDER BY uploaded_at DESC
LIMIT 20;

-- Step 4: Find documents for a specific loan ID
-- Replace '7fe8021c-3131-47dc-b106-252d1e2e8f28' with your actual loan ID from the app
SELECT 
    '📄 Documents for Loan: 7fe8021c-3131-47dc-b106-252d1e2e8f28' as info,
    id,
    loan_id::text as loan_id,
    loan_type,
    document_type,
    file_name,
    LEFT(file_path, 100) as file_path_preview,
    uploaded_at
FROM loan_documents
WHERE loan_id::text = '7fe8021c-3131-47dc-b106-252d1e2e8f28'  -- Replace with your loan ID
ORDER BY document_type, uploaded_at DESC;

-- Step 4b: If no results, try pattern matching (in case of format differences)
SELECT 
    '📄 Documents Matching Pattern: 7fe8021c' as info,
    id,
    loan_id::text as loan_id,
    loan_type,
    document_type,
    file_name,
    LEFT(file_path, 100) as file_path_preview,
    uploaded_at
FROM loan_documents
WHERE loan_id::text LIKE '%7fe8021c%'  -- Matches any loan_id containing this pattern
ORDER BY uploaded_at DESC;

-- Step 5: Check for documents with loan_id pattern matching
SELECT 
    '🔍 Documents Matching Pattern: 7fe8021c' as info,
    loan_id::text as loan_id,
    loan_type,
    COUNT(*) as document_count,
    STRING_AGG(document_type, ', ' ORDER BY document_type) as document_types,
    MIN(uploaded_at) as first_upload,
    MAX(uploaded_at) as last_upload
FROM loan_documents
WHERE loan_id::text LIKE '%7fe8021c%'  -- Replace with your loan ID pattern
GROUP BY loan_id, loan_type;

-- Step 6: Find your loan by product name (if it's a product loan)
-- Replace 'Dazzling Heritage Bead Bangle' with your actual product name
SELECT 
    '🔍 Finding Loan by Product Name' as info,
    pl.id::text as loan_id,
    'product_loans' as source_table,
    pl.product_name,
    pl.loan_amount,
    pl.status,
    pl.created_at,
    (SELECT COUNT(*) FROM loan_documents ld WHERE ld.loan_id = pl.id) as document_count
FROM product_loans pl
WHERE pl.product_name LIKE '%Dazzling Heritage%'  -- Replace with your product name
ORDER BY pl.created_at DESC
LIMIT 5;

