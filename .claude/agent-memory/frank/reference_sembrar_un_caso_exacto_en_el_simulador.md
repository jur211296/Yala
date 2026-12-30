---
name: sembrar-un-caso-exacto-en-el-simulador
description: Para capturas con cifras exactas, arranca con un perfil -uitest-seed, cierra la app, edita YalaModel-UITest.store con sqlite3 y relanza sin -uitest-reset
metadata:
  type: reference
  indice: simulador-y-capturas
  titulo: "Sembrar un caso exacto en el simulador"
---

Medido el 2026-12-30: `YalaModel-UITest.store`, en el App Group del simulador, se edita con la app cerrada y la app lo lee al
relanzar con `-uitest -uitest-skip-onboarding -uitest-deeplink <pantalla> -userTheme 1` (sin `-uitest-reset` ni
`-uitest-seed`). Sirvió para ensayar un gasto de S/ 100 con tres yapes y ver en pantalla el fallo del presupuesto (YAL-915).

- Sube `Z_MAX` en `Z_PRIMARYKEY` si insertas filas.
- Un presupuesto guarda sus cuentas en `ZACCOUNTIDS` y en `Z_1BUDGETS`: vacía los dos o dirá S/ 0.
- Un yape de aviso es un borrador `automation` con `ZEVIDENCE = 'Yape'`.
- `axe type` pasa por el autocorrector; para un nombre exacto, siembra el registro y toca «Duplicar».

**How to apply:** solo con el store `-UITest` del simulador, nunca con el `-Dev` ni en un teléfono.
