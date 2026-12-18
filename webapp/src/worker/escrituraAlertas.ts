/**
 * Paridad de Yala web con iOS, parte 8 de 9 (YAL-589): las alertas y recordatorios (`NotificationItem` de la app, Ajustes
 * → Notificaciones). Directo en la nube por las tres funciones cerradas de
 * `webapp/supabase/web7_04_notificaciones_escritura.sql`:
 *
 * - `POST /api/alertas/listar` `{}` → `{alertas}`, en el orden de la app. Es un POST porque la web no puede leer
 *   `notification_items` con su token de lectura (el conector no tiene SELECT ahí).
 * - `POST /api/alertas/guardar` `{id?, nombre?, texto?, hora?, minuto?, activa?, icono?, color?, dias?, reporte?,
 *   orden?}`. Sin `id` crea un recordatorio propio (`custom`: nombre, texto, hora y minuto obligatorios; el resto, lo que
 *   pone la app al crearlo); con `id` cambia SOLO lo que llega y lo que su tipo deja (lo vuelve a mirar la base).
 *   `dias`: `null` o `[]` = todos; si no, de 1 a 6 días, 1 = domingo … 7 = sábado. `reporte`: `{dato, dia}`, siempre
 *   los dos, porque la app los guarda juntos.
 * - `POST /api/alertas/borrar` `{id}`: solo los recordatorios propios; las alertas de la app se apagan.
 *
 * Mientras Dan no aplique web7_04, las tres responden 409 `escritura_apagada` (la función no existe) y la hoja lo dice.
 * El iPhone baja el cambio en su siguiente sincronización y es él quien programa sus avisos.
 */
import { empaquetar } from "./escrituraPersonal";
import {
  alertaDeFila,
  COLOR_RE,
  DATOS_DE_REPORTE,
  diasDeReporte,
  entero,
  ICONO_RE,
  NOMBRE_MAX,
  ORDEN_MAX,
  PUEDE,
  TEXTO_MAX,
  texto,
  uuid,
  type Alerta,
  type TipoDeAlerta,
} from "./lecturas/alertas";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

// ─── Leer ──────────────────────────────────────────────────────────────────────────────────────────────────────

export { alertaDeFila };
export type { Alerta };

async function listar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const r = await p.rpc("web_list_notification_items", {});
  if (!r.ok) return r;
  const filas = Array.isArray(r.value) ? (r.value as unknown[]) : [];
  const alertas = filas
    .map((f, i) => (f && typeof f === "object" && !Array.isArray(f) ? alertaDeFila(f as Record<string, unknown>, i) : null))
    .filter((x): x is Alerta => x !== null);
  return { ok: true, status: 200, body: { alertas } };
}

// ─── Guardar ───────────────────────────────────────────────────────────────────────────────────────────────────

type Fallo = { ok: false; error: "invalid" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
const prohibido = (campo: string): Fallo => ({ ok: false, error: "not_allowed", campo });

/**
 * Del cuerpo de la página a las columnas de `notification_items`, solo con lo que llega. `tipo`: el de la alerta (al
 * crear, `custom`). Valida lo mismo que la base (que lo vuelve a validar) para responder con el campo que falla.
 */
export function columnasDeAlerta(o: Record<string, unknown>, tipo: TipoDeAlerta, nueva: boolean): { ok: true; plano: Record<string, unknown> } | Fallo {
  const plano: Record<string, unknown> = {};
  const hay = (k: string) => k in o && o[k] !== undefined;

  if (hay("nombre") || nueva) {
    if (!PUEDE.nombre(tipo)) return prohibido("nombre");
    const n = texto(o.nombre, NOMBRE_MAX);
    if (!n) return entrada("nombre");
    plano.name = n;
  }
  if (hay("texto") || nueva) {
    if (!PUEDE.texto(tipo)) return prohibido("texto");
    const t = texto(o.texto, TEXTO_MAX);
    if (!t) return entrada("texto");
    plano.text = t;
  }
  for (const [k, col, max] of [
    ["hora", "hour", 23],
    ["minuto", "minute", 59],
  ] as const) {
    if (!hay(k) && !nueva) continue;
    if (!PUEDE.hora(tipo)) return prohibido(k);
    const v = entero(o[k], 0, max);
    if (v === null) return entrada(k);
    plano[col] = v;
  }
  if (hay("activa")) {
    if (typeof o.activa !== "boolean") return entrada("activa");
    plano.is_active = o.activa;
  }
  if (hay("icono")) {
    if (!PUEDE.icono(tipo)) return prohibido("icono");
    if (typeof o.icono !== "string" || !ICONO_RE.test(o.icono) || o.icono.length > 60) return entrada("icono");
    plano.icon_name = o.icono;
  }
  if (hay("color")) {
    if (!PUEDE.icono(tipo)) return prohibido("color");
    if (typeof o.color !== "string" || !COLOR_RE.test(o.color)) return entrada("color");
    plano.color_hex = o.color.toUpperCase();
  }
  if (hay("dias")) {
    if (!PUEDE.dias(tipo)) return prohibido("dias");
    if (o.dias === null) plano.weekdays_raw = null;
    else {
      if (!Array.isArray(o.dias) || o.dias.some((d) => entero(d, 1, 7) === null)) return entrada("dias");
      const dias = [...new Set(o.dias as number[])].sort((a, b) => a - b);
      // Ninguno o los siete: todos los días, como `selectedWeekdays` de la app.
      plano.weekdays_raw = dias.length === 0 || dias.length === 7 ? null : dias.map(String);
    }
  }
  if (hay("reporte")) {
    if (!PUEDE.reporte(tipo)) return prohibido("reporte");
    const r = o.reporte && typeof o.reporte === "object" && !Array.isArray(o.reporte) ? (o.reporte as Record<string, unknown>) : null;
    if (!r || !(DATOS_DE_REPORTE as readonly string[]).includes(String(r.dato))) return entrada("reporte");
    if (!(diasDeReporte(tipo) as readonly string[]).includes(String(r.dia))) return entrada("reporte");
    plano.report_data_type = r.dato;
    plano.report_day_preference = r.dia;
  }
  if (hay("orden")) {
    const v = entero(o.orden, 0, ORDEN_MAX);
    if (v === null) return entrada("orden");
    plano.sort_order = v;
  }
  return { ok: true, plano };
}

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Record<string, unknown>) : null;
  if (!o) return entrada("cuerpo");
  let id: string | null = null;
  if (o.id !== undefined && o.id !== null) {
    id = uuid(o.id);
    if (!id) return entrada("id");
  }
  const nueva = id === null;
  let tipo: TipoDeAlerta = "custom";
  if (!nueva) {
    // El tipo de la fila decide qué se puede tocar: lo trae la lista (la base lo vuelve a mirar).
    const lista = await p.rpc("web_list_notification_items", {});
    if (!lista.ok) return lista;
    const fila = (Array.isArray(lista.value) ? (lista.value as Record<string, unknown>[]) : []).find((f) => uuid(f?.sync_id) === id);
    if (!fila) return { ok: false, error: "not_found" };
    tipo = alertaDeFila(fila, 0)?.tipo ?? "custom";
  }
  const leido = columnasDeAlerta(o, tipo, nueva);
  if (!leido.ok) return leido;
  const plano = leido.plano;
  if (nueva) {
    // Lo que pone la app al crear uno (`NotificationEditorSheet`): encendido, ícono y color de `custom` y al final.
    Object.assign(plano, {
      type_raw: "custom",
      created_at: new Date(p.nowMs).toISOString(),
      is_active: plano.is_active ?? true,
      icon_name: plano.icon_name ?? "bell.fill",
      color_hex: plano.color_hex ?? "#64D2FF",
      sort_order: plano.sort_order ?? 100,
    });
  }
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const sync = id ?? crypto.randomUUID();
  const paquete = empaquetar("notification_items", plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_notification_item", { p_sync_id: sync, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: nueva ? 201 : 200, body: { id: sync, creada: nueva } };
}

// ─── Borrar ────────────────────────────────────────────────────────────────────────────────────────────────────

async function borrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Record<string, unknown>) : null;
  const id = uuid(o?.id);
  if (!id) return entrada("id");
  const r = await p.rpc("web_delete_notification_item", { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, borrada: true } };
}

export const LISTAR_ALERTAS: RutaDeEscritura = { escribir: listar };
export const GUARDAR_ALERTA: RutaDeEscritura = { escribir: guardar };
export const BORRAR_ALERTA: RutaDeEscritura = { escribir: borrar };
