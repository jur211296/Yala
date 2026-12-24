---
id: mascota-esperas-4-cuenta-icloud-nube-divisa-invitacion
status: done
priority: medium
area: "mascota-yala-ia, onboarding, cloud"
created: 2026-12-23
updated: 2026-12-23
card: YAL-728
source: "maquetas D3, C1, C2, C3 y C6 aprobadas por Jürgen el 22-dic-2026; última de cuatro sesiones"
---

# La Gota al entrar a tu cuenta, en iCloud, la nube, la divisa y la invitación

## Qué cambia para quien la ve

1. **Entrar a tu cuenta.** Donde estaba la ruedita, la Gota grande (180 pt) con un gesto por espera: revisar iCloud,
   comprobar, verificar, crear y conectar; con la barra llena, celebra. El logo, los textos y el porcentaje no cambian.
   «Activando tu cuenta…» lleva la misma pieza.
2. **Restaurar desde iCloud.** La Gota trae los datos y las cifras suben con su nombre, en la misma tarjeta que se ve al
   terminar. Al final: «¡Tus datos volvieron!».
3. **Activar la nube o volver a iCloud.** La Gota chica ocupa el sitio de la ruedita y baja de paso en paso por un hilo.
4. **Cambiar la divisa.** La Gota se sienta en la tarjeta: piensa con las tasas, pesa los registros con la balanza y celebra
   al final en lugar del ✓. El paso en marcha va en negrita.
5. **Abrir una invitación.** La Gota trae el sobre; el logo se queda.

Con la mascota apagada, las pantallas de antes, iguales al píxel. Con «Reducir movimiento», la Gota quieta.

## Lo que hay que saber

- **Solo cambia lo que se ve.** Ni la cuenta, ni iCloud, ni la nube, ni la conversión, ni la invitación se tocaron.
- **Interruptores:** la bienvenida, Restaurar y la invitación miran solo el maestro; la divisa y la nube, también «Vacíos,
  errores y carga», como el conciliador.
- **Donde se borra o se cierra sesión no hay Gota.** Los borrados de la puerta de iCloud y «dejando este dispositivo listo»
  de la de Grupos siguen con la ruedita (`espera` sin valor en `progressContent`). En «Borrar y volver a iCloud», mientras
  el paso en marcha es el borrado, también: la Gota entra en el paso siguiente.
- **«¡Tus datos volvieron!» solo si volvió algo.** Quien no tenía copia también llega al final de la espera, y ve
  «Sincronización completada», como hoy. Si se agota el tiempo, el texto de hoy, y lo que no llegó queda en «–», no en 0.
- **Texto de accesibilidad:** la Gota grande baja a 96 pt; en los pasos de la nube va la lista de antes, sin Gota.
- `GotaTrabajando` se parece a `GotaDeEspera` de la primera sesión, que aún no había entrado en 2.4. Con las dos dentro se
  pueden unir.
- **Las capturas** salen de `YalaTests/MascotaEsperas4/MascotaEsperas4Capturas.swift` (apagada salvo con
  `TEST_RUNNER_CAPTURAS_ESPERAS4=<carpeta>`): monta la vista de verdad en una ventana, porque crear la cuenta, conectar y
  restaurar piden una sesión o un iCloud que el simulador no tiene.
- **La sesión original se cortó antes del PR** (23-dic, 14:00); el trabajo se recuperó de su respaldo en otra sesión, sin
  cambios en las vistas. La captura de «Conectando con tu cuenta…» se rehízo: le faltaban la barra y el porcentaje.

## El rojo de `MemoriaPorCicloTests` no es de este cambio

Salió roja en la suite entera de la primera sesión. Medido el 23-dic:

- **Aislada, con este cambio** (Mini, iOS 27.2): verde al primer intento, Panel 94,9 → 94,7 MiB del ciclo 2 al 8 y el control
  sí ve su fuga (96,5 → 139,3).
- **En la suite entera, con este cambio** (20.190 pruebas): también verde al primer intento, 754,7 → 754,6 MiB.
- **En la base, sin este cambio:** la corrida verde del CI 51273673007 necesitó repetir: el primer intento creció de 367,7 a
  377,6 MiB, por encima del tope de 4.

Es el ruido de las suites vecinas, con ticket abierto: `tickets/backlog/2026-11-29-memoria-por-ciclo-ruidosa-en-la-suite-entera.md`.
La prueba no se tocó.
