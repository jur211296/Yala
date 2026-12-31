---
id: 2026-12-29-rendimiento-lote-6
status: backlog
priority: low
area: "mascota, performance"
created: 2026-12-29
updated: 2026-12-31
source: Análisis de rendimiento en el iPhone 14 (YAL-845).
toca: Yala/App/DesignSystem/Mascota/MascotaGota.swift, Yala/App/Views/Shared/GotaVivaSobreElMas.swift, Yala/App/DesignSystem/Mascota/MascotaReglas.swift, YalaTests/Mascota/, qa/coverage/
---
# La Gota se duerme cuando nadie toca la app

**Decidido por Jürgen (30-dic-2026).** Los seis arreglos de fluidez se hacen en dos sesiones. Este va en la segunda sesión, con los otros cuatro (lotes 3 a 6).

**Aprobado por Jürgen (30-dic-2026):** la Gota puede dormirse cuando nadie toca la app. Se construye sin clip previo.

**Qué cambiaría para la persona.** Tras un rato sin tocar la pantalla, la Gota del «+» se queda quieta con los ojos cerrados. Al primer toque se despierta.

**Medido el 29-dic-2026** (`docs/rendimiento/2026-12-29-iphone14/datos/reposo-gota.txt`; iPhone 14 por Wi-Fi, batería 31-20 %, Panel quieto 22 s, tres por lado, procesador de Yala más el de `backboardd`):

| | Procesador |
|---|---|
| Gota de antes, 30 dibujos por segundo | 28,4 % |
| Gota de ahora, 8 por segundo (YAL-845) | 13,5 % |
| Sin Gota | 0,8 % |

Lo que queda es el vidrio y la composición de la pantalla: cada dibujo, por chico que sea, obliga a recomponerla. Bajar más de 8 por segundo se vería a saltos; parar del todo, no.

**Propuesta.** A los 10 s sin toques, la respiración termina su ciclo y la línea de tiempo se para. Con Reducir movimiento no cambia nada.

**Listo cuando**, en el iPhone 14 con el Panel quieto y pasados 15 s, el procesador de Yala más `backboardd` queda en ≤ 2 % y la Gota despierta en el primer toque.

## Estado (31-dic-2026)

**Código hecho y probado, sin medir en el iPhone 14** (YAL-913): el teléfono estuvo `unavailable` toda la sesión. El ticket sigue en backlog hasta tener las cifras.

**Qué cambió.** A los 10 s sin toques la Gota del «+» termina la respiración, cierra los ojos y deja de dibujarse. El primer toque en cualquier parte de la ventana la despierta. Con Reducir movimiento no cambia nada.

**Falta.** En el iPhone 14, con el Panel quieto y pasados 15 s: Yala más `backboardd` ≤ 2 %. Todo listo para correrlo: `docs/rendimiento/2026-12-30-arreglos-resto/scripts/medir.sh`, con las dos builds en `~/Claude/entregas/2026-12-31-rendimiento-arreglos-resto/` de la Max (`antes/` y `despues/`). La card de la medición es YAL-952.
