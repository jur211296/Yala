---
id: ci-reintentos-hasta-6-veces
status: done
priority: high
area: "ci"
created: 2026-12-22
updated: 2026-12-23
card: YAL-720
source: destrabe diario del 22-dic-2026 (antes `ci-relanzado-automatico-mas-de-un-intento`) y encargo 2026-12-23-ci-reintentos-hasta-6-veces
---

# El CI se relanza solo hasta 6 veces cuando GitHub no da máquina

## Qué cambia

Para quien usa la app, nada. Un PR que queda en rojo solo porque GitHub no le dio un Mac se vuelve a lanzar solo hasta
6 veces, en vez de una. La revisión de cada noche también se relanza; antes no.

## Por qué

El 22 y el 23-dic GitHub no dio máquina al 48 % de los trabajos de PR, y el segundo intento caía igual. Con un
relanzamiento pasaba solo ~35 % de los PR; con 6 intentos, ~95 % (estimado en el PR 1688, opción A). Jürgen aprobó 6
el 23-dic. Un trabajo que no arranca no gasta minutos.

## Cómo decide

`qa/scripts/relanzar-no-adquiridos.py`, llamado por `.github/workflows/relanzar-no-adquiridos.yml`:

- Relanza si cae sin máquina del intento 1 al 6. Si el 7.º también cae, se queda rojo.
- Un trabajo que llegó a arrancar y falló no se relanza nunca.
- En PR y push, solo si el commit sigue siendo el último.
- **Nocturna**: la que lanza el vigilante y la de respaldo. Si trae además fallos de verdad —lo normal hasta hoy—,
  relanza las tandas sin máquina de una en una, porque GitHub no deja relanzar un trabajo con la corrida en marcha.
- **La nocturna solo se relanza en sus primeras 12 h** (decidido en esta sesión): usa hasta 4 de los 5 Mac de la cuenta
  y de día dejaría sin máquina a los PR. Se cambia en `NOCTURNA_HORAS`.

## Qué se probó

- `qa/scripts/relanzar-no-adquiridos-test.sh`: del intento 1 al 6 relanza, en el 7.º no, un fallo real nunca, y la
  nocturna en sus casos (mezcla, cancelada a mano, pasadas las 12 h).
- En seco contra GitHub, el 23-dic hacia las 20:00 de Lima: los 12 PR de 2.4 parados en rojo salen «relanzo».

## Límites

- Actúa cuando una corrida **termina**. Los PR que ya estaban en rojo antes de entrar este cambio necesitan un
  relanzamiento a mano (`gh run rerun <id> --failed`); desde ahí siguen solos.
- El flujo se lee de la rama por defecto: no actúa en su propio PR.
- La rama «copia sin anotación» de la nocturna se probó con datos simulados: no hubo un caso real que medir.
- Cada intento que cae sin máquina manda su aviso «la suite no llegó a correr» (`aviso` de `qa.yml`). Con 6 son
  hasta 7 por PR. Queda en `ci-aviso-repetido-por-cada-reintento`.
