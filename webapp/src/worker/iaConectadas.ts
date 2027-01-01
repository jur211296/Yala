/**
 * «Tu IA» (YAL-884, BAN-51): qué IA tienen acceso a los datos de la persona, y quitarle el acceso a una. Lo sabe el conector
 * (`mcp/src/webConnections.ts`), al que se llega por el service binding `MCP_CONNECTIONS` con el token de la sesión.
 *
 * - `POST /api/ia-conectadas/listar` `{}` → `{conexiones, motivo?}`. Sin el binding, o con el conector sin esa entrada, `conexiones: null`:
 *   la página lo dice y los pasos para conectar siguen.
 * - `POST /api/ia-conectadas/quitar` `{id}` → `{quitada}`. `false`: ya no estaba, que para la persona es lo mismo.
 *
 * No toca la nube personal: no usa el reloj ni las funciones de escritura.
 */
import type { IAConectada } from "./lecturas/iaConectadas";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

type ErrorConexiones = "disabled" | "token" | "role" | "upstream";
type Resultado<T> = ({ ok: true } & T) | { ok: false; error: ErrorConexiones };

/** El service binding al conector (entrada `WebConnections`). */
export interface ConexionesBinding {
  listar(token: string): Promise<Resultado<{ conexiones: IAConectada[] }>>;
  quitar(token: string, id: string): Promise<Resultado<{ quitada: boolean }>>;
}

export interface ClienteConexiones {
  listar(): Promise<Resultado<{ conexiones: IAConectada[] }>>;
  quitar(id: string): Promise<Resultado<{ quitada: boolean }>>;
}

/** Con el token de ahora y, si el conector contesta `role` (token de antes de web3_02), una renovación y otro intento. Nunca lanza. */
export function clienteConexiones(binding: ConexionesBinding, tokenActual: () => string, renovar: () => Promise<string | null>): ClienteConexiones {
  const llamar = async <T>(fn: (t: string) => Promise<Resultado<T>>): Promise<Resultado<T>> => {
    const seguro = async (t: string): Promise<Resultado<T>> => {
      try {
        return await fn(t);
      } catch (err) {
        console.log(JSON.stringify({ evento: "web_conexiones_binding_error", motivo: err instanceof Error ? err.name : "desconocido" }));
        return { ok: false, error: "upstream" };
      }
    };
    const r = await seguro(tokenActual());
    if (r.ok || r.error !== "role") return r;
    const nuevo = await renovar();
    return nuevo ? seguro(nuevo) : r;
  };
  return { listar: () => llamar((t) => binding.listar(t)), quitar: (id) => llamar((t) => binding.quitar(t, id)) };
}

async function listar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const r = await p.conexiones?.listar();
  return { ok: true, status: 200, body: r?.ok ? { conexiones: r.conexiones } : { conexiones: null } };
}

async function quitar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = p.cuerpo && typeof p.cuerpo === "object" ? (p.cuerpo as Record<string, unknown>).id : null;
  if (typeof id !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(id)) return { ok: false, error: "invalid", campo: "id" };
  const r = await p.conexiones?.quitar(id);
  if (!r?.ok) return { ok: false, error: "upstream" };
  return { ok: true, status: 200, body: { quitada: r.quitada } };
}

export const LISTAR_IA: RutaDeEscritura = { escribir: listar };
export const QUITAR_IA: RutaDeEscritura = { escribir: quitar };
