---
id: 2026-12-28-mascota-burbuja-y-altura-libre
status: done
priority: medium
area: ui
created: 2026-12-28
updated: 2026-12-28
card: YAL-815
source: encargo 2026-12-28-mascota-burbuja-y-altura-libre
---
# La mascota cuenta que se puede esconder, y escondida se deja a cualquier altura

**El globo del Panel.** La primera vez que se ve la mascota en el Panel sale a su lado «Tócame para hablar conmigo o deslízame a la
derecha para esconderme». A los 7 días, si nunca la escondió, sale una segunda y última vez: «Deslízame a la derecha si quieres
esconderme». Se cierra al tocarlo o al tocar o mover la mascota. No bloquea el Panel.

- Solo en el Panel, con él un segundo a la vista: sin hojas ni guías encima, con el abanico cerrado y con Primeros pasos terminado.
- Se cuenta al salir, no al cerrarlo. Esconderla una vez, desde cualquier pantalla o con VoiceOver, lo apaga para siempre.
- Bajo `-uitest` se calla; `-uitest-mascota-burbuja <días>` lo enciende y adelanta el reloj esos días.

**La altura.** La pestaña escondida se arrastra hacia arriba y hacia abajo, y recuerda su altura en todas las pantallas. Va de debajo
de la barra de arriba hasta su sitio de siempre: más abajo le quitaría toques al «+». El sentido se decide al empezar el arrastre:
el vertical solo la mueve; tocarla o llevarla a la izquierda la devuelve encima del «+».

- La altura se guarda como parte del alto de la ventana y se recorta al pintar: al girar no se pierde.
- VoiceOver la sube y la baja por pasos. «Vaciar mis datos» borra la altura y los avisos.
- De derecha a izquierda, el `offset` de SwiftUI ya da la vuelta solo; lo que hay que invertir es la distancia del dedo.
- Código: `Yala/App/Views/Shared/MascotaEscondible/`.

## Sin probar

- VoiceOver y «Reducir movimiento» con la app corriendo, y la barra vertical del Duo.
