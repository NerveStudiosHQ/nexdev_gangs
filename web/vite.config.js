import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// NUI is served from the resource http root, so use relative asset paths.
// Output goes to web/dist, which the fxmanifest references.
// Build target chrome103 keeps output compatible with FiveM's CEF build.
// CEF (FiveM NUI) can fail to load ES modules that carry the `crossorigin`
// attribute, so strip it from the emitted <script>/<link> tags.
const stripCrossorigin = {
  name: 'nexdev-strip-crossorigin',
  transformIndexHtml: (html) => html.replace(/ crossorigin/g, ''),
}

export default defineConfig({
  plugins: [react(), stripCrossorigin],
  base: './',
  build: {
    target: 'chrome103',
    cssTarget: 'chrome103',
    outDir: 'dist',
    emptyOutDir: true,
    assetsDir: 'assets',
    chunkSizeWarningLimit: 2000,
  },
})
