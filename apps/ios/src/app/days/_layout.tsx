import { Stack } from 'expo-router';

/** Keeps the day list underneath when a link opens one day directly. */
export const unstable_settings = { anchor: 'index' };

export default function DaysLayout() {
  return (
    <Stack>
      <Stack.Screen name="index" options={{ title: 'Daily plans', headerLargeTitleEnabled: true }} />
      <Stack.Screen name="[date]" options={{ title: '' }} />
    </Stack>
  );
}
