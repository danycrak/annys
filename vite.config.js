import { createHash } from 'node:crypto'
import { readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath, URL } from 'node:url'
import react from '@vitejs/plugin-react'
import { defineConfig, loadEnv } from 'vite'

/**
 * PWA (Fase 12): al terminar el build completa dist/sw.js con
 *  - la versión (huella de los archivos generados: cambia solo si cambia la app),
 *  - la lista de archivos de la app que se guardan al instalar,
 *  - el origen de Supabase (para reconocer las fotos públicas del catálogo).
 * No agrega dependencias.
 */
function annysServiceWorker(origenSupabase) {
  let salida = 'dist'
  return {
    name: 'annys-service-worker',
    apply: 'build',
    configResolved(config) {
      salida = config.build.outDir
    },
    closeBundle() {
      const assets = readdirSync(join(salida, 'assets'))
        .filter((f) => /\.(js|css|woff2)$/.test(f))
        .sort()
        .map((f) => `/assets/${f}`)
      const archivos = [...assets, '/manifest.webmanifest', '/icons/icon-192.png', '/icons/maskable-192.png']
      const indexHtml = readFileSync(join(salida, 'index.html'), 'utf8')
      const version = createHash('sha256').update(archivos.join('\n') + indexHtml).digest('hex').slice(0, 12)
      const rutaSw = join(salida, 'sw.js')
      const sw = readFileSync(rutaSw, 'utf8')
        .replace('__ANNYS_VERSION__', version)
        .replace('self.__ANNYS_ARCHIVOS__ ?? []', JSON.stringify(archivos))
        .replace('__ANNYS_SUPABASE__', origenSupabase)
      if (sw.includes('__ANNYS_')) throw new Error('sw.js: quedó un marcador sin reemplazar')
      writeFileSync(rutaSw, sw)
    },
  }
}

const origen = (url) => {
  try {
    return new URL(url).origin
  } catch {
    return ''
  }
}

// https://vite.dev/config/
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), 'VITE_')
  return {
    plugins: [react(), annysServiceWorker(origen(env.VITE_SUPABASE_URL ?? process.env.VITE_SUPABASE_URL))],
    resolve: {
      alias: {
        // Permite importar con "@/components/..." en lugar de rutas relativas largas.
        '@': fileURLToPath(new URL('./src', import.meta.url)),
      },
    },
    build: {
      rolldownOptions: {
        output: {
          // Separa las librerías grandes para que el navegador las guarde en caché aparte.
          codeSplitting: {
            groups: [
              { name: 'supabase', test: /node_modules[\\/]@supabase/ },
              { name: 'react', test: /node_modules[\\/](react|react-dom|react-router|react-router-dom|scheduler)[\\/]/ },
            ],
          },
        },
      },
    },
  }
})
