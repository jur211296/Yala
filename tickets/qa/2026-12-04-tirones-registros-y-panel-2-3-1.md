---
id: 2026-12-04-tirones-registros-y-panel-2-3-1
status: qa
priority: high
area: "performance, panel, records, statistics"
created: 2026-12-04
updated: 2026-12-05
card: tablero-tirones-al-navegar-en-2-3-1-con-miles-de-0a96
source: "pedido de Jürgen del 4-dic-2026 (22:11, 22:23 y 22:31 Lima): «No puedo navegar sin tirones […] en toda la app»"
---

# Tirones al navegar y calor en 2.3.1: diagnóstico de toda la app y la causa común

## Qué cambia para la persona

Cambiar de pestaña, abrir una pantalla o cambiar un filtro ya no recalcula las pantallas que no se ven. Con ~3.000
registros, cambiar el período en Registros pasó de 4,8-5,7 s de trabajo del teléfono (con congelamientos de hasta 1,6 s)
a 2,4-2,5 s (máximo 0,4 s), medido en el iPhone 14. Es la primera sesión de una serie: el desplazamiento todavía no llega
a 60 cuadros por segundo y quedan cinco encargos.

## Qué se hizo

- Diagnóstico de toda la app con la cuenta real de Jürgen en el iPhone 14 (TestFlight 2.3.1, solo lectura) y perfilado
  en Release con 3.100 registros: `docs/rendimiento-2-3-1/README.md` (tabla, causas con trazas, por qué las sesiones de
  eficiencia no bastaron, comparación con la publicada).
- `PaginaOcultaEspera` (`Yala/App/Logic/Rendimiento231/`): el Panel, Estadísticas y Registros ocultos apuntan el trabajo y
  lo hacen al aparecer. Pruebas: `YalaTests/Rendimiento231/`.
- La etiqueta del chip de categoría de Registros no recorre nada sin selección.
- `-uitest -uitest-seed-volumen`: semilla de 3.100 registros que cabe en el iPhone real (siembra tras el arranque).
- Encargos de la serie: `docs/rendimiento-2-3-1/encargos/` (cinco, `toca:` separados, por impacto).

## Guion para el iPhone (con el próximo TestFlight)

1. Abre Yala con tu cuenta y espera un minuto en el Panel (deja que pase un ciclo de la nube).
2. Toca Más → Flujo de caja. **Antes:** se quedaba congelada ~1-1,5 s. **Ahora:** entra sin congelarse más de medio
   segundo.
3. Toca Registros y luego Panel. **Antes:** cada cambio de pestaña trababa ~0,3 s y a veces ~1,7 s. **Ahora:** sin
   trabas largas.
4. En Registros, cambia el período a «Mes pasado» y vuelve a «Este mes». Sin congelamientos largos.
5. Desplaza el Panel: **todavía** puede ir a ~40-55 cps (encargo 4); no cuenta como fallo de este ticket.

## Fuera de este ticket

Los cinco encargos de `docs/rendimiento-2-3-1/encargos/`. La card «Al entrar, el Panel se queda ~20 s en el esqueleto»
no se reprodujo y va al encargo 5.
