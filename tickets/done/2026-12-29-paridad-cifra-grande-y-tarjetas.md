---
id: 2026-12-29-paridad-cifra-grande-y-tarjetas
status: done
priority: medium
area: "web, app, panel"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - Yala/App/Logic/CifraGrande/CifraGrandeStore.swift
  - webapp/src/client/app/Divisas.tsx
  - webapp/src/client/app/Estadisticas.tsx
  - webapp/src/client/app/Panel.tsx
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/app/panel/GraficaGasto.tsx
  - webapp/src/client/app/panel/Tarjetas.tsx
  - webapp/src/client/app/preferencias.ts
  - webapp/src/client/i18n/areas/panel.ts
  - webapp/src/worker/lecturas/preferencias.ts
  - webapp/src/worker/lecturas/tendencias.ts
  - webapp/supabase/ (migración nueva)
---
# Paridad app y web: Panel: elige tu cifra grande

**Qué gana la persona.** La cifra que eliges en el iPhone manda también en la web, con sus ayudas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-cifra-grande-y-tarjetas`: ahí está cada diferencia con su captura.

**Lleva SQL.** Se aplica en staging y producción antes de desplegar.

## Arreglos

### No puedes elegir qué ver en grande (PANEL-14, media)

- **En el iPhone:** Tocas el rótulo y eliges «Tu saldo hoy», «Tu dinero hoy» o «Te queda»; vale para toda la app.
- **En la web:** Siempre «Tu saldo hoy», con «Tu dinero hoy» debajo. «Te queda» no está en el Panel.
- **Ejemplo, y prueba de cierre:** Eliges «Te queda» en el iPhone (3,000 de ingresos menos 2,100 de gastos = 900): la web sigue abriendo con tu saldo.
- **Arreglo:** Web: el mismo menú en el rótulo y en «Configurar Panel». Para que sea la misma en los dos, sincronizar la elección desde la app.
- **Nota:** La elección se guarda solo en el teléfono.
- **Código iPhone:** `Yala/App/Logic/CifraGrande/CifraGrandeLogic.swift:17`, `Yala/App/Views/Panel/HeroMonthView.swift:139`, `Yala/App/Views/Panel/PanelSectionsConfigView.swift:111`, `Yala/App/Logic/CifraGrande/CifraGrandeLogic.swift:15`, `Yala/App/Logic/CifraGrande/CifraGrandeStore.swift:21`, `Yala/App/Views/Panel/PanelSectionsConfigView.swift`, `Yala/App/Views/Statistics/RecordsTabView.swift:323`, `Yala/App/Views/Statistics/RecordsTabView.swift:361`, `Yala/App/Views/Statistics/StatsHeroView.swift:153`, `Yala/App/Views/Statistics/StatsHeroView.swift:261`, `Yala/App/Views/Statistics/StatsHeroView.swift:364`, `Yala/App/Views/Statistics/InsightsTabView.swift:225`
- **Código Web:** `webapp/src/client/app/Panel.tsx:218`, `webapp/src/client/app/Registros.tsx:582`, `webapp/src/client/app/Registros.tsx:577`, `webapp/src/client/app/Estadisticas.tsx:237-240`

### La gráfica de Tendencias del Panel es otra (PANEL-16, media)

- **En el iPhone:** Una gráfica con selector Saldo, Gastos e Ingresos, la variación contra el período anterior, inicio y cierre, y «Ver proyectado».
- **En la web:** Tarjetas separadas, y una propia con el gasto acumulado contra el período anterior. Sin selector ni proyección.
- **Ejemplo, y prueba de cierre:** El iPhone puede decir «Al 31 dic tendrías 1,850»; en la web no hay esa estimación.
- **Arreglo:** Web: añadir «Ver proyectado» y la variación. Decidir si la gráfica acumulada se lleva a la app.
- **Nota:** La proyección usa el flujo de caja, que en la web se puede calcular desde el 29-dic (falta aplicar su SQL).
- **Código iPhone:** `Yala/App/Views/Panel/TrendsCarouselWidget.swift:110`, `Yala/App/Views/Panel/TrendsCarouselWidget.swift:83`
- **Código Web:** `webapp/src/client/app/panel/Tarjetas.tsx:329`, `webapp/src/client/app/panel/GraficaGasto.tsx:72`

### No hay engranaje por sección ni tamaños de tarjeta (PANEL-19, media)

- **En el iPhone:** Tendencias, Distribución y Planificación tienen «Preferencias»: mostrar, ordenar y elegir el tamaño de cada tarjeta, y restablecer.
- **En la web:** Solo se ocultan u ordenan las dos de Planificación. Las de Distribución siguen lo del iPhone, pero no se cambian desde la web.
- **Ejemplo, y prueba de cierre:** Para quitar «Etiquetas» de Distribución hay que ir al iPhone.
- **Arreglo:** Web: ampliar «Configurar Panel» con las tarjetas de Tendencias y Distribución. El tamaño no hace falta en la web.
- **Código iPhone:** `Yala/App/Views/Panel/PanelSectionPreferencesSheet.swift:238`, `Yala/App/Views/Panel/PanelSectionPreferencesSheet.swift:157`
- **Código Web:** `webapp/src/client/app/Panel.tsx:494`, `webapp/src/worker/lecturas/preferencias.ts:251`

### La gráfica de tasas no deja aislar una moneda (PANEL-18, baja)

- **En el iPhone:** Arrastras el dedo para leer la tasa de un día y tocas una moneda para verla sola.
- **En la web:** Las monedas no se tocan, se ven siempre las dos y la gráfica no dice la tasa de cada día.
- **Ejemplo, y prueba de cierre:** Con dólar y euro, en el iPhone tocas el euro y la gráfica se queda solo con él.
- **Arreglo:** Web: hacer botón cada moneda y leer la tasa del día al pasar el cursor.
- **Nota:** En la web, los valores de cada día solo están en una tabla para lectores de pantalla.
- **Código iPhone:** `Yala/App/Views/Panel/ExchangeRateWidget.swift:241`
- **Código Web:** `webapp/src/client/app/Divisas.tsx:310`

### No hay ayudas «i» por tarjeta (PANEL-37, baja)

- **En el iPhone:** Cada tarjeta tiene una «i» con un ejemplo de cómo leerla, y en Ajustes se apagan.
- **En la web:** Solo el «?» del saldo.
- **Ejemplo, y prueba de cierre:** «Necesidades» no se explica en ningún sitio del Panel web.
- **Arreglo:** Web: una «i» con el mismo texto en cada tarjeta.
- **Código iPhone:** `Yala/App/Views/Panel/InfoSheets/WidgetInfoButton.swift:29`, `Yala/App/Views/Settings/PersonalizationSettingsView.swift:237`
- **Código Web:** `webapp/src/client/app/Panel.tsx:221`

### Tocar la cifra grande no abre Estadísticas en la web (PANEL-52, baja)

- **En el iPhone:** Tocar la cifra o «Ver detalle» abre Estadísticas.
- **En la web:** La cifra no se toca.
- **Arreglo:** Web: enlazar la cifra a Estadísticas.
- **Código iPhone:** `Yala/App/Views/Panel/Sections/PanelHeroSection.swift:45`
- **Código Web:** `webapp/src/client/app/Panel.tsx:215`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (30-dic-2026, YAL-881)

- **PANEL-14.** La cifra elegida viaja en la cuenta y manda en el Panel, en Estadísticas y en Registros, en los dos lados. Se cambia tocando
  su nombre o en «Configurar Panel». «Te queda» con 3,000 y 2,100 da 900 en la app y en la web.
- **PANEL-16.** La tarjeta de Tendencias del Panel tiene Gastos, Ingresos y Saldo, la variación, de dónde partió y «Ver proyectado», con la
  misma pieza que Estadísticas. La gráfica acumulada no se lleva a la app: no hace falta para la paridad.
- **PANEL-19.** «Configurar Panel» muestra, oculta y ordena también las tarjetas de Distribución. Quitar «Etiquetas» en la web la quita en el
  iPhone.
- **PANEL-18.** La gráfica de tasas dice la de cada día al pasar el cursor o con las flechas. **Aplazado:** tocar una moneda para verla sola.
- **PANEL-37.** Cada tarjeta del Panel que está en la app tiene su «?», con el texto de la app.
- **PANEL-52.** La cifra y «Ver detalle» abren Estadísticas con el período y los filtros del Panel.

**Aplazado por Jürgen (29-dic, 19:50):** lo que pasa al tocar una gráfica o su leyenda, hasta que elija entre las propuestas A, B y D.

**SQL:** `webapp/supabase/web9_29_paridad_panel_cifra.sql`, sin aplicar. Va antes de desplegar la web.
