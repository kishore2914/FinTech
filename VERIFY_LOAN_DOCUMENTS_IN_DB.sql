-- Verify Loan Documents in Database Table
-- This script checks if documents uploaded to storage are correctly recorded in loan_documents table
-- Run this in Supabase SQL Editor

-- ============================================
-- STEP 1: Check if loan_documents table exists and has data
-- ============================================
SELECT 
    '📊 Loan Documents Table Summary' as info,
    COUNT(*) as total_documents,
    COUNT(DISTINCT loan_id) as unique_loans,
    COUNT(DISTINCT document_type) as unique_document_types
FROM loan_documents;

-- ============================================
-- STEP 2: Show all documents grouped by loan_id
-- ============================================
SELECT 
    loan_id,
    loan_type,
    COUNT(*) as document_count,
    STRING_AGG(DISTINCT document_type, ', ' ORDER BY document_type) as document_types,
    MIN(uploaded_at) as first_upload,
    MAX(uploaded_at) as last_upload
FROM loan_documents
GROUP BY loan_id, loan_type
ORDER BY last_upload DESC
LIMIT 20;

-- ============================================
-- STEP 3: Check for documents with missing or invalid file_path
-- ============================================
SELECT 
    '⚠️ Documents with Missing/Invalid file_path' as warning,
    id,
    loan_id,
    document_type,
    file_name,
    CASE 
        WHEN file_path IS NULL OR file_path = '' THEN 'MISSING'
        WHEN file_path NOT LIKE 'http%' THEN 'INVALID FORMAT'
        ELSE 'OK'
    END as file_path_status,
    uploaded_at
FROM loan_documents
WHERE file_path IS NULL 
   OR file_path = '' 
   OR file_path NOT LIKE 'http%'
ORDER BY uploaded_at DESC;

-- ============================================
-- STEP 4: Verify documents for a specific loan (replace with your loan_id)
-- ============================================
-- Replace 'YOUR_LOAN_ID_HERE' with the actual loan ID from your application
-- Example: '7fe8021c-3131-47dc-b106-252d1e2e8f28'

/*
SELECT 
    '📄 Documents for Loan: YOUR_LOAN_ID_HERE' as info,
    id,
    document_type,
    file_name,
    file_path,
    CASE 
        WHEN file_path LIKE '%loan_documents%' THEN '✅ Valid Storage URL'
        ELSE '⚠️ Check URL format'
    END as url_status,
    uploaded_at
FROM loan_documents
WHERE loan_id = 'YOUR_LOAN_ID_HERE'
ORDER BY document_type, uploaded_at DESC;
*/

-- ============================================
-- STEP 5: Check for orphaned documents (documents without matching loan)
-- ============================================
-- Check documents that don't have a matching loan in loans table
-- Note: loan_id is UUID, so we compare directly
SELECT 
    '🔍 Orphaned Documents (not in loans table)' as info,
    ld.loan_id::text as loan_id,
    ld.document_type,
    ld.file_name,
    ld.uploaded_at
FROM loan_documents ld
WHERE ld.loan_type = 'general' 
  AND NOT EXISTS (
      SELECT 1 FROM loans l WHERE l.id = ld.loan_id
  )
LIMIT 20;

-- Check documents that don't have a matching loan in product_loans table
SELECT 
    '🔍 Orphaned Documents (not in product_loans table)' as info,
    ld.loan_id::text as loan_id,
    ld.document_type,
    ld.file_name,
    ld.uploaded_at
FROM loan_documents ld
WHERE ld.loan_type = 'product' 
  AND NOT EXISTS (
      SELECT 1 FROM product_loans pl WHERE pl.id = ld.loan_id
  )
LIMIT 20;

-- ============================================
-- STEP 6: Count documents by type
-- ============================================
SELECT 
    document_type,
    loan_type,
    COUNT(*) as count,
    COUNT(DISTINCT loan_id) as unique_loans
FROM loan_documents
GROUP BY document_type, loan_type
ORDER BY document_type, loan_type;

-- ============================================
-- STEP 7: Recent documents (last 20)
-- ============================================
SELECT 
    '📋 Recent Documents (Last 20)' as info,
    id,
    loan_id,
    loan_type,
    document_type,
    file_name,
    LEFT(file_path, 80) as file_path_preview,
    uploaded_at
FROM loan_documents
ORDER BY uploaded_at DESC
LIMIT 20;

-- ============================================
-- STEP 8: Check for duplicate documents (same loan_id + document_type)
-- ============================================
SELECT 
    '⚠️ Duplicate Documents (Same loan + type)' as warning,
    loan_id,
    document_type,
    COUNT(*) as duplicate_count,
    STRING_AGG(id::text, ', ') as document_ids,
    STRING_AGG(uploaded_at::text, ', ') as upload_times
FROM loan_documents
GROUP BY loan_id, document_type
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC;

-- ============================================
-- STEP 9: Verify file_path format
-- ============================================
SELECT 
    '✅ File Path Format Check' as info,
    CASE 
        WHEN file_path LIKE 'https://%supabase.co/storage/v1/object/public/loan_documents%' THEN '✅ Correct Supabase Storage URL'
        WHEN file_path LIKE 'http://%supabase.co/storage/v1/object/public/loan_documents%' THEN '✅ Correct Supabase Storage URL (HTTP)'
        WHEN file_path LIKE '%loan_documents%' THEN '⚠️ Contains loan_documents but format may be wrong'
        ELSE '❌ Invalid URL format'
    END as url_format,
    COUNT(*) as count
FROM loan_documents
WHERE file_path IS NOT NULL AND file_path != ''
GROUP BY 
    CASE 
        WHEN file_path LIKE 'https://%supabase.co/storage/v1/object/public/loan_documents%' THEN '✅ Correct Supabase Storage URL'
        WHEN file_path LIKE 'http://%supabase.co/storage/v1/object/public/loan_documents%' THEN '✅ Correct Supabase Storage URL (HTTP)'
        WHEN file_path LIKE '%loan_documents%' THEN '⚠️ Contains loan_documents but format may be wrong'
        ELSE '❌ Invalid URL format'
    END;

-- ============================================
-- STEP 10: Summary Report
-- ============================================
SELECT 
    '📊 Summary Report' as report_type,
    (SELECT COUNT(*) FROM loan_documents) as total_documents,
    (SELECT COUNT(DISTINCT loan_id) FROM loan_documents) as unique_loans,
    (SELECT COUNT(*) FROM loan_documents WHERE file_path IS NULL OR file_path = '') as missing_file_paths,
    (SELECT COUNT(*) FROM loan_documents WHERE file_path LIKE 'https://%supabase.co/storage/v1/object/public/loan_documents%') as valid_storage_urls,
    (SELECT COUNT(*) FROM loan_documents WHERE loan_type = 'general') as general_loan_docs,
    (SELECT COUNT(*) FROM loan_documents WHERE loan_type = 'product') as product_loan_docs;

