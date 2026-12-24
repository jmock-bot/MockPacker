import { DarkTheme, DefaultTheme, ThemeProvider } from 'expo-router';
import { NativeTabs } from 'expo-router/native-tabs';
import { useColorScheme } from 'react-native';
import { TripProvider } from '@/data/TripProvider';
import { useTheme } from '@/theme';

export default function RootLayout() {
  const theme = useTheme();
  const base = useColorScheme() === 'dark' ? DarkTheme : DefaultTheme;
  const colors = {
    ...base.colors,
    primary: theme.accent,
    background: theme.canvas,
    card: theme.surface,
    text: theme.text,
    border: theme.border,
  };
  return (
    <ThemeProvider value={{ ...base, colors }}>
      <TripProvider>
        <NativeTabs tintColor={theme.accent}>
          <NativeTabs.Trigger name="(home)">
            <NativeTabs.Trigger.Icon sf={{ default: 'house', selected: 'house.fill' }} />
            <NativeTabs.Trigger.Label>Home</NativeTabs.Trigger.Label>
          </NativeTabs.Trigger>
          <NativeTabs.Trigger name="packing">
            <NativeTabs.Trigger.Icon sf="checklist" />
            <NativeTabs.Trigger.Label>Packing</NativeTabs.Trigger.Label>
          </NativeTabs.Trigger>
          <NativeTabs.Trigger name="days">
            <NativeTabs.Trigger.Icon sf="calendar" />
            <NativeTabs.Trigger.Label>Days</NativeTabs.Trigger.Label>
          </NativeTabs.Trigger>
        </NativeTabs>
      </TripProvider>
    </ThemeProvider>
  );
}
