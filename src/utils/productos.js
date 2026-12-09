// Opciones de la lista de productos del panel (filtro de estado y orden).

export const ESTADOS_PRODUCTO = [
  { valor: 'todos', texto: 'Todos' },
  { valor: 'activos', texto: 'Activos (publicados)' },
  { valor: 'inactivos', texto: 'Inactivos' },
  { valor: 'stock-bajo', texto: 'Stock bajo' },
  { valor: 'agotados', texto: 'Agotados' },
]

export const ORDENES_PRODUCTO = [
  { valor: 'nombre', texto: 'Nombre (A–Z)', comparar: (a, b) => a.nombre.localeCompare(b.nombre, 'es') },
  { valor: 'recientes', texto: 'Más recientes', comparar: (a, b) => String(b.creado).localeCompare(String(a.creado)) },
  { valor: 'precio-asc', texto: 'Precio: menor a mayor', comparar: (a, b) => a.precio - b.precio },
  { valor: 'precio-desc', texto: 'Precio: mayor a menor', comparar: (a, b) => b.precio - a.precio },
  { valor: 'stock-asc', texto: 'Menos stock primero', comparar: (a, b) => a.stock - b.stock },
]
