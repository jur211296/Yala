---
id: 2026-12-14-mascota-construir-live-activity-logo
status: done
priority: medium
area: widgets
created: 2026-12-15
updated: 2026-12-15
card: YAL-454
source: "Pieza 8 de 11 de la construcción de la mascota Yala IA (ticket 2026-12-14-mascota-yala-construir, card YAL-439). Decisiones finales de Jürgen del 14-dic-2026: punto 27 OK con ajuste (logo + mascota)."
---

# Mascota Yala IA junto al logo en las Live Activities de voz, Bandeja y registros

Card: [YAL-454](https://linear.app/yala-pe/issue/YAL-454). Pieza 8 de 11 de
[YAL-439](https://linear.app/yala-pe/issue/YAL-439). Depende de la pieza 1 (componente, card YAL-447).

## Hecho cuando

- [x] 27 · En las Live Activities de voz, Bandeja (Apple Pay) y registros (pago planificado) el logo se queda y Yala IA va
  a su lado, arriba a la izquierda, en la pantalla bloqueada y en la isla. La cara cambia con lo que pasa; los textos no.
- [x] Con la mascota apagada (Ajustes › Yala IA), la tarjeta queda como hoy. Con «Reducir movimiento», quieta.
- [x] El destino de widgets compila la Gota; la app compila.
- [x] Pruebas en `YalaTests/MascotaLiveActivity/` de qué cara sale según el estado.
- [x] Capturas reales de Yala Dev (simulador) en claro y oscuro, pantalla bloqueada e isla.

## Qué se hizo

- **La Gota junto al logo** en las tres tarjetas: pantalla bloqueada (36 pt junto al logo de 40), isla expandida (26 pt,
  la altura del logo)
  y compacta (solo el cuerpo, 20 pt). La mínima sigue con el icono. Los textos, cifras y botones no cambian.
- **La cara sigue a lo que pasa.** Voz: escuchando → escucha; en pausa → reposo; ya en la Bandeja → lo hizo; no se
  entendió → no pudo. Apple Pay: propuesta (y confirmada o vencida) → lo hizo; guardado → primer registro; devuelto →
  reposo. Pago planificado: vence → reposo; pagado → primer registro; deshecho → reposo.
- **Apagada** (Ajustes › Personalización › Yala IA), la tarjeta sale como hoy. El valor viaja en los atributos de la
  tarjeta (`mascota: Bool?`), que la app rellena al abrirla con la misma lectura que `AppPreferences`; una tarjeta de
  antes de esta versión (sin la clave) se lee sin mascota.
- **Siempre quieta**: una Live Activity no anima por su cuenta, así que «Reducir movimiento» no cambia nada.
- **Compartir el componente:** las seis piezas de `Yala/App/DesignSystem/Mascota/` entran en el destino de widgets por
  el exception set del pbxproj (6 líneas). No hizo falta envoltorio: compiló tal cual.
- **Pruebas:** `YalaTests/MascotaLiveActivity/MascotaLiveActivityTests` (17): cada cara con los constructores reales de
  cada estado, apagada y tarjetas viejas sin mascota, y que la maestra se lea igual que en la app (también «NO» como texto).

## Capturas

Simulador iPhone 17 Pro (iOS 27.2), Yala Dev, en
`~/Claude/entregas/2026-12-15-mascota-construir-live-activity-logo/evidencia/`: `antes-*` (mascota apagada, que es la
tarjeta de hoy) y `despues-*` de voz, Apple Pay y pago en pantalla bloqueada (oscuro y claro), isla compacta y expandida;
más voz en pausa, en Bandeja y con error, Apple Pay guardado, pago pagado y presupuesto (sin mascota).

## Decidido sin consultar

- **«Bandeja» y «registros» son Apple Pay y pago planificado**: no hay una Live Activity propia de la Bandeja; la de
  Apple Pay es la que deja el gasto propuesto. **Presupuesto se queda sin mascota** (es un aviso, no un registro).
- **«Mostrar o no» va en los atributos, no en el contenido**: los cambios que manda el servidor (Apple Pay 2b) llegan
  como contenido ya codificado y no sabrían la preferencia. Así no hizo falta tocar los constructores de cada tarjeta.
- **Mapa de caras** de arriba, sacado de la maqueta (`lugar-live`: escucha, contenta con chispas, papelito).
- **Paleta de la maqueta (#6063F1)** sobre la tarjeta índigo: en la captura se lee (cuerpo lila con ojos oscuros), sin
  borde añadido. La pantalla bloqueada pinta la tarjeta oscura también con el aparato en claro, así que el claro y el
  oscuro salen iguales ahí; en la isla el fondo es negro.
- **Sin textos nuevos**: la Gota es decoración para VoiceOver, así que no hay claves que traducir.

## Saltado o asumido sin preguntar

- **Ampliaciones del toca:** `qa/coverage/live-activities-2-4.json` (regla de cobertura: la prueba nueva y su fecha).
  `LiveActivities24Puente.swift` no hizo falta tocarlo.
- **Las capturas «antes»** son la misma tarjeta con la mascota apagada, que es el código de hoy; no se compiló la base aparte.
- **La isla se fotografió con `simctl io recordVideo`** (último fotograma): `simctl io screenshot` no la pinta.

## Encontrado

- **La isla expandida cortaba los botones por abajo** (lo vio Jürgen en el artifact; confirmado en captura real del
  simulador). Ya pasaba sin la mascota, en Apple Pay sobre todo: título y detalle en dos líneas, etiquetas y botones no
  caben en el alto que da iOS. La Gota de 30 pt lo empeoraba un poco. Arreglado en esta sesión: en la isla, título y
  detalle van en una línea (`TarjetaVivaLinea`, la de la pantalla bloqueada) y la Gota baja a 26 pt. El detalle pasa de
  gris secundario a blanco, como en la pantalla bloqueada. Capturas nuevas `antes/despues-*-expandida-oscuro.png` y la
  del corte, `isla-expandida-cortada-antes-del-arreglo.png`.

- La primera versión leía la maestra con `as? Bool` y la app con `bool(forKey:)`: con `-mascotaVisible NO` como argumento
  de lanzamiento la app la daba apagada y la tarjeta encendida. Corregido antes del commit, con prueba.

## Lección

- Una preferencia que se lee en dos sitios se lee con la misma llamada, y la prueba lo compara contra el lector de la
  app, no contra un valor escrito a mano: con `Bool` puro las dos lecturas coinciden y el fallo solo sale con texto.
