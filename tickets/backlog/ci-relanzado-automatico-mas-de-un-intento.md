---
id: ci-relanzado-automatico-mas-de-un-intento
status: backlog
priority: medium
area: "ci"
created: 2026-12-22
updated: 2026-12-22
card: YAL-720
source: destrabe diario del 22-dic-2026
---

# El relanzado automático del CI solo reintenta una vez cuando GitHub no da máquina macOS

`relanzar-no-adquiridos.yml` actúa solo con `run_attempt < 2`. El 22-dic (UTC) se cancelaron 79 jobs `xcode-27` sin
runner frente a 99 que corrieron: con esa tasa, un segundo intento también cae a menudo y el PR queda en rojo hasta el
destrabe de la noche. 19 PR acabaron así.

## Qué se propone

Permitir hasta 3 intentos cuando todos los rojos son jobs sin pasos y sin runner. Un job que no arranca no gasta minutos.

## Hecho cuando

- Un run con jobs sin runner se relanza hasta 3 veces.
- Un rojo con pasos sigue sin relanzarse.
- `qa/scripts/relanzar-no-adquiridos-test.sh` cubre los dos casos.
