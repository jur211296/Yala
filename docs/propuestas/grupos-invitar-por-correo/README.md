# Grupos · invitar por correo (YAL-40) — propuesta para decidir

Lote P09, 16-dic-2026. La maqueta visual está en `maqueta.html` (abrir en el navegador) y en el artifact del cierre.

## Qué hay hoy (medido en origin/2.4)

- En **Miembros** del grupo, la tarjeta «Invita a alguien» acuña un enlace de invitación (`GroupInviteLinkMaker`,
  token del servidor) y abre la **hoja de compartir del sistema**. Esa hoja ya ofrece **Mail**: hoy se puede invitar por
  correo en dos toques, pero la persona tiene que saber que Mail está ahí.
- Yala **no manda correos** de invitación ni busca cuentas por correo. El servidor ya manda la bienvenida de 2.3
  (yalainbox), pero no tiene un envío de invitaciones.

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

## Qué hace falta decidir

1. ¿A, B o C?
2. Si B o C: el límite de envíos por día y si un correo que rebota se marca en la lista.
3. Si B o C: quién manda el correo (remitente `invitaciones@…` o el de bienvenida) — lo despliega Dan.
