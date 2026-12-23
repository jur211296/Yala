---
id: mascota-esperas-3-voz-foto-aviso-banco
status: done
priority: medium
area: "mascota-yala-ia"
created: 2026-12-23
updated: 2026-12-23
card: YAL-727
source: "encargo 2026-12-23 · Mascota 3/4 (maquetas D1, C4, D2 y C5, aprobadas por Jürgen)"
---

# Mascota 3/4: la Gota en el registro por voz, la foto y el aviso del banco

## Qué cambia para quien la ve

- **Registro por voz:** la Gota grande sustituye a la de 28 pt y al círculo del micrófono. Pone la oreja y crece un poco
  con la voz; piensa mientras dice «Transcribiendo…» y «Entendiendo tu registro…», y trae el papel en «Preparando tu
  registro…». Lo que se dijo se queda a la vista, entre comillas. En Primeros pasos es igual, con la franja de cortesía.
- **Foto, foto en grupo, «Dividir una boleta» y la foto de práctica:** la foto sale un poco girada y la Gota se asoma a su
  esquina. Ya no hay ruedita.
- **Buscar el aviso del banco:** la Gota duerme en su bandeja dentro de la tarjeta del aviso, con los registros debajo. Al
  llegar el movimiento despierta y dice «¡Llegó!»; si no llega, queda despierta con «Todavía no llega» y «Reintentar».
  Mientras se ve, la Gota que explica la Bandeja se calla. Sin ningún registro, la misma escena a tamaño grande.
- Con la mascota apagada, todo como antes. Con «Reducir movimiento», la Gota quieta.

## Lo que hay que saber

- Las piezas viven en `Yala/App/DesignSystem/MascotaEsperas3/`: `GotaDeVozYFoto` (el gesto empieza a contar al cambiar de
  estado, no con el reloj de la app), `FotoConGota` (la única pieza de foto, en las tres vistas) y `GotaEnSuBandeja`.
- **«Preparando tu registro…» dura 0,8 s** con la mascota encendida: es instantáneo y el papel no se vería. La espera va
  antes de crear los borradores, así que cancelar ahí no deja nada en la Bandeja.
- **La Gota de la voz toma el sitio que queda** en la hoja (de 64 a 120 pt escuchando, hasta 150 procesando): a media
  altura la frase en vivo tiene que caber sobre los botones. La onda baja de 64 a 44 pt, como en la maqueta.
- Quién manda: voz y foto, el interruptor maestro (`.ia`); el aviso del banco, «Vacíos, errores y carga».
- «¡Llegó!» solo sale si la búsqueda de ESE movimiento se llegó a ver.
- La Gota de [Mascota 1/4](https://github.com/jur211296/Yala/pull/1679) (`GotaDeEspera`) hace casi lo mismo que
  `GotaDeVozYFoto`: las dos sesiones corrieron a la vez. Se pueden juntar cuando las cuatro estén dentro.
