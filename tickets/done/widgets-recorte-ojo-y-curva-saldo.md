---
id: widgets-recorte-ojo-y-curva-saldo
status: done
priority: medium
area: widgets
created: 2026-12-22
updated: 2026-12-22
card: YAL-688
source: "encargo 2026-12-22-widgets-recorte-ojo-y-curva-saldo (nació de la auditoría de widgets, YAL-680)"
---

# Los widgets obedecen al ojo de ocultar montos y la curva de Saldo va en proporción

Con el ojo del Panel cerrado, los widgets seguían enseñando las cifras. Y la curva de Saldo dibujaba una baja de S/ 169
sobre S/ 79,435 (0.2 %) como un desplome.

## Qué cambió

- Con el ojo cerrado, los widgets de la pantalla de inicio y de la bloqueada enseñan «S/ •••••» y VoiceOver dice «Monto
  oculto». Al abrirlo, vuelven. La app los recarga al tocarlo.
- Barras, aros, curvas y porcentajes se quedan, como en el Panel: dicen proporciones y no hay ninguna cifra a la vista.
- La curva de Saldo abarca al menos un quinto de lo que vale el saldo: 0.2 % se ve casi plana, 10 % ocupa la mitad y
  desde el 15 %, casi todo el alto.
- «Vaciar datos» deja el ojo abierto también para los widgets.

## Cómo se comprobó

`YalaTests/WidgetsOjoYCurva/` y las capturas del banco `qa/widget-render/` con el ojo abierto y cerrado. **Sin medir en un
iPhone:** cuánto tarda iOS en repintar tras tocar el ojo (`reloadAllTimelines` es una petición).
