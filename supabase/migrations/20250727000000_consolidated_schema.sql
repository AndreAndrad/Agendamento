-- ====================================================================================
--  Consolidated Database Schema Setup for "Agendamento Inteligente"
--  Version: 2.0
--  Description: This script sets up the entire database schema, including tables,
--               roles, policies, and functions. It is designed to be idempotent,
--               meaning it can be run multiple times without causing errors.
--               It corrects all previous schema inconsistencies.
-- ====================================================================================

BEGIN;

-- ====================================================================================
--  1. Drop legacy objects if they exist to ensure a clean setup
-- ====================================================================================
DROP VIEW IF EXISTS public.user_details;
DROP FUNCTION IF EXISTS public.get_all_users();
DROP FUNCTION IF EXISTS public.get_all_providers();
DROP FUNCTION IF EXISTS public.handle_new_user();


-- ====================================================================================
--  2. Create ENUM types if they don't exist
-- ====================================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_role') THEN
        CREATE TYPE public.user_role AS ENUM ('admin', 'user', 'provider');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_status') THEN
        CREATE TYPE public.user_status AS ENUM ('active', 'inactive');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'appointment_status') THEN
        CREATE TYPE public.appointment_status AS ENUM ('scheduled', 'completed', 'canceled');
    END IF;
END$$;


-- ====================================================================================
--  3. Create 'profiles' table for user data
-- ====================================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT,
    role public.user_role NOT NULL DEFAULT 'user',
    status public.user_status NOT NULL DEFAULT 'active'
);

-- Add comments for clarity
COMMENT ON TABLE public.profiles IS 'Stores public profile information for each user.';
COMMENT ON COLUMN public.profiles.id IS 'References the internal auth.users table.';
COMMENT ON COLUMN public.profiles.role IS 'Defines the user''s role within the application.';
COMMENT ON COLUMN public.profiles.status IS 'Indicates if the user''s account is active or inactive.';


-- ====================================================================================
--  4. Create other application tables
-- ====================================================================================

-- Services Table
CREATE TABLE IF NOT EXISTS public.services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    duration_minutes INT NOT NULL,
    price NUMERIC(10, 2) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.services IS 'Stores services offered by providers.';

-- Availabilities Table
CREATE TABLE IF NOT EXISTS public.availabilities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL, -- 0 = Sunday, 1 = Monday, ..., 6 = Saturday
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    CONSTRAINT valid_day_of_week CHECK (day_of_week >= 0 AND day_of_week <= 6)
);
COMMENT ON TABLE public.availabilities IS 'Stores recurring weekly availability for providers.';

-- Appointments Table
CREATE TABLE IF NOT EXISTS public.appointments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    provider_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    service_id UUID NOT NULL REFERENCES public.services(id) ON DELETE CASCADE,
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ NOT NULL,
    status public.appointment_status NOT NULL DEFAULT 'scheduled',
    total_value NUMERIC(10, 2),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.appointments IS 'Stores all scheduled appointments.';


-- ====================================================================================
--  5. Set up Row Level Security (RLS)
-- ====================================================================================

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.availabilities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;

-- Drop existing policies to prevent conflicts
DROP POLICY IF EXISTS "Allow individual access to own profile" ON public.profiles;
DROP POLICY IF EXISTS "Allow admin access to all profiles" ON public.profiles;
DROP POLICY IF EXISTS "Allow users to update their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Allow admins to update any profile" ON public.profiles;
DROP POLICY IF EXISTS "Allow public read access to services" ON public.services;
DROP POLICY IF EXISTS "Allow providers to manage their own services" ON public.services;
DROP POLICY IF EXISTS "Allow public read access to availabilities" ON public.availabilities;
DROP POLICY IF EXISTS "Allow providers to manage their own availabilities" ON public.availabilities;
DROP POLICY IF EXISTS "Allow users to manage their own appointments" ON public.appointments;
DROP POLICY IF EXISTS "Allow providers to see their appointments" ON public.appointments;
DROP POLICY IF EXISTS "Allow admins to see all appointments" ON public.appointments;


-- RLS Policies for 'profiles'
CREATE POLICY "Allow individual access to own profile" ON public.profiles
    FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Allow admin access to all profiles" ON public.profiles
    FOR SELECT USING (EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'));
CREATE POLICY "Allow users to update their own profile" ON public.profiles
    FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Allow admins to update any profile" ON public.profiles
    FOR UPDATE USING (EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'));


-- RLS Policies for 'services'
CREATE POLICY "Allow public read access to services" ON public.services
    FOR SELECT USING (true);
CREATE POLICY "Allow providers to manage their own services" ON public.services
    FOR ALL USING (auth.uid() = provider_id);

-- RLS Policies for 'availabilities'
CREATE POLICY "Allow public read access to availabilities" ON public.availabilities
    FOR SELECT USING (true);
CREATE POLICY "Allow providers to manage their own availabilities" ON public.availabilities
    FOR ALL USING (auth.uid() = provider_id);

-- RLS Policies for 'appointments'
CREATE POLICY "Allow users to manage their own appointments" ON public.appointments
    FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Allow providers to see their appointments" ON public.appointments
    FOR SELECT USING (auth.uid() = provider_id);
CREATE POLICY "Allow admins to see all appointments" ON public.appointments
    FOR SELECT USING (EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'));


-- ====================================================================================
--  6. Create function and trigger to create a profile for new users
-- ====================================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, role)
  VALUES (
    new.id,
    new.raw_user_meta_data->>'full_name',
    'user' -- Default role
  );
  RETURN new;
END;
$$;

-- Create the trigger
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();


-- ====================================================================================
--  7. Create secure RPC functions for admins
-- ====================================================================================

-- Function to get all users (for admins)
CREATE OR REPLACE FUNCTION public.get_all_users()
RETURNS TABLE (
    id UUID,
    full_name TEXT,
    email TEXT,
    role public.user_role,
    status public.user_status
)
LANGUAGE sql
SECURITY INVOKER -- IMPORTANT: Runs with the permissions of the calling user
AS $$
  SELECT
    p.id,
    p.full_name,
    u.email,
    p.role,
    p.status
  FROM
    public.profiles p
  JOIN
    auth.users u ON p.id = u.id;
$$;

-- Function to get all providers (for admins)
CREATE OR REPLACE FUNCTION public.get_all_providers()
RETURNS TABLE (
    id UUID,
    full_name TEXT,
    email TEXT,
    role public.user_role,
    status public.user_status
)
LANGUAGE sql
SECURITY INVOKER -- IMPORTANT: Runs with the permissions of the calling user
AS $$
  SELECT
    p.id,
    p.full_name,
    u.email,
    p.role,
    p.status
  FROM
    public.profiles p
  JOIN
    auth.users u ON p.id = u.id
  WHERE
    p.role = 'provider';
$$;

COMMIT;
