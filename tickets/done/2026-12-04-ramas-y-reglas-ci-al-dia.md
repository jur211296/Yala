---
id: 2026-12-04-ramas-y-reglas-ci-al-dia
status: done
priority: low
area: "ci, ramas, reglas"
created: 2026-12-04
updated: 2026-12-04
card: tablero-ramas-y-reglas-de-ci-al-dia-ruleset-de-l-01x9
source: "hallazgos de los cierres del 1, 2 y 4-dic (PR 1025, 1277 y 1285)"
---

# Reglas de CI y de ramas al día tras el paso a 2.3.1

El 4-dic la rama de trabajo pasó de `2.3` a `2.3.1`, la 2.3 se publicó en `1.0` y se borraron `2.2` y `2.3`.
Quedaron un ruleset huérfano y textos que describían la regla vieja.

## Hecho cuando

GitHub, `.claude/rules/ci-qa.md` y `CLAUDE.md` dicen lo mismo sobre qué exige cada rama, y ningún nombre de ruleset miente.

## Resolución (2026-12-04)

| Punto | Estado |
|---|---|
| Ruleset de la 2.2 (id 24270515) | **Hecho.** `refs/heads/2.2` daba 404 y el ruleset incluía solo `refs/heads/2.2`. Borrado; quedan `1.0` (25636083), `2.3.1` (28591626) y `2.4` (28591627). `rules/branches` confirma que las tres siguen protegidas con los mismos checks. |
| `ci-qa.md`, cabecera | **Hecho.** Decía «el ruleset de `2.1`» y mandaba a leer el id de la 2.2. Ahora: `1.0`, `2.3.1` y `2.4` exigen `tests`, `coverage-index` y `gateway` con `strict` apagado; lectura con el id de `2.3.1`. Añadido qué hace el push a cada rama (contrastado con `on.push` de `qa.yml`). |
| `ci-qa.md`, `max-parallel` | **Hecho.** Decía «GitHub sirve la nocturna de día» sin número; `qa.yml` tiene `max-parallel: 4` desde el 1-dic y la lanza el vigilante a las 21:17. |
| `ci-qa.md`, resto | **Ya estaba bien.** Las menciones a `2.1`/`2.3` que quedan son históricas con fecha; la sección del vigilante coincide con `nocturna-vigilante.yml` (push a `2.3.1`, cron cada hora). La afirmación del PR 1277 («el push a 2.3 corre las tandas», «3 a la vez») ya no estaba en ninguna regla. |
| `CLAUDE.md` y `gateway` | **Ya resuelto en parte.** La sección de ramas del 4-dic ya nombraba `gateway`; el párrafo del auto-merge decía solo «`tests` y `coverage-index`» y se completó. |
| Nombres de los rulesets de `2.3.1` y `2.4` | **Hecho.** Renombrados a «… exige tests, coverage-index y gateway» con `PUT`; `target`, `enforcement`, `conditions`, `bypass_actors` y `rules` idénticos antes y después (diff vacío). |
| `lanzar-sesion` crea los worktrees desde 2.3 (PR 1285) | **Ya resuelto.** `~/.claude/scripts/ramas-base.conf` dice `Yala 2.3.1`. No se tocó. |

## Copia del ruleset borrado (por si hay que recrearlo)

Recrear: quitar `id`, `source*`, `node_id`, `_links`, `created_at`, `updated_at`, `current_user_can_bypass` y
mandarlo con `gh api -X POST repos/jur211296/Yala/rulesets --input <fichero>`.

```json
{
  "id": 24270515,
  "name": "2.2 exige tests y coverage-index",
  "target": "branch",
  "source_type": "Repository",
  "source": "jur211296/Yala",
  "enforcement": "active",
  "conditions": {
    "ref_name": {
      "exclude": [],
      "include": [
        "refs/heads/2.2"
      ]
    }
  },
  "rules": [
    {
      "type": "required_status_checks",
      "parameters": {
        "strict_required_status_checks_policy": false,
        "do_not_enforce_on_create": false,
        "required_status_checks": [
          {
            "context": "tests",
            "integration_id": 15368
          },
          {
            "context": "coverage-index",
            "integration_id": 15368
          },
          {
            "context": "gateway",
            "integration_id": 15368
          }
        ]
      }
    }
  ],
  "node_id": "RRS_lACqUmVwb3NpdG9yec5BneV6zgFyVrM",
  "created_at": "2026-09-30T15:18:03.372-05:00",
  "updated_at": "2026-10-22T07:01:54.521-05:00",
  "bypass_actors": [
    {
      "actor_id": 5,
      "actor_type": "RepositoryRole",
      "bypass_mode": "always"
    }
  ],
  "current_user_can_bypass": "always",
  "_links": {
    "self": {
      "href": "https://api.github.com/repos/jur211296/Yala/rulesets/24270515"
    },
    "html": {
      "href": "https://github.com/jur211296/Yala/rules/24270515"
    }
  }
}
```
