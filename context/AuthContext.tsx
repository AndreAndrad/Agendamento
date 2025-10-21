import React, { createContext, useState, useEffect, useContext } from "react";
import { Session } from "@supabase/supabase-js";
import { supabase } from "../lib/supabase";
import { useRouter, useSegments } from "expo-router";
import { Profile } from "../types/database";

const AuthContext = createContext<{
  session: Session | null;
  profile: Profile | null;
  loading: boolean;
}>({
  session: null,
  profile: null,
  loading: true,
});

export function useAuth() {
  return useContext(AuthContext);
}

function useProtectedRoute(session: Session | null) {
  const segments = useSegments();
  const router = useRouter();

  useEffect(() => {
    const inAuthGroup = segments[0] === "(auth)";

    if (
      // If the user is not signed in and the initial segment is not anything in the auth group.
      !session &&
      !inAuthGroup
    ) {
      // Redirect to the login page.
      router.replace("/login");
    } else if (session && inAuthGroup) {
      // Redirect away from the login page.
      router.replace("/");
    }
  }, [session, segments, router]);
}

export const AuthProvider = ({ children }: { children: React.ReactNode }) => {
  const [session, setSession] = useState<Session | null>(null);
  const [profile, setProfile] = useState<Profile | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchData = async () => {
      setLoading(true);
      const {
        data: { session },
      } = await supabase.auth.getSession();
      setSession(session);

      if (session) {
        const { data } = await supabase
          .from("profiles")
          .select("*")
          .eq("id", session.user.id)
          .single();
        setProfile(data as Profile);
      }
      setLoading(false);
    };

    fetchData();

    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange(async (_event, session) => {
      setSession(session);
       if (session) {
        const { data } = await supabase
          .from("profiles")
          .select("*")
          .eq("id", session.user.id)
          .single();
        setProfile(data as Profile);
      } else {
        setProfile(null);
      }
    });

    return () => subscription.unsubscribe();
  }, []);

  useProtectedRoute(session);

  return (
    <AuthContext.Provider value={{ session, profile, loading }}>
      {!loading && children}
    </AuthContext.Provider>
  );
};
