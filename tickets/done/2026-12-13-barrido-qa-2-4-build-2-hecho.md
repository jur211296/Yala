---
id: 2026-12-13-barrido-qa-2-4-build-2-hecho
status: done
priority: medium
area: qa
created: 2026-12-13
updated: 2026-12-13
source: Encargo «Barrido QA de 2.4 antes de la build 2» (card YAL-422), pedido de Jürgen del 13-dic (t2384u)
---

# Barrido QA de 2.4 antes de la build 2 — hecho

**La subida puede seguir: sí**, porque ningún hallazgo grave de la app viene de 2.4; la condición que mide la subida
es el rojo del job `gateway` (YAL-427), que deja fuera la identidad de la Live Activity mientras siga.

- Informe: `docs/qa/barrido-2-4-build-2/informe.md`. Tanda para Jürgen: `docs/qa/barrido-2-4-build-2/tanda.md`.
- Hallazgos: `tickets/backlog/2026-12-13-barrido-qa-2-4-build-2-hallazgos.md` (YAL-427 y YAL-426).
- Prueba nueva: `YalaUITests/BarridoQA24/Build2/EditarVentaRegionComaUITests.swift` (el bloqueante de la build 1, en
  pt-BR, con su mutante).
- Cards a done: YAL-391 y YAL-405.

## Datos de prueba en la cuenta real

Ninguno creado, ninguno borrado. En el iPhone 14 se abrió Yala 2.4 (1) en lectura. Después, una build de desarrollo reemplazó por error la de TestFlight (sin abrirse); con la autorización de Jürgen se reinstaló la 2.4 (1) desde TestFlight, aceptando el aviso de posible pérdida de datos locales (informe, «Incidente»).

## Decidido sin consultar

- Barrer #1465 y #1466 fusionados en local aunque no estén en `origin/2.4`: es lo que entrará al destrabarse, y sin
  eso no había nada de la identidad que mirar.
- Escribir la prueba nueva en pt-BR (idioma y región): con idioma es y región pt_BR la app rellena «1000.00» y no hay
  riesgo, así que esa combinación no discrimina.
- YAL-405 a done sin pago real: una tarjeta mal rellenada no pierde datos; el pago real va al humo posterior a la subida.

## Lección

En el iPhone 14 solo se instala Yala Dev compilada con la configuración `Debug-Dev` (`com.jurgenschmidt.yala.dev`).
Con `-configuration Debug` sale `com.jurgenschmidt.yala` y `devicectl` la instala encima del TestFlight de la cuenta
real sin preguntar. Antes de instalar, leer `CFBundleIdentifier` del `.app` y parar si no termina en `.dev`. Anotado en
la memoria de Frank.
