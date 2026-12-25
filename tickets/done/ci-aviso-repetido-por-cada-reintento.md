---
id: ci-aviso-repetido-por-cada-reintento
status: done
priority: medium
area: "ci"
created: 2026-12-23
updated: 2026-12-24
card: YAL-743
source: encargo 2026-12-23-ci-reintentos-hasta-6-veces
---

# El CI avisa en cada reintento de un trabajo sin máquina

El job `aviso` de `qa.yml` manda «la suite NO llegó a correr» cada vez que un intento cae sin máquina. Medido en la
corrida 51444070049: los intentos 1, 2 y 3 mandaron su aviso. Con hasta 6 relanzamientos (YAL-720) son hasta 7 avisos
por PR, y ninguno pide nada mientras queden intentos.

## Qué se propone

Que `aviso` calle si el rojo es solo de trabajos sin máquina y quedan intentos, y avise en el último. Toca `qa.yml`.

## Hecho cuando

- Un PR que pasa en el tercer intento no manda ningún aviso.
- Uno que agota los intentos manda uno.
- Un fallo de verdad avisa igual que hoy, en el primer intento.

## Cierre (2026-12-24)

El aviso pregunta al mismo script que relanza y calla mientras vaya a relanzar. Avisa una vez, en el último intento; un fallo
de verdad avisa en el primero. Detalle: `tickets/done/revision-nocturna-y-ci.md`.
