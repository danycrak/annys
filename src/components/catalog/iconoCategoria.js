import {
  Baby,
  Backpack,
  BookOpen,
  Car,
  Cpu,
  Dumbbell,
  Flower2,
  Footprints,
  Gem,
  Gift,
  Glasses,
  Headphones,
  Heart,
  House,
  LayoutGrid,
  Palette,
  PawPrint,
  Shirt,
  ShoppingBag,
  Smartphone,
  Sparkles,
  Star,
  Utensils,
  Watch,
} from 'lucide-react'

/**
 * Iconos que se pueden elegir para una categoría. Es solo la lista de dibujos disponibles:
 * las categorías en sí viven en la base de datos (columna categories.icon guarda el "valor").
 */
export const ICONOS_CATEGORIA = [
  { valor: 'cpu', texto: 'Tecnología', Icono: Cpu },
  { valor: 'smartphone', texto: 'Celular', Icono: Smartphone },
  { valor: 'headphones', texto: 'Audífonos', Icono: Headphones },
  { valor: 'shopping-bag', texto: 'Bolso', Icono: ShoppingBag },
  { valor: 'backpack', texto: 'Mochila', Icono: Backpack },
  { valor: 'gem', texto: 'Joya', Icono: Gem },
  { valor: 'watch', texto: 'Reloj', Icono: Watch },
  { valor: 'glasses', texto: 'Gafas', Icono: Glasses },
  { valor: 'shirt', texto: 'Ropa', Icono: Shirt },
  { valor: 'footprints', texto: 'Calzado', Icono: Footprints },
  { valor: 'sparkles', texto: 'Accesorios', Icono: Sparkles },
  { valor: 'heart', texto: 'Belleza', Icono: Heart },
  { valor: 'house', texto: 'Hogar', Icono: House },
  { valor: 'utensils', texto: 'Cocina', Icono: Utensils },
  { valor: 'gift', texto: 'Regalos', Icono: Gift },
  { valor: 'baby', texto: 'Bebés', Icono: Baby },
  { valor: 'dumbbell', texto: 'Deporte', Icono: Dumbbell },
  { valor: 'book-open', texto: 'Libros', Icono: BookOpen },
  { valor: 'palette', texto: 'Arte', Icono: Palette },
  { valor: 'paw-print', texto: 'Mascotas', Icono: PawPrint },
  { valor: 'car', texto: 'Vehículos', Icono: Car },
  { valor: 'flower-2', texto: 'Plantas', Icono: Flower2 },
  { valor: 'star', texto: 'Especial', Icono: Star },
  { valor: 'layout-grid', texto: 'General', Icono: LayoutGrid },
]

const POR_VALOR = Object.fromEntries(ICONOS_CATEGORIA.map((i) => [i.valor, i.Icono]))
const POR_PALABRA = [
  [/tecno|electr|celular|audio/i, Cpu],
  [/joy|anillo|collar|arete/i, Gem],
  [/bols|mochil|carter/i, ShoppingBag],
  [/reloj/i, Watch],
  [/ropa|prenda/i, Shirt],
  [/acceso/i, Sparkles],
]

/** Icono de una categoría: el elegido; si no hay, uno por palabras del nombre; si no, genérico. */
export function iconoCategoria(categoria) {
  const clave = String(categoria?.icon ?? '').toLowerCase()
  if (POR_VALOR[clave]) return POR_VALOR[clave]
  return POR_PALABRA.find(([re]) => re.test(categoria?.name ?? ''))?.[1] ?? LayoutGrid
}
