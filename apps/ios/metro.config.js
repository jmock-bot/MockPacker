const path = require('node:path');
const { getDefaultConfig } = require('expo/metro-config');

const config = getDefaultConfig(__dirname);

// This app has its own lockfile, outside the root npm workspace, so the web
// app can stay on React 18 and Netlify never installs Expo. Metro therefore
// has to be told about the shared package.
config.watchFolders = [...config.watchFolders, path.resolve(__dirname, '../../packages/core')];

module.exports = config;
