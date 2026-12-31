/**
 * «¿No cuadra con tu banco?» del detalle de una cuenta (paridad web 2/9): el conciliador de la app (`ConciliadorView`) en
 * una hoja. Elegir el mes (o el ciclo de la tarjeta) → subir el PDF del banco o pegar su texto → revisar lo que falta, lo
 * que tiene otro monto, lo que está solo en Yala y las cuotas ya registradas → guardar lo marcado directo en la nube.
 *
 * Un PDF con texto se lee aquí (`estadoDeCuentaPdf.ts`), también con contraseña, y no sale del navegador. Las fotos y los escaneados
 * los lee la IA, con el permiso de la captura (`lecturaConIA.ts`): hasta 10 por vez, y si alguna no se lee, se dice antes de comparar.
 * No se igualan con el iPhone los topes de páginas (60 con texto aquí) ni el texto de privacidad: son lecturas distintas (CTA-17).
 * El Worker da los registros del período
 * (`/api/conciliador/analizar`), el motor (`conciliadorMotor.ts`, el de la app) los compara, y lo marcado se guarda en
 * lotes (`/api/conciliador/aplicar`). Cada faltante lleva su id desde aquí, así que reintentar no duplica.
 *
 * Lo que se parece sin ser obvio se pregunta («¿Son el mismo gasto?») y no cuenta como falta hasta que la persona contesta. Cada
 * faltante lleva una categoría, sugerida por los comercios ya registrados; sin ella no se registra, como en la app. El monto
 * distinto llega con «Usar el del banco» elegido: se concilia para cuadrar con él (decisión de Jürgen, 29-dic-2026).
 *
 * Las compras en cuotas van en tarjetas (`ConciliadorPiezas.tsx`). Tocar el nombre de una fila la corrige antes de registrarla. Lo
 * marcado se registra o se deja en la Bandeja; lo que está solo en Yala se puede mover a otra cuenta de su moneda; y al terminar, si no
 * cuadra, se ofrece ajustar el saldo, moneda por moneda.
 *
 * Una tarjeta en dos monedas se sube una vez: cada moneda se revisa en su pestaña, con su saldo.
 *
 * Sin Yala Pro, una conciliación gratis al mes (YAL-602): la hoja dice si queda, la gasta al ir a enseñar la comparación
 * (`/api/conciliador/usar`; un PDF que no se lee no cuenta) y, si ya se usó en otra, enseña el candado de Pro en lugar de la
 * subida. Pro se activa en el iPhone: la web no vende.
 */
import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { CircleCheck, ClipboardPaste, Equal, EqualNot, FileUp, Gift, Images, Lock, TriangleAlert, X } from "lucide-react";
import { lang, locale, texts } from "../i18n";
import { tConciliador as tz } from "../i18n/areas/conciliador";
import { CandadoProIPhone } from "./CandadoProIPhone/CandadoProIPhone";
import { analizarConciliacion, ApiError, aplicarConciliacion, candadoDelConciliador, estadoDeCaptura, motivoDeEscritura, paginaDeEstado, usarConciliacion, type AnalisisDeConciliacion, type Categoria, type EstadoCaptura } from "./api";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import { cargarCategorias } from "./categorias";
import { BotonDeEditar, HojaEditarFila, TarjetaDelGasto, TarjetaQueFalta, type Edicion } from "./ConciliadorPiezas";
import { cuotaConFechaDeCompra, filasDeLaLectura, separar, type CompraPropuesta } from "./conciliadorCuotas";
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
  lotesDeCuotasYBandeja,
  notaDe,
  resultadoVisto,
  saldoDelBanco,
  saldoFinal,
  sugerirSubcategoria,
  type Elegido,
  type FilaBanco,
  type ParPosible,
  type Periodo,
  type Respuesta,
  type Respuestas,
  type ResultadoLinea,
} from "./conciliadorMotor";
import { esDeuda } from "./cuentaLogica";
import { leerMovimientos, esEscaneo, leerPdfConHuecos, lineasDeTexto, paginasEscaneadas, PdfIlegible, PDF_MAX_BYTES, PDF_MAX_PAGINAS, TEXTO_MAX, type Linea } from "./estadoDeCuentaPdf";
import { money } from "./format";
import { Hoja } from "./Hoja";
import { fotoDePagina } from "./fotoDePagina";
import { juntarPaginas, leerFotos, PAGINAS_CON_IA, type Foto, type Pagina } from "./lecturaConIA";
import { usePermiso } from "./yala-ia/Permiso";
import "./apuntar/apuntar.css";
import "./calendario.css";
import "./importar.css";
import "./conciliador.css";

const t = texts();

type Paso = "ajustes" | "clave" | "leyendo" | "paginas" | "otra" | "resultado" | "guardando" | "listo";

/** Las fotos o páginas que lee la IA. */
interface ConIA {
  fotos: Foto[];
  /** El número de cada una en el documento. */
  numeros: number[];
  paginas: Pagina<EstadoCaptura>[];
  /** Hubo más de las que entran en una vez. */
  fuera: boolean;
  /** Lo que ya se leyó en el navegador, si el PDF mezcla páginas con texto y escaneadas. */
  deTexto: FilaBanco[];
}
const incompleta = (c: ConIA | null) => c !== null && (c.fuera || c.paginas.some((p) => !p.ok));

/** Lo que le pasaría igual a las demás páginas: no se piden. */
const CORTA_LA_LECTURA: ReadonlySet<EstadoCaptura> = new Set(["permiso", "pro", "prueba", "dia", "rafaga", "no_disponible"]);
const VACIO: ReadonlySet<number> = new Set();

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
  enBandeja: number;
  corregidos: number;
  convertidos: number;
  movidos: number;
  fallidos: number;
  corte: string | null;
  /** Hay cuotas con interés: los apunta el iPhone. */
  conInteres: boolean;
  lineas: { id: string; moneda: string; final: number; banco: number; ajuste: "se_ofrece" | "ajustando" | "ajustado" | "no" }[];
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
  /** «No es esta»: los gastos que la persona dijo que no son la compra de esa cuota. */
  const [separadas, setSeparadas] = useState<ReadonlySet<number>>(VACIO);
  /** Las cuotas que entran con su compra completa. */
  const [completas, setCompletas] = useState<ReadonlySet<number>>(VACIO);
  /** Los gastos que pasan a cuotas, y los que la persona ya reconoció al preguntarle. */
  const [convertidos, setConvertidos] = useState<ReadonlySet<number>>(VACIO);
  const [reconocidas, setReconocidas] = useState<ReadonlySet<number>>(VACIO);
  const resultados = useMemo(() => comparado.map((x) => ({ linea: x.linea, resultado: resultadoVisto(x.resultado, { separadas, respuestas, completas }) })), [comparado, separadas, respuestas, completas]);
  /** Lo que la persona corrigió de una fila. La categoría va en `elegidas`. */
  const [ediciones, setEdiciones] = useState<ReadonlyMap<number, Partial<Omit<Edicion, "subcategoria">>>>(new Map());
  const [editando, setEditando] = useState<FilaBanco | null>(null);
  /** Los registros de «solo en Yala» que se van a otra cuenta. */
  const [movidos, setMovidos] = useState<ReadonlyMap<string, string>>(new Map());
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
  const idsDeAjuste = useRef(new Map<string, string>());
  const [conIA, setConIA] = useState<ConIA | null>(null);
  const [leyendo, setLeyendo] = useState<{ pagina: number; de: number } | null>(null);
  /** El PDF que espera su contraseña. Ni él ni ella salen de aquí. */
  const [cerrado, setCerrado] = useState<Uint8Array | null>(null);
  const [clave, setClave] = useState("");
  const campoClave = useRef<HTMLInputElement | null>(null);
  const permiso = usePermiso("captura");
  const titulo = useRef<HTMLHeadingElement | null>(null);
  const archivo = useRef<HTMLInputElement | null>(null);
  const fotos = useRef<HTMLInputElement | null>(null);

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
  // El foco va al título de cada paso: un lector de pantalla oye dónde está. Al pedir la contraseña, a su campo.
  useEffect(() => (paso === "clave" ? campoClave : titulo).current?.focus(), [paso]);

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
      analisis.lineas.map((l) => ({ linea: { id: l.id, moneda: l.divisa }, yala: l.registros, saldoInicial: l.saldo_inicial, cuotasAnteriores: l.anteriores, previos: l.previos ?? [], ...(l.contexto ? { contexto: l.contexto } : {}) })),
      analisis.periodo,
      analisis.pago,
    );
    ids.current = new Map();
    idsDeAjuste.current = new Map();
    setComparado(r);
    setRespuestas(new Map());
    setSeparadas(VACIO);
    // Como la app: una compra que no contaría nada dos veces entra completa, y un gasto que es seguro esa compra pasa a cuotas.
    setCompletas(new Set(r.flatMap((x) => sinAviso(x.resultado))));
    setConvertidos(new Set(r.flatMap((x) => x.resultado.convertibles.filter((c) => c.segura).map((c) => c.banco.id))));
    setReconocidas(VACIO);
    setEdiciones(new Map());
    setEditando(null);
    setMovidos(new Map());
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

  /** `sinFilas`: qué hacer si no hay ningún movimiento, en vez de decirlo. */
  const procesar = (paginas: Linea[][], sinFilas?: () => void, huecos?: (filas: FilaBanco[]) => void) => {
    if (!analisis) return;
    setConIA(null);
    const opciones = { periodo: analisis.periodo, tarjeta, mdy: lang() === "en" };
    const { filas: leidasDelTexto } = leerMovimientos(paginas, opciones);
    // Algunos bancos fechan «CUOTA 03/12» el día de la compra: es una cuota de este período.
    const filas = tarjeta ? leidasDelTexto.map((f) => ({ f, cuota: cuotaConFechaDeCompra(f, analisis.periodo) })).map(({ f, cuota }) => (cuota ? { ...f, dia: analisis.periodo.hasta, cuota } : f)) : leidasDelTexto;
    // El error de signos es de página: en un estado de tres, una al revés no llega al umbral del total.
    setSignos(avisaSignos(tarjeta, paginas.length > 1 ? paginas.map((p) => leerMovimientos([p], opciones).filas.map((f) => f.monto)) : [filas.map((f) => f.monto)]));
    if (filas.length === 0 && sinFilas) return sinFilas();
    if (huecos) return huecos(filas);
    seguirCon(filas);
  };

  const seguirCon = (filas: FilaBanco[]) => {
    if (!analisis) return;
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

  /** Abre el PDF, con su contraseña si la tiene. El que es una imagen escaneada pasa a la IA. */
  const abrirPdf = async (bytes: Uint8Array, contrasena?: string) => {
    setError(null);
    setLeyendo(null);
    setPaso("leyendo");
    try {
      const { paginas, sinLeer } = await leerPdfConHuecos(bytes, PDF_MAX_PAGINAS, contrasena);
      setCerrado(null);
      // Un escaneado puede llevar unas pocas letras encima: si no trae movimientos, se mira como imagen.
      procesar(paginas, () => void leerEscaneado(bytes, contrasena, sinLeer), sinLeer.length > 0 ? (filas) => void avisarHuecos(bytes, sinLeer, filas, contrasena) : undefined);
    } catch (err) {
      const motivo = err instanceof PdfIlegible ? err.motivo : "no_es_pdf";
      if (motivo === "cifrado" || motivo === "clave_incorrecta") {
        setCerrado(bytes);
        setPaso("clave");
        return setError(motivo === "cifrado" ? null : tz.claveMal);
      }
      setCerrado(null);
      if (motivo === "sin_texto") return leerEscaneado(bytes, contrasena);
      setPaso("ajustes");
      if (motivo === "cifrado_raro") setPegando(true);
      setError(motivo === "cifrado_raro" ? tz.errCifrado : tz.errNoPdf);
    } finally {
      setClave("");
    }
  };

  /** El PDF tiene texto, pero no en todas sus páginas: se dice cuáles faltan, y las escaneadas se pueden leer con la IA. */
  const avisarHuecos = async (bytes: Uint8Array, sinLeer: number[], deTexto: FilaBanco[], contrasena?: string) => {
    const listas: Foto[] = [];
    const escaneadas = await paginasEscaneadas(bytes, PDF_MAX_PAGINAS, contrasena, sinLeer).catch(() => null);
    for (const n of sinLeer) {
      const p = listas.length < PAGINAS_CON_IA ? escaneadas?.paginas.find((x) => x.numero === n) : undefined;
      listas.push(p && esEscaneo(p) ? await fotoDePagina(p) : null);
    }
    setConIA({ fotos: listas, numeros: sinLeer, paginas: listas.map(() => ({ ok: false, error: null })), fuera: false, deTexto });
    setPaso("paginas");
  };

  /** `sinLeer`: el PDF tenía texto, pero ningún movimiento. Van sus escaneos, y las que no se abren cuentan como no leídas. */
  const leerEscaneado = async (bytes: Uint8Array, contrasena?: string, sinLeer?: readonly number[]) => {
    let total = 0;
    const listas: Foto[] = [];
    const numeros: number[] = [];
    try {
      const escaneado = await paginasEscaneadas(bytes, PAGINAS_CON_IA, contrasena);
      total = escaneado.total;
      for (const p of escaneado.paginas) {
        const vale = !sinLeer || esEscaneo(p);
        if (!vale && !sinLeer.includes(p.numero)) continue;
        listas.push(vale ? await fotoDePagina(p) : null);
        numeros.push(p.numero);
      }
    } catch {
      // Sin imágenes que enseñar: se dice abajo.
    }
    setPaso("ajustes");
    if (!listas.some(Boolean)) {
      setPegando(true);
      return setError(sinLeer ? tz.errSinMovimientos : tz.errSinTexto);
    }
    void permiso.con(() => void leerConIA({ fotos: listas, numeros, fuera: total > PAGINAS_CON_IA, deTexto: [] }));
  };

  const leerArchivo = async (f: File) => {
    setError(null);
    if (archivo.current) archivo.current.value = "";
    if (!/\.pdf$/i.test(f.name) && f.type !== "application/pdf") return setError(tz.errNoPdf);
    if (f.size > PDF_MAX_BYTES) return setError(tz.errGrande);
    let bytes: Uint8Array;
    try {
      bytes = new Uint8Array(await f.arrayBuffer());
    } catch {
      return setError(tz.errNoPdf);
    }
    await abrirPdf(bytes);
  };

  const elegirFotos = (lista: File[]) => {
    setError(null);
    if (fotos.current) fotos.current.value = "";
    if (lista.length === 0) return;
    void permiso.con(async () => {
      setLeyendo(null);
      setPaso("leyendo");
      const { fotoReducida } = await import("./apuntar/imagen");
      const listas: Foto[] = [];
      for (const f of lista.slice(0, PAGINAS_CON_IA)) listas.push(await fotoReducida(f));
      await leerConIA({ fotos: listas, numeros: listas.map((_, i) => i + 1), fuera: lista.length > PAGINAS_CON_IA, deTexto: [] });
    });
  };

  /** Lee las páginas con la IA (o solo las que fallaron, con `antes`). Con alguna sin leer, se dice antes de comparar. */
  const leerConIA = async (o: Omit<ConIA, "paginas">, antes?: Pagina<EstadoCaptura>[]) => {
    setError(null);
    setPaso("leyendo");
    const { textoDeEstadoCaptura, zonaDelNavegador } = await import("./apuntar/CapturaIA");
    let sinPermiso: unknown = null;
    const paginas = await leerFotos<EstadoCaptura>({
      fotos: o.fotos,
      ...(antes ? { antes } : {}),
      leer: (imagen) => paginaDeEstado(imagen, zonaDelNavegador()),
      error: (err) => {
        const e = estadoDeCaptura(err);
        if (e === "permiso") sinPermiso = err;
        return e;
      },
      corta: (e) => CORTA_LA_LECTURA.has(e),
      alAvanzar: (pagina) => setLeyendo({ pagina, de: o.fotos.length }),
    });
    setLeyendo(null);
    // El permiso se retiró desde otro sitio: se vuelve a pedir y se sigue por donde iba.
    if (sinPermiso && permiso.falta(sinPermiso, () => void leerConIA(o, paginas))) return setPaso(antes ? "paginas" : "ajustes");
    const leida: ConIA = { ...o, paginas };
    setConIA(leida);
    const fallo = paginas.find((p) => !p.ok);
    if (!paginas.some((p) => p.ok) && o.deTexto.length === 0) {
      setPaso("ajustes");
      return setError(textoDeEstadoCaptura(fallo && !fallo.ok && fallo.error ? fallo.error : "formato"));
    }
    if (incompleta(leida)) {
      const motivo = fallo && !fallo.ok ? fallo.error : null;
      setError(motivo ? textoDeEstadoCaptura(motivo) : null);
      return setPaso("paginas");
    }
    compararLoLeido(leida);
  };

  const compararLoLeido = ({ paginas, deTexto }: ConIA) => {
    if (!analisis) return;
    setError(null);
    const { movimientos, cuotas: tabla } = juntarPaginas(paginas);
    if (deTexto.length === 0) setSignos(avisaSignos(tarjeta, paginas.flatMap((p) => (p.ok ? [p.lectura.movimientos.map((m) => m.monto)] : []))));
    seguirCon([...deTexto, ...filasDeLaLectura(movimientos, tabla, analisis.periodo, tarjeta)].map((f, id) => ({ ...f, id })));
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
  const compraDe = (r: ResultadoLinea["resultado"], f: FilaBanco): CompraPropuesta | undefined => (r.propuestas[f.id] ? (ediciones.get(f.id)?.compra ?? r.propuestas[f.id]) : undefined);
  /** Lo que se escribió, o el nombre limpio. La nota de un gasto suelto es lo que puso el banco mientras no se corrija. */
  const nombreDe = (f: FilaBanco) => ediciones.get(f.id)?.nombre ?? (resultados.some((x) => x.resultado.propuestas[f.id]) ? sinCuota(f.nombre) : f.nombre);
  const notaDeFila = (f: FilaBanco) => ediciones.get(f.id)?.nombre ?? (completas.has(f.id) ? sinCuota(f.nombre) || notaDe(f) : notaDe(f));
  const subDe = (f: FilaBanco) => elegidas.get(f.id) ?? sugeridas.get(f.id) ?? "";
  const gastos = useMemo(() => (cats ?? []).filter((c) => !c.oculta && !c.es_ingreso), [cats]);
  const ingresos = useMemo(() => (cats ?? []).filter((c) => !c.oculta && c.es_ingreso), [cats]);

  const contestar = (p: ParPosible, v: Respuesta) => decidir({ respuestas: new Map(respuestas).set(claveDePar(p.banco.id, p.yala.id), v) });
  /**
   * Lo que cambia qué falta: una respuesta o «No es esta». Lo que entra en «falta» llega marcado, y completo si es una compra sin
   * aviso; lo que sale deja de estarlo: contestar un cobro puede mover otro.
   */
  const decidir = (d: { respuestas?: Respuestas; separadas?: ReadonlySet<number> }) => {
    const nuevas = { respuestas: d.respuestas ?? respuestas, separadas: d.separadas ?? separadas };
    const faltaban = new Set(comparado.flatMap((x) => resultadoVisto(x.resultado, { separadas, respuestas, completas: VACIO }).faltan.map((f) => f.id)));
    const vistos = comparado.map((x) => resultadoVisto(x.resultado, { ...nuevas, completas: VACIO }));
    const faltan = vistos.flatMap((v) => v.faltan.map((f) => f.id));
    setRespuestas(nuevas.respuestas);
    setSeparadas(nuevas.separadas);
    setMarcadas((s) => new Set(faltan.filter((id) => s.has(id) || !faltaban.has(id))));
    setCompletas((s) => new Set(vistos.flatMap((v) => sinAviso(v)).filter((id) => !faltaban.has(id)).concat([...s].filter((id) => faltan.includes(id)))));
  };

  const elegido = (r: ResultadoLinea["resultado"]): Elegido => ({
    faltan: marcadas,
    corregidos,
    cuotas,
    movidos: new Set(movidos.keys()),
    completas,
    convertidos,
    propuestas: Object.fromEntries(r.faltan.flatMap((f) => (compraDe(r, f) ? [[f.id, compraDe(r, f)!]] : []))),
  });
  const marcadasDe = (r: ResultadoLinea["resultado"]) => r.faltan.filter((f) => marcadas.has(f.id)).length + r.cuotasRegistradas.filter((c) => cuotas.has(c.banco.id)).length;
  const finalDe = (r: ResultadoLinea["resultado"]) => saldoFinal(r, elegido(r));
  const bancoDe = (r: ResultadoLinea["resultado"]) => saldoDelBanco(r, elegido(r));

  /** Guarda lo elegido. Lo marcado se registra o, con `aBandeja`, se queda por revisar; lo demás se aplica igual, como en la app. */
  const guardar = async (aBandeja: boolean) => {
    let conInteres = false;
    const lotes = resultados.flatMap(({ linea, resultado: r }) => {
      const marcado = porRegistrar(r);
      const compra = (b: FilaBanco) => (completas.has(b.id) ? compraDe(r, b) : undefined);
      const convertir = r.convertibles.filter((c) => convertidos.has(c.banco.id));
      if (convertir.some((c) => c.compra.tea > 0) || (!aBandeja && marcado.some((b) => (compra(b)?.tea ?? 0) > 0))) conInteres = true;
      return [
        ...lotesDeAplicar(
          linea.id,
          aBandeja ? [] : marcado.filter((b) => !compra(b)),
          [...r.montoDistinto.filter((m) => corregidos.has(m.banco.id)), ...r.coinciden.filter((p) => p.tomaMontoDelBanco)],
          idDe,
          (b) => subDe(b) || null,
          // Cómo escribe el banco cada comercio que ya tenías con otro nombre: la próxima vez coincide solo.
          analisis?.aprende ? r.coinciden.filter((p) => p.otroNombre && p.yala.subcategoria && p.banco.crudo.trim()).map((p) => [idDe(p.banco), p.banco.crudo.trim().slice(0, 120), p.yala.subcategoria!]) : [],
          r.coinciden.flatMap((p): [string, string][] => (p.deshaceAjuste ? [[p.deshaceAjuste, p.yala.id]] : [])),
          notaDeFila,
        ),
        ...lotesDeCuotasYBandeja(linea.id, {
          mover: r.soloEnYala.flatMap((y): [string, string][] => (movidos.has(y.id) ? [[y.id, movidos.get(y.id)!]] : [])),
          convertir,
          compras: aBandeja ? [] : marcado.filter((b) => compra(b)),
          bandeja: aBandeja ? marcado : [],
          compraDe: compra,
          ids: idDe,
          subcategoria: (b) => subDe(b) || null,
          nota: notaDeFila,
        }),
      ];
    });
    const cambiosDe = (l: (typeof lotes)[number]) => [l.crear, l.corregir, l.deshacer, l.mover, l.convertir, l.compras, l.bandeja].reduce((a, x) => a + (x?.length ?? 0), 0);
    const total = lotes.reduce((a, l) => a + cambiosDe(l), 0);
    setAvance({ hechas: 0, total });
    setPaso("guardando");
    const n = { registrados: 0, enBandeja: 0, corregidos: 0, convertidos: 0, movidos: 0, fallidos: 0 };
    let corte: string | null = null;
    let hechas = 0;
    for (const lote of lotes) {
      let intentos = 0;
      for (;;) {
        try {
          const r = await aplicarConciliacion(lote, analisis?.periodo.desde);
          n.registrados += r.creados + r.ya_estaban;
          n.enBandeja += r.en_bandeja ?? 0;
          n.corregidos += r.corregidos;
          n.convertidos += r.convertidos ?? 0;
          n.movidos += r.movidos ?? 0;
          n.fallidos += r.errores;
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
      ...n,
      corte,
      conInteres: conInteres && n.registrados + n.convertidos > 0,
      lineas: resultados.map(({ linea, resultado: r }) => {
        const [final, banco] = [finalDe(r), bancoDe(r)];
        // Con algo por confirmar en la Bandeja o sin guardar, la diferencia de ahora no es la que va a quedar. Y si faltó una página o
        // registros por leer, no es real: ajustarla taparía gastos de verdad.
        const seOfrece = !aBandeja && !incompleta(conIA) && !analisis?.truncado && !corte && n.fallidos === 0 && analisis?.aprende === true && !cuadra(final, banco);
        return { id: linea.id, moneda: linea.moneda, final, banco, ajuste: seOfrece ? "se_ofrece" : "no" } as const;
      }),
    });
    setError(null);
    setPaso("listo");
  };

  /** El ajuste de saldo del cierre de una moneda: la diferencia con el banco, el último día del período. */
  const ajustar = async (id: string) => {
    const l = fin?.lineas.find((x) => x.id === id);
    if (!l || !analisis || l.ajuste !== "se_ofrece") return;
    const poner = (ajuste: Fin["lineas"][number]["ajuste"]) => setFin((f) => f && { ...f, lineas: f.lineas.map((x) => (x.id === id ? { ...x, ajuste } : x)) });
    setError(null);
    poner("ajustando");
    const suyo = idsDeAjuste.current.get(id) ?? crypto.randomUUID();
    idsDeAjuste.current.set(id, suyo);
    const hasta = analisis.periodo.hasta;
    const fecha = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" }).format(utc(hasta));
    try {
      const r = await aplicarConciliacion({ linea: id, ajustar: [suyo, hasta, Math.round((l.banco - l.final) * 10_000) / 10_000, `${tz.ajusteRegistro} - ${fecha}`] }, analisis.periodo.desde);
      if (!r.ajustado) throw new Error("no_ajustado");
      poner("ajustado");
    } catch {
      poner("se_ofrece");
      setError(tz.ajusteFallo);
    }
  };

  const cerrar = () => {
    if (paso === "guardando") return;
    if (paso === "listo" && fin && (fin.registrados + fin.enBandeja + fin.corregidos + fin.convertidos + fin.movidos > 0 || fin.lineas.some((l) => l.ajuste === "ajustado"))) onHecho();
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
  const separado = useMemo(() => (comparado[vista] ? separar(separadas, comparado[vista]!.resultado) : null), [comparado, vista, separadas]);
  const preguntas = r && separado ? contarPreguntas(separado, r, respuestas) : null;
  const nadaMarcado = totalMarcadas === 0;
  const nadaQueAplicar = nadaMarcado && totalCorregidos === 0 && !hayIguales && movidos.size === 0 && !resultados.some((x) => x.resultado.convertibles.some((c) => convertidos.has(c.banco.id)));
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
    clave: tz.claveTitulo,
    leyendo: tz.leyendo,
    paginas: tz.paginasTitulo,
    otra: tz.otraTitulo,
    resultado: tituloResultado,
    guardando: tz.titulo,
    listo: tz.listo,
  };
  const destinos = (r && analisis?.lineas.find((l) => l.id === resultados[vista]!.linea.id)?.destinos) || [];
  /** Lo que falta, partido en compras en cuotas (con su tarjeta) y lo demás (por día). */
  const compras = r ? r.faltan.filter((f) => r.propuestas[f.id]) : [];
  const sueltas = r ? r.faltan.filter((f) => !r.propuestas[f.id]) : [];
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
              <label className={`imp-zona con-fotos${cargando ? " ocupada" : ""}`}>
                <Images aria-hidden={true} focusable={false} />
                <span className="imp-zona-t">{tz.fotos}</span>
                <small>{analisis.ciclo ? tz.fotosCiclo : tz.fotosMes}</small>
                <input ref={fotos} type="file" accept="image/*" multiple disabled={cargando} onChange={(e) => elegirFotos([...(e.target.files ?? [])])} />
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
          <p>{leyendo && leyendo.de > 1 ? tz.leyendoPagina(leyendo.pagina, leyendo.de) : tz.comparando(etiqueta)}</p>
        </div>
      ) : null}

      {paso === "clave" && cerrado ? (
        <form
          className="con-clave"
          onSubmit={(e) => {
            e.preventDefault();
            if (clave) void abrirPdf(cerrado, clave);
          }}
        >
          <p className="exp-sub">{tz.claveNota}</p>
          <label className="fld">
            <span>{tz.claveCampo}</span>
            <input type="password" value={clave} onChange={(e) => setClave(e.target.value)} ref={campoClave} autoComplete="off" aria-invalid={error !== null} aria-describedby="con-clave-pista" />
          </label>
          <p className="exp-sub" id="con-clave-pista">
            {tz.clavePista}
          </p>
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
          <div className="imp-pie">
            <button
              className="btn-s"
              type="button"
              onClick={() => {
                setCerrado(null);
                setClave("");
                setError(null);
                setPaso("ajustes");
              }}
            >
              {tz.atras}
            </button>
            <button className="btn-p" type="submit" disabled={!clave}>
              {tz.claveAbrir}
            </button>
          </div>
        </form>
      ) : null}

      {paso === "paginas" && conIA && periodo ? (
        <PaginasSinLeer
          conIA={conIA}
          nota={esCiclo(periodo) ? tz.paginasNotaCiclo : tz.paginasNotaMes}
          error={error}
          onOtraVez={() => void permiso.con(() => void leerConIA(conIA, conIA.paginas))}
          onSeguir={() => compararLoLeido(conIA)}
        />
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
                  {cuadraSinCambios(x.resultado) ? tz.monedaOk(x.linea.moneda) : tz.monedaPendiente(x.linea.moneda, x.resultado.faltan.length + x.resultado.montoDistinto.length + x.resultado.posibles.length + x.resultado.convertibles.length)}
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
              onDeshacer={() => separado && decidir({ respuestas: deshacerUltima(separado, respuestas) })}
            />
          ) : null}

          {r.convertibles.length > 0 ? (
            <Seccion titulo={tz.yaSonGasto} accion={<span className="con-cuantas">{r.convertibles.length}</span>}>
              {r.convertibles.map((par) => (
                <TarjetaDelGasto
                  key={par.banco.id}
                  par={par}
                  categoria={nombreDeSub(cats, par.yala.subcategoria)}
                  divisa={divisa}
                  pasa={convertidos.has(par.banco.id)}
                  pregunta={!par.segura && !reconocidas.has(par.banco.id)}
                  onPasar={(si) => {
                    setReconocidas((s) => cambiar(s, par.banco.id, true));
                    setConvertidos((s) => cambiar(s, par.banco.id, si));
                  }}
                  onNoEs={() => decidir({ separadas: cambiar(separadas, par.banco.id, true) })}
                />
              ))}
            </Seccion>
          ) : null}
          {comparado[vista]!.resultado.convertibles
            .filter((c) => separadas.has(c.banco.id))
            .map((c) => (
              <p key={c.banco.id} className="con-separada" role="status">
                <span>{tz.noEraTuGasto(c.yala.nombre || c.banco.nombre)}</span>
                <button className="con-link" type="button" onClick={() => decidir({ separadas: cambiar(separadas, c.banco.id, false) })}>
                  {tz.deshacer}
                </button>
              </p>
            ))}

          {compras.length > 0 ? (
            <Seccion titulo={tz.comprasFaltan} accion={<span className="con-cuantas">{compras.length}</span>}>
              {compras.map((f) => (
                <TarjetaQueFalta
                  key={f.id}
                  fila={f}
                  compra={compraDe(r, f)!}
                  nombre={nombreDe(f)}
                  divisa={divisa}
                  marcada={marcadas.has(f.id)}
                  completa={completas.has(f.id)}
                  onMarcar={(si) => setMarcadas((s) => cambiar(s, f.id, si))}
                  onEditar={() => setEditando(f)}
                  onCompleta={(si) => setCompletas((s) => cambiar(s, f.id, si))}
                >
                  {marcadas.has(f.id) ? <Categorizar fila={f} valor={subDe(f)} grupos={gastos} cargando={cats === null} onCambio={(id) => setElegidas((m) => new Map(m).set(f.id, id))} /> : null}
                </TarjetaQueFalta>
              ))}
            </Seccion>
          ) : null}

          {sueltas.length > 0 ? (
            <Seccion
              titulo={tz.secFaltan}
              accion={
                // Vale para todas las monedas, como en la app.
                <button className="con-link" type="button" onClick={() => setMarcadas(new Set(todasLasFaltas.every((id) => marcadas.has(id)) ? [] : todasLasFaltas))}>
                  {todasLasFaltas.every((id) => marcadas.has(id)) ? tz.quitarTodos : tz.marcarTodos}
                </button>
              }
            >
              {faltasPorDia(sueltas).map((d) => (
                <li key={d.dia} className="con-dia">
                  <div className="con-dia-h">
                    <h4>{corta(d.dia)}</h4>
                    <span>{money(d.total, divisa, { sign: d.total > 0 })}</span>
                  </div>
                  <ul className="imp-filas">
                    {d.filas.map((f) => (
                      <li key={f.id} className={marcadas.has(f.id) && cats && !subDe(f) ? "con-sin-cat" : undefined}>
                        <div className="con-fila">
                          <input type="checkbox" checked={marcadas.has(f.id)} onChange={(e) => setMarcadas((s) => cambiar(s, f.id, e.target.checked))} aria-label={tz.marcar(nombreDe(f))} />
                          <BotonDeEditar nombre={nombreDe(f)} {...(f.crudo && f.crudo !== nombreDe(f) ? { detalle: f.crudo } : {})} onEditar={() => setEditando(f)} />
                          <span className={f.monto < 0 ? "imp-f-m" : "imp-f-m ing"}>{money(f.monto, divisa, { sign: f.monto > 0 })}</span>
                        </div>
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
                  {destinos.length > 0 && !y.fijo ? (
                    <select
                      className={movidos.has(y.id) ? "con-mover elegido" : "con-mover"}
                      aria-label={`${tz.cuentaDestino} · ${y.nombre}`}
                      value={movidos.get(y.id) ?? ""}
                      onChange={(e) => {
                        const n = new Map(movidos);
                        if (e.target.value) n.set(y.id, e.target.value);
                        else n.delete(y.id);
                        setMovidos(n);
                      }}
                    >
                      <option value="">{tz.dejarloAqui}</option>
                      {destinos.map(([id, nombre]) => (
                        <option key={id} value={id}>
                          {tz.moverloA(nombre)}
                        </option>
                      ))}
                    </select>
                  ) : null}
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

          <Saldo final={finalDe(r)} banco={bancoDe(r)} divisa={divisa} tarjeta={tarjeta} />
          {sinCategoria > 0 ? (
            <p className="exp-sub imp-aviso" role="status">
              {tz.faltaCategoria}
            </p>
          ) : null}

          <div className="imp-pie con-pie">
            <button className="btn-s" type="button" onClick={() => setPaso("ajustes")}>
              {tz.atras}
            </button>
            {analisis?.bandeja ? (
              <button className="btn-s" type="button" onClick={() => void guardar(true)} disabled={nadaMarcado}>
                {tz.aLaBandeja}
              </button>
            ) : null}
            <button className="btn-p" type="button" onClick={() => void guardar(false)} disabled={sinCategoria > 0 || cats === null || nadaQueAplicar}>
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
              <p className="imp-hecho">{cuadraYa(fin.lineas[0]!) ? tz.doneOk(analisis.cuenta.nombre) : tz.doneOff(money(Math.abs(fin.lineas[0]!.final - fin.lineas[0]!.banco), fin.lineas[0]!.moneda))}</p>
            ) : null}
            {fin.registrados > 0 ? <p>{tz.registrados(fin.registrados, analisis.cuenta.nombre)}</p> : null}
            {fin.enBandeja > 0 ? <p>{tz.enBandeja(fin.enBandeja)}</p> : null}
            {fin.corregidos > 0 ? <p>{tz.montos(fin.corregidos)}</p> : null}
            {fin.convertidos > 0 ? <p>{tz.pasados(fin.convertidos)}</p> : null}
            {fin.movidos > 0 ? <p>{tz.movidos(fin.movidos)}</p> : null}
            {fin.fallidos > 0 ? <p>{tz.fallidos(fin.fallidos)}</p> : null}
            {fin.conInteres ? <p>{tz.interesesEnIphone}</p> : null}
            {fin.lineas.length === 1 ? <p>{comoQuedo(fin.lineas[0]!, tarjeta, fin.enBandeja > 0)}</p> : null}
          </div>
          {fin.lineas.map((l) =>
            fin.lineas.length > 1 || l.ajuste !== "no" ? (
              <div key={l.id} className="imp-bloque">
                {fin.lineas.length > 1 ? (
                  <>
                    <p className="imp-hecho">{cuadraYa(l) ? tz.doneLineaOk(l.moneda) : tz.doneLineaOff(l.moneda, money(Math.abs(l.final - l.banco), l.moneda))}</p>
                    <p>{comoQuedo(l, tarjeta, fin.enBandeja > 0)}</p>
                  </>
                ) : null}
                {l.ajuste === "ajustado" ? (
                  <p className="con-ajustado" role="status">
                    <CircleCheck aria-hidden={true} focusable={false} />
                    <span>{tz.ajustado}</span>
                  </p>
                ) : l.ajuste !== "no" ? (
                  <>
                    <p>{tz.ajusteNota}</p>
                    <button className="btn-s" type="button" disabled={l.ajuste === "ajustando"} aria-busy={l.ajuste === "ajustando"} onClick={() => void ajustar(l.id)}>
                      {tz.ajustar(money(l.banco - l.final, l.moneda, { sign: l.banco > l.final }))}
                    </button>
                  </>
                ) : null}
              </div>
            ) : null,
          )}
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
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
      {permiso.hoja}
      {editando && r && periodo ? (
        <HojaEditarFila
          key={editando.id}
          fila={editando}
          nombre={nombreDe(editando)}
          subcategoria={subDe(editando)}
          compra={completas.has(editando.id) ? compraDe(r, editando) : undefined}
          divisa={divisa}
          grupos={editando.monto < 0 ? gastos : ingresos}
          cargando={cats === null}
          hasta={periodo.hasta}
          onClose={() => setEditando(null)}
          onGuardar={({ subcategoria, nombre, compra }) => {
            const f = editando;
            // Solo cuenta como corregido lo que cambió: sin tocar el nombre, la nota sigue siendo la del banco.
            const antes = ediciones.get(f.id);
            const cambia = nombre !== nombreDe(f) || antes?.nombre !== undefined;
            const suya = compra ?? antes?.compra;
            setEdiciones((m) => new Map(m).set(f.id, { ...(cambia ? { nombre } : {}), ...(suya ? { compra: suya } : {}) }));
            if (subcategoria !== subDe(f)) setElegidas((m) => new Map(m).set(f.id, subcategoria));
            // Como en la app: con su categoría puesta, la fila queda lista para registrar.
            if (subcategoria) setMarcadas((s) => cambiar(s, f.id, true));
            setEditando(null);
          }}
        />
      ) : null}
    </Hoja>
  );
}

/** La compra completa se llama como el comercio: «Hiraoka Cuota 02/12» → «Hiraoka». */
const sinCuota = (nombre: string) => nombre.replace(/[\s·-]*\(?\bcuotas?\b\.?\s*\d{1,2}\s*(\/|de)\s*\d{1,2}\)?/i, "").trim() || nombre;

/** Las compras que se proponen completas de entrada: las que no contarían nada dos veces. */
const sinAviso = (r: ResultadoLinea["resultado"]): number[] => r.faltan.filter((f) => r.propuestas[f.id] && !r.propuestas[f.id]!.aviso).map((f) => f.id);

const cuadraYa = (l: Fin["lineas"][number]) => l.ajuste === "ajustado" || cuadra(l.final, l.banco);

/** Cómo quedó el saldo (en una tarjeta, la deuda, en positivo) o cómo quedará al confirmar lo de la Bandeja. */
function comoQuedo(l: Fin["lineas"][number], esTarjeta: boolean, enBandeja: boolean): string {
  const saldo = l.ajuste === "ajustado" ? l.banco : l.final;
  // Con saldo a favor no hay deuda, igual que en `Saldo` (CTA-13).
  const tarjeta = esTarjeta && esDeuda(saldo);
  const x = money(tarjeta ? -saldo : saldo, l.moneda);
  if (enBandeja) return tarjeta ? tz.deudaTrasBandeja(x) : tz.saldoTrasBandeja(x);
  return tarjeta ? tz.deudaEnYala(x) : tz.saldoEnYala(x);
}

/** «No pude leer todo»: qué páginas faltan, volver a leerlas o comparar con lo leído. */
function PaginasSinLeer({ conIA, nota, error, onOtraVez, onSeguir }: { conIA: ConIA; nota: string; error: string | null; onOtraVez: () => void; onSeguir: () => void }) {
  const mal = conIA.paginas.flatMap((p, i) => (p.ok ? [] : [conIA.numeros[i] ?? i + 1]));
  const cuales = new Intl.ListFormat(locale(), { type: "conjunction" }).format(mal.map(String));
  // Una imagen que el navegador no abre tampoco se abrirá otra vez.
  const seReintenta = conIA.fotos.some((f, i) => f && !conIA.paginas[i]!.ok);
  return (
    <>
      {mal.length > 0 ? <p className="exp-sub">{error ?? tz.paginasMal(mal.length, cuales)}</p> : null}
      {conIA.fuera ? <p className="exp-sub">{tz.paginasFuera(PAGINAS_CON_IA)}</p> : null}
      <p className="exp-sub">{nota}</p>
      <div className="imp-pie con-pie">
        {seReintenta ? (
          <button className="btn-s" type="button" onClick={onOtraVez}>
            {tz.paginasOtraVez(mal.length, cuales)}
          </button>
        ) : null}
        <button className="btn-p" type="button" onClick={onSeguir}>
          {tz.paginasSeguir}
        </button>
      </div>
    </>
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
