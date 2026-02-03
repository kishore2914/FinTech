-- Add referral_code columns to merchant_profiles and product_loans tables
-- Run this in your Supabase SQL Editor

-- 1. Add referral_code column to merchant_profiles (if not exists)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'merchant_profiles' 
        AND column_name = 'referral_code'
    ) THEN
        ALTER TABLE public.merchant_profiles 
        ADD COLUMN referral_code TEXT;
        
        RAISE NOTICE '✅ Added referral_code column to merchant_profiles';
    ELSE
        RAISE NOTICE 'ℹ️ referral_code column already exists in merchant_profiles';
    END IF;
END $$;

-- 2. Add referral_code column to product_loans (if not exists)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'product_loans' 
        AND column_name = 'referral_code'
    ) THEN
        ALTER TABLE public.product_loans 
        ADD COLUMN referral_code TEXT;
        
        RAISE NOTICE '✅ Added referral_code column to product_loans';
    ELSE
        RAISE NOTICE 'ℹ️ referral_code column already exists in product_loans';
    END IF;
END $$;

-- 3. Create index on referral_code in merchant_profiles for faster lookups
CREATE INDEX IF NOT EXISTS idx_merchant_profiles_referral_code 
ON public.merchant_profiles(referral_code) 
WHERE referral_code IS NOT NULL;

-- 4. Create index on referral_code in product_loans
CREATE INDEX IF NOT EXISTS idx_product_loans_referral_code 
ON public.product_loans(referral_code) 
WHERE referral_code IS NOT NULL;

-- 5. Verify the columns were added
SELECT 
    'merchant_profiles' as table_name,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'merchant_profiles'
    AND column_name = 'referral_code'

UNION ALL

SELECT 
    'product_loans' as table_name,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'product_loans'
    AND column_name = 'referral_code';









