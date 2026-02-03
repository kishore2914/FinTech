-- Setup Loan Schema - Replace Merchant/Admin Tables
-- This script removes old merchant/admin tables and creates new loan-related schema
-- Run this in Supabase SQL Editor

-- ============================================
-- STEP 1: Drop old merchant/admin tables
-- ============================================
DROP TABLE IF EXISTS Admins CASCADE;
DROP TABLE IF EXISTS Merchants CASCADE;
DROP TABLE IF EXISTS merchants CASCADE;
DROP TABLE IF EXISTS admins CASCADE;
DROP TABLE IF EXISTS merchant_profiles_old CASCADE;

-- ============================================
-- STEP 2: Create sequence for loan application numbers
-- ============================================
CREATE SEQUENCE IF NOT EXISTS loan_application_number_seq;

-- ============================================
-- STEP 3: Update user_profiles table to match new schema
-- ============================================
-- First, check if we need to modify user_profiles
DO $$
BEGIN
    -- Add username if it doesn't exist
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'user_profiles' AND column_name = 'username') THEN
        ALTER TABLE user_profiles ADD COLUMN username TEXT;
        -- Generate username from email if needed
        UPDATE user_profiles SET username = SPLIT_PART(email, '@', 1) WHERE username IS NULL;
        ALTER TABLE user_profiles ALTER COLUMN username SET NOT NULL;
        ALTER TABLE user_profiles ADD CONSTRAINT user_profiles_username_unique UNIQUE (username);
    END IF;
    
    -- Add role column if it doesn't exist
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'user_profiles' AND column_name = 'role') THEN
        ALTER TABLE user_profiles ADD COLUMN role TEXT DEFAULT 'customer' CHECK (role = ANY (ARRAY['merchant', 'admin', 'customer']));
    END IF;
    
    -- Update role constraint if exists
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'user_profiles' AND column_name = 'role') THEN
        -- Drop existing constraint if any
        ALTER TABLE user_profiles DROP CONSTRAINT IF EXISTS user_profiles_role_check;
        -- Add new constraint
        ALTER TABLE user_profiles ADD CONSTRAINT user_profiles_role_check 
            CHECK (role = ANY (ARRAY['merchant'::text, 'admin'::text, 'customer'::text]));
    END IF;
    
    -- Add mobile column with constraint if it doesn't exist
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'user_profiles' AND column_name = 'mobile') THEN
        ALTER TABLE user_profiles ADD COLUMN mobile TEXT UNIQUE CHECK (mobile ~ '^[0-9]{10}$'::text);
    END IF;
    
    -- Ensure id is the primary key and references auth.users
    IF NOT EXISTS (SELECT 1 FROM information_schema.table_constraints 
                   WHERE table_name = 'user_profiles' 
                   AND constraint_name = 'user_profiles_id_fkey') THEN
        ALTER TABLE user_profiles 
        ADD CONSTRAINT user_profiles_id_fkey 
        FOREIGN KEY (id) REFERENCES auth.users(id);
    END IF;
END $$;

-- ============================================
-- STEP 4: Create loans table
-- ============================================
CREATE TABLE IF NOT EXISTS public.loans (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    father_mother_spouse_name text NOT NULL,
    date_of_birth date NOT NULL,
    aadhaar_number text NOT NULL,
    pan_number text NOT NULL,
    gender text NOT NULL CHECK (gender = ANY (ARRAY['Male'::text, 'Female'::text, 'Other'::text])),
    marital_status text NOT NULL CHECK (marital_status = ANY (ARRAY['Single'::text, 'Married'::text, 'Widowed'::text, 'Divorced'::text])),
    occupation text NOT NULL,
    introduced_by text,
    email_id text NOT NULL,
    address text NOT NULL,
    pin_code text NOT NULL,
    landmark text,
    permanent_address text,
    mobile_primary text NOT NULL,
    mobile_alternative text,
    reference1_name text NOT NULL,
    reference1_address text NOT NULL,
    reference1_contact text NOT NULL,
    reference1_relationship text NOT NULL,
    reference2_name text NOT NULL,
    reference2_address text NOT NULL,
    reference2_contact text NOT NULL,
    reference2_relationship text NOT NULL,
    interest_scheme text NOT NULL,
    gold_price_lock_date date NOT NULL,
    down_payment_details text,
    loan_amount numeric NOT NULL,
    tenure integer NOT NULL CHECK (tenure = ANY (ARRAY[3, 6, 9, 12])),
    processing_fee numeric NOT NULL,
    status text NOT NULL DEFAULT 'Pending'::text CHECK (status = ANY (ARRAY['Pending'::text, 'Accepted'::text, 'Rejected'::text, 'Verified'::text, 'Loan Disbursed'::text])),
    declaration_accepted boolean NOT NULL DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    documents_uploaded boolean DEFAULT false,
    documents_uploaded_at timestamp with time zone,
    verification_status text DEFAULT 'Pending'::text CHECK (verification_status = ANY (ARRAY['Pending'::text, 'Verified'::text])),
    verified_at timestamp with time zone,
    verified_by uuid,
    disbursement_date date,
    amount_disbursed numeric,
    transaction_reference text,
    disbursement_proof_url text,
    disbursement_remarks text,
    disbursed_at timestamp with time zone,
    share_link_id uuid,
    paid_amount numeric NOT NULL DEFAULT 0,
    application_number text DEFAULT ('App'::text || lpad((nextval('loan_application_number_seq'::regclass))::text, 3, '0'::text)) UNIQUE,
    CONSTRAINT loans_pkey PRIMARY KEY (id),
    CONSTRAINT loans_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.user_profiles(id),
    CONSTRAINT loans_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES public.user_profiles(id)
);

-- ============================================
-- STEP 5: Create loan_share_links table
-- ============================================
CREATE TABLE IF NOT EXISTS public.loan_share_links (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    link_id uuid NOT NULL DEFAULT gen_random_uuid() UNIQUE,
    created_by uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    is_active boolean DEFAULT true,
    opens_count integer DEFAULT 0,
    submissions_count integer DEFAULT 0,
    expires_at timestamp with time zone,
    CONSTRAINT loan_share_links_pkey PRIMARY KEY (id),
    CONSTRAINT loan_share_links_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.user_profiles(id)
);

-- Add foreign key to loans table for share_link_id
ALTER TABLE public.loans 
    DROP CONSTRAINT IF EXISTS loans_share_link_id_fkey;
ALTER TABLE public.loans 
    ADD CONSTRAINT loans_share_link_id_fkey 
    FOREIGN KEY (share_link_id) REFERENCES public.loan_share_links(id);

-- ============================================
-- STEP 6: Create loan_documents table
-- ============================================
CREATE TABLE IF NOT EXISTS public.loan_documents (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    loan_id uuid NOT NULL,
    document_type text NOT NULL,
    file_name text NOT NULL,
    file_path text NOT NULL,
    file_size integer,
    uploaded_at timestamp with time zone DEFAULT now(),
    CONSTRAINT loan_documents_pkey PRIMARY KEY (id),
    CONSTRAINT loan_documents_loan_id_fkey FOREIGN KEY (loan_id) REFERENCES public.loans(id)
);

-- ============================================
-- STEP 7: Create loan_disbursements table
-- ============================================
CREATE TABLE IF NOT EXISTS public.loan_disbursements (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    loan_id uuid NOT NULL,
    disbursement_date date NOT NULL,
    amount_disbursed numeric NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT loan_disbursements_pkey PRIMARY KEY (id),
    CONSTRAINT loan_disbursements_loan_id_fkey FOREIGN KEY (loan_id) REFERENCES public.loans(id)
);

-- ============================================
-- STEP 8: Create emi_statuses table
-- ============================================
CREATE TABLE IF NOT EXISTS public.emi_statuses (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    loan_id uuid NOT NULL,
    installment_index integer NOT NULL CHECK (installment_index >= 0),
    status text NOT NULL CHECK (status = ANY (ARRAY['Pending'::text, 'Paid'::text, 'ECS Success'::text, 'ECS Bounce'::text, 'Due Missed'::text])),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT emi_statuses_pkey PRIMARY KEY (id),
    CONSTRAINT emi_statuses_loan_id_fkey FOREIGN KEY (loan_id) REFERENCES public.loans(id)
);

-- ============================================
-- STEP 9: Create emi_status_audit table
-- ============================================
CREATE TABLE IF NOT EXISTS public.emi_status_audit (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    loan_id uuid NOT NULL,
    installment_index integer NOT NULL,
    old_status text,
    new_status text NOT NULL,
    changed_by uuid,
    changed_at timestamp with time zone DEFAULT now(),
    amount_affected numeric,
    notes text,
    CONSTRAINT emi_status_audit_pkey PRIMARY KEY (id),
    CONSTRAINT emi_status_audit_loan_id_fkey FOREIGN KEY (loan_id) REFERENCES public.loans(id),
    CONSTRAINT emi_status_audit_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.user_profiles(id)
);

-- ============================================
-- STEP 10: Create payments table
-- ============================================
CREATE TABLE IF NOT EXISTS public.payments (
    id uuid NOT NULL DEFAULT gen_random_uuid(),
    loan_id uuid NOT NULL,
    borrower_name text,
    mobile_number text,
    payment_date date NOT NULL,
    payment_amount numeric NOT NULL,
    payment_mode text NOT NULL,
    transaction_id text,
    bank_name text,
    cheque_number text,
    upi_id text,
    remarks text,
    proof_path text,
    proof_url text,
    late_fee numeric DEFAULT 0,
    penalty_amount numeric DEFAULT 0,
    total_paid numeric NOT NULL,
    receipt_number text,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT payments_pkey PRIMARY KEY (id),
    CONSTRAINT payments_loan_id_fkey FOREIGN KEY (loan_id) REFERENCES public.loans(id)
);

-- ============================================
-- STEP 11: Create merchant_profiles table
-- ============================================
CREATE TABLE IF NOT EXISTS public.merchant_profiles (
    merchant_id uuid NOT NULL,
    business_name text,
    owner_name text,
    email text,
    phone text,
    age integer,
    business_type text,
    business_category text,
    gst_number text,
    pan_number text,
    bank_name text,
    account_number text,
    ifsc_code text,
    upi_id text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    address text,
    CONSTRAINT merchant_profiles_pkey PRIMARY KEY (merchant_id),
    CONSTRAINT merchant_profiles_merchant_id_fkey FOREIGN KEY (merchant_id) REFERENCES public.user_profiles(id)
);

-- ============================================
-- STEP 12: Create orders and order_items tables (if products table exists)
-- ============================================
-- Check if products table exists before creating order tables
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'products') THEN
        -- Create orders table
        CREATE TABLE IF NOT EXISTS public.orders (
            id uuid NOT NULL DEFAULT gen_random_uuid(),
            user_id uuid NOT NULL,
            merchant_id uuid,
            total numeric NOT NULL DEFAULT 0,
            status text NOT NULL DEFAULT 'Placed'::text CHECK (status = ANY (ARRAY['Placed'::text, 'Shipped'::text, 'Delivered'::text, 'Cancelled'::text])),
            payment_method text,
            address_id uuid,
            created_at timestamp with time zone DEFAULT now(),
            CONSTRAINT orders_pkey PRIMARY KEY (id),
            CONSTRAINT orders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.user_profiles(id),
            CONSTRAINT orders_merchant_id_fkey FOREIGN KEY (merchant_id) REFERENCES public.user_profiles(id)
        );

        -- Create order_items table
        CREATE TABLE IF NOT EXISTS public.order_items (
            id uuid NOT NULL DEFAULT gen_random_uuid(),
            order_id uuid NOT NULL,
            product_id uuid,
            name text NOT NULL,
            price numeric NOT NULL DEFAULT 0,
            qty integer NOT NULL DEFAULT 1 CHECK (qty > 0),
            image_url text,
            created_at timestamp with time zone DEFAULT now(),
            CONSTRAINT order_items_pkey PRIMARY KEY (id),
            CONSTRAINT order_items_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.orders(id),
            CONSTRAINT order_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.products(id)
        );
        
        RAISE NOTICE '✅ Created orders and order_items tables';
    ELSE
        RAISE NOTICE '⚠️ Products table does not exist - skipping orders/order_items creation';
    END IF;
END $$;

-- ============================================
-- STEP 13: Create indexes for performance
-- ============================================
CREATE INDEX IF NOT EXISTS idx_loans_user_id ON public.loans(user_id);
CREATE INDEX IF NOT EXISTS idx_loans_status ON public.loans(status);
CREATE INDEX IF NOT EXISTS idx_loans_application_number ON public.loans(application_number);
CREATE INDEX IF NOT EXISTS idx_loan_documents_loan_id ON public.loan_documents(loan_id);
CREATE INDEX IF NOT EXISTS idx_loan_disbursements_loan_id ON public.loan_disbursements(loan_id);
CREATE INDEX IF NOT EXISTS idx_emi_statuses_loan_id ON public.emi_statuses(loan_id);
CREATE INDEX IF NOT EXISTS idx_payments_loan_id ON public.payments(loan_id);
CREATE INDEX IF NOT EXISTS idx_orders_user_id ON public.orders(user_id);
CREATE INDEX IF NOT EXISTS idx_order_items_order_id ON public.order_items(order_id);

-- ============================================
-- STEP 14: Grant permissions
-- ============================================
GRANT ALL ON TABLE public.loans TO authenticated;
GRANT ALL ON TABLE public.loan_share_links TO authenticated;
GRANT ALL ON TABLE public.loan_documents TO authenticated;
GRANT ALL ON TABLE public.loan_disbursements TO authenticated;
GRANT ALL ON TABLE public.emi_statuses TO authenticated;
GRANT ALL ON TABLE public.emi_status_audit TO authenticated;
GRANT ALL ON TABLE public.payments TO authenticated;
GRANT ALL ON TABLE public.merchant_profiles TO authenticated;

GRANT ALL ON TABLE public.loans TO anon;
GRANT ALL ON TABLE public.loan_share_links TO anon;
GRANT ALL ON TABLE public.loan_documents TO anon;
GRANT ALL ON TABLE public.loan_disbursements TO anon;
GRANT ALL ON TABLE public.emi_statuses TO anon;
GRANT ALL ON TABLE public.emi_status_audit TO anon;
GRANT ALL ON TABLE public.payments TO anon;
GRANT ALL ON TABLE public.merchant_profiles TO anon;

GRANT ALL ON SEQUENCE loan_application_number_seq TO authenticated;
GRANT ALL ON SEQUENCE loan_application_number_seq TO anon;

-- Grant permissions for orders if they exist
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'orders') THEN
        GRANT ALL ON TABLE public.orders TO authenticated;
        GRANT ALL ON TABLE public.orders TO anon;
        GRANT ALL ON TABLE public.order_items TO authenticated;
        GRANT ALL ON TABLE public.order_items TO anon;
    END IF;
END $$;

-- ============================================
-- STEP 15: Verification
-- ============================================
SELECT 
    '✅ VERIFICATION: Loan Schema Tables' as status,
    table_name,
    '✅ CREATED' as status_check
FROM information_schema.tables 
WHERE table_schema = 'public' 
    AND table_type = 'BASE TABLE'
    AND table_name IN (
        'loans', 'loan_share_links', 'loan_documents', 
        'loan_disbursements', 'emi_statuses', 'emi_status_audit', 
        'payments', 'merchant_profiles', 'orders', 'order_items'
    )
ORDER BY table_name;

-- Verify user_profiles schema
SELECT 
    '✅ VERIFICATION: user_profiles Schema' as status,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'user_profiles'
ORDER BY ordinal_position;

-- ============================================
-- FINAL STATUS
-- ============================================
SELECT 
    '🎉 LOAN SCHEMA SETUP COMPLETE!' as status,
    'All loan-related tables have been created.' as message,
    'Merchant and admin functionality is now integrated with user_profiles and loans system.' as result;
























