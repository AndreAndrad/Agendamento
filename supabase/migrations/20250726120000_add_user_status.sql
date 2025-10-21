/*
# [Feature] Adicionar Status de Usuário
Este script adiciona uma coluna de 'status' à tabela de perfis, permitindo que administradores possam ativar ou desativar usuários.

## Descrição da Query:
- Adiciona um novo tipo `user_status` com os valores 'active' e 'inactive'.
- Adiciona uma coluna `status` à tabela `profiles` para rastrear se um usuário está ativo ou inativo. O valor padrão é 'active'.
- Atualiza a view `user_details` para incluir esta nova coluna de status.
- Esta alteração é segura e não afeta dados existentes, apenas adiciona uma nova capacidade de gerenciamento.

## Metadados:
- Categoria do Esquema: "Structural"
- Nível de Impacto: "Low"
- Requer Backup: false
- Reversível: true (pode-se remover a coluna)

## Detalhes da Estrutura:
- Tabela afetada: `profiles` (adiciona a coluna `status`)
- View afetada: `user_details` (recriada para incluir a coluna `status`)

## Implicações de Segurança:
- Status RLS: As políticas existentes são mantidas.
- Mudanças de Política: Nenhuma.
- Requisitos de Autenticação: Nenhuma mudança.

## Impacto no Desempenho:
- Índices: Nenhum índice novo adicionado.
- Gatilhos: Nenhum.
- Impacto Estimado: Mínimo. A adição de uma coluna com um valor padrão é uma operação rápida.
*/

-- Passo 1: Criar um tipo ENUM para o status do usuário, se ainda não existir.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_status') THEN
        CREATE TYPE public.user_status AS ENUM ('active', 'inactive');
    END IF;
END$$;


-- Passo 2: Adicionar a coluna 'status' à tabela 'profiles', se ela não existir.
ALTER TABLE public.profiles
ADD COLUMN IF NOT EXISTS status public.user_status NOT NULL DEFAULT 'active';

-- Adicionar um comentário na nova coluna para documentação
COMMENT ON COLUMN public.profiles.status IS 'Status do usuário (ativo ou inativo).';


-- Passo 3: Recriar a view 'user_details' para incluir a nova coluna 'status'.
-- A view é recriada para garantir que a nova coluna seja incluída na seleção.
CREATE OR REPLACE VIEW public.user_details AS
SELECT
  p.id,
  u.email,
  p.role,
  p.full_name,
  p.status -- Adicionando a nova coluna
FROM
  public.profiles AS p
JOIN
  auth.users AS u ON p.id = u.id;

-- Adicionar um comentário na view para documentação
COMMENT ON VIEW public.user_details IS 'Visão combinada de detalhes do usuário e perfil para administradores.';

-- Passo 4: Garantir que a política de segurança na view 'user_details' ainda está correta.
-- Esta política garante que apenas administradores possam ler os dados desta view.
-- Primeiro, removemos a política existente para evitar erros se ela já existir.
DROP POLICY IF EXISTS "Admins can read user details" ON public.user_details;

-- Recriamos a política de segurança
CREATE POLICY "Admins can read user details"
ON public.user_details
FOR SELECT
TO authenticated
USING (
  (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'admin'
);

-- Habilitar RLS na view, se ainda não estiver habilitado.
ALTER VIEW public.user_details OWNER TO postgres;
ALTER TABLE public.user_details ENABLE ROW LEVEL SECURITY;
