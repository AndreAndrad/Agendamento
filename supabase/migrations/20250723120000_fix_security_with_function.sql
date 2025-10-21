/*
          # [Correção de Segurança] Substituir View por Função Segura
          Este script corrige vulnerabilidades críticas de segurança ao substituir a view `user_details` por uma função `get_user_details` que respeita as políticas de segurança (RLS) do usuário que a invoca.

          ## Query Description: "Esta operação remove a visualização 'user_details' que estava expondo dados de usuários de forma insegura e a substitui por uma função segura. Nenhuma perda de dados ocorrerá. Esta é uma correção de segurança essencial."
          
          ## Metadata:
          - Schema-Category: "Structural"
          - Impact-Level: "High"
          - Requires-Backup: false
          - Reversible: false
          
          ## Structure Details:
          - Remove: VIEW `public.user_details`
          - Add: FUNCTION `public.get_user_details()`
          
          ## Security Implications:
          - RLS Status: A função usará `SECURITY INVOKER` (padrão), o que significa que as políticas de RLS da tabela `profiles` serão aplicadas corretamente, resolvendo as vulnerabilidades `Exposed Auth Users` e `Security Definer View`.
          - Policy Changes: No
          - Auth Requirements: O acesso à função será governado pela política RLS existente na tabela `profiles`.
          
          ## Performance Impact:
          - Indexes: N/A
          - Triggers: N/A
          - Estimated Impact: "Baixo. O desempenho será semelhante ao da view anterior."
          */

-- 1. Remover a view insegura que está causando os alertas de segurança.
DROP VIEW IF EXISTS public.user_details;

-- 2. Criar uma função segura que retorna os detalhes do usuário.
-- A função usará `SECURITY INVOKER` por padrão, o que significa que ela será executada com as permissões
-- do usuário que a chama, respeitando as políticas de RLS.
CREATE OR REPLACE FUNCTION public.get_user_details()
RETURNS TABLE (
    id uuid,
    full_name text,
    email text,
    role user_role,
    status user_status
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- Esta função só retornará linhas se a política RLS na tabela `profiles` permitir.
    -- A política "Admins can view all profiles." garantirá que apenas administradores obtenham a lista completa.
    RETURN QUERY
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
END;
$$;

-- 3. Garantir que a política de administrador para visualizar perfis exista.
-- Esta política é a chave para a segurança da função acima.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_policy WHERE polname = 'Admins can view all profiles.') THEN
    CREATE POLICY "Admins can view all profiles."
    ON public.profiles FOR SELECT
    TO authenticated
    USING (
      (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'admin'
    );
  END IF;
END $$;
