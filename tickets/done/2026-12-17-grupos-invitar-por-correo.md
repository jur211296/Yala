---
id: 2026-12-17-grupos-invitar-por-correo
status: done
priority: medium
area: groups
created: 2026-12-17
updated: 2026-12-17
source: encargo 2026-12-17-grupos-invitar-por-correo (card YAL-40)
---
# Grupos: invitar miembros por correo

En Miembros de un grupo, quien puede compartir el enlace puede también escribir uno o varios correos, y Yala les manda la
invitación. Opción B, decidida por Jürgen el 16-dic-2026. **El envío está apagado en producción**: la entrada no se ve hasta
que Dan lo encienda.

## Qué se hizo

- **App**: «Invitar por correo» debajo de «Compartir enlace». Valida el formato, quita los repetidos y admite pegar una lista.
  Lo enviado queda en Miembros como «Invitación enviada a a…@gmail.com», con «Reenviar». Avisa del tope del día, de la falta
  de conexión y de los correos que no salieron.
- **Servidor**: `POST /groups/invite-email`, con la misma sesión y App Attest que el resto de Grupos. Reusa el enlace de
  siempre, 20 correos al día por cuenta, plantilla en 16 idiomas y la misma respuesta tenga o no cuenta esa persona.
- **Pruebas**: gateway (tope 20/21, idiomas, permiso, correo inválido), unitarias de la app y una de interfaz.

Cómo quedó y **la nota para Dan** (coste, dominio, configuración y orden de encendido):
`docs/propuestas/grupos-invitar-por-correo/README.md`.

## Qué no se probó

- El envío real: ni el correo llegando a una bandeja ni si cae en spam. Se prueba en staging al encenderlo.
- La app contra el servidor desplegado: la ruta no está desplegada en ningún entorno.

## Decidido sin consultar

- Si la lista no cabe en lo que queda del día, no sale ninguno y se dice cuántos quedan.
- Lo enviado se recuerda 7 días, lo que vale el enlace, y solo en ese teléfono. La fila no se va cuando la persona entra al
  grupo: el servidor no dice quién abrió cada correo.
- Los rebotes no se marcan.
- La entrada sale donde hoy sale «Compartir enlace» (dueño o administrador). El servidor acepta también a un miembro si el
  grupo le deja invitar.
- Un idioma que no esté en los 16 recibe el correo en inglés.

## Capturas

Antes y después de Miembros, la hoja, el tope del día y el correo en tres idiomas: https://claude.ai/artifact/21J18xRDCp3ycLuLW6sZAc
