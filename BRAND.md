# BRAND.md · Guía de identidad visual de ANNYS

> Fuente de verdad visual. Los valores de esta guía están implementados en
> `src/styles/variables.css` y se pueden ver en la página `/guia-de-estilo`.

## 1. Marca

| Elemento | Valor |
|---|---|
| Nombre comercial | **ANNYS** |
| Eslogan en textos de la web | **Tu bazar online** (posesivo, sin tilde) |
| Eslogan en el logo | "TÚ BAZAR ONLINE" (se respeta tal como está en el logo original) |
| Personalidad | Moderna, elegante, femenina, comercial y limpia. Transmite confianza y orden, sin verse infantil ni recargada. |

## 2. Análisis del logo original

Archivo: `src/assets/brand/logo-annys.jpeg` (JPEG, 1254 × 1254 px, fondo blanco).

| Elemento | Descripción |
|---|---|
| Nombre "Annys" | Caligrafía manuscrita negra, trazo fino y largo. Es imagen, no una fuente. |
| Pincelada | Brochazo horizontal rosa pastel detrás del nombre. Es el color dominante. |
| Bolsa de compras | Bolsa rosa con corazón blanco y tres líneas de movimiento (compra rápida). |
| Destellos | Dos estrellas de cuatro puntas rosa, arriba a la derecha. |
| Eslogan | "TÚ BAZAR ONLINE" en sans-serif geométrica, mayúsculas, espaciado amplio. |
| Remate | Corazón pequeño entre dos líneas rosas. |
| Marco | Doble círculo negro trazado a mano. |

Los colores se midieron promediando píxeles de cada elemento del archivo original (no a ojo).

## 3. Paleta de colores

### Colores de marca (medidos en el logo)

| Token CSS | HEX | Origen en el logo | Uso en la interfaz |
|---|---|---|---|
| `--color-rosa-pastel` | `#FCC0E4` | Pincelada | Color principal: fondos destacados, íconos de categoría, detalles |
| `--color-rosa-bolsa` | `#FBA3C0` | Bolsa y líneas | Decoración, ilustraciones, bordes de acento |
| `--color-rosa-destello` | `#F98DC8` | Destellos | Acentos puntuales (insignias, "nuevo") |
| `--color-negro` | `#111111` | Letras y círculo | Texto principal, botón secundario, pie de página |
| `--color-blanco` | `#FFFFFF` | Fondo | Superficies, tarjetas |

### Colores derivados para la interfaz

| Token CSS | HEX | Uso |
|---|---|---|
| `--color-rosa-profundo` | `#B0306E` | Botón principal, enlaces, foco |
| `--color-rosa-profundo-hover` | `#9C2A61` | Hover del botón principal y enlaces |
| `--color-rosa-suave` | `#FDE7F3` | Fondos de sección, hover suave |
| `--color-rosa-fondo` | `#FFFBFD` | Fondo general de la página |
| `--color-texto-secundario` | `#4A4A4A` | Párrafos secundarios |
| `--color-texto-tenue` | `#6B6B6B` | Ayudas, metadatos |
| `--color-borde` | `#EADDE5` | Bordes de tarjetas |
| `--color-borde-fuerte` | `#CFC2CA` | Bordes de campos de formulario |

### Estados

| Token CSS | HEX | Uso |
|---|---|---|
| `--color-exito` | `#1E7A4C` | Disponible, guardado correcto |
| `--color-aviso` | `#8A5A00` | Pocas existencias |
| `--color-error` | `#B3261E` | Errores, agotado |
| `--color-info` | `#1F5FA8` | Mensajes informativos |
| `--color-whatsapp` | `#0E7A3E` | Botón "Consultar por WhatsApp" |

### Contraste (WCAG 2.1, mínimo 4.5:1 para texto normal)

| Combinación | Relación | Resultado |
|---|---|---|
| Blanco sobre rosa pastel `#FCC0E4` | 1.52:1 | ❌ No usar para texto |
| Negro `#111111` sobre rosa pastel | 12.41:1 | ✅ |
| Blanco sobre rosa profundo `#B0306E` | 6.01:1 | ✅ |
| Rosa profundo sobre blanco (enlaces) | 6.01:1 | ✅ |
| Blanco sobre negro | 18.88:1 | ✅ |
| Blanco sobre verde WhatsApp oficial `#25D366` | 1.98:1 | ❌ Por eso se usa `#0E7A3E` |
| Blanco sobre `#0E7A3E` | 5.42:1 | ✅ |

**Regla:** el rosa pastel es para fondos y acentos, nunca para texto ni para botones con letra blanca.

## 4. Tipografías

Auto-alojadas con `@fontsource` (no dependen de Google Fonts al cargar, sirven sin conexión en la app Android).

| Rol | Fuente | Pesos | Uso |
|---|---|---|---|
| Títulos y precios | **Poppins** | 500, 600, 700 | Geométrica, conecta con el eslogan del logo |
| Interfaz | **Inter** | 400, 500, 600 | Textos, botones, formularios, tablas del panel |
| Acento decorativo | **Great Vibes** | 400 | Frases cortas ("Gracias por tu compra"). Nunca en párrafos, botones ni formularios |

El nombre **ANNYS** nunca se escribe con una fuente manuscrita para imitar el logo: siempre se usa la imagen original.

## 5. Uso del logo

- Usar siempre el archivo original o sus versiones redimensionadas (`logo-annys-640.webp`, íconos en `public/icons/`). Nunca redibujarlo, recolorearlo, deformarlo ni separar sus elementos.
- Mostrarlo dentro de un círculo blanco (el archivo tiene fondo blanco), con sombra suave sobre fondos de color.
- Tamaño mínimo: 48 px de diámetro en el encabezado; 200 px o más en portadas.
- Espacio libre alrededor: al menos el 10 % de su diámetro.
- No colocarlo sobre fotografías recargadas ni sobre fondos oscuros sin el círculo blanco.
- Texto alternativo: "Logo de ANNYS – Tu bazar online".
- Pendiente: cuando exista una versión PNG transparente o SVG, reemplazar el JPEG en `src/assets/brand/` y regenerar los íconos.

## 6. Botones y enlaces

| Variante | Fondo | Texto | Cuándo |
|---|---|---|---|
| Primario | `#B0306E` (hover `#9C2A61`) | Blanco | Acción principal de la pantalla (una por vista) |
| Secundario | `#111111` | Blanco | Acciones importantes secundarias |
| Contorno | Transparente, borde negro (hover `#FDE7F3`) | Negro | Acciones terciarias, cancelar |
| WhatsApp | `#0E7A3E` (hover `#0B6533`) | Blanco | Contactar al vendedor |

- Forma de píldora (`border-radius: 999px`), alto mínimo 44 px (tamaño táctil), peso 600.
- Íconos de **Lucide React** a 18 px, a la izquierda del texto.
- Enlaces: `#B0306E`, subrayados, hover `#9C2A61`.
- Foco visible: anillo rosa profundo de 3 px en todos los elementos interactivos.

## 7. Tarjetas de producto

- Fondo blanco, borde `#EADDE5`, radio 16 px, sombra suave que crece al pasar el cursor.
- Imagen cuadrada (1:1) arriba; si falta, degradado rosa suave → rosa pastel.
- Insignia "Destacado" sobre la imagen; categoría en rosa profundo, en mayúsculas pequeñas, encima del nombre.
- Nombre en Poppins (máx. 2 líneas), vendedor en gris tenue, precio en Poppins 700 grande.
- Estado: "Disponible" en verde. Desde la Fase 4 los agotados no se muestran en el catálogo público.
- Botón "Consultar" (WhatsApp) a todo el ancho; si el vendedor no tiene WhatsApp, un aviso en su lugar.
- **Nunca** muestra el costo de adquisición.

## 8. Formularios

- Etiqueta siempre visible encima del campo (no solo placeholder), en 14 px y peso 600.
- Campo de 44 px de alto, borde `#CFC2CA`, radio 8 px, fondo blanco.
- Foco: borde rosa profundo + anillo `--foco`.
- Error: borde y mensaje en `#B3261E`, mensaje bajo el campo con `role="alert"`.
- Texto de ayuda en gris tenue bajo el campo.
- Ancho máximo recomendado del formulario: 480 px (simple) o 2 columnas en escritorio para formularios largos.

## 9. Diseño adaptable

- Enfoque **mobile first**. Puntos de quiebre (Fase 4): 640 px (grillas), 900 px (cabecera con buscador y
  detalle en 2 columnas), 1024 px (menú lateral fijo del panel).
- Contenedor máximo de 1200 px con márgenes laterales de 16 px (móvil) y 32 px (escritorio).
- Grilla de productos: 2 columnas en celular, 3 en tablet y 4 en escritorio.
- En móvil el menú público se colapsa en un botón; el panel usa una barra inferior con 4 accesos y "Menú".
- Tokens añadidos en la Fase 4 (superficies, fondos de estado, capas, alto táctil): ver `DOCUMENTACION_UI_UX.md`.
- Se respeta `prefers-reduced-motion`.
