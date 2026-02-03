-- Update loans table tenure constraint to allow more tenure options
-- This fixes the loans_tenure_check constraint violation error
-- Run this in Supabase SQL Editor

-- Step 1: Drop the existing constraint
ALTER TABLE public.loans 
DROP CONSTRAINT IF EXISTS loans_tenure_check;

-- Step 2: Add new constraint that allows tenure values matching the UI: 6, 12, 18, 24, 30, 36
-- (Also keeping 3 and 9 for backward compatibility with existing data)
ALTER TABLE public.loans 
ADD CONSTRAINT loans_tenure_check 
CHECK (tenure = ANY (ARRAY[3, 6, 9, 12, 18, 24, 30, 36]));

-- Verify the constraint was added
SELECT 
    conname AS constraint_name,
    pg_get_constraintdef(oid) AS constraint_definition
FROM pg_constraint
WHERE conrelid = 'public.loans'::regclass
    AND conname = 'loans_tenure_check';

