# Tanda del iPhone de Jürgen — Yala 2.3 (13)

Lo que el barrido del 29-nov no pudo cerrar en el simulador. Dos montajes, ~10 min en total. **Nada bloquea la subida**:
se prueba con la build 13 ya en TestFlight. Lo demás de lo mergeado desde la build 12 se cerró con sus pruebas
(`lista.md`).

## Montaje A · TestFlight 2.3 (13), tu iPhone y tu correo del banco (~7 min)

Cards: el aviso del banco por push, una notificación por gasto, el correo del banco gratis y sin cupo, y la IA que propone
categoría y cuenta. Por qué no basta el simulador: el push sale de APNs de producción y tu bug del 29-nov fue en
TestFlight con tu cuenta.

1. Instala la 2.3 (13) desde TestFlight encima de la 12. Abre Yala una vez y ciérrala del todo (desliza hacia arriba).
2. Desde Gmail, reenvía un correo de alerta de tu banco a tu dirección de Yala (Ajustes › Correo del banco la enseña).
   **Esperado:** en unos segundos llega una notificación de Yala con el gasto, con la app cerrada.
3. Toca la notificación. **Esperado:** abre el borrador en la Bandeja con una categoría y una cuenta ya propuestas, y en
   ningún momento sale la oferta de Pro ni el aviso de «correos de prueba gastados».
4. Registra ese gasto a mano (Nuevo registro, mismo monto y comercio) y únelo al borrador en la Bandeja. Luego reenvía otra
   vez el mismo correo. **Esperado:** una sola notificación, con título «Ya está en tu Bandeja» y el texto «También te
   llegó por correo el gasto de … en …, ya está unido.»
5. Si algo de esto falla, captura y dilo en el chat: tiene card de bug de 2.3.

## Montaje B · Dividir una boleta con tu voz (~3 min, cualquier build 2.3 13)

Card: «Dividir una boleta» más clara. Por qué no basta el simulador: el micrófono y la transcripción reales.

1. Compartido › «Dividir una boleta» › Fotos: elige la foto de una boleta.
2. En «¿Entre quiénes?» escribe dos nombres (uno «Nero»).
3. Toca «O dinos cómo lo dividimos» y di: «Nero pagó el ceviche y la chicha entre todos, y suma 10 % de propina». Toca
   «Listo». **Esperado:** lo dicho aparece en «Escribe cómo lo dividimos y lo hacemos por ti» y se puede corregir, también
   si la transcripción dice «Negro».
4. Toca «Repartir». **Esperado:** el ceviche va a Nero, la chicha entre todos y la propina del 10 % suma en el total.

## Lo que no pide iPhone

- **Decidir** (card de 2.4): en una cuenta gratis, la foto de Registros pide Pro y esconde la entrada a «Dividir una
  boleta» de esa hoja; por Compartido abre gratis. A, se queda; B, la oferta de Pro suma un botón a Dividir una boleta.
