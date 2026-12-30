/**
 * Estadísticas: Resumen, Tendencias y Distribución, con los nueve períodos de la app y filtros por cuenta, etiqueta,
 * necesidad y categoría. Las cifras las calcula el servidor (`worker/lecturas/estadisticas.ts`) con las reglas del iPhone.
 *
 * Aquí viven la barra (pestañas, período, filtros) y el Resumen. Tendencias, Distribución y el detalle de una categoría
 * están en `estadisticas/`, con los tipos y el estado de la pantalla, que va en el historial (`tipos.ts`). Tendencias pide
 * sus cifras aparte (`/api/estadisticas/tendencias`), con el mismo período y los mismos filtros.
 *
 * El Resumen es para decidir: cuatro cifras, «Para decidir hoy» (hasta tres avisos: presupuestos, pagos que faltan y gasto diario,
 * con la lectura de la salud financiera), dónde se fue el gasto, la salud, los gastos hormiga y las observaciones. Las flechas
 * del período y los chips son los de Registros (`RegistrosFiltros.tsx`).
 *
 * «Comparado con» elige el período anterior o el mismo del año pasado para las tres pestañas y para Reportes (`contra.ts`).
 *
 * Cada respuesta se guarda con su consulta: la de una que ya no es la elegida no se pinta (`ultimoPedido`, en `Shell.tsx`).
 */
import { useCallback, useEffect, useId, useMemo, useState, type ReactNode } from "react";
import { ChartLine, ChartNoAxesColumn, ChartPie, ChevronRight, CircleHelp, Gauge, SlidersHorizontal, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tEstadisticas as te } from "../i18n/areas/estadisticas";
import { tFrases as tf } from "../i18n/areas/estadisticas-frases";
import { tEstVistas as tv } from "../i18n/areas/estadisticas-vistas";
import { tRegistros as tr } from "../i18n/areas/registros";
import { tReportes } from "../i18n/areas/reportes";
import { tSalud } from "../i18n/areas/salud-financiera";
import { canonicalMerchant } from "../../../../shared-core/src/logic/merchant";
import { escribirPeriodo, limites, type Calendario, type Periodo } from "../../worker/lecturas/periodos";
import { empaquetar, filtroHormiga, getJson, marcar, mismosFiltros, poner, valores, type Filtros, type Movimiento, type OpcionesRegistros, type Pagos } from "./api";
import { dayLabel, money, todayKey } from "./format";
import { calendarioDePrefs, periodoInicial, prefs, urlDePresupuestos } from "./preferencias";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { DetalleCategoria, filtrosDe } from "./estadisticas/DetalleCategoria";
import { Tendencias } from "./estadisticas/Tendencias";
import { Cambio, CirculoTrozo, Distribucion, Filas, pct } from "./estadisticas/Distribucion";
import { textoDelCambio } from "./estadisticas/cambio";
import { contraElegida, deUnVistazo, eligeContra, nombreDelAnterior, opcionesDeContra, recordarContra, tramoEnFrase, type Contra } from "./estadisticas/contra";
import { accionesDeHoy } from "./estadisticas/decidir";
import { OBSERVACIONES, observacionesDe, type Observacion } from "./estadisticas/hallazgos";
import { Chips, Ir, Tarjeta } from "./estadisticas/Piezas";
import { HormigaIA, InsightsIA, Punto } from "./panel/InsightsIA";
import { divisaDeUnoNuevo, HojaFormPresupuesto, type BorradorP } from "./PresupuestoDetalle";
import { AsistenteDePresupuesto } from "./presupuestos/Asistente";
import { usePermisosIA } from "./yala-ia/permisos";
import { SIN_PERMISOS, type TonoDeIA } from "../../worker/lecturas/permisosIA";
import { cuantosFiltros, dimensionDe, guardarEstado, leerEstado, TABS, type Estadisticas as Data, type EstadoEst, type Hormiga, type Tab } from "./estadisticas/tipos";
import { Hoja } from "./Hoja";
import { dia as diaCorto, SaludResumen, useLectura, useSalud, type LecturaSalud } from "./SaludFinanciera";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { capaDe, escribirDireccion, nav, usePaso } from "./navegacion";
import { recordar, urlRegistros } from "./Registros";
import { compartir } from "./filtrosCompartidos";
import { ChipsFiltros, PieDeFiltros, SelectorPeriodo, useCierre } from "./RegistrosFiltros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import "./registros-filtros.css";
import "./estadisticas/estadisticas.css";

const t = texts();
const tc = deArea(TEXTOS);
const TAB_ICON: Record<Tab, ReactNode> = {
  resumen: <ChartNoAxesColumn aria-hidden={true} focusable={false} />,
  tendencias: <ChartLine aria-hidden={true} focusable={false} />,
  distribucion: <ChartPie aria-hidden={true} focusable={false} />,
};

const fecha = (day: string) => new Date(Number(day.slice(0, 4)), Number(day.slice(5, 7)) - 1, Number(day.slice(8, 10)));

/** «frente a 1–15 nov»: con qué días se compara. El año, solo si no es el de hoy. */
function contraDe({ anterior }: Data["resumen"], hoy: string): string | null {
  if (!anterior) return null;
  const conAnio = anterior.desde.slice(0, 4) !== hoy.slice(0, 4);
  const f = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(conAnio ? { year: "numeric" } : {}) });
  return te.frente(f.formatRange(fecha(anterior.desde), fecha(anterior.hasta)));
}

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "30%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" style={{ width: "70%" }} />
    </div>
  );
}

const enMayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

/** Una de las cuatro cifras de arriba. `explica`: el texto del «?». */
function Kpi({ rotulo, explica, sub, children }: { rotulo: string; explica?: string[]; sub: ReactNode; children: ReactNode }) {
  const [ayuda, setAyuda] = useState(false);
  const id = useId();
  return (
    <section className="cd est-kpi" aria-label={rotulo}>
      <span className="est-kr">
        {rotulo}
        {explica ? (
          <button type="button" className="ayuda" aria-expanded={ayuda} aria-controls={id} aria-label={t.app.porQueMonto} title={t.app.porQueMonto} onClick={() => setAyuda(!ayuda)}>
            <CircleHelp aria-hidden={true} focusable={false} />
          </button>
        ) : null}
      </span>
      <span className="amt">{children}</span>
      <span className="est-ks">{sub}</span>
      {ayuda && explica ? (
        <div className="ayuda-t" id={id} role="note">
          {explica.map((p) => (
            <p key={p}>{p}</p>
          ))}
        </div>
      ) : null}
    </section>
  );
}

/** Lo que cuestan al mes las suscripciones, con sus nombres. No depende del período. */
function KpiSuscripciones() {
  const { d, error } = useLectura<Pagos>("/api/pagos");
  const nombres = d?.suscripciones.map((s) => s.nombre) ?? [];
  // Con más de tres, dos nombres y cuántas más: caben en la tarjeta.
  const cuales = nombres.length > 3 ? `${nombres.slice(0, 2).join(", ")} ${te.yMas(nombres.length - 2)}` : new Intl.ListFormat(locale(), { type: "conjunction" }).format(nombres);
  return (
    <Kpi rotulo={t.pag.suscripciones} sub={error ? t.app.noCargo : !d ? null : nombres.length === 0 ? t.pag.sinSuscripciones : tv.alMes(cuales)}>
      {d?.aproximado ? "≈ " : ""}
      {d ? <Monto importe={d.suscripciones_mensual} divisa={d.divisa} tam="media" /> : error ? "—" : <span className="skel" style={{ width: 110, height: 24, margin: 0 }} />}
    </Kpi>
  );
}

/** «Comparado con el 1–15 de noviembre», y con qué se puede cambiar. Los períodos de año no lo eligen. */
function Comparado({ periodo, cal, contra, anterior, onChange }: { periodo: Periodo; cal: Calendario; contra: Contra; anterior: Data["resumen"]["anterior"]; onChange: (c: Contra) => void }) {
  if (!eligeContra(periodo)) return null;
  return (
    <div className="est-contra">
      <p aria-live="polite">{anterior ? tf.comparadoCon(tramoEnFrase(anterior, cal.hoy)) : null}</p>
      <Chips<Contra> valor={contra} etiqueta={tReportes.cambio} opciones={opcionesDeContra(periodo, cal)} onChange={onChange} />
    </div>
  );
}

/** «Para decidir hoy»: hasta tres avisos, en el orden de la app (`estadisticas/decidir.ts`). */
function ParaDecidirHoy({ s, r, onTendencias }: { s: NonNullable<LecturaSalud["d"]>; r: Data["resumen"]; onTendencias: () => void }) {
  // Con «Mi mes», los presupuestos y los pagos van de cobro a cobro.
  const ciclo = s.para_decidir;
  const c = ciclo ? { importe: ciclo.pendiente, cuantos: ciclo.fechas_pendientes, hasta: ciclo.hasta } : { importe: s.hoja.compromisos.pendiente, cuantos: s.hoja.compromisos.fechas_pendientes, hasta: s.hoja.compromisos.fin_de_mes };
  const acciones = accionesDeHoy({
    presupuestos: (ciclo ?? s.hoja).presupuestos,
    pagar: c,
    gastoDiario: r.gasto_medio_diario,
    variacionDiaria: prefs().variaciones ? r.variacion.gasto_medio_diario : null,
  });
  if (acciones.length === 0) return null;
  const de = (aproximado: boolean, importe: number, divisa: string) => `${aproximado ? "≈ " : ""}${money(importe, divisa)}`;
  return (
    <section className="est-deci" aria-labelledby="est-deci">
      <h2 id="est-deci">{tv.decidir}</h2>
      <div className="est-par">
        {acciones.map((a) => {
          switch (a.tipo) {
            case "pasado":
              return (
                <GotaDice key={a.p.id} estado="presupuestoPasado" acciones={<Ir href={urlDePresupuestos({ id: a.p.id, porCobro: !!ciclo })}>{tSalud.budgetCtaView}</Ir>}>
                  <b>{tf.tePasaste(a.p.nombre)}</b> <span className="amt-s est-deci-d">{tf.tePasastePor(de(a.p.aproximado, a.exceso, a.p.divisa), diaCorto(a.p.hasta))}</span>
                </GotaDice>
              );
            case "cerca":
              return (
                <GotaDice key={a.p.id} estado="ayuda" acciones={<Ir href={urlDePresupuestos({ id: a.p.id, porCobro: !!ciclo })}>{tSalud.budgetCtaView}</Ir>}>
                  <b>{tf.vaAl(a.p.nombre, pct(Math.floor(a.porcentaje)))}</b>{" "}
                  <span className="amt-s est-deci-d">
                    {a.alDia === null ? tf.usasteTodo(diaCorto(a.p.hasta)) : tf.teQuedanAlDia(de(a.p.aproximado, a.queda, a.p.divisa), de(a.p.aproximado, a.alDia, a.p.divisa), diaCorto(a.p.hasta))}
                  </span>
                </GotaDice>
              );
            case "pagar":
              return (
                <GotaDice key="pagar" estado="reposo" acciones={<Ir href={escribirDireccion({ sec: "pagos" }, "panel")}>{tSalud.billsCtaView}</Ir>}>
                  <b className="amt-s">{tf.faltaPagar(de(false, a.importe, s.divisa))}</b> <span className="est-deci-d">{tf.pendientesHasta(a.cuantos, diaCorto(a.hasta))}</span>
                </GotaDice>
              );
            case "gasto_diario":
              return (
                <GotaDice
                  key="diario"
                  estado="ayuda"
                  acciones={
                    <button type="button" className="est-ir" onClick={onTendencias}>
                      {t.est.tendencias}
                      <ChevronRight aria-hidden={true} focusable={false} />
                    </button>
                  }
                >
                  <b>{tf.gastasMas(textoDelCambio(a.porcentaje))}</b> <span className="amt-s est-deci-d">{tf.gastasAlDia(de(r.aproximado.gastos, a.alDia, r.divisa))}</span>
                </GotaDice>
              );
          }
        })}
      </div>
    </section>
  );
}

/** Una observación con el tono que la persona eligió, su color y, si lo tiene, su consejo (`InsightsCalculator`). */
function escribirObservacion(o: Observacion, tono: TonoDeIA, divisa: string): { texto: string; color: "positivo" | "atencion" | "neutral"; consejo?: string } {
  switch (o.tipo) {
    case "categoria":
      return { texto: tf.obsCategoria[tono](o.nombre, o.porcentaje), color: "neutral", consejo: tf.consejoCategoria(o.nombre) };
    case "gasto_sube":
      return { texto: tf.obsGastoSube[tono](textoDelCambio(o.variacion)), color: "atencion", consejo: tf.consejoGastoSube };
    case "gasto_baja":
      return { texto: tf.obsGastoBaja[tono](textoDelCambio(o.variacion)), color: "positivo" };
    case "presupuesto":
      return { texto: tf.obsPresupuesto[tono](o.nombre, o.porcentaje), color: "atencion", consejo: tf.consejoPresupuesto(o.nombre) };
    case "opcional":
      return { texto: tf.obsOpcional[tono](o.porcentaje), color: "neutral", consejo: tf.consejoOpcional };
    case "al_dia":
      return { texto: tf.obsAlDia(money(o.importe, divisa)), color: "neutral" };
    case "ahorras":
      return { texto: tf.obsAhorras(o.porcentaje), color: "positivo" };
    case "gastas_mas":
      return { texto: tf.obsGastasMas, color: "atencion" };
    case "compartido":
      return { texto: tf.obsCompartido[tono](o.porcentaje), color: "neutral" };
    case "veces_compartido":
      return { texto: tf.obsVecesCompartido[tono](o.veces), color: "neutral" };
    case "categoria_compartida":
      return { texto: tf.obsCategoriaCompartida[tono](o.nombre, o.porcentaje), color: "neutral" };
    case "compartido_sube":
      return { texto: tf.obsCompartidoSube[tono](textoDelCambio(o.variacion)), color: "atencion" };
  }
}

/** «Observaciones» (EST-15): dos por reglas para todos y, si se pide, el análisis de Yala IA del Panel, con su dato curioso. */
function Observaciones({ d, salud, query }: { d: Data; salud: LecturaSalud; query: string }) {
  const permisos = usePermisosIA();
  const r = d.resumen;
  // Los presupuestos y el tono llegan aparte: sin ellos saldría una frase que cambia al momento.
  if ((!salud.d && !salud.error) || permisos.fase === "cargando") return <Skeleton />;
  const { tono, enfoque } = permisos.fase === "listo" ? permisos.p : SIN_PERMISOS;
  const lista = observacionesDe({
    gastos: d.distribucion,
    // En «Solo gastos» no se habla del dinero que entra.
    ingresos: prefs().soloGastos ? 0 : r.ingresos,
    neto: r.neto,
    variacionGastos: r.variacion.gastos,
    gastoDiario: r.gasto_medio_diario,
    presupuestos: salud.d?.hoja.presupuestos ?? [],
    compartido: r.compartido,
    gastoTotal: r.gastos,
    enfoque,
  }).slice(0, OBSERVACIONES);
  if (lista.length === 0) return null;
  return (
    <InsightsIA
      consulta={query}
      titulo={tf.observaciones}
      reglas={
        <ul className="iai-lista">
          {lista.map((o) => {
            const x = escribirObservacion(o, tono, r.divisa);
            return (
              <Punto key={o.tipo} tono={x.color}>
                <span className={o.tipo === "al_dia" ? "amt-s" : undefined}>{x.texto}</span>
                {x.consejo ? <span className="iai-consejo">{x.consejo}</span> : null}
              </Punto>
            );
          })}
        </ul>
      }
    />
  );
}

/** Cuántos gastos hormiga se enseñan; del resto se dice cuántos son. */
const HORMIGAS = 5;

function GastosHormiga({ h, d, onCompras, onTope }: { h: Hormiga; d: Data; /** Los registros de esos comercios, hasta el tope. */ onCompras: (grupos: Hormiga["grupos"]) => void; onTope: () => void }) {
  const divisa = d.resumen.divisa;
  // El ícono de cada uno es el de su comercio; los que se agrupan por subcategoría, el suyo.
  const trozoDe = (nombre: string) => {
    const clave = canonicalMerchant(nombre);
    return d.distribucion.comercios.find((c) => c.id !== null && c.id === clave) ?? d.distribucion.subcategorias.find((c) => c.nombre === nombre);
  };
  return (
    <Tarjeta
      titulo={te.hormiga}
      lado={
        <button type="button" className="est-ir" onClick={() => onCompras(h.grupos)}>
          {tv.verCompras}
          <ChevronRight aria-hidden={true} focusable={false} />
        </button>
      }
    >
      <div className="gg-cifra">
        <span className="amt">
          {h.aproximado ? "≈ " : ""}
          <Monto importe={h.total} divisa={divisa} tam="grande" />
        </span>
        <p className="gg-contra">{tv.enCompras(h.compras)}</p>
      </div>
      {h.ritmo ? <p className="est-nota amt-s">{(h.ritmo.tipo === "cierra" ? tf.cierrasElMes : tf.ritmoAlMes)(money(h.ritmo.importe, divisa))}</p> : null}
      <div className="est-lin">
        {h.grupos.slice(0, HORMIGAS).map((g) => {
          const trozo = trozoDe(g.nombre);
          return (
            <button key={g.nombre} type="button" onClick={() => onCompras([g])}>
              {trozo ? <CirculoTrozo s={trozo} className="circ chico" /> : null}
              <span className="est-ln">{g.nombre}</span>
              <small>{te.hormigaVeces(g.veces)}</small>
              <span className="amt">
                {g.aproximado ? "≈ " : ""}
                <Monto importe={g.total} divisa={divisa} />
              </span>
            </button>
          );
        })}
      </div>
      {h.grupos.length > HORMIGAS ? <p className="est-nota">{te.yMas(h.grupos.length - HORMIGAS)}</p> : null}
      <p className="est-nota amt-s">{te.hormigaRegla(money(h.tope, divisa), 3)}</p>
      <button type="button" className="btn-s est-tope" onClick={onTope}>
        <Gauge aria-hidden={true} focusable={false} />
        {tf.ponerTope}
      </button>
    </Tarjeta>
  );
}

/** Cuántas categorías se comparan en el Resumen; todas, en Distribución. */
const CATEGORIAS = 8;

function Resumen({ d, periodo, enCurso, contra, onAbrir, onCompras, onTope, onTendencias, query }: { d: Data; periodo: Periodo; enCurso: boolean; contra: string | null; onAbrir: (categoria: string) => void; onCompras: (tope: number, grupos: Hormiga["grupos"]) => void; onTope: () => void; onTendencias: () => void; query: string }) {
  const r = d.resumen;
  const salud = useSalud(periodo);
  const { soloGastos, variaciones } = prefs();
  const aprox = r.aproximado.ingresos || r.aproximado.gastos || r.aproximado.neto;
  const lista = d.distribucion.categorias.slice(0, CATEGORIAS);
  return (
    <>
      <div className="est-kpis">
        {soloGastos ? (
          // «Solo gastos» de la app: la cifra es lo gastado y no hay entradas ni «Te queda».
          <Kpi rotulo={tp.gastosDelPeriodo} explica={r.aproximado.gastos ? [t.est.aproximado] : undefined} sub={variaciones && r.variacion.gastos !== null ? <Cambio valor={r.variacion.gastos} subir="peor" /> : t.est.movimientos(r.movimientos)}>
            {r.aproximado.gastos ? "≈ " : ""}
            <Monto importe={r.gastos} divisa={r.divisa} tam="media" />
          </Kpi>
        ) : (
          <Kpi rotulo={enCurso ? t.app.teQueda : t.app.teQuedo} explica={[t.est.netoExplica, ...(aprox ? [t.est.aproximado] : [])]} sub={r.ingresos > 0 ? <span className="amt-s">{tv.deLoQueEntro(money(r.ingresos, r.divisa))}</span> : r.movimientos === 0 ? te.vacio : t.est.movimientos(r.movimientos)}>
            {r.aproximado.neto ? "≈ " : ""}
            <Monto importe={r.neto} divisa={r.divisa} tam="media" />
          </Kpi>
        )}
        <Kpi
          rotulo={tv.promedioDiario}
          sub={
            <>
              {t.est.dias(r.dias)} {variaciones ? <Cambio valor={r.variacion.gasto_medio_diario} subir="peor" /> : null}
            </>
          }
        >
          <Monto importe={r.gasto_medio_diario} divisa={r.divisa} tam="media" />
        </Kpi>
        <Kpi rotulo={tv.mayorGasto} sub={r.gasto_mas_alto ? [r.gasto_mas_alto.nota ?? r.gasto_mas_alto.categoria ?? t.app.sinCategoria, dayLabel(r.gasto_mas_alto.dia)].join(" · ") : t.est.sinGastosPeriodo}>
          <Monto importe={r.gasto_mas_alto?.importe ?? 0} divisa={r.divisa} tam="media" />
        </Kpi>
        <KpiSuscripciones />
      </div>

      {enCurso && salud.d ? <ParaDecidirHoy s={salud.d} r={r} onTendencias={onTendencias} /> : null}

      <div className="est-par ancha">
        <Tarjeta titulo={t.est.topCategorias} lado={variaciones && contra && lista.length > 0 ? <small className="est-nota">{enMayuscula(contra)}</small> : null}>
          {lista.length === 0 ? (
            <p className="empty">{t.est.sinGastosPeriodo}</p>
          ) : (
            <Filas
              lista={lista}
              divisa={r.divisa}
              dim="categorias"
              tope={Math.max(1, ...lista.map((x) => x.importe))}
              aLaDerecha={(s) => (variaciones ? <Cambio valor={s.variacion} subir="peor" /> : null)}
              onAbrir={(s) => (s.categoria_id ? () => onAbrir(s.categoria_id!) : null)}
            />
          )}
        </Tarjeta>
        <div className="est-col">
          <SaludResumen l={salud} />
          {r.hormiga ? (
            <>
              <GastosHormiga h={r.hormiga} d={d} onCompras={(nombre) => onCompras(r.hormiga!.tope, nombre)} onTope={onTope} />
              {/* Parte 9 de la IA web: qué compras son de la misma tienda y un consejo, bajo demanda. */}
              <HormigaIA consulta={query} divisa={r.divisa} />
            </>
          ) : null}
        </div>
      </div>
      <Observaciones d={d} salud={salud} query={query} />
      {r.sin_categoria > 0 ? <p className="note-y">{t.est.sinCategoriaAviso(r.sin_categoria)}</p> : null}
    </>
  );
}

/** Los filtros de esta pantalla: cuentas, etiquetas y necesidad, para ver solo eso o para ocultarlo. Se eligen en borrador. */
function HojaFiltros({ filtros, opciones, fallo, onRetry, onAplicar, onClose }: { filtros: Filtros; opciones: OpcionesRegistros | null; fallo: boolean; onRetry: () => void; onAplicar: (f: Filtros) => void; onClose: () => void }) {
  const [f, setF] = useState(filtros);
  const [ocultar, setOcultar] = useState(false);
  const titulo = useId();
  const cambio = !mismosFiltros(f, filtros);
  const { cerrar, pregunta } = useCierre(cambio, onClose);

  const seccion = (clave: "cuenta" | "etiqueta" | "necesidad", nombre: string, lista: readonly { id: string; nombre: string }[]) => {
    const puestas = valores(f, ocultar ? `no_${clave}` : clave);
    const enElOtro = valores(f, ocultar ? clave : `no_${clave}`);
    return lista.length === 0 ? null : (
      <section className="fil-s" role="group" aria-label={nombre}>
        <h3>{nombre}</h3>
        <div className="fil-ops">
          {lista.map((x) => {
            const marcada = puestas.includes(x.id);
            const otro = enElOtro.includes(x.id);
            return (
              <button key={x.id} type="button" className={`fil-op${otro ? " otro" : ""}`} aria-pressed={marcada} onClick={() => setF(marcar(f, clave, ocultar, [x.id], !marcada))}>
                <span>{!otro ? x.nombre : ocultar ? tr.solo(x.nombre) : tr.sin(x.nombre)}</span>
              </button>
            );
          })}
        </div>
      </section>
    );
  };
  // Dos cuentas con el mismo nombre se distinguen por su divisa.
  const nombreCuenta = (c: OpcionesRegistros["cuentas"][number], todas: OpcionesRegistros["cuentas"]) =>
    [c.nombre, ...(c.divisa && todas.filter((x) => x.nombre === c.nombre).length > 1 ? [c.divisa] : []), ...(c.archivada ? [tr.archivada] : [])].join(" · ");

  return (
    <>
    <Hoja className="fil" etiquetadaPor={titulo} onClose={cerrar} onSubmit={() => onAplicar(f)}>
      <div className="det-h">
        <h2 id={titulo}>{tr.filtros}</h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="seg" role="group" aria-label={tr.filtros}>
        <button type="button" aria-pressed={!ocultar} onClick={() => setOcultar(false)}>
          {tr.mostrarSolo}
        </button>
        <button type="button" aria-pressed={ocultar} onClick={() => setOcultar(true)}>
          {tr.ocultar}
        </button>
      </div>
      <p className="fil-nota" aria-live="polite">
        {ocultar ? tr.ocultarExplica : tr.soloExplica} {tr.combinan}
      </p>
      {opciones ? (
        <div className="fil-cuerpo">
          {seccion("cuenta", tr.cuentas, opciones.cuentas.map((c) => ({ id: c.id, nombre: nombreCuenta(c, opciones.cuentas) })))}
          {seccion("etiqueta", tr.etiquetas, opciones.etiquetas)}
          {seccion("necesidad", tr.necesidad, Object.entries(t.app.necesidades).map(([id, nombre]) => ({ id, nombre })))}
        </div>
      ) : fallo ? (
        <NoCargo onRetry={onRetry} />
      ) : (
        <div aria-busy="true">
          <div className="skel" style={{ width: "40%" }} />
          <div className="skel" />
        </div>
      )}
      {/* Limpia también las categorías que se ven solas o se ocultan, aunque aquí no se elijan: se ven en los chips. */}
      <PieDeFiltros hayQueLimpiar={cambio || Object.keys(filtros).length > 0} listo={opciones !== null} onLimpiar={() => onAplicar({})} />
    </Hoja>
    {pregunta}
    </>
  );
}

/** ¿El estado guardado en el historial trae un período? Si no, se entra con el de la app. */
function periodoElegido(texto: string): boolean {
  try {
    const g: unknown = JSON.parse(texto);
    return typeof g === "object" && g !== null && typeof (g as { periodo?: unknown }).periodo === "string";
  } catch {
    return false;
  }
}

export function Estadisticas({ refresco }: { refresco: number }) {
  const paso = usePaso();
  const estado = useMemo(() => {
    const e = leerEstado(paso.texto);
    // Sin período elegido, el que la app usa por defecto; en «Solo gastos», Distribución reparte solo gastos.
    const conPeriodo = periodoElegido(paso.texto) ? e : { ...e, periodo: periodoInicial() };
    return prefs().soloGastos ? { ...conPeriodo, lado: "gasto" as const, dim: dimensionDe("gasto", conPeriodo.dim) } : conPeriodo;
  }, [paso.texto]);
  const { periodo, tab, lado, dim, filtros } = estado;
  const [leido, setLeido] = useState<{ query: string; d: Data } | null>(null);
  const [cal, setCal] = useState<Calendario>(() => calendarioDePrefs(todayKey()));
  const [error, setError] = useState(false);
  const [opciones, setOpciones] = useState<OpcionesRegistros | null>(null);
  const [opcionesFallo, setOpcionesFallo] = useState(false);
  const [pedir] = useState(ultimoPedido);
  /** «Ponerle un tope» a los gastos hormiga: el asistente de «Nuevo presupuesto», o el formulario al que deja pasar. */
  const [creando, setCreando] = useState<"asistente" | Partial<BorradorP> | null>(null);

  const comparaCon = estado.contra ?? contraElegida();
  const elige: Contra = eligeContra(periodo) ? comparaCon : "anterior";
  const query = new URLSearchParams({ periodo: escribirPeriodo(periodo), ...filtros, ...(elige === "anio" ? { contra: elige } : {}) }).toString();
  const load = useCallback(() => {
    setError(false);
    return pedir(
      getJson<Data>(`/api/estadisticas?${query}`),
      (d) => {
        setLeido({ query, d });
        setCal(d.calendario);
      },
      () => setError(true),
    );
  }, [pedir, query]);
  useEffect(() => load(), [refresco, load]);

  // Los nombres de las cuentas y las etiquetas: para la hoja y para los chips.
  const cargarOpciones = () => {
    setOpcionesFallo(false);
    getJson<OpcionesRegistros>("/api/registros/filtros").then(setOpciones, () => setOpcionesFallo(true));
  };
  useEffect(cargarOpciones, []);

  const data = leido?.query === query ? leido.d : null;
  const contra = data && contraDe(data.resumen, cal.hoy);

  const enCurso = limites(periodo, cal).hasta >= cal.hoy;
  // Ni en el período ni en los últimos seis meses hay nada que medir, y no es por un filtro: la cuenta recién empieza.
  const estrena = data !== null && data.resumen.movimientos === 0 && Object.keys(filtros).length === 0 && data.tendencias.every((x) => x.ingresos === 0 && x.gastos === 0);
  /** Las compras de esos comercios hormiga: hasta el tope, incluido. */
  const verCompras = (tope: number, grupos: Hormiga["grupos"]) =>
    irARegistros(escribirPeriodo(periodo), poner(poner(poner(filtros, "tipo", "gasto"), "monto", `menor:${(tope + 0.01).toFixed(2)}`), "hormiga", filtroHormiga(grupos)));

  /** Lo elegido aquí vale también al entrar en el Panel y en Registros. La pestaña y el reparto son solo de esta pantalla. */
  const cambiar = (c: Partial<EstadoEst>) => {
    const e = { ...estado, ...c };
    if (c.periodo || c.filtros) compartir("estadisticas", e.periodo, c.filtros && e.filtros);
    nav().anotarTexto(guardarEstado(e));
  };
  /** Desde una hoja: la pantalla ocupa su paso con el filtro puesto, y Atrás vuelve a lo que se veía antes de abrirla. */
  const filtrar = (f: Filtros, c: Partial<EstadoEst> = {}) => {
    compartir("estadisticas", periodo, f);
    nav().ir(paso.url, { reemplazar: true, texto: guardarEstado({ ...estado, ...c, filtros: f }) });
  };

  const capa = capaDe(paso, "est-categoria");
  const deCategoria = (id: string) => data && [...data.distribucion.categorias, ...data.distribucion_ingreso.categorias].find((c) => c.id === id);
  const abierta = capa?.id ? deCategoria(capa.id) : null;
  const abrir = (id: string) => nav().abrir({ tipo: "est-categoria", id });
  // Al volver a ella, la categoría puede no tener ya nada en el período.
  const sobra = capa !== undefined && data !== null && !abierta;
  useEffect(() => {
    if (sobra) nav().quitar();
  }, [sobra]);

  return (
    <>
      <div className="est-bar">
        <div className="psegs" role="tablist" aria-label={t.app.estadisticas}>
          {TABS.map((x) => (
            <button key={x} type="button" role="tab" aria-selected={tab === x} aria-label={t.est[x]} className="pseg" onClick={() => cambiar({ tab: x })}>
              {TAB_ICON[x]}
              <span className="pseg-l">{t.est[x]}</span>
            </button>
          ))}
        </div>
        <div className="filtros est-filtros" role="group" aria-label={tr.filtros}>
          <SelectorPeriodo periodo={periodo} cal={cal} onChange={(p: Periodo) => cambiar({ periodo: p })} />
          <button className={`cap-btn${cuantosFiltros(filtros) ? " on" : ""}`} type="button" onClick={() => nav().abrir({ tipo: "est-filtros" })}>
            <SlidersHorizontal aria-hidden={true} focusable={false} />
            {tr.filtros}
            {cuantosFiltros(filtros) ? <span className="fil-n">{cuantosFiltros(filtros)}</span> : null}
          </button>
        </div>
      </div>
      <ChipsFiltros filtros={filtros} opciones={opciones} cuentas={[]} onChange={(f) => cambiar({ filtros: f })} onLimpiar={() => cambiar({ filtros: {} })} />
      {estrena ? null : (
        <Comparado
          periodo={periodo}
          cal={cal}
          contra={elige}
          anterior={data?.resumen.anterior ?? null}
          onChange={(c) => {
            recordarContra(c);
            cambiar({ contra: c });
          }}
        />
      )}

      {estrena ? (
        <div className="cd">
          <Vacio
            de="estadisticas"
            accion={
              <button className="btn-p" type="button" onClick={() => nav().abrir({ tipo: "nuevo" })}>
                {t.app.nuevoRegistro}
              </button>
            }
          />
        </div>
      ) : tab === "tendencias" ? (
        // Sus cifras, sus avisos y su «Reintentar» van aparte; de esta lectura solo toma los últimos seis meses.
        <Tendencias query={query} periodo={periodo} filtros={filtros} contra={elige} seis={data} refresco={refresco} onDia={(dia) => irARegistros(escribirPeriodo({ tipo: "rango", desde: dia, hasta: dia }), poner(filtros, "tipo", "gasto"))} />
      ) : (
        <>
          {error && data ? <Desactualizado onRetry={load} /> : null}
          {error && !data ? (
            <NoCargo onRetry={load} />
          ) : !data ? (
            <Skeleton />
          ) : tab === "resumen" ? (
            <Resumen d={data} periodo={periodo} enCurso={enCurso} contra={contra} onAbrir={abrir} onCompras={verCompras} onTope={() => setCreando("asistente")} onTendencias={() => cambiar({ tab: "tendencias" })} query={query} />
          ) : (
            <Distribucion
              d={data}
              lado={lado}
              dim={dim}
              contra={contra}
              vistazo={{ titulo: deUnVistazo(periodo), anterior: data.resumen.anterior && nombreDelAnterior(periodo, data.resumen.anterior, cal) }}
              enCurso={enCurso}
              soloGastos={prefs().soloGastos}
              query={query}
              onLado={(l) => cambiar({ lado: l, dim: dimensionDe(l, dim) })}
              onDim={(x) => cambiar({ dim: x })}
              onAbrir={abrir}
              onRegistros={({ comercio, cuenta }) => {
                const f = lado === "ambos" ? filtros : poner(filtros, "tipo", lado);
                irARegistros(data.periodo, cuenta ? poner(poner(f, "cuenta", cuenta), "no_cuenta", "") : f, undefined, comercio);
              }}
            />
          )}
        </>
      )}
      {data && tab === "distribucion" && !estrena && (data.resumen.aproximado.gastos || data.resumen.aproximado.ingresos) ? <p className="note-y">{t.est.aproximado}</p> : null}
      {data && data.sin_convertir > 0 && tab !== "tendencias" ? <p className="note-y">{tc.movSinConvertir(data.sin_convertir)}</p> : null}
      {data?.incompleto && tab !== "tendencias" ? <p className="note-y">{t.est.incompleto}</p> : null}

      {data && abierta?.id ? (
        <DetalleCategoria
          key={abierta.id}
          c={abierta}
          d={data}
          contra={contra}
          filtros={filtros}
          refresco={refresco}
          onRegistro={(m: Movimiento) => {
            recordar(m);
            irARegistros(data.periodo, filtrosDe(abierta, filtros), m.id);
          }}
          onRegistros={() => irARegistros(data.periodo, filtrosDe(abierta, filtros))}
          // Con una sola categoría, lo que interesa es qué hay dentro.
          onSolo={() => filtrar(poner(marcar(filtros, "categoria", false, [abierta.id!], true), "categoria", abierta.id!), { dim: dim === "categorias" ? "subcategorias" : dim })}
          onOcultar={() => filtrar(marcar(filtros, "categoria", true, [abierta.id!], true))}
          onClose={() => nav().cerrar()}
        />
      ) : null}
      {creando === "asistente" ? (
        <AsistenteDePresupuesto hoy={cal.hoy} divisa={divisaDeUnoNuevo(data?.resumen.divisa)} periodo="monthly" onCerrar={() => setCreando(null)} onFormulario={setCreando} onGuardado={(id) => nav().ir(urlDePresupuestos({ id }))} />
      ) : creando ? (
        <HojaFormPresupuesto id={null} divisa={divisaDeUnoNuevo(data?.resumen.divisa)} inicial={creando} onCerrar={() => setCreando(null)} onGuardado={(id) => nav().ir(urlDePresupuestos({ id }))} />
      ) : null}
      {capaDe(paso, "est-filtros") ? (
        <HojaFiltros filtros={filtros} opciones={opciones} fallo={opcionesFallo} onRetry={cargarOpciones} onAplicar={(f) => filtrar(f)} onClose={() => nav().cerrar()} />
      ) : null}
    </>
  );
}

/** Registros con el mismo período y los mismos filtros; con `id`, ese registro abierto; `texto`, lo que se busca. Atrás vuelve aquí. */
function irARegistros(periodo: string, filtros: Filtros, id?: string, texto = ""): void {
  nav().ir(urlRegistros({ ...filtros, periodo }, id), { texto: empaquetar({ texto, filtros }) });
}
