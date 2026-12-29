/**
 * Grupos de la web no puede volver a quedarse sin permiso (YAL-836).
 *
 * El gateway lee los grupos con cinco funciones `groups_pull_rows_*` como `yala_mcp_reader` (`yala_web` lo hereda). Cambiar
 * lo que devuelve una función exige DROP + CREATE, y el DROP se lleva ese permiso sin avisar: pasó con tres de las cinco y
 * `/api/grupos` respondió 503 semanas sin que nada fallara antes. Este caso lee las migraciones: la que recree una función
 * que usa la web tiene que volver a darle el permiso ella misma.
 *
 * El comportamiento de `web9_05` lo prueba `sql/correr.sh` contra un Postgres local (no corre en `npm test`: necesita
 * `initdb`).
 */
import { readFileSync, readdirSync } from "node:fs";
import { describe, expect, it } from "vitest";

const RAIZ = new URL("../../../", import.meta.url);
const leer = (ruta: string) => readFileSync(new URL(ruta, RAIZ), "utf8");
const CARPETAS = ["qa/cloud/", "webapp/supabase/"];

/** Las partes de Grupos que pide el gateway, leídas de su código: una sexta entra aquí sola. */
const PARTES = [...(/const ENTITIES = \[([^\]]*)\]/.exec(leer("gateway/src/web/groupsReader.ts"))?.[1] ?? "").matchAll(/"(\w+)"/g)].map(
  (m) => m[1],
);
/** Todo lo que la web ejecuta al leer Grupos: las funciones y lo que usan sus políticas y su descifrado. */
const FUNCIONES = [
  ...PARTES.map((p) => `groups_pull_rows_${p}`),
  "is_group_member",
  "is_group_writer",
  "yala_try_decrypt",
  "yala_is_web_reader",
];

/**
 * Migraciones anteriores a web9_05 que recrean funciones sin devolver el permiso. Ya están aplicadas y no se reescriben:
 * las repara web9_05, que hay que volver a aplicar si se aplica otra vez alguna de estas o su marcha atrás. NO SE AÑADE
 * NADA AQUÍ: una migración nueva lleva su `grant execute … to authenticated, yala_mcp_reader`.
 */
const ANTERIORES = [
  "qa/cloud/g14_01_group_budget_limit.sql",
  "qa/cloud/g29_01_group_change_author.sql",
  "qa/cloud/g29_01_rollback.sql",
  "qa/cloud/g37_01_group_is_person.sql",
  "qa/cloud/g37_01_rollback.sql",
  "qa/cloud/g43_01_group_activity_dates.sql",
  "qa/cloud/g43_01_rollback.sql",
  "qa/cloud/prestamos_2_4_loan_columns.sql",
  "qa/cloud/prestamos_2_4_rollback.sql",
];

/** Las funciones que el SQL borra y a las que después no les devuelve el permiso de la web. */
function sinPermiso(sql: string): string[] {
  const sentencias = sql.replace(/--.*$/gm, "").toLowerCase().split(";");
  const ultima = (casa: (s: string) => boolean) => sentencias.map(casa).lastIndexOf(true);
  const nombra = (s: string, f: string) => new RegExp(`\\b${f}\\b`).test(s);
  return FUNCIONES.filter((f) => {
    const borrada = ultima((s) => /\bdrop\s+function\b/.test(s) && nombra(s, f));
    // Borrada y no vuelta a crear es una marcha atrás que la retira: no hay a qué dar permiso.
    const creada = ultima((s) => /\bcreate\s+(or\s+replace\s+)?function\b/.test(s) && nombra(s.split("(", 1).join(""), f));
    if (borrada < 0 || creada < borrada) return false;
    return !sentencias
      .slice(borrada)
      .some((s) => /\bgrant\s+(execute|all)\b/.test(s) && nombra(s, f) && /\bto\b[^()]*\byala_mcp_reader\b[^()]*$/.test(s));
  });
}

const migraciones = CARPETAS.flatMap((c) =>
  readdirSync(new URL(c, RAIZ))
    .filter((f) => f.endsWith(".sql"))
    .map((f) => c + f),
);

describe("permisos de lectura de Grupos en la web", () => {
  it("lee del gateway las cinco partes de Grupos", () => {
    expect(PARTES).toEqual(["split_groups", "group_members", "split_expenses", "split_shares", "split_settlements"]);
  });

  it("ninguna migración nueva recrea una función de la web sin devolverle el permiso", () => {
    const malas = migraciones
      .filter((ruta) => !ANTERIORES.includes(ruta))
      .map((ruta) => ({ ruta, funciones: sinPermiso(leer(ruta)) }))
      .filter((m) => m.funciones.length > 0);
    expect(malas, "añade `grant execute on function … to authenticated, yala_mcp_reader` tras recrearlas").toEqual([]);
  });

  it("las anteriores siguen siendo las que eran: la lista no tapa nada más", () => {
    expect(migraciones.filter((ruta) => sinPermiso(leer(ruta)).length > 0).sort()).toEqual([...ANTERIORES].sort());
  });

  it("distingue la que devuelve el permiso de la que no", () => {
    const recrea = `drop function if exists public.groups_pull_rows_split_groups(text);
      create function public.groups_pull_rows_split_groups(p text) returns table(a text) language sql as $$ select 1 $$;`;
    const da = (roles: string) => `${recrea} grant execute on function public.groups_pull_rows_split_groups(text) to ${roles};`;
    expect(sinPermiso(da("authenticated"))).toEqual(["groups_pull_rows_split_groups"]);
    expect(sinPermiso(da("authenticated, yala_mcp_reader"))).toEqual([]);
    // Dado antes de borrar, o en un comentario, no cuenta.
    expect(sinPermiso(`grant execute on function public.groups_pull_rows_split_groups(text) to yala_mcp_reader; ${recrea}`)).toHaveLength(1);
    expect(sinPermiso(`${da("authenticated")} -- to yala_mcp_reader`)).toHaveLength(1);
  });

  it("web9_05 da el permiso de cada parte que pide el gateway, y su marcha atrás no toca al iPhone", () => {
    const sql = leer("webapp/supabase/web9_05_grupos_lectura_web.sql").replace(/--.*$/gm, "");
    const grant = /grant execute on function([\s\S]*?)to yala_mcp_reader;/.exec(sql)?.[1] ?? "";
    for (const parte of PARTES) expect(grant).toContain(`public.groups_pull_rows_${parte}(text, bigint, int, text)`);
    expect(sql.match(/\bgrant\b/g)).toHaveLength(1);
    const atras = leer("webapp/supabase/web9_05_grupos_lectura_web_rollback.sql").replace(/--.*$/gm, "");
    expect(atras.match(/\brevoke\b[\s\S]*?;/g)?.map((r) => /from (\w+);$/.exec(r)?.[1])).toEqual(["yala_mcp_reader"]);
  });
});
