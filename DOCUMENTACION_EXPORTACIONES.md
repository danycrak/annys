# Exportaciones (Fase 9)

## 1. CSV

El archivo se genera en el navegador (`src/utils/csv.js`) **solo con los datos que la persona ya está viendo**.
Esos datos ya llegaron filtrados por la RLS y por las funciones de informe, así que un vendedor nunca exporta datos de otro.

| Dónde | Archivo | Contenido |
|---|---|---|
| Informes → Resumen → Exportar CSV | `annys-resumen-<alcance>-<desde>_<hasta>.csv` | Concepto;Valor: todas las métricas del periodo |
| Informes → Resumen → Evolución → CSV | `annys-serie-diaria-…` o `serie-mensual-…` | Fecha, ventas netas, costo, ganancia, cobrado, gastos y número de ventas |
| Informes → Productos → Exportar CSV | `annys-productos-<vista>-…` | La lista de la vista elegida, con unidades, ingreso, costo, ganancia, stock, precios y última venta. La columna "Vendedor" solo aparece para el admin |
| Informes → Vendedores → Exportar CSV | `annys-vendedores-…` | Una fila por vendedor (solo admin) |
| Detalle de un cierre → CSV | `annys-cierre-<AAAA-MM>-<vendedor>.csv` | Cifras guardadas del cierre y productos vendidos |

Formato, pensado para Excel en español:

- Separador `;`.
- Coma decimal.
- BOM UTF-8, para que se vean bien las tildes.
- Saltos de línea CRLF.
- Un texto que empieza con `=`, `+`, `-` o `@` se antepone con `'`, para evitar fórmulas inyectadas.

## 2. Informe imprimible y PDF

- Los botones **Imprimir / PDF** del resumen y del cierre abren la impresión del navegador. Para obtener el PDF, elige "Guardar como PDF".
- La hoja `@media print` oculta el menú, los filtros y los botones.
- Mantiene los colores de los gráficos.
- Evita cortar los bloques entre páginas.
- El detalle del cierre añade la cabecera "ANNYS – Tu bazar online · Informe de cierre mensual · impreso el …".
- No se añadió ninguna librería de PDF.
