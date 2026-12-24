import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { securityHeaders } from './build/securityHeaders';

export default defineConfig({
  plugins: [react(), securityHeaders()],
  server: {
    port: 5173,
  },
  build: {
    outDir: 'dist',
    sourcemap: false,
  },
});
