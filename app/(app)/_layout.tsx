import { Stack, useRouter } from "expo-router";
import { TouchableOpacity } from "react-native";
import { LogOut } from "lucide-react-native";
import { supabase } from "../../lib/supabase";
import { useAuth } from "../../context/AuthContext";

export default function AppLayout() {
  const router = useRouter();
  const { profile } = useAuth();

  const handleLogout = async () => {
    await supabase.auth.signOut();
    router.replace("/login");
  };

  const getTitle = () => {
    switch (profile?.role) {
      case "admin":
        return "Painel do Administrador";
      case "provider":
        return "Painel do Prestador";
      default:
        return "Meus Agendamentos";
    }
  };

  return (
    <Stack>
      <Stack.Screen
        name="index"
        options={{
          title: getTitle(),
          headerStyle: { backgroundColor: "#F8FAFC" },
          headerTintColor: "#1E293B",
          headerTitleStyle: {
            fontWeight: "bold",
          },
          headerRight: () => (
            <TouchableOpacity onPress={handleLogout}>
              <LogOut color="#4B5563" size={24} />
            </TouchableOpacity>
          ),
        }}
      />
      <Stack.Screen
        name="manage-users"
        options={{
          title: "Gerenciar Usuários",
          headerStyle: { backgroundColor: "#F8FAFC" },
          headerTintColor: "#1E293B",
          headerTitleStyle: {
            fontWeight: "bold",
          },
          headerBackTitleVisible: false,
        }}
      />
    </Stack>
  );
}
