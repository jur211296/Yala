---
id: 2026-12-29-paridad-importar-crear-lo-que-falta-2
status: done
priority: medium
area: "web, records"
created: 2026-12-29
updated: 2026-12-30
source: Auditoría de paridad app y web del 29-dic-2026 (YAL-820).
toca:
  - webapp/src/client/app/Importar.tsx
  - webapp/src/client/app/Onboarding.tsx
  - webapp/src/client/app/estadoDeCuentaPdf.ts
  - webapp/src/client/app/importarArchivo.ts
  - webapp/src/client/app/xlsx.ts
---
# Paridad app y web: Importar: crear lo que falta y deshacer (2 de 2)

**Qué gana la persona.** La web crea cuentas y categorías nuevas, y deja deshacer la importación.

**Fuente.** `docs/web-app/auditoria-paridad-2026-12-29/index.html#lote-importar-crear-lo-que-falta-2`: ahí está cada diferencia con su captura.

## Arreglos

### La web no ofrece empezar con el estado de cuenta del banco (REG-64, media)

- **En el iPhone:** Al llegar, «Empieza con tu último mes» lee el PDF, Excel o CSV del banco, crea la cuenta con su saldo y guarda los registros o los manda a la Bandeja.
- **En la web:** No hay esa guía. El Panel invita a «Importar» un Excel o CSV; el PDF del banco solo se lee al comprobar una cuenta que ya existe.
- **Arreglo:** Guía de tres pasos reutilizando el lector de PDF de la web.
- **Código iPhone:** `Yala/App/Views/Onboarding/Importar24/ImportarUltimoMesView.swift:25`, `Yala/App/Views/Panel/PanelView.swift:500`
- **Código Web:** `webapp/src/client/app/Conciliador.tsx:1`, `webapp/src/client/app/Importar.tsx:128`

### La revisión de la web cuenta menos cosas (REG-61, baja)

- **En el iPhone:** Dice el total que suma, las columnas que no usa, las hojas de Excel que no lee, los importes dudosos y cómo leyó las fechas; lista 10 errores.
- **En la web:** Enseña las 5 primeras filas, los duplicados, 5 errores y el orden de las fechas.
- **Ejemplo, y prueba de cierre:** Excel con hojas «Enero» y «Febrero»: la app dice que solo lee una; la web lee la primera sin avisar.
- **Arreglo:** Añadir el total, las hojas y columnas ignoradas y los importes dudosos.
- **Código iPhone:** `Yala/App/Views/Import/ImportPreviewSheet.swift:118`, `Yala/App/Views/Import/ImportPreviewSheet.swift:136`, `Yala/App/Views/Import/ImportPreviewSheet.swift:144`, `Yala/App/Views/Import/ImportPreviewSheet.swift:351`
- **Código Web:** `webapp/src/client/app/Importar.tsx:359`, `webapp/src/client/app/Importar.tsx:373`, `webapp/src/client/app/importarArchivo.ts:157`

### Falta «Descargar plantilla» en la web (REG-62, baja)

- **En el iPhone:** Descarga un CSV o Excel de ejemplo con tus categorías y enseña una fila de muestra.
- **En la web:** No existe.
- **Arreglo:** Botón que genere la plantilla con las categorías de la persona.
- **Código iPhone:** `Yala/App/Views/Import/ImportIntroSheet.swift:304`, `Yala/App/Views/Import/ImportIntroSheet.swift:375`
- **Código Web:** `webapp/src/client/app/Importar.tsx:128`

## Cómo se sabe que está listo

Cada ejemplo da lo mismo en la app y en la web, con una prueba que lo fije cuando cambie un cálculo. Las líneas citadas son del árbol `2c7e52e73`: vuelve a medirlas antes de editar.

## Resolución (2026-12-30, YAL-865)

«Empieza con tu último mes» sale al terminar el alta y en Importar mientras no haya registros: PDF, Excel o CSV, en tres pasos. El PDF se lee en
el navegador, sin IA. La revisión dice cuánto suma, entre qué días, las columnas y hojas que no se leen, los importes dudosos, las fechas
futuras y 10 errores. «Descargar plantilla» baja un Excel o CSV con las categorías de la persona. A la Bandeja se mandan hasta 30 registros,
lo que su cola admite al día; un PDF con contraseña no se puede leer en la web. Pruebas: `importar.test.ts` y `ultimo-mes.test.ts` en
`webapp/test/paridad3-exportar-importar/`.
