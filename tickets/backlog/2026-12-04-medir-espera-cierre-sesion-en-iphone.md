---
id: 2026-12-04-medir-espera-cierre-sesion-en-iphone
status: backlog
priority: medium
area: "sign-out, cloud, qa"
created: 2026-12-04
updated: 2026-12-04
source: "encargo pulido 2.3.1"
---

# Medir en el iPhone la espera de «Un momento más» al cerrar sesión tras vaciar datos

En el simulador no se puede (sin el secreto de staging no hay App Attest). Inferido del código: ~2,5 min es lo que tarda en subir el borrado en segundo plano; cada intento hace 20 vueltas de subida de 250 ms.

## Guion (iPhone 14, Yala Dev)

1. Entra en una cuenta de la nube con varios cientos de registros.
2. Ajustes › Vaciar mis datos.
3. Justo después, Ajustes › Cerrar sesión. Cronometra hasta que cierre y apunta la cifra de «Cambios por subir» en cada intento.

## Hecho cuando

Hay una medida con el número de registros. Con ella se decide si la subida del borrado se puede acelerar (lotes más grandes) sin tocar la regla de no cerrar antes de subir.
