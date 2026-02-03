-- Verify and Fix Loan Documents
-- This script helps identify and fix issues with loan documents not being found

-- Step 1: Check if documents exist for a specific loan
-- Replace 'YOUR_LOAN_ID' with your actual loan ID
DO $$
DECLARE
    v_loan_id TEXT := 'YOUR_LOAN_ID'; -- Replace with your loan ID
    v_doc_count INTEGER;
    v_loan_exists_products BOOLEAN;
    v_loan_exists_loans BOOLEAN;
    r RECORD; -- Loop variable for document records
BEGIN
    -- Check if loan exists in product_loans
    SELECT EXISTS(SELECT 1 FROM product_loans WHERE id::text = v_loan_id) INTO v_loan_exists_products;
    
    -- Check if loan exists in loans
    SELECT EXISTS(SELECT 1 FROM loans WHERE id::text = v_loan_id) INTO v_loan_exists_loans;
    
    RAISE NOTICE 'Loan ID: %', v_loan_id;
    RAISE NOTICE 'Exists in product_loans: %', v_loan_exists_products;
    RAISE NOTICE 'Exists in loans: %', v_loan_exists_loans;
    
    -- Count documents
    SELECT COUNT(*) INTO v_doc_count
    FROM loan_documents
    WHERE loan_id::text = v_loan_id;
    
    RAISE NOTICE 'Documents found: %', v_doc_count;
    
    -- Show all documents for this loan
    RAISE NOTICE 'Document details:';
    FOR r IN (
        SELECT 
            id,
            document_type,
            loan_id::text as loan_id_str,
            loan_type,
            file_name,
            CASE 
                WHEN file_path IS NOT NULL AND file_path != '' THEN 'Has file_path'
                ELSE 'Missing file_path'
            END as file_status
        FROM loan_documents
        WHERE loan_id::text = v_loan_id
        ORDER BY document_type
    ) LOOP
        RAISE NOTICE '  - Type: %, Loan ID: %, File: %', r.document_type, r.loan_id_str, r.file_status;
    END LOOP;
END $$;

-- Step 2: Find all loans with their document counts
SELECT 
    'product_loans' as source_table,
    pl.id::text as loan_id,
    pl.product_name,
    pl.user_id,
    COUNT(ld.id) as document_count,
    STRING_AGG(DISTINCT ld.document_type, ', ') as document_types
FROM product_loans pl
LEFT JOIN loan_documents ld ON pl.id::text = ld.loan_id::text
GROUP BY pl.id, pl.product_name, pl.user_id
HAVING COUNT(ld.id) > 0
ORDER BY pl.created_at DESC
LIMIT 20;

-- Step 3: Find loans with missing documents (should have 5 required documents)
SELECT 
    'product_loans' as source_table,
    pl.id::text as loan_id,
    pl.product_name,
    pl.user_id,
    COUNT(ld.id) as document_count,
    CASE 
        WHEN COUNT(ld.id) = 0 THEN 'NO DOCUMENTS'
        WHEN COUNT(ld.id) < 5 THEN 'INCOMPLETE'
        ELSE 'COMPLETE'
    END as status
FROM product_loans pl
LEFT JOIN loan_documents ld ON pl.id::text = ld.loan_id::text
WHERE pl.created_at > NOW() - INTERVAL '30 days'  -- Recent loans
GROUP BY pl.id, pl.product_name, pl.user_id
HAVING COUNT(ld.id) < 5
ORDER BY pl.created_at DESC;

-- Step 4: Check for documents with mismatched loan_ids
-- This finds documents that don't match any loan
SELECT 
    ld.id,
    ld.loan_id::text,
    ld.document_type,
    ld.loan_type,
    CASE 
        WHEN EXISTS(SELECT 1 FROM product_loans WHERE id::text = ld.loan_id::text) THEN 'Matches product_loans'
        WHEN EXISTS(SELECT 1 FROM loans WHERE id::text = ld.loan_id::text) THEN 'Matches loans'
        ELSE 'ORPHANED - No matching loan'
    END as status
FROM loan_documents ld
WHERE NOT EXISTS(
    SELECT 1 FROM product_loans WHERE id::text = ld.loan_id::text
) AND NOT EXISTS(
    SELECT 1 FROM loans WHERE id::text = ld.loan_id::text
)
LIMIT 50;

-- Step 5: Show all document types and their counts for a specific loan
-- Replace 'YOUR_LOAN_ID' with your actual loan ID
SELECT 
    document_type,
    COUNT(*) as count,
    STRING_AGG(id::text, ', ') as document_ids
FROM loan_documents
WHERE loan_id::text = 'YOUR_LOAN_ID'  -- Replace with your loan ID
GROUP BY document_type
ORDER BY document_type;

-- Step 6: Find the most recent loan for a specific user
-- Replace 'YOUR_USER_ID' with your actual user ID
SELECT 
    pl.id::text as loan_id,
    pl.product_name,
    pl.created_at,
    COUNT(ld.id) as document_count
FROM product_loans pl
LEFT JOIN loan_documents ld ON pl.id::text = ld.loan_id::text
WHERE pl.user_id = 'YOUR_USER_ID'  -- Replace with your user ID
GROUP BY pl.id, pl.product_name, pl.created_at
ORDER BY pl.created_at DESC
LIMIT 5;

