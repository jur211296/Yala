---
id: 2026-12-14-maquetas-mascota-yala
status: done
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-14
source: Encargo «Maquetas: mascota de Yala, dónde, cómo y nombre (solo propuesta, sin código)» (14-dic-2026). Card YAL-438 (https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas).
---
# Maquetas: mascota de Yala — dónde, cómo, forma y nombre

Card: [YAL-438](https://linear.app/yala-pe/issue/YAL-438/mascota-donde-va-como-se-mueve-su-forma-y-su-nombre-maquetas).

## Qué se entregó

- Artifact visual con 14 decisiones, cada una con su recomendada, su porqué y un selector que se guarda en el artifact.
  Publicado: https://claude.ai/artifact/3MLc72AsxtckvH5BeMyrAq. Fuente y copia: `docs/propuestas/2026-12-14-mascota-yala/`
  (`fuente/build.py` genera `index.html`; `fuente/formas.py` dibuja las mascotas en SVG).
- **Dónde:** los siete sitios del 14-nov con la captura de hoy (Yala Dev en el simulador, datos ficticios) y la
  propuesta dibujada encima, cada uno con qué muestra, qué dice, cuándo sale, cuándo se calla y por qué aporta. Aparte,
  tres extras: widget, Live Activity y Grupos.
- **Comportamiento:** diez estados con reproductor (forma, fondo, más lento, simular Reducir movimiento), tabla de un
  vistazo, cuándo se calla, cómo se apaga, accesibilidad, claro y oscuro, y rendimiento con cifras medidas separadas de
  las estimadas.
- **Forma:** A Gota lisa, B Gota de vidrio, C Gota alcancía y D Moneda, todas con las mismas ocho expresiones.
- **Nombre:** diez candidatos (Yali, Yalitto, Solcito, Senci, Bolsi, Kusi, Centi, Gotita, Yalo, Moni) con razón,
  sonido en español e inglés y revisión rápida en web, App Store, INDECOPI, USPTO y EUIPO/TMview, con el aviso de que
  no es asesoría legal.
- **Personalización:** qué cambia y qué no, gratis frente a Pro, y un probador con color, accesorio y nombre propio.
- Quince referencias de Inspicado con su enlace y copia local en `referencias/` (ficha en `referencias/README.md`),
  separadas de los diseños propios.
- Recomendación en una línea: Gota alcancía, discreta, en los siete sitios, nombre Yali sujeto a revisión legal, y
  color, accesorio y nombre propio gratis.
- Ticket de construcción con la recomendada por defecto: `tickets/backlog/2026-12-14-mascota-yala-construir.md`, card
  [YAL-439](https://linear.app/yala-pe/issue/YAL-439). Jürgen elige; su elección manda sobre el ticket.

## Lo del 14-nov

No se reabre. Lo único que tocaría es la forma si eligiera la Moneda (deja de ser una gota); el artifact lo marca.

## Decisión incorporada (Jürgen, 14-dic-2026 11:43)

Las maquetas de UX/UI de Yala usan el conector Inspicado para buscar referencias de otras apps de finanzas, citan el
enlace de lo que usan y guardan copia local; no se hace scraping masivo, porque lo prohíben sus condiciones. Esta
propuesta la cumple: quince pantallas buscadas una a una, cada una con su enlace y su copia en `referencias/`. Queda
aquí y en `referencias/README.md` porque `.claude/rules/` está fuera del toca de este encargo; la regla durable es
trabajo aparte.

## Hallazgo

Con la lectura de registros fallida (`-uitest-records-load-fails`), Estadísticas › Resumen enseña «Sin datos aún» y
S/ 0 en vez de un error; solo Registros dice «No pudimos cargar tus registros». Card
[YAL-440](https://linear.app/yala-pe/issue/YAL-440).

## Sin cambios de código

Ningún fichero de la app cambió: solo docs y tickets. Sin arnés: bastaron los argumentos de prueba que ya existen y un
gasto guardado a mano para la pantalla «Gasto guardado».
