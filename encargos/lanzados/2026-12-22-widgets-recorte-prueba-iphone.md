Yala
# Prueba previa al recorte de widgets: un widget oculto de la galería sigue al día en pantalla bloqueada y iPhone real

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-687
escrito: 2026-12-22
pruebas-ui: si
toca: docs/auditorias/2026-12-21-widgets-widgetkit/, capturas/2026-12-22-prueba-retiro-iphone/, tickets/done/widgets-recorte-prueba-iphone.md
---

## Contexto

Antes de reducir los widgets de 15 a 8 hay que comprobar que quien ya tiene puesto uno de los retirados lo sigue viendo al día. En simulador y pantalla de inicio ya funcionó; faltan la pantalla bloqueada y un iPhone real.

Sale de la auditoría de los widgets de iOS (card YAL-680, PR #1656): `docs/auditorias/2026-12-21-widgets-widgetkit/README.md` (y `propuesta.html`, con las maquetas de los ocho; versión visual: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1). Léela antes de tocar nada. Si el PR #1656 todavía no entró en `2.4`, está en la rama `encargo/2026-12-22-auditoria-widgets-widgetkit-propuesta`: léela con `git show`, no esperes el merge.

El 22-dic-2026 Jürgen aprobó en esa card las cinco recomendaciones: 1B, de 15 a 8 widgets con «Registrar» primero; 2A, los de la pantalla bloqueada pasan a ser un tamaño más de su widget; 3A, quitar la tarjeta en vivo de presupuesto y dejar la notificación (sustituye lo aprobado el 8-dic para esa tarjeta); 4A, los widgets obedecen al ojo de ocultar montos; 5A, medir qué widgets hay puestos, en la misma versión del recorte. Condición suya: antes de construir, probar en la pantalla bloqueada y en un iPhone real que un widget oculto de la galería sigue al día.

Los ocho que quedan: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos planificados, Grupos y Resumen del mes. Los retirados se OCULTAN de la galería con `disfavoredLocations`; no se borran ni se dejan sin tamaños, porque a quien ya los tiene puestos se le congelarían con una cifra vieja.

## Qué se pide

1. Repite la prueba de la auditoría con una app mínima aparte (identificador propio, fuera del target de Yala), ahora también con widgets de pantalla bloqueada: círculo y rectángulo, además de uno de inicio. Versión 1 con los widgets a la vista; se ponen; versión 2 que los oculta con `disfavoredLocations` en todas las ubicaciones donde se ofrecen.
2. Comprueba en simulador la pantalla bloqueada, y después **en el iPhone 14 de QA** (UDID 00008110-001A35A6267A401E, por Device MCP) inicio y pantalla bloqueada: tras actualizar, el que estaba puesto sigue ahí, cambia cuando la app cambia el dato, sigue al día tras reiniciar el teléfono, y ya no se ofrece en la galería.
3. Escribe el resultado en `docs/auditorias/2026-12-21-widgets-widgetkit/prueba-retiro-iphone.md`: primera línea **PASA** o **NO PASA**, y una tabla por caso (simulador o iPhone, inicio o bloqueada, versión de iOS, qué pasó) con capturas. Las piezas siguientes leen ese archivo.
4. Si el iPhone 14 no está conectado, está ocupado o hace falta una mano para desbloquearlo o confiar en la app, haz todo lo del simulador y pide lo que falta con `BLOQUEANTE:`. No des por buena la prueba solo con simulador.
5. Si NO PASA, no busques la solución en código: deja las opciones con recomendación y la card en «Espera decisión».
6. Al terminar, quita la app de prueba del iPhone 14 y de los simuladores.
7. Entrega final: artifact visual de Claude que facilite decidir; no Markdown, PDF ni documento de puro texto (el archivo del punto 3 es el registro del repo).

## Qué NO hay que tocar

- Ningún archivo de `Yala/`, `YalaWidgets/` ni sus pruebas. No instales ni cambies Yala en el iPhone 14.
- El iPhone personal de Jürgen.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

`prueba-retiro-iphone.md` dice PASA o NO PASA, con evidencia en iPhone real y en pantalla bloqueada, cifra que cambia después de ocultar el widget y tras reiniciar. Ningún widget de Yala cambió.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente en el código.
- Commits y PR **sin firma de IA**.
- Compila una vez (`build-for-testing`, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 por Device MCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas.
- Textos nuevos en todos los idiomas de la extensión, en español neutro latinoamericano para es-419.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción (gateway, panel, Supabase, CloudKit, APNs) ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **Tamaño:** cabe entero en un PR (registro, capturas y ticket). Asumido.
- **Simulador:** uno temporal, borrado al final, para no tocar el de Yala. Asumido.
- **Control:** se agrega un cuarto widget que nunca se oculta, para saber que la galería se lee bien. Asumido.
- **Ubicaciones ocultas:** las cinco que ofrece iOS. Asumido.
- **Capturas del iPhone:** recortadas; la pantalla bloqueada tenía avisos personales. Asumido.
- **Decisión de Jürgen, no asumida:** cómo sigue el recorte tras el NO PASA (opciones en el registro).
