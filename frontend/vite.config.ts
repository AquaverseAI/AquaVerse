import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import path from 'path';
import { rm } from 'node:fs/promises';

export default defineConfig({
  plugins: [
    react(),
    {
      // The mock server belongs to development. It must not reach a release.
      name: 'drop-mock-worker',
      apply: 'build',
      closeBundle: () => rm(path.resolve(__dirname, 'dist/mockServiceWorker.js'), { force: true }),
    },
  ],
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
  server: {
    port: 5173,
    open: true,
    proxy: {
      '/v1': {
        target: process.env.API_PORT ? `http://localhost:${process.env.API_PORT}` : 'http://localhost:8000',
        changeOrigin: true,
      },
    },
  },
});
