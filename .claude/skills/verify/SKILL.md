---
name: verify
description: Comprueba un cambio de Yala en el producto corriendo, con una receta corta por zona — app, web, gateway o conector MCP. Úsala antes de cada commit que cambie lo que se ve o cómo se comporta.
---

# Verificar un cambio en Yala

Abre el producto y mira si el cambio hace lo que debe. Es el paso previo a `/gate`, que decide si se commitea.

## 1 · Corre la receta de cada zona tocada

| Tocaste | Receta | Tarda |
|---|---|---|
| `Yala/`, `YalaWidgets/`, `YalaShare/` | `bash .claude/skills/verify/app.sh --pantalla <la tuya> --espera "<texto>"` | 1 min si ya está compilada; 2-3 min tras un cambio; 6 min la primera vez |
| `Web/` (yala-app.pe) | `bash .claude/skills/verify/servidor.sh sitio` | 3 s |
| `webapp/` (Yala web) | `bash .claude/skills/verify/servidor.sh webapp` | 14 s |
| `gateway/` | `bash .claude/skills/verify/servidor.sh gateway` | 14 s |
| `mcp/` | `bash .claude/skills/verify/servidor.sh mcp` | 5 s |
| `shared-core/` | `webapp`, `gateway` y `mcp`: los tres lo usan | 33 s |

La primera vez en un worktree suma `npm ci`. Listo cuando cada zona tocada acaba en `✓ … en verde`. Con una `✗`,
arregla la causa y repite solo esa zona.

## 2 · Prueba lo que cambiaste, bien y mal

La receta cubre lo común; tu cambio lo compruebas tú, con **un caso que debe salir y otro que debe rechazarse**.

- **App.** Elige `--espera` con el dato que cambia (la cifra, el texto nuevo), no con un título que ya estaba. Otra
  siembra o estado: `-- -uitest-seed <perfil>` y los ganchos de `Yala/App/UITestHooks.swift`. Si hay que tocar la
  pantalla, un XCUITest: `bash qa/scripts/pruebas-rapidas.sh probar -only-testing:YalaUITests/<Clase>`.
- **Servidores.** Añade `--abierto`: deja el Worker encendido y dice la URL y cómo apagarlo. Llama a la ruta que
  tocaste con `curl`, o abre la página en el navegador; después apágalo con el comando que imprimió.
- **Una ruta o página nueva que deba seguir viva** gana su línea `sonda` en `servidor.sh`. Compruébala rompiendo a
  propósito lo que vigila: una sonda que sigue verde con el error puesto no vigila nada.

Listo cuando viste los dos casos en pantalla o en la respuesta, no solo en el código.

## Lo que estas recetas no ven

Dilo en el cierre si tu cambio cae aquí:

- **App Attest de verdad, notificaciones y cámara:** piden iPhone. El simulador no tiene App Attest.
- **Entrar con una cuenta y leer datos reales:** en local no hay sesión de Supabase. Es
  `npm run test:e2e` en `webapp/` o `mcp/`, contra staging (credenciales en su README).
- **Llamadas entre Workers** (web o conector → gateway): cada uno corre solo.
- **Producción:** aquí todo usa la configuración de staging, salvo el gateway, que exige App Attest como producción.

## 3 · Evidencia

En `~/Claude/entregas/<sesión>/evidencia/`: `antes.png` y `despues.png` si se ve (`app.sh --captura <ruta>`); si no, el
comando y su salida literal. Cierra con una línea por caso: qué hiciste, qué esperabas y qué salió.
