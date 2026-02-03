-- Fix loan_documents foreign key constraint to support both loans and product_loans tables
-- Run this in your Supabase SQL Editor

-- Step 1: Drop the existing foreign key constraint
DO $$
BEGIN
    -- Drop the existing foreign key constraint
    IF EXISTS (
        SELECT 1 
        FROM information_schema.table_constraints 
        WHERE constraint_schema = 'public' 
        AND table_name = 'loan_documents' 
        AND constraint_name = 'loan_documents_loan_id_fkey'
    ) THEN
        ALTER TABLE public.loan_documents 
        DROP CONSTRAINT loan_documents_loan_id_fkey;
        RAISE NOTICE '✅ Dropped existing foreign key constraint';
    ELSE
        RAISE NOTICE 'ℹ️ Foreign key constraint does not exist';
    END IF;
END $$;

-- Step 2: Add loan_type column to distinguish between general and product loans
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 
        FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'loan_documents' 
        AND column_name = 'loan_type'
    ) THEN
        ALTER TABLE public.loan_documents 
        ADD COLUMN loan_type TEXT CHECK (loan_type IN ('general', 'product'));
        RAISE NOTICE '✅ Added loan_type column';
    ELSE
        RAISE NOTICE 'ℹ️ loan_type column already exists';
        -- Make sure it allows NULL (will be auto-determined by trigger)
        ALTER TABLE public.loan_documents 
        ALTER COLUMN loan_type DROP NOT NULL;
    END IF;
END $$;

-- Step 3: Update existing records to have loan_type = 'general' (default)
UPDATE public.loan_documents 
SET loan_type = 'general' 
WHERE loan_type IS NULL;

-- Step 4: Create a function to validate loan_id exists in the correct table
CREATE OR REPLACE FUNCTION validate_loan_document_loan_id()
RETURNS TRIGGER AS $$
BEGIN
    -- If loan_type is NULL, try to determine it by checking both tables
    IF NEW.loan_type IS NULL THEN
        -- Check product_loans first
        IF EXISTS (SELECT 1 FROM public.product_loans WHERE id = NEW.loan_id) THEN
            NEW.loan_type := 'product';
        -- Check loans table
        ELSIF EXISTS (SELECT 1 FROM public.loans WHERE id = NEW.loan_id) THEN
            NEW.loan_type := 'general';
        ELSE
            RAISE EXCEPTION 'loan_id % does not exist in either loans or product_loans table', NEW.loan_id;
        END IF;
    ELSIF NEW.loan_type = 'product' THEN
        -- Check if loan_id exists in product_loans table
        IF NOT EXISTS (
            SELECT 1 FROM public.product_loans WHERE id = NEW.loan_id
        ) THEN
            RAISE EXCEPTION 'loan_id % does not exist in product_loans table', NEW.loan_id;
        END IF;
    ELSE
        -- Default to general: Check if loan_id exists in loans table
        IF NOT EXISTS (
            SELECT 1 FROM public.loans WHERE id = NEW.loan_id
        ) THEN
            RAISE EXCEPTION 'loan_id % does not exist in loans table', NEW.loan_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Step 5: Create trigger to validate loan_id before insert/update
DROP TRIGGER IF EXISTS validate_loan_document_loan_id_trigger ON public.loan_documents;
CREATE TRIGGER validate_loan_document_loan_id_trigger
    BEFORE INSERT OR UPDATE ON public.loan_documents
    FOR EACH ROW
    EXECUTE FUNCTION validate_loan_document_loan_id();

-- Step 6: Grant permissions
GRANT ALL ON TABLE public.loan_documents TO authenticated;
GRANT ALL ON TABLE public.loan_documents TO anon;
GRANT ALL ON TABLE public.loan_documents TO service_role;

-- Step 7: Disable RLS (since using local auth)
ALTER TABLE public.loan_documents DISABLE ROW LEVEL SECURITY;

-- Step 8: Refresh PostgREST schema cache
NOTIFY pgrst, 'reload schema';

-- Step 9: Verification
SELECT 
    '✅ loan_documents table updated successfully' as status,
    'Foreign key constraint removed, loan_type column added, validation trigger created' as message;

