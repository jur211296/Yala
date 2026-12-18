---
id: 2026-12-17-web-app-paridad-7-panel-preferencias-perfil
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-588
source: encargo 2026-12-18-web-app-paridad-7-panel-preferencias-perfil (parte 7 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 7/9: personalizar el Panel, las preferencias y la tarjeta de perfil

Hasta hoy la web leía cómo estaba configurado el Panel y las preferencias en la app, pero no dejaba cambiar nada. Ahora
«Configurar Panel», al final del Panel, oculta y ordena las secciones y las tarjetas de Planificación como la hoja de la
app. En Ajustes, las siete filas de «Personalización» (decimales, formato de moneda, comparar con el período anterior,
período predeterminado, primer día de la semana, solo gastos e íconos de color) se cambian ahí mismo. Y «Editar perfil»
cambia el nombre, el avatar (símbolo, emoji o iniciales), su color y el fondo de la tarjeta. Todo se guarda en la
cuenta y el iPhone lo recibe en su próxima sincronización. Textos en 16 idiomas, con el copy de la app donde existe.

## Qué quedó

- **SQL (sin aplicar)**: `webapp/supabase/web7_03_preferencias_escritura.sql` y su marcha atrás. `web_apply_pref(key,
  value jsonb, hlc)` es SECURITY DEFINER, solo para `yala_web`, empieza por `web_personal_write_guard()`, acepta 15
  claves de una lista blanca, valida el valor con la forma de la app y delega en `apply_pref`. Probado contra un
  Postgres local con la imitación de Supabase de web6_01: aplicar ×2, casos buenos y malos, marcha atrás ×2.
- **Worker**: `POST /api/preferencias/guardar` (`lecturas/preferencias.ts`), una llamada por clave con su HLC c1.
- **Página**: hoja «Configurar Panel» en `Panel.tsx`; filas editables y hoja «Editar perfil» en `Configurar.tsx`.
- **Pruebas**: `webapp/test/paridad/preferencias-panel.test.ts` (20).

## Diferencias con el iPhone, a sabiendas

- La web ofrece 28 de los 36 símbolos del perfil: los otros 8 no tienen dibujo en `simbolos.ts`.
- La moneda principal se acepta en el endpoint, pero no se cambia desde la interfaz (su fila vive en `Divisas.tsx`).
- Distribución por widget, «Herramientas», el tema, el idioma y la foto de perfil no se editan desde aquí.
