Yala
# Los widgets obedecen al ojo de ocultar montos y la curva de Saldo se dibuja en proporción

---
cierre: cierra-sola
esfuerzo: medium
release: no
card: YAL-688
escrito: 2026-12-22
pruebas-ui: si
toca: Yala/App/Services/AppPreferences.swift, Yala/Services/WidgetDataCache.swift, YalaWidgets/Services/WidgetDataService.swift, YalaWidgets/Views/, YalaWidgets/Widgets/, YalaTests/WidgetsOjoYCurva/, tickets/done/widgets-recorte-ojo-y-curva-saldo.md
depende: Yala/widgets-recorte-prueba-iphone
---

## Contexto

Si ocultas los montos con el ojo del Panel, los widgets los siguen mostrando, también en la pantalla bloqueada. Y la curva de Saldo dibuja una baja mínima como una caída en picada.

Sale de la auditoría de los widgets de iOS (card YAL-680, PR #1656): `docs/auditorias/2026-12-21-widgets-widgetkit/README.md` (y `propuesta.html`, con las maquetas de los ocho; versión visual: https://claude.ai/artifact/BB2t3mUn3jgPQs5uuvTap1). Léela antes de tocar nada. Si el PR #1656 todavía no entró en `2.4`, está en la rama `encargo/2026-12-22-auditoria-widgets-widgetkit-propuesta`: léela con `git show`, no esperes el merge.

El 22-dic-2026 Jürgen aprobó en esa card las cinco recomendaciones: 1B, de 15 a 8 widgets con «Registrar» primero; 2A, los de la pantalla bloqueada pasan a ser un tamaño más de su widget; 3A, quitar la tarjeta en vivo de presupuesto y dejar la notificación (sustituye lo aprobado el 8-dic para esa tarjeta); 4A, los widgets obedecen al ojo de ocultar montos; 5A, medir qué widgets hay puestos, en la misma versión del recorte. Condición suya: antes de construir, probar en la pantalla bloqueada y en un iPhone real que un widget oculto de la galería sigue al día.

Los ocho que quedan: Registrar, Saldo, Presupuestos, Gastos, En qué gastas, Pagos planificados, Grupos y Resumen del mes. Los retirados se OCULTAN de la galería con `disfavoredLocations`; no se borran ni se dejan sin tamaños, porque a quien ya los tiene puestos se le congelarían con una cifra vieja.

## Qué se pide

1. Con el ojo cerrado (`AppPreferences.panelAmountsHidden`), todos los widgets que muestran montos los tapan (`••••••`), en la pantalla de inicio y en la bloqueada; al abrirlo, vuelven. Hoy ningún archivo de `YalaWidgets/` lee esa preferencia: pásala por el camino que ya usa la app para sus datos compartidos.
2. Tocar el ojo refresca los widgets en el momento, sin abrir otra pantalla. Borrar los datos de la app lo deja como de fábrica.
3. Que no se escape la cifra por otro lado: VoiceOver, barras o porcentajes que permitan deducirla. Sigue el criterio que ya usa el Panel (`AmountPrivacy`).
4. Curva de Saldo: `BalanceTrendChart.domain` se ajusta siempre al mínimo y al máximo; una baja de 0.2 % debe verse chica y un cambio grande, grande. Cubre saldo cero, negativo y serie plana.
5. Pruebas en `YalaTests/WidgetsOjoYCurva/` y capturas antes y después de Saldo, Gastos y uno de pantalla bloqueada.

## Qué NO hay que tocar

- No ocultes, juntes ni agregues widgets: va en las piezas siguientes.
- Las tarjetas en vivo. El comportamiento del ojo dentro de la app.
- Solo se escriben los archivos de `toca:` y los índices generados que exige el cierre.

## Cómo se sabe que está bien

Con el ojo cerrado ningún widget enseña un monto, tampoco a VoiceOver; al abrirlo vuelven. Una baja de 0.2 % en Saldo se ve casi plana. Pruebas en verde.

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

## Paso 0 — decisiones

> Resueltas en SEMI: todas menores y reversibles.

**D1 · ¿Qué queda a la vista con el ojo cerrado?** → el símbolo y la máscara de la app; barras, aros, curvas y porcentajes se quedan.
Por qué: es el criterio del Panel (`AmountPrivacy`), y ningún widget deja una cifra visible con la que deducir las demás. Alternativa descartada: ocultar también las gráficas; dejaría widgets vacíos y otro criterio que el Panel.

**D2 · ¿Por dónde llega el ojo al widget?** → una clave suelta del App Group, como «Comparar con el período anterior», y no un campo de la foto.
Por qué: un campo nuevo mal leído apaga todos los widgets. Abierto se guarda como ausente, y `clearCache` lo borra.

**D3 · ¿Cuándo es «chico» un cambio de saldo?** → la escala abarca al menos un quinto de lo que vale el saldo: 0.2 % ocupa el 1 % del alto; 10 %, la mitad; desde el 15 %, casi todo.
Alternativa descartada: anclar en cero; una baja del 10 % se vería casi plana.

**D4 · ¿Dónde viven la escala y la máscara?** → `WidgetInsightsLogic.swift`, fuera de `toca:`, más los textos de `YalaWidgets/Resources/`.
Por qué: `YalaTests` no compila la extensión y el encargo pide textos en todos los idiomas. Ningún PR abierto los toca.
