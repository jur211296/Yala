/**
 * Por dónde sale el correo de invitación. El gateway no tenía ninguna salida de correo (`src/mail/` solo recibe), así que
 * queda detrás de esta interfaz y la elige `INVITE_EMAIL_MODE`:
 * - ausente o cualquier otro valor → apagado: la ruta contesta 403 `yala_feature_off` y `/config` no la anuncia, así que
 *   la app ni enseña la entrada;
 * - `"simulado"` → recorre todo el camino y no manda nada. Nunca en producción: diría «enviada» sin enviar;
 * - `"cloudflare"` → Cloudflare Email Service por el binding `INVITE_EMAIL`, desde `INVITE_EMAIL_FROM`. Sin los dos, apagado.
 *
 * Qué hay que configurar para encenderlo: `docs/propuestas/grupos-invitar-por-correo/README.md`, «Nota para Dan».
 */
import type { Env } from "../../env";

export interface CorreoSaliente {
  para: string;
  asunto: string;
  texto: string;
  html: string;
}

export interface EnviadorDeCorreo {
  /** Lanza si el proveedor no lo aceptó. */
  enviar(correo: CorreoSaliente): Promise<void>;
}

/** Lo que se usa del binding `send_email` de Cloudflare Email Service. */
export interface BindingDeCorreo {
  send(m: { to: string; from: { email: string; name: string }; subject: string; text: string; html: string }): Promise<unknown>;
}

export function enviadorDeInvitaciones(env: Env): EnviadorDeCorreo | null {
  switch (env.INVITE_EMAIL_MODE) {
    case "simulado":
      if (env.ENVIRONMENT !== "staging") return null;
      return {
        async enviar() {
          console.log("[invitar-correo] simulado: no se manda nada");
        },
      };
    case "cloudflare": {
      const binding = env.INVITE_EMAIL;
      const from = env.INVITE_EMAIL_FROM;
      if (!binding || !from) return null;
      return {
        async enviar(c) {
          await binding.send({ to: c.para, from: { email: from, name: "Yala" }, subject: c.asunto, text: c.texto, html: c.html });
        },
      };
    }
    default:
      return null;
  }
}

/** ¿Se puede invitar por correo? Lo publica `/config` (`groups.inviteByEmail`). */
export function invitarPorCorreoEncendido(env: Env): boolean {
  return enviadorDeInvitaciones(env) !== null;
}
