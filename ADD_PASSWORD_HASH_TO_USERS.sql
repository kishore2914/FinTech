-- Add password_hash column to users table/view for authentication
-- Run this in Supabase SQL Editor to enable password-based authentication
-- This script handles both cases: users as a table OR users as a view (based on user_profiles)

-- Step 1: Check if users is a view or table and handle accordingly
DO $$ 
DECLARE
    is_view BOOLEAN;
    is_table BOOLEAN;
    underlying_table TEXT;
BEGIN
    -- Check if users is a view
    SELECT EXISTS (
        SELECT 1 FROM information_schema.views 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
    ) INTO is_view;
    
    -- Check if users is a table
    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
        AND table_type = 'BASE TABLE'
    ) INTO is_table;
    
    -- Check if user_profiles table exists (common underlying table for views)
    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'user_profiles'
    ) INTO underlying_table;
    
    IF is_view THEN
        RAISE NOTICE 'ℹ️ users is a VIEW, checking underlying table...';
        
        -- If user_profiles exists, add column there
        IF underlying_table THEN
            -- Add password_hash to user_profiles table
            IF NOT EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_schema = 'public' 
                AND table_name = 'user_profiles' 
                AND column_name = 'password_hash'
            ) THEN
                ALTER TABLE public.user_profiles 
                ADD COLUMN password_hash TEXT;
                
                COMMENT ON COLUMN public.user_profiles.password_hash IS 'SHA256 hash of user password (password + salt) for authentication';
                
                RAISE NOTICE '✅ password_hash column added to user_profiles table';
            ELSE
                RAISE NOTICE 'ℹ️ password_hash column already exists in user_profiles table';
            END IF;
            
            -- Now update the users view to include password_hash
            -- First, check if there are INSTEAD OF triggers (they will be dropped with the view)
            -- We'll need to recreate them after recreating the view
            
            -- Drop the view (triggers will be automatically dropped)
            DROP VIEW IF EXISTS public.users CASCADE;
            
            -- Recreate view with password_hash (check which column structure exists)
            IF EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_schema = 'public' 
                AND table_name = 'user_profiles' 
                AND column_name = 'user_id'
            ) THEN
                -- View uses user_id column
                EXECUTE '
                CREATE VIEW public.users AS
                SELECT 
                    user_id::text as id,
                    email,
                    COALESCE(role, ''user'') as role,
                    full_name,
                    phone,
                    address,
                    avatar_url,
                    password_hash,
                    COALESCE(is_first_login, true) as is_first_login,
                    COALESCE(is_active, true) as is_active,
                    created_at,
                    updated_at
                FROM public.user_profiles
                WHERE user_id IS NOT NULL';
            ELSE
                -- View uses id column
                EXECUTE '
                CREATE VIEW public.users AS
                SELECT 
                    id::text as id,
                    email,
                    COALESCE(role, ''user'') as role,
                    full_name,
                    phone,
                    address,
                    avatar_url,
                    password_hash,
                    COALESCE(is_first_login, true) as is_first_login,
                    COALESCE(is_active, true) as is_active,
                    created_at,
                    updated_at
                FROM public.user_profiles';
            END IF;
            
            RAISE NOTICE '✅ users view recreated with password_hash column';
            
            -- Note: INSTEAD OF triggers will need to be recreated separately
            -- They are created after this DO block completes
        ELSE
            RAISE EXCEPTION 'users is a view but underlying table not found. Please check your database structure.';
        END IF;
        
    ELSIF is_table THEN
        RAISE NOTICE 'ℹ️ users is a TABLE, adding column directly...';
        
        -- Add password_hash directly to users table
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_schema = 'public' 
            AND table_name = 'users' 
            AND column_name = 'password_hash'
        ) THEN
            ALTER TABLE public.users 
            ADD COLUMN password_hash TEXT;
            
            COMMENT ON COLUMN public.users.password_hash IS 'SHA256 hash of user password (password + salt) for authentication';
            
            RAISE NOTICE '✅ password_hash column added to users table';
        ELSE
            RAISE NOTICE 'ℹ️ password_hash column already exists in users table';
        END IF;
    ELSE
        RAISE EXCEPTION 'users table/view does not exist. Please create it first.';
    END IF;
END $$;

-- Step 2: Verify the column was added
SELECT 
    '✅ Password hash column verification' as status,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM information_schema.views 
            WHERE table_schema = 'public' AND table_name = 'users'
        ) THEN 'VIEW (checking underlying table)'
        WHEN EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_schema = 'public' AND table_name = 'users'
        ) THEN 'TABLE'
        ELSE 'NOT FOUND'
    END as users_type,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND (
        (table_name = 'users' AND column_name = 'password_hash')
        OR (table_name = 'user_profiles' AND column_name = 'password_hash')
    );

-- Step 3: Create indexes for faster lookups (only on tables, not views)
DO $$
DECLARE
    is_view BOOLEAN;
    is_table BOOLEAN;
BEGIN
    -- Check if users is a view
    SELECT EXISTS (
        SELECT 1 FROM information_schema.views 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
    ) INTO is_view;
    
    -- Check if users is a table
    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
        AND table_type = 'BASE TABLE'
    ) INTO is_table;
    
    IF is_table THEN
        -- users is a table, create indexes directly on it
        CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
        CREATE INDEX IF NOT EXISTS idx_users_phone ON public.users(phone) WHERE phone IS NOT NULL;
        RAISE NOTICE '✅ Indexes created on users table';
    ELSIF is_view THEN
        -- users is a view, create indexes on underlying table (user_profiles)
        IF EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_schema = 'public' 
            AND table_name = 'user_profiles'
        ) THEN
            CREATE INDEX IF NOT EXISTS idx_user_profiles_email ON public.user_profiles(email);
            CREATE INDEX IF NOT EXISTS idx_user_profiles_phone ON public.user_profiles(phone) WHERE phone IS NOT NULL;
            RAISE NOTICE '✅ Indexes created on user_profiles table (underlying table for users view)';
        END IF;
    END IF;
END $$;

-- Step 4: Update INSTEAD OF trigger functions to handle password_hash (if users is a view)
-- Only create/update if users is a view and user_profiles exists
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.views 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
    ) AND EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'user_profiles'
    ) THEN
        -- Update the insert function to include password_hash
        EXECUTE '
        CREATE OR REPLACE FUNCTION public.users_insert_func()
        RETURNS TRIGGER AS $func$
        DECLARE
            has_user_id_column BOOLEAN;
        BEGIN
            SELECT EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_schema = ''public'' 
                    AND table_name = ''user_profiles'' 
                    AND column_name = ''user_id''
            ) INTO has_user_id_column;
            
            IF has_user_id_column THEN
                INSERT INTO public.user_profiles (
                    user_id, email, role, full_name, phone, address, avatar_url, password_hash,
                    is_first_login, is_active, created_at, updated_at
                ) VALUES (
                    NEW.id, NEW.email, COALESCE(NEW.role, ''user''), NEW.full_name, 
                    NEW.phone, NEW.address, NEW.avatar_url, NEW.password_hash,
                    COALESCE(NEW.is_first_login, true), COALESCE(NEW.is_active, true),
                    COALESCE(NEW.created_at, NOW()), COALESCE(NEW.updated_at, NOW())
                );
            ELSE
                INSERT INTO public.user_profiles (
                    id, email, role, full_name, phone, address, avatar_url, password_hash,
                    is_first_login, is_active, created_at, updated_at
                ) VALUES (
                    NEW.id::uuid, NEW.email, COALESCE(NEW.role, ''user''), NEW.full_name, 
                    NEW.phone, NEW.address, NEW.avatar_url, NEW.password_hash,
                    COALESCE(NEW.is_first_login, true), COALESCE(NEW.is_active, true),
                    COALESCE(NEW.created_at, NOW()), COALESCE(NEW.updated_at, NOW())
                );
            END IF;
            RETURN NEW;
        END;
        $func$ LANGUAGE plpgsql;';
        
        -- Update the update function to include password_hash
        EXECUTE '
        CREATE OR REPLACE FUNCTION public.users_update_func()
        RETURNS TRIGGER AS $func$
        DECLARE
            has_user_id_column BOOLEAN;
        BEGIN
            SELECT EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_schema = ''public'' 
                    AND table_name = ''user_profiles'' 
                    AND column_name = ''user_id''
            ) INTO has_user_id_column;
            
            IF has_user_id_column THEN
                UPDATE public.user_profiles SET
                    email = NEW.email,
                    role = COALESCE(NEW.role, OLD.role),
                    full_name = COALESCE(NEW.full_name, OLD.full_name),
                    phone = NEW.phone,
                    address = NEW.address,
                    avatar_url = NEW.avatar_url,
                    password_hash = COALESCE(NEW.password_hash, OLD.password_hash),
                    is_first_login = COALESCE(NEW.is_first_login, OLD.is_first_login),
                    is_active = COALESCE(NEW.is_active, OLD.is_active),
                    updated_at = NOW()
                WHERE user_id = OLD.id;
            ELSE
                UPDATE public.user_profiles SET
                    email = NEW.email,
                    role = COALESCE(NEW.role, OLD.role),
                    full_name = COALESCE(NEW.full_name, OLD.full_name),
                    phone = NEW.phone,
                    address = NEW.address,
                    avatar_url = NEW.avatar_url,
                    password_hash = COALESCE(NEW.password_hash, OLD.password_hash),
                    is_first_login = COALESCE(NEW.is_first_login, OLD.is_first_login),
                    is_active = COALESCE(NEW.is_active, OLD.is_active),
                    updated_at = NOW()
                WHERE id = OLD.id::uuid;
            END IF;
            RETURN NEW;
        END;
        $func$ LANGUAGE plpgsql;';
        
        -- Recreate INSTEAD OF triggers
        DROP TRIGGER IF EXISTS users_insert_trigger ON public.users;
        EXECUTE 'CREATE TRIGGER users_insert_trigger
            INSTEAD OF INSERT ON public.users
            FOR EACH ROW EXECUTE FUNCTION public.users_insert_func();';
        
        DROP TRIGGER IF EXISTS users_update_trigger ON public.users;
        EXECUTE 'CREATE TRIGGER users_update_trigger
            INSTEAD OF UPDATE ON public.users
            FOR EACH ROW EXECUTE FUNCTION public.users_update_func();';
        
        RAISE NOTICE '✅ INSTEAD OF triggers recreated with password_hash support';
    END IF;
END $$;

