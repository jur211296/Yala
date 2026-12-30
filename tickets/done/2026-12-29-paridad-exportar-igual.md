---
id: 2026-12-29-paridad-exportar-igual
status: done
priority: high
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Registros.tsx
  - webapp/src/client/app/csv.ts
  - webapp/src/client/i18n/areas/registros-detalle.ts
  - webapp/src/worker/lecturas/registros.ts
---
# Paridad app y web: Exportar: el mismo archivo

**Qué gana la persona.** El archivo trae los mismos registros, el mismo orden y las mismas columnas.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-exportar-igual`: ahí está cada diferencia con su captura.

## Arreglos

### Con «Solo gastos», la web exporta sin los ingresos y la app los incluye (REG-06, alta)

- **En el iPhone:** El archivo lleva también los ingresos y lo avisa: «Incluye también los ingresos que no ves en «Solo gastos».»
- **En la web:** El archivo solo lleva gastos y no avisa.
- **Ejemplo, y prueba de cierre:** Mes con 20 gastos y 1 sueldo: la app exporta 21 registros y la web, 20.
- **Arreglo:** Exportar sin el recorte de «Solo gastos» y enseñar el mismo aviso.
- **Código iPhone:** `Yala/App/Views/ExportWizard/ExportRecordsView.swift:229`, `Yala/Utils/TransactionsExportService.swift:302`
- **Código Web:** `webapp/src/client/app/Registros.tsx:288`, `webapp/src/client/app/Registros.tsx:386`

### El archivo que exporta la web deja fuera las cuentas excluidas de estadísticas (REG-07, alta)

- **En el iPhone:** Salen todas las cuentas, también las excluidas de estadísticas.
- **En la web:** Los registros de una cuenta excluida de estadísticas no salen en el archivo (en la lista tampoco salen, igual que en la app), y no se dice.
- **Ejemplo, y prueba de cierre:** Cuenta «Negocio», excluida de estadísticas, con 40 registros: la app los exporta y la web exporta 0 de ellos.
- **Arreglo:** En la petición de exportar, no aplicar la exclusión de esas cuentas o avisar de cuántos quedan fuera.
- **Código iPhone:** `Yala/App/ViewModels/ExportFiltersStepViewModel.swift:103`, `Yala/Utils/TransactionsExportService.swift:302`
- **Código Web:** `webapp/src/worker/lecturas/registros.ts:176`, `webapp/src/worker/lecturas/registros.ts:265`

### La hoja de exportar de la web no deja elegir qué sale ni dice cuánto (REG-49, media)

- **En el iPhone:** Hoja propia: período (Todo, Este año, Este mes, Fechas…), filtros en «Más opciones», y abajo «Saldrán N registros · del X a hoy».
- **En la web:** Exporta lo que tengas filtrado en Registros. La hoja solo pide formato y columnas y no dice cuántos registros ni de qué fechas.
- **Ejemplo, y prueba de cierre:** Abrir y exportar sin tocar nada: la app saca todo el historial; la web, solo este mes.
- **Arreglo:** Decir en la hoja el período, los filtros y cuántos registros saldrán, y ofrecer «Todo».
- **Código iPhone:** `Yala/App/Views/ExportWizard/ExportRecordsView.swift:43`, `Yala/App/Views/ExportWizard/ExportRecordsView.swift:87`, `Yala/App/Views/ExportWizard/ExportRecordsView.swift:771`
- **Código Web:** `webapp/src/client/app/Registros.tsx:375`, `webapp/src/client/app/Registros.tsx:841`

### La web no exporta los grupos (REG-51, media)

- **En el iPhone:** «Incluir mis grupos» añade un archivo aparte con los gastos de tus grupos.
- **En la web:** No existe.
- **Arreglo:** Interruptor que genere el segundo archivo con las mismas columnas.
- **Código iPhone:** `Yala/App/Views/ExportWizard/ExportRecordsView.swift:734`, `Yala/App/Views/ExportWizard/ExportRecordsView.swift:861`
- **Código Web:** `webapp/src/client/app/Registros.tsx:841`

### La web exporta 5,000 registros como máximo (REG-50, baja)

- **En el iPhone:** Sin tope.
- **En la web:** Corta en los 5,000 más recientes y lo avisa.
- **Ejemplo, y prueba de cierre:** Historial de 8,200 registros: la app exporta todos; la web, 5,000.
- **Arreglo:** Subir el tope o partir la descarga por años sin que la persona lo haga a mano.
- **Código iPhone:** `Yala/Utils/TransactionsExportService.swift:176`
- **Código Web:** `webapp/src/client/app/csv.ts:107`, `webapp/src/client/app/Registros.tsx:394`

### El archivo de la web va al revés (REG-52, baja)

- **En el iPhone:** Del registro más antiguo al más reciente.
- **En la web:** Del más reciente al más antiguo.
- **Ejemplo, y prueba de cierre:** Primera fila de un año completo: 1 de enero en la app, 31 de diciembre en la web.
- **Arreglo:** Invertir las filas antes de escribir el archivo.
- **Código iPhone:** `Yala/Utils/TransactionsExportService.swift:280`
- **Código Web:** `webapp/src/client/app/Registros.tsx:400`, `webapp/src/worker/lecturas/registros.ts:324`

### Falta la columna «Tarjeta» en la web (REG-53, baja)

- **En el iPhone:** Si tienes una tarjeta con varias monedas, sale una columna con su nombre.
- **En la web:** No se ofrece.
- **Arreglo:** Añadir la columna cuando haya una tarjeta con líneas.
- **Código iPhone:** `Yala/Utils/TransactionsExportModels.swift:92`
- **Código Web:** `webapp/src/client/app/csv.ts:44`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-865)

El archivo de la web es el del iPhone: del registro más antiguo al más reciente, sin tope, con las cuentas excluidas de estadísticas, con los
ingresos en «Solo gastos» (y su aviso) y con la columna «Tarjeta». La hoja abre en «Todo», deja elegir el período y dice «Saldrán N registros ·
del X a hoy» antes de exportar; los filtros puestos en Registros se nombran y se pueden quitar. «Incluir mis grupos» baja el archivo aparte.
Pruebas: `webapp/test/paridad3-exportar-importar/exportar.test.ts`.
