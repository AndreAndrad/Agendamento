export type Profile = {
  id: string;
  role: "admin" | "user" | "provider";
  full_name?: string;
  status?: "active" | "inactive";
};

export type UserDetails = {
  id: string;
  full_name: string | null;
  email: string | null;
  role: "admin" | "user" | "provider" | null;
  status: "active" | "inactive" | null;
};
