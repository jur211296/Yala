# Grupos en la web: las pantallas para configurar, administrar, invitar, entrar e importar
---
card: YAL-934
escrito: 2026-12-30
esfuerzo: high
release: no
pruebas-ui: si
toca: webapp/src/client/app/GrupoGestion.tsx, webapp/src/client/app/GrupoAdministrar.tsx, webapp/src/client/app/ImportarGrupo.tsx, webapp/src/client/app/Unirse.tsx, webapp/src/client/app/SalirDeTodos.tsx, webapp/src/client/app/Grupos.tsx, webapp/src/client/app/Configurar.tsx, webapp/src/client/App.tsx, webapp/src/client/app/api.ts, webapp/src/client/app/grupos-detalle.css, webapp/src/client/i18n/areas/grupos-administrar.ts, webapp/test/paridad3-grupos-administrar/pantallas.test.ts, Web/src/pages/invite.astro, Yala/App/Views/Groups/GroupMembersView.swift, Yala/App/Views/Groups/GroupDetailView.swift, Yala/App/ViewModels/GroupDetailViewModel.swift, YalaTests/Paridad3GruposAdministrar/Paridad3GruposInvitarTests.swift, tickets/backlog/2026-12-29-paridad-grupos-configurar.md, tickets/backlog/2026-12-29-paridad-grupos-administrar-1.md, tickets/backlog/2026-12-29-paridad-grupos-administrar-2.md, tickets/backlog/2026-12-29-paridad-grupos-entrar-e-importar-1.md, tickets/backlog/2026-12-29-paridad-grupos-entrar-e-importar-2.md
---
## Contexto

Continúa YAL-878 (tercera ola de la auditoría de paridad del 29-dic-2026), que paró por el tope de compactaciones de contexto (ADR-152). Su PR (rama `encargo/2026-12-30-paridad3-grupos-administrar`, #1817) trae **todo el servidor** y tres arreglos cerrados. Aquí faltan **las pantallas**. Trabajo para la 2.4, con PR a la rama `2.4`. Al escribir este encargo, el PR 1817 ya estaba integrado en 2.4. Arranca ya sobre origin/2.4, sin esperar el CI ni el merge del PR 1817 ni de ningún otro PR. Justo antes de abrir tu PR, haz git fetch y un solo rebase sobre origin/2.4; después, compila y prueba una vez.

**Ya hecho, no se repite:** GRU-11, GRU-40 y GRU-43. En el servidor, con pruebas: `webapp/supabase/web9_27_paridad_grupos_administrar.sql` (sin aplicar), `gateway/src/web/groupsWriter.ts` y `groupsReader.ts`, `webapp/src/worker/groupsAdmin.ts`, `groups.ts`, `groupsWrite.ts` y `app.ts`. El lector de Splitwise y Tricount (`webapp/src/client/app/importarGrupo.ts`) pasa los mismos casos del iPhone. Los textos en 16 idiomas están en `webapp/src/client/i18n/areas/grupos-administrar.ts` (`tAdmin`), sacados de los `.strings` del iPhone.

## Qué se pide

Cerrar estos arreglos con el ejemplo y la prueba de cierre de cada ticket:

1. **GRU-12.** En Ajustes, sección «Opciones»: interruptor «Menos pagos» y selector de reparto por defecto (administradores), y «una sola moneda» (solo quien creó el grupo; un administrador la ve desactivada con `soloDueno`). La moneda aparece también al encender «una sola moneda» sin guardar.
2. **GRU-13.** Fila «Presupuesto» con hoja propia: `presupuestoPregunta`, lo gastado, cuánto quedaría o se pasaría, que lo ven todos, y quitar con confirmación. También se llega desde la pestaña Gastos. Ejemplo: S/ 3,000.
3. **GRU-34.** Junto a la nota de «Menos pagos», botón para ver las deudas de cada par y volver. Solo si `deudasPares` difiere de `deudas`. En esa vista no hay botones de Saldar, como en el iPhone.
4. **GRU-14.** «Eliminar grupo» para quien lo creó. Con `hayDeudas`, bloqueado con `eliminarBloqueado`, la alternativa (`mejorCeder` o `mejorArchivar`) y `verSaldos`.
5. **GRU-15.** Quien creó el grupo y quiere salir elige a quién se lo deja: lista de `herederos`, marcado el primero. Si está solo, solo se le ofrece eliminar.
6. **GRU-16.** Menú «⋯» del miembro: Saldo inicial · Hacer o Quitar administrador · Quitar del grupo. A quien creó el grupo no se le cambia el rol ni se le quita (`miembros[].dueno`).
7. **GRU-17.** Al salir, quitar a alguien o archivar con deudas: frases `teDebe`, `leDebes` y `leDebeA`, y «Saldar primero», que abre Saldar con esa persona si la deuda es entre los dos; si no, la pestaña Saldos. Ejemplo: debes S/ 80 y tocas «Salir del grupo».
8. **GRU-18.** Saldos iniciales: tarjeta en la pestaña Saldos y editor (quién debe, a quién, monto, moneda, fecha no posterior a ahora). Uno por pareja y moneda: si ya hay otro, ofrecer reemplazarlo (`reemplaza`). Editar y quitar también desde el detalle del gasto con `saldoInicial` (acreedor = `pagadoPorClave`; deudor = la parte mayor que 0). Tras aprobar a alguien, preguntar `yaDebiaTitulo`. Ejemplo: Bruno ya te debía S/ 150.
9. **GRU-63.** «Salir de todos mis grupos» en Ajustes, también para una cuenta solo Grupos (hoy `aj-grupos` no sale ahí). Usa `salida` y `heredero` de cada grupo de la lista: se ofrece con grupos vivos y sin deudas, los nombra antes de confirmar, llama grupo a grupo a `/salir`, `/eliminar` o `/ceder`, y resume el resultado. Ejemplo: ocho grupos viejos.
10. **GRU-19.** En «Nuevo grupo», «Traer un grupo de Splitwise o Tricount», paso a paso como el iPhone: intro → archivo → vista previa con «¿Quién eres?» obligatorio → usar saldos. Los pendientes de emparejar quedan en `localStorage` por cuenta y grupo, se borran al cerrar sesión (`alCerrarSesion` de `api.ts`) y tienen aviso y hoja de emparejar en el grupo. Funciones: `leerGrupo`, `deudasDe`, `ponibles`, `porEmparejar`, `propuestas`. El saldo se guarda con `/api/grupos/saldo-inicial`; el `id` de la deuda es su id. Ejemplo: CSV de Splitwise con 80 gastos.
11. **GRU-39.** Entrar con un enlace: `https://app.yala-app.pe/?invitacion=<código>&…` → guardar en `sessionStorage`, limpiar la dirección, sobrevivir al inicio de sesión y abrir la hoja con tu nombre, los cuatro puntos (`punto1` a `punto4`) y «Unirme al grupo» (`/api/grupos/unirse` con `acepto: 1`). Los demás datos del enlace son solo texto. En la lista, botón «Tengo un enlace de invitación» y las filas de `enEspera` («Esperando aprobación» o «Solicitud rechazada»; las rechazadas se quitan solo en este navegador). `Web/src/pages/invite.astro`: dar la opción de entrar desde la web (hoy dice «Solo iPhone»). Ejemplo: una amiga con Android y cuenta web.
12. **GRU-21.** La hoja de Invitar muestra el mensaje de la app con el enlace, y Compartir (`navigator.share`), Copiar mensaje y Copiar enlace. El servidor ya reutiliza el enlace vigente. Ejemplo: abrir Invitar tres veces deja un solo enlace.
13. **GRU-22, quién puede invitar. DECIDIDO.** Decisión de Jürgen del 30-dic-2026 a las 17:58 (hora de Lima; decisión 01MB4JTWJ1BYTWHPGYMYEYE1HP): **cualquier administrador puede invitar, en el iPhone y en la web.** No la vuelvas a preguntar.
   - En el iPhone, hoy solo invita quien creó el grupo. Cámbialo para que cualquier administrador activo pueda invitar, tanto con enlace como por correo (si el correo está encendido): `group.isOwner` en `Yala/App/Views/Groups/GroupMembersView.swift` (líneas 113, 448 y 781), `Yala/App/ViewModels/GroupDetailViewModel.swift` (679) y `Yala/App/Views/Groups/GroupDetailView.swift` (753); vuelve a medir las líneas. Mantén las demás condiciones (ser administrador, grupo congelado o eliminado, grupo legacy).
   - En la web, cualquier administrador ve y usa la hoja de Invitar del punto 12.
   - Quien es miembro sin ser administrador no gana permiso para invitar.
   - Verifica que el servidor acepte la invitación de un administrador que no creó el grupo. Si el servidor lo rechaza, prepara el cambio mínimo necesario y déjalo anotado en la sección «Despliegue» del PR para que Dan lo aplique después del merge.
   - Pruebas en `YalaTests/Paridad3GruposAdministrar/Paridad3GruposInvitarTests.swift` y en la web, fragmento en `qa/coverage/` y `/gate`. Ejemplo: Bruno es administrador pero no creó el grupo; invita en el iPhone y en la web.
14. **Errores.** `textoDeError` (`GrupoGestion.tsx`) aún no traduce `solo_dueno`, `una_moneda`, `deudas`, `saldo_repetido`, `saldo_bloqueado`, `ultimo_admin` y `sin_cuenta`; hoy caen en el mensaje general.

## Decisiones ya tomadas (no se vuelven a preguntar)

Están en el `## Paso 0` de `encargos/lanzados/2026-12-30-paridad3-grupos-administrar.md`: la persona elige heredero, con el del iPhone premarcado; «Menos pagos» y reparto son de administradores, «una sola moneda» y la moneda de quien creó el grupo; los saldos importados pendientes viven en el navegador; quien entra desde la web acepta los cuatro puntos; sin el SQL, lo nuevo responde «desde la web todavía no se puede». Siguen vigentes las 12 decisiones del 29-dic que recoge ese encargo. Donde el iPhone usa un asistente paso a paso, la web lleva el mismo.

## Moldes y herramientas

- Hojas: `Sheet`, `Confirmar`, `enviarDesdeHoja`, `useHojaViva` y `nav().abrir/cerrarSuya` en `Grupos.tsx` y `GrupoGestion.tsx`. Compartir: `Ventas.tsx`, alrededor de la línea 99. Pantallas nuevas en ficheros propios (los de `toca:`) para chocar menos.
- PR abiertos el 30-dic que tocan los mismos ficheros: 1816, 1804, 1803 y 1798.
- Capturas sin red, en la Mini: `~/Claude/entregas/Yala--paridad3-grupos-administrar/arnes/` (`correr.sh <plan.py> <prefijo> <dist> <worktree>`). Su servidor falso ya trae los métodos nuevos. Las de antes están en `evidencia/`.
- Textos: `arnes/i18n.py` y `nuevos.json` regeneran el área; se corre desde `webapp/`.
- Referencias de Mobbin ya elegidas, en la Mini: `~/Claude/flota/tmp/mobbin-grupos-administrar/` (mira cada imagen; en el PR cita enlace, app y qué se toma; no se copian marcas ni pantallas):
  - Splitwise, ajustes de grupo: https://mobbin.com/screens/429e7290-a993-4610-8867-c9c4a4ae5466
  - Todoist, zona de peligro (archivo `02-todoist-zona-de-peligro.jpg`): https://mobbin.com/screens/7e012df6-f74c-4129-b48a-ee63899c3207
  - Splitwise, salir con deuda: https://mobbin.com/screens/526bdf9b-edcf-4012-ab64-f0a24e1c83d6
  - Instagram, elegir nuevo administrador: https://mobbin.com/screens/be08072a-40f5-48fe-903a-e621332778a1
  - Rows, elegir nuevo dueño: https://mobbin.com/screens/c4097d83-0f36-4cae-8c40-fe5110a5d4ae
  - Insight Timer, menú de un miembro: https://mobbin.com/screens/ecef02e8-a609-4aa6-b66b-a0b91e4a9f16
  - Clay, importar CSV con vista previa: https://mobbin.com/screens/332d89e8-25a0-4228-98b7-9cd0ef69d512
  - Discord, aceptar invitación: https://mobbin.com/screens/55a39393-73bf-42be-ac47-46bd3b5a0a29
  - Searchable, invitación pendiente: https://mobbin.com/screens/58f48fbc-49fc-4dca-a61e-6be369707461

## Cambios de datos
Este encargo no cambia qué datos recibe una IA ni qué datos se guardan en la nube. Si durante el trabajo alguno de esos cambios resulta necesario, revisa también la política de privacidad y dilo en el PR.

## Qué NO hay que tocar
- Los permisos exclusivos de quien creó el grupo que no son invitar: eliminar el grupo, «una sola moneda» y la moneda del grupo.
- El servidor y los arreglos ya cerrados en el PR 1817, salvo lo mínimo indispensable para que un administrador pueda invitar desde el iPhone, como se indica en GRU-22.

- Los tickets de paridad de otras sesiones u olas, y funciones fuera de esta lista. Puedes actualizar pruebas existentes que fallen únicamente por estos cambios.
- No desplegar la web, el gateway ni la política de privacidad; no aplicar SQL en ningún entorno.
- No modificar ni borrar datos reales de usuarios. No tocar `marketing/`.

## Cómo se sabe que está bien

- Cada ejemplo da lo mismo en la app y en la web, con pruebas en `webapp/test/paridad3-grupos-administrar/pantallas.test.ts`.
- Bruno, administrador que no creó el grupo, puede invitar en el iPhone y en la web; quien creó el grupo también; un miembro que no es administrador no puede. Hay pruebas de estos casos.
- `npm run typecheck` y `npx vitest run` en `webapp/`, más `/verify` y `/gate`, en verde. Capturas de antes y después en `capturas/`.
- Los cinco tickets pasan a `tickets/done/` con `git mv`, `status: done` y su resolución.

## Entrega

PR a `2.4` con `Part of YAL-934`, en auto-merge, sin firma de IA. Sección «Despliegue»: Dan aplica `web9_27` en staging y producción antes de desplegar gateway y web. Cierra con `/cerrar-total`; el resumen incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» y «Lección».


## Reglas de trabajo y entrega

- Antes de diseñar, usa Mobbin como referencia de diseño y mira ~/Claude/referencias-ui/README.md; usa lo que aplique como inspiración. En el PR cita las referencias usadas; no copies marcas ni pantallas. Todo texto nuevo va en español neutro latinoamericano y se traduce a los idiomas de Yala.
- Puedes usar un segundo simulador si lo necesitas (además del de otra sesión) o el iPhone 14 de QA conectado por DeviceMCP. En la Max el tope es 2 simuladores; en la Mini, 1. Antes de encender uno, revisa xcrun simctl list devices booted. Si el iPhone 14 está ocupado, sigue con otra cosa o usa un simulador, sin reintentar en bucle.
- Pruebas de interfaz: durante el trabajo corre solo las que toca el cambio; la suite completa, una sola vez al final. Dos timeouts significan prueba inestable: anótalo y sigue. Tope de 30 minutos antes de dejar un checkpoint o preguntar, según el modo. Ninguna espera de más de 3 minutos sin escribir avance. No compiles iOS en paralelo con otra sesión de la misma máquina si la carga pasa los núcleos.
- Pipeline de Yala: 1) limpiar simuladores muertos, DerivedData y cachés de XcodeBuildMCP de worktrees cerrados; 2) compilar con xcodebuild -jobs 2 sin simulador encendido; 3) encender 1 simulador; 4) pruebas; 5) apagar y limpiar ese simulador. No solapes compilación, simulador y pruebas de interfaz.
- Al cerrar, apaga los simuladores que usaste y borra sus datos, sin tocar los de otra sesión viva. Borra el DerivedData de esta sesión y las cachés de XcodeBuildMCP de worktrees que ya no existen. Si un borrado falla, dilo en el cierre.
- Da siempre una descripción corta, en español y sobre el tema, a cada comando Bash.
- Un solo PR a 2.4, en auto-merge. Commits y PR sin firma de IA: nada de Co-Authored-By ni de «Generated with». Si queda algo que realmente bloquee el encargo o el cierre, márcalo en «Necesita de ti» con el prefijo BLOQUEANTE:.
- No esperes el CI ni el merge de otros PR. Con el trabajo completo, deja el PR en auto-merge y cierra con /cerrar-total.

## Paso 0

Decidido sin preguntar; nada de esto toca dinero, permisos nuevos ni datos.

- **GRU-22 no necesita servidor.** `create_group_invite` pide `is_group_admin` y el gateway mira `role === "admin"`: bastó con quitar «lo creó» en el iPhone.
- **Archivos nuevos.** `ImportarGrupo.tsx` pasa a llamarse `TraerGrupo.tsx`: en el disco del Mac choca con `importarGrupo.ts`, que solo difiere en la mayúscula. Lo que se guarda en el navegador va en `almacenDeGrupos.ts`.
- **«Saldar primero»** abre Saldar si hay una sola deuda y es tuya; si no, la pestaña Saldos.
- **Ceder** va en el mismo botón «Salir del grupo»: primero la lista de personas y después la confirmación.
- **Saldo inicial repetido:** se pregunta antes de reemplazar, salvo que ya haya un pago confirmado con alguno de los dos; ahí decide el servidor.
- **Salir de todos** no se ofrece si hay alguna deuda tuya, como en el iPhone, y avisa de que un grupo donde estás solo se elimina.
- **La invitación** se abre sola una vez; si la cierras, sigue en «Tengo un enlace de invitación».
- **Compartir** sale solo en pantallas táctiles; en la computadora, copiar.
- **Tres textos nuevos** que la app no tiene, en los 16 idiomas: la moneda pide «una sola moneda», el saldo repetido y qué pasa con los grupos que creaste.
- **Fuera de la lista, autorizado por Jürgen (31-dic):** `GroupBalanceService.swift`, para que las deudas salgan en un orden fijo. El orden variable hacía fallar a ratos una prueba de «Marcar todo como pagado».
