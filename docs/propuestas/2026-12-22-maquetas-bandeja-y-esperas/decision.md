# Decisión: Bandeja vacía y mascota en las esperas

Jürgen, 22-dic-2026, sobre el [lienzo](https://claude.ai/artifact/SsM6WRBhx1nVceUkdfYhGt). Copia local: `index.html`.

## Elegidas

**A1 · Todo cae en la alcancía**, para la Bandeja vacía (`BandejaVaciaConMascota.swift`).
- La Gota centrada (160 pt en la maqueta) y seis fichas de 48 pt en arco: voz, fotos, correo, Apple Pay, Siri y pagos planificados. Cada una cae por la ranura y la Gota da un saltito al final.
- La animación pasa una vez al abrir. En la maqueta se repite cada 8 s solo para verla.
- Texto: «Sin borradores pendientes» y «Aquí llega lo que apunté por ti: voz, fotos, correo, Apple Pay, Siri y pagos planificados.» La cadena es `mascotaBandeja.pestanas.bandeja.vacio`, en los 16 idiomas.
- La tarjeta «Apunta desde tu IA» sigue debajo, con sus mismas condiciones.

**B1 · Trabaja contigo**, para «Conciliar con tu banco» (`ConciliadorLecturaView.swift`).
- La Gota grande arriba, título y cuenta centrados, y la tarjeta de pasos con el activo en negrita y un detalle debajo.
- Un gesto por paso, todos ya dibujados: `pensando`, `propone`, `cuentaSinTomarPartido`, `ayuda` y `loHizo`.
- «Los pasos actuales están bien»: quedan los cuatro pasos de la maqueta.

En las dos: con la mascota apagada, la pantalla de hoy; con «Reducir movimiento», la Gota quieta. La Gota grande va con
`.mascotaContexto(.bienvenida)`, y 160 pt es un lado nuevo (hoy el mayor es `MascotaLado.grande`, 96).

## Guardada para más adelante

**A3 · Descansa en su bandeja.** Le gustó mucho, para otras secciones. Falta decidir cuáles. La cara `dormido` ya existe en
`MascotaCara`; habría que dibujar las «z» y el sitio donde descansa.

## Sin decidir

- Cuánto dura como mínimo cada paso en B1. Comparar es casi instantáneo (`ConciliadorModelo.leer` pasa de 2 a 4 seguido):
  sin un mínimo, los gestos de los tres últimos pasos no se llegan a ver.
- A qué otras esperas se lleva B1 (página «Dónde más» del lienzo).
