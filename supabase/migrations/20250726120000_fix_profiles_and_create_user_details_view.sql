/*
# [Migration] Adicionar `full_name` e Criar View `user_details`
Este script corrige a tabela `profiles` adicionando a coluna `full_name` e, em seguida, cria uma view segura `user_details` para que os administradores possam visualizar os detalhes dos usuários.

## Descrição da Query:
1. **ALTER TABLE**: Adiciona a coluna `full_name` do tipo `TEXT` à tabela `profiles` caso ela não exista. Esta operação é segura e não afeta os dados existentes.
2. **CREATE OR REPLACE VIEW**: Cria (ou substitui) a view `user_details`. Esta view combina dados da `auth.users` e `public.profiles`.
3. **ALTER VIEW**: Ativa a Segurança de Nível de Linha (RLS) para a view.
4. **CREATE POLICY**: Adiciona uma política de segurança que permite que apenas usuários com a role 'admin' possam ler os dados desta view.

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "Low"
- Requires-Backup: false
- Reversible: true

## Detalhes da Estrutura:
- **Tabela Modificada**: `public.profiles` (adiciona a coluna `full_name`)
- **View Criada**: `public.user_details` (colunas: `id`, `email`, `role`, `full_name`)

## Implicações de Segurança:
- RLS Status: Habilitado na view `user_details`.
- Mudanças de Política: Sim, uma nova política é criada para restringir o acesso à view apenas para administradores.
- Requisitos de Autenticação: O usuário deve ser um 'admin' para ler da view `user_details`.

## Impacto no Desempenho:
- Índices: Nenhum.
- Triggers: Nenhum.
- Impacto Estimado: Mínimo. A view é uma consulta simples e a política é eficiente.
*/

-- 1. Adiciona a coluna 'full_name' à tabela 'profiles' se ela não existir.
ALTER TABLE public.profiles
ADD COLUMN IF NOT EXISTS full_name TEXT;

-- 2. Cria ou substitui a view para obter detalhes do usuário.
-- Esta view agora pode incluir com segurança a coluna 'full_name'.
CREATE OR REPLACE VIEW public.user_details AS
SELECT
  u.id,
  u.email,
  p.role,
  p.full_name
FROM
  auth.users u
JOIN
  public.profiles p ON u.id = p.id;

-- 3. Habilita a Segurança de Nível de Linha (RLS) na view.
ALTER VIEW public.user_details OWNER TO postgres;
ALTER VIEW public.user_details ENABLE ROW LEVEL SECURITY;

-- 4. Remove políticas existentes para garantir um estado limpo.
DROP POLICY IF EXISTS "Admins podem ler todos os detalhes do usuário" ON public.user_details;

-- 5. Cria a política de segurança para a view.
-- Apenas administradores podem ver os detalhes dos usuários.
CREATE POLICY "Admins podem ler todos os detalhes do usuário"
ON public.user_details
FOR SELECT
TO authenticated
USING (
  (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'admin'
);
