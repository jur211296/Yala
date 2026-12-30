/**
 * La lógica de la Bandeja sin pantalla (rediseño del 28-dic-2026, pieza 6): lo que un borrador lleva y lo que la persona
 * corrigió, qué le falta con eso, cuáles están completos y qué categorías se le proponen al que llega sin ninguna.
 *
 * «Completo» es lo del iPhone (`InboxSaveReadyLogic.ready`): monto, cuenta y categoría, y que no sea de un grupo. Sin fecha
 * vale la de llegada (`effectiveDate`). Quedan fuera los que ya parecen registrados, como en el guardado en bloque del iPhone.
 */
import type { Borrador, Falta } from "../../worker/lecturas/bandeja";
import type { FechaDePago } from "../../worker/lecturas/pagos";
import type { AprobacionBorrador, CambiosBorrador, Categoria, Cuenta, TransferenciaDeBorrador } from "./api";
import { normalizar, type FilaParaSugerir } from "./apuntar/sugerencias";
import { canonico } from "./conciliadorMotor";
import { importeDeLaCuenta } from "./importe";

/** Lo que se ve en el formulario de un borrador. El importe, como se escribe y en positivo. */
export interface Valores {
  tipo: "gasto" | "ingreso" | "transferencia";
  importe: string;
  cuenta: string;
  sub: string;
  fecha: string;
  nota: string;
  /** Solo en una transferencia: la otra cuenta. */
  enfrente: string;
  etiquetas: readonly string[];
  /** La puesta a mano; `null`: la de su categoría. */
  necesidad: string | null;
  /** Las elegidas aquí; `null`: de una vez. Sin definir, las que trajo. */
  cuotas?: CuotasElegidas | null;
}
export interface CuotasElegidas {
  cuotas: number;
  /** En fracción: 45,5 % es 0,455. */
  tea: number;
  gracia: number;
}
/** Lo corregido y aún sin guardar: solo los campos tocados. */
export type Edicion = Partial<Valores>;

export function importeDe(raw: number | string | null): number | null {
  const n = typeof raw === "string" ? Number(raw) : raw;
  return n == null || !Number.isFinite(n) ? null : n;
}

/**
 * Se puede completar desde la web: pendiente y no de un grupo (esos se completan desde el grupo, en el iPhone). El que sale
 * de un pago planificado o está unido, solo si la nube ya sabe cerrarlo entero (`web9_01`): si no, se enseña para leer.
 */
export function editableEnLaWeb(b: Borrador): boolean {
  return !b.estado && !b.esDeGrupo && (!b.enlazado || b.sePuede);
}

/** ¿Este pendiente se aprueba apuntándolo en su grupo? Sin saber de qué pago sale o de qué día es, se sigue completando en el iPhone. */
export const seApuntaEnSuGrupo = (b: Pick<Borrador, "estado" | "completar" | "origen" | "pago" | "date" | "dia">): boolean =>
  !b.estado && !b.completar && b.origen.tipo === "groupScheduledExpense" && b.pago !== null && b.date !== null && b.dia !== null;

/** Lo que trae el borrador. Sin fecha propia, la de llegada: la que usa el iPhone al aprobar (`effectiveDate`). */
export function valoresDe(b: Borrador, hoy: string): Valores {
  const n = importeDe(b.amount);
  return {
    tipo: n != null && n > 0 ? "ingreso" : "gasto",
    importe: n == null ? "" : Math.abs(n).toFixed(2),
    cuenta: b.account_ref?.toLowerCase() ?? "",
    sub: b.subcategory_ref?.toLowerCase() ?? "",
    fecha: b.dia ?? hoy,
    nota: b.note?.trim() ?? "",
    enfrente: "",
    etiquetas: (b.tag_refs ?? []).map((x) => x.toLowerCase()),
    necesidad: null,
  };
}

/** El lado del borrador en una transferencia: un cargo sale de su cuenta y un abono entra en ella. */
export const saleDeSuCuenta = (b: Borrador): boolean => (importeDe(b.amount) ?? -1) < 0;

const mismas = (a: readonly string[], b: readonly string[]) => a.length === b.length && a.every((x) => b.includes(x));
/** Las etiquetas elegidas aquí, si cambiaron. */
export const etiquetasCambiadas = (v: Valores, ini: Valores): boolean => !mismas(v.etiquetas, ini.etiquetas);

/** Las categorías que valen para ese lado. */
export function gruposDe(cats: readonly Categoria[] | null, tipo: Valores["tipo"]): Categoria[] {
  if (tipo === "transferencia") return [];
  return (cats ?? []).filter((c) => !c.oculta && c.es_ingreso === (tipo === "ingreso"));
}

/** Una categoría del otro lado no vale: al cambiar Gasto/Ingreso se vacía. */
export function subValida(v: Valores, cats: readonly Categoria[] | null): boolean {
  return !!v.sub && gruposDe(cats, v.tipo).some((c) => c.subcategorias.some((s) => s.id.toLowerCase() === v.sub));
}

/** Lo que se manda para guardarlo, o `null` si le falta algo. El día lo valida el Worker con la zona de la persona. */
export function aprobacionDe(b: Borrador, ed: Edicion | undefined, cats: readonly Categoria[] | null, hoy: string): AprobacionBorrador | null {
  const ini = valoresDe(b, hoy);
  const v = { ...ini, ...ed };
  const importe = importeDeLaCuenta(v.importe);
  if (v.tipo === "transferencia" || importe == null || !v.cuenta || !subValida(v, cats)) return null;
  const nota = v.nota.trim();
  return {
    tipo: v.tipo,
    importe,
    cuenta: v.cuenta,
    subcategoria: v.sub,
    // Con el campo vacío, la de llegada.
    fecha: v.fecha || ini.fecha,
    ...(nota !== ini.nota ? { nota } : {}),
    ...(etiquetasCambiadas(v, ini) ? { etiquetas: [...v.etiquetas] } : {}),
    ...(v.tipo === "gasto" && v.necesidad ? { necesidad: v.necesidad } : {}),
    ...(v.tipo === "gasto" && v.cuotas !== undefined ? { cuotas: v.cuotas } : {}),
  };
}

/** Lo que se manda para guardarlo como transferencia, o `null` si le falta algo. */
export function transferenciaDe(b: Borrador, ed: Edicion | undefined, hoy: string): TransferenciaDeBorrador | null {
  const ini = valoresDe(b, hoy);
  const v = { ...ini, ...ed };
  const importe = importeDeLaCuenta(v.importe);
  if (v.tipo !== "transferencia" || importe == null || !v.cuenta || !v.enfrente || v.cuenta === v.enfrente) return null;
  const [cuenta, cuenta_destino] = saleDeSuCuenta(b) ? [v.cuenta, v.enfrente] : [v.enfrente, v.cuenta];
  const nota = v.nota.trim();
  return { importe, cuenta, cuenta_destino, fecha: v.fecha || ini.fecha, ...(nota !== ini.nota ? { nota } : {}), ...(etiquetasCambiadas(v, ini) ? { etiquetas: [...v.etiquetas] } : {}) };
}

/** Lo corregido que se guarda en el borrador («Dejar para después» y antes de descartar): solo lo que cambió. */
export function cambiosDe(b: Borrador, ed: Edicion | undefined, hoy: string): CambiosBorrador {
  const ini = valoresDe(b, hoy);
  const v = { ...ini, ...ed };
  const valor = importeDeLaCuenta(v.importe);
  const pasa = v.tipo === "transferencia";
  const cambios: CambiosBorrador = {};
  // «Transferencia» no se deja a medias, como en la app: solo se corrige lo demás. Las cuotas se eligen al guardar.
  if (v.tipo !== ini.tipo && v.tipo !== "transferencia") cambios.tipo = v.tipo;
  if (valor != null && v.importe !== ini.importe) cambios.importe = valor;
  if (v.cuenta !== ini.cuenta) cambios.cuenta = v.cuenta || null;
  if (v.sub !== ini.sub && !pasa) cambios.subcategoria = v.sub || null;
  if (v.fecha && v.fecha !== ini.fecha) cambios.fecha = v.fecha;
  if (v.nota.trim() !== ini.nota) cambios.nota = v.nota.trim();
  if (etiquetasCambiadas(v, ini)) cambios.etiquetas = [...v.etiquetas];
  return cambios;
}
export const hayCambios = (c: CambiosBorrador): boolean => Object.keys(c).length > 0;

/** De dónde puede salir un gasto que se lleva a un grupo (`AccesoCompartidoLogic`): lo que no vino ya de un grupo ni de un pago. */
const PARA_COMPARTIR = new Set(["voice", "receiptPhoto", "screenshotList", "screenshotSingle", "emailAlert", "applePay", "automation", "siri", "manual", "aiConnector"]);
export const sePuedeCompartir = (b: Borrador, tipo: Valores["tipo"]): boolean => tipo === "gasto" && !b.estado && !b.esDeGrupo && !b.pago && PARA_COMPARTIR.has(b.source_type_raw ?? "");

/** Qué le falta contando lo corregido. */
export function faltaAhora(b: Borrador, ed: Edicion | undefined, cats: readonly Categoria[] | null, hoy: string): Falta[] {
  if (!ed) return b.falta;
  const v = { ...valoresDe(b, hoy), ...ed };
  const pasa = v.tipo === "transferencia";
  const tiene: Record<Falta, boolean> = { cuenta: !!v.cuenta && (!pasa || !!v.enfrente), categoria: pasa || subValida(v, cats), monto: importeDeLaCuenta(v.importe) != null };
  // También lo que la persona vació: cambiar de Gasto a Ingreso deja sin categoría.
  const quitado: Falta[] = [];
  if (ed.cuenta === "" || (pasa && !tiene.cuenta)) quitado.push("cuenta");
  if (ed.sub !== undefined && !tiene.categoria) quitado.push("categoria");
  if (ed.importe !== undefined && !tiene.monto) quitado.push("monto");
  return [...b.falta.filter((f) => !tiene[f]), ...quitado.filter((f) => !b.falta.includes(f))];
}

export interface Completo {
  b: Borrador;
  datos: AprobacionBorrador;
}

/**
 * Los que «Guardar los N listos» guarda. Fuera quedan los de un grupo, los que ya parecen registrados, los de fecha futura y
 * los de una cuenta que ya no está o se archivó.
 */
export function completos(
  lista: readonly Borrador[],
  ediciones: Readonly<Record<string, Edicion>>,
  cats: readonly Categoria[] | null,
  cuentas: readonly Cuenta[] | null,
  hoy: string,
): Completo[] {
  if (!cats || !cuentas) return [];
  const vivas = new Set(cuentas.filter((c) => !c.archivada).map((c) => c.id.toLowerCase()));
  const out: Completo[] = [];
  for (const b of lista) {
    const ed = ediciones[b.sync_id];
    if (!editableEnLaWeb(b) || b.yaRegistrado || faltaAhora(b, ed, cats, hoy).length) continue;
    const datos = aprobacionDe(b, ed, cats, hoy);
    if (datos && vivas.has(datos.cuenta) && datos.fecha <= hoy) out.push({ b, datos });
  }
  return out;
}

/** Los que tienen todo y no se guardan porque su cuenta está archivada: la app lo explica (`inbox.errorArchivedAccount`). */
export function enCuentaArchivada(lista: readonly Borrador[], ediciones: Readonly<Record<string, Edicion>>, cats: readonly Categoria[] | null, cuentas: readonly Cuenta[] | null, hoy: string): Borrador[] {
  if (!cats || !cuentas) return [];
  const archivadas = new Set(cuentas.filter((c) => c.archivada).map((c) => c.id.toLowerCase()));
  return lista.filter((b) => {
    const ed = ediciones[b.sync_id];
    const datos = editableEnLaWeb(b) && !faltaAhora(b, ed, cats, hoy).length ? aprobacionDe(b, ed, cats, hoy) : null;
    return !!datos && archivadas.has(datos.cuenta);
  });
}

/** Lo guardado, sumado por moneda y sin signo, para «S/ 350.00 en total»: cada moneda aparte, sin convertir. */
export function totalGuardado(guardados: readonly Completo[], cuentas: readonly Cuenta[] | null): { divisa: string; importe: number }[] {
  const porDivisa = new Map<string, number>();
  for (const { b, datos } of guardados) {
    const divisa = cuentas?.find((c) => c.id.toLowerCase() === datos.cuenta)?.divisa ?? b.divisa;
    if (divisa) porDivisa.set(divisa, (porDivisa.get(divisa) ?? 0) + datos.importe);
  }
  return [...porDivisa].map(([divisa, importe]) => ({ divisa, importe: Math.round(importe * 100) / 100 }));
}

// ─── Por vencer ────────────────────────────────────────────────────────────────────────────────────────────────

/** Con cuántos días de antes avisa la app de un pago, si no se cambia (`ScheduledPayment.notifyDaysBefore`). */
export const DIAS_POR_VENCER = 3;

/**
 * Los pagos planificados que ya vencieron, vencen hoy o en los próximos tres días. Fuera, los que ya esperan en la Bandeja con
 * su pendiente: saldrían dos veces.
 */
export function porVencer(fechas: readonly FechaDePago[], pendientes: readonly Borrador[]): FechaDePago[] {
  const enLaLista = new Set(pendientes.map((b) => b.pago?.id.toLowerCase()));
  return fechas
    .filter((f) => f.activo && f.movimiento === "gasto" && !enLaLista.has(f.id.toLowerCase()))
    .filter((f) => f.estado === "vencido" || f.estado === "hoy" || (f.estado === "proximo" && f.en_dias <= DIAS_POR_VENCER))
    .sort((a, b) => a.en_dias - b.en_dias);
}

// ─── Por días ──────────────────────────────────────────────────────────────────────────────────────────────────

/** El más reciente primero, por el día de cada uno, y dentro del día en el orden en que llegaron (`InboxViewModel`). */
export function porDias(lista: readonly Borrador[]): Borrador[] {
  return [...lista].sort((a, b) => (a.dia === b.dia ? 0 : (a.dia ?? "") < (b.dia ?? "") ? 1 : -1));
}

// ─── Varios a la vez ───────────────────────────────────────────────────────────────────────────────────────────

/** El lado del borrador, con lo corregido. */
export const ladoDe = (b: Borrador, ed: Edicion | undefined, hoy: string): Valores["tipo"] => ed?.tipo ?? valoresDe(b, hoy).tipo;

/** Las categorías que se ofrecen a varios: las de gasto, salvo que todos sean ingresos (`InboxBulkActionsSheet`). */
export function ladoDeVarios(elegidos: readonly Borrador[], ediciones: Readonly<Record<string, Edicion>>, hoy: string): "gasto" | "ingreso" {
  return elegidos.length > 0 && elegidos.every((b) => ladoDe(b, ediciones[b.sync_id], hoy) === "ingreso") ? "ingreso" : "gasto";
}

// ─── La categoría que se propone ───────────────────────────────────────────────────────────────────────────────

export const MAX_PROPUESTAS = 3;
/** La primera palabra vale para buscar («Uber *TRIP 8842» → «Uber») si no es un artículo ni unas siglas. */
const MIN_PALABRA = 4;

/** Con qué se busca en los registros: el nombre entero y, si no dio nada, su primera palabra. */
export function busquedasPara(nota: string | null): string[] {
  const entera = (nota ?? "").trim();
  if ([...entera].length < 2) return [];
  const primera = entera.split(/[\s*.,/#-]+/).find(Boolean) ?? "";
  return [...primera].length >= MIN_PALABRA && normalizar(primera) !== normalizar(entera) ? [entera, primera] : [entera];
}

/**
 * Las subcategorías más usadas en los registros de ese nombre, del mismo lado y que sigan visibles; a igualdad, la más
 * reciente. Solo cuentan los que llevan lo buscado al principio de una palabra: «Uber» no casa con «Exuberante».
 */
export function proponer(filas: readonly FilaParaSugerir[], buscado: string, tipo: Valores["tipo"], cats: readonly Categoria[] | null): { id: string; nombre: string }[] {
  const q = normalizar(buscado);
  if (!q) return [];
  const visibles = new Map(gruposDe(cats, tipo).flatMap((c) => c.subcategorias.filter((s) => !s.oculta).map((s) => [s.id.toLowerCase(), s.nombre] as const)));
  const usos = new Map<string, { n: number; ultimo: string }>();
  for (const f of filas) {
    const id = f.subcategoria_id?.toLowerCase();
    if (f.tipo !== tipo || !id || !visibles.has(id) || !` ${normalizar(f.nota ?? "")}`.includes(` ${q}`)) continue;
    const u = usos.get(id) ?? { n: 0, ultimo: "" };
    usos.set(id, { n: u.n + 1, ultimo: (f.fecha ?? "") > u.ultimo ? f.fecha! : u.ultimo });
  }
  return [...usos]
    .sort(([, a], [, b]) => b.n - a.n || (a.ultimo < b.ultimo ? 1 : a.ultimo > b.ultimo ? -1 : 0))
    .slice(0, MAX_PROPUESTAS)
    .map(([id]) => ({ id, nombre: visibles.get(id)! }));
}

/** Con cuántos registros de ese nombre se propone una cuenta, y cuántos de los últimos tienen que coincidir. */
const MIN_CUENTA = 2;
const ULTIMOS_CUENTA = 3;

/**
 * La cuenta de siempre para ese nombre (`InboxLiveSuggestionLogic.accountFromHistory`): al menos dos registros del mismo comercio
 * y los tres últimos en la misma cuenta. `null` si no hay una clara o ya no se puede elegir.
 */
export function cuentaHabitual(filas: readonly FilaParaSugerir[], nota: string | null, cuentas: readonly Cuenta[] | null): { id: string; nombre: string } | null {
  const clave = canonico(nota ?? "");
  if (!clave) return null;
  const suyas = filas
    .filter((f) => f.cuenta_id && (f.tipo === "gasto" || f.tipo === "ingreso") && canonico(f.nota ?? "") === clave)
    .sort((a, b) => ((a.fecha ?? "") < (b.fecha ?? "") ? 1 : (a.fecha ?? "") > (b.fecha ?? "") ? -1 : 0));
  const ultimas = suyas.slice(0, ULTIMOS_CUENTA).map((f) => f.cuenta_id!.toLowerCase());
  if (ultimas.length < MIN_CUENTA || new Set(ultimas).size > 1) return null;
  const c = cuentas?.find((x) => x.id.toLowerCase() === ultimas[0] && !x.archivada);
  return c ? { id: ultimas[0]!, nombre: c.nombre } : null;
}

/** ¿Sigue puesta la cuenta o la categoría que propuso Yala IA? (`AvisoBancoSugeridos.enseña`). Al cambiarlas, la marca se va. */
export function sigueSugerido(b: Borrador, ed: Edicion | undefined, hoy: string): boolean {
  if (!b.sugerido || b.estado) return false;
  const v = { ...valoresDe(b, hoy), ...ed };
  return (!!b.sugerido.cuenta && b.sugerido.cuenta === v.cuenta) || (!!b.sugerido.categoria && b.sugerido.categoria === v.sub);
}

// ─── La confianza ──────────────────────────────────────────────────────────────────────────────────────────────

/** Por debajo de esto la app avisa de que lo leído no es seguro (`InboxDraftRowView`). */
export const CONFIANZA_BAJA = 0.7;
export const confianzaBaja = (v: number | null): boolean => v != null && (v > 1 ? v / 100 : v) < CONFIANZA_BAJA;

// ─── Conecta tu IA ─────────────────────────────────────────────────────────────────────────────────────────────

/** La dirección del conector de la misma nube que esta web (`ConectaTuIALogic.connectorAddress`). */
export function direccionDelConector(host: string): string {
  return /(^|\.)yala-app\.pe$/i.test(host) ? "https://mcp.yala-app.pe/mcp" : "https://yala-mcp-staging.misty-surf-6866.workers.dev/mcp";
}
