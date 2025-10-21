/*
# [Create Function to Get All Providers]
This operation creates a new RPC function `get_all_providers` to securely fetch a list of all users with the 'provider' role.

## Query Description:
This script defines a new function that returns details for all providers. It is designed to be called by administrators to manage provider accounts. This operation is safe and does not modify any existing data. It only adds a new function for data retrieval.

## Metadata:
- Schema-Category: ["Safe", "Structural"]
- Impact-Level: ["Low"]
- Requires-Backup: false
- Reversible: true (The function can be dropped)

## Structure Details:
- Function: `public.get_all_providers()`

## Security Implications:
- RLS Status: The function is `SECURITY INVOKER`, meaning it will run with the permissions of the calling user, respecting existing RLS policies.
- Policy Changes: No
- Auth Requirements: The underlying RLS policy on `profiles` table ensures only admins can see all profiles.

## Performance Impact:
- Indexes: None
- Triggers: None
- Estimated Impact: Low. The function queries a view which is based on an indexed table.
*/

CREATE OR REPLACE FUNCTION public.get_all_providers()
RETURNS TABLE(
  id uuid,
  full_name text,
  email text,
  role user_role,
  status user_status
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN
  -- This function is a security invoker, so it respects the RLS policies
  -- of the user calling it. The RLS policy on `profiles` should ensure
  -- that only admins can view all profiles.
  RETURN QUERY
  SELECT
    p.id,
    p.full_name,
    au.email,
    p.role,
    p.status
  FROM
    public.profiles p
  JOIN
    auth.users au ON p.id = au.id
  WHERE
    p.role = 'provider';
END;
$$;
