# Inventario · Fase 6

## Regla principal

El stock **solo cambia con movimientos**. Nadie (ni el admin) puede escribir la columna `stock` directamente:
la función `adjust_inventory` bloquea la fila del producto (`FOR UPDATE`), calcula el nuevo stock, impide que
quede negativo y guarda el movimiento en la misma transacción. Dos personas registrando a la vez no pueden
dejar el stock en negativo (verificado: 3 salidas simultáneas de 1 unidad con stock 2 → 2 aceptadas, 1 rechazada).

## Operaciones en pantalla

| Operación | Tipo en la base | Cantidad | Motivo |
|---|---|---|---|
| Stock inicial (al crear el producto) | `entry` (lo registra el trigger `log_initial_stock`) | Unidades iniciales | Automático |
| Entrada de mercancía (ajuste positivo) | `entry` | Unidades que entran | Opcional |
| Salida (ajuste negativo: daño, pérdida, muestra) | `exit` | Unidades que salen (no más que el stock) | **Obligatorio** (3 a 300 caracteres) |
| Corrección por conteo (justificada) | `adjustment` | Unidades contadas (sube o baja) | **Obligatorio** |
| Venta / devolución | `sale` / `return` | Las registran las funciones de ventas | Fase 7 |

## Qué guarda cada movimiento

Producto, vendedor (dueño del producto), tipo, cantidad, stock anterior, stock resultante, fecha,
**responsable** (`created_by`, lo pone la base con el usuario de la sesión: nuevo en la Fase 6) y motivo.

## Historial de solo lectura

Nadie puede editar ni borrar movimientos (sin permisos UPDATE/DELETE). Si alguien se equivoca, registra una
**corrección por conteo** con el motivo: el error y su corrección quedan visibles.

- Cada vendedora ve solo los movimientos de sus productos (RLS). Daniel ve todos, con la columna «Vendedor».
- Si el admin mueve el inventario de un producto de Any, el movimiento queda a nombre de Any (vendedor) con
  Daniel como responsable.

## Indicadores

| Indicador | Condición |
|---|---|
| Agotado (rojo) | stock = 0. No aparece en la tienda |
| Stock bajo (ámbar) | stock ≤ stock mínimo |
| Stock normal (verde) | stock > stock mínimo |

## Dónde se usa

- Ficha del producto, sección **Inventario**: botón «Registrar movimiento» e historial del producto.
- Lista de productos: botón **Inventario** en cada fila.
- **`/panel/inventario`**: resumen (unidades, valor a costo, stock bajo, agotados), filtro por producto, tipo y
  vendedor, historial completo y «Registrar movimiento» para el producto elegido.
