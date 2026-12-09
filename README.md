# ANNYS · Tu bazar online

Tienda online multivendedor: tecnología, bolsos y accesorios, y joyería en una sola plataforma.
Los clientes consultan el catálogo sin registrarse y contactan al vendedor por WhatsApp; cada
vendedor administra sus productos, inventario, ventas, gastos y reportes.

> Estado: **fase 2 de 12** (base de datos y backend en Supabase).

## Tecnologías

- **Frontend:** React 19, Vite 8, JavaScript, React Router 7, CSS con variables, Lucide React
- **Backend:** Supabase (PostgreSQL, Auth, Storage, RLS) · cliente `@supabase/supabase-js`
- **Publicación:** Vercel · **Móvil (futuro):** Capacitor para Android
- **Control de versiones:** Git y GitHub

## Requisitos

- Node.js **20.19 o superior** (recomendado: la versión LTS actual). Compruébalo con `node -v`.
- npm (viene con Node.js) y Git.

## Instalación y ejecución local

En la terminal de Visual Studio Code, dentro de la carpeta del proyecto:

```bash
npm install      # instala las dependencias (solo la primera vez o si cambia package.json)
npm run dev      # inicia el servidor de desarrollo en http://localhost:5173
```

Otros comandos:

```bash
npm run build    # genera la versión de producción en dist/
npm run preview  # sirve la carpeta dist/ para probarla
npm run lint     # revisa el código con oxlint
```

## Variables de entorno

Copia `.env.example` como `.env.local` y completa la URL y la clave **anon/publishable** de tu
proyecto de Supabase. **Nunca** subas `.env.local` a GitHub (ya está excluido en `.gitignore`) y
nunca uses la clave `service_role` en el frontend.

## Base de datos

Todo lo de Supabase (migraciones, datos iniciales, pruebas, ERD) está en [`supabase/`](supabase/README.md).

## Estructura

```
src/
├── assets/brand/   Logo oficial
├── components/     layout/, ui/, products/
├── config/         Marca, variables de entorno, constantes del catálogo
├── context/        Estado global (próximas fases)
├── hooks/          Hooks propios
├── layouts/        Layouts de página
├── pages/          Páginas (una por ruta)
├── routes/         Rutas de la aplicación
├── lib/            Cliente de Supabase
├── services/       Acceso a datos (usa lib/supabase.js)
├── styles/         Tokens de diseño y estilos globales
└── utils/          Funciones auxiliares
```

## Documentación

- [BRAND.md](BRAND.md): identidad visual
- [ARQUITECTURA.md](ARQUITECTURA.md): arquitectura técnica
- [REQUERIMIENTOS.md](REQUERIMIENTOS.md): requerimientos del sistema
- [AVANCE.md](AVANCE.md): registro de avance por fases
- [supabase/README.md](supabase/README.md): configuración de la base de datos
- [supabase/ERD.md](supabase/ERD.md): modelo de datos

## Rutas disponibles

| Ruta | Descripción |
|---|---|
| `/` | Página de inicio |
| `/guia-de-estilo` | Vista de colores, tipografías, botones, tarjetas y formularios |
| `/diagnostico` | Comprueba la conexión con Supabase y que los datos privados estén protegidos |
