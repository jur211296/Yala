Yala
# Partir las dos reglas más largas para que lleguen enteras, y corregir referencias a documentos que ya no existen

---
cierre: cierra-sola
esfuerzo: high
release: no
card: YAL-701
escrito: 2026-12-22
toca: .claude/rules/swiftdata-cloudkit.md, .claude/rules/swiftui-ds.md, .claude/rules/datos-y-nube/, .claude/rules/diseno/, scripts/reglas_partidas.py, qa/checklist-confiabilidad.yaml, qa/scripts/checklist-confiabilidad-test.sh, tickets/done/reglas-largas-y-referencias-rotas.md
---

Encargo escrito el 2026-12-22. Jürgen autorizó encolar el orden del repo ese día («Orden del repo: que recomiendas? encola»). Estos dos puntos van juntos porque los dos son orden de documentos y reglas, sin código de la app.

## Contexto

La limpieza de instrucciones de Yala (PR #1644) dejó anotado:

1. **Las dos reglas más largas llegan cortadas a las sesiones.** `.claude/rules/swiftdata-cloudkit.md` (datos y nube) pesa unos 368 KB y `.claude/rules/swiftui-ds.md` (diseño) unos 169 KB. Son tan largas que las sesiones no las reciben enteras. Partirlas quedó para un encargo propio.
2. **Hay referencias a documentos que ya no existen.** El flujo del CI, un guion de auditoría de interfaz, un script de traducciones y varios comentarios del código citan documentos que ya no existen. Ya estaba así.

Los PR #1652 y #1653 tocan `.claude/rules/testing.md`, `.claude/rules/swiftui-ds.md` y `.claude/rules/widgets.md`; no los esperes.

## Qué se pide

1. Mide cómo y cuánto llegan hoy esas dos reglas a una sesión (qué se carga y dónde se corta).
2. Parte cada una en archivos por tema, en `.claude/rules/datos-y-nube/` y `.claude/rules/diseno/` (o la forma que cargue Claude Code por rutas), cada uno por debajo del tamaño que llega entero. Conserva el contenido y las rutas (`paths:`) que las activan; no cambies lo que dicen las reglas. Deja en el archivo original un índice corto que apunte a las partes, si hace falta para no romper referencias.
3. Busca en el repo las referencias a documentos que ya no existen (`docs/`, reglas, guiones, workflows y comentarios) y corrígelas: apunta al documento que lo reemplazó o quita la referencia si ya no aplica. No borres documentos.
4. Actualiza las referencias a las dos reglas partidas donde se las nombre.

## Qué NO hay que tocar

- El contenido de las reglas: solo se parten y se reordenan.
- Código de la app, salvo comentarios que citen un documento inexistente.
- `gateway/`, `webapp/` y `Web/`, salvo referencias rotas en comentarios.

## Cómo se sabe que está bien

Cada parte nueva queda por debajo del tamaño que llega entero, y una comprobación (conteo de secciones o de líneas antes y después) muestra que no se perdió contenido. Un barrido de referencias a `docs/` y reglas no encuentra documentos inexistentes, o lista los que quedan con su motivo. PR a `2.4` en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente.
- Commits y PR **sin firma de IA**.
- No esperes el CI ni el merge de ningún PR ajeno. Rebasa una sola vez sobre `origin/2.4` antes de abrir tu PR; resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».

## Cierre

Deja el PR en auto-merge y cierra con `/cerrar-total` en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0 — decisiones

> Resueltas en la sesión (modo semi). D2 la contestó Frank; el resto son las recomendaciones de la sesión.

**D1 · ¿Dónde se corta una regla?** → En 150.000 caracteres; el tope propio es 140.000.
Por qué: medido en las transcripciones de la Mini, `swiftdata-cloudkit.md` llegó cortada en 232 de 240 cargas y `swiftui-ds.md` en 349 de 374; ninguna otra regla se cortó.

**D2 · ¿Qué rutas lleva cada parte?** → Opción A: el original conserva todas sus rutas y queda como índice; cada parte lleva las de su tema, ampliadas si una regla es transversal o hay duda. **Autorizado por Frank.**
Alternativa descartada: todas las rutas en todas las partes, que mete el texto completo (72.000 a 99.000 tokens) en cada sesión.

**D3 · ¿Cómo se sabe que una parte se activa donde debe?** → `scripts/reglas_partidas.py`, sumado al `toca:` por indicación de Frank. Genera los índices y falla si una parte pasa del tope, si el índice está viejo o si un archivo que una regla nombra no activa su parte. Lo corre `/higiene`.

**D4 · ¿Cómo cita la checklist de confiabilidad una regla partida?** → Por título («…») y no por número de línea. Los números ya estaban corridos.

**D5 · ¿Qué se hace con una cita a un documento que no existe?** → Si hay reemplazo, apunta a él; si no lo hay, se quita. Los documentos del vault que nunca se versionaron se declaran en `docs/modo-nube/README.md`. No se tocan los registros históricos, `marketing/` ni `qa/coverage/<area>.json` (el validador no deja editarlos).
