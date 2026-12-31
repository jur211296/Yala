/**
 * El Panel (rediseño del 28-dic-2026, pieza 4): arriba, «Tu saldo hoy» sobre el fondo, con el «?» que abre el desglose de la
 * cifra (`Cuentas.tsx`), «Tu dinero hoy» y lo que entró y salió en el mes. Debajo, el período y los filtros, y dos columnas:
 * el mes a la izquierda (el gasto contra el mes anterior, los últimos registros, la distribución) y lo pendiente a la derecha
 * (la nota de salud, «Por revisar», los próximos pagos y los presupuestos, y el análisis de Yala IA).
 *
 * En qué columna va cada sección lo dice `panel/columnas.ts`; cuáles salen y en qué orden, «Configurar Panel», que es el de
 * la app (`preferencias.ts`). Hasta 1.120 px hay una sola columna y las cuentas van en una tira, porque la barra lateral
 * todavía no las enseña; ahí todo sigue el orden elegido, con la salud y lo pendiente detrás de la primera gráfica.
 *
 * Las cifras vienen calculadas por el núcleo compartido: aquí solo se pintan. El saldo sale primero, con `/api/panel`; las
 * tarjetas, después, al acercarse y cada una por su lado (`panel/Tarjetas.tsx`): si una lectura falla, el Panel no se cae.
 * Con cuentas filtradas, el saldo, «Tu dinero hoy», lo del mes y lo ganado por el tipo de cambio son los de esas cuentas. Los
 * días 1 y 2, debajo de la cifra, «Día 1 de 31» con dos atajos a otro período (`panel/inicioDeMes.ts`).
 * «Solo gastos» abre con lo gastado del período y lo gastado con cada cuenta, sin el saldo, «Tu dinero hoy» ni las entradas, y sin ingresos en la lista. Una
 * cuenta sin registros ve los primeros pasos en lugar de las tarjetas.
 */
import { Fragment, useEffect, useId, useState, type ReactNode } from "react";
import { ArrowDown, ArrowDownRight, ArrowUp, ArrowUpRight, Banknote, ChevronRight, CircleHelp, CircleSlash2, Download, Plus, SlidersHorizontal, X, type LucideIcon } from "lucide-react";
import { texts } from "../i18n";
import { tCifra } from "../i18n/areas/cifra-grande";
import { tCuentas } from "../i18n/areas/cuentas";
import { tAyudas as ta } from "../i18n/areas/estadisticas-ayudas";
import { tAyudasPanel as tap } from "../i18n/areas/panel-ayudas";
import type { Cuentas, GrupoDeCuentas } from "../../worker/lecturas/cuentas";
import { getJson, sinMontoSuelto, type Movimiento, type OpcionesRegistros, type Panel as PanelData } from "./api";
import { CIFRAS, lineaChica, nombreDeCifra, pintada, QUE_SUMA, quedaDe, rotuloDeCifra, type CifraGrande, type Figura } from "./cifraLogica";
import { RotuloDeCifra } from "./CifraGrande";
import { ConMenuDeCuenta } from "./MenuDeCuenta";
import { alNavegar, urlCuenta } from "./CuentaDetalle";
import { money, named, todayKey } from "./format";
import { useAyuda } from "./estadisticas/Piezas";
import type { DistribucionPanel, Estadisticas } from "./estadisticas/tipos";
import type { BandejaConTope } from "./Bandeja";
import { FilaRegistro } from "./FilaRegistro";
import { TarjetaSalud } from "./SaludFinanciera";
import { AvisoSinCuenta } from "./SinCuenta";
import { TarjetaCambiaria, TarjetaTipoCambio } from "./Divisas";
import { Gota, useGotaVisible } from "./mascota/Gota";
import { Monto } from "./Monto";
import { capaDe, nav, usePaso } from "./navegacion";
import { compartir } from "./filtrosCompartidos";
import {
  cambiosDelPanel,
  edicionDelPanel,
  guardarYRecargar,
  mesEnFrase,
  mover,
  periodoInicial,
  prefs,
  restablecerOrden,
  seccionesDelPanel,
  tarjetasDeDistribucion,
  usePreferencias,
  type EdicionPanel,
  type SeccionMovible,
  type TarjetaDistribucion,
  type Visible,
  type WidgetPlanificacion,
  type WidgetTendencias,
} from "./preferencias";
import { Hoja } from "./Hoja";
import { textoDeFallo } from "./formulario";
import { tAjustes } from "../i18n/areas/ajustes";
import { useAncho } from "./Registros";
import { ChipsFiltros, HojaFiltros, nombrePeriodo, SelectorPeriodo } from "./RegistrosFiltros";
import { tPanel } from "../i18n/areas/panel";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Periodo } from "../../worker/lecturas/periodos";
import type { Tendencias } from "../../worker/lecturas/tendencias";
import { Cambio } from "./estadisticas/Distribucion";
import { tituloDelGasto } from "./panel/GraficaGasto";
import { inicioDeMes, type InicioDeMes } from "./panel/inicioDeMes";
import { cifraDeCuenta } from "./panel/cuentas";
import { aspectoDe } from "../../worker/lecturas/disenoTarjeta";
import { fondoDe } from "./tarjeta/Cara";
import { NuevaCuenta } from "./tarjeta/NuevaCuenta";
import { columnasDelPanel, COLUMNA } from "./panel/columnas";
import {
  aEstadisticas,
  BotonFiltros,
  consultaDe,
  consultaDelGasto,
  calendarioDelPanel,
  guardarEstadoPanel,
  leerEstadoPanel,
  PorRevisar,
  SeccionDistribucion,
  SeccionPlanificacion,
  SeccionTendencias,
  Segun,
  Tarjeta,
  useLectura,
  type EstadoPanel,
} from "./panel/Tarjetas";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { tRegistros as tr } from "../i18n/areas/registros";
import { tTendencias as tt } from "../i18n/areas/tendencias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { InsightsIA } from "./panel/InsightsIA";

const t = texts();

/** A dónde llevan los enlaces del Panel. */
export type DestinoPanel = "registros" | "cuentas" | "estadisticas" | "presupuestos" | "pagos" | "bandeja";

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "30%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" style={{ width: "70%" }} />
    </div>
  );
}

/** Hasta 1.120 px, una sola columna: el corte de la barra lateral con las cuentas (`app.css`). */
const UNA_COLUMNA = "(max-width: 1120px)";

/** Una llamada que, si falla, lo dice; `null` no pide nada. */
function useOpcional<T>(path: string | null): { d: T | null; fallo: boolean; retry: () => void } {
  const [d, setD] = useState<T | null>(null);
  const [fallo, setFallo] = useState(false);
  const [vez, setVez] = useState(0);
  useEffect(() => {
    if (!path) return;
    let vivo = true;
    setFallo(false);
    getJson<T>(path).then(
      (x) => vivo && setD(x),
      () => vivo && setFallo(true),
    );
    return () => {
      vivo = false;
    };
  }, [path, vez]);
  return { d, fallo, retry: () => setVez((v) => v + 1) };
}

/**
 * Una cuenta: abre su detalle encima del Panel. Con líneas en otra divisa, el total en la principal y, debajo, lo de cada una.
 * Una que no suma en «Tu saldo hoy» lleva su marca. En «Solo gastos», lo gastado en el período en lugar del saldo.
 */
function TarjetaCuenta({ c, divisa, fuera, soloGastos, periodo, alCambiar }: { /** El del Panel: la cuenta abre en él. */ periodo: Periodo; /** Se editó o se eliminó: todo se vuelve a pedir. */ alCambiar: () => void; c: Pick<GrupoDeCuentas, "id" | "nombre" | "icono" | "color" | "divisa" | "saldo" | "total" | "gastado" | "total_gastado"> & Partial<Pick<GrupoDeCuentas, "lineas" | "tipo" | "sistema" | "diseno" | "archivada">>; divisa: string; fuera: boolean; soloGastos: boolean }) {
  const cifra = cifraDeCuenta(c, soloGastos);
  // El ícono de la cuenta en las listas de la app (`displayIconName`) y su color, oscurecido en la tarjeta para que el texto
  // blanco se lea con cualquier color guardado.
  // Con un diseño elegido, la tarjeta entera lleva el suyo (CTA-35).
  const a = c.diseno && !c.sistema ? aspectoDe({ ...c, tipo: c.tipo ?? null, sistema: false, diseno: c.diseno }) : null;
  const Icono = iconoLucide(a?.icono ?? c.icono, "building.columns.fill");
  const url = urlCuenta(c.id, { periodo: escribirPeriodo(periodo) });
  const { url: aqui, texto } = nav().paso();
  return (
    <div className="cta-li" role="listitem">
      <ConMenuDeCuenta c={{ ...c, sistema: c.sistema ?? false, lineas: c.lineas ?? [], archivada: c.archivada ?? false }} periodo={periodo} alCambiar={alCambiar}>
      <a className={`cuenta${a ? " tj-capsula" : ""}`} href={url} style={a ? fondoDe(a) : { ["--c" as string]: colorSeguro(c.color, COLOR_POR_DEFECTO) }} onClick={alNavegar(url, () => nav().ir(url, { debajo: aqui, texto }))}>
        <span className="cuenta-n">
          <span className="cuenta-ic" aria-hidden="true">
            <Icono size={16} strokeWidth={2.2} aria-hidden={true} focusable={false} />
          </span>
          <b>{named(c.nombre)}</b>
          {fuera ? (
            <span className="cta-no" title={tCuentas.excluida}>
              <CircleSlash2 size={15} aria-hidden={true} focusable={false} />
              <span className="solo-lectores">{tCuentas.excluida}</span>
            </span>
          ) : null}
        </span>
        <span>
          {!cifra ? null : cifra.total ? (
            <span className="amt cuenta-amt">
              ≈ <Monto importe={cifra.importe} divisa={divisa} />
            </span>
          ) : (
            <Monto importe={cifra.importe} divisa={c.divisa} className="amt cuenta-amt" />
          )}
          {cifra && c.lineas && c.lineas.length > 0 ? <span className="cta-divisas amt-s">{[c, ...c.lineas].map((l) => money((soloGastos ? l.gastado : l.saldo) ?? 0, l.divisa)).join(" · ")}</span> : null}
        </span>
      </a>
      </ConMenuDeCuenta>
    </div>
  );
}

/** La cifra de arriba, que lleva a Estadísticas con lo elegido en el Panel, como en la app (PANEL-52). */
function CifraGrandeDelPanel({ importe, aproximado, divisa, ir }: Figura & { divisa: string; ir: { href: string; ir: () => void } }) {
  return (
    <a className="big cifra-ir" href={ir.href} title={tCifra.verDetalle} onClick={alNavegar(ir.href, ir.ir)}>
      {aproximado ? "≈ " : ""}
      <Monto importe={importe} divisa={divisa} tam="hero" />
      <span className="solo-lectores">. {tCifra.verDetalle}</span>
    </a>
  );
}

/** «Ver detalle», al lado del nombre: dice que la cifra lleva a Estadísticas. */
function VerDetalle({ ir }: { ir: { href: string; ir: () => void } }) {
  return (
    <a className="pt-ir saldo-ir" href={ir.href} onClick={alNavegar(ir.href, ir.ir)}>
      {tCifra.verDetalle}
      <ChevronRight aria-hidden={true} focusable={false} />
    </a>
  );
}

/** «Gastos de noviembre» con su cifra y cuánto cambió: la de arriba en «Solo gastos». Solo la mueven el período y las cuentas. */
function GastoDelPeriodo({ periodo, cuentas, cal, sinComparar, ir }: { ir: { href: string; ir: () => void }; periodo: Periodo; cuentas: string; cal: Calendario; sinComparar: boolean }) {
  const l = useLectura<Tendencias>(`/api/estadisticas/tendencias?${consultaDe(periodo, {})}${cuentas ? `&${cuentas}` : ""}`);
  const d = l.d;
  const antes = d?.total_anterior?.gastos ?? 0;
  const cambio = d && !sinComparar && prefs().variaciones && antes !== 0 ? ((d.total.gastos - antes) / Math.abs(antes)) * 100 : null;
  return (
    <>
      <div className="saldo-l">
        <span className="cap" id="saldo-hoy">
          {tituloDelGasto(periodo, limites(periodo, cal))}
        </span>
        <VerDetalle ir={ir} />
      </div>
      {d ? (
        <CifraGrandeDelPanel importe={d.total.gastos} aproximado={d.total.aproximado} divisa={d.divisa} ir={ir} />
      ) : l.error ? (
        <NoLlego onRetry={l.retry} />
      ) : (
        <div className="skel" style={{ width: "40%", height: 48 }} aria-busy="true" />
      )}
      {cambio === null ? null : (
        <p className="saldo-cambio">
          <Cambio valor={cambio} subir="peor" /> {tPanel.contraAnterior}
        </p>
      )}
    </>
  );
}

/** Una cifra de arriba que no llegó: lo dice en su sitio y deja pedirla otra vez, sin tapar el resto del Panel. */
function NoLlego({ onRetry }: { onRetry: () => void }) {
  return (
    <p className="saldo-cambio" role="alert">
      {t.app.noCargo}{" "}
      <button type="button" className="mes-ir" onClick={onRetry}>
        {t.app.reintentar}
      </button>
    </p>
  );
}

/** Los días 1 y 2 de «Este mes»: por qué hay poco, y dos atajos que cambian el período como si se eligiera arriba. */
function LineaDeInicio({ i, onPeriodo }: { i: InicioDeMes; onPeriodo: (p: Periodo) => void }) {
  const ti = tPanel.inicioDeMes;
  const [y, m] = i.anterior.split("-").map(Number);
  const primero = new Date(y!, m! - 1, 1);
  const mes = i.otroAnio ? mesEnFrase(primero, { month: "long", year: "numeric" }) : mesEnFrase(primero);
  return (
    <p className="mes-inicio">
      <span>{ti.dia(i.dia, i.dias)}</span>
      <button type="button" className="mes-ir" onClick={() => onPeriodo({ tipo: "30dias" })}>
        {ti.ultimos30}
      </button>
      <button type="button" className="mes-ir" onClick={() => onPeriodo({ tipo: "pasado" })}>
        {ti.ver(mes)}
      </button>
    </p>
  );
}

/** Lo que el Panel necesita del saldo: de todas las cuentas o, con `filtro`, solo de las filtradas. */
export interface SaldoDelPanel {
  /** El filtro de cuentas, escrito para la consulta; vacío sin filtro. */
  filtro: string;
  d: Cuentas | null;
  fallo: boolean;
  reintentar: () => void;
}

export function Panel({
  data,
  cuentas: agrupadas,
  cuentasFallo,
  saldo,
  error,
  retry,
  onGo,
  bandeja,
  bandejaFallo,
  onBandeja,
  alCambiar,
}: {
  /** `distribucion`: `null` si esa cuenta falló; el resto del Panel sale igual. */
  data: (PanelData & { distribucion?: DistribucionPanel | null }) | null;
  /** Las cuentas agrupadas y «Tu dinero hoy». Si fallan, salen las de `data`, sin agrupar. */
  cuentas: Cuentas | null;
  cuentasFallo: boolean;
  saldo: SaldoDelPanel;
  error: boolean;
  retry: () => void;
  onGo: (s: DestinoPanel) => void;
  /** Lo que espera en la Bandeja, que ya cargó `Shell.tsx`; `onBandeja` lo vuelve a pedir si falló. */
  bandeja: BandejaConTope | null;
  bandejaFallo: boolean;
  onBandeja: () => void;
  /** Se cambió una cuenta desde aquí: saldos, Panel y listas se vuelven a pedir. */
  alCambiar: () => void;
}) {
  const paso = usePaso();
  // Paridad 7/9: al guardar «Configurar Panel» las preferencias cambian y el Panel se vuelve a pintar con ellas.
  usePreferencias();
  const unaColumna = useAncho(UNA_COLUMNA);
  const estado = leerEstadoPanel(paso.texto, periodoInicial());
  const sinDatos = !!data && data.ultimos.movimientos.length === 0;
  const opciones = useOpcional<OpcionesRegistros>(data && !sinDatos ? "/api/registros/filtros" : null);
  const { soloGastos, cifra: elegida } = prefs();
  // «Te queda» es la resta del período y los filtros del Panel; el saldo y el dinero son siempre los de hoy (PANEL-14).
  const delPeriodo = useLectura<Estadisticas>(data && !soloGastos && elegida === "queda" ? `/api/estadisticas?${consultaDe(estado.periodo, estado.filtros)}` : null);
  const explicaQueda = useAyuda([ta.queda, ...(delPeriodo.d?.resumen.aproximado.neto ? [t.est.aproximado] : [])], t.app.porQueMonto);
  const recientes = useLectura<{ movimientos: Movimiento[] }>(data && !sinDatos ? `/api/panel/ultimos?${consultaDe(estado.periodo, soloGastos ? { ...estado.filtros, tipo: "gasto" } : estado.filtros)}` : null);
  // Con cuentas filtradas, lo que entró y salió en el mes también es lo de ellas: el mismo cálculo de Estadísticas.
  const mesFiltrado = useLectura<Tendencias>(data && saldo.filtro ? `/api/estadisticas/tendencias?periodo=mes&${saldo.filtro}` : null);

  if (error) {
    return (
      <div className="cd">
        <p className="empty">{t.app.noCargo}</p>
        <button className="btn-s" type="button" onClick={retry}>
          {t.app.reintentar}
        </button>
      </div>
    );
  }
  if (!data) return <Skeleton />;

  const secciones = seccionesDelPanel();
  const { total, cuentas } = data.cuentas;
  const visibles = (agrupadas?.cuentas ?? cuentas.map((c) => ({ ...c, divisa: c.divisa ?? "", total: null, fuera: c.excluida_de_estadisticas ? ("excluida" as const) : null }))).filter((c) => !c.archivada);
  // El saldo llega primero con `/api/panel`; con un filtro de cuentas, con el de ellas.
  const cifra = saldo.filtro ? saldo.d && { ...saldo.d.saldo, divisa: saldo.d.divisa } : total;
  const mes = !saldo.filtro ? data.mes : mesFiltrado.d && { ...mesFiltrado.d.total, divisa: mesFiltrado.d.divisa };
  const p = prefs().panel;
  /** Las secciones visibles con su orden: el de la app con preferencias; sin ellas, el de la maqueta. */
  const bloques = secciones.orden;
  const cal = calendarioDelPanel(todayKey());
  const irAEstadisticas = aEstadisticas({ periodo: estado.periodo, filtros: estado.filtros });
  const cerrado = limites(estado.periodo, cal).hasta < cal.hoy;
  const queda = delPeriodo.d && { ...quedaDe(delPeriodo.d.resumen.neto, delPeriodo.d.resumen.aproximado.neto), divisa: delPeriodo.d.resumen.divisa };
  const dinero = saldo.d?.dinero ?? null;
  // El dinero llega con las cuentas; sin ninguna fuera, es el saldo.
  const grande = elegida === "queda" ? queda : elegida === "dinero" ? saldo.d && { ...(dinero ?? saldo.d.saldo), divisa: saldo.d.divisa } : cifra;
  const chica = cifra && lineaChica(elegida, cifra, dinero);
  const [falloGrande, reintentarGrande] = elegida === "queda" ? [delPeriodo.error, delPeriodo.retry] : [saldo.fallo, saldo.reintentar];
  /** Con «Te queda» en grande, lo que entró y salió es lo de su período; si no, lo del mes. */
  const movido = elegida === "queda" ? delPeriodo.d && { ingresos: delPeriodo.d.resumen.ingresos, gastos: delPeriodo.d.resumen.gastos, divisa: delPeriodo.d.resumen.divisa } : mes;
  const inicio = sinDatos ? null : inicioDeMes(estado.periodo, cal);
  const gastadoEn = soloGastos ? leerPeriodo(agrupadas?.gastado_en) : null;
  /** Lo elegido aquí vale también al entrar en Registros y en Estadísticas. */
  const cambiar = (c: Partial<EstadoPanel>) => {
    const e = { ...estado, ...c };
    compartir("panel", e.periodo, c.filtros && e.filtros);
    nav().anotarTexto(guardarEstadoPanel(e));
  };
  return (
    <div className="panel">
      <section className="saldo" aria-labelledby="saldo-hoy">
        {soloGastos ? (
          <GastoDelPeriodo periodo={estado.periodo} cuentas={consultaDelGasto(estado.filtros)} cal={cal} sinComparar={inicio !== null} ir={irAEstadisticas} />
        ) : (
          <>
            <div className="saldo-l">
              <RotuloDeCifra id="saldo-hoy" texto={rotuloDeCifra(elegida, grande?.importe ?? 0, { periodo: estado.periodo.tipo, cerrado, enElPanel: true })} periodo={estado.periodo} cerrado={cerrado} enElPanel />
              {elegida === "queda" ? (
                explicaQueda.boton
              ) : (
                <button type="button" className="ayuda" aria-haspopup="dialog" aria-label={t.app.porQueMonto} title={t.app.porQueMonto} onClick={() => nav().abrir({ tipo: "saldo" })}>
                  <CircleHelp aria-hidden={true} focusable={false} />
                </button>
              )}
              <VerDetalle ir={irAEstadisticas} />
            </div>
            {elegida === "queda" ? explicaQueda.texto : null}
            {grande ? (
              <CifraGrandeDelPanel {...pintada(elegida, grande)} divisa={grande.divisa} ir={irAEstadisticas} />
            ) : falloGrande ? (
              <NoLlego onRetry={reintentarGrande} />
            ) : (
              <div className="skel" style={{ width: "40%", height: 48 }} aria-busy="true" />
            )}
            {chica && cifra ? (
              <p className="cta-dinero">
                {chica.nombre}{" "}
                <b className="amt">
                  {chica.figura.aproximado ? "≈ " : ""}
                  {money(chica.figura.importe, cifra.divisa)}
                </b>
              </p>
            ) : null}
            {movido ? (
              <div className="inout">
                <span>
                  <ArrowUpRight className="entra" aria-hidden={true} focusable={false} />
                  {t.app.entradas} {elegida === "queda" ? null : t.app.delMes} <b className="amt in">{money(movido.ingresos, movido.divisa)}</b>
                </span>
                <span>
                  <ArrowDownRight className="sale" aria-hidden={true} focusable={false} />
                  {t.app.salidas} {elegida === "queda" ? null : t.app.delMes} <b>{money(movido.gastos, movido.divisa)}</b>
                </span>
              </div>
            ) : null}
          </>
        )}
        {inicio ? <LineaDeInicio i={inicio} onPeriodo={(periodo) => cambiar({ periodo })} /> : null}
      </section>
      <AvisoSinCuenta n={data.sin_cuenta ?? 0} alMover={alCambiar} />
      {unaColumna && secciones.cuentas ? (
        <section className="finanzas" aria-label={t.app.tusFinanzas}>
          {gastadoEn && visibles.length > 0 ? <p className="cap finanzas-r">{tPanel.gastadoEn(nombrePeriodo(gastadoEn, cal))}</p> : null}
          {!agrupadas && !cuentasFallo ? (
            <div className="skel" style={{ width: "60%", height: 30 }} aria-busy="true" />
          ) : visibles.length > 0 ? (
            <div className="cuentas" role="list">
              {visibles.map((c) => (
                <TarjetaCuenta key={c.id} c={c} divisa={agrupadas?.divisa ?? total.divisa} fuera={c.fuera !== null} soloGastos={soloGastos} periodo={estado.periodo} alCambiar={alCambiar} />
              ))}
              <div className="cta-li" role="listitem">
                <a className="cuenta cta-todas" href="/cuentas" onClick={alNavegar("/cuentas", () => onGo("cuentas"))}>
                  {tCuentas.cuentas}
                  <ChevronRight aria-hidden={true} focusable={false} />
                </a>
              </div>
            </div>
          ) : sinDatos ? null : (
            <p className="note-y">{t.app.sinCuentas}</p>
          )}
        </section>
      ) : null}

      {sinDatos ? null : (
        <div className="pt-barra">
          <div className="filtros" role="group" aria-label={tPanel.filtros}>
            <SelectorPeriodo periodo={estado.periodo} cal={cal} onChange={(periodo) => cambiar({ periodo })} />
            <BotonFiltros filtros={estado.filtros} onClick={() => nav().abrir({ tipo: "panel-filtros" })} />
          </div>
          <ChipsFiltros filtros={estado.filtros} opciones={opciones.d} cuentas={[]} onChange={(f) => cambiar({ filtros: opciones.d ? sinMontoSuelto(f, opciones.d.divisas) : f })} onLimpiar={() => cambiar({ filtros: {} })} />
        </div>
      )}
      {capaDe(paso, "panel-filtros") ? (
        <HojaFiltros
          filtros={estado.filtros}
          opciones={opciones.d}
          fallo={opciones.fallo}
          sinTransferencias
          onRetry={opciones.retry}
          onAplicar={(filtros) => {
            compartir("panel", estado.periodo, filtros);
            nav().ir(paso.url, { reemplazar: true, texto: guardarEstadoPanel({ ...estado, filtros }) });
          }}
          onClose={() => nav().cerrar()}
        />
      ) : null}

      {sinDatos ? <PrimerosPasos conCuentas={visibles.length > 0} divisa={total.divisa} onCuenta={retry} onGo={onGo} /> : null}

      {(() => {
        /** La salud, lo que espera en la Bandeja y lo ganado o perdido por el tipo de cambio: siempre, y sin orden propio. */
        const pendiente = (
          <>
            {sinDatos || p?.ocultas.includes("health") ? null : <SaludDeLaGota periodo={estado.periodo} alCambiar={alCambiar} />}
            {sinDatos && !bandeja?.pendientes.length ? null : <PorRevisar pendientes={bandeja?.pendientes ?? null} fallo={bandejaFallo} onRetry={onBandeja} onBandeja={() => onGo("bandeja")} />}
            {soloGastos ? null : <TarjetaCambiaria cuentas={saldo.filtro} />}
          </>
        );
        /** Parte 9 de la IA web: el análisis de Yala IA del período y los filtros del Panel, bajo demanda. */
        const analisis = sinDatos ? null : <InsightsIA consulta={consultaDe(estado.periodo, estado.filtros)} />;
        const bloque = (k: SeccionMovible, entre?: ReactNode): ReactNode => {
          switch (k) {
            case "latestRecords":
              return sinDatos ? null : (
                <Tarjeta titulo={t.app.ultimos} explica={[tap.registros]} a={t.app.verTodos} href="/registros" ir={() => onGo("registros")} className="panel-ult">
                  <Segun l={recientes} alto={180}>
                    {({ movimientos }) =>
                      movimientos.length === 0 ? (
                        <p className="empty">{tPanel.sinDatos}</p>
                      ) : (
                        <div className="pt-filas">
                          {movimientos.map((m) => (
                            <FilaRegistro key={m.id} m={m} />
                          ))}
                        </div>
                      )
                    }
                  </Segun>
                </Tarjeta>
              );
            case "tendencias":
              return sinDatos ? null : <SeccionTendencias tarjetas={secciones.tendencias} periodo={estado.periodo} filtros={estado.filtros} cal={cal} entre={entre} />;
            case "distribucion":
              return sinDatos ? null : <SeccionDistribucion periodo={estado.periodo} filtros={estado.filtros} tarjetas={tarjetasDeDistribucion(p?.distribucion ?? null)} sinComparar={inicio !== null} />;
            case "tools":
              return sinDatos ? null : <TarjetaTipoCambio periodo={estado.periodo} />;
            case "planificacion":
              return <SeccionPlanificacion widgets={secciones.planificacion} periodo={estado.periodo} cal={cal} onGo={onGo} />;
          }
        };
        const pinta = (ks: readonly SeccionMovible[]) => ks.map((k) => <Fragment key={k}>{bloque(k)}</Fragment>);
        const conSecciones = sinDatos ? bloques.filter((k) => k === "planificacion") : bloques;

        if (unaColumna) {
          const grupo = <div className="pt-pendiente">{pendiente}</div>;
          const abreElGasto = conSecciones[0] === "tendencias";
          return (
            <div className="panel-uno">
              {abreElGasto ? bloque("tendencias", grupo) : grupo}
              {pinta(abreElGasto ? conSecciones.slice(1) : conSecciones)}
              {analisis}
            </div>
          );
        }
        const { izquierda, derecha, pie } = columnasDelPanel(conSecciones);
        return (
          <>
            <div className={`panel-dos${izquierda.length === 0 ? " sola" : ""}`}>
              {izquierda.length > 0 ? <div className="panel-col">{pinta(izquierda)}</div> : null}
              <div className="panel-col">
                {pendiente}
                {pinta(derecha)}
                {analisis}
              </div>
            </div>
            {pie ? <div className="panel-pie">{bloque(pie)}</div> : null}
          </>
        );
      })()}
      {/* Paridad 7/9: «Configurar Panel», como al final del Panel de la app. Se guarda en la cuenta y llega al iPhone. */}
      <div className="panel-config">
        <button className="btn-s" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "configurar-panel" })}>
          <SlidersHorizontal size={16} aria-hidden={true} focusable={false} />
          {tPanel.configurar}
        </button>
      </div>
      {capaDe(paso, "configurar-panel") ? <HojaConfigurarPanel onCerrar={() => nav().cerrar()} /> : null}
    </div>
  );
}

/** La Gota dice la nota de salud: su tarjeta de siempre (`SaludFinanciera.tsx`) con la forma del globo, por CSS. */
function SaludDeLaGota({ periodo, alCambiar }: { periodo: Periodo; alCambiar: () => void }) {
  const conGota = useGotaVisible();
  return (
    <div className={`gota-dice pt-salud${conGota ? "" : " sola"}`}>
      <Gota />
      <TarjetaSalud periodo={periodo} alCambiar={alCambiar} />
    </div>
  );
}

/** El Panel de quien aún no tiene registros: la Gota saluda y propone por dónde empezar. */
function PrimerosPasos({ conCuentas, divisa, onCuenta, onGo }: { conCuentas: boolean; divisa: string; onCuenta: () => void; onGo: (s: DestinoPanel) => void }) {
  const [creando, setCreando] = useState(false);
  const tn = tPanel.nuevo;
  const pasos: { Icono: LucideIcon; titulo: string; texto: string; boton: string; ir: () => void }[] = [
    ...(conCuentas ? [] : [{ Icono: Banknote, ...tn.cuenta, ir: () => setCreando(true) }]),
    { Icono: Plus, ...tn.registro, ir: () => nav().abrir({ tipo: "nuevo" }) },
    {
      Icono: Download,
      ...tn.importar,
      ir: () => {
        onGo("registros");
        nav().abrir({ tipo: "importar" });
      },
    },
  ];
  return (
    <section className="pt-nuevo" aria-label={tn.hola}>
      <div className="pt-hola">
        <Gota estado="bienvenida" lado={112} mov="gesto" amplia />
        <div>
          <h2>{tn.hola}</h2>
          <p>{tn.texto}</p>
        </div>
      </div>
      <div className="pt-pasos">
        {pasos.map(({ Icono, titulo, texto, boton, ir }, i) => (
          <section key={titulo} className="cd" aria-label={titulo}>
            <Icono aria-hidden={true} focusable={false} />
            <h2>{titulo}</h2>
            <p>{texto}</p>
            <button type="button" className={i === 0 ? "btn-p" : "btn-s"} onClick={ir}>
              {boton}
            </button>
          </section>
        ))}
      </div>
      {creando ? (
        <NuevaCuenta
          divisa={divisa}
          usados={[]}
          onCerrar={() => setCreando(false)}
          onGuardado={() => {
            setCreando(false);
            onCuenta();
          }}
        />
      ) : null}
    </section>
  );
}

const ed = tAjustes.edicion;
const IC = { "aria-hidden": true, focusable: false } as const;

/** Una fila de «Configurar Panel»: nombre y descripción, el interruptor y, si se mueve, subir y bajar. */
function FilaConfig({ nombre, desc, columna, visible, onVisible, i, total, onMover }: {
  nombre: string;
  desc?: string;
  /** En qué columna sale con las dos a la vista; con una sola, el dato se oculta (`panel.css`). */
  columna?: string;
  visible: boolean;
  onVisible: (v: boolean) => void;
  i?: number;
  total?: number;
  onMover?: (paso: -1 | 1) => void;
}) {
  const id = useId();
  return (
    <div className="aj-fila" style={{ alignItems: "center", gap: 10 }}>
      <label htmlFor={id} className="aj-t" style={{ flex: 1, minWidth: 0 }}>
        <b>{nombre}</b>
        {desc ? <span>{desc}</span> : null}
        {columna ? <span className="pt-columna">{columna}</span> : null}
      </label>
      {onMover && i !== undefined && total !== undefined ? (
        <span style={{ display: "inline-flex", gap: 4 }}>
          <button className="ib cat-ed" type="button" disabled={i === 0} onClick={() => onMover(-1)} aria-label={`${ed.subir}: ${nombre}`}>
            <ArrowUp {...IC} />
          </button>
          <button className="ib cat-ed" type="button" disabled={i === total - 1} onClick={() => onMover(1)} aria-label={`${ed.bajar}: ${nombre}`}>
            <ArrowDown {...IC} />
          </button>
        </span>
      ) : null}
      <input id={id} className="sw" type="checkbox" role="switch" checked={visible} onChange={(e) => onVisible(e.target.checked)} />
    </div>
  );
}

const NOMBRE_SECCION: Record<SeccionMovible, () => string> = {
  tendencias: () => tPanel.tendencias,
  distribucion: () => tPanel.distribucion,
  planificacion: () => t.app.planificacion,
  latestRecords: () => t.app.ultimos,
  tools: () => tPanel.herramientas,
};
const NOMBRE_WIDGET: Record<WidgetTendencias | WidgetPlanificacion | TarjetaDistribucion, () => string> = {
  // En la web es una tarjeta con las tres gráficas; en «Solo gastos» se queda la del gasto.
  tendencia_saldo: () => (prefs().soloGastos ? tr.gastos : `${tr.gastos} · ${tr.ingresos} · ${tt.saldo}`),
  flujo_efectivo: () => (prefs().soloGastos ? t.est.salidas : tt.entradasYSalidas),
  gasto_por_dia: () => tt.semanaTitulo,
  categorias: () => tPanel.categorias,
  subcategorias: () => tPanel.subcategorias,
  necesidades: () => tPanel.necesidades,
  gasto: () => tPanel.gasto.titulo,
  etiquetas: () => tPanel.etiquetas,
  pagos_planificados: () => tPanel.pagos,
  presupuestos: () => tPanel.presupuestos,
};

/**
 * «Configurar Panel» de la app (`PanelSectionsConfigView`), en la web: qué secciones se ven y en qué orden, y las
 * tarjetas de Tendencias, Distribución y Planificación, y arriba qué cifra se ve en grande. «Tus finanzas» y la nota de salud van siempre arriba: solo se ocultan. Guarda lo que
 * cambió en la cuenta (`/api/preferencias/guardar`) y el iPhone las baja en su siguiente sincronización.
 */
function HojaConfigurarPanel({ onCerrar }: { onCerrar: () => void }) {
  const p = usePreferencias();
  const uid = useId();
  const [e, setE] = useState<EdicionPanel>(() => edicionDelPanel(p));
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const cambiar = <K extends keyof EdicionPanel>(k: K, v: EdicionPanel[K]) => setE((x) => ({ ...x, [k]: v }));
  const fila = <T extends string>(lista: Visible<T>[], i: number, visible: boolean) => lista.map((x, j) => (j === i ? { ...x, visible } : x));

  const guardar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await guardarYRecargar(cambiosDelPanel(e, p));
      onCerrar();
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  /** Las tarjetas de una sección: su interruptor y su orden dentro de ella. */
  const tarjetas = <T extends WidgetTendencias | WidgetPlanificacion | TarjetaDistribucion>(titulo: string, lista: Visible<T>[], poner: (l: Visible<T>[]) => void) => (
    <>
      <h3 className="aj-h">{titulo}</h3>
      <div className="aj-grupo">
        {lista.map((x, i) => (
          <FilaConfig key={x.id} nombre={NOMBRE_WIDGET[x.id]()} visible={x.visible} onVisible={(v) => poner(fila(lista, i, v))} i={i} total={lista.length} onMover={(paso) => poner(mover(lista, i, paso))} />
        ))}
      </div>
    </>
  );

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void guardar()}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tPanel.configurar}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X {...IC} />
        </button>
      </div>
      <div className="fm-form">
        {p.soloGastos ? null : (
          <div className="aj-grupo">
            <div className="aj-fila pt-cifra-f">
              <label htmlFor={`${uid}-c`} className="aj-t">
                <b>{tCifra.fila}</b>
                <span>{tCifra.filaNota}</span>
              </label>
              <select id={`${uid}-c`} value={e.cifra} aria-describedby={`${uid}-cn`} onChange={(ev) => cambiar("cifra", ev.target.value as CifraGrande)}>
                {CIFRAS.map((c) => (
                  <option key={c} value={c}>
                    {nombreDeCifra(c, { cerrado: false })}
                  </option>
                ))}
              </select>
              <small id={`${uid}-cn`}>{QUE_SUMA[e.cifra]}</small>
            </div>
          </div>
        )}
        <div className="aj-grupo">
          <FilaConfig nombre={t.app.tusFinanzas} desc={tPanel.desc.accounts} visible={e.cuentas} onVisible={(v) => cambiar("cuentas", v)} />
          <FilaConfig nombre={tPanel.salud} desc={tPanel.desc.health} visible={e.salud} onVisible={(v) => cambiar("salud", v)} />
        </div>
        <div className="aj-grupo">
          {e.secciones.map((x, i) => (
            <FilaConfig
              key={x.id}
              nombre={NOMBRE_SECCION[x.id]()}
              desc={tPanel.desc[x.id]}
              columna={tPanel.columna[COLUMNA[x.id]]}
              visible={x.visible}
              onVisible={(v) => cambiar("secciones", fila(e.secciones, i, v))}
              i={i}
              total={e.secciones.length}
              onMover={(paso) => cambiar("secciones", mover(e.secciones, i, paso))}
            />
          ))}
        </div>
        {tarjetas(tPanel.tendencias, e.tendencias, (l) => cambiar("tendencias", l))}
        {tarjetas(tPanel.distribucion, e.distribucion, (l) => cambiar("distribucion", l))}
        {tarjetas(t.app.planificacion, e.planificacion, (l) => cambiar("planificacion", l))}
        <p className="aj-pie">
          {tPanel.configurarPie} {tp.notaSincronizada}
        </p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <span className="fm-izq">
            <button className="btn-s" type="button" onClick={() => setE(restablecerOrden(e))}>
              {tPanel.restablecerOrden}
            </button>
          </span>
          <button className="btn-s" type="button" onClick={onCerrar}>
            {ed.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? ed.guardando : ed.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
