# Decisión: «¿Son el mismo gasto?» en la conciliación

Jürgen, 23-dic-2026, sobre la [maqueta](https://claude.ai/artifact/Qv86AwbQ8bsyAmzgLVGFdJ). Copia local: `index.html`
(se genera con `fuente/build.py`).

- **B · Una por una** (`ConciliadorMismoGastoView.swift`): una tarjeta que avanza al contestar, con «Deshacer».
- **Con otro monto y «Sí», queda el del banco**, y la tarjeta lo avisa.
- **IA para todos, también con los datos en iCloud**, con un permiso propio del conciliador.

Descartadas: A (todas a la vista) y C (tabla compacta).

## Con la mascota en la espera

«Trabaja contigo» (YAL-725) entró antes y esto va encima. Los cuatro pasos no cambian. En el último, «Buscando los que tienen
otro nombre», la app espera de verdad a la IA (12 s como mucho); el mínimo de 0,8 s para que se vea la Gota solo se añade si
la IA tardó menos. En iCloud, la primera vez sale ahí el permiso (`ConciliadorModelo.pidePermisoIA`) y la espera se detiene
hasta contestar. El resultado no lleva mascota.
