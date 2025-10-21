import { useState, useEffect } from "react";
import {
  View,
  Text,
  ScrollView,
  ActivityIndicator,
  Switch,
  Alert,
} from "react-native";
import { styled } from "nativewind";
import { supabase } from "../../lib/supabase";
import { UserDetails } from "../../types/database";

const StyledView = styled(View);
const StyledText = styled(Text);

export default function ManageUsersScreen() {
  const [users, setUsers] = useState<UserDetails[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const fetchUsers = async () => {
      setLoading(true);
      const { data, error } = await supabase.rpc("get_all_users");

      if (error) {
        setError(error.message);
        Alert.alert("Erro", "Não foi possível carregar os usuários.");
      } else {
        setUsers(data as UserDetails[]);
      }
      setLoading(false);
    };

    fetchUsers();
  }, []);

  const handleStatusChange = async (
    userId: string,
    currentStatus: "active" | "inactive" | null
  ) => {
    const newStatus = currentStatus === "active" ? "inactive" : "active";

    // Optimistic update
    setUsers((currentUsers) =>
      currentUsers.map((user) =>
        user.id === userId ? { ...user, status: newStatus } : user
      )
    );

    const { error } = await supabase
      .from("profiles")
      .update({ status: newStatus })
      .eq("id", userId);

    if (error) {
      Alert.alert("Erro", "Não foi possível atualizar o status do usuário.");
      // Revert optimistic update
      setUsers((currentUsers) =>
        currentUsers.map((user) =>
          user.id === userId ? { ...user, status: currentStatus } : user
        )
      );
    }
  };

  if (loading) {
    return (
      <StyledView className="flex-1 justify-center items-center bg-light">
        <ActivityIndicator size="large" color="#4F46E5" />
      </StyledView>
    );
  }

  if (error) {
    return (
      <StyledView className="flex-1 justify-center items-center bg-light p-4">
        <StyledText className="text-red-500 text-center">{error}</StyledText>
      </StyledView>
    );
  }

  return (
    <ScrollView className="flex-1 bg-light">
      <StyledView className="p-4">
        {users.map((user) => (
          <StyledView
            key={user.id}
            className="bg-white p-4 rounded-lg shadow-md mb-4 flex-row justify-between items-center"
          >
            <StyledView>
              <StyledText className="text-lg font-bold text-primary">
                {user.full_name || "Nome não definido"}
              </StyledText>
              <StyledText className="text-gray-500">{user.email}</StyledText>
              <StyledText className="text-gray-500 capitalize">
                {user.role}
              </StyledText>
            </StyledView>
            <StyledView className="flex-row items-center">
              <StyledText
                className={`mr-2 font-semibold ${
                  user.status === "active" ? "text-green-600" : "text-red-600"
                }`}
              >
                {user.status === "active" ? "Ativo" : "Inativo"}
              </StyledText>
              <Switch
                trackColor={{ false: "#D1D5DB", true: "#86EFAC" }}
                thumbColor={user.status === "active" ? "#10B981" : "#F3F4F6"}
                ios_backgroundColor="#D1D5DB"
                onValueChange={() => handleStatusChange(user.id, user.status)}
                value={user.status === "active"}
              />
            </StyledView>
          </StyledView>
        ))}
      </StyledView>
    </ScrollView>
  );
}
