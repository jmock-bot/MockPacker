import { Stack } from 'expo-router';

export default function PackingLayout() {
  return (
    <Stack screenOptions={{ headerLargeTitleEnabled: true }}>
      <Stack.Screen name="index" options={{ title: 'Packing' }} />
    </Stack>
  );
}
