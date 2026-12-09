---
id: 2026-12-08-integraciones-2-4-parte-2
status: done
priority: high
area: settings
created: 2026-12-08
updated: 2026-12-08
source: Encargo «Integraciones 2.4 (parte 2 de 3): guías de pasos exactos, con Atrás y Siguiente», ronda 2 aprobada por Jürgen el 8-dic (t2318u). Card tablero-integraciones-2-4-parte-2-guias-de-pasos-8ksw
---
# Integraciones 2.4, parte 2: las guías de pasos exactos, un paso por pantalla

## Qué cambia para la persona

- Las siete integraciones abren la misma guía: un paso por pantalla, con «Salir» (guarda el avance), el nombre, «x de n» y
  unas rayitas que llevan a un paso ya visto. Cada paso dice en qué app se hace, trae un dibujo sin texto y el nombre exacto
  de lo que se toca. Abajo, siempre, «‹ Atrás» y «Siguiente» («Listo, a probar» en el último).
- Avisos de apps empieza por **la app** (Yape, tu banco u «Otra app»). En Atajos, el campo de la acción se llama **«App»** y
  su última opción «Otra app»; la acción sigue llamándose «Registrar movimiento desde texto».
- Lo que Yala deja listo en cada paso: «Abrir Atajos», «Copiar «Yala»», «Copiar dirección», «Mandarme el enlace» (hoja de
  compartir, para hacerlo en la computadora), «Abrir Gmail / Outlook / iCloud Mail», la confirmación de Gmail (enlace,
  código o buscar otra vez) y «Abrir mis atajos de Yala».
- Correos: de cualquier remitente, con un filtro de Gmail por remitente («Repite con cada remitente»), y el aviso de que
  «Reenviar una copia del correo entrante» manda todo el correo.
- El último paso espera el primer gasto de esa fuente y lo celebra con confeti y el gasto ya en la Bandeja («Verlo en la
  Bandeja» o «Terminar»). «Lo pruebo después» guarda el avance. En Avisos, «Probar con un aviso de ejemplo» dice qué entendió.
- «¿Tienes problemas?» en cada paso abre la hoja de la parte 1 (la guía de la web, su PDF y «Escribirle a Yala»).
- Nombres de iOS corregidos: «Previsualización» (antes «Mostrar vista previa») y «Cartera» (antes «Wallet»).
- Tutoriales tiene una sección «Integraciones» con las cinco guías (Apple Pay sale de su categoría para no estar dos veces).

## Entradas

Detalle de cada integración («Empezar», «Ver los pasos otra vez», «Vuelve a conectar», «Añadir otra app»), Tutoriales, la
pantalla de cada app de Avisos («Ver los pasos otra vez», con esa app elegida), «Siri y Atajos» («Ver los pasos») y la
hoja «Conecta tu IA» de la Bandeja vacía. **Primeros pasos** sigue con su tarjeta de «Conecta tu IA» (`ConectaTuIAPuerta`,
fuera de este encargo): no se convirtió.

## Pasos que no se vieron en un iPhone

Apple Pay desde «Cartera» (elegir «Cartera», «Cantidad», «Comercio», «Tarjeta») y los menús de Claude, ChatGPT y Grok:
marcados `.sinVerificar` en `IntegracionGuiaCatalogo`. Medirlos en el iPhone 14 antes de grabar la guía.

## Para Jhon y Dan

- Jhon (web): renombrar las guías de la web con la versión y redirigir las viejas, corregir «Previsualización» y «Cartera»,
  y un QR por guía con `https://yala-app.pe/guias/<guía>/?paso=N` (y `&ia=chatgpt` en la de las IA). La app ya sabe leer
  ese enlace (`IntegracionGuiaEnlace`); los nombres salen de `IntegracionesGuiasWeb`.
- Jhon/Dan: cablear el enlace en el arranque (`YalaApp.swift`, `onOpenURL`/`NSUserActivity`) y publicar el archivo de
  asociación del sitio (`apple-app-site-association`). No se hizo aquí.
- Dan: la lectura de recibos de comercios (Rappi, Uber) es la parte 3. La guía de Correos ya habla de cualquier remitente:
  no conviene publicarla antes de desplegar la parte 3.

## Pruebas

- Unit: `YalaTests/IntegracionesGuia24/` (avance y retomar, rayitas, pasos por guía y por correo, paso final por fuente,
  enlace del QR, app elegida → acción de Atajos con el mismo identificador, 16 idiomas, voz de marca, cableado).
- XCUITest: `YalaUITests/IntegracionesGuia24/IntegracionesGuia24UITests` y las pruebas viejas que llegaban a cada guía,
  pasadas al camino nuevo.
- QA manual de Jürgen en el iPhone 14: una automatización real de Avisos que llegue con el teléfono bloqueado y la
  celebración al volver.
