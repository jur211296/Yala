# Grupos · invitar por correo (YAL-40)

> **Decidido: B** (Jürgen, 16-dic-2026). **Construido el 17-dic-2026**, apagado en producción hasta que Dan encienda el
> correo (abajo, «Nota para Dan»). C va en su propia card. Lo de «Opciones» se queda como registro.

Lote P09, 16-dic-2026. La maqueta visual está en `maqueta.html` (abrir en el navegador) y en el artifact del cierre.

## Qué hay hoy (medido en origin/2.4)

- En **Miembros** del grupo, la tarjeta «Invita a alguien» acuña un enlace de invitación (`GroupInviteLinkMaker`,
  token del servidor) y abre la **hoja de compartir del sistema**. Esa hoja ya ofrece **Mail**: hoy se puede invitar por
  correo en dos toques, pero la persona tiene que saber que Mail está ahí.
- Yala **no manda correos** de invitación ni busca cuentas por correo. No había ningún envío saliente en el gateway:
  `gateway/src/mail/` solo recibe.

## Lo que pide la card

Escribir el correo de alguien en Miembros, que **Yala** le mande «te han añadido a Viaje a Cusco» con el enlace de
siempre y, si esa persona ya tiene cuenta con ese correo, que lo vea directo. Con límite de envíos y sin revelar si un
correo tiene cuenta.

## Opciones

| | Qué ve la persona | Servidor | Riesgo | Tamaño |
|---|---|---|---|---|
| **A · Correo armado por el teléfono** | Botón «Invitar por correo»: pide el correo y abre Mail con asunto, texto y enlace ya escritos. Lo envía ella, desde su cuenta. | Nada nuevo | Ninguno nuevo. Si no hay Mail configurado, cae a la hoja de compartir | S (app) |
| **B · Yala manda el correo** | Escribe uno o varios correos y toca «Enviar». Le llega un correo de Yala con el nombre de quien invita y el enlace. En la lista, «Invitación enviada a a…@…». | Envío nuevo en el gateway, con límite (p. ej. 20 al día por cuenta) y plantilla en 16 idiomas | Abuso (spam con la marca de Yala), entregabilidad, baja de correos | M-L (gateway + app) |
| **C · B + aviso dentro de Yala** | Como B; además, si el correo ya tiene cuenta de Yala, la invitación le aparece en Grupos sin abrir el correo. Quien invita no sabe si tenía cuenta. | B + buscar cuenta por correo y una bandeja de invitaciones | Lo de B + privacidad (no revelar cuentas) + otra pantalla nueva | L |

**Recomendación: B.** A casi no aporta sobre la hoja de compartir de hoy (Mail ya está ahí) y C duplica el trabajo de B
para un caso que el enlace ya resuelve en un toque. B es lo que la card describe y lo que se siente «Yala te invitó».
Si se quiere algo para ya, A cabe en una sesión corta sin servidor.

## Cómo quedó

- **Miembros**: «Invitar por correo» debajo de «Compartir enlace», solo para quien ya podía compartirlo y solo si el
  servidor anuncia que puede enviar (`/config` → `groups.inviteByEmail`). Lo enviado queda en la lista como «Invitación
  enviada a a…@gmail.com», con «Reenviar», durante los 7 días que vale el enlace y solo en ese teléfono.
- **Servidor**: `POST /groups/invite-email` (`gateway/src/groups/invitarPorCorreo/`). Acuña el enlace de siempre, 20 correos
  al día por cuenta, plantilla en 16 idiomas. Si el envío no cabe entero en lo que queda del día, no sale ninguno y la app
  dice cuántos quedan. No consulta si un correo tiene cuenta, así que la respuesta no puede revelarlo.
- **Rebotes**: no se marcan en la lista. El servidor no guarda direcciones.

## Nota para Dan: encender el correo

Hoy: staging en `simulado` (contesta bien y no manda nada) y producción apagada (la app no enseña la entrada). Adaptador:
Cloudflare Email Service, sin secreto. Comprobado en su documentación el 17-dic-2026.

1. **Coste, antes de nada**: enviar a cualquier destinatario pide Workers Paid. Incluye 3.000 correos al mes; después,
   0,35 USD por 1.000. El servicio está en beta y no leímos el límite diario de una cuenta nueva.
2. **Dominio** (con el DNS en Cloudflare): Compute › Email Service › Email Sending › Onboard Domain. Añade solo MX y SPF
   en `cf-bounce.<dominio>`, DKIM en `cf-bounce._domainkey` y DMARC si no hay. Si el dominio ya envía por otro proveedor,
   revisa antes el DMARC: `p=reject` puede tirar ese correo; empieza con `p=none`. Tarda 5-15 min.
3. **`gateway/wrangler.toml`**, en el entorno que se encienda:
   `[[send_email]]` con `name = "INVITE_EMAIL"` (en producción, `[[env.production.send_email]]`), y en sus vars
   `INVITE_EMAIL_MODE = "cloudflare"` e `INVITE_EMAIL_FROM = "invitaciones@<dominio>"`. Si falta una de las tres, sigue
   apagado.
4. **Primero staging**: desplegar, invitar a una dirección propia desde Yala Dev y mirar que llega, que no cae en spam y
   que el enlace abre la invitación. Después, producción.
5. **Apagar**: quitar `INVITE_EMAIL_MODE` y desplegar; la entrada desaparece de la app al refrescar la config.

Fuentes: [precios](https://developers.cloudflare.com/email-service/platform/pricing/),
[enviar desde un Worker](https://developers.cloudflare.com/email-service/api/send-emails/workers-api/),
[dominios](https://developers.cloudflare.com/email-service/configuration/domains/).
