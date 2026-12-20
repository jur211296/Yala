---
id: maquetas-preparar-postulacion-directorio-claude
status: done
area: mcp
created: 2026-12-20
updated: 2026-12-20
source: encargo 2026-12-20-preparar-postulacion-directorio-claude (card YAL-626; YAL-348 dividida, decisión t2487u)
---

# Preparar la postulación de Yala al directorio de conectores de Claude

Preparada, **sin enviar**. El envío en `https://claude.ai/directory/manage` y la aceptación de los términos del
directorio los hace Jürgen.

Artifact para decidir y copiar: **https://claude.ai/artifact/VZcx9mbzqvciZVxfcAkWyt** (público). Fuente y textos en
`docs/propuestas/postulacion-directorio-claude/`.

## Qué quedó hecho

- `mcp/plugin/` apunta a producción (`https://mcp.yala-app.pe/mcp`), versión 1.0.0, con `privacyPolicyUrl` y una
  descripción que ya no dice «solo lectura»: con el permiso de Bandeja el conector deja borradores.
  `claude plugin validate --profile directory mcp/plugin` pasa; queda un aviso de icono.
- Textos de ficha en inglés y español con su conteo (línea corta 163/171 de 200, descripción 1465/1452 de 2000),
  checklist de los 7 pasos reales del portal, las 6 casillas de política más la pregunta de API propia, resumen de
  los Directory Terms y tres licencias (A propietaria, B MIT, C Apache 2.0).

## Qué espera de Jürgen

Elegir en el artifact las cinco decisiones (licencia, icono, qué postular, idioma, categorías) y enviar. Con la
licencia elegida se crea `mcp/plugin/LICENSE` y se ajusta `license` en `plugin.json`.

## Medido que contradice al encargo

El encargo pedía 10 pantallas y 7 reconocimientos, como describe la documentación de Anthropic. El portal del
20-dic-2026 tiene 7 pasos y 6 casillas; la séptima confirmación («API propia») es una pregunta del paso 5. El
checklist cubre las 10 pantallas dentro de esos 7 pasos.
