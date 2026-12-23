---
id: mascota-esperas-1-bandeja-conciliar-ultimo-mes
status: done
priority: medium
area: "mascota-yala-ia, inbox"
created: 2026-12-23
updated: 2026-12-23
card: YAL-725
source: "maquetas A1, B1 y U1 aprobadas por Jürgen el 22-dic-2026; primera de cuatro sesiones"
---

# La Gota en la Bandeja vacía, «Conciliar con tu banco» y «Empieza con tu último mes»

## Qué cambia para quien la ve

1. **Bandeja al día: «Todo cae en la alcancía».** La Gota va centrada (160 pt) y, en arco, las seis cosas que Yala apunta
   sola: voz, fotos, correo, Apple Pay, Siri y pagos planificados. Al abrir, cada una cae por la ranura y vuelve a su
   sitio; al final, un saltito. Pasa una vez por visita: cambiar de chip y volver no la repite. En un iPhone SE la escena
   va más pequeña. «Apunta desde tu IA» sigue debajo, con sus mismas condiciones.
2. **«Conciliar con tu banco», mientras lee.** La Gota grande con un gesto por paso, el título y la cuenta centrados, y los
   cuatro pasos con el activo en negrita y su detalle.
3. **«Empieza con tu último mes», mientras lee.** Lo mismo, con los tres pasos a la vista desde el principio.

Con la mascota apagada (o sin «Vacíos, errores y carga»), las tres son las de antes, sin espera. Con «Reducir movimiento»,
la Gota y las fichas van quietas.

## Lo que hay que saber

- **La espera mínima.** Comparar es casi instantáneo: sin una espera, los gestos no se verían. Cada uno de los tres últimos
  pasos dura al menos 0,8 s (2,4 s en total, como mucho); lo que el paso ya tardó cuenta. Vive en `ConciliadorEspera` y la
  llama `ConciliadorModelo.leer`, que quedó fuera del encargo y se amplió por consulta: solo las líneas que la llaman. No
  cambia qué se lee, qué se compara, el resultado ni el orden. Con un error, con la mascota apagada o al cerrar la hoja no hay
  espera.
- **El gesto «lo hizo» casi no se ve en conciliar**: los 2,4 s son de los tres pasos anteriores y, al terminar, la pantalla
  pasa al resultado.
- **Los números son los de la lectura.** «Leí las 3 páginas» solo sale si se leyeron todas; si alguna falló o quedó fuera,
  se queda la línea de siempre con su aviso.
- `GotaDeEspera` y `PasosDeEspera` sirven para las demás esperas (sesiones 2 a 4).
- **Hallazgo, de antes:** con el texto más grande de accesibilidad, el vacío de la Bandeja no se puede desplazar y se corta.
  Pasaba igual con el diseño anterior; no se tocó aquí.

Capturas de antes y después en `capturas/2026-12-23-mascota-esperas-1/`.
