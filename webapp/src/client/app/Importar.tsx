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
 */
import { useEffect, useMemo, useRef, useState } from "react";
import { FileUp, Upload, X } from "lucide-react";
import { lang, locale, texts } from "../i18n";
import { tImportar as ti } from "../i18n/areas/importar";
import { ApiError, confirmarLoteDeImportacion, getJson, guardarEtiqueta, motivoDeEscritura, previsualizarImportacion, type Cuenta, type Categoria } from "./api";
import { cargarCategorias } from "./categorias";
import { moneyCompleto } from "./format";
import { Hoja } from "./Hoja";
import { Gota } from "./mascota/Gota";
import {
  aTabla,
  armarLotes,
  CAMPOS,
  CAMPOS_DE_YALA,
  claveDeEtiqueta,
  divisasSinCuenta,
  duplicados,
  huella,
  IMPORTAR_MAX_BYTES,
  IMPORTAR_MAX_FILAS,
  leerCsv,
  leerXlsx,
  muestraParaSugerir,
  ordenDeFechas,
  leerFecha,
  prepararFilas,
  registrosDe,
  revisarSaldos,
  sugerirColumnas,
  TODOS_LOS_CAMPOS,
  transferenciasDe,
  type Campo,
  type FilaConId,
  type FilaPreparada,
  type Mapeo,
  type Tabla,
} from "./importarArchivo";
import "./importar.css";

const t = texts();

type Paso = "archivo" | "columnas" | "revisar" | "importando" | "hecho";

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

/** Los colores de una etiqueta nueva, en orden: el primero que no uses (`Tag.nextAvailableColor`). */
const COLORES_DE_ETIQUETA = ["#FF9F0A", "#30D158", "#0A84FF", "#FF375F", "#5E5CE6", "#FFD60A", "#64D2FF", "#BF5AF2", "#32ADE6", "#FF6482", "#AC8E68", "#FF453A", "#66D4CF", "#DA8FFF", "#7EC8E3"];

interface EtiquetaGuardada {
  id: string;
  nombre: string;
  color: string | null;
  activa: boolean;
}

/** El orden de fecha que se supone si el archivo no lo dice: mes/día solo en inglés de Estados Unidos. */
const ORDEN_DEL_IDIOMA = lang() === "en" ? "mdy" : "dmy";

const espera = (ms: number) => new Promise((r) => setTimeout(r, ms));

function mensajeDeCorte(motivo: string): string {
  if (motivo === "reversa" || motivo === "cuenta_en_reversa") return ti.detReversa;
  if (motivo === "apagada" || motivo === "escritura_apagada") return ti.detApagada;
  if (motivo === "permiso" || motivo === "sin_permiso_de_escritura") return ti.detPermiso;
  return ti.detOtro;
}

function textoDeError(f: FilaPreparada, cuentas: readonly Cuenta[]): string {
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
      return ti.fMoneda(f.n, f.divisa, e.valor, cuentas.find((c) => c.nombre === e.valor)?.divisa ?? "");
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
  }
}

function fechaCorta(dia: string): string {
  const [y, m, d] = dia.split("-").map(Number);
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", year: "numeric" }).format(new Date(y!, (m ?? 1) - 1, d ?? 1));
}

export function HojaImportar({ cuentas, onClose, onHecho }: { cuentas: Cuenta[]; onClose: () => void; onHecho: () => void }) {
  const activas = useMemo(() => cuentas.filter((c) => !c.archivada), [cuentas]);
  const [paso, setPaso] = useState<Paso>("archivo");
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [tabla, setTabla] = useState<Tabla | null>(null);
  const [mapeo, setMapeo] = useState<Mapeo>({});
  const [cuenta, setCuenta] = useState<string>(activas[0]?.id ?? "");
  /** La cuenta de cada moneda, para las filas que no nombran una. */
  const [porDivisa, setPorDivisa] = useState<Record<string, string>>({});
  const [nube, setNube] = useState<{ tarjetas: string[][]; especiales: boolean }>({ tarjetas: [], especiales: false });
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
  const archivo = useRef<HTMLInputElement | null>(null);
  const titulo = useRef<HTMLHeadingElement | null>(null);

  useEffect(() => {
    cargarCategorias().then(setCats, () => setCats([]));
    getJson<{ etiquetas: EtiquetaGuardada[] | null }>("/api/ajustes/catalogos").then(
      (r) => setEtiquetas(r.etiquetas),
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
    if (f.size > IMPORTAR_MAX_BYTES) return setError(ti.errGrande(IMPORTAR_MAX_FILAS));
    setOcupado(true);
    try {
      let crudas: string[][];
      try {
        crudas = ext === "csv" ? leerCsv(await f.text()) : await leerXlsx(new Uint8Array(await f.arrayBuffer()));
      } catch {
        return setError(ext === "csv" ? ti.errIlegible : ti.errExcel);
      }
      const tb = aTabla(crudas);
      if (tb.filas.length === 0) return setError(ti.errVacio);
      if (tb.filas.length > IMPORTAR_MAX_FILAS) return setError(ti.errGrande(IMPORTAR_MAX_FILAS));
      let sugerencia: Mapeo;
      try {
        const r = await previsualizarImportacion({ ...muestraParaSugerir(tb), capacidades: true });
        sugerencia = r.sugerencia ?? sugerirColumnas(tb.cabeceras, tb.filas.slice(0, 5));
        setNube({ tarjetas: r.tarjetas ?? [], especiales: r.especiales === true });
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
    let preparadas: FilaConId[] = prepararFilas(tabla, mapeo, {
      orden,
      cuentaPorDefecto: cuenta,
      cuentas,
      categorias: cats,
      divisaPorDefecto: activas.find((c) => c.id === cuenta)?.divisa ?? "USD",
      ...(variasMonedas ? { cuentaPorDivisa: Object.fromEntries(divisas.map((d) => [d, cuentaDe(d)])) } : {}),
      tarjetas: nube.tarjetas,
      necesidades: t.app.necesidades,
    }).map((f) => ({ ...f, ...(f.clase === "ajuste" && !f.error && !nube.especiales ? { error: { motivo: "ajuste" as const, valor: "" } } : {}), id: crypto.randomUUID() }));
    const validas = preparadas.filter((f) => !f.error);
    let puestos = new Set<number>();
    let marcadas = new Set<number>();
    if (validas.length > 0) {
      const dias = validas.map((f) => f.fecha).sort();
      setOcupado(true);
      try {
        const r = await previsualizarImportacion({ ...muestraParaSugerir({ cabeceras: [], filas: [] }), desde: dias[0]!, hasta: dias[dias.length - 1]! });
        const saldos = revisarSaldos(preparadas, r.saldos ?? {});
        puestos = saldos.yaEstan;
        // El saldo inicial no se compara por su huella: su regla es una por cuenta.
        const normales = validas.filter((f) => f.clase !== "saldo");
        const indices = duplicados(
          normales.map((f) => huella({ dia: f.fecha, importe: f.importe, divisa: f.divisa, cuenta: f.cuenta, nota: f.nota })),
          r.huellas ?? [],
        );
        // De índices de las válidas a índices de todas.
        marcadas = new Set([...indices].map((i) => preparadas.indexOf(normales[i]!)));
        preparadas = saldos.filas;
      } catch {
        return setError(ti.errRed);
      } finally {
        setOcupado(false);
      }
    }
    setFilas(preparadas);
    setDup(marcadas);
    setSaldosPuestos(puestos);
    setConDuplicados(false);
    setPaso("revisar");
  };

  const { aImportar, parejas, sueltas, conError } = useMemo(() => {
    const entran = filas.filter((f, i) => !f.error && !saldosPuestos.has(i) && (conDuplicados || !dup.has(i)));
    const pares = transferenciasDe(entran);
    const emparejadas = new Set(pares.flat());
    const solas = entran.filter((f, i) => f.clase === "transferencia" && !emparejadas.has(i));
    // Una transferencia sin su otra parte entra, como en el iPhone, si la nube ya la admite.
    const quedan = nube.especiales ? entran : entran.filter((f) => !solas.includes(f));
    const malas = nube.especiales ? [] : solas.map((f) => ({ ...f, error: { motivo: "suelta" as const, valor: "" } }));
    return {
      aImportar: quedan,
      parejas: pares.map(([a, b]): [number, number] => [quedan.indexOf(entran[a]!), quedan.indexOf(entran[b]!)]),
      sueltas: nube.especiales ? solas.length : 0,
      conError: [...filas.filter((f) => f.error), ...malas].sort((a, b) => a.n - b.n),
    };
  }, [filas, dup, saldosPuestos, conDuplicados, nube.especiales]);
  const sinCategoria = aImportar.filter((f) => f.sinCategoria).length;
  const saldosNuevos = aImportar.filter((f) => f.clase === "saldo").length;
  const yaImportados = dup.size + saldosPuestos.size;
  const etiquetasNuevas = useMemo(() => {
    const tengo = new Set((etiquetas ?? []).map((e) => claveDeEtiqueta(e.nombre)));
    const nuevas = new Map<string, string>();
    for (const f of aImportar) for (const n of f.etiquetas ?? []) if (!tengo.has(claveDeEtiqueta(n)) && !nuevas.has(claveDeEtiqueta(n))) nuevas.set(claveDeEtiqueta(n), n);
    return [...nuevas.values()];
  }, [aImportar, etiquetas]);

  /** El id de cada etiqueta del archivo: las que no existen se crean y las archivadas vuelven a estar activas, como en la app. */
  const prepararEtiquetas = async (): Promise<Map<string, string>> => {
    const usadas = new Map(aImportar.flatMap((f) => f.etiquetas ?? []).map((n) => [claveDeEtiqueta(n), n]));
    const ids = new Map<string, string>();
    if (usadas.size === 0) return ids;
    const hay = (await getJson<{ etiquetas: EtiquetaGuardada[] | null }>("/api/ajustes/catalogos")).etiquetas;
    if (!hay) throw new ApiError(503, {});
    const colores = new Set(hay.map((e) => e.color?.toUpperCase()));
    for (const [clave, nombre] of usadas) {
      const suyas = hay.filter((e) => claveDeEtiqueta(e.nombre) === clave);
      const e = suyas.find((x) => x.activa) ?? suyas[0];
      if (e) {
        if (!e.activa) await guardarEtiqueta(e.id, { activa: true });
        ids.set(clave, e.id);
        continue;
      }
      const color = COLORES_DE_ETIQUETA.find((c) => !colores.has(c)) ?? COLORES_DE_ETIQUETA[0]!;
      colores.add(color);
      ids.set(clave, (await guardarEtiqueta(null, { nombre: [...nombre].slice(0, 60).join(""), color })).id);
    }
    return ids;
  };

  const importar = async () => {
    setAvance({ hechas: 0, total: aImportar.length });
    setPaso("importando");
    let ids: Map<string, string>;
    try {
      ids = await prepararEtiquetas();
    } catch (err) {
      // Nada importado aún: mejor parar que guardar los registros sin sus etiquetas.
      setFin({ creados: 0, yaEstaban: 0, fallidos: 0, corte: motivoDeEscritura(err) });
      return setPaso("hecho");
    }
    const lotes = armarLotes(aImportar, parejas, (n) => ids.get(claveDeEtiqueta(n)));
    let creados = 0;
    let yaEstaban = saldosPuestos.size + (conDuplicados ? 0 : filas.filter((f, i) => !f.error && dup.has(i)).length);
    let fallidos = 0;
    let corte: string | null = null;
    let hechas = 0;
    for (const lote of lotes) {
      let intentos = 0;
      for (;;) {
        try {
          const r = await confirmarLoteDeImportacion(lote);
          creados += r.creados;
          yaEstaban += r.ya_estaban;
          fallidos += r.errores;
          if (r.detenido) corte = r.detenido;
          break;
        } catch (err) {
          intentos += 1;
          // El límite de peticiones y la nube caída se esperan; lo demás corta.
          const status = err instanceof ApiError ? err.status : 0;
          if ((status === 429 || status === 503 || status === 0) && intentos <= 3) {
            await espera(status === 429 ? 20_000 : 3_000 * intentos);
            continue;
          }
          corte = motivoDeEscritura(err);
          break;
        }
      }
      if (corte) break;
      hechas += registrosDe(lote);
      setAvance({ hechas, total: aImportar.length });
    }
    setFin({ creados, yaEstaban, fallidos, corte });
    setPaso("hecho");
  };

  const cerrar = () => {
    if (paso === "importando") return;
    if (paso === "hecho" && fin && fin.creados > 0) onHecho();
    else onClose();
  };

  const cabecera = (
    <div className="det-h">
      <h2 id="imp-titulo" ref={titulo} tabIndex={-1}>
        {paso === "revisar" ? ti.revisarTitulo : paso === "hecho" ? ti.hechoTitulo : ti.titulo}
      </h2>
      <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar} disabled={paso === "importando"}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );

  return (
    <Hoja className="exp-sheet imp-sheet" etiquetadaPor="imp-titulo" onClose={cerrar} inicial={titulo}>
      {cabecera}
      {paso === "archivo" ? (
        <>
          <p className="exp-sub">{ti.intro}</p>
          {activas.length === 0 ? (
            <p className="err" role="alert">
              {ti.errSinCuentas}
            </p>
          ) : (
            <label className={`imp-zona${ocupado ? " ocupada" : ""}`}>
              <FileUp aria-hidden={true} focusable={false} />
              <span className="imp-zona-t">{ocupado ? ti.leyendo : ti.elegir}</span>
              <small>{ti.formatos(IMPORTAR_MAX_FILAS)}</small>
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
          )}
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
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
          {ejemplo ? (
            <p className="exp-sub">
              {(orden === "dmy" ? ti.ordenDmy : ti.ordenMdy)(ejemplo.v, fechaCorta(ejemplo.dia))} {ti.ordenHint}
            </p>
          ) : null}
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
            <button className="btn-p" type="button" onClick={() => void revisar()} disabled={ocupado || mapeo.fecha === undefined || mapeo.importe === undefined || !cuenta}>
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
          {yaImportados > 0 ? (
            <section className="imp-bloque">
              <h3>{ti.dupTitulo(yaImportados)}</h3>
              <p>{ti.dupHint}</p>
              {dup.size > 0 ? (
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
                {conError.slice(0, 5).map((f) => (
                  <li key={f.n}>{textoDeError(f, cuentas)}</li>
                ))}
              </ul>
              {conError.length > 5 ? <p>{ti.masFilas(conError.length - 5)}</p> : null}
            </section>
          ) : null}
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
                      <span>{f.nota || nombreDeSub(cats, f.subcategoria) || ti.sinCat}</span>
                      <small>
                        {fechaCorta(f.fecha)} · {activas.find((c) => c.id === f.cuenta)?.nombre ?? ""}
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

      {paso === "importando" ? (
        <div className="imp-avance" role="status" aria-live="polite">
          <Gota estado="sincronizando" lado={64} mov="gesto" />
          <progress max={avance.total || 1} value={avance.hechas} />
          <p>{ti.importando(avance.hechas, avance.total)}</p>
        </div>
      ) : null}

      {paso === "hecho" && fin ? (
        <>
          <div className="imp-fin" role="status">
            <Gota estado={fin.corte ? "error" : "loHizo"} lado={64} mov="gesto" />
            <p className="imp-hecho">{ti.creados(fin.creados)}</p>
            {fin.yaEstaban > 0 ? <p>{ti.yaEstaban(fin.yaEstaban)}</p> : null}
            {fin.fallidos > 0 ? <p>{ti.fallidos(fin.fallidos)}</p> : null}
          </div>
          {fin.corte ? (
            <p className="err" role="alert">
              {mensajeDeCorte(fin.corte)}
            </p>
          ) : null}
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
