import type { ExpoConfig } from 'expo/config';

/*
 * PLACEHOLDERS, not final decisions. Apple rejects com.example identifiers for
 * distribution, so a store build cannot ship with this one by accident.
 */
const BUNDLE_ID = 'com.example.mockpacker.dev';
const URL_SCHEME = 'mockpacker-dev';
/** The lowest version Expo SDK 58 supports. It can be raised later. */
const MINIMUM_IOS = '16.4';

const config: ExpoConfig = {
  name: 'MockPacker Dev',
  slug: 'mockpacker',
  version: '0.1.0',
  platforms: ['ios'],
  orientation: 'portrait',
  userInterfaceStyle: 'automatic',
  scheme: URL_SCHEME,
  // The web app's 512px icon. App Store builds need a 1024px master.
  icon: './assets/icon.png',
  ios: {
    bundleIdentifier: BUNDLE_ID,
    deploymentTarget: MINIMUM_IOS,
    supportsTablet: false,
  },
  plugins: [
    'expo-router',
    ['expo-splash-screen', { backgroundColor: '#F7F2E9', dark: { backgroundColor: '#121211' } }],
  ],
  experiments: { typedRoutes: true },
};

export default config;
