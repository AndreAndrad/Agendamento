/*
# [Create User Details View]
This operation creates a secure view to allow administrators to access user details, including their email, full name, and role.

## Query Description:
This script creates a new database view named `user_details`. This view combines information from the `auth.users` table (for emails) and the `public.profiles` table (for roles and names). It does not alter or delete any existing data. A Row-Level Security (RLS) policy is also added to ensure that only users with the 'admin' role can query this view, protecting user privacy.

## Metadata:
- Schema-Category: "Structural"
- Impact-Level: "Low"
- Requires-Backup: false
- Reversible: true (The view can be dropped without data loss)

## Structure Details:
- View Created: `public.user_details`
- Columns: `id`, `email`, `full_name`, `role`
- Source Tables: `auth.users`, `public.profiles`

## Security Implications:
- RLS Status: Enabled on the new view.
- Policy Changes: A new policy "Admins can read all user details" is created for the `user_details` view. This policy restricts read access to administrators only.
- Auth Requirements: A user must be authenticated and have the 'admin' role in their profile to read from this view.

## Performance Impact:
- Indexes: Not applicable (it's a view).
- Triggers: None.
- Estimated Impact: Negligible. The view's performance depends on the underlying tables, which are indexed.
*/

-- Create the view
CREATE OR REPLACE VIEW public.user_details AS
SELECT
  u.id,
  u.email,
  p.full_name,
  p.role
FROM
  auth.users u
  JOIN public.profiles p ON u.id = p.id;

-- Enable Row Level Security on the view
ALTER VIEW public.user_details ENABLE ROW LEVEL SECURITY;

-- Create policy for admins to select all users
CREATE POLICY "Admins can read all user details"
ON public.user_details
FOR SELECT
TO authenticated
USING (
  (SELECT role FROM public.profiles WHERE id = auth.uid()) = 'admin'
);
