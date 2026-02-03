-- Fix loan_documents constraint by updating existing data first
-- Run this BEFORE running ENSURE_LOAN_DOCUMENTS_SCHEMA.sql if you get constraint violation errors

-- Step 1: Check what document_type values currently exist
SELECT 
    document_type,
    COUNT(*) as count
FROM loan_documents
GROUP BY document_type
ORDER BY count DESC;

-- Step 2: Drop the existing constraint (if it exists)
DO $$
DECLARE
    constraint_name_var TEXT;
BEGIN
    -- Find the constraint name
    SELECT constraint_name INTO constraint_name_var
    FROM information_schema.table_constraints 
    WHERE constraint_schema = 'public' 
    AND table_name = 'loan_documents' 
    AND constraint_type = 'CHECK'
    AND constraint_name LIKE '%document_type%'
    LIMIT 1;
    
    IF constraint_name_var IS NOT NULL THEN
        EXECUTE format('ALTER TABLE loan_documents DROP CONSTRAINT IF EXISTS %I', constraint_name_var);
        RAISE NOTICE '✅ Dropped constraint: %', constraint_name_var;
    ELSE
        RAISE NOTICE 'ℹ️ No document_type constraint found';
    END IF;
END $$;

-- Step 3: Update any invalid document_type values to 'other'
UPDATE loan_documents 
SET document_type = 'other'
WHERE document_type NOT IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo', 'address_proof', 'appraisal_slip', 'utility_bill', 'income_proof', 'other')
   OR document_type IS NULL;

-- Step 4: Show what was updated
SELECT 
    'Updated rows' as status,
    COUNT(*) as rows_updated
FROM loan_documents
WHERE document_type = 'other';

-- Step 5: Now add the new constraint with all document types
ALTER TABLE loan_documents 
ADD CONSTRAINT loan_documents_document_type_check 
CHECK (document_type IN ('aadhaar', 'pan', 'salary_slip', 'bank_statement', 'passport_photo', 'address_proof', 'appraisal_slip', 'utility_bill', 'income_proof', 'other'));

-- Step 6: Verify the constraint was added
SELECT 
    '✅ Constraint added successfully' as status,
    constraint_name,
    check_clause
FROM information_schema.check_constraints
WHERE constraint_schema = 'public'
AND constraint_name = 'loan_documents_document_type_check';

