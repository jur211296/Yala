---
id: 2026-12-30-salud-propuesta-de-limite-dice-por-el-promedio
status: backlog
priority: medium
area: "app, l10n"
created: 2026-12-30
updated: 2026-12-30
source: Sesión de YAL-893 (salud financiera en la web).
toca:
  - Yala/Resources/de.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/en.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/en-GB.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/fr.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/it.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/ja.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/nl.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/pl.lproj/SaludFinancieraDetalle.strings
  - Yala/Resources/zh-Hans.lproj/SaludFinancieraDetalle.strings
---
# Salud financiera: en ocho idiomas la propuesta de límite dice otra cifra

**Qué pasa.** En la nota de salud, «Ajusta el límite a lo real» dice cuántas veces te pasaste y lo gastado en promedio. En español:
«Comida se pasó en 3 de los últimos 4 períodos, en promedio S/ 520». En inglés (los dos), alemán, francés, italiano, japonés, neerlandés,
polaco y chino la frase dice que te pasaste POR S/ 520 en promedio («went over … by S/ 520 on average»). Con un límite de S/ 500 te
pasaste por mucho menos.

**Medido.** `saludDetalle.improve.adjust.detail` recibe `propuesta.promedio`, que es el promedio de lo gastado en los 4 períodos
(`SaludFinancieraDetalleLogica.propuestaDeLimite`).

**Arreglo.** Cambiar esa clave en los nueve archivos. La web ya va corregida: sus textos están en `ajustarDetalle`, en
`webapp/src/client/i18n/areas/salud-financiera.ts`.
