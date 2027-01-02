/**
 * Apuntar un gasto, un ingreso o una transferencia desde la web. Desde la escritura directa (parte 2, 17-dic-2026) se
 * guarda en la nube al momento (`/api/movimientos/crear`) y entra en los saldos sin pasar por el iPhone; la cuenta es
 * obligatoria. Un error de la nube (409 cuenta volviendo a iCloud, escritura aún apagada…) se dice con su texto
 * (`tApuntar.noGuardado`).
 *
 * Con `registro` edita uno que ya existe (`/api/movimientos/editar`), y qué se puede cambiar lo dice su detalle (`edicion.clase`,
 * YAL-849), como en la app:
 * - un gasto o un ingreso, todo: también las etiquetas y, en un gasto, la necesidad y «Mi parte» (`apuntar/MiParte.tsx`);
 * - una transferencia, el monto, las dos cuentas, la fecha, la nota y las etiquetas, en las dos patas a la vez;
 * - un gasto de grupo, la categoría y las etiquetas y, si lo pagaste tú, la cuenta en la misma moneda;
 * - un ajuste de saldo, la nota, la fecha y el monto.
 * Solo viaja lo que cambió. Una transferencia sin su otra pata sigue como antes: la nota y la fecha.
 *
 * Con `duplicar` (YAL-850) es uno nuevo con todo lo de otro y la fecha de hoy. Y al editar un gasto tuyo, «Compartido» lo pasa a un
 * grupo (`apuntar/PasarAGrupo.tsx`).
 *
 * Transferencia: «Cuenta origen» y «Cuenta destino»; el monto va en la divisa de la de origen y, si la de destino tiene
 * otra, «Llegan» trae la cifra ya calculada con la tasa a la vista, y se puede cambiar cualquiera de las dos. La nota por
 * defecto de cada pata («Transferencia a X», «Transferencia de X») va en el idioma de la página.
 *
 * Paridad con la app (29-dic-2026, YAL-825): abre con la cuenta del filtro o la última usada (`apuntar/cuentas.ts`); elegir una
 * moneda pasa a la cuenta que la tiene; un gasto en otra moneda enseña su equivalencia y el tipo de cambio, que se puede
 * corregir (`apuntar/tasa.tsx`); la categoría es obligatoria; y una descripción sugerida solo rellena aquello en lo que coinciden
 * todos los registros con ese texto, sin pisar lo elegido a mano.
 *
 * Antes de la parte 2, lo apuntado iba a la Bandeja del iPhone:
 * Con `editar` (lote 3) cambia un borrador que la web dejó y el iPhone aún no recogió: llega con sus datos y guarda en
 * `/api/borradores/editar`. Si el iPhone ya lo recogió, lo dice.
 *
 * El orden es el de la maqueta aprobada (28-dic-2026): el monto grande y la descripción; debajo, con su nombre, la fecha, la
 * categoría (hasta tres sugeridas, las subcategorías de tus últimos registros, y el selector) y la cuenta. El foco abre en el monto e
 * Intro envía.
 *
 * Los campos y remates de la app (30-dic-2026, YAL-867), en un registro nuevo:
 * - Etiquetas, con crear una (`apuntar/SelectorEtiquetas.tsx`), y «Mi parte».
 * - «Compartido» abre el gasto de grupo con lo escrito, y «En cuotas», con una tarjeta de crédito, la hoja de Cuotas: ninguno guarda
 *   además el registro.
 * - «#», «!» y «@» en la descripción proponen etiquetas, categorías y cuentas (`apuntar/menciones.ts`).
 * - Cerrar con algo escrito pregunta, y lo que quede a medias se recupera 24 horas (`apuntar/borradorLocal.ts`).
 * - «Para guardar, falta…» dice todo lo que falta, con «Guardar» apagado; con todo, el botón lleva el monto.
 *
 * Lote 18 de la auditoría del 16-dic-2026, para apuntar más rápido:
 * - Hoy, Ayer y Anteayer a un toque; el calendario, para otro día.
 * - La divisa se elige entre las de tus cuentas y, debajo, las demás de la app: esas dejan el registro en la cuenta elegida.
 * - Descripciones que ya usaste (`apuntar/sugerencias.ts`, el orden de la app), con su cuenta, su categoría y sus etiquetas.
 * - Sumar y restar en el monto («12+8,50»), con el resultado debajo (`evaluarImporte`).
 * - La categoría se elige con un buscador con íconos y colores (`apuntar/SelectorCategoria.tsx`).
 * - «Agregar otro» (también ⌘/Ctrl+Intro) deja la hoja abierta para el siguiente.
 * - Un borrador con una cuenta que después se archivó la conserva y la enseña como archivada.
 *
 * Parte 8 de la IA web (YAL-580): en un registro nuevo, «Apuntar con IA» (escribir, foto o boleta, voz) cambia la hoja por
 * `apuntar/CapturaIA.tsx`, que propone los movimientos y los guarda uno a uno tras revisarlos; «Apuntar a mano» vuelve.
 *
 * Paridad 3/9 (favoritos): en un registro nuevo, la fila de favoritos del tipo elegido rellena la hoja con un toque
 * (tipo, monto, cuenta, destino, categoría, nota y etiquetas, como `prefillFromFavorite` de la app); «Ver todos» abre la
 * hoja de Favoritos, donde «Registrar ahora» guarda uno completo con fecha de hoy; y «Guardar como favorito» crea uno con
 * lo escrito (`Favoritos.tsx`).
 *
 * Las cuentas vienen con el Panel. Si aún no llegaron (`cuentas` en `null`) no se puede enviar uno nuevo: la divisa sale
 * de la cuenta y, sin ella, un gasto en dólares se guardaba en soles.
 */
import { useEffect, useMemo, useRef, useState, type KeyboardEvent, type ReactNode } from "react";
import { Calendar, Camera, Check, ChevronDown, CreditCard, ListPlus, Mic, PenLine, Send, Sparkles, Star, Users, X } from "lucide-react";
import { lang, texts } from "../i18n";
import { tApuntar, tFavoritos } from "../i18n/areas/apuntar";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tDevolucion } from "../i18n/areas/devoluciones-e";
import { tCaptura } from "../i18n/areas/ia";
import { tNuevo } from "../i18n/areas/nuevo-registro";
import { tRegistros } from "../i18n/areas/registros";
import { tAcciones as ta } from "../i18n/areas/registros-acciones";
import { tVarios as tv } from "../i18n/areas/registros-varios";
import type { Parte } from "../../worker/miParte";
import { NOTA_MAX } from "../../worker/topes";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import {
  ApiError,
  crearMovimiento,
  editarMovimiento,
  getJson,
  motivoDeEscritura,
  postJson,
  type Categoria,
  type ClasificarDeGrupo,
  type Cuenta,
  type DatosRegistro,
  type EditarAjuste,
  type Enviado,
  type Favorito,
  type Movimiento,
  type OpcionesRegistros,
} from "./api";
import { dayLabel, moneyCompleto, moneyParts, todayKey } from "./format";
import { Hoja } from "./Hoja";
import { evaluarImporte, importeDeLaCuenta } from "./importe";
import { usePreferencias } from "./preferencias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { filtrar, opcionesDe, SelectorCategoria } from "./apuntar/SelectorCategoria";
import { SelectorCuenta } from "./apuntar/SelectorCuenta";
import { CapturaIA, type ModoCaptura } from "./apuntar/CapturaIA";
import { EditorFavorito, FilaFavoritos, HojaFavoritos, useFavoritos, type InicialFavorito } from "./Favoritos";
import { cuentaAlAbrir, cuentaParaMoneda, destinoAlAbrir, monedasDeTusCuentas, recordarCuenta, SIN_FILTRO, ultimaCuenta, type FiltroDeCuentas } from "./apuntar/cuentas";
import { subDeReembolsos, useDevolucion } from "./apuntar/ElegirGasto";
import { CapsulaTasa, tasaDelDetalle, useTasa } from "./apuntar/tasa";
import { esNecesidad, SelectorNecesidad, useDetalleParaEditar } from "./apuntar/edicion";
import { crearEtiqueta, ETIQUETAS_MAX, porCrear, SelectorEtiquetas } from "./apuntar/SelectorEtiquetas";
import { MiParte } from "./apuntar/MiParte";
import { guardarElMio, miRegistroAMedias, tieneContenido, type RegistroAMedias } from "./apuntar/borradorLocal";
import { casan, categoriasRecientes, detectar, MAX_MENCIONES, porUso, sinMencion, usados } from "./apuntar/menciones";
import { ID_LISTA, idDeOpcion, ListaMenciones, teclaDeMencion, type OpcionDeMencion } from "./apuntar/ListaMenciones";
import { faltaParaGuardar } from "./apuntar/falta";
import { CompartirNuevo } from "./BandejaCompartir";
import { HojaFormCuenta } from "./CuentaDetalle";
import { CuotasDesdeRegistro } from "./Cuotas";
import { useDescartar } from "./Descartar";
import { nav, pathOf } from "./navegacion";
import { PasarAGrupo } from "./apuntar/PasarAGrupo";
import { convertido } from "./apuntar/tasaEscrita";
import { indice, loQueRellena, normalizar, SIN_CONSENSO, sugerir, MIN_LETRAS, type Consenso, type FilaParaSugerir, type Sugerencia } from "./apuntar/sugerencias";
import "./apuntar/apuntar.css";

const t = texts();
const tc = deArea(TEXTOS);

/** Las 54 divisas de la app, en su orden (`CurrencyCode`, espejadas en el núcleo). */
export const DIVISAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD);

/** El nombre de una divisa en el idioma de la página («Sol peruano»); sin él, nada. */
function nombreDivisa(codigo: string): string {
  try {
    const n = new Intl.DisplayNames([lang()], { type: "currency" }).of(codigo);
    return n && n !== codigo ? n : "";
  } catch {
    // Un navegador sin `DisplayNames` enseña solo el código.
    return "";
  }
}

/** El día de hace `n` días en el calendario del navegador, «AAAA-MM-DD» (con `setDate`, que no se salta el cambio de hora). */
export function haceDias(n: number, desde = new Date()): string {
  const d = new Date(desde.getFullYear(), desde.getMonth(), desde.getDate() - n);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

/** Cuánto se espera entre teclas antes de buscar descripciones, y cuántos registros se leen. */
const ESPERA_MS = 250;
const LIMITE_FILAS = 200;

/** Una parte de la hoja: su nombre en chico y el control debajo. El control lleva su propio nombre para el lector de pantalla. */
function Campo({ nombre, children }: { nombre: string; children: ReactNode }) {
  return (
    <div className="nr-campo">
      <span className="nr-l" aria-hidden="true">
        {nombre}
      </span>
      {children}
    </div>
  );
}

/** Un registro recién creado, para «Editar» y «Deshacer» en el aviso. */
export interface RecienGuardado {
  id: string;
  /** «Gasto guardado · S/ 12.00». */
  texto: string;
}

/** El aviso de un registro nuevo, como `SavedRecordNotice` de la app. */
export function textoGuardado(d: Pick<DatosRegistro, "tipo" | "importe">, divisa: string): string {
  const x = moneyCompleto(d.importe, divisa);
  return d.tipo === "gasto" ? tNuevo.gastoGuardado(x) : d.tipo === "ingreso" ? tNuevo.ingresoGuardado(x) : tNuevo.transferenciaGuardada(x);
}

export interface InicialDeRegistro {
  importe: number;
  divisa: string;
  descripcion: string;
}

export function Apuntar({
  cuentas,
  divisaPreferida,
  categorias,
  fallo,
  onReintentar,
  onClose,
  onSent,
  editar,
  registro,
  duplicar,
  onPasado,
  recientes,
  filtro = SIN_FILTRO,
  inicial,
  modoInicial = null,
  onDividir,
  onCuentas,
}: {
  /** `null`: todavía no llegaron. */
  cuentas: Cuenta[] | null;
  divisaPreferida: string;
  categorias: Categoria[] | null;
  /** No llegaron las cuentas o las categorías. */
  fallo: boolean;
  onReintentar: () => void;
  onClose: () => void;
  /** `otro`: se guardó con «Agregar otro» y la hoja sigue abierta. `aviso`: lo que se dice en vez de «Guardado». `nuevo`: el registro creado. */
  onSent: (otro?: boolean, aviso?: string, nuevo?: RecienGuardado) => void;
  editar?: Enviado;
  /** Un registro que ya existe: la hoja lo edita en la nube. */
  registro?: Movimiento;
  /** Un registro del que esta hoja es la copia: uno nuevo con lo suyo y la fecha de hoy (YAL-850). */
  duplicar?: Movimiento;
  /** El registro que se editaba pasó a ser un gasto de ese grupo. */
  onPasado?: (grupo: string) => void;
  /** Los últimos registros (los del Panel): de ellos salen las categorías sugeridas. */
  recientes?: Movimiento[];
  /** El filtro de cuentas de la pantalla desde la que se abrió. */
  filtro?: FiltroDeCuentas;
  /** Un registro nuevo que nace con esto puesto: tu parte de una boleta dividida. La cuenta la pone la hoja, en esa moneda. */
  inicial?: InicialDeRegistro;
  /** Abre ya en la voz o en la foto: se eligió en el «+» del celular. */
  modoInicial?: ModoCaptura | null;
  /** Abrir «Dividir una boleta» desde la foto. */
  onDividir?: () => void;
  /** Se creó una cuenta desde la hoja: hay que volver a pedirlas. */
  onCuentas?: () => void;
}) {
  const todas = cuentas ?? [];
  const visibles = todas.filter((c) => !c.archivada);
  /** Lo que la hoja trae para editar: un borrador de la Bandeja (`editar`) o un registro de la nube (`registro`). */
  const origen = registro ?? duplicar;
  const previo = origen
    ? {
        tipo: origen.tipo === "ingreso" || origen.tipo === "transferencia" ? origen.tipo : ("gasto" as const),
        importe: Math.abs(origen.importe ?? 0),
        descripcion: origen.nota ?? "",
        subcategoria: origen.subcategoria_id ?? "",
        cuenta: origen.cuenta_id ?? "",
        fecha: duplicar ? todayKey() : (origen.fecha ?? todayKey()),
        divisa: origen.divisa,
      }
    : editar
      ? { ...editar, subcategoria: editar.subcategoria ?? "", cuenta: editar.cuenta ?? "" }
      : null;
  const enLaNube = !editar;
  /** «Solo gastos»: no se elige el tipo. Lo nuevo es un gasto y lo que ya existe conserva el suyo. */
  const { soloGastos } = usePreferencias();
  /** Qué se puede cambiar de un registro que ya existe. */
  const { detalle, fallo: detalleFallo, reintentar: pedirDetalle } = useDetalleParaEditar(origen?.id ?? null);
  const edicion = detalle?.edicion ?? null;
  const pareja = edicion?.transferencia ?? null;
  /** Una transferencia cuya otra pata no se conoce: solo cambian la nota y la fecha. */
  const pataFija = registro?.tipo === "transferencia" && !pareja;
  const deGrupo = edicion ? edicion.clase === "pagado" || edicion.clase === "parte" : registro?.gasto_de_grupo === true;
  const ajuste = registro?.tipo === "ajuste_de_saldo";
  /** Lo de un grupo lo manda el grupo: el monto, la nota y la fecha se ven y no se tocan. */
  const montoFijo = pataFija || deGrupo || (ajuste && edicion?.monto_en_su_cuenta !== false);
  /** Una devolución llega como un gasto en positivo: solo el detalle sabe si tiene su gasto. */
  const entraDinero = registro?.tipo === "gasto" && (registro.importe ?? 0) > 0;
  /** El gasto al que ya devolvía: se abre como un ingreso, como en la app. */
  const yaDevolvia = detalle?.devolucion_de ?? null;
  /** Hasta que llega el detalle no se sabe qué se puede cambiar en estos. */
  const esperaDetalle = (!!registro && !detalle && (registro.tipo === "transferencia" || deGrupo || ajuste || entraDinero)) || (!!duplicar && !detalle && !detalleFallo);
  /** Un registro nuevo: ni un borrador de la Bandeja, ni una edición, ni una copia. */
  const conIA = !editar && !origen;
  /** El de siempre, que empieza en blanco: el único que se recupera si quedó a medias. */
  const deCero = conIA && !inicial;
  const [aMedias] = useState(() => {
    const r = deCero ? miRegistroAMedias() : null;
    return r && soloGastos && r.tipo !== "gasto" ? null : r;
  });
  const [recuperado, setRecuperado] = useState(aMedias !== null);
  const [tipo, setTipo] = useState<"gasto" | "ingreso" | "transferencia">(previo?.tipo ?? aMedias?.tipo ?? "gasto");
  const [importe, setImporte] = useState(previo ? previo.importe.toFixed(2) : inicial ? inicial.importe.toFixed(2) : (aMedias?.importe ?? ""));
  const [descripcion, setDescripcion] = useState(previo?.descripcion ?? inicial?.descripcion ?? aMedias?.descripcion ?? "");
  const [subcategoria, setSubcategoria] = useState(previo?.subcategoria ?? aMedias?.subcategoria ?? "");
  /** La cuenta con la que abre: la del filtro, la última usada (en este navegador o, si no, en tus últimos registros) o ninguna. */
  const usadas = [ultimaCuenta(), ...(recientes ?? []).filter((m) => m.tipo === "gasto" || m.tipo === "ingreso").map((m) => m.cuenta_id)].filter((x): x is string => !!x);
  const alAbrir = previo ? "" : cuentaAlAbrir(todas, filtro, usadas);
  // Con una moneda ya puesta, la cuenta es una en esa moneda: la de siempre si lo es y, si no, la primera que la tenga.
  const primera = inicial && alAbrir ? (cuentaParaMoneda(todas, alAbrir, inicial.divisa) ?? alAbrir) : alAbrir;
  const [cuenta, setCuenta] = useState(previo ? previo.cuenta : aMedias?.cuenta || primera);
  const [destino, setDestino] = useState(aMedias?.destino ?? "");
  /** Lo escrito en «Llegan»; `null`: la cifra calculada con la tasa. */
  const [llegan, setLlegan] = useState<string | null>(null);
  /** La tasa que puso la persona (en la cápsula o escribiendo lo que llegó). `null`: la del día. */
  const [tasaPuesta, setTasaPuesta] = useState<number | null>(null);
  const [fecha, setFecha] = useState(previo?.fecha ?? aMedias?.fecha ?? todayKey());
  /** La divisa elegida a mano (o la del borrador o registro que se edita); `null`: la de la cuenta. */
  const [divisaElegida, setDivisaElegida] = useState<string | null>(previo?.divisa || inicial?.divisa || aMedias?.divisa || null);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  /** Apuntar con IA (solo en un registro nuevo): el modo elegido, o `null` para la hoja de siempre. */
  const [modoIA, setModoIA] = useState<ModoCaptura | null>(modoInicial);
  /** Favoritos (solo en un registro nuevo): la lista, el último usado, sus etiquetas y las hojas abiertas encima. */
  const favs = useFavoritos(conIA);
  const [favElegido, setFavElegido] = useState<string | null>(null);
  const [etiquetas, setEtiquetas] = useState<string[]>(aMedias?.etiquetas ?? []);
  /** La necesidad puesta a mano (`null`: la de la categoría) y «Mi parte». */
  const [necesidad, setNecesidad] = useState<string | null>(aMedias?.necesidad ?? null);
  const [parte, setParte] = useState<Parte | null>(aMedias?.parte ?? null);
  /** El gasto al que devuelve este ingreso (YAL-930). Ocupa el sitio de la categoría. */
  const [gastoElegido, setGastoElegido] = useState<string | null>(aMedias?.devolucion ?? null);
  /** Lo abierto encima con lo escrito: el gasto de grupo o la compra en cuotas. */
  const [encima, setEncima] = useState<"compartido" | "cuotas" | null>(null);
  /** «Nueva cuenta»: a qué campo va la que se cree. */
  const [cuentaNueva, setCuentaNueva] = useState<"cuenta" | "destino" | null>(null);
  /** La nota de los días que vienen sale al abrir el calendario. */
  const [verFuturos, setVerFuturos] = useState(false);
  const [verFavoritos, setVerFavoritos] = useState(false);
  /** «Compartido»: elegir el grupo al que pasa el registro. */
  const [pasando, setPasando] = useState(false);
  const [nuevoFavorito, setNuevoFavorito] = useState<InicialFavorito | null>(null);
  const amountRef = useRef<HTMLInputElement>(null);
  const dateRef = useRef<HTMLInputElement>(null);
  const descRef = useRef<HTMLInputElement>(null);
  /** La persona ya eligió cuenta: no se le cambia al llegar la lista. */
  const eligio = useRef(!!aMedias?.cuenta);
  /** La persona eligió una de «Otras monedas» en esta hoja: elegir otra cuenta ya no se la cambia. */
  const eligioDivisa = useRef(!!aMedias?.divisa);
  /** Lo que puso la última sugerencia: otra puede cambiarlo; lo que eligió la persona, no. */
  const rellenado = useRef<Consenso>(SIN_CONSENSO);
  useEffect(() => {
    if (!previo && !eligio.current) setCuenta((c) => c || primera);
  }, [primera, previo === null]);
  // Lo que el detalle sabe y la fila no: se pone una vez, al llegar.
  useEffect(() => {
    if (!edicion) return;
    setEtiquetas(edicion.etiquetas);
    setNecesidad(edicion.necesidad);
    setParte(edicion.parte);
    if (yaDevolvia) {
      setTipo("ingreso");
      setSubcategoria("");
      setGastoElegido(yaDevolvia);
    }
    if (!edicion.transferencia) return;
    const { sale, entra } = edicion.transferencia;
    setCuenta(sale.cuenta ?? "");
    setDestino(entra.cuenta ?? "");
    setImporte(sale.importe.toFixed(2));
    // Lo que llegó, como la tasa que sale de las dos cifras: al corregir el monto, sigue.
    if (sale.divisa !== entra.divisa && sale.importe > 0) setTasaPuesta(entra.importe / sale.importe);
  }, [edicion]);
  // La copia de un registro en una cuenta archivada pide otra: ahí ya no se apunta.
  useEffect(() => {
    if (duplicar && todas.some((c) => c.id === cuenta && c.archivada)) setCuenta("");
  }, [duplicar, cuentas]);
  // Lo recuperado puede apuntar a algo que ya no está: se revisa una vez, cuando llegan las cuentas y las categorías.
  const revisado = useRef({ cuentas: aMedias === null, categorias: aMedias === null });
  useEffect(() => {
    if (revisado.current.cuentas || cuentas === null) return;
    revisado.current.cuentas = true;
    if (!visibles.some((c) => c.id === aMedias!.cuenta)) {
      eligio.current = false;
      setCuenta(primera);
    }
    if (!visibles.some((c) => c.id === aMedias!.destino)) setDestino("");
  }, [cuentas]);
  const faltanCuentas = !editar && cuentas === null;
  const esTransferencia = tipo === "transferencia";

  // La cuenta de un borrador o de un registro puede haberse archivado después: sigue en la lista (solo ella) y se conserva.
  const opcionesCuenta = todas.filter(
    (c) =>
      (!c.archivada || (!duplicar && (c.id === previo?.cuenta || c.id === pareja?.sale.cuenta))) &&
      // Un gasto de grupo solo se mueve a otra cuenta en su moneda.
      (!deGrupo || c.id === previo?.cuenta || c.divisa === registro?.divisa),
  );
  const laCuenta = todas.find((c) => c.id === cuenta);
  const elDestino = todas.find((c) => c.id === destino);
  // En una transferencia nueva, el monto va en la divisa de la cuenta de origen.
  const divisa = esTransferencia && !pataFija ? (laCuenta?.divisa ?? divisaPreferida) : (divisaElegida ?? laCuenta?.divisa ?? (previo?.divisa || divisaPreferida));
  const divisaDestino = elDestino?.divisa ?? divisa;
  const otraDivisa = esTransferencia && !pataFija && !!elDestino && divisaDestino !== divisa;
  const titulo = registro ? tApuntar.editarTitulo : duplicar ? ta.duplicarTitulo : editar ? t.app.editarTitulo : t.app.nuevoRegistro;
  // El símbolo de la divisa, como lo escribe la app junto al monto («S/», «$», «€»); sin símbolo conocido, el código.
  const simbolo = useMemo(() => {
    const p = moneyParts(1, divisa);
    return (p?.antes || divisa).trim();
  }, [divisa]);
  // Primero las monedas de tus cuentas, cada una con la cuenta a la que lleva; debajo, las demás.
  const monedas = useMemo(() => {
    const tuyas = monedasDeTusCuentas(cuentas ?? [], divisa);
    const lista = DIVISAS.includes(divisa) ? DIVISAS : [divisa, ...DIVISAS];
    return {
      tuyas: tuyas.map((c) => ({ codigo: c, cuenta: cuentas?.find((x) => x.id === cuentaParaMoneda(cuentas, cuenta, c))?.nombre ?? "" })),
      otras: lista.filter((c) => !tuyas.includes(c)).map((c) => ({ codigo: c, nombre: nombreDivisa(c) })),
    };
  }, [cuentas, cuenta, divisa]);

  // ─── El tipo de cambio ───────────────────────────────────────────────────────────────────────────────────────
  /** Un gasto o un ingreso en otra moneda que la tuya. Un borrador de la Bandeja no guarda tasa. */
  const otraQueLaTuya = enLaNube && !esTransferencia && !deGrupo && !ajuste && divisa !== divisaPreferida;
  /** Al editar sin cambiar de día ni de moneda se queda la tasa con la que se guardó. */
  const conLaSuya = otraQueLaTuya && !!registro && divisa === registro.divisa && fecha === registro.fecha;
  const tasaSuya = conLaSuya ? tasaDelDetalle(detalle, detalleFallo, divisaPreferida) : null;
  const tasaDelDia = useTasa(divisa, otraDivisa ? divisaDestino : divisaPreferida, fecha, otraDivisa || (otraQueLaTuya && (!conLaSuya || tasaSuya === "sin_tasa")));
  const tasa = tasaPuesta ?? (conLaSuya && typeof tasaSuya === "number" ? tasaSuya : tasaDelDia);
  const grupos = useMemo(
    () => (categorias ?? []).filter((c) => !c.oculta && c.es_ingreso === (tipo === "ingreso") && c.subcategorias.some((s) => !s.oculta)),
    [categorias, tipo],
  );
  const subVisibles = useMemo(() => new Set(grupos.flatMap((c) => c.subcategorias.filter((s) => !s.oculta).map((s) => s.id))), [grupos]);
  useEffect(() => {
    if (revisado.current.categorias || categorias === null) return;
    revisado.current.categorias = true;
    if (!subVisibles.has(aMedias!.subcategoria)) setSubcategoria("");
  }, [categorias]);

  /** Los registros de los que salen las categorías, cuentas y etiquetas recientes: los del Panel y, al abrir una lista, los últimos 200. */
  const [ultimos, setUltimos] = useState<Movimiento[] | null>(null);
  const pidiendoUltimos = useRef(false);
  const pedirUltimos = () => {
    if (pidiendoUltimos.current) return;
    pidiendoUltimos.current = true;
    getJson<{ movimientos: Movimiento[] }>(`/api/registros?limite=${LIMITE_FILAS}`).then(
      (r) => setUltimos(r.movimientos),
      () => {
        // Sin ellos quedan los del Panel; al volver a abrir una lista se piden otra vez.
        pidiendoUltimos.current = false;
      },
    );
  };
  const uso = ultimos ?? recientes ?? [];
  const subRecientes = useMemo(() => categoriasRecientes(uso, tipo, subVisibles), [ultimos, recientes, tipo, subVisibles]);

  // Hasta tres subcategorías sugeridas: las de tus últimos registros del mismo tipo, sin repetir y que sigan visibles.
  const sugeridas = useMemo(() => {
    const visibles = new Map<string, { id: string; nombre: string; icono: string | null; color: string | null }>();
    for (const c of grupos) for (const sc of c.subcategorias) if (!sc.oculta) visibles.set(sc.id, { id: sc.id, nombre: sc.nombre, icono: sc.icono ?? c.icono, color: c.color });
    const out: { id: string; nombre: string; icono: string | null; color: string | null }[] = [];
    for (const m of recientes ?? []) {
      const sc = m.subcategoria_id ? visibles.get(m.subcategoria_id) : undefined;
      if (sc && m.tipo === tipo && !out.some((o) => o.id === sc.id)) out.push(sc);
      if (out.length === 3) break;
    }
    return out;
  }, [grupos, recientes, tipo]);

  // ─── Descripciones que ya usaste ─────────────────────────────────────────────────────────────────────────────
  /** Lo último leído: con menos de 200 filas es TODO lo que contiene ese texto, y sirve para lo que se siga escribiendo. */
  const leido = useRef<{ q: string; filas: FilaParaSugerir[]; completo: boolean } | null>(null);
  const [base, setBase] = useState<Sugerencia[]>([]);
  /** Tras elegir una sugerencia no se vuelve a proponer nada hasta que se escriba otra cosa. */
  const [elegidaDesc, setElegidaDesc] = useState<string | null>(null);
  useEffect(() => {
    const q = normalizar(descripcion);
    if ([...q].length < MIN_LETRAS || detectar(descripcion)) return;
    const previo = leido.current;
    if (previo && previo.completo && q.includes(previo.q)) {
      setBase(indice(previo.filas));
      return;
    }
    let vigente = true;
    const id = window.setTimeout(() => {
      getJson<{ movimientos: Movimiento[] }>(`/api/registros?nota=${encodeURIComponent(descripcion.trim())}&limite=${LIMITE_FILAS}`).then(
        (r) => {
          if (!vigente) return;
          leido.current = { q, filas: r.movimientos, completo: r.movimientos.length < LIMITE_FILAS };
          setBase(indice(r.movimientos));
        },
        () => {
          // Las sugerencias son una ayuda: si no llegan, se escribe a mano como siempre.
        },
      );
    }, ESPERA_MS);
    return () => {
      vigente = false;
      window.clearTimeout(id);
    };
  }, [descripcion]);
  const descSugeridas = elegidaDesc === descripcion ? [] : sugerir(descripcion, tipo === "ingreso", base);

  /** Las etiquetas que hay, y sus nombres: los registros los traen sin su identificador. */
  const [catalogo, setCatalogo] = useState<OpcionesRegistros["etiquetas"] | null>(null);
  const faltanNombres = catalogo === null && (conIA || etiquetas.length > 0 || origen !== undefined || base.some((s) => s.etiquetas));
  useEffect(() => {
    if (editar || !faltanNombres) return;
    let vigente = true;
    getJson<OpcionesRegistros>("/api/registros/filtros").then(
      (r) => vigente && setCatalogo(r.etiquetas),
      // Sin los nombres no se proponen etiquetas; lo demás se rellena igual.
      () => vigente && setCatalogo([]),
    );
    return () => {
      vigente = false;
    };
  }, [faltanNombres]);

  const elegirDescripcion = (s: Sugerencia) => {
    setDescripcion(s.texto);
    setElegidaDesc(s.texto);
    amountRef.current?.focus();
    // Al editar, una sugerencia solo completa el texto (como la app).
    if (!conIA) return;
    // De nombres a identificadores. Con una que ya no está, o dos que se llaman igual, no se pone ninguna.
    const ids = (s.etiquetas ?? []).map((n) => (catalogo ?? []).filter((e) => e.nombre === n)).map((l) => (l.length === 1 ? l[0]!.id : null));
    const posible: Consenso = {
      cuenta: s.cuenta && visibles.some((c) => c.id === s.cuenta) ? s.cuenta : null,
      subcategoria: s.subcategoria && subVisibles.has(s.subcategoria) ? s.subcategoria : null,
      etiquetas: ids.length > 0 && ids.every((x): x is string => x !== null) ? ids : null,
    };
    const pone = loQueRellena(posible, { cuentaAMano: eligio.current, subcategoria, etiquetas, antes: rellenado.current });
    if (pone.cuenta) ponerCuenta(pone.cuenta);
    if (pone.subcategoria) cambiarSubcategoria(pone.subcategoria);
    if (pone.etiquetas) setEtiquetas(pone.etiquetas);
    rellenado.current = {
      cuenta: pone.cuenta ?? rellenado.current.cuenta,
      subcategoria: pone.subcategoria ?? rellenado.current.subcategoria,
      etiquetas: pone.etiquetas ?? rellenado.current.etiquetas,
    };
  };

  const olvidarTasa = () => {
    setTasaPuesta(null);
    setLlegan(null);
  };

  /** Otra cuenta: la moneda la sigue, y la tasa escrita era de la anterior. */
  const ponerCuenta = (id: string) => {
    setCuenta(id);
    if (!eligioDivisa.current) setDivisaElegida(null);
    if (id !== cuenta) olvidarTasa();
    if (esTransferencia && (!destino || destino === id)) setDestino(destinoAlAbrir(todas, filtro, id));
  };
  const cambiarCuenta = (id: string) => {
    eligio.current = true;
    ponerCuenta(id);
  };

  /** Una moneda de tus cuentas pasa a la cuenta que la tiene; otra se queda en la elegida, con su tipo de cambio. */
  const elegirMoneda = (codigo: string) => {
    const suya = cuentaParaMoneda(todas, cuenta, codigo);
    eligioDivisa.current = suya === null;
    if (suya !== null) cambiarCuenta(suya);
    setDivisaElegida(suya === null ? codigo : null);
    olvidarTasa();
  };

  /**
   * Rellenar con un favorito, como `prefillFromFavorite` de la app: tipo, monto (si tiene), cuenta y su divisa, destino de
   * una transferencia (si sigue sin archivar), categoría (si sigue visible), nota (si tiene) y etiquetas. Lo que el
   * favorito no trae se queda como estaba. El foco vuelve al monto.
   */
  const usarFavorito = (f: Favorito) => {
    setGastoElegido(null);
    setTipo(f.tipo);
    setError(null);
    setFavElegido(f.id);
    olvidarTasa();
    if (f.importe !== null && f.importe > 0) setImporte(f.importe.toFixed(2));
    const viva = (id: string | null) => !!id && visibles.some((c) => c.id === id);
    if (viva(f.cuenta)) cambiarCuenta(f.cuenta!);
    if (f.tipo === "transferencia") {
      setSubcategoria("");
      setNecesidad(null);
      setDestino(viva(f.destino) && f.destino !== f.cuenta ? f.destino! : "");
      setEtiquetas([]);
    } else {
      // La divisa del favorito si no es la de su cuenta (como la app: el importe la conserva); si no, la de la cuenta.
      const cuentaFav = visibles.find((c) => c.id === f.cuenta);
      const otra = !!f.divisa && !!cuentaFav && f.divisa !== cuentaFav.divisa;
      eligioDivisa.current = false;
      setDivisaElegida(otra ? f.divisa : null);
      const sigue = (categorias ?? []).some(
        (c) => !c.oculta && c.es_ingreso === (f.tipo === "ingreso") && c.subcategorias.some((s) => !s.oculta && s.id === f.subcategoria),
      );
      setSubcategoria(sigue ? f.subcategoria! : "");
      setNecesidad(sigue ? f.naturaleza : null);
      setEtiquetas(f.etiquetas);
    }
    if (f.nota?.trim()) {
      setDescripcion(f.nota.trim());
      setElegidaDesc(f.nota.trim());
    }
    setParte(null);
    window.setTimeout(() => amountRef.current?.select(), 0);
  };

  /** «Guardar como favorito»: el editor, con lo escrito. El nombre, la descripción o la categoría. */
  const guardarComoFavorito = () => {
    const sub = (categorias ?? []).flatMap((c) => c.subcategorias).find((x) => x.id === subcategoria);
    const n = importeDeLaCuenta(importe);
    setNuevoFavorito({
      tipo,
      nombre: descripcion.trim() || sub?.nombre || "",
      importe: n !== null && n > 0 ? n : null,
      cuenta: cuenta || null,
      destino: esTransferencia ? destino || null : null,
      subcategoria: esTransferencia ? null : subcategoria || null,
      nota: descripcion.trim() || null,
      divisa: esTransferencia ? (laCuenta?.divisa ?? null) : divisa,
      etiquetas: esTransferencia ? [] : etiquetas,
      naturaleza: tipo === "gasto" && subcategoria ? necesidad : null,
    });
  };

  // ─── El monto ────────────────────────────────────────────────────────────────────────────────────────────────
  const cuentaEscrita = evaluarImporte(importe);
  const resultado = cuentaEscrita?.cuenta && cuentaEscrita.valor > 0 ? moneyCompleto(cuentaEscrita.valor, divisa) : null;
  const monto = importeDeLaCuenta(importe);
  /** «≈ S/ 44.38»: lo que es ese importe en tu moneda, con la tasa a la vista. */
  const equivale = otraQueLaTuya && tasa !== null && monto !== null ? moneyCompleto(convertido(monto, tasa), divisaPreferida) : null;
  /** Lo que llega, calculado; menos de un céntimo no es un importe. */
  const llegaCalculado = otraDivisa && tasa !== null && monto !== null ? Math.max(0.01, convertido(monto, tasa)) : null;
  /** Un registro viejo sin categoría se puede corregir sin ponérsela; uno nuevo, o uno que la tenía, la lleva siempre. */
  const pideCategoria = enLaNube && !esTransferencia && !deGrupo && !ajuste && !(registro && !registro.subcategoria_id && tipo === registro.tipo);

  const abrirCalendario = () => {
    const el = dateRef.current;
    if (!el) return;
    try {
      el.showPicker();
    } catch {
      el.focus();
    }
  };

  /** El texto de por qué no se guardó en la nube. */
  const textoDeError = (err: unknown): string => {
    const motivo = motivoDeEscritura(err);
    const campo = motivo.startsWith("campo:") ? motivo.slice(6) : null;
    if (campo === "importe") return t.grp.errores.importe!;
    if (campo === "devolucion_de") return tDevolucion.fallo;
    return tApuntar.noGuardado[(campo ?? motivo) as keyof typeof tApuntar.noGuardado] ?? tApuntar.noGuardado.otro;
  };

  /** La necesidad que trae la categoría elegida. */
  const naturaleza = grupos.flatMap((c) => c.subcategorias).find((x) => x.id === subcategoria)?.naturaleza;
  const cambiarSubcategoria = (id: string) => {
    // Otra categoría trae su necesidad, como en la app.
    if (id !== subcategoria) setNecesidad(null);
    setSubcategoria(id);
    setError(null);
  };

  // ─── El gasto de una devolución ──────────────────────────────────────────────────────────────────────────────
  /** Un ingreso nuevo, o uno guardado corriente. Un borrador enviado desde la web no tiene dónde guardarlo. */
  const puedeDevolver = tipo === "ingreso" && enLaNube && !ajuste && !deGrupo && (!origen || (edicion?.clase === "todo" && !edicion.receta));
  const gasto = puedeDevolver ? gastoElegido : null;
  const elegirGasto = (id: string | null) => {
    setError(null);
    setNecesidad(null);
    setGastoElegido(id);
    // Al quitarlo, uno guardado vuelve a la categoría que tenía, o a «Reembolsos» si ya era una devolución; uno nuevo, sin ella.
    setSubcategoria(id || !registro ? "" : yaDevolvia ? (subDeReembolsos(grupos) ?? "") : (registro.subcategoria_id ?? ""));
  };
  const devolucion = useDevolucion({
    gasto,
    onGasto: elegirGasto,
    sin: yaDevolvia && registro ? registro.id : null,
    para: {
      nombre: descripcion,
      importe: monto,
      divisa,
      enPreferida: monto === null ? null : divisa === divisaPreferida ? monto : tasa !== null ? convertido(monto, tasa) : null,
    },
    dia: fecha,
    // La tasa escrita a mano, si el gasto está en tu moneda.
    tasa: tasaPuesta !== null && otraQueLaTuya ? { a: divisaPreferida, vale: tasaPuesta } : null,
    deshabilitado: sending,
  });
  const cambianEtiquetas = edicion !== null && [...etiquetas].sort().join() !== [...edicion.etiquetas].sort().join();

  const sinTocarMonto = ajuste && importe === previo?.importe.toFixed(2);
  /** Lo que se guarda de un registro que no es un gasto ni un ingreso tuyo, o `null` si lo es. */
  const datosDeLaClase = (n: number): ClasificarDeGrupo | EditarAjuste | null => {
    if (!registro) return null;
    if (deGrupo) {
      return {
        tipo: "grupo",
        ...(cuenta !== (registro.cuenta_id ?? "") ? { cuenta } : {}),
        ...(subcategoria && subcategoria !== registro.subcategoria_id ? { subcategoria } : {}),
        ...(cambianEtiquetas ? { etiquetas } : {}),
      };
    }
    if (!ajuste) return null;
    return { tipo: "ajuste", fecha, ...(montoFijo || sinTocarMonto ? {} : { importe: n }), ...(descripcion.trim() !== (registro.nota ?? "").trim() ? { nota: descripcion.trim() } : {}) };
  };

  /** ¿Es la nota que la web pone sola en una pata de esta transferencia? */
  const esLaDeSiempre = (nota: string | null, nombre: (id: string) => string) =>
    pareja !== null && [tApuntar.transferenciaA(nombre(pareja.entra.cuenta ?? "")), tApuntar.transferenciaDe(nombre(pareja.sale.cuenta ?? ""))].includes(nota ?? "");

  /**
   * «Compartido» (`PersonalToGroupConversionLogic`): un gasto tuyo, en una cuenta sin archivar y en su moneda. Con «Mi parte» o con
   * cambios sin guardar sale apagado y dice por qué: pasa lo que está guardado.
   */
  const compartible = !!registro && !!onPasado && edicion?.clase === "todo" && registro.tipo === "gasto" && (registro.importe ?? 0) < 0;
  const suCuenta = compartible ? todas.find((c) => c.id === registro.cuenta_id) : undefined;
  const cambiado =
    !!registro &&
    (tipo !== (yaDevolvia ? "ingreso" : registro.tipo) || gasto !== yaDevolvia || monto !== previo?.importe || descripcion.trim() !== (registro.nota ?? "").trim() || cuenta !== (registro.cuenta_id ?? "") || subcategoria !== (yaDevolvia ? "" : (registro.subcategoria_id ?? "")) ||
      fecha !== registro.fecha || divisa !== registro.divisa || tasaPuesta !== null || cambianEtiquetas || (edicion !== null && (necesidad !== edicion.necesidad || JSON.stringify(parte) !== JSON.stringify(edicion.parte))));
  const porQueNoSeComparte = edicion?.parte ? ta.quitaMiParte : cambiado ? ta.guardaAntes : null;

  /** Lo escrito, para recuperarlo si la hoja se va sin guardar. */
  const escrito: RegistroAMedias = { tipo, importe, descripcion, subcategoria, cuenta, destino: esTransferencia ? destino : "", fecha, divisa: divisaElegida, etiquetas, necesidad, parte, devolucion: gasto };
  const huella = JSON.stringify(escrito);
  useEffect(() => {
    if (deCero) guardarElMio(escrito);
  }, [huella]);

  /** ¿Se perdería algo al cerrar? En uno nuevo, lo escrito; en lo demás, lo que ya no es como llegó. */
  const llego = previo ?? { tipo: "gasto" as const, importe: inicial?.importe ?? 0, descripcion: inicial?.descripcion ?? "", subcategoria: "", cuenta, fecha: todayKey(), divisa };
  const lleva = pareja ? { importe: pareja.sale.importe, cuenta: pareja.sale.cuenta ?? "", destino: pareja.entra.cuenta ?? "" } : { importe: llego.importe, cuenta: llego.cuenta, destino: "" };
  const hayCambios = deCero
    ? tieneContenido(escrito)
    : tipo !== (yaDevolvia ? "ingreso" : llego.tipo) ||
      gasto !== yaDevolvia ||
      importe !== lleva.importe.toFixed(2) ||
      descripcion.trim() !== (llego.descripcion ?? "").trim() ||
      subcategoria !== (yaDevolvia ? "" : llego.subcategoria) ||
      // Una copia de una cuenta archivada llega sin cuenta: eso no lo cambió nadie.
      (cuenta !== lleva.cuenta && !(duplicar && !cuenta)) ||
      (esTransferencia && destino !== lleva.destino) ||
      fecha !== llego.fecha ||
      (!esTransferencia && !!llego.divisa && divisa !== llego.divisa) ||
      llegan !== null ||
      (!pareja && tasaPuesta !== null) ||
      (edicion ? cambianEtiquetas || necesidad !== edicion.necesidad || JSON.stringify(parte) !== JSON.stringify(edicion.parte) : etiquetas.length > 0 || parte !== null);
  const { intentar: cerrarHoja, pregunta } = useDescartar(
    hayCambios,
    () => {
      if (deCero) guardarElMio(null);
      onClose();
    },
    conIA || duplicar ? tNuevo.descartarRegistro : undefined,
  );

  /** Lo de este registro fuera; el tipo, el día, la cuenta y la divisa se quedan: suelen repetirse. */
  const vaciar = () => {
    setImporte("");
    olvidarTasa();
    eligio.current = false;
    rellenado.current = SIN_CONSENSO;
    setDescripcion("");
    setElegidaDesc(null);
    setSubcategoria("");
    setGastoElegido(null);
    setNecesidad(null);
    setFavElegido(null);
    setEtiquetas([]);
    setParte(null);
    setRecuperado(false);
    setError(null);
    amountRef.current?.focus();
  };
  const empezarDeCero = () => {
    vaciar();
    setTipo("gasto");
    setFecha(todayKey());
    setDivisaElegida(null);
    eligioDivisa.current = false;
    setCuenta(primera);
    setDestino("");
  };

  // ─── «#», «!» y «@» en la descripción ────────────────────────────────────────────────────────────────────────
  /** El texto con el que se cerró la lista (Esc): no vuelve hasta que se escriba otra cosa. */
  const [sinLista, setSinLista] = useState<string | null>(null);
  const [mencionada, setMencionada] = useState(0);
  const mencion = enLaNube && !esTransferencia && !deGrupo && !ajuste && sinLista !== descripcion ? detectar(descripcion) : null;
  const signo = mencion?.signo;
  useEffect(() => {
    if (signo) pedirUltimos();
  }, [signo]);
  const agregarEtiqueta = (e: { id: string; nombre: string }) => setCatalogo((c) => [...(c ?? []), e]);
  const opcionesDeMencion: OpcionDeMencion[] = !mencion
    ? []
    : mencion.signo === "#"
      ? etiquetas.length >= ETIQUETAS_MAX || !catalogo
        ? []
        : [
            ...casan(porUso(catalogo.filter((e) => !etiquetas.includes(e.id)), (e) => e.nombre, usados(uso, (m) => m.etiquetas ?? [])), mencion.consulta, (e) => e.nombre).map((e) => ({
              clave: e.id,
              texto: `#${e.nombre}`,
              elegir: () => setEtiquetas([...etiquetas, e.id]),
            })),
            ...[porCrear(catalogo, mencion.consulta)].filter((n) => n !== null).map((n) => ({
              clave: "nueva",
              texto: tNuevo.crearEtiqueta(n),
              nueva: true,
              elegir: () =>
                void crearEtiqueta(n).then((r) => {
                  if ("error" in r) return setError(r.error);
                  agregarEtiqueta(r);
                  setEtiquetas((x) => [...x, r.id]);
                }),
            })),
          ]
      : mencion.signo === "!"
        ? (mencion.consulta
            ? porUso(filtrar(opcionesDe(grupos), mencion.consulta), (o) => o.id, subRecientes)
            : subRecientes.flatMap((x) => opcionesDe(grupos).find((o) => o.id === x) ?? [])
          )
            .slice(0, MAX_MENCIONES)
            .map((o) => ({ clave: o.id, texto: o.nombre, icono: o.icono, color: o.color, elegir: () => cambiarSubcategoria(o.id) }))
        : casan(porUso(opcionesCuenta, (c) => c.id, usados(uso, (m) => [m.cuenta_id])), mencion.consulta, (c) => c.nombre).map((c) => ({
            clave: c.id,
            texto: [c.nombre, c.divisa].filter(Boolean).join(" · "),
            icono: c.icono,
            color: c.color,
            elegir: () => cambiarCuenta(c.id),
          }));
  const laMencionada = Math.min(mencionada, opcionesDeMencion.length - 1);
  const elegirMencion = (i: number) => {
    const o = opcionesDeMencion[i];
    if (!o || !mencion) return;
    const queda = sinMencion(descripcion, mencion);
    setDescripcion(queda ? `${queda} ` : "");
    setMencionada(0);
    o.elegir();
    descRef.current?.focus();
  };
  const alTeclearDescripcion = (e: KeyboardEvent<HTMLInputElement>) => {
    if (!teclaDeMencion(e, opcionesDeMencion.length, laMencionada, { mover: setMencionada, elegir: elegirMencion, cerrar: () => setSinLista(descripcion) })) alTeclear(e);
  };

  // ─── Lo que falta para guardar ───────────────────────────────────────────────────────────────────────────────
  /** Una cuenta recién creada que aún no llegó: sin ella no se sabe la moneda. */
  const esperaCuenta = conIA && ((cuenta !== "" && !laCuenta) || (esTransferencia && destino !== "" && !elDestino));
  const falta = faltanCuentas || esperaDetalle
    ? null
    : faltaParaGuardar({
        monto: montoFijo || sinTocarMonto || monto !== null,
        cuentas: !enLaNube || deGrupo || ajuste || pataFija ? null : esTransferencia ? { origen: cuenta, destino } : { cuenta },
        categoria: !pideCategoria || subcategoria !== "" || gasto !== null,
      });
  const noSePuede = sending || faltanCuentas || esperaDetalle || esperaCuenta || falta !== null;

  const send = async (otro: boolean) => {
    if (sending || faltanCuentas || esperaDetalle || esperaCuenta) return;
    // Un ajuste de cero se puede fechar o anotar sin inventarle un monto.
    const n = registro && (montoFijo || sinTocarMonto) ? Math.abs(registro.importe ?? 0) : importeDeLaCuenta(importe);
    if (n === null) {
      // El de Grupos dice lo mismo y además lo de los dos decimales.
      setError(t.grp.errores.importe!);
      amountRef.current?.focus();
      return;
    }
    const deClase = datosDeLaClase(n);
    if (enLaNube && !deClase && !cuenta) {
      setError(tApuntar.noGuardado.cuenta);
      return;
    }
    if (pideCategoria && !subcategoria && !gasto) {
      setError(tApuntar.faltaCategoria);
      return;
    }
    let destinoLlega: number | null = null;
    if (esTransferencia && !pataFija) {
      if (!destino || destino === cuenta) {
        setError(tApuntar.noGuardado.cuenta_destino);
        return;
      }
      if (otraDivisa && llegan?.trim()) {
        destinoLlega = importeDeLaCuenta(llegan);
        if (destinoLlega === null) {
          setError(tApuntar.noGuardado.importe_destino);
          return;
        }
      } else if (llegan === null) destinoLlega = llegaCalculado;
    }
    setSending(true);
    setError(null);
    try {
      if (enLaNube) {
        if (registro && deClase) {
          await editarMovimiento(registro.id, deClase);
          onSent(false, tNuevo.cambiosGuardados);
          return;
        }
        const nombre = (id: string) => todas.find((c) => c.id === id)?.nombre ?? "";
        const datos: DatosRegistro = esTransferencia
          ? {
              tipo,
              importe: n,
              cuenta,
              nota: descripcion.trim(),
              fecha,
              ...(pataFija
                ? {}
                : {
                    cuenta_destino: destino,
                    importe_destino: destinoLlega,
                    nota_salida: tApuntar.transferenciaA(nombre(destino)),
                    nota_entrada: tApuntar.transferenciaDe(nombre(cuenta)),
                  }),
            }
          : {
              tipo,
              importe: n,
              divisa,
              cuenta,
              // Con su gasto, la categoría es la de él. Al quitarlo hay que decirlo: sin `devolucion_de` seguiría unido.
              ...(gasto ? { devolucion_de: gasto } : { subcategoria: subcategoria || null, ...(registro && yaDevolvia ? { devolucion_de: null } : {}) }),
              nota: descripcion.trim(),
              fecha,
              ...(otraQueLaTuya && tasaPuesta !== null ? { tasa: tasaPuesta } : {}),
              ...(!registro && etiquetas.length > 0 ? { etiquetas } : {}),
              ...(registro && edicion && tipo === "gasto" && (necesidad !== edicion.necesidad || subcategoria !== (registro?.subcategoria_id ?? "")) ? { necesidad } : {}),
              ...(!registro && tipo === "gasto" && subcategoria && necesidad ? { necesidad } : {}),
              ...(!registro && tipo === "gasto" && parte ? { parte } : {}),
              ...(registro && edicion && tipo === "gasto" && JSON.stringify(parte) !== JSON.stringify(edicion.parte) ? { parte } : {}),
            };
        if (cambianEtiquetas) datos.etiquetas = etiquetas;
        // «Transferencia a Efectivo» es la nota de una pata: en la copia, cada una vuelve a decir la suya.
        if (duplicar && pareja && esLaDeSiempre(duplicar.nota, nombre) && descripcion.trim() === (duplicar.nota ?? "").trim()) datos.nota = "";
        // Al editar, la nota solo viaja si cambió: una nota del iPhone con saltos de línea o más larga que el
        // campo no se reescribe por cambiar el importe.
        if (registro && descripcion.trim() === (registro.nota ?? "").trim()) {
          // «Transferencia a Efectivo» deja de ser verdad con otra cuenta: cada pata vuelve a decir la suya.
          const eraLaDeSiempre =
            pareja !== null &&
            (cuenta !== pareja.sale.cuenta || destino !== pareja.entra.cuenta) &&
            esLaDeSiempre(registro.nota, nombre);
          if (eraLaDeSiempre) datos.nota = "";
          else delete datos.nota;
        }
        if (registro) {
          await editarMovimiento(registro.id, datos);
          recordarCuenta(cuenta);
          onSent(false, tNuevo.cambiosGuardados);
          return;
        }
        const { id } = await crearMovimiento(datos);
        recordarCuenta(cuenta);
        if (deCero) guardarElMio(null);
        if (otro) vaciar();
        onSent(otro, undefined, { id, texto: textoGuardado(datos, divisa) });
        return;
      }
      const datos = { tipo, importe: n, divisa, descripcion: descripcion.trim(), fecha, cuenta: cuenta || null, subcategoria: subcategoria || null };
      await postJson("/api/borradores/editar", { id: editar!.id, ...datos });
      onSent();
    } catch (err) {
      if (enLaNube) {
        setError(textoDeError(err));
        return;
      }
      const body = err instanceof ApiError ? err.body : {};
      const key =
        body.error === "tope_diario" || body.error === "recogido" ? String(body.error) : typeof body.campo === "string" ? body.campo : "otro";
      setError(t.app.errores[key] ?? t.app.errores.otro!);
    } finally {
      setSending(false);
    }
  };

  /** ⌘/Ctrl+Intro: «Agregar otro». */
  const alTeclear = (e: KeyboardEvent<HTMLElement>) => {
    if (!editar && !origen && e.key === "Enter" && (e.metaKey || e.ctrlKey) && !e.altKey && !e.shiftKey) {
      e.preventDefault();
      void send(true);
    }
  };

  const notaDelPie = (): string => {
    if (!enLaNube) return t.app.apuntarNota;
    if (deGrupo) return edicion?.clase === "parte" ? tv.grupoParte : tv.grupoPagado;
    if (detalle && pataFija) return tApuntar.soloNotaYFecha;
    return ajuste && edicion?.monto_en_su_cuenta ? tv.montoEnSuCuenta : tApuntar.nota;
  };

  const dias = [haceDias(0), haceDias(1), haceDias(2)];
  const otroDia = !dias.includes(fecha);
  /** La pista de los atajos, donde valen: se ve al escribir la descripción. */
  const conAtajos = enLaNube && !esTransferencia && !deGrupo && !ajuste;

  const cierreIA = useRef<(() => void) | null>(null);
  const cerrarIA = () => (cierreIA.current ? cierreIA.current() : onClose());
  const cabecera = (
    <div className="nr-h">
      <h2>{modoIA && !faltanCuentas ? tCaptura.conIA : titulo}</h2>
      <button className="ib" type="button" onClick={conIA && modoIA && !faltanCuentas ? cerrarIA : cerrarHoja} aria-label={t.app.cancelar}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );

  // Las cuentas van primero: sin ellas la lectura no sabría a cuál apuntar.
  if (conIA && modoIA && !faltanCuentas) {
    return (
      <Hoja className="nr" etiqueta={tCaptura.conIA} onClose={cerrarIA}>
        {cabecera}
        <CapturaIA
          modo={modoIA}
          onModo={setModoIA}
          cuentas={visibles}
          categorias={categorias}
          divisaPreferida={divisaPreferida}
          onGuardado={() => onSent(true)}
          onTerminado={() => onSent(false)}
          onAMano={() => setModoIA(null)}
          onCerrar={onClose}
          onEnBandeja={(n) => onSent(true, tCaptura.quedaronEnBandeja(n))}
          onDividir={onDividir}
          cierre={cierreIA}
        />
        {fallo ? (
          <p className="err" role="alert">
            {tc.sinCuentas}{" "}
            <button className="btn-s" type="button" onClick={onReintentar}>
              {t.app.reintentar}
            </button>
          </p>
        ) : null}
      </Hoja>
    );
  }

  return (
    <>
    <Hoja className="nr" etiqueta={titulo} onClose={cerrarHoja} onSubmit={() => void send(false)} inicial={amountRef}>
      {cabecera}
      {duplicar ? <p className="nr-pista nr-copia">{ta.duplicado}</p> : null}
      {recuperado ? (
        <p className="nr-recuperado" role="status">
          {tNuevo.recuperado}{" "}
          <button className="btn-s btn-xs" type="button" onClick={empezarDeCero}>
            {tNuevo.deCero}
          </button>
        </p>
      ) : null}

      {conIA ? (
        <div className="nr-ia" role="group" aria-label={tCaptura.conIA}>
          <span className="nr-ia-t">
            <Sparkles aria-hidden={true} focusable={false} />
            {tCaptura.conIA}
          </span>
          <button type="button" className="nr-chip" onClick={() => setModoIA("texto")} disabled={faltanCuentas}>
            <PenLine aria-hidden={true} focusable={false} />
            {tCaptura.modoTexto}
          </button>
          <button type="button" className="nr-chip" onClick={() => setModoIA("foto")} disabled={faltanCuentas}>
            <Camera aria-hidden={true} focusable={false} />
            {tCaptura.modoFoto}
          </button>
          <button type="button" className="nr-chip" onClick={() => setModoIA("voz")} disabled={faltanCuentas}>
            <Mic aria-hidden={true} focusable={false} />
            {tCaptura.modoVoz}
          </button>
        </div>
      ) : null}

      {origen?.tipo === "transferencia" || deGrupo || ajuste || soloGastos ? null : (
        <div className="nr-tipo" role="group" aria-label={t.app.tipo}>
          {/* Un borrador de la Bandeja no puede ser transferencia; un registro no cambia a transferencia ni deja de serlo. */}
          {(editar || origen ? (["gasto", "ingreso"] as const) : (["gasto", "ingreso", "transferencia"] as const)).map((x) => (
            <button
              key={x}
              type="button"
              aria-pressed={tipo === x}
              onClick={() => {
                setTipo(x);
                if (x !== tipo) setGastoElegido(null);
                setSubcategoria("");
                setNecesidad(null);
                setError(null);
                setFavElegido(null);
                if (!origen) setEtiquetas([]);
                if (conIA) setParte(null);
                rellenado.current = { ...rellenado.current, subcategoria: null, etiquetas: null };
                olvidarTasa();
                if (x === "transferencia" && !destino) setDestino(destinoAlAbrir(todas, filtro, cuenta));
              }}
            >
              {x === "gasto" ? t.app.gasto : x === "ingreso" ? t.app.ingreso : tApuntar.transferencia}
            </button>
          ))}
        </div>
      )}

      {conIA && favs.lista ? (
        <FilaFavoritos
          favoritos={favs.lista}
          tipo={tipo}
          elegido={favElegido}
          cuentas={todas}
          categorias={categorias}
          onUsar={usarFavorito}
          onVerTodos={() => setVerFavoritos(true)}
        />
      ) : null}

      <div className={`nr-amt${tipo === "ingreso" ? " in" : ""}${esTransferencia ? " tr" : ""}`}>
        <label className="nr-pregunta" htmlFor="nr-importe">
          {esTransferencia ? tApuntar.cuantoTransferiste : tipo === "ingreso" ? t.app.cuantoRecibiste : t.app.cuantoGastaste}
        </label>
        <span className="nr-cifra">
          <label className="nr-cur" title={tApuntar.divisa}>
            <span aria-hidden="true">{simbolo}</span>
            <ChevronDown aria-hidden={true} focusable={false} />
            <select
              aria-label={`${tApuntar.divisa}: ${divisa}`}
              value={divisa}
              disabled={esTransferencia || deGrupo || ajuste}
              onChange={(e) => elegirMoneda(e.target.value)}
              onKeyDown={alTeclear}
            >
              {monedas.tuyas.length > 0 ? (
                <optgroup label={tApuntar.tusCuentas}>
                  {monedas.tuyas.map((d) => (
                    <option key={d.codigo} value={d.codigo}>
                      {d.cuenta ? `${d.codigo} · ${d.cuenta}` : d.codigo}
                    </option>
                  ))}
                </optgroup>
              ) : null}
              <optgroup label={tApuntar.otrasMonedas}>
                {monedas.otras.map((d) => (
                  <option key={d.codigo} value={d.codigo}>
                    {d.nombre ? `${d.codigo} · ${d.nombre}` : d.codigo}
                  </option>
                ))}
              </optgroup>
            </select>
          </label>
          <input
            id="nr-importe"
            ref={amountRef}
            inputMode="decimal"
            autoComplete="off"
            aria-label={t.app.importe}
            aria-describedby={resultado ? "nr-resultado" : undefined}
            placeholder="0.00"
            value={importe}
            onChange={(e) => {
              setImporte(e.target.value);
              // Lo que llega se vuelve a calcular con la tasa, también si salió de escribir la cifra a mano.
              if (tasaPuesta !== null) setLlegan(null);
            }}
            onKeyDown={alTeclear}
            readOnly={montoFijo}
            maxLength={40}
            // El ancho sigue a lo escrito, para que la cifra quede centrada con su divisa (como en la app).
            style={{ width: `${Math.max(4, importe.length) + 0.4}ch` }}
          />
        </span>
        {resultado ? (
          <span className="nr-resultado" id="nr-resultado">
            = {resultado}
          </span>
        ) : null}
        {equivale ? <span className="nr-equivale">≈ {equivale}</span> : null}
        {otraQueLaTuya && tasa !== null ? <CapsulaTasa de={divisa} a={divisaPreferida} tasa={tasa} escrita={tasaPuesta} dia={fecha} onCambio={setTasaPuesta} /> : null}
      </div>

      {otraDivisa ? (
        <div className="nr-llega">
          <label className="nr-llegan">
            <span>{tApuntar.llegan(divisaDestino)}</span>
            <input
              inputMode="decimal"
              autoComplete="off"
              value={llegan ?? llegaCalculado?.toFixed(2) ?? ""}
              onChange={(e) => {
                setLlegan(e.target.value);
                const n = importeDeLaCuenta(e.target.value);
                if (n !== null && monto !== null) setTasaPuesta(n / monto);
                else if (!e.target.value.trim()) setTasaPuesta(null);
              }}
              onKeyDown={alTeclear}
              placeholder="0.00"
              maxLength={40}
              aria-describedby={tasa === null ? "nr-llegan-pista" : undefined}
            />
            {tasa === null ? <small id="nr-llegan-pista">{tApuntar.llegaPista}</small> : null}
          </label>
          {tasa !== null ? (
            <CapsulaTasa
              de={divisa}
              a={divisaDestino}
              tasa={tasa}
              escrita={tasaPuesta}
              dia={fecha}
              onCambio={(x) => {
                setTasaPuesta(x);
                setLlegan(null);
              }}
            />
          ) : null}
        </div>
      ) : null}

      <input
        className="nr-desc"
        ref={descRef}
        aria-label={t.app.descripcion}
        aria-describedby={conAtajos ? "nr-atajos" : undefined}
        role={mencion ? "combobox" : undefined}
        aria-expanded={mencion ? opcionesDeMencion.length > 0 : undefined}
        aria-controls={opcionesDeMencion.length > 0 ? ID_LISTA : undefined}
        aria-autocomplete={mencion ? "list" : undefined}
        aria-activedescendant={opcionesDeMencion.length > 0 ? idDeOpcion(laMencionada) : undefined}
        value={descripcion}
        onChange={(e) => {
          setDescripcion(e.target.value);
          setMencionada(0);
        }}
        onKeyDown={alTeclearDescripcion}
        placeholder={t.app.descripcionEj}
        maxLength={NOTA_MAX}
        autoComplete="off"
        readOnly={deGrupo}
      />
      {conAtajos ? (
        <p className="nr-pista nr-atajos" id="nr-atajos">
          {tNuevo.atajos}
        </p>
      ) : null}
      {opcionesDeMencion.length > 0 ? (
        <ListaMenciones opciones={opcionesDeMencion} activa={laMencionada} onMover={setMencionada} onElegir={elegirMencion} />
      ) : null}
      {!mencion && descSugeridas.length > 0 && !esTransferencia && !deGrupo && !ajuste ? (
        <div className="nr-desc-sug" role="group" aria-label={tApuntar.sugerencias}>
          {descSugeridas.map((s) => (
            <button key={s.normalizado} type="button" className="nr-chip nr-chip-txt" onClick={() => elegirDescripcion(s)}>
              {s.texto}
            </button>
          ))}
        </div>
      ) : null}

      {suCuenta && !suCuenta.archivada && suCuenta.divisa === registro?.divisa ? (
        <div className="nr-compartir">
          <button type="button" className="nr-chip" disabled={porQueNoSeComparte !== null} aria-describedby={porQueNoSeComparte ? "nr-compartir-no" : undefined} onClick={() => setPasando(true)}>
            <Users size={15} aria-hidden={true} focusable={false} />
            {ta.compartido}
          </button>
          {porQueNoSeComparte ? (
            <p className="nr-pista" id="nr-compartir-no">
              {porQueNoSeComparte}
            </p>
          ) : null}
        </div>
      ) : null}
      {deCero && tipo === "gasto" ? (
        <div className="nr-compartir">
          <button type="button" className="nr-chip" disabled={faltanCuentas || parte !== null} aria-describedby={parte ? "nr-compartir-no" : undefined} onClick={() => setEncima("compartido")}>
            <Users size={15} aria-hidden={true} focusable={false} />
            {ta.compartido}
          </button>
          {laCuenta?.tipo === "Tarjeta de crédito" && !parte ? (
            <button type="button" className="nr-chip" onClick={() => setEncima("cuotas")}>
              <CreditCard size={15} aria-hidden={true} focusable={false} />
              {tNuevo.enCuotas}
            </button>
          ) : null}
          {parte ? (
            <p className="nr-pista" id="nr-compartir-no">
              {tNuevo.compartirQuitaMiParte}
            </p>
          ) : null}
        </div>
      ) : null}

      <Campo nombre={t.app.fecha}>
        <div className="nr-dias" role="group" aria-label={t.app.fecha} onKeyDown={alTeclear}>
          {[tApuntar.hoy, tApuntar.ayer, tApuntar.anteayer].map((nombre, i) => (
            <button key={nombre} type="button" className="nr-dia-b" aria-pressed={fecha === dias[i]} disabled={deGrupo} onClick={() => setFecha(dias[i]!)}>
              {nombre}
            </button>
          ))}
          <label className={`nr-dia${otroDia ? " on" : ""}`}>
            <Calendar aria-hidden={true} focusable={false} />
            {otroDia ? <span aria-hidden="true">{dayLabel(fecha)}</span> : null}
            <input
              ref={dateRef}
              type="date"
              aria-label={t.app.fecha}
              value={fecha}
              max={todayKey()}
              onChange={(e) => setFecha(e.target.value || todayKey())}
              onClick={abrirCalendario}
              onFocus={() => setVerFuturos(true)}
              disabled={deGrupo}
              required
            />
          </label>
        </div>
        {deCero && (verFuturos || otroDia) ? (
          <p className="nr-pista">
            {tNuevo.diasQueVienen.antes}
            <a
              href={pathOf("pagos", "panel")}
              onClick={(e) => {
                if (e.metaKey || e.ctrlKey || e.shiftKey) return;
                // Lo escrito queda a medias: al volver a abrir la hoja, sigue ahí.
                e.preventDefault();
                nav().ir(pathOf("pagos", "panel"));
              }}
            >
              {tNuevo.diasQueVienen.enlace}
            </a>
            {tNuevo.diasQueVienen.despues}
          </p>
        ) : null}
      </Campo>

      {esTransferencia || ajuste || edicion?.receta ? null : (
        <Campo nombre={t.app.categoria}>
          {gasto ? null : (
          <div className="nr-sug" role="group" aria-label={t.app.categoria}>
            {sugeridas.map((sc) => {
              const Icono = iconoLucide(sc.icono);
              return (
                <button key={sc.id} type="button" className="nr-chip" aria-pressed={subcategoria === sc.id} onClick={() => cambiarSubcategoria(subcategoria === sc.id ? "" : sc.id)}>
                  <span className="nr-chip-ic" style={{ background: colorSeguro(sc.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
                    <Icono size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
                  </span>
                  {sc.nombre}
                </button>
              );
            })}
            <SelectorCategoria
              grupos={grupos}
              valor={subcategoria}
              onCambio={cambiarSubcategoria}
              deshabilitado={categorias === null}
              ninguna={pideCategoria || deGrupo ? undefined : t.app.sinCategoria}
              falta={error === tApuntar.faltaCategoria && !subcategoria}
              recientes={subRecientes}
              onAbrir={pedirUltimos}
            />
          </div>
          )}
          {puedeDevolver ? devolucion.campo : null}
        </Campo>
      )}

      {(edicion ? edicion.clase === "todo" : enLaNube && !registro) && tipo === "gasto" && subcategoria ? (
        <Campo nombre={tRegistros.necesidad}>
          <SelectorNecesidad valor={necesidad} deCategoria={esNecesidad(naturaleza) ? naturaleza : "sin_clasificacion"} nombre={tRegistros.necesidad} onCambio={setNecesidad} />
        </Campo>
      ) : null}

      {(edicion ? !ajuste && !pataFija : conIA && !esTransferencia) ? (
        <Campo nombre={t.app.etiquetas}>
          <SelectorEtiquetas catalogo={catalogo} elegidas={etiquetas} onCambio={setEtiquetas} onCrear={agregarEtiqueta} />
        </Campo>
      ) : null}

      {tipo === "gasto" && (conIA || (edicion?.clase === "todo" && (duplicar || !detalle?.cuotas))) ? (
        <Campo nombre={tv.miParte}>
          <MiParte
            parte={parte}
            monto={monto}
            divisa={divisa}
            onCambio={(p, m) => {
              setParte(p);
              if (m !== null) setImporte(m.toFixed(2));
            }}
          />
        </Campo>
      ) : null}

      <div className="nr-dos" onKeyDown={alTeclear}>
        <Campo nombre={esTransferencia && !pataFija ? tNuevo.origen : t.app.cuenta}>
          <SelectorCuenta
            nombre={esTransferencia && !pataFija ? tNuevo.origen : t.app.cuenta}
            vacio={(cuentas === null && !fallo) || (cuenta && esperaCuenta) ? t.cargando : esTransferencia && !pataFija ? tNuevo.origen : t.app.cuenta}
            cuentas={opcionesCuenta}
            valor={cuenta}
            // La cuenta de un gasto de grupo que pagó otro es la de Grupos, que no está entre las tuyas.
            puesta={registro && !laCuenta ? (registro.cuenta ?? t.app.sinCuenta) : undefined}
            ninguna={editar ? t.app.sinCuenta : undefined}
            deshabilitado={cuentas === null || pataFija || ajuste || (deGrupo && edicion?.clase !== "pagado")}
            falta={error === tApuntar.noGuardado.cuenta && !cuenta}
            onCambio={cambiarCuenta}
            onNueva={onCuentas && !deGrupo ? () => setCuentaNueva("cuenta") : undefined}
          />
        </Campo>
        {esTransferencia && !pataFija ? (
          <Campo nombre={tNuevo.destino}>
            <SelectorCuenta
              nombre={tNuevo.destino}
              vacio={destino && esperaCuenta ? t.cargando : tNuevo.destino}
              cuentas={todas.filter((c) => c.id !== cuenta && (!c.archivada || c.id === pareja?.entra.cuenta))}
              valor={destino}
              deshabilitado={cuentas === null}
              falta={error === tApuntar.noGuardado.cuenta_destino}
              onCambio={(id) => {
                setDestino(id);
                olvidarTasa();
              }}
              onNueva={onCuentas ? () => setCuentaNueva("destino") : undefined}
            />
          </Campo>
        ) : null}
      </div>

      {fallo ? (
        <p className="err" role="alert">
          {tc.sinCuentas}{" "}
          <button className="btn-s" type="button" onClick={onReintentar}>
            {t.app.reintentar}
          </button>
        </p>
      ) : null}
      {origen && detalleFallo ? (
        <p className="err" role="alert">
          {t.app.noCargo}{" "}
          <button className="btn-s" type="button" onClick={pedirDetalle}>
            {t.app.reintentar}
          </button>
        </p>
      ) : null}
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      {falta ? (
        <p className="nr-falta" id="nr-falta">
          {falta}
        </p>
      ) : null}
      <div className="nr-botones">
        <button className="btn-p nr-enviar" type="submit" disabled={noSePuede} aria-describedby={falta ? "nr-falta" : undefined}>
          {enLaNube ? <Check aria-hidden={true} focusable={false} /> : <Send aria-hidden={true} focusable={false} />}
          {sending ? (
            enLaNube ? tApuntar.guardando : t.app.enviando
          ) : editar ? (
            t.app.guardar
          ) : monto !== null && !montoFijo ? (
            <span className="nr-tapa">{tNuevo.guardarCon(moneyCompleto(monto, divisa))}</span>
          ) : (
            tApuntar.guardar
          )}
        </button>
        {editar || origen ? null : (
          <button className="btn-s nr-otro" type="button" disabled={noSePuede} onClick={() => void send(true)} aria-keyshortcuts="Control+Enter Meta+Enter">
            <ListPlus aria-hidden={true} focusable={false} />
            {tNuevo.agregarOtro}
          </button>
        )}
      </div>
      <p className="nr-nota">{notaDelPie()}</p>
      {conIA && !favs.motivo ? (
        <button className="nr-fav-guardar" type="button" onClick={guardarComoFavorito} disabled={faltanCuentas}>
          <Star aria-hidden={true} focusable={false} />
          {tFavoritos.guardarComo}
        </button>
      ) : null}
    </Hoja>
    {/* Encima, como hermanas y no dentro: la hoja de Apuntar es un <form> y el envío del editor subiría hasta él. */}
      {puedeDevolver ? devolucion.buscador : null}
      {pasando && registro ? <PasarAGrupo m={registro} onClose={() => setPasando(false)} onHecho={(g) => onPasado?.(g)} /> : null}
      {encima === "compartido" ? (
        <CompartirNuevo
          inicial={{ importe: monto?.toFixed(2) ?? "", divisa, descripcion: descripcion.replace(/\s+/g, " ").trim().slice(0, 120), fecha }}
          onClose={() => setEncima(null)}
          onHecho={(mensaje) => {
            guardarElMio(null);
            onSent(false, mensaje);
          }}
        />
      ) : null}
      {encima === "cuotas" ? (
        <CuotasDesdeRegistro
          desde={{ nota: descripcion.trim(), monto: monto?.toFixed(2) ?? "", tarjeta: cuenta, fecha, subcategoria }}
          onCerrar={() => setEncima(null)}
          onGuardado={(mensaje) => {
            guardarElMio(null);
            onSent(false, mensaje);
          }}
        />
      ) : null}
      {cuentaNueva ? (
        <HojaFormCuenta
          id={null}
          divisa={divisaPreferida}
          onCerrar={() => setCuentaNueva(null)}
          onGuardado={(id) => {
            if (cuentaNueva === "cuenta") cambiarCuenta(id);
            else setDestino(id);
            olvidarTasa();
            setCuentaNueva(null);
            onCuentas?.();
          }}
        />
      ) : null}
      {pregunta}
      {verFavoritos ? (
        <HojaFavoritos
          desde="apuntar"
          cuentas={todas}
          categorias={categorias}
          onUsar={(f) => {
            setVerFavoritos(false);
            usarFavorito(f);
          }}
          onRegistrado={(nuevo) => {
            setVerFavoritos(false);
            onSent(false, undefined, nuevo);
          }}
          onClose={() => {
            setVerFavoritos(false);
            favs.recargar();
          }}
        />
      ) : null}
      {nuevoFavorito ? (
        <EditorFavorito
          favorito={null}
          inicial={nuevoFavorito}
          cuentas={todas}
          categorias={categorias}
          siguienteOrden={(favs.lista ?? []).reduce((m, f) => Math.max(m, f.orden + 1), 0)}
          onCerrar={() => setNuevoFavorito(null)}
          onGuardado={() => {
            setNuevoFavorito(null);
            favs.recargar();
          }}
        />
      ) : null}
    </>
  );
}
