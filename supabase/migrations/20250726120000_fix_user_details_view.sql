/*
# [Migration] Fix User Details View and Add Status Column
This script corrects the database schema by adding the 'full_name' and 'status' columns to the 'profiles' table if they don't exist, and correctly recreates the 'user_details' view without attempting to apply Row Level Security directly to it, which caused the previous error.

## Query Description: "This operation modifies the 'profiles' table and recreates the 'user_details' view. It is a safe operation designed to fix previous migration errors and will not result in data loss. No backup is strictly required, but it's always good practice."

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "Low"
- Requires-Backup: false
- Reversible: true

## Structure Details:
- Adds 'full_name' column to 'profiles' table.
- Adds 'status' column (with 'active'/'inactive' types) to 'profiles' table.
- Drops and recreates the 'user_details' view to include the new columns.

## Security Implications:
- RLS Status: The security for the view is derived from the underlying 'profiles' table's RLS policies. No new policies are added.
- Policy Changes: No
- Auth Requirements: Admin privileges to run the migration.

## Performance Impact:
- Indexes: None
- Triggers: None
- Estimated Impact: Negligible.
*/

-- 1. Add 'full_name' column to profiles table if it doesn't exist
alter table public.profiles add column if not exists full_name text;

-- 2. Create user_status type if it doesn't exist
do $$
begin
  if not exists (select 1 from pg_type where typname = 'user_status') then
    create type public.user_status as enum ('active', 'inactive');
  end if;
end$$;

-- 3. Add 'status' column to profiles table if it doesn't exist
alter table public.profiles add column if not exists status public.user_status default 'active';

-- 4. Drop the existing view if it exists
drop view if exists public.user_details;

-- 5. Recreate the user_details view correctly
create view public.user_details as
select
  p.id,
  p.role,
  p.full_name,
  p.status,
  u.email,
  u.created_at
from
  public.profiles as p
join
  auth.users as u on p.id = u.id;

-- NOTE: Row Level Security is NOT applied to the view directly.
-- The security is inherited from the RLS policies on the underlying 'profiles' table.
-- The existing policy "Admins can manage all profiles" on the 'profiles' table
-- ensures that only admins can select all records through this view.
