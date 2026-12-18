---
id: 2026-12-17-web-app-paridad-3-favoritos
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-584
source: encargo 2026-12-18-web-app-paridad-3-favoritos (parte 3 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 3/9: favoritos para registrar gastos frecuentes en un toque

Los favoritos de la app (`FavoritePayment`) llegan a la web. En Nuevo registro, bajo Gasto / Ingreso / Transferencia,
una fila con los favoritos de ese tipo: tocar uno rellena la hoja (monto, cuenta y su divisa, destino, categoría, nota y
etiquetas). «Ver todos» abre la lista; «Guardar como favorito», al pie, crea uno con lo escrito. En Ajustes, «Favoritos»
abre la misma lista para crearlos, editarlos, ordenarlos y borrarlos. Un favorito completo (monto y cuenta; una
transferencia, también destino) lleva «Registrar ahora»: se guarda con fecha de hoy sin abrir nada.

## Qué quedó

- **SQL** `webapp/supabase/web7_01_favoritos_escritura.sql` y su marcha atrás `web7_01_rollback.sql` (sin aplicar):
  `web_list_favorite_payments()`, `web_upsert_favorite_payment(uuid, jsonb, text)` y
  `web_delete_favorite_payment(uuid, text)`, security definer, `search_path` fijo, `web_personal_write_guard()`
  primero y escritura por `web_personal_apply` (→ `apply_delta`). EXECUTE solo para `yala_web`. Redefine
  `web_personal_entities()` con `favorite_payments` (la marcha atrás devuelve las nueve de web6_01). Probado contra un
  Postgres local con `webapp/test/paridad/sql/correr.sh` (41 comprobaciones; aplicar ×2, marcha atrás ×2 y otra vez).
- **Worker**: `escrituraFavoritos.ts`, rutas `POST /api/favoritos/listar|guardar|borrar` en `rutasEscritura.ts`, la
  lista `WEB_RPCS_FAVORITOS` en `escrituraPersonal.ts` (las 17 de web6_01, intactas) y su línea en `egress.ts`.
- **Página**: `Favoritos.tsx` + `favoritos.css` (fila, hoja con capa `favoritos` y editor), integrados en `Apuntar.tsx`
  y `Configurar.tsx`. Lógica pura en `api.ts`. Textos `tFavoritos` en `i18n/areas/apuntar.ts`, 16 idiomas.
- **Pruebas**: `test/paridad/favoritos.test.ts` (23 casos: lectura estática del SQL y la marcha atrás, salida, las tres
  rutas de punta a punta, «Registrar ahora» hasta `web_upsert_tx_item`, orden, edición y textos).

## Diferencias con el iPhone, a sabiendas

- La naturaleza propia de un favorito (`need_override`) se conserva, pero el registro web no la aplica: hereda la de la
  categoría.
- Sin modo «Solo gastos» en la fila; reordenar con flechas, no arrastrando.

## Para activarlo

Dan aplica `web7_01_favoritos_escritura.sql` en staging y producción **después de web6_01**. Si algún día se reaplica
web6_01, hay que reaplicar web7_01 detrás (web6_01 devuelve `web_personal_entities()` a nueve tablas). Mientras no se
aplique, la fila no sale y la hoja dice que la escritura está apagada. Deploy del Worker y de la página: el de siempre.
