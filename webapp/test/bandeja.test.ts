/**
 * La Bandeja completa (lote 14 de la auditoría del 16-dic-2026): origen, qué falta, orden por día, unidos, «Ya
 * registrado», archivados y la Bandeja sin el permiso de `web5_01`.
 *
 * Paridad: el origen con `InboxDraftSourceName.swift` y `DraftSourceType.swift` (la lista se lee del propio enum); «Ya
 * registrado» con los casos de `YalaTests/InboxDuplicateCheckTests.swift` (−42,50 a tres horas sí; −42,52, otra cuenta
 * o dos días antes, no); Archivados con `InboxDraft.isShownInArchive`.
 *
 * Y la pantalla propia (rediseño del 28-dic-2026): qué guarda «Guardar los listos» y qué categorías se proponen
 * (`bandejaMotor.ts`). Guardar y descartar en el Worker: `escritura-personal/bandeja-escritura.test.ts`.
 *
 * Sin pasar, porque la web no lo hace: unir, separar y «¿Es el mismo gasto?» entre dos pendientes
 * (`InboxSameExpensePairing`), que se contestan en el iPhone.
 */
import { readFileSync } from "node:fs";
import { createElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { beforeAll, describe, expect, it } from "vitest";
import {
  COLUMNAS_WEB5,
  ORIGENES,
  faltaDe,
  fuentesDe,
  gemeloDe,
  ordenar,
  origenDe,
  type Archivados,
  type Bandeja,
  type Borrador,
  type Gemelo,
} from "../src/worker/lecturas/bandeja";
import { MARCAS, TEXTOS } from "../src/client/i18n/areas/bandeja";
import type { Categoria, Cuenta } from "../src/client/app/api";
import { aprobacionDe, busquedasPara, completos, faltaAhora, proponer } from "../src/client/app/bandejaMotor";
import { world, type TestUser, type World } from "./fakes";

const raiz = new URL("../../", import.meta.url);
const leer = (ruta: string) => readFileSync(new URL(ruta, raiz), "utf8");
/** Lo que nunca se lee: el texto que dictó o fotografió la persona. Partido para que este archivo no lo nombre entero. */
const CRUDO = ["raw", "text"].join("_");

describe("el origen de cada pendiente (`InboxDraftSourceName`)", () => {
  it("la web conoce los mismos casos que `DraftSourceType`, y cada uno tiene etiqueta en los 16 idiomas", () => {
    const swift = leer("Yala/Models/DraftSourceType.swift");
    const cuerpo = swift.slice(swift.indexOf("enum DraftSourceType"), swift.indexOf("var isFromGroup"));
    const casos = [...cuerpo.matchAll(/^\s*case (\w+)/gm)].map((m) => m[1]);
    expect(casos.length).toBeGreaterThan(10);
    expect([...ORIGENES]).toEqual(casos);
    for (const [idioma, textos] of Object.entries(TEXTOS)) {
      const etiquetas: Record<string, string> = { ...textos.origen, ...MARCAS };
      expect(Object.keys(etiquetas).sort(), idioma).toEqual([...ORIGENES].sort());
      for (const caso of ORIGENES) expect(etiquetas[caso]!.trim(), `${idioma} · ${caso}`).not.toBe("");
    }
    expect(Object.keys(TEXTOS)).toHaveLength(16);
  });

  it("tu IA con su nombre, el estado de cuenta, la web y los avisos del banco", () => {
    expect(origenDe("aiConnector", "Claude", true)).toEqual({ tipo: "ia", nombre: "Claude" });
    expect(origenDe("aiConnector", " ChatGPT ", true)).toEqual({ tipo: "ia", nombre: "ChatGPT" });
    // Solo los tres nombres exactos (`ConectaTuIALogic.Provider`): otro texto es «Tu IA».
    expect(origenDe("aiConnector", "claude", true)).toEqual({ tipo: "ia", nombre: null });
    expect(origenDe("bankStatement", "PLAZA VEA 123", true)).toEqual({ tipo: "bankStatement" });
    expect(origenDe("automation", "Yala web", true)).toEqual({ tipo: "web" });
    expect(origenDe("automation", "BCP", true)).toEqual({ tipo: "aviso", banco: "BCP", entendido: true });
    expect(origenDe("automation", "Aviso", true)).toEqual({ tipo: "aviso", banco: null, entendido: true });
    expect(origenDe("automation", "Yape", false)).toEqual({ tipo: "aviso", banco: "Yape", entendido: false });
    expect(origenDe("automation", "Atajo propio", true)).toEqual({ tipo: "automation" });
    expect(origenDe("voice", null, true)).toEqual({ tipo: "voice" });
  });

  it("un origen que la web no conoce no se llama «Manual»", () => {
    expect(origenDe("algoNuevo", null, true)).toEqual({ tipo: "desconocido" });
    expect(origenDe(null, null, true)).toEqual({ tipo: "desconocido" });
    // El cliente lo dice con el nombre genérico de la app (`BandejaDetalle.nombreDeOrigen`).
    for (const textos of Object.values(TEXTOS)) expect(textos.origen.automation).not.toBe(textos.origen.manual);
  });

  it("las fuentes de un pendiente unido, la suya primero; una desconocida, con el nombre genérico", () => {
    const propia = origenDe("applePay", null, true);
    expect(fuentesDe(propia, undefined)).toBeNull();
    expect(fuentesDe(propia, { sync_id: "x", fuentes: [] })).toBeNull();
    expect(
      fuentesDe(propia, {
        sync_id: "x",
        fuentes: [
          { source_type_raw: "emailAlert", evidence: null, has_amount: true },
          { source_type_raw: "deUnaVersionFutura", evidence: null, has_amount: true },
        ],
      }),
    ).toEqual([{ origen: { tipo: "applePay" } }, { origen: { tipo: "emailAlert" } }, { origen: { tipo: "automation" } }]);
  });
});

describe("qué le falta", () => {
  it("cuenta, categoría y monto de `needs_user_input`, sin repetir; el monto si no lo tiene. Sin fecha no falta nada: vale la de llegada", () => {
    expect(faltaDe(["account", "subcategory"], true)).toEqual(["cuenta", "categoria"]);
    expect(faltaDe(["subcategory", "account", "subcategory"], true)).toEqual(["categoria", "cuenta"]);
    expect(faltaDe(["amount"], false)).toEqual(["monto"]);
    expect(faltaDe(["date"], false)).toEqual(["monto"]);
    expect(faltaDe(null, true)).toEqual([]);
    expect(faltaDe(["algoQueLaWebNoConoce"], true)).toEqual([]);
  });
});

describe("el orden (`groupedDrafts`)", () => {
  it("por la fecha del gasto, el más nuevo arriba; sin fecha, por la llegada; a igual fecha, el que llegó después", () => {
    const f = (id: string, date: string | null, created_at: string | null) => ({ id, date, created_at });
    const lista = ordenar([
      f("viejo", "2026-12-01T12:00:00Z", "2026-12-16T10:00:00Z"),
      f("sinFecha", null, "2026-12-10T12:00:00Z"),
      f("hoyA", "2026-12-15T12:00:00Z", "2026-12-15T13:00:00Z"),
      f("hoyB", "2026-12-15T12:00:00Z", "2026-12-15T14:00:00Z"),
    ]);
    expect(lista.map((x) => x.id)).toEqual(["hoyB", "hoyA", "sinFecha", "viejo"]);
  });
});

describe("«Ya registrado» (`InboxDuplicateCheckTests`)", () => {
  const TZ_MS = -5 * 3_600_000;
  const diaDe = (ms: number) => new Date(ms + TZ_MS).toISOString().slice(0, 10);
  const inicioDe = (dia: string) => Date.parse(`${dia}T00:00:00Z`) - TZ_MS;
  const cuenta = "00000000-0000-4000-8000-0000000000a1";
  const otra = "00000000-0000-4000-8000-0000000000a2";
  const dia = Date.parse("2026-10-15T17:00:00Z");
  const tx = (id: string, amount: number, ms: number, account_ref: string | null = cuenta, currency_code = "USD"): Gemelo => ({
    sync_id: id,
    date: new Date(ms).toISOString(),
    amount,
    currency_code,
    account_ref,
    note: null,
  });
  const borrador = (amount: number, fecha = dia, c: string | null = cuenta, origen: string | null = "voice") => ({ amount, fecha, cuenta: c, divisaCuenta: "USD", origen });

  it("−42,50 tres horas antes, misma cuenta: es el gemelo", () => {
    const r = [tx("t", -42.5, dia - 3 * 3_600_000)];
    expect(gemeloDe(borrador(-42.5), r, diaDe, inicioDe)?.sync_id).toBe("t");
  });

  it("lo que solo se parece en parte no lo es: −42,52, otra cuenta o dos días antes", () => {
    const r = [tx("t", -42.5, dia)];
    expect(gemeloDe(borrador(-42.52), r, diaDe, inicioDe)).toBeNull();
    expect(gemeloDe(borrador(-42.5, dia, otra), r, diaDe, inicioDe)).toBeNull();
    expect(gemeloDe(borrador(-42.5, dia - 2 * 86_400_000), r, diaDe, inicioDe)).toBeNull();
  });

  it("±0,01, un registro sin cuenta vale, otra moneda u otro signo no; con varios, el más cercano", () => {
    expect(gemeloDe(borrador(-42.51), [tx("t", -42.5, dia)], diaDe, inicioDe)?.sync_id).toBe("t");
    expect(gemeloDe(borrador(-42.5), [tx("t", -42.5, dia, null)], diaDe, inicioDe)?.sync_id).toBe("t");
    expect(gemeloDe(borrador(-42.5), [tx("t", -42.5, dia, cuenta, "PEN")], diaDe, inicioDe)).toBeNull();
    expect(gemeloDe(borrador(42.5), [tx("t", 42.49, dia), tx("g", -42.5, dia)], diaDe, inicioDe)?.sync_id).toBe("t");
    const lejos = tx("lejos", -42.5, dia - 20 * 3_600_000);
    const cerca = tx("cerca", -42.5, dia + 3_600_000);
    expect(gemeloDe(borrador(-42.5), [lejos, cerca], diaDe, inicioDe)?.sync_id).toBe("cerca");
  });

  it("sin cuenta o sin importe no se compara; Apple Pay y el correo del banco, tampoco (la web no sabe su fuente)", () => {
    const r = [tx("t", -42.5, dia)];
    expect(gemeloDe({ ...borrador(-42.5), cuenta: null }, r, diaDe, inicioDe)).toBeNull();
    expect(gemeloDe({ ...borrador(-42.5), amount: null }, r, diaDe, inicioDe)).toBeNull();
    expect(gemeloDe(borrador(-42.5, dia, cuenta, "applePay"), r, diaDe, inicioDe)).toBeNull();
    expect(gemeloDe(borrador(-42.5, dia, cuenta, "emailAlert"), r, diaDe, inicioDe)).toBeNull();
  });
});

// ─── /api/bandeja y /api/bandeja/archivados contra el PostgREST falso ───────────────────────────────────────────

const C1 = "00000000-0000-4000-8000-00000000c001";
const S1 = "00000000-0000-4000-8000-00000000d001";
const T1 = "00000000-0000-4000-8000-00000000e001";
const CAT = "00000000-0000-4000-8000-00000000f001";

function sembrar(w: World, u: TestUser) {
  const s = w.supabase;
  s.seed("user_preferences", u, [{ key: "timeZoneIdentifier", value: "America/Lima" }]);
  s.seed("accounts", u, [{ sync_id: C1, name: "BCP Soles", currency_code: "PEN", type: "Cuenta corriente", is_archived: false }]);
  s.seed("categories", u, [{ sync_id: CAT, name: "Comida", sort_order: 0 }]);
  s.seed("subcategories", u, [{ sync_id: S1, name: "Restaurantes", category_ref: CAT, is_visible: true, sort_order: 0 }]);
  s.seed("tags", u, [{ sync_id: T1, name: "Viaje" }]);
  s.seed("tx_items", u, [{ sync_id: "tx1", date: "2026-12-15T15:00:00Z", amount: -42.5, currency_code: "PEN", account_ref: C1, note: "Wong" }]);
  const unido = JSON.stringify({
    version: 1,
    holderSource: { source: "applePay", hasExactTime: true },
    holderBefore: { note: "Wong" },
    holderAfter: { note: "Wong" },
    members: [{ sourceTypeRaw: "emailAlert", evidence: "Correo BCP", rawText: "TEXTO-CRUDO-SECRETO", fields: { note: "Wong", amount: -42.5 } }],
  });
  s.seed("inbox_drafts", u, [
    // De tu IA, de hoy (15-dic en Lima), sin categoría.
    { sync_id: "ia", note: "Cena", amount: -60, date: "2026-12-15T23:00:00Z", created_at: "2026-12-16T01:00:00Z", status_raw: "pending", source_type_raw: "aiConnector", evidence: "Claude", needs_user_input: ["subcategory"], account_ref: C1, cached_account_name: "Vieja", confidence_amount: "0.62" },
    // Estado de cuenta, el día anterior: «Ya registrado» con el registro de las 10:00.
    { sync_id: "estado", note: "Wong", amount: -42.5, date: "2026-12-15T17:00:00Z", created_at: "2026-12-16T02:00:00Z", status_raw: "pending", source_type_raw: "bankStatement", evidence: "WONG SAN ISIDRO\ncuotas:12:0.349:2026-10-10", account_ref: C1, subcategory_ref: S1, tag_refs: [T1], needs_user_input: [] },
    // Unido: Apple Pay que absorbió el correo.
    { sync_id: "unido", note: "Wong", amount: -42.5, date: "2026-12-14T17:00:00Z", created_at: "2026-12-14T17:00:00Z", status_raw: "pending", source_type_raw: "applePay", join_record_raw: unido, needs_user_input: ["account"] },
    // De un grupo, sin monto ni fecha.
    { sync_id: "grupo", note: "Taxi", amount: null, date: null, created_at: "2026-12-10T12:00:00Z", status_raw: "pending", source_type_raw: "groupExpense", origin_actor_name: "Lucía", origin_group_name: "Viaje a Cusco", origin_reason_key: "groups.bridge.draftReasonRemoteCreate", needs_user_input: ["account", "amount"] },
    // Archivados.
    { sync_id: "guardado", note: "Café", amount: -9, date: "2026-12-12T12:00:00Z", created_at: "2026-12-12T12:00:00Z", status_raw: "approved", source_type_raw: "voice", cached_account_name: "BCP Soles" },
    { sync_id: "sinCuenta", note: "Raro", amount: -9, date: "2026-12-12T12:00:00Z", created_at: "2026-12-12T12:00:00Z", status_raw: "approved", source_type_raw: "voice", cached_account_name: null },
    { sync_id: "liquidacion", note: "Pago a Lucía", amount: -50, date: "2026-12-11T12:00:00Z", created_at: "2026-12-11T12:00:00Z", status_raw: "rejected", source_type_raw: "groupSettlement", cached_account_name: null },
  ]);
}

async function preparar(opts: { conWeb5?: boolean } = {}) {
  const w = await world();
  const u = w.supabase.addUser({ email: "ana@yala.test" });
  sembrar(w, u);
  if (opts.conWeb5 === false) {
    w.supabase.deniedColumns.set("inbox_drafts", new Set(COLUMNAS_WEB5.split(",")));
  } else {
    w.supabase.readerTables.add("inbox_draft_joins");
  }
  await w.socialLogin(u);
  w.clock.now = Date.UTC(2026, 11, 16, 15) / 1000;
  return w;
}

const pedir = async <T>(w: World, ruta: string) => {
  const res = await w.browser.request(ruta);
  expect(res.status).toBe(200);
  return (await res.json()) as T;
};

describe("/api/bandeja", () => {
  it("cada pendiente dice de dónde viene, su día, qué le falta, sus etiquetas y si está unido o ya registrado", async () => {
    const w = await preparar();
    const b = await pedir<Bandeja & { enviados: unknown[] }>(w, "/api/bandeja");
    const porId = new Map(b.pendientes.map((p) => [p.sync_id, p]));
    // Por la fecha del gasto en Lima, no por la llegada.
    expect(b.pendientes.map((p) => [p.sync_id, p.dia])).toEqual([
      ["ia", "2026-12-15"],
      ["estado", "2026-12-15"],
      ["unido", "2026-12-14"],
      ["grupo", "2026-12-10"],
    ]);
    const ia = porId.get("ia")!;
    expect(ia.origen).toEqual({ tipo: "ia", nombre: "Claude" });
    expect(ia.falta).toEqual(["categoria"]);
    expect(ia.cuenta).toBe("BCP Soles"); // por id, no el nombre que guardó el iPhone
    expect(ia.confianza.monto).toBe(0.62);

    const estado = porId.get("estado")!;
    expect(estado.origen).toEqual({ tipo: "bankStatement" });
    expect(estado.categoria).toBe("Restaurantes");
    expect(estado.evidence).toBe("WONG SAN ISIDRO"); // sin la línea en que la app guarda las cuotas
    expect(estado.etiquetas).toEqual(["Viaje"]);
    expect(estado.yaRegistrado).toEqual({ dia: "2026-12-15", nota: "Wong", importe: -42.5, divisa: "PEN" });

    const unido = porId.get("unido")!;
    expect(unido.unidoCon).toEqual([{ origen: { tipo: "applePay" } }, { origen: { tipo: "emailAlert" } }]);
    expect(unido.falta).toEqual(["cuenta"]);
    // Apple Pay sin cuenta: no se compara.
    expect(unido.yaRegistrado).toBeNull();

    const grupo = porId.get("grupo")!;
    expect(grupo.esDeGrupo).toBe(true);
    expect(grupo.falta).toEqual(["cuenta", "monto"]);
    expect(grupo.grupo).toEqual({ nombre: "Viaje a Cusco", quien: "Lucía", motivo: "groups.bridge.draftReasonRemoteCreate" });
    expect(grupo.dia).toBe("2026-12-10"); // por la llegada, sin fecha
  });

  it("nunca pide el texto crudo: ni su columna ni el registro de unión entero", async () => {
    const w = await preparar();
    const res = await w.browser.request("/api/bandeja");
    expect(await res.text()).not.toContain("TEXTO-CRUDO-SECRETO");
    const selects = w.supabase.calls.filter((c) => c.path.startsWith("/rest/v1/inbox_draft")).map((c) => new URLSearchParams(c.search).get("select") ?? "");
    expect(selects.length).toBeGreaterThan(0);
    for (const s of selects) {
      expect(s).not.toContain(CRUDO);
      expect(s).not.toContain("join_record_raw");
    }
  });

  it("sin el permiso de `web5_01`, la Bandeja carga con las columnas de siempre", async () => {
    const w = await preparar({ conWeb5: false });
    const b = await pedir<Bandeja>(w, "/api/bandeja");
    expect(b.pendientes.map((p) => p.sync_id)).toEqual(["ia", "estado", "unido", "grupo"]);
    const ia = b.pendientes[0]!;
    expect(ia.origen).toEqual({ tipo: "ia", nombre: "Claude" });
    expect(ia.cuenta).toBe("Vieja"); // el nombre que guardó el iPhone
    expect(b.pendientes.every((p) => p.unidoCon === null && p.yaRegistrado === null && p.etiquetas.length === 0)).toBe(true);
    // Solo cinco lecturas de borradores: la que no dejó, la de siempre, la que cuenta los archivados, la del gasto de cada pendiente de grupo (`web9_06`) y la de las marcas de Yala IA (YAL-937). Nada de la vista de unidos.
    const lecturas = w.supabase.calls.filter((c) => c.path === "/rest/v1/inbox_drafts").length;
    expect(lecturas).toBe(5);
    expect(w.supabase.calls.some((c) => c.path === "/rest/v1/inbox_draft_joins")).toBe(false);
  });

  it("con las columnas pero sin la vista de unidos, el resto sale igual", async () => {
    const w = await preparar();
    w.supabase.readerTables.delete("inbox_draft_joins");
    const b = await pedir<Bandeja>(w, "/api/bandeja");
    expect(b.pendientes.find((p) => p.sync_id === "unido")?.unidoCon).toBeNull();
    expect(b.pendientes.find((p) => p.sync_id === "estado")?.etiquetas).toEqual(["Viaje"]);
  });
});

describe("/api/bandeja/archivados (`isShownInArchive`)", () => {
  it("lo guardado o descartado con cuenta, más las liquidaciones de grupo; nada pendiente", async () => {
    const w = await preparar();
    const a = await pedir<Archivados>(w, "/api/bandeja/archivados");
    expect(a.archivados.map((x: Borrador) => [x.sync_id, x.estado])).toEqual([
      ["guardado", "guardado"],
      ["liquidacion", "descartado"],
    ]);
    expect(a.archivados.every((x) => x.falta.length === 0)).toBe(true);
    expect(a.hayMas).toBe(false);
  });

  it("sin el permiso de `web5_01`, también carga", async () => {
    const w = await preparar({ conWeb5: false });
    const a = await pedir<Archivados>(w, "/api/bandeja/archivados");
    expect(a.parcial).toBe(true);
    expect(a.archivados.map((x) => x.sync_id)).toEqual(["guardado", "liquidacion"]);
  });
});

// ─── Pulido 2 de la auditoría del 17-dic-2026 ──────────────────────────────────────────────────────────────────

describe("la moneda, la cuenta y el ícono, como `InboxDraft.swift`", () => {
  const USD = "00000000-0000-4000-8000-00000000c002";
  const borrador = (sync_id: string, extra: Record<string, unknown>) => ({
    sync_id, note: "Amazon", amount: -12.5, date: "2026-12-15T15:00:00Z", created_at: "2026-12-15T15:00:00Z", status_raw: "pending", source_type_raw: "applePay", needs_user_input: [], ...extra,
  });

  async function conCuentas(conWeb5 = true) {
    const w = await world();
    const u = w.supabase.addUser({ email: "ana@yala.test" });
    const s = w.supabase;
    s.seed("user_preferences", u, [{ key: "timeZoneIdentifier", value: "America/Lima" }, { key: "defaultCurrencyCode", value: "PEN" }]);
    s.seed("accounts", u, [
      { sync_id: C1, name: "BCP Soles", currency_code: "PEN", is_archived: false },
      { sync_id: USD, name: "BCP Dólares", currency_code: "USD", is_archived: false },
    ]);
    s.seed("categories", u, [{ sync_id: CAT, name: "Comida", icon_name: "fork.knife", color_hex: "#F59E0B" }]);
    s.seed("subcategories", u, [
      { sync_id: S1, name: "Supermercado", category_ref: CAT, icon_name: "cart.fill", color_hex: "#123456" },
      { sync_id: T1, name: "Sin ícono", category_ref: CAT, icon_name: null },
    ]);
    s.seed("inbox_drafts", u, [
      borrador("enDolares", { account_ref: USD, subcategory_ref: S1 }),
      borrador("cuentaManda", { account_ref: USD, cached_currency_code: "PEN", cached_account_name: "Vieja" }),
      borrador("avisoEnEuros", { source_type_raw: "automation", evidence: "BCP", cached_currency_code: "EUR" }),
      borrador("sinNada", { source_type_raw: "voice", subcategory_ref: T1 }),
      borrador("deGrupo", { source_type_raw: "groupExpense" }),
      borrador("archivado", { status_raw: "approved", account_ref: USD, subcategory_ref: S1, cached_account_name: "Mi Visa", cached_subcategory_name: "Mercado", cached_currency_code: "EUR", cached_subcategory_icon: "bag.fill", cached_category_color_hex: "#FF0080" }),
      borrador("archivadoAMedias", { status_raw: "approved", account_ref: USD, subcategory_ref: S1, cached_account_name: "Mi Visa" }),
    ]);
    if (conWeb5) s.readerTables.add("inbox_draft_joins");
    else s.deniedColumns.set("inbox_drafts", new Set(COLUMNAS_WEB5.split(",")));
    await w.socialLogin(u);
    w.clock.now = Date.UTC(2026, 11, 16, 15) / 1000;
    return w;
  }
  const porId = (xs: Borrador[]) => new Map(xs.map((x) => [x.sync_id, x]));

  it("Apple Pay en una cuenta en dólares sale en dólares, con su cuenta y el ícono de su subcategoría", async () => {
    const w = await conCuentas();
    const p = porId((await pedir<Bandeja>(w, "/api/bandeja")).pendientes);
    // El color es el de la categoría (`displayCategoryColorHex`), no el de la subcategoría.
    expect(p.get("enDolares")).toMatchObject({ divisa: "USD", cuenta: "BCP Dólares", categoria: "Supermercado", icono: "cart.fill", color: "#F59E0B" });
    expect(p.get("cuentaManda")).toMatchObject({ divisa: "USD", cuenta: "BCP Dólares" });
  });

  it("sin cuenta: la guardada; sin ninguna, la principal; uno de grupo, sin símbolo", async () => {
    const w = await conCuentas();
    const p = porId((await pedir<Bandeja>(w, "/api/bandeja")).pendientes);
    expect(p.get("avisoEnEuros")!.divisa).toBe("EUR");
    expect(p.get("sinNada")).toMatchObject({ divisa: "PEN", icono: "fork.knife" });
    expect(p.get("deGrupo")!.divisa).toBeNull();
  });

  it("un archivado enseña lo que guardó, y lo que le falte sale de su cuenta y su subcategoría", async () => {
    const w = await conCuentas();
    const a = porId((await pedir<Archivados>(w, "/api/bandeja/archivados")).archivados);
    expect(a.get("archivado")).toMatchObject({ divisa: "EUR", cuenta: "Mi Visa", categoria: "Mercado", icono: "bag.fill", color: "#FF0080" });
    expect(a.get("archivadoAMedias")).toMatchObject({ divisa: "USD", cuenta: "Mi Visa", categoria: "Supermercado", icono: "cart.fill" });
  });

  it("si la nube no deja saber la cuenta, no se inventa la moneda", async () => {
    const sinPermiso = porId((await pedir<Bandeja>(await conCuentas(false), "/api/bandeja")).pendientes);
    expect(sinPermiso.get("enDolares")!.divisa).toBeNull();
    expect(sinPermiso.get("avisoEnEuros")!.divisa).toBe("EUR");
    const w = await conCuentas();
    w.supabase.readerTables.delete("accounts");
    const sinCuentas = porId((await pedir<Bandeja>(w, "/api/bandeja")).pendientes);
    expect(sinCuentas.get("enDolares")!.divisa).toBeNull();
  });
});

describe("la fecha en el detalle", () => {
  let BandejaDetalle: (p: Record<string, unknown>) => ReactNode;
  // La pantalla se carga por su dirección, como `Shell.tsx` en `arreglos.test.ts`. Compilarla en frío con todo lo que importa
  // pasa de 5 s en el CI, así que va fuera del reloj de la prueba.
  beforeAll(async () => {
    (globalThis as { React?: unknown }).React = await import("react");
    const url = new URL("../src/client/app/BandejaDetalle.tsx", import.meta.url).href;
    ({ BandejaDetalle } = (await import(/* @vite-ignore */ url)) as { BandejaDetalle: typeof BandejaDetalle });
  }, 60_000);

  it("sin fecha no se enseña la de llegada como «Fecha»; con fecha, sí", () => {
    const base = { sync_id: "x", note: "Taxi", amount: -9, dia: "2026-12-10", falta: [], origen: { tipo: "voice" }, etiquetas: [], confianza: {}, grupo: null, estado: null, unidoCon: null, yaRegistrado: null, cuenta: null, categoria: null, divisa: "USD", icono: null, color: null, evidence: null };
    const pintar = (b: object) => renderToStaticMarkup(createElement(BandejaDetalle, { b: { ...base, ...b }, cats: null }));
    const etiqueta = (html: string) => [...html.matchAll(/<dt>([^<]*)<\/dt>/g)].map((m) => m[1]);
    const con = pintar({ date: "2026-12-10T12:00:00Z" });
    const sin = pintar({ date: null });
    expect(etiqueta(con)).toHaveLength(etiqueta(sin).length + 1);
    const fechas = Object.values(TEXTOS).map((x) => x.fecha);
    expect(etiqueta(con).some((e) => fechas.includes(e!))).toBe(true);
    expect(etiqueta(sin).some((e) => fechas.includes(e!))).toBe(false);
    expect(con).toContain("$");
  });
});

describe("el permiso de «Unido con…» (`web5_01`)", () => {
  const FUNCION = "public.yala_web_fuentes_unidas(text)";
  const sql = leer("webapp/supabase/web5_01_bandeja_columnas.sql");
  const sinComentarios = (s: string) => s.replace(/--.*$/gm, "");

  it("da el EXECUTE al rol de la web, y a nadie más", () => {
    const codigo = sinComentarios(sql);
    expect([...codigo.matchAll(/grant execute on function ([^;]+);/g)].map((m) => m[1])).toEqual([`${FUNCION} to yala_mcp_reader`]);
    expect(codigo).toContain(`revoke execute on function ${FUNCION} from public, anon, authenticated;`);
    expect(codigo.indexOf("revoke execute on function")).toBeLessThan(codigo.indexOf("grant execute on function"));
  });

  it("si el rol no puede ejecutarla, o si anon o authenticated pueden, aborta antes del commit", () => {
    const final = sinComentarios(sql).slice(sinComentarios(sql).lastIndexOf("do $$"));
    expect(final).toMatch(new RegExp(`if not has_function_privilege\\('yala_mcp_reader', '${FUNCION.replace(/[.()]/g, "\\$&")}', 'EXECUTE'\\) then\\s+raise exception`));
    for (const rol of ["anon", "authenticated"]) expect(final).toContain(`has_function_privilege('${rol}', '${FUNCION}', 'EXECUTE')`);
    expect(final.trimEnd().endsWith("commit;")).toBe(true);
  });

  it("la marcha atrás quita el permiso antes que la función, y aguanta que no exista", () => {
    const atras = sinComentarios(leer("webapp/supabase/web5_01_rollback.sql"));
    const revoke = atras.indexOf(`revoke execute on function ${FUNCION} from yala_mcp_reader;`);
    expect(revoke).toBeGreaterThan(atras.indexOf(`if to_regprocedure('${FUNCION}') is not null`));
    expect(atras.indexOf(`drop function if exists ${FUNCION};`)).toBeGreaterThan(revoke);
  });
});

describe("el texto crudo no aparece en lo de este lote", () => {
  it("ni en el SQL ni en el código", () => {
    for (const ruta of [
      "webapp/supabase/web5_01_bandeja_columnas.sql",
      "webapp/supabase/web5_01_rollback.sql",
      "webapp/src/worker/lecturas/bandeja.ts",
      "webapp/src/client/app/Bandeja.tsx",
      "webapp/src/client/app/BandejaDetalle.tsx",
      "webapp/src/client/app/bandejaMotor.ts",
      "webapp/src/client/i18n/areas/bandeja.ts",
    ]) {
      expect(leer(ruta), ruta).not.toContain(CRUDO);
      expect(leer(ruta), ruta).not.toMatch(/rawText/);
    }
    // La columna del registro de unión no se concede: solo la vista.
    expect(leer("webapp/supabase/web5_01_bandeja_columnas.sql")).not.toMatch(/grant select \([^)]*join_record_raw/);
  });
});

describe("la pantalla de la Bandeja (`bandejaMotor.ts`)", () => {
  const HOY = "2027-01-15";
  const sub = (id: string, nombre: string, oculta = false) => ({ id, nombre, oculta, icono: null, color: null });
  const cats: Categoria[] = [
    { id: "c1", nombre: "Transporte", es_ingreso: false, oculta: false, icono: null, color: null, subcategorias: [sub("TAXI", "Taxi"), sub("bus", "Bus"), sub("vieja", "Vieja", true)] },
    { id: "c2", nombre: "Ingresos", es_ingreso: true, oculta: false, icono: null, color: null, subcategorias: [sub("sueldo", "Sueldo")] },
  ];
  const cuentas = [
    { id: "BCP", nombre: "BCP", archivada: false },
    { id: "cerrada", nombre: "Cerrada", archivada: true },
  ] as unknown as Cuenta[];
  const b = (o: Partial<Borrador> = {}): Borrador =>
    ({ sync_id: "x", note: "Uber", amount: "-18.5", date: "2027-01-14T17:00:00Z", dia: "2027-01-14", account_ref: "BCP", subcategory_ref: "TAXI", falta: [], esDeGrupo: false, estado: null, yaRegistrado: null, ...o }) as unknown as Borrador;
  const ids = (lista: Borrador[], ed = {}) => completos(lista, ed, cats, cuentas, HOY).map((x) => x.b.sync_id);

  it("«Guardar los listos» toma el que tiene todo, con el signo en el tipo", () => {
    expect(completos([b()], {}, cats, cuentas, HOY)[0]!.datos).toEqual({ tipo: "gasto", importe: 18.5, cuenta: "bcp", subcategoria: "taxi", fecha: "2027-01-14" });
    expect(completos([b({ amount: 5200, subcategory_ref: "sueldo" })], {}, cats, cuentas, HOY)[0]!.datos).toMatchObject({ tipo: "ingreso", importe: 5200 });
  });

  it("y deja fuera el incompleto, el de grupo, el ya registrado, el archivado y el que el servidor rechazaría", () => {
    const fuera: Partial<Borrador>[] = [
      { falta: ["categoria"], subcategory_ref: null },
      { amount: null, falta: ["monto"] },
      { esDeGrupo: true },
      { yaRegistrado: { dia: "2027-01-14", nota: "Uber", importe: -18.5, divisa: "PEN" } as unknown as Borrador["yaRegistrado"] },
      { estado: "guardado" },
      { account_ref: "cerrada" },
      { account_ref: "borrada" },
      { subcategory_ref: "sueldo" },
      { dia: "2027-01-16", date: "2027-01-16T17:00:00Z" },
    ];
    for (const o of fuera) expect(ids([b(o)]), JSON.stringify(o)).toEqual([]);
    expect(completos([b()], {}, null, cuentas, HOY)).toEqual([]);
    expect(completos([b()], {}, cats, null, HOY)).toEqual([]);
  });

  it("cuenta lo corregido en pantalla, para completar y para dejar incompleto", () => {
    const sin = b({ falta: ["categoria"], subcategory_ref: null });
    expect(faltaAhora(sin, { sub: "taxi" }, cats, HOY)).toEqual([]);
    expect(ids([sin], { x: { sub: "taxi" } })).toEqual(["x"]);
    // De Gasto a Ingreso, la categoría deja de valer.
    expect(faltaAhora(b(), { tipo: "ingreso", sub: "" }, cats, HOY)).toEqual(["categoria"]);
    expect(faltaAhora(b(), { importe: "" }, cats, HOY)).toEqual(["monto"]);
    expect(ids([b()], { x: { importe: "" } })).toEqual([]);
    expect(aprobacionDe(b(), { nota: " Taxi al aeropuerto " }, cats, HOY)).toMatchObject({ nota: "Taxi al aeropuerto" });
  });

  it("propone las que ya se usaron con ese nombre: la más usada primero, del mismo lado y visibles", () => {
    const f = (nota: string, subcategoria_id: string | null, fecha = "2027-01-01", tipo = "gasto") => ({ nota, subcategoria_id, fecha, tipo }) as unknown as Parameters<typeof proponer>[0][number];
    expect(busquedasPara("Uber *TRIP 8842")).toEqual(["Uber *TRIP 8842", "Uber"]);
    expect(busquedasPara("Uber")).toEqual(["Uber"]);
    expect(busquedasPara("La Mar")).toEqual(["La Mar"]);
    expect(busquedasPara(null)).toEqual([]);
    const filas = [f("Uber", "bus"), f("Uber al centro", "taxi"), f("UBER", "taxi"), f("Uber", "vieja"), f("Uber", "sueldo", "2027-01-01", "ingreso"), f("Exuberante", "bus"), f("Exuberante", "bus"), f("Uber", null)];
    expect(proponer(filas, "uber", "gasto", cats)).toEqual([{ id: "taxi", nombre: "Taxi" }, { id: "bus", nombre: "Bus" }]);
    expect(proponer(filas, "uber", "ingreso", cats)).toEqual([{ id: "sueldo", nombre: "Sueldo" }]);
    expect(proponer([f("Exuberante", "bus")], "uber", "gasto", cats)).toEqual([]);
  });

  it("los botones y avisos que tiene la app dicen lo mismo que la app", () => {
    const de = (lproj: string, clave: string) => new RegExp(`^"${clave.replace(/\./g, "\\.")}" = "(.*)";$`, "m").exec(leer(`Yala/Resources/${lproj}.lproj/Localizable.strings`))?.[1];
    const LPROJ: Record<string, string> = { "es-419": "es", pt: "pt-BR" };
    for (const [idioma, x] of Object.entries(TEXTOS)) {
      const l = LPROJ[idioma] ?? idioma;
      expect([x.aprobar, x.guardarCambios, x.aprobado, x.completosNota], idioma).toEqual(["approve", "saveLater", "approveSuccess", "saveReady.confirmMessage"].map((k) => de(l, `inbox.${k}`)));
      for (const n of [2, 7]) for (const f of [x.completosPregunta, x.guardados]) expect(f(n), idioma).toContain(String(n));
      expect(x.quedan(200, true), idioma).toContain("200+");
      expect(x.guardadosAlgunos(3, 5), idioma).toMatch(/3.*5|5.*3/);
    }
  });
});
