---
id: 2026-12-29-paridad-ajustes-textos-2
status: done
priority: low
area: "web, settings"
created: 2026-12-29
updated: 2026-12-31
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/ajustes/Listas.tsx
  - webapp/src/client/app/apuntar/SelectorCategoria.tsx
  - webapp/src/client/i18n
  - webapp/src/client/i18n/areas
  - webapp/src/client/i18n/es.ts
---
# Paridad app y web: Ajustes: los mismos nombres y sin notas viejas (2 de 2)

**Qué gana la persona.** Fuera las notas de cuando la web era solo de lectura.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-ajustes-textos-2`: ahí está cada diferencia con su captura.

## Arreglos

### Quedan más notas de cuando la web era solo de lectura (AJU-43, baja)

- **En el iPhone:** No manda a otro aparato para lo que ya puedes hacer ahí.
- **En la web:** «Elegir en el iPhone» en las categorías de Nuevo registro, y «usa tu iPhone» en el detalle de un presupuesto o al repartir un gasto.
- **Arreglo:** Cambiar «Elegir en el iPhone» por «Sin categoría» y revisar las otras según lo que hoy permite cada pantalla.
- **Nota:** La nota de reparto pertenece al área de Grupos: la incluyo por el texto.
- **Código iPhone:** `Yala/App/Views/Records/TransactionDetailSheet.swift`
- **Código Web:** `webapp/src/client/app/apuntar/SelectorCategoria.tsx:204`, `webapp/src/client/i18n/es.ts:130`, `webapp/src/client/app/PresupuestoDetalle.tsx:626`, `webapp/src/client/i18n/es.ts:253`, `webapp/src/client/app/Grupos.tsx:402`, `webapp/src/client/i18n/es.ts:349`

### La web mezcla palabras que la app ya unificó (AJU-49, baja)

- **En el iPhone:** Usa sobre todo «monto» (197 textos) y «moneda» (172); «importe» y «divisa» quedan en 25 y 16.
- **En la web:** El detalle dice «Importe» y varias notas dicen «divisa»; en otras pantallas pone «monto» y «moneda».
- **Arreglo:** Pasar «Importe» a «Monto» y «divisa» a «moneda» en español, y revisar «Apuntar pago» frente a «Registrar».
- **Código iPhone:** `Yala/Resources/es.lproj/Localizable.strings`
- **Código Web:** `webapp/src/client/i18n/es.ts:89`, `webapp/src/client/i18n/areas/metas.ts:34`, `webapp/src/client/i18n/areas/apuntar.ts:55`

### Botones que hacen lo mismo con otro nombre (AJU-50, baja)

- **En el iPhone:** «Registros favoritos», «Exportar registros», «Temas», «Avisarme antes de pagar», «Gastos · este mes».
- **En la web:** «Favoritos», «Exportar datos», «Tema», «Avisarme antes del pago», «Gastado este mes».
- **Arreglo:** Copiar los nombres de la app.
- **Nota:** Del cruce automático: 381 textos cortos de la web no existen en la app; la mayoría son propios de la web y no se cuentan aquí.
- **Código iPhone:** `Yala/App/Views/Profile/ProfileView.swift:1673`, `Yala/App/Views/Profile/ProfileView.swift:1781`, `Yala/App/Views/Profile/ProfileView.swift:1744`
- **Código Web:** `webapp/src/client/i18n/areas/apuntar.ts:532`, `webapp/src/client/i18n/areas/ajustes.ts:78`, `webapp/src/client/i18n/es.ts:162`, `webapp/src/client/i18n/areas/cuentas.ts:31`, `webapp/src/client/i18n/es.ts:199`

### La ayuda se abre fuera y faltan dos opciones (AJU-51, baja)

- **En el iPhone:** Preguntas frecuentes, Novedades y Contacto dentro de la app, con formulario; además «Valorar Yala» y «Recomendar Yala».
- **En la web:** Los tres abren otra página. No hay valorar ni recomendar.
- **Arreglo:** Añadir «Recomendar Yala». Lo demás puede quedar como enlace.
- **Código iPhone:** `Yala/App/Views/Profile/ProfileView.swift:2080`, `Yala/App/Views/Profile/ProfileView.swift:2121`, `Yala/App/Views/Profile/ProfileView.swift:2128`, `Yala/App/Views/Profile/SupportFormSheet.swift`
- **Código Web:** `webapp/src/client/app/ajustes/Listas.tsx:684`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-31, YAL-883)

- **AJU-43:** «Elegir en el iPhone» ya no salía («Sin categoría»); se borró el texto. Las notas de repartir un gasto, el grupo archivado, el Panel sin cuentas, la invitación y las personas nuevas ya dicen lo que se hace en la web.
- **AJU-49:** «Monto» y «moneda» en español. En España se conserva «importe» donde la app también lo dice. «Apuntar pago» es «Registrar pago».
- **AJU-50:** «Registros favoritos», «Exportar registros» y «Temas», como en la app. «Avisarme antes de pagar» ya estaba, y «Gastado este mes» no salía en ninguna pantalla.
- **AJU-51:** «Recomendar Yala» en la ayuda. Preguntas, novedades y contacto siguen como enlace.

Pruebas: `webapp/test/paridad3-perfil-ajustes/` y `YalaTests/Paridad3PerfilAjustes/`.
