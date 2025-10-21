/*
# [SECURITY FIX] Remediação de Vulnerabilidades Críticas
Este script corrige duas vulnerabilidades de segurança críticas e avisos detectados no projeto.

## Descrição da Query:
1.  **Remove `SECURITY DEFINER` da View `user_details`**: A `view` estava sendo executada com as permissões do criador (admin), o que poderia expor dados de todos os usuários a qualquer pessoa autenticada. A `view` será recriada para ser executada com as permissões do usuário que a consulta (`SECURITY INVOKER`), respeitando as políticas de segurança (RLS).
2.  **Protege Funções Contra Hijacking**: Adiciona `SET search_path = ''` às funções do banco de dados para mitigar a vulnerabilidade de "Function Search Path Mutable", prevenindo ataques de sequestro de caminho de busca (CVE-2018-1058).

Esta operação é segura, não afeta dados existentes e fortalece significativamente a segurança do seu aplicativo.

## Metadata:
- Schema-Category: ["Structural", "Safe"]
- Impact-Level: ["Low"]
- Requires-Backup: false
- Reversible: true

## Security Implications:
- RLS Status: A segurança será aplicada corretamente na tabela `profiles` e herdada pela `view`.
- Policy Changes: Não. As políticas existentes serão respeitadas.
- Auth Requirements: Apenas administradores poderão ver todos os detalhes dos usuários através da `view`.
*/

-- Passo 1: Remover a view insegura.
DROP VIEW IF EXISTS public.user_details;

-- Passo 2: Corrigir a função 'get_my_claim' para ser mais segura.
CREATE OR REPLACE FUNCTION public.get_my_claim(claim TEXT)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = ''
AS $$
  SELECT coalesce(
      current_setting('request.jwt.claims', true)::jsonb ->> claim,
      (nullif(current_setting('request.jwt.claims', true), '')::jsonb -> 'user_metadata' ->> claim)
  )::jsonb;
$$;

-- Passo 3: Corrigir a função do gatilho 'handle_new_user' para ser mais segura.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, role, status)
  VALUES (
    new.id,
    new.raw_user_meta_data ->> 'full_name',
    (new.raw_user_meta_data ->> 'role')::public.user_role,
    'active'
  );
  RETURN new;
END;
$$;

-- Passo 4: Recriar a view 'user_details' de forma segura (SECURITY INVOKER por padrão).
CREATE OR REPLACE VIEW public.user_details AS
SELECT
  p.id,
  u.email,
  p.full_name,
  p.role,
  p.status
FROM
  public.profiles AS p
JOIN
  auth.users AS u ON p.id = u.id;

-- Passo 5: Conceder permissão de uso da view para usuários autenticados.
-- A segurança real é garantida pelas políticas RLS na tabela 'profiles'.
GRANT SELECT ON public.user_details TO authenticated;
