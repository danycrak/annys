import {
  Boxes,
  CalendarCheck,
  ChartColumn,
  LayoutDashboard,
  PackageSearch,
  Receipt,
  ShieldCheck,
  Sparkles,
  Store,
  Tags,
  UserRound,
  Users,
  Wallet,
} from 'lucide-react'
import { IA_ACTIVA } from '@/config/funciones.js'
import { PATHS } from '@/routes/paths.js'

/**
 * Menú del panel según el rol. Solo decide qué se MUESTRA: los permisos reales
 * están en ProtectedRoute (rutas) y en RLS (datos).
 */
export function gruposPanel(role) {
  const esAdmin = role === 'admin'
  const grupos = []

  if (esAdmin) {
    grupos.push({
      titulo: 'Administración',
      enlaces: [
        { to: PATHS.admin, texto: 'Panel administrativo', corto: 'Inicio', icono: ShieldCheck },
        { to: PATHS.categorias, texto: 'Categorías', icono: Tags },
        { to: PATHS.equipo, texto: 'Equipo', icono: Users },
      ],
    })
  }

  grupos.push({
    titulo: esAdmin ? 'Operación' : 'Mi negocio',
    enlaces: [
      {
        to: PATHS.seller,
        texto: esAdmin ? 'Mi tienda' : 'Mi panel',
        corto: esAdmin ? 'Mi tienda' : 'Inicio',
        icono: LayoutDashboard,
      },
      { to: PATHS.productos, texto: esAdmin ? 'Productos' : 'Mis productos', corto: 'Productos', icono: Boxes },
      { to: PATHS.inventario, texto: 'Inventario', icono: PackageSearch },
      { to: PATHS.ventas, texto: 'Ventas', icono: Receipt },
      { to: PATHS.gastos, texto: 'Gastos', icono: Wallet },
      { to: PATHS.informes, texto: 'Informes', icono: ChartColumn },
      { to: PATHS.cierres, texto: 'Cierres mensuales', corto: 'Cierres', icono: CalendarCheck },
      ...(IA_ACTIVA ? [{ to: PATHS.annysAI, texto: 'ANNYS AI', icono: Sparkles }] : []),
    ],
  })

  grupos.push({
    titulo: 'Cuenta',
    enlaces: [
      { to: PATHS.perfil, texto: 'Mi perfil', icono: UserRound },
      { to: PATHS.inicio, texto: 'Ver la tienda', icono: Store, publica: true },
    ],
  })

  return grupos
}

/** Accesos de la barra inferior en celulares (4 + botón "Menú"). */
export function enlacesMovil(role) {
  const todos = gruposPanel(role).flatMap((g) => g.enlaces)
  const rutas =
    role === 'admin'
      ? [PATHS.admin, PATHS.productos, PATHS.ventas, PATHS.informes]
      : [PATHS.seller, PATHS.productos, PATHS.ventas, PATHS.informes]
  return rutas.map((r) => todos.find((e) => e.to === r))
}
