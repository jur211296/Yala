/**
 * «¿No cuadra con tu banco?» del detalle de una cuenta (paridad web 2/9): el conciliador de la app (`ConciliadorView`) en
 * una hoja. Elegir el mes (o el ciclo de la tarjeta) → subir el PDF del banco o pegar su texto → revisar lo que falta, lo
 * que tiene otro monto, lo que está solo en Yala y las cuotas ya registradas → guardar lo marcado directo en la nube.
 *
 * El PDF se lee aquí (`estadoDeCuentaPdf.ts`) y no sale del navegador. El Worker da los registros del período
 * (`/api/conciliador/analizar`), el motor (`conciliadorMotor.ts`, el de la app) los compara, y lo marcado se guarda en
 * lotes (`/api/conciliador/aplicar`). Cada faltante lleva su id desde aquí, así que reintentar no duplica.
 *
 * Lo que se parece sin ser obvio se pregunta («¿Son el mismo gasto?») y no cuenta como falta hasta que la persona contesta. Cada
 * faltante lleva una categoría, sugerida por los comercios ya registrados; sin ella no se registra, como en la app. El monto
 * distinto llega con «Usar el del banco» elegido: se concilia para cuadrar con él (decisión de Jürgen, 29-dic-2026).
 *
 * Una tarjeta en dos monedas se sube una vez: cada moneda se revisa en su pestaña, con su saldo.
 *
 * Sin Yala Pro, una conciliación gratis al mes (YAL-602): la hoja dice si queda, la gasta al ir a enseñar la comparación
 * (`/api/conciliador/usar`; un PDF que no se lee no cuenta) y, si ya se usó en otra, enseña el candado de Pro en lugar de la
 * subida. Pro se activa en el iPhone: la web no vende.
 */
import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { CircleCheck, ClipboardPaste, Equal, EqualNot, FileUp, Gift, Lock, TriangleAlert, X } from "lucide-react";
import { lang, locale, texts } from "../i18n";
import { tConciliador as tz } from "../i18n/areas/conciliador";
import { CandadoProIPhone } from "./CandadoProIPhone/CandadoProIPhone";
import { analizarConciliacion, ApiError, aplicarConciliacion, candadoDelConciliador, motivoDeEscritura, usarConciliacion, type AnalisisDeConciliacion, type Categoria } from "./api";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import { cargarCategorias } from "./categorias";
import {
  avisaSignos,
  claveDePar,
  comparados,
  canonico,
  conciliarLineas,
  contarPreguntas,
  cuadra,
  cuadraSinCambios,
  deshacerUltima,
  esCiclo,
  faltasPorDia,
  lotesDeAplicar,
  responder,
  saldoFinal,
  sugerirSubcategoria,
  type FilaBanco,
  type ParPosible,
  type Periodo,
  type Respuesta,
  type Respuestas,
  type ResultadoLinea,
} from "./conciliadorMotor";
import { leerMovimientos, leerPdf, lineasDeTexto, PdfIlegible, PDF_MAX_BYTES, PDF_MAX_PAGINAS, TEXTO_MAX, type Linea } from "./estadoDeCuentaPdf";
import { esDeuda } from "./cuentaLogica";
import { money } from "./format";
import { Hoja } from "./Hoja";
import "./apuntar/apuntar.css";
import "./calendario.css";
import "./importar.css";
import "./conciliador.css";

const t = texts();

type Paso = "ajustes" | "leyendo" | "otra" | "resultado" | "guardando" | "listo";

const espera = (ms: number) => new Promise((r) => setTimeout(r, ms));
const utc = (d: string) => new Date(Date.UTC(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10))));
const corta = (d: string) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", timeZone: "UTC" }).format(utc(d));
const nombreMes = (d: string) => new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric", timeZone: "UTC" }).format(utc(d));
/** «noviembre de 2026» o, en un ciclo de tarjeta, «21 nov – 20 dic». */
export const etiquetaPeriodo = (p: Periodo) => (esCiclo(p) ? `${corta(p.desde)} – ${corta(p.hasta)}` : nombreMes(p.desde));
/** «1 de febrero»: el día en que vuelve la conciliación gratis. */
const diaLargo = (d: string) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long", timeZone: "UTC" }).format(utc(d));

function mensajeDeCorte(motivo: string): string {
  if (motivo === "reversa" || motivo === "cuenta_en_reversa") return tz.detReversa;
  if (motivo === "apagada" || motivo === "escritura_apagada") return tz.detApagada;
  if (motivo === "permiso" || motivo === "sin_permiso_de_escritura") return tz.detPermiso;
  if (motivo === "requiere_pro") return tz.detPro;
  return tz.detOtro;
}

interface Fin {
  registrados: number;
  corregidos: number;
  fallidos: number;
  corte: string | null;
  lineas: { moneda: string; final: number; banco: number }[];
}

export function HojaConciliar({ cuenta, onClose, onHecho }: { cuenta: string; onClose: () => void; onHecho: () => void }) {
  const [paso, setPaso] = useState<Paso>("ajustes");
  const [analisis, setAnalisis] = useState<AnalisisDeConciliacion | null>(null);
  const [cargando, setCargando] = useState(true);
  const [fallo, setFallo] = useState<string | null>(null);
  const [pedido, setPedido] = useState<{ periodo?: string; n: number }>({ n: 0 });
  const [error, setError] = useState<string | null>(null);
  const [pegando, setPegando] = useState(false);
  const [texto, setTexto] = useState("");
  const [leidas, setLeidas] = useState<FilaBanco[]>([]);
  const [otra, setOtra] = useState<string | null>(null);
  /** La comparación tal como salió; `resultados` le aplica lo contestado, así que deshacer es quitar la respuesta. */
  const [comparado, setComparado] = useState<ResultadoLinea[]>([]);
  const [respuestas, setRespuestas] = useState<Respuestas>(new Map());
  const resultados = useMemo(() => comparado.map((x) => ({ linea: x.linea, resultado: responder(respuestas, x.resultado) })), [comparado, respuestas]);
  const [signos, setSignos] = useState(false);
  const [cats, setCats] = useState<Categoria[] | null>(null);
  /** La subcategoría que la persona eligió para una fila; sin ella, la sugerida. */
  const [elegidas, setElegidas] = useState<ReadonlyMap<number, string>>(new Map());
  const [vista, setVista] = useState(0);
  const [marcadas, setMarcadas] = useState<ReadonlySet<number>>(new Set());
  const [corregidos, setCorregidos] = useState<ReadonlySet<number>>(new Set());
  const [cuotas, setCuotas] = useState<ReadonlySet<number>>(new Set());
  const [verCoinciden, setVerCoinciden] = useState(false);
  const [avance, setAvance] = useState({ hechas: 0, total: 0 });
  const [fin, setFin] = useState<Fin | null>(null);
  /** El candado de Pro: el día en que vuelve la gratis («» si no se sabe), o `null` sin candado. */
  const [candado, setCandado] = useState<string | null>(null);
  const ids = useRef(new Map<number, string>());
  const titulo = useRef<HTMLHeadingElement | null>(null);
  const archivo = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    let vivo = true;
    setCargando(true);
    setFallo(null);
    analizarConciliacion(cuenta, pedido.periodo)
      .then(
        (a) => vivo && setAnalisis(a),
        (err) => {
          if (!vivo) return;
          const vuelve = candadoDelConciliador(err);
          if (vuelve !== null) return setCandado(vuelve);
          setFallo(err instanceof ApiError && (err.status === 403 || err.status === 404) ? tz.errNoPermitido : tz.errCargar);
        },
      )
      .finally(() => vivo && setCargando(false));
    return () => {
      vivo = false;
    };
  }, [cuenta, pedido]);
  useEffect(() => {
    cargarCategorias().then(setCats, () => setCats([]));
  }, []);
  // El foco va al título de cada paso: un lector de pantalla oye dónde está.
  useEffect(() => titulo.current?.focus(), [paso]);

  const periodo = analisis?.periodo ?? null;
  const tarjeta = analisis?.cuenta.tarjeta === true;
  const etiqueta = periodo ? etiquetaPeriodo(periodo) : "";

  /**
   * Gasta la gratis del mes en esta conciliación, si hace falta. `false` si ya era de otra: sale el candado. Un fallo de red
   * no frena: guardar vuelve a pasar por el cupo en el Worker.
   */
  const gastarLaGratis = async (): Promise<boolean> => {
    if (!analisis || analisis.cupo?.acceso !== "gratis") return true;
    try {
      const { cupo } = await usarConciliacion(analisis.cuenta.id, analisis.periodo.desde);
      setAnalisis({ ...analisis, cupo });
      return true;
    } catch (err) {
      const vuelve = candadoDelConciliador(err);
      if (vuelve === null) return true;
      setCandado(vuelve);
      setPaso("ajustes");
      return false;
    }
  };

  const comparar = async (filas: FilaBanco[]) => {
    if (!analisis) return;
    if (!(await gastarLaGratis())) return;
    const r = conciliarLineas(
      filas.map((f) => ({ ...f, aprendida: (analisis.memoria ?? []).find(([n]) => n === canonico(f.crudo))?.[1] ?? null })),
      analisis.lineas.map((l) => ({ linea: { id: l.id, moneda: l.divisa }, yala: l.registros, saldoInicial: l.saldo_inicial, cuotasAnteriores: l.anteriores, previos: l.previos ?? [] })),
      analisis.periodo,
      analisis.pago,
    );
    ids.current = new Map();
    setComparado(r);
    setRespuestas(new Map());
    setElegidas(new Map());
    setVista(Math.max(0, r.findIndex((x) => !cuadraSinCambios(x.resultado))));
    // Como la app: lo que falta sale marcado; las cuotas ya registradas, no; los montos distintos, «Usar el del banco». El de una
    // transferencia o un gasto de grupo no se cambia desde aquí.
    setMarcadas(new Set(r.flatMap((x) => x.resultado.faltan.map((f) => f.id))));
    setCorregidos(new Set(r.flatMap((x) => x.resultado.montoDistinto.filter((m) => !m.yala.fijo).map((m) => m.banco.id))));
    setCuotas(new Set());
    setVerCoinciden(false);
    setPaso("resultado");
  };

  const procesar = (paginas: Linea[][]) => {
    if (!analisis) return;
    const opciones = { periodo: analisis.periodo, tarjeta, mdy: lang() === "en" };
    const { filas } = leerMovimientos(paginas, opciones);
    // El error de signos es de página: en un estado de tres, una al revés no llega al umbral del total.
    setSignos(avisaSignos(tarjeta, paginas.length > 1 ? paginas.map((p) => leerMovimientos([p], opciones).filas.map((f) => f.monto)) : [filas.map((f) => f.monto)]));
    if (filas.length === 0) {
      setPaso("ajustes");
      setPegando(true);
      return setError(tz.errSinMovimientos);
    }
    setLeidas(filas);
    const monedas = analisis.lineas.map((l) => l.divisa);
    const delDoc = filas.map((f) => f.moneda).filter((m): m is string => !!m);
    // Todo en una moneda que la cuenta no tiene: ¿es otra cuenta?
    if (delDoc.length === filas.length && !delDoc.some((m) => monedas.includes(m))) {
      setOtra(delDoc[0]!);
      return setPaso("otra");
    }
    void comparar(filas);
  };

  const leerArchivo = async (f: File) => {
    setError(null);
    if (!/\.pdf$/i.test(f.name) && f.type !== "application/pdf") return setError(tz.errNoPdf);
    if (f.size > PDF_MAX_BYTES) return setError(tz.errGrande);
    setPaso("leyendo");
    try {
      procesar(await leerPdf(new Uint8Array(await f.arrayBuffer()), PDF_MAX_PAGINAS));
    } catch (err) {
      setPaso("ajustes");
      const motivo = err instanceof PdfIlegible ? err.motivo : "no_es_pdf";
      if (motivo !== "no_es_pdf") setPegando(true);
      setError(motivo === "cifrado" ? tz.errCifrado : motivo === "sin_texto" ? tz.errSinTexto : tz.errNoPdf);
    } finally {
      if (archivo.current) archivo.current.value = "";
    }
  };

  const leerTexto = () => {
    setError(null);
    procesar([lineasDeTexto(texto)]);
  };

  const idDe = (b: FilaBanco) => {
    let id = ids.current.get(b.id);
    if (!id) {
      id = crypto.randomUUID();
      ids.current.set(b.id, id);
    }
    return id;
  };

  /** Lo que se guarda como nuevo: lo que falta y está marcado, y las cuotas ya registradas que la persona marca igual. */
  const porRegistrar = (r: ResultadoLinea["resultado"]) => [...r.faltan.filter((f) => marcadas.has(f.id)), ...r.cuotasRegistradas.filter((c) => cuotas.has(c.banco.id)).map((c) => c.banco)];
  const sugeridas = useMemo(() => {
    const lado = new Map((cats ?? []).flatMap((c) => c.subcategorias.filter((s) => !s.oculta && !c.oculta).map((s) => [s.id.toLowerCase(), c.es_ingreso] as const)));
    const out = new Map<number, string>();
    for (const f of leidas) {
      const s = analisis ? sugerirSubcategoria(f, analisis, (id) => lado.get(id) === f.monto > 0) : null;
      if (s) out.set(f.id, s);
    }
    return out;
  }, [cats, leidas, analisis]);
  const subDe = (f: FilaBanco) => elegidas.get(f.id) ?? sugeridas.get(f.id) ?? "";
  const gastos = useMemo(() => (cats ?? []).filter((c) => !c.oculta && !c.es_ingreso), [cats]);
  const ingresos = useMemo(() => (cats ?? []).filter((c) => !c.oculta && c.es_ingreso), [cats]);

  const contestar = (p: ParPosible, v: Respuesta) => aplicarRespuestas(new Map(respuestas).set(claveDePar(p.banco.id, p.yala.id), v));
  /** Lo que entra en «falta» llega marcado y lo que sale deja de estarlo: contestar un cobro puede mover otro. */
  const aplicarRespuestas = (n: Respuestas) => {
    const faltaban = new Set(resultados.flatMap((x) => x.resultado.faltan.map((f) => f.id)));
    const faltan = comparado.flatMap((x) => responder(n, x.resultado).faltan.map((f) => f.id));
    setRespuestas(n);
    setMarcadas((s) => new Set(faltan.filter((id) => s.has(id) || !faltaban.has(id))));
  };

  const marcadasDe = (r: ResultadoLinea["resultado"]) => r.faltan.filter((f) => marcadas.has(f.id)).length + r.cuotasRegistradas.filter((c) => cuotas.has(c.banco.id)).length;
  const finalDe = (r: ResultadoLinea["resultado"]) => saldoFinal(r, { faltan: marcadas, corregidos, cuotas });

  const guardar = async () => {
    const lotes = resultados.flatMap(({ linea, resultado: r }) =>
      lotesDeAplicar(
        linea.id,
        porRegistrar(r),
        [...r.montoDistinto.filter((m) => corregidos.has(m.banco.id)), ...r.coinciden.filter((p) => p.tomaMontoDelBanco)],
        idDe,
        (b) => subDe(b) || null,
        // Cómo escribe el banco cada comercio que ya tenías con otro nombre: la próxima vez coincide solo.
        analisis?.aprende ? r.coinciden.filter((p) => p.otroNombre && p.yala.subcategoria && p.banco.crudo.trim()).map((p) => [idDe(p.banco), p.banco.crudo.trim().slice(0, 120), p.yala.subcategoria!]) : [],
        r.coinciden.flatMap((p): [string, string][] => (p.deshaceAjuste ? [[p.deshaceAjuste, p.yala.id]] : [])),
      ),
    );
    const cambiosDe = (l: (typeof lotes)[number]) => (l.crear?.length ?? 0) + (l.corregir?.length ?? 0) + (l.deshacer?.length ?? 0);
    const total = lotes.reduce((a, l) => a + cambiosDe(l), 0);
    setAvance({ hechas: 0, total });
    setPaso("guardando");
    let registrados = 0;
    let corregidosOk = 0;
    let fallidos = 0;
    let corte: string | null = null;
    let hechas = 0;
    for (const lote of lotes) {
      let intentos = 0;
      for (;;) {
        try {
          const r = await aplicarConciliacion(lote, analisis?.periodo.desde);
          registrados += r.creados + r.ya_estaban;
          corregidosOk += r.corregidos;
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
          corte = candadoDelConciliador(err) !== null ? "requiere_pro" : motivoDeEscritura(err);
          break;
        }
      }
      if (corte) break;
      hechas += cambiosDe(lote);
      setAvance({ hechas, total });
    }
    setFin({
      registrados,
      corregidos: corregidosOk,
      fallidos,
      corte,
      lineas: resultados.map(({ linea, resultado: r }) => ({ moneda: linea.moneda, final: finalDe(r), banco: r.saldoBanco })),
    });
    setPaso("listo");
  };

  const cerrar = () => {
    if (paso === "guardando") return;
    if (paso === "listo" && fin && fin.registrados + fin.corregidos > 0) onHecho();
    else onClose();
  };

  // ─── Lo que se pinta ───────────────────────────────────────────────────────────────────────────────────────

  const r = resultados[vista]?.resultado;
  const totalFaltan = resultados.reduce((a, x) => a + x.resultado.faltan.length, 0);
  const totalMarcadas = resultados.reduce((a, x) => a + marcadasDe(x.resultado), 0);
  const totalCorregidos = resultados.reduce((a, x) => a + x.resultado.montoDistinto.filter((m) => corregidos.has(m.banco.id)).length, 0);
  /** «Sí, es el mismo» por guardar: cambia el monto, deshace un ajuste o enseña el nombre, aunque no quede nada que registrar. */
  const hayIguales = resultados.some((x) => x.resultado.coinciden.some((p) => p.tomaMontoDelBanco || p.deshaceAjuste || (p.otroNombre && p.yala.subcategoria && analisis?.aprende)));
  const sinCategoria = cats === null ? 0 : resultados.reduce((a, x) => a + porRegistrar(x.resultado).filter((f) => !subDe(f)).length, 0);
  const preguntas = r && comparado[vista] ? contarPreguntas(comparado[vista]!.resultado, r, respuestas) : null;
  const todasLasFaltas = resultados.flatMap((x) => x.resultado.faltan.map((f) => f.id));
  const todoCuadra = resultados.length > 0 && resultados.every((x) => cuadraSinCambios(x.resultado));
  const sinRegistros = !!analisis && analisis.lineas.every((l) => l.registros.length === 0);
  const tituloResultado = (() => {
    if (!periodo) return "";
    if (todoCuadra) return esCiclo(periodo) ? tz.okTituloCiclo(corta(periodo.desde), corta(periodo.hasta)) : tz.okTitulo(etiqueta);
    if (sinRegistros && totalFaltan > 0) return esCiclo(periodo) ? tz.vacioTituloCiclo(corta(periodo.desde), corta(periodo.hasta)) : tz.vacioTitulo(etiqueta);
    return tz.faltan(totalFaltan);
  })();
  const tituloDe: Record<Paso, string> = {
    ajustes: tz.titulo,
    leyendo: tz.leyendo,
    otra: tz.otraTitulo,
    resultado: tituloResultado,
    guardando: tz.titulo,
    listo: tz.listo,
  };
  const divisa = resultados[vista]?.linea.moneda ?? analisis?.lineas[0]?.divisa ?? "USD";
  const dinero = (v: number) => money(v, divisa);
  const saltados = resultados.reduce((a, x) => a + x.resultado.otraMoneda.length + x.resultado.fueraDelPeriodo.length, 0);

  const cambiar = (set: ReadonlySet<number>, id: number, si: boolean) => {
    const n = new Set(set);
    if (si) n.add(id);
    else n.delete(id);
    return n;
  };

  return (
    <Hoja className="exp-sheet imp-sheet con-sheet" etiquetadaPor="con-titulo" onClose={cerrar} inicial={titulo}>
      <div className="det-h">
        <h2 id="con-titulo" ref={titulo} tabIndex={-1}>
          {tituloDe[paso]}
        </h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar} disabled={paso === "guardando"}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>

      {paso === "ajustes" && candado !== null ? <Candado vuelve={candado} onCerrar={cerrar} /> : null}

      {paso === "ajustes" && candado === null ? (
        <>
          <p className="exp-sub">{analisis?.ciclo ? tz.cuerpoCiclo : tz.cuerpoMes}</p>
          {analisis?.cupo?.acceso === "gratis" || analisis?.cupo?.acceso === "esta" ? (
            <p className="con-regalo">
              <Gift aria-hidden={true} focusable={false} />
              <span>
                <b>{tz.regaloTag}</b> {analisis.cupo.acceso === "esta" ? tz.regaloEsta : tz.regaloMes}
              </span>
            </p>
          ) : null}
          {fallo ? (
            <div className="imp-bloque" role="alert">
              <p>{fallo}</p>
              {fallo === tz.errCargar ? (
                <button className="btn-s" type="button" onClick={() => setPedido((p) => ({ ...p, n: p.n + 1 }))}>
                  {tz.reintentar}
                </button>
              ) : null}
            </div>
          ) : null}
          {analisis ? (
            <>
              <label className="fld">
                <span>{analisis.ciclo ? tz.ciclo : tz.mes}</span>
                <select value={analisis.periodo.desde} disabled={cargando} onChange={(e) => setPedido((p) => ({ periodo: e.target.value, n: p.n + 1 }))}>
                  {(analisis.periodos.some((p) => p.desde === analisis.periodo.desde) ? analisis.periodos : [analisis.periodo, ...analisis.periodos]).map((p) => (
                    <option key={p.desde} value={p.desde}>
                      {etiquetaPeriodo(p)}
                    </option>
                  ))}
                </select>
              </label>
              <label className={`imp-zona${cargando ? " ocupada" : ""}`}>
                <FileUp aria-hidden={true} focusable={false} />
                <span className="imp-zona-t">{tz.pdf}</span>
                <small>{tz.pdfSub(PDF_MAX_PAGINAS)}</small>
                <input
                  ref={archivo}
                  type="file"
                  accept=".pdf,application/pdf"
                  disabled={cargando}
                  onChange={(e) => {
                    const f = e.target.files?.[0];
                    if (f) void leerArchivo(f);
                  }}
                />
              </label>
              {pegando ? (
                <div className="con-pegar">
                  <label className="fld">
                    <span>{tz.pegar}</span>
                    <textarea rows={6} value={texto} maxLength={TEXTO_MAX} onChange={(e) => setTexto(e.target.value)} placeholder={tz.pegarHint} />
                  </label>
                  <button className="btn-p" type="button" onClick={leerTexto} disabled={cargando || texto.trim().length === 0}>
                    {tz.comparar}
                  </button>
                </div>
              ) : (
                <button className="btn-s con-pegar-abrir" type="button" onClick={() => setPegando(true)}>
                  <ClipboardPaste aria-hidden={true} focusable={false} />
                  {tz.pegar}
                </button>
              )}
              <p className="exp-sub con-privado">{tz.privacidad}</p>
            </>
          ) : !fallo ? (
            <div aria-busy="true">
              <div className="skel" style={{ width: "60%" }} />
              <div className="skel" style={{ height: 90 }} />
            </div>
          ) : null}
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
        </>
      ) : null}

      {paso === "leyendo" ? (
        <div className="imp-avance" role="status" aria-live="polite">
          <progress />
          <p>{tz.comparando(etiqueta)}</p>
        </div>
      ) : null}

      {paso === "otra" && analisis && otra ? (
        <>
          <p className="exp-sub">{tz.otraCuerpo(otra, analisis.cuenta.nombre, analisis.lineas[0]!.divisa)}</p>
          <div className="imp-pie">
            <button className="btn-s" type="button" onClick={() => setPaso("ajustes")}>
              {tz.otraCambiar}
            </button>
            <button className="btn-p" type="button" onClick={() => void comparar(leidas.map((f) => ({ ...f, moneda: null })))}>
              {tz.otraSeguir}
            </button>
          </div>
        </>
      ) : null}

      {paso === "resultado" && r && periodo ? (
        <>
          <p className="exp-sub" aria-live="polite">
            {tz.leidos(leidas.length)} · {todoCuadra ? tz.okCuerpo(comparados(r)) : sinRegistros && totalFaltan > 0 ? tz.vacioCuerpo(totalFaltan) : tz.resumen(r.coinciden.length, r.montoDistinto.length, r.soloEnYala.length)}
          </p>
          {resultados.length > 1 ? (
            <div className="seg con-seg" role="group" aria-label={tz.moneda} style={{ gridTemplateColumns: `repeat(${resultados.length}, 1fr)` }}>
              {resultados.map((x, i) => (
                <button key={x.linea.id} type="button" aria-pressed={i === vista} onClick={() => setVista(i)}>
                  {cuadraSinCambios(x.resultado) ? tz.monedaOk(x.linea.moneda) : tz.monedaPendiente(x.linea.moneda, x.resultado.faltan.length + x.resultado.montoDistinto.length + x.resultado.posibles.length)}
                </button>
              ))}
            </div>
          ) : null}

          {signos ? (
            <div className="con-signos" role="note">
              <TriangleAlert aria-hidden={true} focusable={false} />
              <div>
                <b>{tz.signosTitulo}</b>
                <p>{tz.signosTexto}</p>
              </div>
            </div>
          ) : null}

          {preguntas && preguntas.total > 0 ? (
            <MismoGasto
              par={r.posibles[0]}
              preguntas={preguntas}
              divisa={divisa}
              categoria={(id) => nombreDeSub(cats, id)}
              onResponder={contestar}
              onDeshacer={() => comparado[vista] && aplicarRespuestas(deshacerUltima(comparado[vista]!.resultado, respuestas))}
            />
          ) : null}

          {r.faltan.length > 0 ? (
            <Seccion
              titulo={tz.secFaltan}
              accion={
                // Vale para todas las monedas, como en la app.
                <button className="con-link" type="button" onClick={() => setMarcadas(new Set(todasLasFaltas.every((id) => marcadas.has(id)) ? [] : todasLasFaltas))}>
                  {todasLasFaltas.every((id) => marcadas.has(id)) ? tz.quitarTodos : tz.marcarTodos}
                </button>
              }
            >
              {faltasPorDia(r.faltan).map((d) => (
                <li key={d.dia} className="con-dia">
                  <div className="con-dia-h">
                    <h4>{corta(d.dia)}</h4>
                    <span>{money(d.total, divisa, { sign: d.total > 0 })}</span>
                  </div>
                  <ul className="imp-filas">
                    {d.filas.map((f) => (
                      <li key={f.id} className={marcadas.has(f.id) && cats && !subDe(f) ? "con-sin-cat" : undefined}>
                        <label className="con-fila">
                          <input type="checkbox" checked={marcadas.has(f.id)} onChange={(e) => setMarcadas((s) => cambiar(s, f.id, e.target.checked))} aria-label={tz.marcar(f.nombre)} />
                          <span className="imp-f-t">
                            <span>{f.nombre}</span>
                            {f.crudo && f.crudo !== f.nombre ? <small>{f.crudo}</small> : null}
                          </span>
                          <span className={f.monto < 0 ? "imp-f-m" : "imp-f-m ing"}>{money(f.monto, divisa, { sign: f.monto > 0 })}</span>
                        </label>
                        {marcadas.has(f.id) ? <Categorizar fila={f} valor={subDe(f)} grupos={f.monto < 0 ? gastos : ingresos} cargando={cats === null} onCambio={(id) => setElegidas((m) => new Map(m).set(f.id, id))} /> : null}
                      </li>
                    ))}
                  </ul>
                </li>
              ))}
            </Seccion>
          ) : null}

          {r.cuotasRegistradas.length > 0 ? (
            <Seccion titulo={tz.cuotasSeccion(r.cuotasRegistradas.length)}>
              {r.cuotasRegistradas.map((c) => (
                <li key={c.banco.id}>
                  <label className="con-fila">
                    <input type="checkbox" checked={cuotas.has(c.banco.id)} onChange={(e) => setCuotas((s) => cambiar(s, c.banco.id, e.target.checked))} aria-label={tz.marcar(c.banco.nombre)} />
                    <span className="imp-f-t">
                      <span>{c.numero !== null ? tz.cuotaMarca(c.numero, c.de, c.compra.nombre || c.banco.nombre) : tz.cuotaSinNumero(c.de, c.compra.nombre || c.banco.nombre)}</span>
                      <small className="con-aviso">{tz.cuotaAviso}</small>
                    </span>
                    <span className="imp-f-m">{dinero(c.banco.monto)}</span>
                  </label>
                  {cuotas.has(c.banco.id) ? (
                    <Categorizar fila={c.banco} valor={subDe(c.banco)} grupos={gastos} cargando={cats === null} onCambio={(id) => setElegidas((m) => new Map(m).set(c.banco.id, id))} />
                  ) : null}
                </li>
              ))}
            </Seccion>
          ) : null}

          {r.montoDistinto.length > 0 ? (
            <Seccion titulo={tz.secMonto}>
              {r.montoDistinto.map((m) => (
                <li key={m.banco.id} className="con-monto">
                  <span className="imp-f-t">
                    <span>{m.yala.nombre || m.banco.nombre}</span>
                    <small>
                      {corta(m.banco.dia)} · {tz.montoDetalle(dinero(m.yala.monto), dinero(m.banco.monto))}
                    </small>
                  </span>
                  <div className="seg con-elegir" role="group" aria-label={m.yala.nombre || m.banco.nombre}>
                    <button type="button" disabled={m.yala.fijo === true} aria-pressed={corregidos.has(m.banco.id)} onClick={() => setCorregidos((s) => cambiar(s, m.banco.id, true))}>
                      {tz.usarBanco}
                    </button>
                    <button type="button" aria-pressed={!corregidos.has(m.banco.id)} onClick={() => setCorregidos((s) => cambiar(s, m.banco.id, false))}>
                      {tz.dejarMio}
                    </button>
                  </div>
                  {m.yala.fijo ? <small className="con-nota">{tz.montoFijo}</small> : null}
                </li>
              ))}
            </Seccion>
          ) : null}

          {r.soloEnYala.length > 0 ? (
            <Seccion titulo={tz.secSolo}>
              {r.soloEnYala.map((y) => (
                <li key={y.id}>
                  <span className="imp-f-t">
                    <span>{y.nombre || "—"}</span>
                    <small>{tz.soloDetalle(corta(y.dia))}</small>
                  </span>
                  <span className={y.monto < 0 ? "imp-f-m" : "imp-f-m ing"}>{money(y.monto, divisa, { sign: y.monto > 0 })}</span>
                </li>
              ))}
            </Seccion>
          ) : null}

          {r.coinciden.length > 0 ? (
            <Seccion
              titulo={tz.secCoinciden(r.coinciden.length)}
              accion={
                <button className="con-link" type="button" aria-expanded={verCoinciden} onClick={() => setVerCoinciden((v) => !v)}>
                  {verCoinciden ? tz.ocultar : tz.ver}
                </button>
              }
            >
              {verCoinciden
                ? r.coinciden.map((p) => (
                    <li key={p.banco.id}>
                      <span className="imp-f-t">
                        <span>
                          {p.yala.nombre || p.banco.nombre}
                          {p.otroNombre ? <em className="con-tag">{tz.otroNombre}</em> : null}
                        </span>
                        <small>
                          {corta(p.banco.dia)} · {tz.banco(p.banco.crudo || p.banco.nombre)}
                        </small>
                      </span>
                      <span className="imp-f-m">{dinero(p.enCuotas || (p.yala.fijo && !p.tomaMontoDelBanco) ? p.yala.monto : p.banco.monto)}</span>
                    </li>
                  ))
                : null}
            </Seccion>
          ) : null}
          {verCoinciden && r.coinciden.some((p) => p.otroNombre) ? <p className="exp-sub">{analisis?.aprende ? tz.notaRecordara : tz.notaCoinciden}</p> : null}

          {saltados > 0 ? <p className="exp-sub">{esCiclo(periodo) ? tz.saltadosCiclo(saltados) : tz.saltadosMes(saltados)}</p> : null}
          {analisis?.truncado ? <p className="note-y">{t.est.incompleto}</p> : null}

          <Saldo final={finalDe(r)} banco={r.saldoBanco} divisa={divisa} tarjeta={tarjeta} />
          {sinCategoria > 0 ? (
            <p className="exp-sub imp-aviso" role="status">
              {tz.faltaCategoria}
            </p>
          ) : null}

          <div className="imp-pie">
            <button className="btn-s" type="button" onClick={() => setPaso("ajustes")}>
              {tz.atras}
            </button>
            <button className="btn-p" type="button" onClick={() => void guardar()} disabled={sinCategoria > 0 || cats === null || (totalMarcadas + totalCorregidos === 0 && !hayIguales)}>
              {totalMarcadas > 0 ? tz.registrar(totalMarcadas, totalFaltan) : tz.aplicar}
            </button>
          </div>
        </>
      ) : null}

      {paso === "guardando" ? (
        <div className="imp-avance" role="status" aria-live="polite">
          <progress max={avance.total || 1} value={avance.hechas} />
          <p>{tz.guardando(avance.hechas, avance.total)}</p>
        </div>
      ) : null}

      {paso === "listo" && fin && analisis ? (
        <>
          <div className="imp-bloque" role="status">
            {fin.lineas.length === 1 ? (
              <p className="imp-hecho">{cuadra(fin.lineas[0]!.final, fin.lineas[0]!.banco) ? tz.doneOk(analisis.cuenta.nombre) : tz.doneOff(money(Math.abs(fin.lineas[0]!.final - fin.lineas[0]!.banco), fin.lineas[0]!.moneda))}</p>
            ) : (
              fin.lineas.map((l) => (
                <p key={l.moneda} className="imp-hecho">
                  {cuadra(l.final, l.banco) ? tz.doneLineaOk(l.moneda) : tz.doneLineaOff(l.moneda, money(Math.abs(l.final - l.banco), l.moneda))}
                </p>
              ))
            )}
            {fin.registrados > 0 ? <p>{tz.registrados(fin.registrados, analisis.cuenta.nombre)}</p> : null}
            {fin.corregidos > 0 ? <p>{tz.montos(fin.corregidos)}</p> : null}
            {fin.fallidos > 0 ? <p>{tz.fallidos(fin.fallidos)}</p> : null}
            {fin.lineas.length === 1 ? <p>{tz.saldoEnYala(money(fin.lineas[0]!.final, fin.lineas[0]!.moneda))}</p> : null}
          </div>
          {fin.corte ? (
            <p className="err" role="alert">
              {mensajeDeCorte(fin.corte)}
            </p>
          ) : null}
          <button className="btn-p" type="button" onClick={cerrar}>
            {tz.listo}
          </button>
        </>
      ) : null}
    </Hoja>
  );
}

const nombreDeSub = (cats: readonly Categoria[] | null, id: string | null | undefined): string | null =>
  (id && (cats ?? []).flatMap((c) => c.subcategorias).find((s) => s.id.toLowerCase() === id)?.nombre) || null;

/** La categoría de una fila que se va a registrar, con el selector de «Nuevo registro». En ámbar mientras falte. */
function Categorizar({ fila, valor, grupos, cargando, onCambio }: { fila: FilaBanco; valor: string; grupos: readonly Categoria[]; cargando: boolean; onCambio: (id: string) => void }) {
  return (
    <div className="con-cat" role="group" aria-label={`${tz.eligeCategoria} · ${fila.nombre}`}>
      <SelectorCategoria grupos={grupos} valor={valor} onCambio={onCambio} deshabilitado={cargando} ninguna={tz.eligeCategoria} />
    </div>
  );
}

/** Por qué se pregunta, dicho con las dos filas (`ConciliadorMismoGastoView.motivo`). */
function porQue(p: ParPosible, divisa: string): string {
  const m = p.motivo;
  const ajuste = p.previo && p.yala.ajuste_cierre ? ` ${tz.corrigeAjuste}` : "";
  if (m.deMas === 0) return (m.intermediario ? tz.porIntermediario : m.dias > 0 ? tz.porDias(m.dias) : tz.mismoDia) + ajuste;
  const x = money(Math.abs(m.deMas), divisa);
  const porque = p.banco.monto > 0 ? tz.montoVaria(x) : m.deMas > 0 ? (m.otroNombre ? tz.cobroMasOtro(x) : tz.cobroMas(x)) : m.otroNombre ? tz.cobroMenosOtro(x) : tz.cobroMenos(x);
  // El monto de una transferencia o de un gasto de grupo no se toca: no se promete.
  return `${porque} ${p.yala.fijo ? tz.montoFijo : tz.quedaEn(money(Math.abs(p.banco.monto), divisa))}`;
}

/** «¿Son el mismo gasto?»: un par cada vez, lado a lado, con deshacer. Todo contestado, queda el resumen. */
function MismoGasto({
  par,
  preguntas,
  divisa,
  categoria,
  onResponder,
  onDeshacer,
}: {
  par: ParPosible | undefined;
  preguntas: ReturnType<typeof contarPreguntas>;
  divisa: string;
  categoria: (id: string | null | undefined) => string | null;
  onResponder: (p: ParPosible, v: Respuesta) => void;
  onDeshacer: () => void;
}) {
  const deshacer = (
    <button className="con-link" type="button" onClick={onDeshacer}>
      {tz.deshacer}
    </button>
  );
  if (!par) {
    const partes = [preguntas.iguales > 0 ? tz.eranElMismo(preguntas.iguales) : "", preguntas.aparte > 0 ? tz.vanAparte(preguntas.aparte) : ""].filter(Boolean);
    return (
      <section className="imp-bloque con-mismo-fin" role="status">
        <CircleCheck aria-hidden={true} focusable={false} />
        <span>{partes.join(" · ")}</span>
        {deshacer}
      </section>
    );
  }
  const varia = par.motivo.deMas !== 0;
  const cat = categoria(par.yala.subcategoria);
  const lado = (rotulo: string, nombre: string, detalle: string, monto: number) => (
    <div className="con-lado">
      <small>{rotulo}</small>
      <b>{nombre}</b>
      <small>{detalle}</small>
      <span className={varia ? "imp-f-m con-varia" : "imp-f-m"}>{money(monto, divisa, { sign: monto > 0 })}</span>
    </div>
  );
  const Nudo = varia ? EqualNot : Equal;
  return (
    <section className="imp-bloque con-bloque con-mismo" aria-live="polite">
      <div className="con-cab">
        <h3>{par.banco.monto > 0 ? tz.mismoIngreso : tz.mismoGasto}</h3>
        <span className="con-mismo-cuenta">
          {preguntas.contestadas > 0 ? deshacer : null}
          {preguntas.total > 1 ? <small>{tz.mismoCuenta(preguntas.contestadas + 1, preguntas.total)}</small> : null}
        </span>
      </div>
      <div className="con-lados">
        {lado(tz.enElBanco, par.banco.crudo || par.banco.nombre, corta(par.banco.dia), par.banco.monto)}
        <span className="con-nudo" aria-hidden="true">
          <Nudo focusable={false} />
        </span>
        {lado(tz.enYala, par.yala.nombre || "—", cat && cat !== par.yala.nombre ? `${corta(par.yala.dia)} · ${cat}` : corta(par.yala.dia), par.yala.monto)}
      </div>
      <p>{porQue(par, divisa)}</p>
      <div className="con-mismo-b">
        <button className="btn-p" type="button" onClick={() => onResponder(par, "mismo")}>
          {tz.mismoSi}
        </button>
        <button className="btn-s" type="button" onClick={() => onResponder(par, "aparte")}>
          {tz.mismoNo}
        </button>
      </div>
    </section>
  );
}

/** El candado de Yala Pro: la gratis del mes ya se usó en otra conciliación. */
function Candado({ vuelve, onCerrar }: { vuelve: string; onCerrar: () => void }) {
  return (
    <div className="con-candado" role="status">
      <span className="con-candado-i">
        <Lock aria-hidden={true} focusable={false} />
      </span>
      <h3>{tz.proTitulo}</h3>
      <p>{tz.proCuerpo}</p>
      <ul>
        <li>{tz.proBeneficio}</li>
        {vuelve ? <li>{tz.proVuelve(diaLargo(vuelve))}</li> : null}
      </ul>
      <p className="con-candado-nota">{tz.proIphone}</p>
      <CandadoProIPhone onCerrar={onCerrar} />
    </div>
  );
}

function Seccion({ titulo, accion, children }: { titulo: string; accion?: ReactNode; children: ReactNode }) {
  return (
    <section className="imp-bloque con-bloque">
      <div className="con-cab">
        <h3>{titulo}</h3>
        {accion}
      </div>
      <ul className="imp-filas">{children}</ul>
    </section>
  );
}

/** «Tu saldo terminaría en» (en una tarjeta, la deuda), lo que dice el banco y si cuadra. */
function Saldo({ final, banco, divisa, tarjeta: esTarjeta }: { final: number; banco: number; divisa: string; tarjeta: boolean }) {
  const ok = cuadra(final, banco);
  // La deuda va en positivo, como en la app. Con saldo a favor no hay deuda: es un saldo (CTA-13).
  const tarjeta = esTarjeta && esDeuda(final);
  const ver = (v: number) => money(tarjeta ? Math.abs(v) : v, divisa);
  return (
    <div className={`con-saldo${ok ? " ok" : ""}`} aria-live="polite">
      <span>{tarjeta ? tz.deuda : tz.saldo}</span>
      <b>{ver(final)}</b>
      <small>
        {tz.bancoDice(ver(banco))} · <strong>{ok ? tz.cuadra : tz.aDe(money(Math.abs(final - banco), divisa))}</strong>
      </small>
    </div>
  );
}
