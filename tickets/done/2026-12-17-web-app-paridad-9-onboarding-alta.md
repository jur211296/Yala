---
id: 2026-12-17-web-app-paridad-9-onboarding-alta
status: done
priority: high
area: web
created: 2026-12-17
updated: 2026-12-18
card: YAL-590
source: encargo 2026-12-18-web-app-paridad-9-onboarding-alta (parte 9 de 9 de la paridad de Yala web con iOS)
---
# Yala web paridad 9/9: alta de cuenta nueva desde la web

Hasta hoy quien entraba a la web sin haber activado la nube en el iPhone veía «activa la nube en tu iPhone» y se
quedaba fuera. Ahora la web le crea la cuenta, una pregunta por pantalla, como el onboarding de la app:

1. **Bienvenida** con «Crear mi cuenta» (o «Salir»).
2. **Tu moneda principal**, con buscador; la sugerida sale del país del navegador.
3. **Tu primera cuenta**: tipo (General, Efectivo, Cuenta corriente o Ahorros), nombre y saldo inicial. «Agregar
   cuenta» suma hasta cinco.
4. **Categorías para empezar**: las de siempre de la app (recomendado) o ninguna.
5. **Listo** → Panel.

Quien ya tenía la cuenta completa entra directo al Panel, sin ninguna llamada de más. Quien activa y cierra el
navegador antes de terminar vuelve al alta, no a un Panel vacío. Textos en los 16 idiomas, con el copy de la app.

## Qué quedó

- **SQL (sin aplicar)**: `webapp/supabase/web7_05_onboarding_web.sql` y su marcha atrás. Tres funciones SECURITY
  DEFINER solo para `yala_web`: `web_activate_cloud_account` (delega en `claim_account` con kind `complete`, sin
  pisar una cuenta que volvió a iCloud ni otra a medio migrar), `web_onboarding_state` y `web_onboarding_seed`, que
  escribe categorías, cuentas y saldo inicial (`initial_balance`) de una vez y solo si la cuenta nació en la web y
  sigue vacía. Probado contra un Postgres local (`webapp/test/paridad/sql/onboarding.sh`, 44 comprobaciones; aplicar
  ×2, marcha atrás ×2 y otra vez).
- **Worker**: `/api/onboarding/activar` y `/api/onboarding/completar` (`onboarding.ts`); la sesión lleva la marca de
  alta y todo lo personal contesta 409 mientras tanto. Sin web7_05 aplicada, todo sigue como antes.
- **Semilla de categorías** generada de `CategorySeed.swift` y los `Localizable.strings` de iOS
  (`webapp/scripts/semilla_categorias.py` → `webapp/src/worker/semillaCategorias.ts`; `--comprobar` dice si está al
  día).
- **Página**: `app/Onboarding.tsx` sobre la tarjeta de la entrada.
- **Pruebas**: `webapp/test/paridad/onboarding.test.ts` (26).

## Diferencias con el iPhone, a sabiendas

- Sin Mascota, sin permisos de notificaciones y sin el paso de Pro: el encargo deja fuera Mascota y la pasarela de
  cobro.
- La tarjeta de crédito no se ofrece en el alta: se crea después, desde Cuentas.
- Una cuenta «solo Grupos» sigue entrando como hasta ahora, sin pasar por el alta.

## Pendiente de Dan

Aplicar `web7_05_onboarding_web.sql` en staging (después de web6_01 y web7_03), comprobar y luego en producción; el
deploy del Worker va después del SQL.
