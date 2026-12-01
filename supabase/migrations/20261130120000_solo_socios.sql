-- Auditoría de seguridad 2026-11-27.
-- F-01 (crítico): las políticas dejaban entrar a CUALQUIER usuario autenticado,
--   y el registro de Supabase estaba abierto: un extraño podía registrarse y leer todo.
--   Ahora cada política exige además ser socio = tener fila en public.usuarios.
--   Las funciones de negocio son SECURITY INVOKER, así que también quedan cubiertas por RLS.
-- F-02 (medio): anon no debe tener ningún permiso en esta app.
-- F-05 (bajo): las fotos del bucket "vehiculos" también exigen ser socio.

-- ── Helper: ¿el usuario actual es socio? ─────────────────────────────────────
-- Esquema "private": no lo expone la API, así que no se puede llamar como RPC.
-- SECURITY DEFINER para leer usuarios sin pasar por su propia política (evita recursión).
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated;

CREATE OR REPLACE FUNCTION private.es_socio()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.usuarios u WHERE u.id = auth.uid());
$$;

REVOKE EXECUTE ON FUNCTION private.es_socio() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.es_socio() TO authenticated;

-- ── F-01: todas las políticas exigen ser socio ───────────────────────────────
-- Se conserva la condición original de cada una y se le agrega es_socio().

-- usuarios
ALTER POLICY "Autenticados pueden leer usuarios" ON public.usuarios
  USING ((SELECT private.es_socio()));

-- cuentas
ALTER POLICY "Autenticados pueden leer cuentas" ON public.cuentas
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar cuentas" ON public.cuentas
  WITH CHECK ((SELECT private.es_socio()) AND (SELECT auth.uid()) = created_by);
ALTER POLICY "Autenticados pueden actualizar cuentas" ON public.cuentas
  USING ((SELECT private.es_socio())) WITH CHECK ((SELECT private.es_socio()));

-- movimientos
ALTER POLICY "Autenticados pueden leer movimientos" ON public.movimientos
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar movimientos" ON public.movimientos
  WITH CHECK ((SELECT private.es_socio()) AND (SELECT auth.uid()) = created_by);
ALTER POLICY "Autenticados pueden actualizar movimientos" ON public.movimientos
  USING ((SELECT private.es_socio())) WITH CHECK ((SELECT private.es_socio()));

-- vehiculos
ALTER POLICY "Autenticados pueden leer vehiculos" ON public.vehiculos
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar vehiculos" ON public.vehiculos
  WITH CHECK ((SELECT private.es_socio()) AND (SELECT auth.uid()) = created_by);
ALTER POLICY "Autenticados pueden actualizar vehiculos" ON public.vehiculos
  USING ((SELECT private.es_socio())) WITH CHECK ((SELECT private.es_socio()));

-- vehiculo_fotos
ALTER POLICY "Autenticados pueden leer vehiculo_fotos" ON public.vehiculo_fotos
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar vehiculo_fotos" ON public.vehiculo_fotos
  WITH CHECK ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden actualizar vehiculo_fotos" ON public.vehiculo_fotos
  USING ((SELECT private.es_socio())) WITH CHECK ((SELECT private.es_socio()));

-- ventas
ALTER POLICY "Autenticados pueden leer ventas" ON public.ventas
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar ventas" ON public.ventas
  WITH CHECK ((SELECT private.es_socio()) AND (SELECT auth.uid()) = created_by);
ALTER POLICY "Autenticados pueden actualizar ventas" ON public.ventas
  USING ((SELECT private.es_socio())) WITH CHECK ((SELECT private.es_socio()));

-- categorias
ALTER POLICY "Autenticados pueden leer categorias" ON public.categorias
  USING ((SELECT private.es_socio()));

-- gastos
ALTER POLICY "Autenticados pueden leer gastos" ON public.gastos
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar gastos" ON public.gastos
  WITH CHECK ((SELECT private.es_socio()) AND (SELECT auth.uid()) = created_by);
ALTER POLICY "Autenticados pueden actualizar gastos" ON public.gastos
  USING ((SELECT private.es_socio())) WITH CHECK ((SELECT private.es_socio()));

-- asignaciones_gasto
ALTER POLICY "Autenticados pueden leer asignaciones" ON public.asignaciones_gasto
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar asignaciones" ON public.asignaciones_gasto
  WITH CHECK ((SELECT private.es_socio()) AND (SELECT auth.uid()) = created_by);

-- contactos
ALTER POLICY "Autenticados pueden leer contactos" ON public.contactos
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar contactos" ON public.contactos
  WITH CHECK ((SELECT private.es_socio()) AND created_by = (SELECT auth.uid()));
ALTER POLICY "Autenticados pueden actualizar contactos" ON public.contactos
  USING ((SELECT private.es_socio())) WITH CHECK ((SELECT private.es_socio()));

-- venta_permutas
ALTER POLICY "Autenticados pueden leer venta_permutas" ON public.venta_permutas
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar venta_permutas" ON public.venta_permutas
  WITH CHECK ((SELECT private.es_socio()));

-- financiaciones
ALTER POLICY "Autenticados pueden leer financiaciones" ON public.financiaciones
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar financiaciones" ON public.financiaciones
  WITH CHECK ((SELECT private.es_socio()));

-- cuotas
ALTER POLICY "Autenticados pueden leer cuotas" ON public.cuotas
  USING ((SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden insertar cuotas" ON public.cuotas
  WITH CHECK ((SELECT private.es_socio()));

-- ── F-05: fotos en Storage ───────────────────────────────────────────────────
ALTER POLICY "Autenticados pueden leer fotos de vehiculos" ON storage.objects
  USING (bucket_id = 'vehiculos' AND (SELECT private.es_socio()));
ALTER POLICY "Autenticados pueden subir fotos de vehiculos" ON storage.objects
  WITH CHECK (bucket_id = 'vehiculos' AND (SELECT private.es_socio()));

-- ── F-02: anon sin ningún permiso ────────────────────────────────────────────
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM anon;
REVOKE EXECUTE ON FUNCTION public.crear_cuenta(TEXT, TEXT, BIGINT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.crear_cuenta(TEXT, TEXT, BIGINT) TO authenticated;

-- Que las tablas y funciones nuevas tampoco le den permisos a anon
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON TABLES FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM anon;
