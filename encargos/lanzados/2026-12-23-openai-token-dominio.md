Yala
# OpenAI: publicar token de dominio en yala-app.pe y limpiar aviso de descripción
---
escrito: 2026-12-23
---

Escrito: 2026-12-23
cierre: cierra-sola
toca: Web/public/.well-known/openai-apps-challenge, mcp/openai-plugin/plugin.json, docs/propuestas/postulacion-tienda-chatgpt/index.html, tickets/done/openai-token-dominio.md

## Qué hay que hacer
1. Publicar el token de verificación de dominio entregado por OpenAI (`Nd0fI8hqwuZYliEmMYrkEHcZRuP_iermgc4rHAcf15s`, solo texto plano, sin JSON y sin espacios extra) en `Web/public/.well-known/openai-apps-challenge`:
   - En la rama `2.4` (este worktree), junto con el ajuste del punto 2, en un PR contra `2.4` con auto-merge.
   - También abrir un PR chico contra `1.0` con solo `Web/public/.well-known/openai-apps-challenge` (para que Vercel publique de inmediato `https://yala-app.pe/.well-known/openai-apps-challenge` sin esperar al cierre de la 2.4; así lo aprobó Jürgen el 21-dic y lo reafirmó en `t2553u`).
2. En `mcp/openai-plugin/plugin.json`, quitar la palabra `free` de `longDescription` (`"a free Yala account"` → `"a Yala account"`) para resolver el aviso del validador de OpenAI (*«Remove pricing, subscription offers, and temporary promotions from the description»*). Si `docs/propuestas/postulacion-tienda-chatgpt/generar.py` regenera `index.html`, córrelo y súbelo en el mismo PR de `2.4`.
3. Dejar la nota de cierre en `tickets/done/openai-token-dominio.md`.

## Cómo se sabe que está bien
- `Web/public/.well-known/openai-apps-challenge` contiene exactamente `Nd0fI8hqwuZYliEmMYrkEHcZRuP_iermgc4rHAcf15s`.
- `mcp/openai-plugin/plugin.json` es JSON válido y no menciona precios, «free» ni ofertas en sus descripciones.
- Ambos PRs (`1.0` y `2.4`) quedan abiertos sin firma de IA (el hook la rechaza) y con auto-merge cuando aplique.
- No esperes el CI ni el merge de otro PR.
- Tienes permiso explícito para usar un segundo simulador o el iPhone 14 de QA (`00008110-001A35A6267A401E`) por DeviceMCP si lo necesitaras (tope: 2 simuladores en la Max, 1 en la Mini), aunque esta tarea es solo web/JSON y no requiere simulador.
- Termina con `/cerrar-total`.
