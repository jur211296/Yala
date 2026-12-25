Yala
# Bajar el CI de Yala a menos de 60 minutos de mediana
---
card: YAL-738
cierre: cierra-sola
esfuerzo: high
release: no
escrito: 2026-12-23
depende: Yala/cierre-2-4-y-testflight, Yala/ci-reintentos-hasta-6-veces
toca: .github/workflows/qa.yml, qa/scripts/ci-simulador.sh, tickets/done/yala-ci-bajo-60-minutos.md
---

Escrito: 2026-12-23. Jürgen lo aprobó ese día con Dan, a partir de la auditoría de prácticas de Boris Cherny (https://claude.ai/artifact/LWioifNGuFZSKG7G4ME6FZ, PR #236 de casa), y en su 1:1 aceptó el orden propuesto (t2562u): **después del cierre de 2.4 y la subida a TestFlight**, y después de los reintentos automáticos del CI (YAL-720).

## Contexto

La auditoría midió 103 minutos de mediana para un PR en verde, contando la espera; los trabajos más largos duran de 22 a 34 minutos, así que pesa sobre todo la espera y las corridas repetidas.

## Qué hay que hacer

1. Mide dónde se va el tiempo de un PR en verde, con la misma cuenta de la auditoría.
2. Recorta primero la espera y las corridas de más (por ejemplo, la que repite el merge), y después las pruebas, sin quitar cobertura.
3. Vuelve a medir la mediana con la misma cuenta.
4. Nota del trabajo en `tickets/done/yala-ci-bajo-60-minutos.md`.

## Qué NO hay que tocar

- Lo que cubren las pruebas, máquinas pagadas y el código de la app.

## Cómo se sabe que está bien

La mediana de los PR en verde baja de 60 minutos, medida con la misma cuenta de la auditoría, sin quitar cobertura. Entrega final: artifact visual de Claude con el antes y después que facilite decidir; no Markdown, PDF ni documento de puro texto. PR en auto-merge.

## Reglas de trabajo

- Versión **2.4**: base `origin/2.4`, PR contra `2.4`. Confirma primero que lo descrito sigue vigente; si algo ya está resuelto, no lo toques y dilo en el cierre con la evidencia.
- Commits y PR **sin firma de IA** (el hook la rechaza).
- Compila una vez (`build-for-testing`, simulador por su id, `-derivedDataPath` propio) y corre las pruebas filtradas con `test-without-building`; la suite completa va una sola vez, antes del PR.
- Permiso explícito para usar un segundo simulador en la Max (tope 2; en la Mini, 1) o el iPhone 14 de QA («iPhone de JURGEN», UDID `00008110-001A35A6267A401E`) por DeviceMCP, respetando su candado. Nunca el iPhone personal de Jürgen ni datos reales. Apaga y limpia los simuladores que enciendas; borra tu DerivedData y las cachés de XcodeBuildMCP de worktrees que ya no existen.
- No esperes el CI ni el merge de ningún otro PR. Si al abrir tu PR choca con `origin/2.4`, rebasa una sola vez y resuelve tú los choques.
- Da siempre una descripción corta, en español, a cada comando Bash. Ninguna espera de más de 3 min sin escribir avance.
- No despliegues nada a producción ni subas a TestFlight.
- Si pasas de 5 compactaciones, cierra lo estable con un PR parcial y deja una continuación en «Lista para lanzar».
- Nunca declares ni toques `Yala/`, `YalaTests/`, `YalaUITests/` ni `tickets/` enteros.

## Cierre

Termina con `/cerrar-total`: deja el PR en auto-merge y cierra en cuanto esté abierto con el CI en marcha, sin esperar a que entre. Lo que de verdad impida seguir va con `BLOQUEANTE:` en «Necesita de ti». Incluye «Saltado o asumido sin preguntar», «Decidido sin consultar» (con motivo o «Nada») y «Lección».

## Paso 0

- **¿Qué cuenta uso?** La de la auditoría, tal cual: últimas 60 corridas, las de PR en verde, de que nacen a que acaban.
  Reproducida exacta (18 PR, 102,8 min, máximo 493). Como 7 de esos 18 eran PR de solo documentos (3 min), doy
  siempre al lado la de los PR con código, que es la que dice si el CI mejora.
- **¿Dónde está el tiempo?** En pedir máquinas a GitHub, no en las pruebas: desde el 22-dic no da Mac a casi la mitad de los jobs.
- **¿Qué recorto?** Las peticiones: de cuatro Mac necesarios por PR a uno, con las mismas pruebas; pide dos y le vale cualquiera, porque
  uno solo empeoraba los días normales. Asumido, reversible.
- **Ficheros fuera de `toca`:** hacen falta `qa/scripts/ci-unit-*`, sus bancos, la tabla de tiempos y la regla `ci-qa.md`. Ninguna
  otra sesión los toca y no están en «Qué NO hay que tocar»: sigo.
- **¿Toco la nocturna?** No: `max-parallel: 4` lo decidió Jürgen el 1-dic. Va como propuesta.
- **¿Runners propios o de pago?** Fuera del encargo (y ADR-054 de casa). Va como propuesta, con cifras.
