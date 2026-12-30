# Live Activity para gastos del correo del banco · Servidor (YAL-560)

Estado: construido y probado en el repo, **apagado** (`LIVEACTIVITY_CORREO = "off"`) y **sin desplegar**. La app es la
parte 2 (YAL-561). Con dibujo y reloj: https://claude.ai/artifact/1NkJgAkKPuDDQMnpdqJEot. Código: `gateway/src/mail/liveactivityCorreo/`. Pruebas: `gateway/test/liveactivity-correo.test.ts`.

## Qué ve la persona

1. Llega el correo del banco. En la pantalla bloqueada sale una tarjeta con el monto, el comercio, la cuenta y la
   categoría sugeridas, y los botones «Editar» y «Guardar». Yala puede estar cerrada.
2. Si la usa, ahí termina: no llega ningún aviso más.
3. Si pasan 5 minutos sin usarla, la tarjeta se retira y llega el aviso de siempre. Al mantenerlo pulsado se aprueba desde ahí.
4. Si el teléfono no admite la tarjeta, el aviso llega en el acto, como hoy, y también se aprueba desde ahí.

## Contrato con la app, tal como quedó

Las tres rutas exigen sesión y App Attest (`requireUserAndAttest`), como las demás de `/mail/*`.

| Ruta | Cuerpo | Respuesta |
|---|---|---|
| `POST /mail/liveactivity/inicio-token` | `{ token, sandbox, plantilla }` | `{ ok: true, encendido }` |
| `POST /mail/liveactivity/actividad-token` | `{ draftId, token, sandbox }` | `{ ok }` |
| `POST /mail/liveactivity/usada` | `{ draftId, resultado: "guardado" \| "editado" }` | `{ ok }` |

- En las dos últimas, `ok: false` con 200 quiere decir «no había nada que hacer» (la tarjeta no existe, ya se usó, ya salió
  su aviso o la bandera está apagada). **No se reintenta.** Un cuerpo inválido da 400; uno de más de 16 KB, 413.
- `token` es hexadecimal y `sandbox` es obligatorio. `draftId` vale en mayúsculas o en minúsculas.
- `inicio-token` guarda aunque la bandera esté apagada. Vive 60 días; como mucho 10 por cuenta, los más recientes.
- `inicio-token` admite además `activas` y `tokenAviso`, opcionales (YAL-819, 29-dic-2026). `activas: false` = Live
  Activities apagadas en Ajustes de iOS: ese teléfono no recibe la tarjeta y su aviso sale en el acto. `tokenAviso` es su
  token de notificaciones; con él y `activas: false`, `token` puede faltar. Solo elige entre los teléfonos que
  `/push/register` ya guardó: uno desconocido no recibe nada. Sin estos campos, como antes.

**Plantilla:** los once textos son obligatorios, de 1 a 300 caracteres, y `mascota` es un booleano.

```json
{
  "cabecera": "Yala · Correo del banco", "titulo": "Registramos tu gasto",
  "guardar": "Guardar", "guardarAccesible": "Guardar el gasto",
  "editar": "Editar", "editarAccesible": "Editar, abre el gasto en la Bandeja",
  "aprobarEnYala": "Aprobar en Yala", "elegirEnYala": "Elige en Yala",
  "resumenAccesible": "Registramos tu gasto de {monto} en {comercio}",
  "avisoTitulo": "Nuevo gasto", "avisoCuerpo": "{monto} en {comercio}",
  "mascota": true, "monedaPrincipal": "PEN"
}
```

### El push que abre la tarjeta

Cabeceras: `apns-push-type: liveactivity`, topic `<bundle>.push-type.liveactivity`, prioridad 10, caduca a los 5 minutos.

```json
{
  "aps": {
    "timestamp": 1797537600, "event": "start", "stale-date": 1797537900,
    "attributes-type": "TarjetaBancoCorreoAtributos",
    "attributes": { "referencia": "mail:5b1e7a6c-0000-4000-8000-000000000001", "mascota": true },
    "input-push-token": 1,
    "alert": { "title": "Nuevo gasto", "body": "S/ 25.90 en Tienda de prueba", "sound": "default" },
    "content-state": {
      "cabecera": "Yala · Correo del banco", "icono": "creditcard.fill", "tono": "accion",
      "titulo": "Registramos tu gasto", "cifra": "S/ 25.90", "detalle": "Tienda de prueba",
      "pildoras": [{ "texto": "Cuenta de prueba" }, { "texto": "Comida" }],
      "botones": [
        { "titulo": "Editar", "accion": "abrir", "principal": false,
          "enlace": "yala://inbox/mail/5b1e7a6c-0000-4000-8000-000000000001",
          "etiquetaAccesible": "Editar, abre el gasto en la Bandeja" },
        { "titulo": "Guardar", "accion": "guardarCorreo", "principal": true,
          "enlace": "mail:5b1e7a6c-0000-4000-8000-000000000001", "etiquetaAccesible": "Guardar el gasto" }
      ],
      "compacto": "25.90", "terminado": false,
      "enlace": "yala://inbox/mail/5b1e7a6c-0000-4000-8000-000000000001",
      "resumenAccesible": "Registramos tu gasto de S/ 25.90 en Tienda de prueba"
    }
  }
}
```

- Sin cuenta sugerida va un solo botón, `aprobarEnYala` (principal, `abrir`). Si falta la cuenta o la categoría, una sola
  píldora `elegirEnYala` con tono `saber`.
- «Sugerida» quiere decir con confianza de 0,5 o más: `AvisoBancoIALogica.confianzaMinima` de la app.
- Una prueba lee `LiveActivities24Atributos.swift` y exige que no falte ningún campo obligatorio ni sobre ninguno.

### Lo que sale a los 5 minutos

El cierre, a cada token de actividad: `{ "aps": { "timestamp": T, "event": "end", "dismissal-date": T } }`. Y el aviso:

```json
{
  "aps": {
    "alert": { "title-loc-key": "notifications.bankMail.title", "loc-key": "notifications.bankMail.expense",
               "loc-args": ["S/ 25.90", "Tienda de prueba"] },
    "sound": "default", "thread-id": "bank-mail", "content-available": 1, "mutable-content": 1,
    "category": "yala.avisos24.correoBanco"
  },
  "yala": {
    "kind": "bank-mail", "mailDraftId": "5b1e7a6c-0000-4000-8000-000000000001",
    "match": { "amount": 25.9, "kind": "expense", "currency": "PEN", "merchant": "TIENDA DE PRUEBA", "last4": "0000", "date": "2026-12-17" },
    "sugerencia": { "cuenta": "Cuenta de prueba", "categoria": "Comida" }
  },
  "deepLink": "inbox/mail/5b1e7a6c-0000-4000-8000-000000000001"
}
```

### Lo que se añadió al contrato del encargo

Nada de esto rompe a una app que no lo conozca.

1. **`yala.sugerencia`** en el aviso de un gasto: `{ cuenta, categoria }`, cada una un nombre o `null`. La ficha del aviso
   necesita la cuenta y la categoría sugeridas y el aviso de hoy no las llevaba.
2. **`monedaPrincipal`**, opcional, en la plantilla. Con ella el monto corto de la isla va sin código («25.90»), como en la
   tarjeta de Apple Pay. Sin ella sale «PEN 25.90».
3. El botón «Guardar» lleva `enlace: "mail:<draftId>"`, y el orden es «Editar» y luego «Guardar», los dos como en Apple Pay.
4. `alert.sound = "default"`: la tarjeta reemplaza a un aviso que hoy suena.

## Qué guarda el servidor

- **KV** `latinicio:<usuario>:<token>`: la plantilla de ese teléfono. Se borra si APNs da el token por muerto.
- **D1** `correo_tarjeta` (migración 0010): una fila por tarjeta, con el contenido del aviso hasta que se usa o el aviso
  sale. Hace falta porque la app puede llevarse el borrador de la cola antes de los 5 minutos.
- **D1** `correo_tarjeta_actividad`: el token de cada tarjeta abierta. Es una tabla aparte porque una cuenta con iPhone y
  iPad abre dos.
- Todo se va a las 24 h (al abrirse otra tarjeta) y con el borrado de cuenta.

## Límites conocidos

- Con dos teléfonos, si solo uno admite la tarjeta, el otro se entera a los 5 minutos, o nunca si la tarjeta se usó.
- Si la tarjeta se usa en un teléfono, el servidor no retira la del otro (así lo pide el contrato): pasa a «vieja» a los 5
  minutos. Propuesta, sin decidir: que «usada» retire también las demás.
- Con cuenta y sin categoría se ofrece «Guardar»; la de Apple Pay ahí solo ofrece «Aprobar en Yala». Propuesta, sin decidir: igualarlas.
- Si iOS no llega a dar el token de la actividad, el servidor no puede retirar la tarjeta. Si llega tarde, la retira al recibirlo.
- Sin comercio en el correo, el texto del anuncio queda solo con el monto.
- Apagar la bandera con una tarjeta abierta deja ese gasto sin aviso de respaldo. Sigue en la Bandeja.
- Nada de esto se ha probado contra APNs ni en un iPhone: esta parte no manda push reales.

## Nota para Dan

Orden. En cada entorno, la migración va **antes** que la bandera.

1. **Staging, migración:** en `gateway/`, `npm run migrate:staging`. Aplica `0010_correo_tarjeta.sql` (dos tablas nuevas, no
   toca datos). Antes, `npx wrangler d1 migrations list yala-gateway-staging --remote` para ver que solo falta esa.
2. **Staging, desplegar apagado:** `npm run deploy:staging`. El único cambio visible es `category` y `yala.sugerencia` en el
   aviso de los gastos.
3. **Staging, encender:** `LIVEACTIVITY_CORREO = "on"` en `[vars]` de `wrangler.toml` y desplegar. Se prueba con Yala Dev con
   la parte 2 dentro: abrir la app una vez, reenviar un aviso de prueba y mirar la tarjeta; dejar otra sin tocar 5 minutos.
   En el log (`wrangler tail`) salen `[correo-tarjeta] abrir enviadas=1 de=1` y `[correo-tarjeta] cron cerradas=1 avisos=1`.
4. **Producción, con el visto bueno de Jürgen:** `npm run migrate:production` y `npm run deploy:production`, con la bandera en `"off"`.
5. **Producción, encender:** solo cuando la **parte 2 esté en un build de TestFlight** y la prueba de staging haya salido bien.
   `LIVEACTIVITY_CORREO = "on"` en `[env.production.vars]` y desplegar. Un teléfono sin ese build no manda token de inicio,
   así que sigue con su aviso en el acto.

- El **cron ya existe** (`* * * * *`, en los dos entornos): no hay que crear nada. Comparte minuto con el de Apple Pay.
- La bandera es **independiente** de `LIVEACTIVITY_PUSH`, la de Apple Pay. La llave de APNs ya está subida en los dos entornos.
- **Para volver atrás:** `LIVEACTIVITY_CORREO = "off"` y desplegar. La migración se queda.
