// Rutas de la aplicación en un solo lugar para no repetir cadenas.
export const PATHS = {
  // Públicas
  inicio: '/',
  catalogo: '/catalogo',
  producto: '/producto/:id',
  guiaEstilo: '/guia-de-estilo', // interna: no aparece en el menú público
  diagnostico: '/diagnostico', // interna: no aparece en el menú público
  // Acceso
  login: '/login',
  recuperarPassword: '/recuperar-password',
  restablecerPassword: '/restablecer-password',
  accesoDenegado: '/acceso-denegado',
  cuentaInactiva: '/cuenta-inactiva',
  // Privadas
  admin: '/admin',
  equipo: '/admin/equipo',
  categorias: '/admin/categorias',
  seller: '/seller',
  productos: '/panel/productos',
  nuevoProducto: '/panel/productos/nuevo',
  editarProducto: '/panel/productos/:id',
  inventario: '/panel/inventario',
  ventas: '/panel/ventas',
  nuevaVenta: '/panel/ventas/nueva',
  detalleVenta: '/panel/ventas/:id',
  gastos: '/panel/gastos',
  informes: '/panel/informes',
  informesProductos: '/panel/informes/productos',
  informesVendedores: '/admin/informes/vendedores',
  cierres: '/panel/cierres',
  annysAI: '/panel/ia',
  detalleCierre: '/panel/cierres/:id',
  perfil: '/perfil',
}

/** Panel de inicio según el rol leído de profiles. */
export function panelPorRol(role) {
  return role === 'admin' ? PATHS.admin : PATHS.seller
}

export const rutaProducto = (id) => `/producto/${id}`
export const rutaEditarProducto = (id) => `/panel/productos/${id}`
export const rutaVenta = (id) => `/panel/ventas/${id}`
export const rutaCierre = (id) => `/panel/cierres/${id}`

/** Enlace al catálogo con filtros (solo incluye los que tienen valor). */
export function rutaCatalogo({ q, categoria, vendedor, orden } = {}) {
  const params = new URLSearchParams()
  if (q) params.set('q', q)
  if (categoria) params.set('categoria', categoria)
  if (vendedor) params.set('vendedor', vendedor)
  if (orden && orden !== 'novedades') params.set('orden', orden)
  const texto = params.toString()
  return texto ? `${PATHS.catalogo}?${texto}` : PATHS.catalogo
}
