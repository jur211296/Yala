---
id: mascota-pieza-4-habla-en-cada-pestana
status: done
priority: medium
area: "mascota-yala-ia"
created: 2026-12-19
updated: 2026-12-19
source: "encargo 2026-12-19 · Mascota 4/4 (card YAL-623, opción 7A)"
---

# Mascota 4/4: la Gota habla en cada pestaña

Opción 7A de la revisión profunda de la mascota (card YAL-618, aprobada por Jürgen): cada pestaña tiene siempre una
Gota que dice lo más útil del momento. Cierra la implementación de las siete opciones.

## Qué cambia para quien usa Yala

- **Panel:** «Tu salud financiera» ya no es una tarjeta muda. La dice la Gota de 56 pt: «Tu salud financiera está en
  80.», el paso breve («Para subirla, intenta guardar algo de lo que entra.») y, si la hay, la línea de lo que la nota no
  ve; el anillo con la nota va dentro del globo, a la derecha. Tocarla abre el desglose, como antes.
- **Estadísticas:** «Para decidir hoy» sale de la Gota, un globo por acción (lo que falta pagar, el presupuesto pasado o
  en riesgo, el gasto que sube), con su enlace: «Ver presupuesto ›», «Ver pagos ›», «Ver tendencias ›». Queda junto al
  resumen con IA que ya dejó la pieza 3.
- **Planificación:** el aviso de presupuesto y «Presupuestos para ti» crecen de 36 a 56 pt y ganan su globo. El aviso
  lleva «Ajustar» y «Dejar así» dentro; «Presupuestos para ti» dice la propuesta con «Ver propuesta ›» (o «Ver
  sugerencias ›» si aún no hay una concreta).
- **Compartido:** la frase de quién te debe pasa de viñeta de 28 pt a la Gota hablando.
- **Bandeja:** la Gota explica, en primera persona, qué llega: «Aquí llega lo que apunté por ti: voz, fotos, Apple Pay
  y pagos que vencen. Revísalo y guárdalo.», siempre a la vista. Con la Bandeja al día, la Gota grande (96 pt) a la
  izquierda dice «Sin borradores pendientes» y qué llegará; entonces la del título se calla, para que no haya dos
  diciendo lo mismo.
- Con la mascota apagada, cada pantalla vuelve a la tarjeta de hoy. Con texto de accesibilidad, la Gota se esconde y el
  texto se queda. VoiceOver lee «Yala IA: …» y la Gota es decoración. Ninguna de estas Gotas se mueve sin parar: saludan
  una vez al aparecer; la única viva es la del «+».
- Nueve textos nuevos en `MascotaBandeja.strings` de los 16 idiomas.

## Decidido sin consultar

- La rama nace de la punta de la pieza 3 (dependencia declarada, PR en cola de auto-merge), no de `origin/2.4`: las dos
  tocan `GotaQueHabla.swift`.
- `GotaQueHabla` admite un lado distinto del mediano (para el vacío grande de la Bandeja) y un accesorio a la derecha
  dentro del primer globo (el anillo de la nota). Sin ellos, todo sigue igual.
- Interruptores: la nota de salud y «Para decidir hoy», el de presupuestos, estadísticas e hitos; Compartido, el de
  Grupos; la explicación de la Bandeja, el de Yala IA (maestro); la Bandeja vacía, el de vacíos.
- En cada globo, el titular en negrita y el detalle en la línea de abajo, en vez de unirlos con un punto: evita
  puntuación por idioma.
- El texto de cada globo conserva el identificador de la fila de antes (`insights_decide_to_pay`,
  `mascota_presupuesto_aviso_texto`, `presupuestosIA_paraTi_entrada_texto`, `groups_mascota_frase`, `inbox_explainer`,
  `health_compact_message`) y los botones el suyo (`mascota_presupuesto_aviso_ajustar`, `presupuestosIA_paraTi_entrada`):
  VoiceOver y las pruebas leen lo mismo.
- «Ocultar montos» sigue rigiendo solo en el Panel: la nota de salud no es un monto; el aviso de presupuesto y la frase
  de Compartido ya traían su versión sin cifras.
- La Bandeja vacía va a 96 pt con texto normal y a 56 pt con texto de accesibilidad.

## Saltado o asumido sin preguntar

- Mobbin: no hay conector de Mobbin en la sesión; se validó contra las referencias de Mobbin que trae la revisión
  aprobada (Duolingo con Duo a la izquierda y su globo con cola).
- Capturas «antes»: las reales del 18-dic de la propuesta aprobada (`docs/propuestas/2026-12-18-…/img/` 01, 06, 11, 12,
  13 y 18).
- «Pérdida por tipo de cambio» no vive en los ficheros de la pieza (es otra tarjeta del Panel, fuera del `toca:`): no
  pasa a la Gota. «Para subirla, intenta guardar algo» sí, porque es el paso de la nota.
- `PanelHealthSection.swift` no necesitó cambios: pasa la nota a la tarjeta, que es la que decide.

## Pruebas

- `YalaTests/MascotaBandeja/MascotaPestanasTests` (nueva, 6 casos) y `MascotaBandejaTests` actualizada (claves y vacío).
- Unitarias del alcance: 17 suites, 135 casos, verde.
- Interfaz: las 16 clases que elige el script del gate más `PanelHealthCompactUITests` (lee la etiqueta de la nota):
  17 clases, 43 casos, verde.
- Build de `Yala` y `Yala Dev` sin avisos en lo tocado. Revisor con checklist: no aplica (nada de nube, dinero ni fechas).
- Capturas antes y después (Yala Dev, iPhone 17 Pro, claro y oscuro) en
  `capturas/2026-12-19-mascota-pieza-4-habla-en-cada-pestana/`.

## Encontrado

- Estadísticas › Resumen sigue enseñando «Tu salud financiera» como tarjeta con barras (la franja, `FranjaSalud…`, fuera
  del `toca:`). En el Panel ya la dice la Gota; si se quiere igual en Estadísticas, es otra pieza.
- La tarjeta «Pérdida por tipo de cambio» del Panel tampoco pasa a la Gota (fuera del `toca:`).
- Fuera del `toca:`, por la regla del índice de QA: el fragmento
  `qa/coverage/mascota-yala-ia/2026-12-19-mascota-pieza-4-habla-en-cada-pestana.json` y las capturas en `capturas/`.

## Lección

- Cuando una pantalla ya tiene una Gota hablando abajo (el vacío) y la pieza pide otra «siempre visible» arriba, las dos
  dicen casi lo mismo: hay que decidir cuál calla, no ponerlas las dos.
