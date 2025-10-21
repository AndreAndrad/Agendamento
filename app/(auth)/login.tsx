import { useState } from "react";
import {
  View,
  Text,
  TextInput,
  TouchableOpacity,
  StyleSheet,
  Alert,
  ActivityIndicator,
} from "react-native";
import { supabase } from "../../lib/supabase";
import { useRouter } from "expo-router";
import { styled } from "nativewind";

const StyledView = styled(View);
const StyledText = styled(Text);
const StyledTextInput = styled(TextInput);
const StyledTouchableOpacity = styled(TouchableOpacity);

export default function LoginScreen() {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [loading, setLoading] = useState(false);
  const router = useRouter();

  const handleLogin = async () => {
    setLoading(true);
    const { error } = await supabase.auth.signInWithPassword({
      email,
      password,
    });

    if (error) {
      Alert.alert("Erro no Login", error.message);
    } else {
      // The auth context will redirect
    }
    setLoading(false);
  };

  return (
    <StyledView className="flex-1 justify-center items-center bg-light p-8">
      <StyledView className="w-full max-w-sm">
        <StyledText className="text-4xl font-bold text-primary text-center mb-8">
          Agendamento Inteligente
        </StyledText>
        <StyledTextInput
          className="w-full bg-white border border-gray-200 rounded-lg p-4 mb-4 text-lg text-primary"
          placeholder="Email"
          placeholderTextColor="#9CA3AF"
          value={email}
          onChangeText={setEmail}
          autoCapitalize="none"
          keyboardType="email-address"
        />
        <StyledTextInput
          className="w-full bg-white border border-gray-200 rounded-lg p-4 mb-6 text-lg text-primary"
          placeholder="Senha"
          placeholderTextColor="#9CA3AF"
          value={password}
          onChangeText={setPassword}
          secureTextEntry
        />
        <StyledTouchableOpacity
          className="w-full bg-secondary rounded-lg p-4 flex-row justify-center items-center"
          onPress={handleLogin}
          disabled={loading}
        >
          {loading ? (
            <ActivityIndicator color="#FFFFFF" />
          ) : (
            <StyledText className="text-white text-lg font-bold">
              Entrar
            </StyledText>
          )}
        </StyledTouchableOpacity>
      </StyledView>
    </StyledView>
  );
}
