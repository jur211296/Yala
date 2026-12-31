---
id: 2026-12-30-web-alta-terminada-con-respuesta-perdida
status: backlog
priority: low
area: web
created: 2026-12-30
updated: 2026-12-30
source: Revisión del PR de la navegación y la primera vez en la web (YAL-882).
---
# App web: si el alta termina y se pierde la respuesta, repetir da un error

**Qué pasa.** `/api/onboarding/completar` guarda todo y quita la marca de alta de la sesión. Si la conexión se corta justo antes de que
llegue la respuesta, la persona ve «No se pudo crear tu cuenta» y, al tocar otra vez, sale el mismo error (409 `sin_alta`) hasta que
recarga la página. La cuenta está bien creada. Ya pasaba antes de YAL-882.

**Y su hermano, más raro.** Si las cuentas se guardan y esa respuesta no llega al Worker, repetir con otras respuestas cambia la moneda y
«Solo gastos», pero deja las cuentas de la primera vez. Se cierra guardándolo todo en la misma transacción (SQL).

**Qué hacer.** Que la página, ante ese 409, compruebe `/api/me`: sin la marca de alta, el alta terminó y se enseña «¡Tu cuenta está lista!».

**Cómo se sabe que está listo.** Una prueba que termina el alta, tira la respuesta, repite y acaba en la pantalla final.
