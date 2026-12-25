---
id: maquetas-ofertas-campanas-pro
status: done
priority: medium
area: subscription
created: 2026-12-25
updated: 2026-12-25
source: Encargo «Maquetas: cómo se ven las ofertas y campañas de Yala Pro», card YAL-42 (https://linear.app/yala-pe/issue/YAL-42).
---
# Maquetas: cómo se ven las ofertas y campañas de Yala Pro

Card: [YAL-42](https://linear.app/yala-pe/issue/YAL-42). La elección de propuesta queda en la card; construir va aparte.

## Qué se entregó

- Artifact: https://claude.ai/artifact/NapuXP6iTpzp6hs5Qymvjy. Compara la app de hoy con tres propuestas, por persona (nunca tuvo, ya estuvo, Pro hoy),
  pantalla, iPhone (17 Pro Max y SE) y aspecto (claro, oscuro, letra grande). Tiene tres decisiones para marcar.
- **A · En el plan:** la rebaja va en la tarjeta del plan anual y en «Hoy pagas»; se anuncia solo en la fila de Ajustes.
- **B · Banda con fecha (recomendada):** una banda arriba de la página y el aviso de Pro del Panel, que ya existe.
- **C · Hoja propia:** una hoja que se abre una vez por campaña.
- Seis referencias de Mobbin: Craft, Crouton, LinkedIn, Plum, Origin y Pillow (esta, como lo que no se toma).

## Lo que condiciona construirlo (ayuda pública de Apple, leída el 25-dic-2026)

- La oferta promocional firmada solo llega a quien tiene o tuvo suscripción. Para quien nunca tuvo, la vía es un
  **código de oferta**, que puede sumarse al mes gratis (primero el mes, luego el precio del código).
- La recuperación exige al menos 1 mes pagado: quien solo usó la prueba queda fuera y le toca la promocional.
- Apple enseña sola su hoja de recuperación dentro de la app. Hay que frenarla para que no salga junto a «Vuelve a
  Yala Pro».
- **Sin comprobar en el entorno de pruebas:** lo anterior, y que el paso de mensual a anual con oferta empiece en la
  siguiente renovación, como dicen las capturas de «Pro hoy».

## Decidido sin consultar

- Oferta de ejemplo: primer año a $19.99 en vez de $29.99, «Oferta de Año Nuevo», hasta el 6 de enero. No fija precio.
- «Pro hoy» se dibuja con el plan mensual. Al anual no se le ofrece nada.
- Sin cuenta atrás: se dice la fecha.
- Letra grande solo en el iPhone SE, el caso más apretado.

## Saltado o asumido sin preguntar

- Sin captura de la hoja donde se escribe el código: la pinta Apple.
- Ningún XCUITest: las capturas salen de `simctl` con un argumento de lanzamiento. El código de la maqueta no se subió;
  quedó como parche en `~/Claude/entregas/2026-12-25-maquetas-ofertas-campanas-pro/maqueta-ofertas.patch` (Max).

## Encontrado

- En el iPhone SE, la mascota y el «+» del Panel tapan parte de la tarjeta de salud financiera. Pasa hoy, sin ninguna
  propuesta.
- En A, con letra grande, la fecha se corta en la insignia del plan («Hasta el 6…»). El artifact lo cuenta en contra.
