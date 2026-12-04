# Barrido de QA de 2.3.1 antes del primer TestFlight — 4-dic-2026

Mini, de 09:00 a 09:35 (hora de Lima). iPhone 14 de pruebas (iOS 27.2.1) por Device MCP, con **Yala Dev compilada de
`origin/2.3.1` (`a6e84f422`)** en Debug-Dev contra staging y la cuenta de Google de pruebas. No se usó el simulador ni
se corrió ningún XCUITest: el presupuesto de 30 min de pruebas de interfaz quedó sin usar.

**Qué entró en 2.3.1 desde la 2.3 publicada:**

- Solo gastos (lotes A a E).
- Un solo «+» en Panel, Registros y Estadísticas (lote L01).
- Primer uso sin tropiezos (lote L07).
- Bandeja con la capa de IA liviana, emparejar y sugerir, y sugerencias de descripción.
- Grupos y Dividir una boleta (lote L08).
- Hallazgos de los lotes A y E.
- Compartido respeta la categoría que elegiste (PR #1311).

Los PR abiertos (#1300, #1304, #1305, #1310, #1312, #1315, #1318, #1319) no entraron en esta build.

## Lo nuevo de 2.3.1

| Qué | Cómo se probó | Resultado |
|---|---|---|
| Primer uso por «Dividir gastos con amigos» (L07, antes H3 de la build 16) | Instalación limpia › «Dividir gastos con amigos» › Entrar con Google › «Crear mi primer grupo» | **Pasa**: «Ya casi está · Hecho: Este dispositivo ya está listo para tu grupo» al instante, sin espera y sin «se perderán N cambios» · `capturas/01-*` |
| Primer uso, reapertura (L07) | Reabrir › consentimiento de Grupos › Google se lanza solo › «Tus datos en tu cuenta de Yala» › «¡Tu cuenta está lista!» › Empezar | Pasa hasta Compartido. **No abre el formulario de grupo nuevo** (H2) |
| Hoja «Cuenta» sin ninguna cuenta (L07, antes H2 de la build 16) | Vaciar datos › Compartido › Nuevo gasto › Gasto › Cuenta | **Pasa**: «Aún no tienes cuentas» con «Crea tu primera cuenta»; al guardar «Billetera» vuelve al gasto con ella puesta · `capturas/14-*`, `15-*` |
| El «+» único (L01) | Panel: un toque, y mantener y arrastrar | **Pasa**: un toque abre Manual, Voz, Imagen y Yala IA, con el candado Pro y la ayuda «Mantén pulsado el +…»; mantener y arrastrar a la izquierda abre Manual · `capturas/02-*` |
| Panel en frío (card del esqueleto de ~20 s) | Arranque en frío sin argumentos de prueba, cuenta chica (4 registros) | Panel con datos en ~1,5 s; no reproduce los 20 s. Comentado en la card |
| Solo gastos, lote D | Ajustes › Cómo usas Yala › Solo gastos; widget Saldo mediano; Exportar; Yala IA | **Pasa**: el widget dice «Gastado · Este mes · S/ 78 · S/ 20 al día» y vuelve a «Saldo · S/ 122» al apagar el modo; Exportar avisa de los ingresos · `capturas/03-*`, `04-*`, `07-*`. Yala IA no da lo gastado y su presentación habla de ingresos (H1) · `05-*`, `06-*` |
| Compartido: se respeta la categoría que elegiste (PR #1311) | Grupo «Cena QA», gasto «Taxi grupo barrido» de S/ 30, un teléfono | **Pasa en los dos casos**. Si no la tocaste, tu registro sigue la categoría nueva del grupo (Supermercados). Si la elegiste tú (Restaurantes), se queda aunque el grupo pase a Delivery · `capturas/08-*` |
| Dividir una boleta, frase sin coma (L08, antes H1 de la build 16) | Boleta real de S/ 175 desde Fotos; Yo, Nero y Ana; «Nero pago el ceviche y la chicha entre todos» | **Pasa**: el ceviche va a Nero y lo demás «Entre todos»; reparto 38.67 / 97.67 / 38.66 = 175 · `capturas/09-*`, `10-*` |
| Bandeja: sugerencia de descripción en vivo | Editar el pendiente «Punto Azul», escribir «Almuerzo» | **Pasa**: sale el chip «Almuerzo barrido» y al tocarlo la categoría pasa a Restaurantes. La cuenta no cambia porque hacen falta dos registros iguales, y eso es lo esperado · `capturas/11-*` |
| Bandeja con IA (Apple Pay, aviso, correo) | No en el teléfono | Apple Pay real es de Jürgen y la IA está apagada en producción. Lo cubren los tests y el banco del gateway |

## Regresión de los flujos críticos

| Flujo | Resultado |
|---|---|
| Entrar con Google (instalación nueva y reentrada con «Cargar mis datos y entrar») | Pasa; tras cerrar sesión vuelve «Billetera» S/ 100 · `capturas/16-*` |
| Registrar un gasto | Pasa: «Almuerzo barrido» S/ 23.50, Restaurantes, Efectivo; el saldo baja de 145 a 121.50 |
| Presupuestos (asistente de 6 pasos) | Pasa: «Mis gastos del mes», S/ 500 mensual, avisos al 75 % y al 100 %; sale 21 % gastado |
| Pagos planificados (asistente de 9 pasos) | Pasa: «Internet» S/ 99 cada mes el día 15; «Te falta pagar» sube de 80 a 179 · `capturas/12-*` |
| Estadísticas › Resumen, primera entrada | Sin congelado visible (~3 s con la latencia del conductor incluida); cuenta chica |
| Vaciar datos | Pasa, con dos confirmaciones; el Panel queda vacío y ofrece «Crea tu primera cuenta» |
| Cerrar sesión | Pasa al tercer intento: tras vaciar datos, dos veces «Un momento más» (09:27 y 09:28) mientras sube lo pendiente; a las 09:30 cierra. No se pierde nada (observación) |

Evidencia completa: `~/Claude/entregas/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight/evidencia/`.
La grabación de la sesión (23 min) está en `~/Movies/Device MCP/iPhone de JURGEN 2026-12-04 at 09.08.33.mp4`.

## Hallazgos

| # | Qué | Gravedad | ¿Bloquea el primer TestFlight? | Card |
|---|---|---|---|---|
| H1 | **Yala IA con «Solo gastos».** La presentación ofrece «Mira tanto los gastos como los ingresos por igual», con la vista previa «Tus ingresos cubren los gastos del mes». Además, «¿Cuánto dinero tengo?» explica el modo pero no da lo gastado. El PR #1304 no lo cubre | baja | No | `tablero-yala-ia-con-solo-gastos-la-presentacion-b8ca` |
| H2 | **«Crear mi primer grupo» con una cuenta completa** llega a Compartido sin el formulario si el adopt no relanza la app. El lote L07 solo lo abre tras un relanzamiento: al cerrarse la bienvenida, la marca se retira | baja | No | `tablero-crear-mi-primer-grupo-con-una-cuenta-com-raqp` |

Ticket de los dos: `tickets/backlog/2026-12-04-barrido-qa-2-3-1-antes-primer-testflight.md`.

## Antes de subir el primer TestFlight de 2.3.1

Estos dos puntos no son hallazgos nuevos. Son pasos de la subida que conviene no olvidar:

1. **El esquema de iCloud.** El campo nuevo de Compartido tiene que estar desplegado en Production. Si no,
   `scripts/asc-preflight.sh` frena la subida, porque `PersonalCloudKitSchemaParityTests.pendingProductionDeploy` no
   está vacío. Los pasos están en la card de Compartido y en el PR #1311.
2. **La versión.** `origin/2.3.1` sigue con `MARKETING_VERSION = 2.3` y `CURRENT_PROJECT_VERSION = 16`, y Ajustes
   enseña «Versión 2.3 (Build 16)» · `capturas/13-*`. El encargo de subida la pasa a 2.3.1, como hicieron las subidas
   de 2.2 y 2.3.

## Observaciones sin card

- **Cerrar sesión justo después de vaciar los datos** pide «Un momento más» durante unos 2,5 min, mientras sube lo
  borrado. El guardia hace lo correcto y no se pierde nada. El texto dice «unos segundos». El ticket más cercano es
  `cloud-signout-upstream-rejections-with-a-healthy-pull-say-a-moment-more`.
- Cerrar «Nuevo gasto» sin escribir nada, después de crear una cuenta desde su hoja, pregunta «¿Descartar este gasto?»:
  la cuenta elegida cuenta como cambio.
