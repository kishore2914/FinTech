-- Fix users table update trigger that references user_id
-- This will fix the "column user_id does not exist" error
-- Run this in your Supabase SQL Editor

-- Step 1: Check and fix the users_update_func trigger
DO $$
DECLARE
    trigger_exists BOOLEAN;
    has_user_id_column BOOLEAN;
BEGIN
    -- Check if trigger exists
    SELECT EXISTS (
        SELECT 1 FROM pg_trigger 
        WHERE tgname = 'users_update_trigger'
    ) INTO trigger_exists;
    
    -- Check if user_profiles has user_id column
    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'user_profiles' 
        AND column_name = 'user_id'
    ) INTO has_user_id_column;
    
    -- Drop and recreate the update function using dynamic SQL
    DROP FUNCTION IF EXISTS public.users_update_func() CASCADE;
    
    -- Create the update function that handles both cases using EXECUTE
    IF has_user_id_column THEN
        -- user_profiles has user_id column
        EXECUTE '
        CREATE OR REPLACE FUNCTION public.users_update_func()
        RETURNS TRIGGER AS $func$
        BEGIN
            UPDATE public.user_profiles SET
                email = NEW.email,
                full_name = NEW.full_name,
                phone = NEW.phone,
                address = NEW.address,
                avatar_url = NEW.avatar_url,
                updated_at = COALESCE(NEW.updated_at, NOW())
            WHERE user_id::text = OLD.id::text;
            RETURN NEW;
        END;
        $func$ LANGUAGE plpgsql;';
        RAISE NOTICE '✅ Created users_update_func using user_id column';
    ELSE
        -- user_profiles uses id column (not user_id)
        EXECUTE '
        CREATE OR REPLACE FUNCTION public.users_update_func()
        RETURNS TRIGGER AS $func$
        BEGIN
            UPDATE public.user_profiles SET
                email = NEW.email,
                full_name = NEW.full_name,
                phone = NEW.phone,
                address = NEW.address,
                avatar_url = NEW.avatar_url,
                updated_at = COALESCE(NEW.updated_at, NOW())
            WHERE id::text = OLD.id::text;
            RETURN NEW;
        END;
        $func$ LANGUAGE plpgsql;';
        RAISE NOTICE '✅ Created users_update_func using id column (no user_id)';
    END IF;
    
    -- Recreate the trigger if it was dropped
    IF trigger_exists THEN
        DROP TRIGGER IF EXISTS users_update_trigger ON public.users;
        CREATE TRIGGER users_update_trigger
            INSTEAD OF UPDATE ON public.users
            FOR EACH ROW EXECUTE FUNCTION public.users_update_func();
        RAISE NOTICE '✅ Recreated users_update_trigger';
    END IF;
END $$;

-- Step 2: If users is a table (not a view), ensure it has avatar_url
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
        AND table_type = 'BASE TABLE'
    ) THEN
        -- It's a table, ensure avatar_url exists
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_schema = 'public' 
            AND table_name = 'users' 
            AND column_name = 'avatar_url'
        ) THEN
            ALTER TABLE public.users ADD COLUMN avatar_url TEXT;
            RAISE NOTICE '✅ Added avatar_url column to users table';
        END IF;
    END IF;
END $$;

-- Step 3: If users is a view based on user_profiles, ensure user_profiles has avatar_url
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.views 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
    ) THEN
        -- It's a view, check underlying table
        IF EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_schema = 'public' 
            AND table_name = 'user_profiles'
        ) THEN
            IF NOT EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_schema = 'public' 
                AND table_name = 'user_profiles' 
                AND column_name = 'avatar_url'
            ) THEN
                ALTER TABLE public.user_profiles ADD COLUMN avatar_url TEXT;
                RAISE NOTICE '✅ Added avatar_url column to user_profiles table';
            END IF;
        END IF;
    END IF;
END $$;

-- Step 4: Grant permissions
GRANT ALL ON TABLE public.users TO authenticated;
GRANT ALL ON TABLE public.users TO anon;
GRANT ALL ON TABLE public.users TO service_role;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'user_profiles'
    ) THEN
        GRANT ALL ON TABLE public.user_profiles TO authenticated;
        GRANT ALL ON TABLE public.user_profiles TO anon;
        GRANT ALL ON TABLE public.user_profiles TO service_role;
    END IF;
END $$;

-- Verification
SELECT 
    '✅ Users update trigger fixed' as status,
    '✅ Try uploading a profile image now!' as message;

