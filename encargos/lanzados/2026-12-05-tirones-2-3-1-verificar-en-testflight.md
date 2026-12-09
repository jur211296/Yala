Yala
# Verificar en TestFlight, con tu cuenta real, que los arreglos de los tirones mejoraron Yala de verdad
---
toca: Yala.xcodeproj/project.pbxproj, docs/qa/testflight-2-3-1-build-2/, docs/rendimiento-2-3-1/verificacion/, tickets/backlog/2026-12-05-tirones-2-3-1-verificar-en-testflight.md, tickets/done/2026-12-05-tirones-2-3-1-verificar-en-testflight.md, encargos/lanzados/2026-12-05-tirones-2-3-1-verificar-en-testflight.md
esfuerzo: high
cierre: cierra-sola
depende: Yala/tirones-2-3-1-ciclo-de-la-nube-sin-bloquear, Yala/tirones-2-3-1-desplazar-a-60-cps, Yala/tirones-2-3-1-arranque-y-pagos, Yala/tirones-2-3-1-6-registros-por-tramos
card: tablero-verificar-en-testflight-con-datos-reales-cumc
---

Pedido de Jürgen (5-dic, 07:48 Lima, t2269u): «cuando terminen las sesiones de los tirones, encola una que dependa de que esas terminen, en la Max, que verifique todas las implementaciones en el iPhone 14 en TestFlight con datos reales en nube, para asegurar que ha mejorado realmente». Va **fijada a la Max** porque él la pidió ahí.

## Contexto
- La serie de los tirones (pedido de Jürgen del 4-dic, t2252u y t2260u: en su teléfono, con 3078 registros, Yala se traba en Panel, Registros, Estadísticas, Flujo de caja, Comparativa… y calienta el iPhone). Lee `docs/rendimiento-2-3-1/README.md` y los PR de la serie: #1334 (diagnóstico y páginas ocultas), #1338 (Registros, cambiar de período) y los de las sesiones «cascada de recálculos», «ciclo de la nube», «desplazar a 60 cps», «arranque y pagos» y «Registros por tramos» (búscalos con `gh pr list --base 2.3.1 --state all --search tirones`).
- Las cifras de base están en el informe del diagnóstico y en cada cierre (por ejemplo, cambiar de período en Registros 4,8–5,7 s → 2,4–2,5 s; entrar a Registros ~530 ms, meta 250 ms; bloqueos de hasta 1,5 s al abrir Flujo de caja).
- Receta de la subida: la de `encargos/lanzados/2026-12-04-subida-testflight-2-3-1.md` y `docs/qa/testflight-2-3-1-build-1/` (2.3.1 build 1). Esta es la **build 2**.

## Qué se pide
1. **¿Entró todo?** `git fetch` y revisa que todos los PR de los tirones estén mergeados en `2.3.1`. Si alguno no entró (rojo o con conflicto), espera con avance cada 3 min hasta 30 min; si sigue sin entrar, sube igual con lo mergeado y deja escrito qué arreglo no lleva la build.
2. **Medir ANTES, en la build que ya está en TestFlight** (2.3.1 build 1), en el iPhone 14 por DeviceMCP con la cuenta real de Jürgen ya abierta: el recorrido completo de la app (Panel, Registros con entrar y cambiar de período, Estadísticas, Flujo de caja, Comparativa, Presupuestos, Pagos planificados, Compartido solo para mirar, Bandeja, Ajustes), desplazamientos largos, cambio de pestañas y 5 min en reposo para ver el calor. Grabación de pantalla para contar fotogramas y congelamientos (más de 100 ms), estado térmico y lo que deje medir el sistema. Guarda los videos en el worktree.
3. **Subir la build 2 a TestFlight** con la receta de la build 1: `CURRENT_PROJECT_VERSION` = 2 en todos los targets (`MARKETING_VERSION` sigue 2.3.1), comprobar con `asc` que la acepta, `cktool` en solo lectura, `PersonalCloudKitSchemaParityTests` y **`scripts/asc-preflight.sh`** antes de subir. Notas de prueba cortas en `docs/qa/testflight-2-3-1-build-2/` (qué cambia frente a la build 1, en lenguaje de usuario).
   - **Ojo con iCloud:** si `pendingProductionDeploy` no está vacío o el preflight frena por un campo nuevo de Producción (por ejemplo, el de «Dejar para después» del lote D, `CD_InboxDraft`), **no lo des de alta**: los despliegues los hace Dan. Para con `BLOQUEANTE:` diciendo exactamente qué falta desplegar.
   - Si App Store Connect o la firma solo funcionan desde la Mini, `BLOQUEANTE:` con el motivo; no muevas la sesión a la otra máquina.
4. **Medir DESPUÉS** con el mismo recorrido, en el iPhone 14, actualizando la app **desde TestFlight** (es una actualización: los datos se quedan; nunca borres ni reinstales la app). Espera a que la sincronización termine antes de medir.
5. **Comparar** antes y después pantalla por pantalla: fotogramas por segundo, congelamientos, peor bloqueo, tiempo de entrada y calor tras 5 min. Di sin rodeos si mejoró de verdad, dónde no, y qué queda por arreglar; si queda algo, deja encargos listos en `docs/rendimiento-2-3-1/verificacion/` con su `toca:` acotado.

## Reglas duras
- **Datos reales sin rastro.** En la app de Jürgen ningún dato suyo se modifica. Si un paso lo necesita, puedes crear datos de prueba marcados `PRUEBA-VERIFICACION`, y antes de cerrar los borras todos y compruebas que no queda ninguno (lista en el cierre). Nunca editas, borras ni mueves nada que ya existía, nunca creas nada en Compartido ni en grupos, no cierras sesión, no fuerzas restaurar, y no tocas Ajustes.
- Su teléfono personal no se usa: solo el iPhone 14.
- Ningún arreglo de código de la app en esta sesión: lo que encuentres va a encargos y cards. No despliegues gateway, web ni esquemas; no publiques en App Store.
- Sin firma de IA en commits ni en el PR. Toma el turno de merge con `turno_merge.py`.
- Un PR contra `2.3.1` en auto-merge con versión, notas, informe y ticket; cierra apenas queda abierto con el CI en marcha, sin esperar el merge.
- Si creaste una clave o secreto en el Llavero, al cerrar va a 1Password (vault Yala).

## Cierre
Cierra sola con `/cerrar-total`. Incluye «Saltado o asumido sin preguntar» y «Decidido sin consultar». Entrega: artifact visual de Claude con la tabla antes/después de toda la app, el veredicto, los videos (rutas en el worktree), el número de build subido y lo que queda pendiente.

## Paso 0 — decisiones (resueltas en autónomo, modo nocturno, 5-dic 20:30 Lima, Frank en la Max)

1. **¿Entró todo?** Los cuatro de `depende:` y el resto de la serie (cascada, Registros, diagnóstico) están mergeados en
   `2.3.1`. Falta el **tirones 7** (Flujo de caja, Bandeja, volver a Registros, ciclo de la nube): auto-merge puesto a las
   20:08, CI en marcha. Se espera hasta 30 min, con avance, mientras se mide el «antes».
2. **iCloud frena la subida.** `pendingProductionDeploy` no está vacío: `CD_InboxDraft.CD_chosenGroupID STRING` (lote D,
   «Dejar para después» guarda el grupo, el PR 1337). Medido con `cktool export-schema` de Producción: `yala` y
   `yala.groups` son iguales al repo y **no tienen** ese campo; Desarrollo sí. El código de 2.3.1 lo escribe sin
   condición (SwiftData + CloudKit), así que una build 2 dejaría de sincronizar con iCloud los borradores de la Bandeja.
   La nube propia no frena: la columna `chosen_group_id` va protegida por la versión del servidor (v13). El encargo dice
   no desplegar y parar; en nocturno eso es checkpoint + card «Espera decisión», sin subir.
3. **Lo que sí se hace esta noche:** medir el «antes» completo en la build 1 (pasos 2), dejar los guiones de medida y
   análisis en `docs/rendimiento-2-3-1/verificacion/` para que la continuación mida el «después» con la misma ruta, y
   preparar `CURRENT_PROJECT_VERSION = 2` y el borrador de notas. Sin archivar ni subir.
4. **Cómo se mide:** Instruments en «todos los procesos» (Animation Hitches + Thermal State + Activity Monitor), ruta fija
   por coordenadas con marcas de hora (sin OCR), tres bloques y 5 min de reposo en el Panel; grabación de pantalla de
   Device MCP. Congelamiento = hang potencial del hilo principal de Yala > 100 ms (también se cuenta > 50 ms para
   comparar con el diagnóstico); cps = cuadros mostrados por segundo en los segundos con movimiento.
5. **Datos reales:** solo se mira. Los avisos de arranque («pagos pendientes», «registros automáticos») y la ayuda de
   Estadísticas se cierran con «Más tarde» / «Cerrar»: es estado de la interfaz, no datos. El período de Registros se
   deja como estaba («Este mes»). No se crea nada `PRUEBA-VERIFICACION`.
6. **Pase de estrés:** no aplica; esta sesión no cambia la interfaz.
