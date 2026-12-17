---
id: 2026-12-14-mascota-construir-iconos-info-ajustes-resto
status: done
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-15
card: YAL-456
source: "Pieza 10 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Decisiones finales de Jürgen del 14-dic-2026, 20:40."
---

# Mascota Yala IA: el (i) con mascota en Ajustes, bienvenida, Grupos y el resto de la app

Card: [YAL-456](https://linear.app/yala-pe/issue/YAL-456). Construcción completa: `tickets/backlog/2026-12-14-mascota-yala-construir.md`.

## Qué pide

Barrer los `info.circle` de los ficheros del encargo y decidir uno por uno:

- **Es un (i) de ayuda** (explica algo) → pasa a la Gota de la pieza base, sin cambiar comportamiento ni texto.
- **No es un (i)** (advertencia, estado o decoración) → no se toca y se anota aquí con el motivo.

Con la mascota apagada vuelve el (i) de siempre. En hojas de cobro, de cancelación o con cuenta atrás no aparece la mascota. Sin textos nuevos.

## Qué se hizo (2026-12-15)

Cinco (i) de ayuda pasan a la Gota (`MascotaInfoCirculo`, variante `.gotaSola`), sin cambiar texto ni comportamiento. Con la mascota apagada vuelve el mismo `Image(systemName:)` de antes.

| Fichero | Qué había | Qué pasó |
|---|---|---|
| `Groups/GroupExpenseFormView` | `info.circle.fill` junto a los avisos de conversión y de cambio de grupo | Gota |
| `Settings/BudgetsFavoritesSettingsView` | `info.circle.fill` en la cabecera informativa | Gota |
| `Settings/TabBarConfigView` | `info.circle.fill` en la cabecera informativa | Gota |
| `Settings/ConectaTuIA/ConectaTuIAGuide` | `info.circle` en la nota de ChatGPT | Gota |
| `Shared/LimitReachedBanner` | `info.circle.fill` del aviso del plan gratis en Presupuestos | Gota (no es hoja de cobro, cancelación ni cuenta atrás) |
| `Onboarding/OnboardingView:1185` | pista de lo que falta para seguir en el paso del saldo | No se toca: es validación, no ayuda |
| `Settings/CloudConsentView:24` | solo un comentario | No se toca: no se dibuja |
| `Settings/FAQView:42` | icono de la sección General | No se toca: decoración |
| `Settings/iCloudSyncSettingsView:263` | nota de estado «sin conexión» | No se toca: estado |
| `Shared/ContextualGuideBanner:273` | icono de `accountForm`, que es descartable y pinta `lightbulb.fill` | No se toca: nunca se dibuja |
| `Shared/IconColorPickerSheet:198` | símbolo que elige el usuario | No se toca: contenido del usuario |
| `Subscription/DowngradeResolutionSheet:269` | advertencia en rosa de la hoja de bajar de plan | No se toca: hoja de cambio de plan y advertencia |

**Capturas:** 36 de Yala Dev en el simulador, seis sitios en claro, oscuro y AX5, con y sin mascota: `~/Claude/entregas/2026-12-15-mascota-construir-iconos-info-ajustes-resto/evidencia/`. Antes/después en el artifact https://claude.ai/artifact/MsTeXU7if2qwkkMDbjTeNb.

## Decidido sin consultar

- Variante `.gotaSola` en línea (precedente de la base en `HintPopoverContent`), no el círculo de 22 pt: aquí el (i) acompaña a un texto.
- 20 pt que crecen con la letra (`@ScaledMetric`, relativo al estilo del texto vecino), con el tope de 64 pt. Fija, en AX5 quedaba diminuta junto al (i) original.
- El aviso del plan gratis de Presupuestos cambia (es informativo); la hoja de bajar de plan no.
- El «antes» se capturó con la build nueva y la mascota apagada, que pinta el código original por contrato.

## Saltado o asumido sin preguntar

- Una primera build salió con la configuración `Debug` (bundle de producción). Se borró del simulador sin abrirla y se recompiló con `Debug-Dev`.
- `OnboardingView` no se toca: su (i) es validación, y además lo tocaba otra sesión.
- Sin pruebas nuevas (lo dice el encargo); las de interfaz de las pantallas tocadas las corrió el gate.

## Lección

Una Gota de tamaño fijo en lugar de un SF Symbol rompe el texto grande sin que nada falle: el símbolo crecía con la fuente y la imagen no. Al sustituir un símbolo en línea por una vista, el tamaño va con `@ScaledMetric` relativo al estilo del texto vecino.
