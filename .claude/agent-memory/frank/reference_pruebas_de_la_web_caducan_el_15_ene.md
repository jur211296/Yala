---
name: pruebas-de-la-web-caducan-el-15-ene-2027
description: Las pruebas de webapp con world() fallan todas (401) cuando el reloj real pasa del 15-ene-2027 09:00 UTC; una prueba con otra fecha fija Date con vi.setSystemTime
metadata:
  type: reference
  indice: medir-y-entregar
  titulo: "Las pruebas de la web caducan el 15-ene-2027"
---

`world()` de `webapp/test/fakes.ts` firma la sesión con su reloj (1 800 000 000 s, 15-ene-2027 08:00 UTC) y una hora de vida, pero
`jose` comprueba la caducidad con la fecha REAL (`verify.ts`, sin `currentDate`). Medido el 30-dic-2026: con el reloj de mentira en
el 29-dic, todas las lecturas dieron 401. Desde el 15-ene-2027 le pasará a la suite entera.

**How to apply:** una prueba que necesite otro «hoy» fija también el reloj del proceso: `vi.useFakeTimers({ toFake: ["Date"] })` y
`vi.setSystemTime(…)` ANTES de `world()` (las dos llamadas: con la segunda `useFakeTimers` sola, la fecha no cambia). Molde:
`webapp/test/paridad3-estadisticas-resumen/nube.ts`. El arreglo de fondo está en su card.
