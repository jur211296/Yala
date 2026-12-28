---
id: 2026-12-27-mascota-escondible-borde-derecho
status: done
priority: medium
area: ui
created: 2026-12-27
updated: 2026-12-27
card: YAL-771
source: encargo 2026-12-27-mascota-escondible-borde-derecho
---
# Esconder la mascota flotante empujándola al borde derecho

La mascota sigue encima del «+», igual que antes. Ahora, si la empujas hacia la derecha, queda recogida en el borde, a la misma
altura, asomando en una pestaña de 26 pt. Tocar la pestaña o arrastrarla a la izquierda la devuelve; ese toque no abre Yala IA.

- **Se recuerda en el teléfono** (`mascotaEscondidaEnElBorde`) y vale en todas las pantallas con el «+». «Vaciar mis datos» la
  devuelve a su sitio, como a las demás preferencias de la mascota.
- **Gesto:** 32 pt, o uno rápido más corto, y más horizontal que vertical. En cuanto el dedo se mueve 10 pt, el toque se cancela.
- **iPhone girado con isla:** el borde de la página no es el de la pantalla, así que la pestaña cierra sus cuatro esquinas.
- **VoiceOver:** acción «Esconder a Yala IA» en la mascota y botón «Mostrar a Yala IA» en la pestaña, en los 16 idiomas.
  Con «Reducir movimiento», sin animación.
- **El margen del final de cada página no cambia** al esconderla: recuperarlo movería el contenido bajo el dedo.
- Código: `Yala/App/Views/Shared/MascotaEscondible/`, montado por `BotonMas`.

## Sin probar

- VoiceOver y «Reducir movimiento» con la app corriendo, el iPad y la barra vertical del Duo.
- Nada en la app cuenta que se puede esconder: se descubre empujándola.
