-- Verify loan documents are stored correctly
-- Run this in Supabase SQL Editor to check if documents are properly linked to loans

-- Step 1: Check loan_documents table structure
SELECT 
    'loan_documents table structure' as info,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'loan_documents'
ORDER BY ordinal_position;

-- Step 2: Check all documents with their loan IDs
SELECT 
    'All loan documents' as info,
    id,
    loan_id,
    loan_type,
    document_type,
    file_name,
    CASE 
        WHEN file_path IS NOT NULL AND file_path != '' THEN 'Has URL'
        ELSE 'No URL'
    END as url_status,
    uploaded_at
FROM loan_documents
ORDER BY uploaded_at DESC
LIMIT 50;

-- Step 3: Check documents for a specific loan (replace with actual loan ID)
-- First, let's see what loan IDs exist
SELECT 
    'Sample loan IDs from loans table' as info,
    id,
    user_id,
    product_name,
    status,
    created_at
FROM loans
ORDER BY created_at DESC
LIMIT 10;

SELECT 
    'Sample loan IDs from product_loans table' as info,
    id,
    user_id,
    product_name,
    status,
    created_at
FROM product_loans
ORDER BY created_at DESC
LIMIT 10;

-- Step 4: Check if documents are linked to existing loans
SELECT 
    'Documents linked to loans table' as info,
    ld.id as document_id,
    ld.loan_id,
    ld.document_type,
    ld.loan_type,
    l.id as loan_exists,
    l.status as loan_status,
    CASE 
        WHEN l.id IS NOT NULL THEN '✅ Linked'
        ELSE '❌ Orphaned'
    END as link_status
FROM loan_documents ld
LEFT JOIN loans l ON ld.loan_id = l.id
WHERE ld.loan_type = 'general' OR ld.loan_type IS NULL
ORDER BY ld.uploaded_at DESC
LIMIT 20;

-- Step 5: Check if documents are linked to product_loans
SELECT 
    'Documents linked to product_loans table' as info,
    ld.id as document_id,
    ld.loan_id,
    ld.document_type,
    ld.loan_type,
    pl.id as product_loan_exists,
    pl.status as loan_status,
    CASE 
        WHEN pl.id IS NOT NULL THEN '✅ Linked'
        ELSE '❌ Orphaned'
    END as link_status
FROM loan_documents ld
LEFT JOIN product_loans pl ON ld.loan_id = pl.id
WHERE ld.loan_type = 'product'
ORDER BY ld.uploaded_at DESC
LIMIT 20;

-- Step 6: Count documents by type
SELECT 
    'Document count by type' as info,
    document_type,
    loan_type,
    COUNT(*) as count,
    COUNT(CASE WHEN file_path IS NOT NULL AND file_path != '' THEN 1 END) as with_url,
    COUNT(CASE WHEN file_path IS NULL OR file_path = '' THEN 1 END) as without_url
FROM loan_documents
GROUP BY document_type, loan_type
ORDER BY document_type, loan_type;

-- Step 7: Find documents with missing URLs
SELECT 
    'Documents without URLs' as info,
    id,
    loan_id,
    document_type,
    loan_type,
    file_name,
    uploaded_at
FROM loan_documents
WHERE file_path IS NULL OR file_path = ''
ORDER BY uploaded_at DESC;

-- Step 8: Check for potential UUID vs TEXT mismatch
-- This will show if loan_id format matches between tables
SELECT 
    'Loan ID format check' as info,
    'loans table' as source_table,
    COUNT(*) as total_loans,
    COUNT(CASE WHEN id::text = id::text THEN 1 END) as uuid_format_count
FROM loans
UNION ALL
SELECT 
    'Loan ID format check' as info,
    'product_loans table' as source_table,
    COUNT(*) as total_loans,
    COUNT(CASE WHEN id::text = id::text THEN 1 END) as uuid_format_count
FROM product_loans
UNION ALL
SELECT 
    'Loan ID format check' as info,
    'loan_documents table' as source_table,
    COUNT(*) as total_documents,
    COUNT(CASE WHEN loan_id::text = loan_id::text THEN 1 END) as uuid_format_count
FROM loan_documents;

















