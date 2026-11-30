# Capturas de la App Store 2.3 · propuesta (30-nov-2026)

**Orden aprobado por Jürgen el 30-nov-2026 (10:58):** el de abajo, con la suplente 14 «Dividir una boleta» en el lugar de
la 09 «Multimoneda». Final: 01 Yala IA · 02 Por foto · 03 Conecta tu IA · 04 Por voz · 05 Estadísticas · 06 Dividir gastos ·
07 Presupuestos · 08 Tus cuentas · 09 Dividir una boleta · 10 Recordatorios. Jürgen autorizó (10:59) que Dan vaya cargando
en la 2.3 las novedades, la descripción y las capturas aprobadas, sin enviar a revisión.

**Otros idiomas (Jürgen, 30-nov-2026, a media tarde):** en inglés (en-US y los idiomas que usan sus capturas, en-GB
incluido) y en portugués (pt-BR y pt-PT), la 09 sigue siendo **Multimoneda**. «Dividir una boleta» va solo en español:
la pantalla sale de un gancho de pruebas con una cevichería de Lima en soles, igual en todos los idiomas.

El set final, renumerado 01–10 en iPhone 6,9", 6,5" e iPad 13", vive en la Max en
`~/Claude/marketing/app-store/2-3/screenshots/final/es/`; la guía de carga para Dan, en
`~/Claude/marketing/app-store/2-3/faltantes-carga/PARA-DAN.md`.

Láminas, pantallas y el molde modificado: `~/Claude/marketing/app-store/2-3/screenshots/` (en la Max). Las pantallas son
de `origin/2.3` del 30-nov, compiladas fuera del repo. Español primero; los otros idiomas, en `OTROS-IDIOMAS.md` de esa
carpeta.

## Orden propuesto (10)

| # | Pill | Titular | Subtítulo | Cambio frente a la 2.2 |
|---|---|---|---|---|
| 01 | Yala IA · Pro | Escríbele a Yala como a una amiga | — | Pantalla 2.3 |
| 02 | Por foto · Pro | Tómale foto a la boleta y listo | Yala lee el comercio, la fecha y el total. | Pantalla 2.3 |
| 03 | Conecta tu IA | Dile a tu IA qué anotar en Yala | Funciona con Claude, ChatGPT y Grok. Tú confirmas cada gasto. | **Nueva** |
| 04 | Por voz · Pro | Dilo como te salga. Yala lo anota | Sin teclear: lo dices y queda en su categoría. | Pasa del 3 al 4 |
| 05 | Estadísticas | Mira a dónde se fue cada sol | Categoría por categoría, sin abrir un Excel. | Pantalla 2.3 |
| 06 | Dividir gastos | Divide gastos con quien quieras | Con tu pareja, un amigo o todo el viaje. Yala lleva la cuenta de quién debe. | **Nueva** (reemplaza Grupos) |
| 07 | Presupuestos | ¿Cuánto te queda este mes? | — | Pantalla 2.3 |
| 08 | Tus cuentas | Todas tus cuentas, sin conectar tu banco | Efectivo, tarjeta y ahorros en un solo panel. Tú decides qué anotas. | Pantalla 2.3 (tarjetas nuevas) |
| 09 | Multimoneda | Soles y dólares, sin calculadora | Cada cuenta en su moneda. Yala hace la conversión. | Pantalla 2.3 (ficha de cuenta nueva) |
| 10 | Recordatorios | Te avisamos antes de cada pago | Luz, teléfono, la cuota de la tarjeta: tú pones la fecha. | Pantalla 2.3 |

Sale «Por captura» (la 04 de la 2.2): es la misma lectura de imagen que «Por foto». Queda como suplente.

## Suplentes (5)

| # | Pill | Titular | Subtítulo |
|---|---|---|---|
| 11 | Avisos del banco | Reenvía el correo de tu banco y Yala lo anota | Cada aviso de compra llega a Yala para que lo confirmes. |
| 12 | Sin repetidos | Si un gasto llega dos veces, queda uno | Yala junta el aviso del banco y el de Apple Pay en un solo registro. |
| 13 | Por captura · Pro | Registra tus transferencias con una captura | Yala saca el monto, el comercio y la fecha. |
| 14 | Dividir una boleta | Una foto a la boleta y cada uno sabe cuánto pone | Yala lee la boleta y la reparte entre todos, aunque no usen Yala. |
| 15 | Tus tarjetas | Diseña la tarjeta de cada cuenta | Plantilla, color y tus últimos 4 dígitos. Tócala y ves su saldo y cuándo pagar. |

## Criterio

- **Pro solo donde lo es en 2.3**: voz, foto, captura y Yala IA (`FeatureGateService`). Conecta tu IA, Compartido,
  Dividir una boleta y el correo del banco son gratis (decisiones de Jürgen del 29-nov). Sin sello «Gratis» suelto.
- **Lenguaje simple**: ni «Bandeja», ni «borrador», ni «Compartido» como nombre de función, ni «duplicados». Sin Yape ni
  ninguna billetera. Sin cifras de rendimiento.
- **Las cifras de los objetos son las de la pantalla** (semilla `ficha`, reloj 13-oct-2026): las mismas que la 2.2.
- «Sin conectar tu banco» (08) y «Reenvía el correo de tu banco» (11) no se contradicen: reenviar un correo no es dar
  las claves del banco. Si entran las dos, conviene que no vayan seguidas.

## Antes de publicar

- **Personas en producción.** El 26-nov, el alta de una persona (marca de persona de Grupos v4) estaba en staging y no en
  producción, y el 29-nov a la noche seguía igual. **Medido el 30-nov a media mañana:** el `/config` público del gateway
  de producción ya da `groupsManifestVersion: 4`, igual que staging, y su `predeploy` no deja desplegar v4 sin la columna
  `is_person` en la base. Falta solo la prueba de una persona real en la build de TestFlight (un minuto, en el iPhone).
  `gateway/RUNBOOK.md` y `docs/RUNBOOK-staging-ddl.md` (entrada g37_01) siguen diciendo «producción pendiente».
- **El molde del repo no se tocó.** Los cambios (láminas nuevas por clave, el id nuevo de la voz) viven en la copia de la
  Max y quedan como propuesta para Frank, si se quiere que `ficha-app-store/` saque las 15 solo.
