-- =============================================================================
-- ANNYS · Fase 9 · OPCIONAL: normalizar categorías de gastos ya registrados
-- Solo si quieres que los gastos antiguos usen la lista oficial:
--   Transporte, Marketing, Empaque e insumos, Servicios, Comisiones y tarifas, Otros.
-- No borra nada. Cambia "Insumos" → "Empaque e insumos" y lo que no esté en la
-- lista → "Otros", guardando el nombre original en las notas del gasto.
-- No toca gastos de meses cerrados (la base los protege).
-- Paso 1: ejecuta SOLO la consulta de "VISTA PREVIA" y revisa.
-- Paso 2: si estás de acuerdo, ejecuta el bloque "APLICAR" completo.
-- =============================================================================

-- VISTA PREVIA (solo lectura)
select expense_category as categoria_actual,
       case when expense_category = 'Insumos' then 'Empaque e insumos'
            when expense_category is null then 'Otros'
            else 'Otros' end as quedaria,
       count(*) as gastos, sum(amount) as total
from public.expenses
where expense_category is null or expense_category not in
  ('Transporte', 'Marketing', 'Empaque e insumos', 'Servicios', 'Comisiones y tarifas', 'Otros')
group by 1, 2 order by 1;

-- APLICAR (descomenta las líneas de abajo para ejecutarlas)
-- begin;
-- update public.expenses e
-- set notes = trim(both ' ' from coalesce(e.notes, '') || ' [Categoría original: ' || coalesce(e.expense_category, 'sin categoría') || ']'),
--     expense_category = case when e.expense_category = 'Insumos' then 'Empaque e insumos' else 'Otros' end
-- where (e.expense_category is null or e.expense_category not in
--        ('Transporte', 'Marketing', 'Empaque e insumos', 'Servicios', 'Comisiones y tarifas', 'Otros'))
--   and not public.is_period_closed(e.seller_id, e.expense_date);
-- alter table public.expenses validate constraint expenses_category_check;  -- falla si quedó alguno (mes cerrado)
-- commit;
