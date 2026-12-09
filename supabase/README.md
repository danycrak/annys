# supabase/ · Base de datos y backend de ANNYS

> **Estado (7-dic-2026):** la base de producción ya existía (creada desde el SQL Editor).
> Se auditó sin recrear nada (ver `AUDITORIA_FASE_2.md` en la raíz) y las correcciones se
> entregan como migraciones **incrementales**. Mi diseño inicial quedó archivado y **no se usa**.

```
supabase/
├── migrations/                      Línea base (ya aplicada) + 9 correcciones incrementales
├── auditoria/
│   ├── 01_inspeccion_solo_lectura.sql   Consulta de inventario de la base (no cambia nada)
│   ├── resultado_inspeccion.json        Resultado que exportaste el 7-dic-2026
│   └── 02_aplicar_correcciones_fase2.sql Las 9 correcciones + categorías, en un solo archivo
├── tests/
│   ├── 01_pruebas_fase2.sql         83 pruebas (RLS, ventas, stock, historial…); se revierten solas
│   └── 00_local_storage_stub.sql    Solo para pruebas locales. NO ejecutar en Supabase
├── _archivo/diseno_inicial_no_aplicado/   Diseño del 6-dic. NUNCA ejecutar
├── seed.sql                         Categorías iniciales + WhatsApp (opcional)
├── ERD.md                           Diagrama y reglas de la estructura REAL
└── README.md                        Este archivo
```

## Migraciones

| Migración | Problema | Contenido |
|---|---|---|
| `20261207090000_linea_base_estructura_existente` | P18 | Estructura real de producción. **Ya aplicada: no ejecutar allí** |
| `20261207100000_updated_at` | P12 | Trigger que mantiene `updated_at` en las 5 tablas que lo tienen |
| `20261207100100_usuarios_activos_y_perfiles` | P07, P11 | Usuario inactivo pierde acceso; perfil automático (seller inactivo); nadie se cambia el rol |
| `20261207100200_ventas_idempotencia_y_numero` | P04 | `sales.sale_number` (V-000001) y `sales.client_request_id` |
| `20261207100300_integridad_inventario_e_imagenes` | P02, P15, P16 | Movimientos que cuadran; stock no editable directo; una foto principal; stock inicial registrado |
| `20261207100400_cierre_mensual` | P14 | `is_period_closed()`, `close_month()`, gastos bloqueados en mes cerrado |
| `20261207100500_ventas_e_inventario_rpc` | P01, P02, P03 | `create_sale()`, `return_sale()`, `adjust_inventory()`; permisos directos retirados |
| `20261207100600_auditoria` | P13 | Bitácora automática en `audit_logs`; solo el admin la lee |
| `20261207100700_catalogo_publico` | P08, P09, P10 | Vistas `catalog_products`, `catalog_product_images`; `public_seller_contacts` incluye a Daniel |
| `20261207100800_storage_imagenes` | P05 | Bucket `product-images` y 4 políticas |
| `20261207110000_validar_telefonos` | P3-01 (Fase 3) | Teléfono y WhatsApp solo dígitos (8–15). Ejecutar en el SQL Editor |

Todas son idempotentes (se pueden ejecutar dos veces sin duplicar nada) y no borran tablas,
columnas, datos ni usuarios.

---

## 1. Aplicar las correcciones en producción

1. Supabase → **SQL Editor → New query**.
2. Abre `supabase/auditoria/02_aplicar_correcciones_fase2.sql` en VS Code, copia **todo** y pégalo.
3. Pulsa **Run**. Al final verás una fila: `categorias = 3`, `bucket_product_images = 1`.
   - Va dentro de `begin … commit`: si algo falla, **no se aplica nada**. Copia el error y me lo pasas.

## 2. Comprobar con las pruebas

1. **SQL Editor → New query**, pega `supabase/tests/01_pruebas_fase2.sql` completo y pulsa **Run**.
2. La primera fila debe decir `RESUMEN: 83 OK, 0 fallidas, 0 omitidas (de 83)`.
3. Si algo falla, aparece arriba con `ok = false` y su detalle.

Las pruebas usan los perfiles reales de Daniel, Any y Even, pero todo lo que crean se
**deshace** al terminar: no queda ningún producto, venta ni cambio de perfil.

## 3. Ajustes que haces tú en el panel

- **WhatsApp (P17):** en `seed.sql`, paso B, quita los `--`, pon los números (solo dígitos,
  con 593) y ejecuta esas líneas en el SQL Editor. También se podrá hacer desde el panel en la fase 3.
- **Registro público (P19):** Authentication → **Sign In / Providers** → apaga
  **Allow new users to sign up**. (Aunque alguien se registrara, su perfil nace como vendedor
  inactivo y sin acceso.)

## 4. (Opcional) Registrar las migraciones en la CLI

Solo si en el futuro quieres usar `npx supabase db push`. Después del paso 1:

```bash
npx supabase login
npx supabase init
npx supabase link --project-ref TU_PROJECT_REF
npx supabase migration repair --status applied 20261207090000 20261207100000 20261207100100 20261207100200 20261207100300 20261207100400 20261207100500 20261207100600 20261207100700 20261207100800 20261207110000
npx supabase migration list
```

`link` pide la contraseña de la base: escríbela tú en la terminal; no se guarda en el repositorio.
**No ejecutes `db push` antes del `repair`**: intentaría crear de nuevo tablas que ya existen.

## 5. Conexión desde React

1. Copia `.env.example` como `.env.local` (en la raíz del proyecto).
2. Supabase → **Project Settings → API Keys** (o **Connect**): copia la **Project URL** en
   `VITE_SUPABASE_URL` y la clave **anon / publishable** en `VITE_SUPABASE_ANON_KEY`.
3. `npm run dev` y abre http://localhost:5173/diagnostico.

**Nunca** pongas la clave `service_role` / `secret` en `.env.local` ni en el código de React.

## 6. Storage: bucket `product-images`

| Ajuste | Valor |
|---|---|
| Público | Sí (las fotos se muestran con su URL pública) |
| Tamaño máximo | 5 MB por archivo |
| Tipos permitidos | JPEG, PNG, WebP |
| Ruta obligatoria | `{seller_id}/{product_id}/{archivo}` |

Subir, reemplazar, ver en el panel y borrar: solo usuarios activos sobre la carpeta de un
producto suyo (el admin, sobre cualquiera). Lo valida `can_manage_product_image()`.

## 7. Cómo usa React las funciones

```js
import { supabase } from '@/lib/supabase.js'

// Venta: genera el UUID una vez y reutilízalo si reintentas (no se duplica)
const requestId = crypto.randomUUID()
const { data } = await supabase.rpc('create_sale', {
  p_client_request_id: requestId,
  p_items: [{ product_id, quantity: 2 }],
  p_customer_name: 'Cliente', p_discount: 0, p_amount_paid: 0, p_payment_method: 'efectivo',
  // p_sale_date, p_customer_phone, p_notes opcionales; p_seller_id solo admin
})
// data = { sale_id, sale_number, total, items, duplicated }

// Inventario: entry suma, exit resta, adjustment = stock contado
await supabase.rpc('adjust_inventory', { p_product_id, p_movement_type: 'entry', p_quantity: 5, p_description: 'Compra' })

// Devolución o anulación (repone el stock)
await supabase.rpc('return_sale', { p_sale_id, p_reason: 'Producto defectuoso', p_new_status: 'returned' })

// Cierre de un mes terminado (admin puede pasar p_seller_id)
await supabase.rpc('close_month', { p_year: 2026, p_month: 11 })

// Registrar un pago: solo se edita amount_paid; payment_status se recalcula solo
await supabase.from('sales').update({ amount_paid: 36 }).eq('id', saleId)
```

## 8. Cambios futuros

Nunca edites una migración ya aplicada. Crea una nueva en `migrations/` con fecha posterior
(o `npx supabase migration new descripcion` si registraste la CLI) y aplícala.
