/**
 * «Importar» de Registros (paridad web 1/9): un archivo CSV o Excel entra directo en la nube, en cuatro pasos como la
 * hoja de la app (`ImportPreviewSheet`): elegir el archivo → decir qué columna es cada dato y a qué cuenta va → revisar
 * (lo que entra, lo que parece ya importado y lo que no se puede importar) → importar, con el avance y el resumen.
 *
 * El archivo se lee aquí (`importarArchivo.ts`) y no sale entero del navegador: el Worker recibe las cabeceras para
 * sugerir columnas, devuelve las huellas de lo que ya hay en el rango de fechas y guarda los registros en lotes de 25
 * (`/api/importar/*`). Cada fila lleva su id desde aquí, así que reintentar un lote no duplica nada.
 *
 * Un archivo exportado por Yala entra como en el iPhone (YAL-822): el saldo inicial fija el de su cuenta, las transferencias se
 * emparejan, las etiquetas que faltan se crean y cada fila va a una cuenta de su moneda. Con varias monedas sin cuenta, se elige
 * una por moneda, como `ImportIntroSheet`.
 *
 * YAL-865: las cuentas que faltan se proponen (con el límite del plan gratis, se elige cuáles) y las categorías se crean con «Crear
 * categorías nuevas». La revisión dice también cuánto suma, las columnas y las hojas que no se leen, los importes dudosos y las
 * fechas futuras. Durante 24 horas se puede deshacer, desde el resultado o al volver a abrir la hoja (`importar/`). Arriba, la
 * plantilla con tus categorías y, si aún no tienes registros, la guía que lee el estado de cuenta del banco (`UltimoMes.tsx`).
 */
import { useEffect, useMemo, useRef, useState } from "react";
import { Download, FileText, FileUp, Undo2, Upload, X } from "lucide-react";
import { lang, locale, localeNumeros, texts } from "../i18n";
import { tImportar as ti } from "../i18n/areas/importar";
import { tImportarCrear as tn } from "../i18n/areas/importar-crear";
import { tUltimoMes } from "../i18n/areas/ultimo-mes";
import { tPlan } from "../i18n/areas/plan-gratis";
import { getJson, previsualizarImportacion, type Cuenta, type Categoria, type PaginaRegistros } from "./api";
import { CandadoProIPhone } from "./CandadoProIPhone/CandadoProIPhone";
import { olvidarCategorias } from "./categorias";
import { moneyCompleto, todayKey } from "./format";
import { descargarArchivo } from "./GrupoEstadisticas";
import { Hoja } from "./Hoja";
import { Gota } from "./mascota/Gota";
import { abrirApuntes, type Apunte, type Apuntes } from "./importar/apunte";
import { CATALOGOS, deshacerImportacion, importar as guardarTodo, nubeDeVerdad, type EtiquetaGuardada } from "./importar/guardar";
import { UltimoMes } from "./importar/UltimoMes";
import { csvEscaped } from "./csv";
import { LIMITE_CUENTAS, type LimitesDelPlan } from "./planGratis";
import { buildXlsx } from "./xlsx";
import {
  aTabla,
  CAMPOS,
  CAMPOS_DE_YALA,
  claveDeEtiqueta,
  COLUMNAS_DE_PLANTILLA,
  columnasSinUsar,
  cuentasDePartida,
  divisasSinCuenta,
  duplicados,
  elegirHoja,
  esNueva,
  filasDePlantilla,
  filasPorCuentaNueva,
  huella,
  IMPORTAR_MAX_BYTES,
  IMPORTAR_MAX_FILAS,
  leerCsv,
  leerLibro,
  muestraParaSugerir,
  ordenDeFechas,
  leerFecha,
  prepararArchivo,
  resumenDeFilas,
  revisarSaldos,
  soloLasElegidas,
  sugerirColumnas,
  TODOS_LOS_CAMPOS,
  transferenciasDe,
  type Campo,
  type CuentaImportable,
  type FilaConId,
  type FilaPreparada,
  type LoQueFalta,
  type Mapeo,
  type Tabla,
} from "./importarArchivo";
import "./importar.css";

const t = texts();

type Paso = "archivo" | "columnas" | "revisar" | "importando" | "hecho" | "deshaciendo" | "deshecha";

/** Cuántas filas malas o dudosas se listan; el resto se cuenta (`failureListLimit`). */
const LISTA_MAX = 10;
const MAX_FILAS = new Intl.NumberFormat(localeNumeros()).format(IMPORTAR_MAX_FILAS);
const SIN_FALTAS: LoQueFalta = { cuentas: [], subcategorias: [] };

const NOMBRE: Record<Campo, () => string> = {
  fecha: () => ti.cFecha,
  importe: () => ti.cImporte,
  nota: () => ti.cNota,
  divisa: () => ti.cDivisa,
  tipo: () => ti.cTipo,
  cuenta: () => ti.cCuenta,
  categoria: () => ti.cCategoria,
  subcategoria: () => ti.cSubcategoria,
  etiquetas: () => ti.cEtiquetas,
  hora: () => ti.cHora,
  tasa: () => ti.cTasa,
  divisaTasa: () => ti.cDivisaTasa,
  necesidad: () => ti.cNecesidad,
  pareja: () => ti.cPareja,
};

/** El orden de fecha que se supone si el archivo no lo dice: mes/día solo en inglés de Estados Unidos. */
const ORDEN_DEL_IDIOMA = lang() === "en" ? "mdy" : "dmy";

function mensajeDeCorte(motivo: string): string {
  if (motivo === "reversa" || motivo === "cuenta_en_reversa") return ti.detReversa;
  if (motivo === "apagada" || motivo === "escritura_apagada") return ti.detApagada;
  if (motivo === "permiso" || motivo === "sin_permiso_de_escritura") return ti.detPermiso;
  if (motivo === "requiere_pro") return tPlan.limiteCuentasCuerpo(LIMITE_CUENTAS);
  return ti.detOtro;
}

function textoDeError(f: FilaPreparada, cuentas: readonly CuentaImportable[]): string {
  const e = f.error!;
  switch (e.motivo) {
    case "fecha":
      return ti.fFecha(f.n, e.valor);
    case "importe":
      return ti.fImporte(f.n, e.valor);
    case "cuenta":
      return ti.fCuenta(f.n, e.valor);
    case "divisa":
      return ti.fDivisa(f.n, e.valor);
    case "moneda":
      return ti.fMoneda(f.n, f.divisa, e.valor, e.divisa ?? cuentas.find((c) => c.nombre === e.valor)?.divisa ?? "");
    case "hora":
      return ti.fHora(f.n, e.valor);
    case "tasa":
      return ti.fTasa(f.n, e.valor);
    case "necesidad":
      return ti.fNecesidad(f.n, e.valor);
    case "ajuste":
      return ti.fAjuste(f.n);
    case "saldo":
      return ti.fSaldo(f.n, cuentas.find((c) => c.id === f.cuenta)?.nombre ?? "");
    case "suelta":
      return ti.fSuelta(f.n);
    case "grupo":
      return ti.fGrupo(f.n);
    case "archivada":
      return tn.fNoDisponible(f.n, e.valor);
    case "noElegida":
      return tn.fNoElegida(f.n, e.valor);
    case "futura":
      // Se cuentan juntas, en una línea aparte.
      return tn.futuras(1);
  }
}

function fechaCorta(dia: string): string {
  const [y, m, d] = dia.split("-").map(Number);
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", year: "numeric" }).format(new Date(y!, (m ?? 1) - 1, d ?? 1));
}

/** Las huellas y los saldos de un rango. Con demasiados registros para una lectura, por mitades: ninguno queda sin comparar. */
async function loQueYaHay(desde: string, hasta: string): Promise<{ huellas: string[]; saldos: Record<string, number> }> {
  const r = await previsualizarImportacion({ ...muestraParaSugerir({ cabeceras: [], filas: [] }), desde, hasta });
  if (!r.truncado || desde >= hasta) return { huellas: r.huellas ?? [], saldos: r.saldos ?? {} };
  const dia = (ms: number) => new Date(ms).toISOString().slice(0, 10);
  const [a, b] = [Date.parse(desde), Date.parse(hasta)];
  const medio = a + Math.floor((b - a) / 2 / 86_400_000) * 86_400_000;
  const antes = await loQueYaHay(desde, dia(medio));
  const despues = await loQueYaHay(dia(medio + 86_400_000), hasta);
  return { huellas: [...antes.huellas, ...despues.huellas], saldos: { ...antes.saldos, ...despues.saldos } };
}

/** «Descargar plantilla»: un CSV o un Excel de ejemplo con las categorías de la persona (`generateTemplate`). */
function descargarPlantilla(formato: "csv" | "xlsx", cats: readonly Categoria[], divisa: string): void {
  const filas = filasDePlantilla(cats, todayKey(), divisa);
  if (formato === "csv") descargarArchivo("plantilla_yala.csv", `\uFEFF${[COLUMNAS_DE_PLANTILLA, ...filas].map((f) => f.map(csvEscaped).join(",")).join("\n")}`, "text/csv;charset=utf-8");
  else descargarArchivo("plantilla_yala.xlsx", buildXlsx(COLUMNAS_DE_PLANTILLA, filas, "Yala") as BlobPart, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
}

export function HojaImportar({ cuentas, onClose, onHecho }: { cuentas: Cuenta[]; onClose: () => void; onHecho: () => void }) {
  const [nube, setNube] = useState<{ tarjetas: string[][]; especiales: boolean; cerradas: CuentaImportable[] }>({ tarjetas: [], especiales: false, cerradas: [] });
  /** Las de la persona y, detrás, a las que no se importa: el Panel no trae las archivadas, y la de Grupos la lleva la app. */
  const todas = useMemo(() => {
    const cerradas = new Set(nube.cerradas.map((c) => c.id.toLowerCase()));
    return [...cuentas.filter((c) => !cerradas.has(c.id.toLowerCase())), ...nube.cerradas];
  }, [cuentas, nube.cerradas]);
  const activas = useMemo(() => todas.filter((c) => !c.archivada), [todas]);
  const [paso, setPaso] = useState<Paso>("archivo");
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [tabla, setTabla] = useState<Tabla | null>(null);
  const [mapeo, setMapeo] = useState<Mapeo>({});
  const [cuenta, setCuenta] = useState<string>(activas[0]?.id ?? "");
  /** La cuenta de cada moneda, para las filas que no nombran una. */
  const [porDivisa, setPorDivisa] = useState<Record<string, string>>({});
  const [etiquetas, setEtiquetas] = useState<EtiquetaGuardada[] | null>(null);
  /** Las columnas que solo trae un archivo de Yala y este tiene. */
  const [deYala, setDeYala] = useState<Campo[]>([]);
  const [saldosPuestos, setSaldosPuestos] = useState<ReadonlySet<number>>(new Set());
  const [cats, setCats] = useState<Categoria[]>([]);
  const [filas, setFilas] = useState<FilaConId[]>([]);
  const [dup, setDup] = useState<ReadonlySet<number>>(new Set());
  const [conDuplicados, setConDuplicados] = useState(false);
  const [avance, setAvance] = useState({ hechas: 0, total: 0 });
  const [fin, setFin] = useState<{ creados: number; yaEstaban: number; fallidos: number; corte: string | null } | null>(null);
  const [crearCategorias, setCrearCategorias] = useState(false);
  const [hojas, setHojas] = useState<{ leida: string; otras: string[] } | null>(null);
  const [faltan, setFaltan] = useState<LoQueFalta>(SIN_FALTAS);
  /** Cuántas cuentas nuevas caben en el plan; `null`, sin límite. */
  const [huecos, setHuecos] = useState<number | null>(null);
  /** Las cuentas nuevas que se crean. */
  const [elegidas, setElegidas] = useState<ReadonlySet<string>>(new Set());
  const [verPro, setVerPro] = useState(false);
  const [apuntes, setApuntes] = useState<Apuntes | null>(null);
  const [ultima, setUltima] = useState<Apunte | null>(null);
  const [preguntaDeshacer, setPreguntaDeshacer] = useState(false);
  /** Aún no hay registros: se ofrece empezar con el estado de cuenta del banco. */
  const [sinRegistros, setSinRegistros] = useState(false);
  const [guia, setGuia] = useState(false);
  const archivo = useRef<HTMLInputElement | null>(null);
  const titulo = useRef<HTMLHeadingElement | null>(null);

  useEffect(() => {
    // Las de ahora y no las de la visita: una importación anterior pudo crear alguna.
    getJson<{ categorias: Categoria[]; etiquetas: EtiquetaGuardada[] | null }>(CATALOGOS).then(
      (r) => {
        setCats(r.categorias);
        setEtiquetas(r.etiquetas);
      },
      () => undefined,
    );
    getJson<PaginaRegistros>("/api/registros?periodo=todo&tipo=gasto,ingreso").then(
      (r) => setSinRegistros(r.movimientos.length === 0),
      () => undefined,
    );
    abrirApuntes().then(
      (a) => {
        setApuntes(a);
        setUltima(a.leer(Date.now()));
      },
      () => undefined,
    );
  }, []);
  // El foco va al título de cada paso: un lector de pantalla oye dónde está.
  useEffect(() => titulo.current?.focus(), [paso]);

  const orden = useMemo(() => {
    if (!tabla || mapeo.fecha === undefined) return ORDEN_DEL_IDIOMA;
    return ordenDeFechas(tabla.filas.map((f) => f[mapeo.fecha!] ?? ""), ORDEN_DEL_IDIOMA);
  }, [tabla, mapeo.fecha]);
  /** Las monedas de las filas sin cuenta: con más de una, o con otra que la de la cuenta elegida, se elige una por moneda. */
  const divisas = useMemo(() => (tabla ? divisasSinCuenta(tabla, mapeo) : []), [tabla, mapeo]);
  const variasMonedas = divisas.length > 1 || (divisas.length === 1 && !activas.some((c) => c.divisa?.toUpperCase() === divisas[0]));
  const cuentasEn = (d: string) => activas.filter((c) => c.divisa?.toUpperCase() === d);
  const cuentaDe = (d: string) => porDivisa[d] ?? cuentasEn(d)[0]?.id ?? "";
  /** Una fecha ambigua del archivo (03/04/2026), para enseñar cómo se lee. */
  const ejemplo = useMemo(() => {
    if (!tabla || mapeo.fecha === undefined) return null;
    const v = tabla.filas.map((f) => (f[mapeo.fecha!] ?? "").trim()).find((x) => /^\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}$/.test(x));
    const dia = v ? leerFecha(v, orden) : null;
    return v && dia ? { v, dia } : null;
  }, [tabla, mapeo.fecha, orden]);

  const leer = async (f: File) => {
    setError(null);
    const ext = f.name.toLowerCase().split(".").pop();
    if (ext !== "csv" && ext !== "xlsx") return setError(ti.errExtension);
    if (f.size > IMPORTAR_MAX_BYTES) return setError(ti.errGrande(MAX_FILAS));
    setOcupado(true);
    try {
      let crudas: string[][];
      setHojas(null);
      try {
        if (ext === "csv") crudas = leerCsv(await f.text());
        else {
          const { leida, otras } = elegirHoja(await leerLibro(new Uint8Array(await f.arrayBuffer())));
          crudas = leida.filas;
          if (otras.length > 0) setHojas({ leida: leida.nombre, otras });
        }
      } catch {
        return setError(ext === "csv" ? ti.errIlegible : ti.errExcel);
      }
      const tb = aTabla(crudas);
      if (tb.filas.length === 0) return setError(ti.errVacio);
      if (tb.filas.length > IMPORTAR_MAX_FILAS) return setError(ti.errGrande(MAX_FILAS));
      let sugerencia: Mapeo;
      try {
        const r = await previsualizarImportacion({ ...muestraParaSugerir(tb), capacidades: true });
        sugerencia = r.sugerencia ?? sugerirColumnas(tb.cabeceras, tb.filas.slice(0, 5));
        setNube({ tarjetas: r.tarjetas ?? [], especiales: r.especiales === true, cerradas: (r.cerradas ?? []).map((c) => ({ ...c, archivada: true })) });
        const cerradas = new Set((r.cerradas ?? []).map((c) => c.id.toLowerCase()));
        setCuenta((x) => (cerradas.has(x.toLowerCase()) ? (activas.find((c) => !cerradas.has(c.id.toLowerCase()))?.id ?? "") : x));
      } catch {
        // Sin red la sugerencia se hace aquí: es la misma función.
        sugerencia = sugerirColumnas(tb.cabeceras, tb.filas.slice(0, 5));
      }
      setTabla(tb);
      setMapeo(sugerencia);
      setDeYala(CAMPOS_DE_YALA.filter((c) => sugerencia[c] !== undefined));
      // Una sola moneda y la cuenta de arriba es de otra: se propone una cuenta de esa moneda.
      const [unica, ...mas] = divisasSinCuenta(tb, sugerencia);
      const suya = unica && mas.length === 0 ? activas.find((c) => c.divisa?.toUpperCase() === unica) : undefined;
      if (suya) setCuenta(suya.id);
      setPorDivisa({});
      setPaso("columnas");
    } finally {
      setOcupado(false);
      if (archivo.current) archivo.current.value = "";
    }
  };

  const revisar = async () => {
    if (!tabla) return;
    setError(null);
    const { filas: leidas, faltan: nuevas } = prepararArchivo(tabla, mapeo, {
      orden,
      cuentaPorDefecto: cuenta,
      cuentas: todas,
      categorias: cats,
      divisaPorDefecto: activas.find((c) => c.id === cuenta)?.divisa ?? "USD",
      ...(variasMonedas ? { cuentaPorDivisa: Object.fromEntries(divisas.map((d) => [d, cuentaDe(d)])) } : {}),
      tarjetas: nube.tarjetas,
      necesidades: t.app.necesidades,
      hoy: todayKey(),
      crearCuentas: true,
      crearCategorias,
    });
    let preparadas: FilaConId[] = leidas.map((f) => ({ ...f, ...(f.clase === "ajuste" && !f.error && !nube.especiales ? { error: { motivo: "ajuste" as const, valor: "" } } : {}), id: crypto.randomUUID() }));
    let caben: number | null = null;
    const validas = preparadas.filter((f) => !f.error);
    let puestos = new Set<number>();
    let marcadas = new Set<number>();
    if (validas.length > 0) {
      const dias = validas.map((f) => f.fecha).sort();
      setOcupado(true);
      try {
        const [r, plan] = await Promise.all([
          loQueYaHay(dias[0]!, dias[dias.length - 1]!),
          // Si no se puede preguntar el plan, se deja pasar: al crear la cuenta lo vuelve a mirar el Worker.
          nuevas.cuentas.length > 0 ? getJson<LimitesDelPlan>("/api/plan/limites").catch(() => null) : null,
        ]);
        caben = plan && !plan.pro ? Math.max(0, LIMITE_CUENTAS - plan.cuentas.length) : null;
        const saldos = revisarSaldos(preparadas, r.saldos);
        puestos = saldos.yaEstan;
        // El saldo inicial no se compara por su huella: su regla es una por cuenta.
        const normales = validas.filter((f) => f.clase !== "saldo");
        const indices = duplicados(
          normales.map((f) => huella({ dia: f.fecha, importe: f.importe, divisa: f.divisa, cuenta: f.cuenta, nota: f.nota })),
          r.huellas,
        );
        // De índices de las válidas a índices de todas.
        const posicion = new Map(preparadas.map((f, i) => [f, i]));
        marcadas = new Set([...indices].map((i) => posicion.get(normales[i]!)!));
        preparadas = saldos.filas;
      } catch {
        return setError(ti.errRed);
      } finally {
        setOcupado(false);
      }
    }
    setFilas(preparadas);
    setFaltan(nuevas);
    setHuecos(caben);
    setElegidas(cuentasDePartida(nuevas.cuentas, filasPorCuentaNueva(preparadas), caben));
    setVerPro(false);
    setDup(marcadas);
    setSaldosPuestos(puestos);
    setConDuplicados(false);
    setPaso("revisar");
  };

  /** Con el plan gratis lleno, se elige qué cuentas nuevas se crean. */
  const seElige = huecos !== null && faltan.cuentas.length > huecos;
  const { aImportar, parejas, sueltas, conError, futuras, yaImportados, dupElegibles } = useMemo(() => {
    const conCuenta = soloLasElegidas(filas, elegidas, faltan.cuentas);
    const vale = (f: FilaPreparada) => !f.error;
    const entran = conCuenta.filter((f, i) => !f.error && !saldosPuestos.has(i) && (conDuplicados || !dup.has(i)));
    const pares = transferenciasDe(entran);
    const emparejadas = new Set(pares.flat());
    const solas = entran.filter((f, i) => f.clase === "transferencia" && !emparejadas.has(i));
    // Una transferencia sin su otra parte entra, como en el iPhone, si la nube ya la admite.
    const deSolas = new Set(solas);
    const quedan = nube.especiales ? entran : entran.filter((f) => !deSolas.has(f));
    const donde = new Map(quedan.map((f, i) => [f, i]));
    const malas = nube.especiales ? [] : solas.map((f) => ({ ...f, error: { motivo: "suelta" as const, valor: "" } }));
    return {
      aImportar: quedan,
      parejas: pares.map(([a, b]): [number, number] => [donde.get(entran[a]!)!, donde.get(entran[b]!)!]),
      sueltas: nube.especiales ? solas.length : 0,
      conError: [...conCuenta.filter((f) => f.error && f.error.motivo !== "futura"), ...malas].sort((a, b) => a.n - b.n),
      futuras: conCuenta.filter((f) => f.error?.motivo === "futura").length,
      yaImportados: conCuenta.filter((f, i) => vale(f) && (dup.has(i) || saldosPuestos.has(i))).length,
      dupElegibles: conCuenta.filter((f, i) => vale(f) && dup.has(i)).length,
    };
  }, [filas, dup, saldosPuestos, conDuplicados, nube.especiales, elegidas, faltan]);
  const resumen = useMemo(() => resumenDeFilas(aImportar), [aImportar]);
  const dudosas = useMemo(() => aImportar.filter((f) => f.dudoso), [aImportar]);
  const sinUsar = useMemo(() => (tabla ? columnasSinUsar(tabla, mapeo) : []), [tabla, mapeo]);
  /** Lo que se crea con las filas que entran: categorías y, en las que ya hay, subcategorías. */
  const { categoriasNuevas, subcategoriasNuevas } = useMemo(() => {
    const usadas = new Set(aImportar.map((f) => f.subcategoria));
    const subs = faltan.subcategorias.filter((s) => usadas.has(s.id));
    return {
      categoriasNuevas: [...new Set(subs.filter((s) => esNueva(s.categoria)).map((s) => s.nombreCategoria))],
      subcategoriasNuevas: subs.map((s) => `${s.nombreCategoria} › ${s.nombre}`),
    };
  }, [aImportar, faltan]);
  const filasDeCuenta = useMemo(() => filasPorCuentaNueva(filas), [filas]);
  const nombreDeCuenta = (id: string) => activas.find((c) => c.id === id)?.nombre ?? faltan.cuentas.find((c) => c.id === id)?.nombre ?? "";
  const sinCategoria = aImportar.filter((f) => f.sinCategoria).length;
  const saldosNuevos = aImportar.filter((f) => f.clase === "saldo").length;
  const etiquetasNuevas = useMemo(() => {
    const tengo = new Set((etiquetas ?? []).map((e) => claveDeEtiqueta(e.nombre)));
    const nuevas = new Map<string, string>();
    for (const f of aImportar) for (const n of f.etiquetas ?? []) if (!tengo.has(claveDeEtiqueta(n)) && !nuevas.has(claveDeEtiqueta(n))) nuevas.set(claveDeEtiqueta(n), n);
    return [...nuevas.values()];
  }, [aImportar, etiquetas]);

  const importar = async () => {
    setAvance({ hechas: 0, total: aImportar.length });
    setPaso("importando");
    const antes = apuntes?.leer(Date.now()) ?? null;
    const r = await guardarTodo({
      filas: aImportar,
      parejas,
      faltan,
      nube: nubeDeVerdad(lang()),
      alAvanzar: (hechas) => setAvance({ hechas, total: aImportar.length }),
      alApuntar: (p) => apuntes?.guardar(p, Date.now()),
    });
    if (r.creado.categorias.length + r.creado.subcategorias.length > 0) olvidarCategorias();
    // Lo que de verdad se creó; si no se creó nada, se sigue pudiendo deshacer la anterior.
    if (r.creados > 0) setUltima(apuntes?.guardar(r.creado, Date.now()) ?? null);
    else apuntes?.reponer(antes);
    setFin({ creados: r.creados, yaEstaban: conDuplicados ? yaImportados - dupElegibles : yaImportados, fallidos: r.fallidos, corte: r.corte });
    setPaso("hecho");
  };

  const deshacer = async () => {
    if (!ultima) return;
    setPreguntaDeshacer(false);
    setError(null);
    const desde = paso;
    setAvance({ hechas: 0, total: ultima.registros.length });
    setPaso("deshaciendo");
    try {
      await deshacerImportacion(ultima, nubeDeVerdad(lang()), (hechas) => setAvance({ hechas, total: ultima.registros.length }));
      apuntes?.reponer(null);
      olvidarCategorias();
      setPaso("deshecha");
    } catch {
      setError(tn.deshacerFallo);
      setPaso(desde);
    }
  };

  const cerrar = () => {
    if (paso === "importando" || paso === "deshaciendo") return;
    if (paso === "deshecha" || (fin && fin.creados > 0)) onHecho();
    else onClose();
  };

  const cabecera = (
    <div className="det-h">
      <h2 id="imp-titulo" ref={titulo} tabIndex={-1}>
        {paso === "revisar" ? ti.revisarTitulo : paso === "hecho" ? ti.hechoTitulo : paso === "deshecha" ? tn.deshecha : ti.titulo}
      </h2>
      <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar} disabled={paso === "importando" || paso === "deshaciendo"}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );

  /** «Deshacer importación», con su pregunta en el mismo sitio. */
  const bloqueDeshacer = (texto: string | null) =>
    ultima ? (
      <section className="imp-bloque" aria-label={tn.deshacer}>
        {preguntaDeshacer ? (
          <>
            <h3>{tn.deshacerTitulo}</h3>
            <p>{tn.deshacerSub(ultima.registros.length)}</p>
            <div className="imp-dos">
              <button className="btn-s" type="button" onClick={() => setPreguntaDeshacer(false)} autoFocus>
                {t.app.cancelar}
              </button>
              <button className="btn-s reg-peligro" type="button" onClick={() => void deshacer()}>
                {tn.deshacerSi}
              </button>
            </div>
          </>
        ) : (
          <>
            {texto ? <p>{texto}</p> : null}
            <button className="btn-s imp-ancho" type="button" onClick={() => setPreguntaDeshacer(true)}>
              <Undo2 aria-hidden={true} focusable={false} />
              {tn.deshacer}
            </button>
          </>
        )}
      </section>
    ) : null;

  if (guia) return <UltimoMes cuentas={cuentas} principal={activas[0]?.divisa ?? "USD"} onSalir={onClose} onHecho={onHecho} alTerminar={ti.listo} />;

  const avisoDeFechas = ejemplo ? (
    <p className="exp-sub">
      {(orden === "dmy" ? ti.ordenDmy : ti.ordenMdy)(ejemplo.v, fechaCorta(ejemplo.dia))} {ti.ordenHint}
    </p>
  ) : null;
  const divisaDeEjemplo = activas[0]?.divisa ?? "USD";
  return (
    <Hoja className="exp-sheet imp-sheet" etiquetadaPor="imp-titulo" onClose={cerrar} inicial={titulo}>
      {cabecera}
      {paso === "archivo" ? (
        <>
          <p className="exp-sub">{ti.intro}</p>
            <label className={`imp-zona${ocupado ? " ocupada" : ""}`}>
              <FileUp aria-hidden={true} focusable={false} />
              <span className="imp-zona-t">{ocupado ? ti.leyendo : ti.elegir}</span>
              <small>{ti.formatos(MAX_FILAS)}</small>
              <input
                ref={archivo}
                type="file"
                accept=".csv,.xlsx,text/csv,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                disabled={ocupado}
                onChange={(e) => {
                  const f = e.target.files?.[0];
                  if (f) void leer(f);
                }}
              />
            </label>
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
          {sinRegistros ? (
            <section className="imp-bloque">
              <h3>{tUltimoMes.elegirTitulo}</h3>
              <p>{tUltimoMes.avisoSub}</p>
              <button className="btn-s imp-ancho" type="button" onClick={() => setGuia(true)}>
                <FileText aria-hidden={true} focusable={false} />
                {tUltimoMes.subir}
              </button>
            </section>
          ) : null}
          {bloqueDeshacer(ultima ? tn.ultima(ultima.registros.length) : null)}
          <section className="imp-bloque">
            <h3>{tn.plantilla}</h3>
            <div className="imp-ejemplo" tabIndex={0} role="group" aria-label={tn.plantilla}>
              <table>
                <thead>
                  <tr>
                    {COLUMNAS_DE_PLANTILLA.slice(0, 5).map((c) => (
                      <th key={c}>{c}</th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  <tr>
                    {[todayKey(), "-50.00", divisaDeEjemplo, tn.ejCategoria, tn.ejSubcategoria].map((c) => (
                      <td key={c}>{c}</td>
                    ))}
                  </tr>
                </tbody>
              </table>
            </div>
            {cats.length > 0 ? (
              <>
                <p>{tn.plantillaSub}</p>
                <div className="imp-dos">
                  {(["xlsx", "csv"] as const).map((f) => (
                    <button key={f} className="btn-s" type="button" aria-label={`${tn.plantilla} · ${f === "csv" ? "CSV" : "Excel"}`} onClick={() => descargarPlantilla(f, cats, divisaDeEjemplo)}>
                      <Download aria-hidden={true} focusable={false} />
                      {f === "csv" ? "CSV" : "Excel"}
                    </button>
                  ))}
                </div>
              </>
            ) : null}
          </section>
        </>
      ) : null}

      {paso === "columnas" && tabla ? (
        <>
          <fieldset className="exp-grupo">
            <legend>{ti.columnasTitulo}</legend>
            <p className="exp-sub">{ti.columnasHint}</p>
            {[...CAMPOS, ...deYala].map((c) => (
              <label className="fld" key={c}>
                <span>{NOMBRE[c]()}</span>
                <select
                  value={mapeo[c] === undefined ? "" : String(mapeo[c])}
                  onChange={(e) => {
                    const v = e.target.value;
                    setMapeo((m) => {
                      const n: Mapeo = { ...m };
                      if (v === "") delete n[c];
                      else {
                        // Una columna, un dato: se suelta de donde estaba.
                        for (const k of TODOS_LOS_CAMPOS) if (n[k] === Number(v)) delete n[k];
                        n[c] = Number(v);
                      }
                      return n;
                    });
                  }}
                >
                  <option value="">{ti.noEsta}</option>
                  {tabla.cabeceras.map((h, i) => (
                    <option key={i} value={String(i)}>
                      {h || `#${i + 1}`}
                    </option>
                  ))}
                </select>
              </label>
            ))}
          </fieldset>
          {variasMonedas ? (
            <fieldset className="exp-grupo">
              <legend>{ti.cuentaDefecto}</legend>
              <p className="exp-sub">{ti.cuentaPorMoneda}</p>
              {divisas.map((d) =>
                cuentasEn(d).length === 0 ? (
                  <p className="exp-sub imp-aviso" key={d}>
                    {ti.sinCuentaEn(d)}
                  </p>
                ) : (
                  <label className="fld" key={d}>
                    <span>{ti.cuentaEn(d)}</span>
                    <select value={cuentaDe(d)} onChange={(e) => setPorDivisa((m) => ({ ...m, [d]: e.target.value }))}>
                      {cuentasEn(d).map((c) => (
                        <option key={c.id} value={c.id}>
                          {c.nombre}
                        </option>
                      ))}
                    </select>
                  </label>
                ),
              )}
            </fieldset>
          ) : activas.length === 0 ? (
            // Sin cuentas, el archivo tiene que decir la de cada fila: se crean al importar.
            mapeo.cuenta === undefined ? <p className="exp-sub imp-aviso">{ti.errSinCuentas}</p> : null
          ) : (
            <label className="fld">
              <span>{ti.cuentaDefecto}</span>
              <select value={cuenta} onChange={(e) => setCuenta(e.target.value)}>
                {activas.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.divisa ? `${c.nombre} · ${c.divisa}` : c.nombre}
                  </option>
                ))}
              </select>
            </label>
          )}
          {mapeo.categoria !== undefined && mapeo.subcategoria !== undefined ? (
            <label className="exp-op">
              <input type="checkbox" checked={crearCategorias} onChange={(e) => setCrearCategorias(e.target.checked)} />
              <span>
                {tn.crearCategorias}
                <small>{crearCategorias ? tn.crearSi : tn.crearNo}</small>
              </span>
            </label>
          ) : null}
          {avisoDeFechas}
          {mapeo.tipo === undefined ? <p className="exp-sub">{ti.signoHint}</p> : null}
          {mapeo.fecha === undefined || mapeo.importe === undefined ? <p className="exp-sub imp-aviso">{ti.faltan}</p> : null}
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
          <div className="imp-pie">
            <button className="btn-s" type="button" onClick={() => setPaso("archivo")} disabled={ocupado}>
              {ti.atras}
            </button>
            <button className="btn-p" type="button" onClick={() => void revisar()} disabled={ocupado || mapeo.fecha === undefined || mapeo.importe === undefined || (!cuenta && mapeo.cuenta === undefined)}>
              {ti.continuar}
            </button>
          </div>
        </>
      ) : null}

      {paso === "revisar" ? (
        <>
          <p className="exp-sub" aria-live="polite">
            {aImportar.length > 0 ? ti.vanAEntrar(aImportar.length) : yaImportados > 0 && !conDuplicados ? ti.todoYaEsta : ti.errVacio}
            {saldosNuevos > 0 ? ` ${ti.saldosIniciales(saldosNuevos)}` : ""}
            {parejas.length > 0 ? ` ${ti.transferencias(parejas.length)}` : ""}
          </p>
          {resumen ? (
            <p className="imp-suma">
              <span>{resumen.desde === resumen.hasta ? tn.unDia(fechaCorta(resumen.desde)) : tn.delAl(fechaCorta(resumen.desde), fechaCorta(resumen.hasta))}</span>
              <strong>{tn.suman(resumen.totales.map((x) => moneyCompleto(x.importe, x.divisa)).join(" · "))}</strong>
            </p>
          ) : null}
          {hojas ? <p className="exp-sub imp-aviso">{tn.hojas(hojas.leida, hojas.otras.join(", "))}</p> : null}
          {sinUsar.length > 0 ? <p className="exp-sub">{tn.columnasSinUsar(sinUsar.join(", "))}</p> : null}
          {avisoDeFechas}
          {faltan.cuentas.length > 0 ? (
            <section className="imp-bloque">
              <h3>{tn.cuentasNuevas}</h3>
              <p>{seElige ? tn.cuentasNuevasLimite(huecos!) : tn.cuentasNuevasSub}</p>
              <ul className="imp-filas">
                {faltan.cuentas.map((c) => {
                  const texto = (
                    <span className="imp-f-t">
                      <span>{c.nombre}</span>
                      <small>
                        {c.divisa} · {tn.registros(filasDeCuenta.get(c.id) ?? 0)}
                      </small>
                    </span>
                  );
                  if (!seElige) return <li key={c.id}>{texto}</li>;
                  const puesta = elegidas.has(c.id);
                  return (
                    <li key={c.id}>
                      <label className="imp-elige">
                        <input
                          type="checkbox"
                          checked={puesta}
                          disabled={!puesta && elegidas.size >= huecos!}
                          onChange={() => {
                            const s = new Set(elegidas);
                            if (!s.delete(c.id)) s.add(c.id);
                            setElegidas(s);
                          }}
                        />
                        {texto}
                      </label>
                    </li>
                  );
                })}
              </ul>
              {seElige ? (
                verPro ? (
                  <CandadoProIPhone onCerrar={() => setVerPro(false)} />
                ) : (
                  <button className="btn-s imp-ancho" type="button" onClick={() => setVerPro(true)}>
                    Yala Pro
                  </button>
                )
              ) : null}
            </section>
          ) : null}
          {dudosas.length > 0 ? (
            <section className="imp-bloque imp-ojo">
              <h3>{tn.dudosos}</h3>
              <p>{tn.dudososSub}</p>
              <ul>
                {dudosas.slice(0, LISTA_MAX).map((f) => (
                  <li key={f.id}>{tn.fDudoso(f.n, f.dudoso!, moneyCompleto(f.importe, f.divisa))}</li>
                ))}
              </ul>
              {dudosas.length > LISTA_MAX ? <p>{tn.masDudosos(dudosas.length - LISTA_MAX)}</p> : null}
            </section>
          ) : null}
          {yaImportados > 0 ? (
            <section className="imp-bloque">
              <h3>{ti.dupTitulo(yaImportados)}</h3>
              <p>{ti.dupHint}</p>
              {dupElegibles > 0 ? (
                <label className="exp-op">
                  <input type="checkbox" checked={conDuplicados} onChange={(e) => setConDuplicados(e.target.checked)} />
                  <span>{ti.dupToggle}</span>
                </label>
              ) : null}
            </section>
          ) : null}
          {conError.length > 0 ? (
            <section className="imp-bloque imp-mal">
              <h3>{ti.noEntran(conError.length)}</h3>
              <ul>
                {conError.slice(0, LISTA_MAX).map((f) => (
                  <li key={f.n}>{textoDeError(f, todas)}</li>
                ))}
              </ul>
              {conError.length > LISTA_MAX ? <p>{ti.masFilas(conError.length - LISTA_MAX)}</p> : null}
            </section>
          ) : null}
          {futuras > 0 ? <p className="exp-sub">{tn.futuras(futuras)}</p> : null}
          {categoriasNuevas.length > 0 ? <p className="exp-sub">{tn.nuevasCategorias(categoriasNuevas.join(", "))}</p> : null}
          {subcategoriasNuevas.length > 0 ? <p className="exp-sub">{tn.nuevasSubcategorias(subcategoriasNuevas.join(", "))}</p> : null}
          {sinCategoria > 0 ? <p className="exp-sub">{ti.sinCategoria(sinCategoria)}</p> : null}
          {sueltas > 0 ? <p className="exp-sub">{ti.sueltas(sueltas)}</p> : null}
          {etiquetasNuevas.length > 0 && etiquetas ? <p className="exp-sub">{ti.etiquetasNuevas(etiquetasNuevas.join(", "))}</p> : null}
          {aImportar.length > 0 ? (
            <section className="imp-bloque">
              <h3>{ti.primeras}</h3>
              <ul className="imp-filas">
                {aImportar.slice(0, 5).map((f) => (
                  <li key={f.id}>
                    <span className="imp-f-t">
                      <span>{f.nota || nombreDeSub(cats, f.subcategoria) || faltan.subcategorias.find((x) => x.id === f.subcategoria)?.nombre || ti.sinCat}</span>
                      <small>
                        {fechaCorta(f.fecha)} · {nombreDeCuenta(f.cuenta)}
                      </small>
                    </span>
                    <span className={f.importe < 0 || f.clase ? "imp-f-m" : "imp-f-m ing"}>{moneyCompleto(f.importe, f.divisa, { sign: f.importe > 0 && f.clase !== "saldo" })}</span>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}
          <div className="imp-pie">
            <button className="btn-s" type="button" onClick={() => setPaso("columnas")}>
              {ti.atras}
            </button>
            <button className="btn-p" type="button" onClick={() => void importar()} disabled={aImportar.length === 0}>
              <Upload aria-hidden={true} focusable={false} />
              {ti.importar(aImportar.length)}
            </button>
          </div>
        </>
      ) : null}

      {paso === "importando" || paso === "deshaciendo" ? (
        <div className="imp-avance" role="status" aria-live="polite">
          <Gota estado="sincronizando" lado={64} mov="gesto" sitio="vacios" />
          <progress max={avance.total || 1} value={avance.hechas} />
          <p>{(paso === "importando" ? ti.importando : tn.deshaciendo)(avance.hechas, avance.total)}</p>
        </div>
      ) : null}

      {paso === "hecho" && fin ? (
        <>
          <div className="imp-fin" role="status">
            <Gota estado={fin.corte ? "error" : "loHizo"} lado={64} mov="gesto" sitio="vacios" />
            <p className="imp-hecho">{ti.creados(fin.creados)}</p>
            {fin.yaEstaban > 0 ? <p>{ti.yaEstaban(fin.yaEstaban)}</p> : null}
            {fin.fallidos > 0 ? <p>{ti.fallidos(fin.fallidos)}</p> : null}
          </div>
          {fin.corte ? (
            <p className="err" role="alert">
              {mensajeDeCorte(fin.corte)}
            </p>
          ) : null}
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
          {fin.creados > 0 ? bloqueDeshacer(null) : null}
          <button className="btn-p" type="button" onClick={cerrar}>
            {ti.listo}
          </button>
        </>
      ) : null}

      {paso === "deshecha" && ultima ? (
        <>
          <div className="imp-fin" role="status">
            <Gota estado="loHizo" lado={64} mov="gesto" sitio="vacios" />
            <p className="imp-hecho">{tn.quitamos(ultima.registros.length)}</p>
          </div>
          <button className="btn-p" type="button" onClick={cerrar}>
            {ti.listo}
          </button>
        </>
      ) : null}
    </Hoja>
  );
}

function nombreDeSub(cats: readonly Categoria[], id: string | null): string | null {
  if (!id) return null;
  for (const c of cats) {
    const s = c.subcategorias.find((x) => x.id === id);
    if (s) return s.nombre;
  }
  return null;
}
