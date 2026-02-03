-- TEMPORARY FIX: Disable RLS for testing
-- ⚠️ WARNING: This removes security - only use for testing!
-- After confirming it works, we'll re-enable RLS with proper policies

-- Disable RLS on loans table
ALTER TABLE public.loans DISABLE ROW LEVEL SECURITY;

-- Disable RLS on loan_documents table
ALTER TABLE public.loan_documents DISABLE ROW LEVEL SECURITY;

-- Verify RLS is disabled
SELECT 
    'RLS Status After Disabling:' as info,
    tablename,
    CASE WHEN relforcerowsecurity THEN '❌ STILL ENABLED' ELSE '✅ DISABLED' END as status
FROM (
    SELECT 'loans' as tablename, relforcerowsecurity
    FROM pg_class 
    WHERE relname = 'loans' 
        AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
    UNION ALL
    SELECT 'loan_documents' as tablename, relforcerowsecurity
    FROM pg_class 
    WHERE relname = 'loan_documents' 
        AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public')
) t;

-- ⚠️ REMEMBER: Re-enable RLS after testing with:
-- ALTER TABLE public.loans ENABLE ROW LEVEL SECURITY;
-- ALTER TABLE public.loan_documents ENABLE ROW LEVEL SECURITY;


