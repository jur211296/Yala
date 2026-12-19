---
id: mascota-pieza-2-vuelven-los-interrogantes
status: done
priority: medium
area: "mascota-yala-ia"
created: 2026-12-19
updated: 2026-12-19
source: "encargo 2026-12-19 · Mascota 2/4 (card YAL-621, opción 3A)"
---

# Mascota 2/4: vuelven los «?» y la Gota explica dentro de la ayuda

Opción 3A de la revisión profunda de la mascota (card YAL-618, aprobada por Jürgen). Sustituye a la decisión del
14-dic («la mascota va dentro de todos los (i)»).

## Qué cambia para quien usa Yala

- Los botones de ayuda vuelven a ser el «?» de siempre (y el (i) propio de cada pantalla), también con la mascota
  encendida. Etiqueta de VoiceOver, área táctil, identificadores y «Mostrar ayudas» no cambian.
- Con la mascota encendida, la ayuda que abre el «?» empieza con la Gota que habla (56 pt, a la izquierda, globo del
  color de las tarjetas con cola):
  - hoja de «Tu saldo hoy»: «Te explico la diferencia entre **tu saldo** y **tu dinero** con un ejemplo.»;
  - hoja de ayuda de cada widget (Panel y Estadísticas): «Te explico qué te muestra **<widget>** y cómo leerlo.»;
  - globos de ayuda de los widgets y del título de la Bandeja: la Gota dice el mensaje del globo. El globo mantiene sus
    280 pt; la Gota va quieta (la del «+» ya se mueve detrás).
- Con la mascota apagada, todo queda como antes.
- Textos nuevos en `Mascota.strings` de los 16 idiomas.

## Decidido sin consultar

- Construido encima de la rama de la pieza 1 (aún sin mergear al empezar) y rebasado sobre `origin/2.4` al abrir el PR.
- Lo que dice la Gota en la hoja de un widget: una frase de presentación con el nombre del widget en negrita (la maqueta
  solo dibujó la de «Tu saldo hoy»).
- En el globo de ayuda, el título queda arriba sin icono y el margen interior baja de `lg` a `md` para que el texto
  quepa junto a la Gota sin ensanchar el globo.

## Saltado o asumido sin preguntar

- Mobbin: no hay conector de Mobbin en la sesión; se validó contra las capturas de Mobbin que ya trae la revisión
  aprobada (`referencias/duolingo-duo-izquierda-math.jpg`, `fable-scout-grande.jpg`).
- Pruebas de interfaz: solo las clases que abren estas ayudas (no las que el selector añade por los cambios de la
  pieza 1).

## Sin la Gota dentro (para la pieza 4 o un lote posterior)

Solo cambió el botón:
- `HeroInfoSheet` (el «?» del hero de Estadísticas, Registros y el mes del Flujo de caja, vía `HeroInfoButton`).
- Las ayudas que abren los `InfoConMascota` (Nuevo registro, Presupuesto, Configurar Panel, Exportar, pago recurrente,
  Dividir boleta, eliminar cuenta, Flujo de caja, tendencia por necesidad).
- Iconos de cabecera que siguen con la Gota sola (`MascotaInfoCirculo(.gotaSola)`): barra de pestañas, Conecta tu IA,
  favoritos de presupuestos, aviso de límite, gasto de grupo; y el banner de `GroupDraftFinalizationScaffold`. No son
  botones de ayuda y están fuera del alcance de esta pieza.

## Pruebas

- `YalaTests/Mascota/AyudaConGotaTests` (nueva) + `GotaQueHablaTests`, `MascotaTests`, `MascotaBandejaTests`: 56 casos verdes.
- Capturas antes/después (Yala Dev, iPhone 17 Pro, claro y oscuro): Panel, hoja de «Tu saldo hoy», hoja de un widget y
  globo de la Bandeja.

## Lección

- Al conducir el simulador con `axe`, el primer toque tras cerrar una hoja a veces se pierde: tocar por identificador y
  esperar 4 s entre pasos, y mirar cada captura antes de darla por buena.
