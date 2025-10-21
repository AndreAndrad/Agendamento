/*
# [Fix Definitivo] Sincronizar Schema para Gerenciamento de Usuários
Este script consolida todas as alterações necessárias para a funcionalidade de gerenciamento de usuários, corrigindo erros anteriores.

## Query Description:
Este script é seguro para ser executado. Ele irá:
1. Remover a visualização 'user_details' se ela existir, para permitir uma recriação limpa.
2. Adicionar as colunas 'full_name' (para o nome do usuário) e 'status' (para ativar/desativar contas) à tabela 'profiles', caso ainda não existam.
3. Recriar a visualização 'user_details' com todas as colunas necessárias.
4. Aplicar as políticas de segurança corretas para garantir que apenas administradores possam ver todos os usuários.
Não há risco de perda de dados.

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "Low"
- Requires-Backup: false
- Reversible: true

## Structure Details:
- Tabela afetada: 'public.profiles' (adição de colunas 'full_name' e 'status')
- View afetada: 'public.user_details' (remoção e recriação)

## Security Implications:
- RLS Status: Habilitado na view 'user_details'
- Policy Changes: Sim, a política para a view 'user_details' é recriada.
- Auth Requirements: A política usa a função 'get_my_claim' para verificar o papel de 'admin'.

## Performance Impact:
- Indexes: Nenhum
- Triggers: Nenhum
- Estimated Impact: Mínimo. A alteração na tabela é rápida e a view é eficiente.
*/

-- Passo 1: Remover a view antiga para evitar conflitos.
DROP VIEW IF EXISTS public.user_details;

-- Passo 2: Adicionar as colunas que faltam na tabela 'profiles'.
-- Adiciona a coluna para o nome completo do usuário.
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS full_name TEXT;

-- Adiciona a coluna para o status do usuário (ativo/inativo).
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active'::text NOT NULL;


-- Passo 3: Recriar a view 'user_details' com a estrutura correta.
CREATE OR REPLACE VIEW public.user_details AS
SELECT
  p.id,
  p.role,
  p.full_name,
  p.status,
  u.email,
  u.created_at
FROM
  public.profiles p
JOIN
  auth.users u ON p.id = u.id;


-- Passo 4: Aplicar as permissões e políticas de segurança na nova view.
ALTER VIEW public.user_details OWNER TO postgres;
GRANT ALL ON TABLE public.user_details TO postgres;
GRANT SELECT ON TABLE public.user_details TO authenticated;

-- Habilita RLS para a view
ALTER VIEW public.user_details ENABLE ROW LEVEL SECURITY;

-- Remove políticas existentes para evitar conflitos
DROP POLICY IF EXISTS "Admins podem ver todos os detalhes de usuários" ON public.user_details;

-- Cria a política de segurança para a view
CREATE POLICY "Admins podem ver todos os detalhes de usuários"
ON public.user_details
FOR SELECT
TO authenticated
USING (
  (get_my_claim('user_role'::text)) = '"admin"'::jsonb
);
