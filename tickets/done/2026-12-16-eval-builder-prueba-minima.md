---
id: 2026-12-16-eval-builder-prueba-minima
status: done
priority: low
area: "proceso, revisión de código"
created: 2026-12-16
updated: 2026-12-16
card: YAL-519
source: "encargo 2026-12-16 · prueba mínima de /eval-builder (5 revisiones, solo con el plan)"
---

# Prueba mínima de la revisión de código con IA: no se corrió

## Resultado

Resumen visual: https://claude.ai/artifact/6NuMXWLvJ9TnY8EsncuFNy

**No se corrió la evaluación.** La regla de dinero de Jürgen (16-dic) permite usar el uso incluido en
la suscripción, pero no créditos de uso extra. La herramienta avisa que, con suscripción, la corrida
gasta primero el uso del plan «y después créditos de uso si los tienes encendidos». Esta sesión no
pudo confirmar que estén apagados, y el encargo dice que en ese caso no se corre.

## Qué se comprobó (Paso 0)

| Requisito | Estado |
|---|---|
| Claude Code 2.1.346 o más nuevo | Sí: 2.1.350 |
| Sin API key | Sí: no hay `ANTHROPIC_API_KEY` en el entorno ni `env`/`apiKeyHelper` en los settings; la sesión entra con la suscripción de claude.ai (Team, organización Yala) |
| Telemetría encendida | Sí: sin `DISABLE_TELEMETRY` ni `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`; `analyticsDisabled: false` |
| Historial completo | Sí: el repo no es shallow |
| Set listo | Sí: 3 PRs con bug y 2 sanos en `.claude/code-review/eval/` |
| Créditos de uso extra apagados | **No se pudo confirmar** |

Por qué no se pudo confirmar:

- `claude code-review eval show` dice el costo (5 revisiones con `reps: 1`: de 1,25 a 7,50 dólares a
  precio de API) pero no si los créditos extra están encendidos.
- `claude auth status` dice plan Team, sin dato de créditos.
- La página de uso de claude.ai (Ajustes → Uso) está vedada a la automatización del navegador:
  Claude in Chrome no puede abrir los Ajustes de claude.ai con ningún permiso.
- `/usage` y `/status` son comandos interactivos de Claude Code; esta sesión no puede leerlos sola.

## Qué tiene que hacer Jürgen para que se corra

1. En claude.ai (o en la consola de administración del equipo), abre **Ajustes → Uso** con la cuenta
   de la organización Yala.
2. Mira si **«Uso extra» / créditos de uso** está encendido. Si lo está, apágalo; si ya está apagado,
   basta con decirlo.
3. Con eso confirmado, se vuelve a encolar el mismo encargo y corre la versión mínima
   (`reps: 1`, 5 revisiones), sin tocar nada más.

## Qué no se tocó

- `config.yaml` sigue con `reps: 3`: como no hubo corrida, no hacía falta bajarlo.
- No se corrió ninguna revisión, ni se publicó nada en PRs, ni se cambió ningún ajuste de cuenta,
  facturación, telemetría o settings.

## Saltado o asumido sin preguntar

- No se preguntó a Jürgen por los créditos: el encargo manda cerrar con el bloqueo escrito si no se
  pueden confirmar.

## Decidido sin consultar

- Nada.

## Lección

- El estado de los créditos de uso extra no se lee desde una sesión: ni la CLI ni el navegador lo
  alcanzan. Un encargo que dependa de eso tiene que traer la confirmación de Jürgen escrita, o
  no podrá correr.
