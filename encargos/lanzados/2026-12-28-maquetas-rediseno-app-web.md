Yala
# App web (app.yala-app.pe): propuesta visual de rediseño UI/UX con Mobbin y mascota
---
card: YAL-800
escrito: 2026-12-28
cierre: cierra-sola
esfuerzo: high
release: no
pruebas-ui: no
toca: tickets/done/maquetas-rediseno-app-web.md
---

## Contexto

Escrito el 2026-12-28. Jürgen entró hoy a `app.yala-app.pe` y dijo (t2592u): «siento que hay demasiadas cosas que parecen IA: degradados, widgets mal ordenados, colores, no veo a la mascota, veo muy poco esfuerzo de UI/UX. Necesitamos mejorarla urgente».

Eligió lanzar primero una **sesión de diseño con Mobbin y la identidad real de Yala 2.4** que le entregue una **propuesta interactiva viva** para aprobar antes de tocar el código (t2592s14029), y pidió explícitamente: **«que la sesión espere mi voto»** (t2593u, modo manual).

La app web vive en `webapp/src/client/` y fue sumando funcionalidad desde noviembre sin una pasada real de diseño ni la identidad y mascota de la app de iPhone 2.4.

## Qué se pide

1. **Auditoría rápida de la interfaz actual (`webapp/src/client/`):**
   - Inspecciona las pantallas reales actuales de `app.yala-app.pe` (navegación, Panel, Registros, Bandeja, Planificación, Grupos, Estadísticas) y su CSS/tema actual.
   - Identifica puntualmente qué se siente «generado por IA»: degradados decorativos, tarjetas/widgets mal jerarquizados o desordenados, colores fuera de la paleta de Yala, espaciado flojo, tipografía sin jerarquía y ausencia de la mascota.
2. **Referencias reales en Mobbin (regla de Jürgen del 17-dic):**
   - Busca en Mobbin de 3 a 5 referencias concretas de apps web de finanzas personales / dashboards modernos, limpios y sobrios (citar app y exactamente qué tomas de cada una: layout, jerarquía de cifras, densidad, sidebar, tarjetas, estados vacíos).
   - Mira también `~/Claude/referencias-ui/README.md` si aplica.
3. **Alineación 100 % con la identidad real de Yala 2.4:**
   - Lee los tokens reales del Design System de iOS (`Yala/App/DesignSystem/`) y los assets reales de la **mascota de Yala** (incluyendo sus poses, usos en estados vacíos, esperas y Yala IA) para que `app.yala-app.pe` se sienta hermana directa de la app de iPhone — no un sitio distinto.
   - Cero degradados gratuitos, cero brillos neón, cero «cards genéricas de IA». Jerarquía tipográfica clara, superficies limpias, buen uso del espacio en escritorio (responsive también en ancho medio), modo claro y modo oscuro fieles a Yala.
   - Define dónde y cómo vive la **mascota** en la web (por ejemplo: bienvenida / estado vacío / Yala IA / momentos de apoyo) con criterio y sin estorbar.
4. **Entregable: Artifact interactivo vivo en Claude (regla de Jürgen del 22-dic):**
   - Construye un **artifact interactivo vivo en Claude** donde Jürgen pueda:
     - Ver el diagnóstico «qué se veía a IA hoy vs. qué cambia».
     - Navegar de forma interactiva por la propuesta completa en **modo claro y modo oscuro**: Panel (con widgets bien ordenados y jerarquía real), Registros, Bandeja, Planificación (Presupuestos, Pagos planificados, Cuotas, Metas), Grupos y Estadísticas, además del shell de navegación y la presencia de la mascota.
     - Comparar 2 direcciones visuales si tiene sentido en algún punto clave (o una dirección principal muy trabajada con variantes concretas de layout del Panel y presencia de la mascota) y votar directo.
   - Todo el texto en **español neutro latinoamericano** (nunca español de España ni inglés mezclado).
   - Verifica visualmente que no haya textos superpuestos, recortes ni elementos rotos antes de mostrarlo.
5. **Plan de implementación por piezas:**
   - Incluye al final del artifact (y en la nota `tickets/done/maquetas-rediseno-app-web.md`) el desglose limpio en piezas pequeñas (máx. ~15 archivos por sesión, ~2 h cada una) para encolar en cuanto Jürgen apruebe el diseño.
6. **Modo manual — esperar el voto de Jürgen:**
   - Esta sesión corre en **modo manual**. Cuando el artifact interactivo esté listo, preséntaselo a Jürgen y **quédate abierta esperando su voto y sus comentarios directos** antes de cerrar.
   - Commits y PR sin firma de IA (el hook la rechaza).

## Qué NO hay que tocar

- No modifiques código productivo de `webapp/` ni despliegues nada en esta sesión: es solo auditoría + propuesta visual interactiva.
- No cierres ni hagas PR final sin el voto de Jürgen.
