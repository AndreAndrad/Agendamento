import { View, Text, ScrollView, ActivityIndicator, TouchableOpacity } from "react-native";
import { styled } from "nativewind";
import { useAuth } from "../../context/AuthContext";
import { Users, Calendar, DollarSign, Briefcase } from "lucide-react-native";
import { Link } from "expo-router";

const StyledView = styled(View);
const StyledText = styled(Text);
const StyledTouchableOpacity = styled(TouchableOpacity);

const StatCard = ({ icon, label, value, color }) => (
  <StyledView className="flex-1 bg-white p-4 rounded-lg shadow-md items-center mx-2">
    {icon}
    <StyledText className="text-lg font-semibold mt-2" style={{ color }}>
      {value}
    </StyledText>
    <StyledText className="text-gray-500 text-sm">{label}</StyledText>
  </StyledView>
);

const AdminDashboard = () => (
  <StyledView>
    <StyledView className="flex-row justify-between p-4">
      <StatCard
        icon={<Calendar color="#3B82F6" size={24} />}
        label="Agendamentos Hoje"
        value="12"
        color="#3B82F6"
      />
      <StatCard
        icon={<DollarSign color="#10B981" size={24} />}
        label="Faturamento Mês"
        value="R$ 7.850"
        color="#10B981"
      />
    </StyledView>
    <StyledView className="p-4">
      <StyledText className="text-xl font-bold text-primary mb-4">
        Ações Rápidas
      </StyledText>
      <StyledView className="flex-row flex-wrap -m-2">
        <StyledView className="w-1/2 p-2">
          <Link href="/manage-users" asChild>
            <StyledTouchableOpacity className="bg-secondary aspect-square rounded-lg items-center justify-center p-4">
              <>
                <Users size={24} color="#fff" />
                <StyledText className="text-white text-center font-semibold mt-2">
                  Gerenciar Usuários
                </StyledText>
              </>
            </StyledTouchableOpacity>
          </Link>
        </StyledView>
        <StyledView className="w-1/2 p-2">
          <StyledTouchableOpacity className="bg-secondary aspect-square rounded-lg items-center justify-center p-4">
            <>
              <Briefcase size={24} color="#fff" />
              <StyledText className="text-white text-center font-semibold mt-2">
                Gerenciar Prestadores
              </StyledText>
            </>
          </StyledTouchableOpacity>
        </StyledView>
        <StyledView className="w-1/2 p-2">
          <StyledTouchableOpacity className="bg-secondary aspect-square rounded-lg items-center justify-center p-4">
            <>
              <Calendar size={24} color="#fff" />
              <StyledText className="text-white text-center font-semibold mt-2">
                Ver Agendamentos
              </StyledText>
            </>
          </StyledTouchableOpacity>
        </StyledView>
      </StyledView>
    </StyledView>
  </StyledView>
);

const UserDashboard = () => (
  <StyledView className="p-4">
    <StyledText className="text-xl font-bold text-primary mb-4">
      Meus Próximos Agendamentos
    </StyledText>
    <StyledView className="bg-white p-4 rounded-lg shadow-md">
      <StyledText className="text-gray-500">
        Você não tem agendamentos futuros.
      </StyledText>
    </StyledView>
  </StyledView>
);

export default function Dashboard() {
  const { profile, loading } = useAuth();

  if (loading) {
    return (
      <StyledView className="flex-1 justify-center items-center bg-light">
        <ActivityIndicator size="large" color="#4F46E5" />
      </StyledView>
    );
  }

  const renderDashboard = () => {
    switch (profile?.role) {
      case "admin":
        return <AdminDashboard />;
      case "provider":
        // Placeholder for provider dashboard
        return <UserDashboard />;
      case "user":
        return <UserDashboard />;
      default:
        return (
          <StyledView className="p-4">
            <StyledText>Carregando perfil...</StyledText>
          </StyledView>
        );
    }
  };

  return <ScrollView className="flex-1 bg-light">{renderDashboard()}</ScrollView>;
}
