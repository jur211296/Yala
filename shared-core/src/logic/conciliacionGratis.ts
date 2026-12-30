/**
 * La conciliación gratis del mes (Jürgen, 18-dic-2026: «uno gratis al mes, lo demás Pro»; 29-dic: contada en la cuenta, la
 * misma en la web y en el iPhone). Sin Yala Pro, una conciliación por mes calendario. Una conciliación es una cuenta (la
 * principal) y un período: volver a la misma con otro PDF no gasta otra.
 *
 * El conteo es una fila por persona en la D1 (`conciliador_web_uso`, migración 0011 del gateway). La usan el Worker de la web
 * (`webapp/src/worker/conciliador.ts`) y el gateway para la app (`gateway/src/conciliacion/ruta.ts`): por eso vive aquí.
 */
import type { Day } from "./dates";

/** Lo que se usa de la D1. A mano y no `D1Database`: las pruebas la cambian por una en memoria. */
export interface D1Cupo {
  prepare(sql: string): { bind(...valores: unknown[]): { first<T>(): Promise<T | null>; run(): Promise<unknown> } };
}

/** El mes (`YYYY-MM`) y la conciliación que gastó su gratis. */
export interface UsoDelMes {
  month_key: string;
  used_key: string;
}

/** `<cuenta principal>|<primer día del período>`. */
export const claveDeConciliacion = (cuenta: string, desde: string) => `${cuenta.toLowerCase()}|${desde}`;

/** El 1 del mes siguiente a un día `YYYY-MM-DD`. */
export function vuelveLaGratis(hoy: Day): Day {
  const y = Number(hoy.slice(0, 4));
  const m = Number(hoy.slice(5, 7));
  return (m === 12 ? `${y + 1}-01-01` : `${y}-${String(m + 1).padStart(2, "0")}-01`) as Day;
}

/**
 * Qué conciliación gastó la gratis del mes de `hoy`, o `null` si sigue libre. Con `gastar` (una clave), si está libre la gasta en
 * esa, en una sola sentencia: dos aparatos a la vez no gastan dos. Lanza si la D1 no contesta o le falta la tabla; quien llama
 * decide, y los dos dejan conciliar.
 */
export async function usoDelMes(db: D1Cupo, sub: string, hoy: Day, gastar: string | null, nowMs: number): Promise<UsoDelMes | null> {
  const mes = hoy.slice(0, 7);
  const usuario = sub.toLowerCase();
  if (gastar !== null) {
    await db
      .prepare(
        "INSERT INTO conciliador_web_uso (user_id, month_key, used_key, used_at) VALUES (?, ?, ?, ?) " +
          "ON CONFLICT(user_id) DO UPDATE SET month_key = excluded.month_key, used_key = excluded.used_key, used_at = excluded.used_at " +
          "WHERE conciliador_web_uso.month_key <> excluded.month_key",
      )
      .bind(usuario, mes, gastar, nowMs)
      .run();
  }
  const fila = await db.prepare("SELECT month_key, used_key FROM conciliador_web_uso WHERE user_id = ?").bind(usuario).first<UsoDelMes>();
  return fila && fila.month_key === mes ? fila : null;
}
