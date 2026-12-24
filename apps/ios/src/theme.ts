import { useColorScheme, type TextStyle } from 'react-native';

/** The web app's design tokens (src/index.css) for light and dark mode. */
const light = {
  accent: '#0B6E6E', // means "you can tap this" and nothing else
  onAccent: '#FFFFFF',
  canvas: '#F7F2E9',
  surface: '#FFFFFF',
  surfaceAlt: '#F4F2ED',
  border: '#E4E1D9',
  text: '#1A1A17',
  textMuted: '#5C5B54',
  success: '#1F6A2F',
  warning: '#8F5100',
  danger: '#B22E23',
};

const dark: typeof light = {
  accent: '#4FB0B0',
  onAccent: '#0F1A1A',
  canvas: '#121211',
  surface: '#1B1A18',
  surfaceAlt: '#232220',
  border: '#2F2E2A',
  text: '#EDEDEA',
  textMuted: '#9B998F',
  success: '#6FCF73',
  warning: '#E0A33A',
  danger: '#E5736B',
};

export type Color = keyof typeof light;

export const useTheme = () => (useColorScheme() === 'dark' ? dark : light);

/** Four sizes only, as on the web. All of them scale with Dynamic Type. */
export const type = {
  display: { fontSize: 48, fontWeight: '700', letterSpacing: -1.4 },
  body: { fontSize: 17 },
  label: { fontSize: 15, fontWeight: '600' },
  caption: { fontSize: 13, fontWeight: '500' },
} satisfies Record<string, TextStyle>;

export const radius = { chip: 10, card: 20 };
/** Apple's minimum touch target. */
export const TAP = 44;
