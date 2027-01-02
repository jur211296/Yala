# Video demo de 90 s para la tienda de ChatGPT

**Estado (23-dic-2026): sin grabar.** Hay dos tomas de nueve. Faltan las siete de ChatGPT y de la Bandeja.

| Fichero | Qué es |
|---|---|
| `tomas.json` | Las ocho escenas del guion: segundos, subtítulo en inglés y qué recorte de qué toma va en cada una |
| `montar.py` | Une las tomas, pone los subtítulos y saca un MP4 H.264 a 1920×1080, sin audio |

```bash
python3 docs/propuestas/postulacion-tienda-chatgpt/video/montar.py <carpeta-de-tomas> yala-chatgpt-demo.mp4
```

Si falta una toma, no monta nada y dice cuál. También frena si pasa de 90 s o si queda una pista de audio. Al lado del
MP4 deja una imagen con un cuadro por escena, para mirar los subtítulos y que no salga ninguna credencial. Con
`--ensayo` pone un cartel rojo donde falta una toma: sirve para probar y **no se publica**.

## Tomas hechas

Están en la Mini, en `~/Claude/entregas/2026-12-23-openai-video-demo-y-paquete-final/tomas/`. Salen del simulador, con
la 2.3.1 en inglés y los datos de ejemplo de la ficha. **No son de la cuenta demo.**

- `01-panel.mov`: el Panel. En «Your balance» no se ve si la nube está activada.
- `08-your-ai.mov`: Ajustes → «Your AI» → desconectar ChatGPT. La pantalla es la real, pero las conexiones son las de
  prueba de la versión de desarrollo (`-uitest-conecta-tu-ia-demo`). Por eso lleva la etiqueta «Sample data».

## Qué bloquea el resto

1. **ChatGPT web no tiene sesión** en el Chrome de la Mini que usan las sesiones (medido el 23-dic).
2. **La escena de conexión pide la contraseña del revisor** en `mcp.yala-app.pe`, que es producción. La escribe una
   persona; las sesiones de Claude no teclean contraseñas ahí.
3. **La app no puede abrir la cuenta demo.** Solo entra con Apple o Google (`CloudAuthService.swift`) y la cuenta demo es
   de correo y contraseña. El borrador que apunte ChatGPT no se puede enseñar en la Bandeja del iPhone, ni desconectar
   desde ahí esa conexión.

## Cómo seguir, si se aprueba la opción recomendada

El borrador se enseña dentro de ChatGPT, con la herramienta `ver_bandeja`, y no en el iPhone.

1. Una persona entra en `https://chatgpt.com` en el Chrome de la Mini. Yala avisa en la app de que un conector propio
   pide un plan de pago y el modo desarrollador de ChatGPT.
2. Se añade el conector `https://mcp.yala-app.pe/mcp` y se pulsa «Continue». Mientras se graba, la persona abre
   «Reviewer sign-in» y escribe las credenciales. El campo de la contraseña sale con puntos; el correo sí se vería, así
   que ese tramo se corta.
3. La sesión graba las preguntas, en un chat nuevo y con la barra lateral cerrada para que no salgan chats ni nombres:
   `03-gasto`, `04-presupuestos`, `05-recurrentes`, `06a-apuntar`, `06b-bandeja` («What's waiting in my Yala Inbox?») y
   `07-transferir`.
4. Se ajustan los recortes en `tomas.json`, se monta y se mira cuadro a cuadro.
5. El MP4 va a `Web/public/demo/yala-chatgpt-demo.mp4`, en un PR contra `1.0` y en otro contra `2.4`.
6. Con la URL en 200 y `video/mp4`, se escribe en `review.demo_recording_url` y se arma el ZIP final.
