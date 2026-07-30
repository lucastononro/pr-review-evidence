import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// host: true + allowedHosts so the evidence container can reach the
// dev server via host.docker.internal.
export default defineConfig({
  plugins: [react()],
  server: { host: true, allowedHosts: ['host.docker.internal'] },
})
