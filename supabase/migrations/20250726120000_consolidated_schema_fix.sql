-- =================================================================
-- SCRIPT DE CORREÇÃO E CONFIGURAÇÃO CONSOLIDADO
-- Este script corrige todos os problemas de migração anteriores e
-- configura o esquema completo do banco de dados de forma segura.
-- =================================================================

-- Passo 1: Criar tipos customizados se eles não existirem
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_role') THEN
        CREATE TYPE public.user_role AS ENUM ('admin', 'user', 'provider');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_status') THEN
        CREATE TYPE public.user_status AS ENUM ('active', 'inactive');
    END IF;
END$$;

-- Passo 2: Criar a tabela 'profiles' se ela não existir
CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid NOT NULL PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text,
  role public.user_role,
  status public.user_status
);

-- Passo 3: Adicionar colunas à tabela 'profiles' se estiverem faltando
-- Isso garante compatibilidade com execuções anteriores.
ALTER TABLE public.profiles
ADD COLUMN IF NOT EXISTS full_name text,
ADD COLUMN IF NOT EXISTS role public.user_role NOT NULL DEFAULT 'user'::public.user_role,
ADD COLUMN IF NOT EXISTS status public.user_status NOT NULL DEFAULT 'active'::public.user_status;

-- Passo 4: Habilitar Row Level Security (RLS) na tabela de perfis
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Passo 5: Criar políticas de RLS para a tabela 'profiles'
DROP POLICY IF EXISTS "Users can view their own profile." ON public.profiles;
CREATE POLICY "Users can view their own profile."
ON public.profiles FOR SELECT
USING (auth.uid() = id);

DROP POLICY IF EXISTS "Admins can view all profiles." ON public.profiles;
CREATE POLICY "Admins can view all profiles."
ON public.profiles FOR SELECT
USING (EXISTS (
  SELECT 1 FROM public.profiles
  WHERE public.profiles.id = auth.uid() AND public.profiles.role = 'admin'::public.user_role
));

DROP POLICY IF EXISTS "Admins can update any profile." ON public.profiles;
CREATE POLICY "Admins can update any profile."
ON public.profiles FOR UPDATE
USING (EXISTS (
  SELECT 1 FROM public.profiles
  WHERE public.profiles.id = auth.uid() AND public.profiles.role = 'admin'::public.user_role
)) WITH CHECK (EXISTS (
  SELECT 1 FROM public.profiles
  WHERE public.profiles.id = auth.uid() AND public.profiles.role = 'admin'::public.user_role
));

DROP POLICY IF EXISTS "Users can update their own profile." ON public.profiles;
CREATE POLICY "Users can update their own profile."
ON public.profiles FOR UPDATE
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);

-- Passo 6: Criar a função para criar um perfil para novos usuários
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, role)
  VALUES (new.id, new.raw_user_meta_data->>'full_name', 'user'::public.user_role);
  RETURN new;
END;
$$;

-- Passo 7: Criar o gatilho que chama a função acima
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- Passo 8: Remover a 'view' insegura que causava os problemas
DROP VIEW IF EXISTS public.user_details;

-- Passo 9: Criar a FUNÇÃO segura para administradores listarem usuários
CREATE OR REPLACE FUNCTION public.get_all_user_details()
RETURNS TABLE (
  id uuid,
  email text,
  full_name text,
  role public.user_role,
  status public.user_status
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin'::public.user_role
  ) THEN
    RAISE EXCEPTION 'Acesso negado. Somente administradores podem executar esta função.';
  END IF;

  RETURN QUERY
  SELECT
    u.id,
    u.email,
    p.full_name,
    p.role,
    p.status
  FROM auth.users u
  LEFT JOIN public.profiles p ON u.id = p.id;
END;
$$;

-- Passo 10: Criar as outras tabelas da aplicação se não existirem
CREATE TABLE IF NOT EXISTS public.services (
    id SERIAL PRIMARY KEY,
    provider_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    duration_minutes INT NOT NULL,
    price NUMERIC(10, 2) NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.availabilities (
    id SERIAL PRIMARY KEY,
    provider_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    UNIQUE(provider_id, day_of_week, start_time, end_time)
);

CREATE TABLE IF NOT EXISTS public.appointments (
    id SERIAL PRIMARY KEY,
    user_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
    provider_id uuid REFERENCES public.profiles(id) ON DELETE CASCADE,
    service_id INT REFERENCES public.services(id) ON DELETE SET NULL,
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ NOT NULL,
    status TEXT NOT NULL DEFAULT 'scheduled',
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Passo 11: Habilitar RLS e criar políticas para as outras tabelas
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public can view services" ON public.services;
CREATE POLICY "Public can view services" ON public.services FOR SELECT USING (true);
DROP POLICY IF EXISTS "Providers can manage their own services" ON public.services;
CREATE POLICY "Providers can manage their own services" ON public.services FOR ALL USING (auth.uid() = provider_id);

ALTER TABLE public.availabilities ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public can view availabilities" ON public.availabilities;
CREATE POLICY "Public can view availabilities" ON public.availabilities FOR SELECT USING (true);
DROP POLICY IF EXISTS "Providers can manage their own availabilities" ON public.availabilities;
CREATE POLICY "Providers can manage their own availabilities" ON public.availabilities FOR ALL USING (auth.uid() = provider_id);

ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can manage their own appointments" ON public.appointments;
CREATE POLICY "Users can manage their own appointments" ON public.appointments FOR ALL USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Providers can see appointments made with them" ON public.appointments;
CREATE POLICY "Providers can see appointments made with them" ON public.appointments FOR SELECT USING (auth.uid() = provider_id);
DROP POLICY IF EXISTS "Admins can see all appointments" ON public.appointments;
CREATE POLICY "Admins can see all appointments" ON public.appointments FOR SELECT USING (EXISTS (
  SELECT 1 FROM public.profiles
  WHERE public.profiles.id = auth.uid() AND public.profiles.role = 'admin'::public.user_role
));
