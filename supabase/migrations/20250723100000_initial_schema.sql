/*
          # [Initial Schema Setup]
          Sets up the core tables for the Smart Scheduling application, including profiles, services, availabilities, and appointments. It also establishes roles, relationships, and security policies.

          ## Query Description: "This script creates the foundational database structure. No existing data will be lost as it only creates new tables, types, and functions. It is safe to run on a new project. It enables Row Level Security on all new tables to ensure data privacy from the start."
          
          ## Metadata:
          - Schema-Category: "Structural"
          - Impact-Level: "Low"
          - Requires-Backup: false
          - Reversible: false
          
          ## Structure Details:
          - Tables Created: profiles, services, availabilities, appointments
          - Types Created: user_role, appointment_status
          - Functions Created: handle_new_user
          - Triggers Created: on_auth_user_created
          
          ## Security Implications:
          - RLS Status: Enabled on all created tables.
          - Policy Changes: Yes, new policies are created for all tables.
          - Auth Requirements: Policies rely on `auth.uid()` to identify users.
          
          ## Performance Impact:
          - Indexes: Primary keys and foreign keys are indexed by default.
          - Triggers: A trigger is added to `auth.users` which runs on new user creation.
          - Estimated Impact: Low. The trigger is lightweight and essential for profile creation.
          */

-- Create custom types
CREATE TYPE public.user_role AS ENUM ('admin', 'user', 'provider');
CREATE TYPE public.appointment_status AS ENUM ('scheduled', 'in_progress', 'completed', 'canceled');

-- Create Profiles Table
-- Stores public user data and their role in the application.
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT,
    role public.user_role NOT NULL DEFAULT 'user',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE public.profiles IS 'Stores public user data and application-specific roles.';

-- Create Services Table
-- Stores services offered by providers.
CREATE TABLE public.services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    duration_minutes INT NOT NULL,
    price NUMERIC(10, 2) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE public.services IS 'Services offered by providers, including duration and price.';

-- Create Availabilities Table
-- Stores the recurring weekly availability for providers.
CREATE TABLE public.availabilities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week >= 0 AND day_of_week <= 6), -- 0 = Sunday, 6 = Saturday
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE public.availabilities IS 'Recurring weekly availability for service providers.';

-- Create Appointments Table
-- Stores all appointments made by users.
CREATE TABLE public.appointments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    provider_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    service_id UUID NOT NULL REFERENCES public.services(id) ON DELETE CASCADE,
    start_datetime TIMESTAMPTZ NOT NULL,
    end_datetime TIMESTAMPTZ NOT NULL,
    status public.appointment_status NOT NULL DEFAULT 'scheduled',
    total_value NUMERIC(10, 2) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE public.appointments IS 'Scheduled appointments linking users, providers, and services.';

-- Function to create a new profile for a new user
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, role)
  VALUES (NEW.id, NEW.raw_user_meta_data->>'full_name', 'user');
  RETURN NEW;
END;
$$;

-- Trigger to call the function when a new user signs up
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- Helper function to get user role
CREATE OR REPLACE FUNCTION public.get_user_role(user_id UUID)
RETURNS public.user_role
LANGUAGE sql
SECURITY DEFINER
AS $$
  SELECT role FROM public.profiles WHERE id = user_id;
$$;


-- RLS Policies for Profiles
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view their own profile."
ON public.profiles FOR SELECT
USING (auth.uid() = id);

CREATE POLICY "Admins can view all profiles."
ON public.profiles FOR SELECT
USING (public.get_user_role(auth.uid()) = 'admin');

CREATE POLICY "Users can update their own profile."
ON public.profiles FOR UPDATE
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);

CREATE POLICY "Admins can update any profile."
ON public.profiles FOR UPDATE
USING (public.get_user_role(auth.uid()) = 'admin');


-- RLS Policies for Services
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can view active services."
ON public.services FOR SELECT
USING (is_active = TRUE);

CREATE POLICY "Providers can view their own inactive services."
ON public.services FOR SELECT
USING (auth.uid() = provider_id);

CREATE POLICY "Admins can view all services."
ON public.services FOR SELECT
USING (public.get_user_role(auth.uid()) = 'admin');

CREATE POLICY "Providers can create services for themselves."
ON public.services FOR INSERT
WITH CHECK (auth.uid() = provider_id AND public.get_user_role(auth.uid()) = 'provider');

CREATE POLICY "Providers can update their own services."
ON public.services FOR UPDATE
USING (auth.uid() = provider_id)
WITH CHECK (auth.uid() = provider_id);

CREATE POLICY "Admins can update any service."
ON public.services FOR UPDATE
USING (public.get_user_role(auth.uid()) = 'admin');

CREATE POLICY "Admins can delete any service."
ON public.services FOR DELETE
USING (public.get_user_role(auth.uid()) = 'admin');

-- RLS Policies for Availabilities
ALTER TABLE public.availabilities ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can view availabilities."
ON public.availabilities FOR SELECT
USING (true);

CREATE POLICY "Providers can manage their own availability."
ON public.availabilities FOR ALL
USING (auth.uid() = provider_id)
WITH CHECK (auth.uid() = provider_id);

CREATE POLICY "Admins can manage all availabilities."
ON public.availabilities FOR ALL
USING (public.get_user_role(auth.uid()) = 'admin');


-- RLS Policies for Appointments
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view their own appointments."
ON public.appointments FOR SELECT
USING (auth.uid() = user_id);

CREATE POLICY "Providers can view appointments for them."
ON public.appointments FOR SELECT
USING (auth.uid() = provider_id);

CREATE POLICY "Admins can view all appointments."
ON public.appointments FOR SELECT
USING (public.get_user_role(auth.uid()) = 'admin');

CREATE POLICY "Authenticated users can create appointments for themselves."
ON public.appointments FOR INSERT
WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can cancel their own appointments."
ON public.appointments FOR UPDATE
USING (auth.uid() = user_id)
WITH CHECK (status = 'canceled');

CREATE POLICY "Providers can update status of their appointments."
ON public.appointments FOR UPDATE
USING (auth.uid() = provider_id);

CREATE POLICY "Admins can update any appointment."
ON public.appointments FOR UPDATE
USING (public.get_user_role(auth.uid()) = 'admin');
