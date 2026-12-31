/**
 * Cuotas, el tercer chip de Planificación: lo que pagas y lo que te pagan por partes (lote 5 de la auditoría del
 * 16-dic-2026). Las cifras las calcula el servidor (`worker/lecturas/cuotas.ts`) con las reglas del iPhone.
 *
 * Rediseño del 28-dic-2026: los dos lados a la vez, en dos columnas. A la izquierda, lo que pagas (las compras de cada
 * tarjeta, los préstamos del banco y lo terminado); a la derecha, lo que te pagan. Cada una lleva un tramo por cuota.
 *
 * Todo llega de una vez, con sus calendarios, así que abrir una no pide nada. En una ventana ancha el detalle ocupa la
 * columna derecha hasta que se cierra; en el resto va en una hoja. La dirección dice cuál es (`/cuotas/<id>`).
 *
 * Lo de las ventas está en `Ventas.tsx`: su fila, su detalle y sus hojas (YAL-855). Las hojas de un préstamo, en `Prestamos.tsx`
 * (YAL-856).
 */
import { useEffect, useId, useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { Circle, CircleCheck, CircleDot, FastForward, Minus, Pencil, Plus, X } from "lucide-react";
import { lang, locale, localeNumeros, texts } from "../i18n";
import { avisosAlPie, deArea, TEXTOS as TEXTOS_COMUN } from "../i18n/areas/comun";
import { tCuotas as tq, tCuotasAdelanto as ta, tCuotasEdicion as te, tCuotasLista as tl, tPrestar as tr, tVender as tv } from "../i18n/areas/cuotas";
import { tCuotasCompras as tc } from "../i18n/areas/cuotas-compras";
import { tNavegacion } from "../i18n/areas/navegacion";
import { tPagos } from "../i18n/areas/pagos";
import {
  baseGuardada,
  ventana,
  type Compra,
  type Compras,
  type CuotaDePrestamo,
  type DiasTarjeta,
  type Prestamo,
} from "../../worker/lecturas/cuotasCalculo";
import type { TarjetaDeCuotas } from "../../worker/lecturas/cuotas";
import type { Venta, Ventas } from "../../worker/lecturas/ventasCuotas";
import type { DetalleRegistro } from "../../worker/lecturas/registros";
import { adelantarCuotas, datosDeCuotas, getJson, guardarCuotas, importeDe, quitarCuotas, type BorradorCuotas } from "./api";
import { textoDeInteres } from "./BandejaCuotas";
import { CamposCuotas } from "./CamposCuotas";
import { alNavegar } from "./CuentaDetalle";
import { Calendario, conFormato, Datos, dia, diaCorto, enFrase, FilaCalendario, FilaCuota, mes, nombreDelMes, nota, Tramos } from "./cuotasPiezas";
import { baseElegida, conTea, preguntaLaBase, type CompraDeCuotas } from "./cuotasPrimera";
import { moneyCompleto, named } from "./format";
import { Campo, Campos, Interruptor, Segmentos, textoDeFallo, useOpciones } from "./formulario";
import { Hoja } from "./Hoja";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { Monto, MontoCompleto } from "./Monto";
import { escribirDireccion, nav, type Direccion } from "./navegacion";
import type { Hecho } from "./PagoFechas";
import { laQueTerminaAntes, tramosDeCompra, tramosDePrestamo } from "./planes";
import { AccionesDeCuota, HojaBorrarPrestamo, HojaFormPrestamo, HojaTerminarPrestamo } from "./Prestamos";
import { HojaDevolverSaldo, HojaSaldoEnCuotas } from "./SaldoEnCuotas";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import { NOTA_MAX } from "../../worker/topes";
import { conComprador, DetalleVenta, FilaVenta, HojaBorrarVenta, HojaCobro, HojaFormVenta, useCompradores, type AccionesDeVenta, type Compradores } from "./Ventas";
import "./cuotas.css";

const t = texts();

/** Lo que contesta `/api/cuotas`. Una parte en `null` no se pudo leer. */
interface Data {
  hoy: string;
  compras: Compras | null;
  prestamos: Prestamo[] | null;
  ventas: Ventas | null;
  /** Las tarjetas de crédito, para crear y editar compras. `null`: no se pudieron leer. */
  tarjetas?: TarjetaDeCuotas[] | null;
  /** La categoría que se propone en un préstamo nuevo. */
  subcategoria_prestamos?: string | null;
  avisos: string[];
  incompleto: boolean;
}

type Elegido = { tipo: "compra"; de: Compra } | { tipo: "prestamo"; de: Prestamo } | { tipo: "venta"; de: Venta };

// ─── Días y tasas ──────────────────────────────────────────────────────────────────────────────────────────────

const mesLargo = conFormato({ month: "long", year: "numeric" });
/** El primer día del mes que sigue. */
const mesSiguiente = (d: string) => {
  const [a, m] = [Number(d.slice(0, 4)), Number(d.slice(5, 7))];
  return m === 12 ? `${a + 1}-01-01` : `${a}-${String(m + 1).padStart(2, "0")}-01`;
};
const tasa = (v: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: 2 }).format(v);

// ─── Las piezas de la lista ────────────────────────────────────────────────────────────────────────────────────

function FilaCompra({ c, abierta, onOpen }: { c: Compra; abierta: boolean; onOpen: () => void }) {
  const e = c.estado;
  const comun = { tipo: "compra" as const, id: c.id, titulo: c.titulo ?? tq.compra, tramos: tramosDeCompra(c), abierta, onOpen };
  const interes = c.interes > 0 ? tl.conInteres(moneyCompleto(c.interes, c.divisa)) : tq.sinIntereses;
  if (e.tipo === "terminada") {
    return <FilaCuota {...comun} cifra={<span className="cuo-fin">{tq.pagada}</span>} va={tq.cuotaDe(c.cuotas, c.cuotas)} apagada />;
  }
  if (e.tipo === "por_empezar") {
    return (
      <FilaCuota
        {...comun}
        nota={nota(interes, tq.termina(mes(c.termina)))}
        rotulo={tl.alMes}
        cifra={<MontoCompleto importe={c.calendario[0]?.cuota} divisa={c.divisa} className="amt" />}
        va={tq.empieza(mes(e.fecha))}
        queda={tl.quedanDe(moneyCompleto(c.total, c.divisa), moneyCompleto(c.total, c.divisa))}
      />
    );
  }
  return (
    <FilaCuota
      {...comun}
      nota={nota(interes, tq.termina(mes(c.termina)))}
      // Manda lo que falta, como en la app (PAGO-66); la cuota va con su número.
      rotulo={tl.queda}
      cifra={<MontoCompleto importe={e.quedan} divisa={c.divisa} className="amt" />}
      va={<span className="amt-s">{tq.cuotaDeMonto(e.numero, c.cuotas, moneyCompleto(e.cuota, c.divisa))}</span>}
    />
  );
}

function FilaPrestamo({ p, abierta, onOpen }: { p: Prestamo; abierta: boolean; onOpen: () => void }) {
  const comun = { tipo: "prestamo" as const, id: p.id, titulo: named(p.nombre), tramos: tramosDePrestamo(p), va: tq.pagadasDe(p.pagadas, p.cuotas), abierta, onOpen };
  if (p.estado === "terminado" || !p.proxima) return <FilaCuota {...comun} cifra={<span className="cuo-fin">{tq.terminado}</span>} apagada />;
  return (
    <FilaCuota
      {...comun}
      nota={p.estado === "pausado" ? tq.pausado : nota(tl.proximaEl(diaCorto(p.proxima.fecha)), tq.terminas(mes(p.termina)))}
      rotulo={tl.alMes}
      cifra={<MontoCompleto importe={p.cuota} divisa={p.divisa} className="amt" />}
      queda={tq.debesMonto(moneyCompleto(p.debes, p.divisa))}
      apagada={p.estado === "pausado"}
    />
  );
}

interface Abrir {
  abierta: string | null;
  abrir: (id: string) => void;
}

const SinNada = ({ titulo, texto }: { titulo: string; texto: string }) => (
  <div className="cuo-sin">
    <b>{titulo}</b>
    <p className="empty">{texto}</p>
  </div>
);

/** El nombre de la tarjeta y lo que suma este mes; con una sola, ya lo dice la cabecera. */
function LoQuePagas({ compras, abierta, abrir }: { compras: Compras } & Abrir) {
  const una = compras.grupos.length === 1;
  return (
    <section className="cd cuo-cd" aria-label={tl.pagas}>
      <h2>{tl.pagas}</h2>
      {compras.grupos.length === 0 ? <SinNada titulo={tq.sinComprasTitulo} texto={te.sinComprasWeb} /> : null}
      {compras.grupos.map((g) => (
        <div className="cuo-grupo" key={g.id}>
          {una ? null : (
            <h3 className="cuo-h">
              <span>{named(g.tarjeta)}</span>
              <MontoCompleto importe={g.este_mes} divisa={g.divisa} className="amt" />
            </h3>
          )}
          <div className="cuo-filas">
            {g.compras.map((c) => (
              <FilaCompra key={c.id} c={c} abierta={abierta === c.id} onOpen={() => abrir(c.id)} />
            ))}
          </div>
          <p className="cuo-nota amt-s">{tq.porVenir(moneyCompleto(g.por_venir, g.divisa))}</p>
        </div>
      ))}
    </section>
  );
}

function LoQueTePagan({ ventas, hoy, compradores, abierta, abrir }: { ventas: Ventas; hoy: string; compradores: Compradores } & Abrir) {
  const { por_cobrar, cobradas, resumen } = ventas;
  const filas = (lista: Venta[]) => (
    <div className="cuo-filas">
      {lista.map((v) => (
        <FilaVenta key={v.id} v={v} compradores={compradores} abierta={abierta === v.id} onOpen={() => abrir(v.id)} />
      ))}
    </div>
  );
  return (
    <section className="cd cuo-cd" aria-label={tl.tePagan}>
      <h2>{tl.tePagan}</h2>
      {por_cobrar.length + cobradas.length === 0 ? <SinNada titulo={tq.sinVentasTitulo} texto={tv.vacio} /> : null}
      {resumen.length > 0 ? (
        <div className="cuo-res">
          <span>{tq.tePagan(nombreDelMes(hoy))}</span>
          {resumen.map((r) => (
            <div key={r.divisa}>
              <MontoCompleto importe={r.este_mes} divisa={r.divisa} tam="media" className="amt in" />
              <small className="amt-s">
                {r.atrasado > 0 ? <span className="cuo-tarde">{tq.atrasados(moneyCompleto(r.atrasado, r.divisa))} · </span> : null}
                {tq.faltaCobrar(moneyCompleto(r.falta, r.divisa))}
              </small>
            </div>
          ))}
        </div>
      ) : null}
      {por_cobrar.length > 0 ? filas(por_cobrar) : null}
      {cobradas.length > 0 ? (
        <>
          <h3 className="cuo-h">{tq.cobradas}</h3>
          {filas(cobradas)}
        </>
      ) : null}
    </section>
  );
}

function Consejo({ c }: { c: Compra }) {
  return (
    <GotaDice>
      <b>{tl.termina(c.titulo ?? tq.compra, enFrase(mesLargo(c.termina)))}</b> <span className="amt-s">{tl.desde(nombreDelMes(mesSiguiente(c.termina)), moneyCompleto(c.cuota, c.divisa))}</span>
    </GotaDice>
  );
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

const ESTADO_COMPRA = { pagada: tq.cuotaPagada, este_mes: tq.esteMes, por_venir: tq.cuotaPorVenir, adelantada: ta.adelantada } as const;

/** Editar y quitar las cuotas de una compra, debajo de su detalle. Una parte del saldo inicial se cambia y se devuelve a él. */
function AccionesCompra({ c, acciones }: { c: Compra; acciones: AccionesDeCompra | null }) {
  if (!acciones) return null;
  if (!c.editable) {
    return (
      <div className="cuo-acc">
        <button className="btn-s" type="button" onClick={() => acciones.editar(c)}>
          <Pencil aria-hidden={true} focusable={false} />
          {te.tituloEditar}
        </button>
        <button className="btn-s cuo-quitar" type="button" onClick={() => acciones.quitar(c)}>
          {tc.saldoDevolver}
        </button>
      </div>
    );
  }
  return (
    <div className="cuo-acc">
      {/* Como el iPhone: solo si queda alguna por adelantar. */}
      {c.adelanto.length > 0 ? (
        <button className="btn-s cuo-adelantar" type="button" onClick={() => acciones.adelantar(c)}>
          <FastForward aria-hidden={true} focusable={false} />
          {ta.boton}
        </button>
      ) : null}
      <button className="btn-s" type="button" onClick={() => acciones.editar(c)}>
        <Pencil aria-hidden={true} focusable={false} />
        {te.tituloEditar}
      </button>
      <button className="btn-s cuo-quitar" type="button" onClick={() => acciones.quitar(c)}>
        {te.quitar}
      </button>
    </div>
  );
}

export function DetalleCompra({ c, acciones }: { c: Compra; acciones: AccionesDeCompra | null }) {
  return (
    <>
      <div className="det-top">
        <b>{c.titulo ?? tq.compra}</b>
        <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
        <Tramos llenos={tramosDeCompra(c)} apagada={c.estado.tipo === "terminada"} />
        <span className="fade">{[named(c.tarjeta), dia(c.fecha), c.tea > 0 ? tq.tea(tasa(c.tea)) : tq.sinIntereses].join(" · ")}</span>
      </div>
      <Datos
        filas={[
          [tq.cuota, moneyCompleto(c.cuota, c.divisa), true],
          c.interes > 0 ? [tq.interesTotal, moneyCompleto(c.interes, c.divisa), true] : null,
          [tq.pagasEnTotal, moneyCompleto(c.total, c.divisa), true],
          c.adelantadas > 0 ? [ta.yaAdelantaste, moneyCompleto(c.monto_adelantado, c.divisa), true] : null,
        ]}
      />
      <Calendario titulo={tq.calendario}>
        {c.calendario.map((f) => (
          <FilaCalendario
            key={f.numero}
            titulo={tq.cuotaDe(f.numero, c.cuotas)}
            detalle={`${dia(f.fecha)} · ${ESTADO_COMPRA[f.estado]}`}
            importe={f.cuota}
            divisa={c.divisa}
            toca={f.estado === "este_mes"}
            adelantada={f.estado === "adelantada"}
          />
        ))}
      </Calendario>
      {c.tea > 0 ? <p className="fade small">{tq.notaInteres}</p> : null}
      <AccionesCompra c={c} acciones={acciones} />
    </>
  );
}

function FilaPrestamoCal({ f, p, completa }: { f: CuotaDePrestamo; p: Prestamo; completa: boolean }) {
  const estado = f.numero <= p.pagadas ? "pagada" : f.numero === p.pagadas + 1 ? "proxima" : "pendiente";
  const Icono = { pagada: CircleCheck, proxima: CircleDot, pendiente: Circle }[estado];
  return (
    <FilaCalendario
      titulo={tq.cuotaFecha(f.numero, dia(f.fecha))}
      detalle={
        <>
          {estado === "pendiente" ? null : <span className={completa ? "solo-lectores" : undefined}>{estado === "pagada" ? tq.cuotaPagada : tq.cuotaProxima}</span>}
          {completa ? (
            <span className="amt-s">
              {tq.capital} {moneyCompleto(f.capital, p.divisa)} · {tq.interes} {moneyCompleto(f.interes, p.divisa)}
            </span>
          ) : null}
        </>
      }
      importe={f.pago}
      divisa={p.divisa}
      toca={estado === "proxima"}
      icono={<Icono className={`cuo-i ${estado}`} aria-hidden={true} focusable={false} />}
    />
  );
}

export interface AccionesDePrestamo {
  editar: (p: Prestamo) => void;
  terminar: (p: Prestamo) => void;
  borrar: (p: Prestamo) => void;
  /** Se pagó, se saltó o se reanudó la cuota que toca. */
  hecho: (h: Hecho) => void;
}

function DetallePrestamo({ p, acciones }: { p: Prestamo; acciones: AccionesDePrestamo }) {
  const [todas, setTodas] = useState(false);
  const cal = useRef<HTMLOListElement>(null);
  // El botón desaparece al pulsarlo: el foco pasa a lo que abrió.
  useEffect(() => {
    if (todas) cal.current?.focus({ preventScroll: true });
  }, [todas]);
  const fin = p.estado === "terminado";
  const [desde, hasta] = todas ? [0, p.cuotas] : ventana(p.cuotas, p.pagadas);
  return (
    <>
      <div className="det-top">
        <b>{named(p.nombre)}</b>
        {fin ? (
          <>
            <span className="cuo-fin">{tq.prestamoTerminado}</span>
            <span className="fade">{tq.loTerminaste(mes(p.terminado ?? p.termina))}</span>
          </>
        ) : (
          <>
            <span className="fade">{tq.debes}</span>
            <MontoCompleto importe={p.debes} divisa={p.divisa} className="amt det-amt" />
            <Tramos llenos={tramosDePrestamo(p)} apagada={p.estado === "pausado"} />
            <span className="fade">
              {[p.estado === "pausado" ? tq.pausado : null, tq.pagadasDe(p.pagadas, p.cuotas), tq.terminas(mes(p.termina))].filter(Boolean).join(" · ")}
            </span>
          </>
        )}
      </div>
      {p.proxima ? (
        <div className="det-list cuo-prox">
          <span>{tq.proxima(p.proxima.numero, p.cuotas)}</span>
          <MontoCompleto importe={p.cuota} divisa={p.divisa} className="amt" />
          <span>{p.cuenta ? tq.desde(dia(p.proxima.fecha), p.cuenta) : dia(p.proxima.fecha)}</span>
        </div>
      ) : null}
      {fin ? null : <AccionesDeCuota p={p} onHecho={acciones.hecho} />}
      <Datos
        filas={
          fin
            ? [[tq.monto, moneyCompleto(p.monto, p.divisa), true], [tq.cuotas, String(p.cuotas)], [tq.teaRotulo, tasa(p.tea)]]
            : [[tq.pagado, moneyCompleto(p.pagado, p.divisa), true], [tq.interesFalta, moneyCompleto(p.interes_que_falta, p.divisa), true], [tq.teaRotulo, tasa(p.tea)]]
        }
      />
      {!fin && p.otros_cargos !== 0 ? (
        <p className="fade small">
          <span className="amt-s">{tq.otrosCargos(moneyCompleto(p.otros_cargos, p.divisa))}</span>
          {p.tcea !== null ? ` · ${tq.tcea(tasa(p.tcea))}` : ""}
        </p>
      ) : null}
      <Calendario titulo={tq.calendario} foco={cal}>
        {p.calendario.slice(desde, hasta).map((f) => (
          <FilaPrestamoCal key={f.numero} f={f} p={p} completa={todas} />
        ))}
      </Calendario>
      {!todas && hasta - desde < p.cuotas ? (
        <button className="btn-s cuo-todas" type="button" onClick={() => setTodas(true)}>
          {tq.verTodas(p.cuotas)}
        </button>
      ) : null}
      {fin ? null : (
        <div className="cuo-terminar">
          <button className="btn-s cuo-quitar" type="button" onClick={() => acciones.terminar(p)}>
            {tr.terminar}
          </button>
          <p className="fade small">{tr.terminarNota}</p>
        </div>
      )}
      <div className="cuo-acc">
        <button className="btn-s" type="button" onClick={() => acciones.editar(p)}>
          <Pencil aria-hidden={true} focusable={false} />
          {tr.editar}
        </button>
        <a className="btn-s" href={urlDelPago(p.id)} onClick={alNavegar(urlDelPago(p.id), () => nav().ir(urlDelPago(p.id)))}>
          {tPagos.historial}
        </a>
        <button className="btn-s cuo-quitar" type="button" onClick={() => acciones.borrar(p)}>
          {tr.eliminar}
        </button>
      </div>
    </>
  );
}

/** El mismo préstamo en Planificados: su historial de fechas y sus registros. */
const urlDelPago = (id: string) => `/pagos/${encodeURIComponent(id)}`;

const tituloDe = (e: Elegido | null) => (!e ? tq.chip : e.tipo === "compra" ? tq.compra : e.tipo === "prestamo" ? tq.prestamo : tq.venta);

/** El detalle de lo que sea. Sin nada que enseñar (un enlace a algo que ya no está), lo dice. */
function Ficha({ e, compradores, acciones, deCompra, dePrestamo, deVenta }: {
  e: Elegido | null;
  compradores: Compradores;
  acciones?: ReactNode;
  deCompra: AccionesDeCompra | null;
  dePrestamo: AccionesDePrestamo;
  deVenta: AccionesDeVenta;
}) {
  return (
    <>
      <div className="det-h">
        <h2>{tituloDe(e)}</h2>
        {acciones}
      </div>
      {!e ? (
        <p className="empty" role="status">
          {tNavegacion.registroNoEsta}
        </p>
      ) : e.tipo === "compra" ? (
        <DetalleCompra c={e.de} acciones={deCompra} />
      ) : e.tipo === "prestamo" ? (
        <DetallePrestamo key={e.de.id} p={e.de} acciones={dePrestamo} />
      ) : (
        <DetalleVenta key={e.de.id} v={e.de} compradores={compradores} acciones={deVenta} />
      )}
    </>
  );
}

// ─── Crear, editar y quitar las cuotas (paridad 6/9) ────────────────────────────────────────────────────────────

export interface AccionesDeCompra {
  editar: (c: Compra) => void;
  quitar: (c: Compra) => void;
  adelantar: (c: Compra) => void;
}

type HojaAbierta =
  | { tipo: "nueva"; que: "compra" | "venta" | "prestamo" }
  | { tipo: "editar"; c: Compra }
  | { tipo: "quitar"; c: Compra }
  | { tipo: "adelantar"; c: Compra }
  | { tipo: "cobrar"; v: Venta; forma: "todo" | "parte" }
  | { tipo: "editar-venta"; v: Venta }
  | { tipo: "borrar-venta"; v: Venta }
  | { tipo: "editar-prestamo" | "terminar-prestamo" | "borrar-prestamo"; p: Prestamo };

const SIN_DIAS: DiasTarjeta = { corte: null, pago: null };
const diasDe = (t: TarjetaDeCuotas | undefined): DiasTarjeta => (t ? { corte: t.corte, pago: t.pago } : SIN_DIAS);
export const montoDe = importeDe;
/** Un gasto de la tarjeta que aún no va en cuotas, o una compra que ya va. */
type CompraOGasto = Pick<Compra, "id" | "titulo" | "monto" | "divisa" | "tarjeta" | "tarjeta_id" | "fecha"> & Partial<Pick<Compra, "cuotas" | "tea" | "primer_pago">>;
/**
 * La hoja de una compra en cuotas, como el formulario de la app (`CompraEnCuotasEditorView`): al crear, la compra
 * (descripción, monto, tarjeta, fecha y categoría) y sus cuotas; al editar o pasar a cuotas un gasto, solo las cuotas, el
 * interés y la primera cuota.
 * La primera cuota se elige entre los pagos de la tarjeta que tocan con 0 a 3 meses de gracia, con su fecha; y abajo, lo
 * que se paga cada mes y en total.
 */
function HojaFormCuotas({ c, tarjetas: leidas, hoy, selector, desde, onCerrar, onGuardado }: {
  /** La que se edita, el gasto que pasa a cuotas o `null` para una nueva. */
  c: CompraOGasto | null;
  /** `null`: no se pudieron leer. */
  tarjetas: TarjetaDeCuotas[] | null;
  hoy: string;
  /** «Compré | Vendí», solo al anotar una nueva. */
  selector?: ReactNode;
  /** Al crear, lo ya escrito en «Nuevo registro» (NUEVO-08). */
  desde?: Partial<Pick<BorradorCuotas, "nota" | "monto" | "tarjeta" | "fecha" | "subcategoria">>;
  onCerrar: () => void;
  onGuardado: (id: string, mensaje: string) => void;
}) {
  const uid = useId();
  const tarjetas = leidas ?? [];
  const visibles = tarjetas.filter((x) => !x.oculta);
  const tarjetaDe = (id: string) => tarjetas.find((x) => x.id === id);
  // Al editar, la base y la gracia de lo guardado: con la misma gracia la primera cuota no se mueve.
  const guardada = c?.primer_pago ? { primerPago: c.primer_pago, ...baseGuardada(c.primer_pago, c.fecha, hoy, diasDe(tarjetaDe(c.tarjeta_id))) } : null;
  const [b, setB] = useState<BorradorCuotas>(() => ({
    nota: "",
    monto: c ? c.monto.toFixed(2) : "",
    tarjeta: visibles[0]?.id ?? "",
    fecha: hoy,
    subcategoria: "",
    cuotas: c?.cuotas ?? 6,
    conIntereses: (c?.tea ?? 0) > 0,
    ...conTea(c?.tea ?? 0),
    gracia: guardada?.gracia ?? 0,
    ...desde,
  }));
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const inicial = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const poner = <K extends keyof BorradorCuotas>(k: K, v: BorradorCuotas[K]) => setB((x) => ({ ...x, [k]: v }));

  const tarjeta = tarjetaDe(c ? c.tarjeta_id : b.tarjeta);
  const dias = diasDe(tarjeta);
  const divisa = c?.divisa ?? tarjeta?.divisa ?? "";
  const compra: CompraDeCuotas = { fecha: c?.fecha ?? (b.fecha || hoy), dias, hoy, yaExiste: c !== null, guardada, tarjeta: tarjeta?.id };
  const titulo = !c ? te.tituloNueva : c.primer_pago ? te.tituloEditar : tc.pasar;
  const monto = c ? c.monto : montoDe(b.monto);
  const grupos = (opciones && opciones !== "error" ? opciones.categorias : []).filter((x) => !x.es_ingreso && !x.oculta);
  // Sin tarjeta no hay compra que anotar, pero sí una venta: la hoja se abre igual y lo dice.
  const sinTarjeta = !c && visibles.length === 0 ? (leidas ? te.sinTarjetas : deArea(TEXTOS_COMUN).sinCuentas) : null;

  const enviar = async () => {
    if (ocupado || sinTarjeta) return;
    const datos = datosDeCuotas({ ...b, base: preguntaLaBase(compra) ? baseElegida(compra, b) : undefined }, !c, hoy);
    if (typeof datos === "string") {
      setError(textoDeInteres(datos) ?? (datos === "faltan" ? te.faltan : datos === "fecha" ? te.errorFecha : te.errorCuotas));
      return;
    }
    setOcupado(true);
    setError(null);
    try {
      const r = await guardarCuotas(c?.id ?? null, datos, lang());
      onGuardado(r.id, r.intereses_pendientes ? tc.pendientes : r.creada ? te.creada : te.guardada);
    } catch (err) {
      setError(textoDeFallo(err, { monto: te.faltan, tarjeta: te.faltan, subcategoria: te.faltan, cuotas: te.errorCuotas, tea: te.errorTea, fecha: te.errorFecha, gracia: te.errorCuotas }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={inicial}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        {selector}
        {sinTarjeta ? <p className="fm-nota">{sinTarjeta}</p> : null}
        {c ? (
          <div className="det-top">
            <b>{c.titulo ?? tq.compra}</b>
            <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
            <span className="fade">{[named(c.tarjeta), dia(c.fecha)].join(" · ")}</span>
          </div>
        ) : sinTarjeta ? null : (
          <Campos titulo={te.compra}>
            <Campo etiqueta={te.descripcion} htmlFor={`${uid}-d`}>
              <input id={`${uid}-d`} ref={inicial} value={b.nota} maxLength={NOTA_MAX} placeholder={te.descripcionEj} autoComplete="off" onChange={(e) => poner("nota", e.target.value)} />
            </Campo>
            <Campo etiqueta={te.monto} htmlFor={`${uid}-m`}>
              <input id={`${uid}-m`} inputMode="decimal" value={b.monto} placeholder="0.00" autoComplete="off" onChange={(e) => poner("monto", e.target.value)} />
            </Campo>
            <Campo etiqueta={te.tarjeta} htmlFor={`${uid}-c`}>
              <select id={`${uid}-c`} value={b.tarjeta} onChange={(e) => poner("tarjeta", e.target.value)}>
                {visibles.map((x) => (
                  <option key={x.id} value={x.id}>
                    {named(x.nombre)}
                  </option>
                ))}
              </select>
            </Campo>
            <Campo etiqueta={te.fecha} htmlFor={`${uid}-f`}>
              <input id={`${uid}-f`} type="date" value={b.fecha} max={hoy} onChange={(e) => poner("fecha", e.target.value)} />
            </Campo>
            <Campo etiqueta={te.categoria} htmlFor={`${uid}-s`}>
              <select id={`${uid}-s`} value={b.subcategoria} onChange={(e) => poner("subcategoria", e.target.value)}>
                <option value="">{opciones === null ? t.cargando : te.elegir}</option>
                {grupos.map((g) => (
                  <optgroup key={g.id} label={named(g.nombre)}>
                    {g.subcategorias
                      .filter((x) => !x.oculta)
                      .map((x) => (
                        <option key={x.id} value={x.id}>
                          {named(x.nombre)}
                        </option>
                      ))}
                  </optgroup>
                ))}
              </select>
            </Campo>
          </Campos>
        )}
        {sinTarjeta ? null : (
          <>
            <CamposCuotas valor={b} onCambio={(x) => setB((y) => ({ ...y, ...x }))} compra={compra} monto={monto} divisa={divisa} inicial={c ? inicial : undefined} />
            <p className="fm-nota">{te.cuentaEntera}</p>
          </>
        )}
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado || sinTarjeta !== null} aria-busy={ocupado}>
            {ocupado ? te.guardando : te.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/**
 * Las cuotas desde un registro, cuando llegan los días de las tarjetas. «En cuotas» de «Nuevo registro» (NUEVO-08): la hoja de una
 * compra nueva con lo escrito. «Pasar a cuotas» de un gasto ya guardado (PAGO-59): la misma, con ese gasto. Y si es el saldo inicial
 * de una tarjeta, la de pasar una parte (PAGO-65).
 */
export function CuotasDesdeRegistro({ desde, de, onCerrar, onGuardado }: {
  desde?: Partial<BorradorCuotas>;
  de?: { id: string; titulo: string; fecha: string } & NonNullable<DetalleRegistro["a_cuotas"]>;
  onCerrar: () => void;
  onGuardado: (mensaje: string) => void;
}) {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  useEffect(() => {
    let vigente = true;
    setError(false);
    getJson<Data>("/api/cuotas").then(
      (d) => vigente && setData(d),
      () => vigente && setError(true),
    );
    return () => {
      vigente = false;
    };
  }, [intento]);
  const tarjeta = de && data?.tarjetas?.find((x) => x.id === de.tarjeta);
  if (data && de?.que === "saldo" && tarjeta) return <HojaSaldoEnCuotas parte={null} tarjeta={tarjeta} hoy={data.hoy} onCerrar={onCerrar} onGuardado={onGuardado} />;
  if (data && (!de || (de.que === "compra" && tarjeta))) {
    const c = de && tarjeta ? { id: de.id, titulo: de.titulo, monto: de.monto, fecha: de.fecha, tarjeta_id: tarjeta.id, tarjeta: tarjeta.nombre, divisa: tarjeta.divisa } : null;
    return <HojaFormCuotas c={c} tarjetas={data.tarjetas ?? null} hoy={data.hoy} desde={desde} onCerrar={onCerrar} onGuardado={(_, mensaje) => onGuardado(mensaje)} />;
  }
  const titulo = !de ? te.tituloNueva : de.que === "saldo" ? tc.saldoPasar : tc.pasar;
  return (
    <Hoja className="det-sheet fm-hoja" etiqueta={titulo} onClose={onCerrar}>
      <div className="det-h">
        <h2>{titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {error || data ? <NoCargo onRetry={() => (setData(null), setIntento((n) => n + 1))} /> : <div className="skel" aria-busy="true" />}
    </Hoja>
  );
}

/** «¿Quitar las cuotas?»: lo que deja de repartirse antes de confirmar (`CompraEnCuotasDetailView`). */
function HojaQuitar({ c, onCerrar, onQuitada }: { c: Compra; onCerrar: () => void; onQuitada: (mensaje: string) => void }) {
  const uid = useId();
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  // Las adelantadas ya se pagaron: no dejan de repartirse.
  const pendientes = c.calendario.filter((f) => f.estado !== "pagada" && f.estado !== "adelantada");
  const falta = pendientes.reduce((s, f) => s + Math.round(f.cuota * 100), 0) / 100;
  const quitar = async () => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      const r = await quitarCuotas(c.id);
      onQuitada(r.intereses_pendientes ? tc.pendientes : te.quitada);
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{te.quitarTitulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        <div className="det-top">
          <b>{c.titulo ?? tq.compra}</b>
          <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
          <span className="fade">{[named(c.tarjeta), tq.pagadasDe(c.cuotas - pendientes.length, c.cuotas)].join(" · ")}</span>
        </div>
        {pendientes.length > 0 ? <p className="cuo-impacto amt-s">{te.impacto(pendientes.length, moneyCompleto(falta, c.divisa))}</p> : null}
        <p className="fm-nota">{te.quitarMensaje}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p cuo-peligro" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void quitar()}>
            {ocupado ? te.quitando : te.quitarConfirmar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/**
 * «Adelantar cuotas» (YAL-606), como la hoja del iPhone (`AdelantarCuotasSheet`, YAL-598): elige cuántas de las que faltan
 * (1…pendientes), ve lo que paga hoy, el interés que se ahorra, las que quedan y la nueva última cuota, y confirma. Las
 * cifras de cada opción llegan calculadas del servidor (`adelanto` en `cuotasCalculo.ts`), que vuelve a validar al guardar.
 */
export function HojaAdelantar({ c, onCerrar, onAdelantada }: { c: Compra; onCerrar: () => void; onAdelantada: (mensaje: string) => void }) {
  const uid = useId();
  const [n, setN] = useState(1);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const maximo = c.adelanto.length;
  const a = c.adelanto[Math.min(n, maximo) - 1];
  const confirmar = async () => {
    if (ocupado || !a) return;
    setOcupado(true);
    setError(null);
    try {
      await adelantarCuotas(c.id, a.cuotas, lang());
      onAdelantada(ta.hecho(a.cuotas));
    } catch (err) {
      setError(textoDeFallo(err, { cuotas: ta.error }));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void confirmar()}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ta.boton}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        <div className="det-top">
          <b>{c.titulo ?? tq.compra}</b>
          <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
          <span className="fade">{[named(c.tarjeta), c.tea > 0 ? tq.tea(tasa(c.tea)) : tq.sinIntereses].join(" · ")}</span>
        </div>
        <p className="fm-nota">{ta.intro}</p>
        {a ? (
          <>
            <div className="cuo-paso" role="group" aria-labelledby={`${uid}-n`}>
              <span id={`${uid}-n`}>{ta.cuantas}</span>
              <span className="cuo-paso-c">
                <button className="ib" type="button" disabled={n <= 1} onClick={() => setN((x) => Math.max(1, x - 1))} aria-label={ta.menos}>
                  <Minus aria-hidden={true} focusable={false} />
                </button>
                <output className="amt-s" aria-live="polite">
                  {a.cuotas}
                </output>
                <button className="ib" type="button" disabled={n >= maximo} onClick={() => setN((x) => Math.min(maximo, x + 1))} aria-label={ta.mas}>
                  <Plus aria-hidden={true} focusable={false} />
                </button>
              </span>
            </div>
            <p className="fm-nota cuo-max">{ta.maximo(maximo)}</p>
            <Datos
              filas={[
                [ta.pagasAhora, <b key="p">{moneyCompleto(a.pagas_ahora, c.divisa)}</b>, true],
                a.interes_ahorrado > 0 ? [ta.interesAhorrado, moneyCompleto(a.interes_ahorrado, c.divisa), true] : null,
                [ta.quedan, String(a.quedan)],
                a.nueva_ultima ? [ta.nuevaUltima, dia(a.nueva_ultima)] : null,
              ]}
            />
            <p className="fm-nota">{a.nueva_ultima ? ta.facturado : `${ta.terminas} ${ta.facturado}`}</p>
          </>
        ) : null}
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado || !a} aria-busy={ocupado}>
            {ocupado ? ta.adelantando : ta.confirmar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

// ─── La pantalla ───────────────────────────────────────────────────────────────────────────────────────────────

/** Desde qué ancho el detalle va en la columna derecha: el de Registros y el Panel. */
const mq = () => window.matchMedia("(min-width: 1121px)");
const seguirAncho = (f: () => void) => {
  const m = mq();
  m.addEventListener("change", f);
  return () => m.removeEventListener("change", f);
};

/** Todo lo que se puede abrir. */
const todosDe = (d: Data): Elegido[] => [
  ...[...(d.compras?.grupos.flatMap((g) => g.compras) ?? []), ...(d.compras?.terminadas ?? [])].map((de): Elegido => ({ tipo: "compra", de })),
  ...(d.prestamos ?? []).map((de): Elegido => ({ tipo: "prestamo", de })),
  ...[...(d.ventas?.por_cobrar ?? []), ...(d.ventas?.cobradas ?? [])].map((de): Elegido => ({ tipo: "venta", de })),
];

const url = (id?: string) => escribirDireccion({ sec: "cuotas", id }, "panel");

export function Cuotas({ dir, refresco, onCambio }: { dir: Direccion; refresco: number; onCambio: () => void }) {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const ancho = useSyncExternalStore(seguirAncho, () => mq().matches);
  const reintentar = () => setIntento((n) => n + 1);
  const [hoja, setHoja] = useState<HojaAbierta | null>(null);
  const [aviso, setAviso] = useState<{ texto: string; deshacer?: Hecho["deshacer"] } | null>(null);
  // Al abrir una venta su fila deja sitio al detalle: el foco va con él, y al cerrar vuelve a la fila.
  const costado = useRef<HTMLElement>(null);
  const par = useRef<HTMLDivElement>(null);
  const antes = useRef<string | null>(null);
  useEffect(() => {
    const previa = antes.current;
    antes.current = dir.id;
    if (!ancho || previa === dir.id) return;
    if (dir.id) costado.current?.focus({ preventScroll: true });
    else if (previa) par.current?.querySelector<HTMLElement>(`[data-id="${CSS.escape(previa)}"]`)?.focus({ preventScroll: true });
  }, [dir.id, ancho]);

  useEffect(() => {
    setError(false);
    return pedir(getJson<Data>("/api/cuotas"), setData, () => setError(true));
  }, [pedir, intento, refresco]);

  // También al anotar o editar una venta, para elegir a quién.
  const eligiendo = (hoja?.tipo === "nueva" && hoja.que === "venta") || hoja?.tipo === "editar-venta";
  const compradores = useCompradores(eligiendo || conComprador(data?.ventas), refresco);

  if (error && !data) return <NoCargo onRetry={reintentar} />;
  if (!data) {
    return (
      <div className="cd" aria-busy="true">
        <div className="skel" style={{ width: "30%" }} />
        <div className="skel" style={{ width: "55%", height: 30 }} />
        <div className="skel" />
      </div>
    );
  }

  const elegido = dir.id === null ? null : (todosDe(data).find((e) => e.de.id === dir.id) ?? null);
  const cerrar = () => nav().cerrar(url());
  const props: Abrir = {
    abierta: elegido?.de.id ?? null,
    // Con una ya abierta, la siguiente ocupa su paso: Atrás vuelve a la lista.
    abrir: (id) => nav().ir(url(id), { reemplazar: dir.id !== null }),
  };
  const lineas = avisosAlPie(data.avisos, data.incompleto);
  // Crear y editar desde la web: solo con las tarjetas leídas (sus días dan la primera cuota).
  const tarjetas = data.tarjetas ?? null;
  const suTarjeta = (c: Compra) => tarjetas?.find((x) => x.id === c.tarjeta_id);
  const conTarjetas = tarjetas !== null && tarjetas.some((x) => !x.oculta);
  const deVenta: AccionesDeVenta = {
    cobrar: (v, forma) => (setAviso(null), setHoja({ tipo: "cobrar", v, forma })),
    editar: (v) => (setAviso(null), setHoja({ tipo: "editar-venta", v })),
    borrar: (v) => (setAviso(null), setHoja({ tipo: "borrar-venta", v })),
  };
  /** Cierra la hoja, lo dice y vuelve a leer; también los saldos y la Bandeja, que un cobro mueve. */
  const hecho = (texto: string, deshacer?: Hecho["deshacer"]) => {
    setHoja(null);
    setAviso({ texto, deshacer });
    reintentar();
    onCambio();
  };
  const deshacer = () => {
    const f = aviso?.deshacer;
    setAviso(null);
    f?.()
      .catch((err: unknown) => setAviso({ texto: textoDeFallo(err, {}) }))
      .finally(() => (reintentar(), onCambio()));
  };
  const dePrestamo: AccionesDePrestamo = {
    editar: (p) => (setAviso(null), setHoja({ tipo: "editar-prestamo", p })),
    terminar: (p) => (setAviso(null), setHoja({ tipo: "terminar-prestamo", p })),
    borrar: (p) => (setAviso(null), setHoja({ tipo: "borrar-prestamo", p })),
    hecho: (h) => hecho(h.texto, h.deshacer),
  };
  const deCompra: AccionesDeCompra | null = tarjetas
    ? {
        editar: (c) => (setAviso(null), setHoja({ tipo: "editar", c })),
        quitar: (c) => (setAviso(null), setHoja({ tipo: "quitar", c })),
        adelantar: (c) => (setAviso(null), setHoja({ tipo: "adelantar", c })),
      }
    : null;

  const { compras, prestamos, ventas } = data;
  const sinNada = compras !== null && prestamos !== null && ventas !== null && todosDe(data).length === 0;
  // Sin tarjeta de crédito solo se puede vender: la hoja abre por ahí.
  const nueva = (
    <div className="cuo-nueva">
      <button className="btn-p" type="button" onClick={() => (setAviso(null), setHoja({ tipo: "nueva", que: conTarjetas ? "compra" : "venta" }))}>
        <Plus aria-hidden={true} focusable={false} />
        {tv.anadir}
      </button>
    </div>
  );
  const unaTarjeta = compras?.grupos.length === 1 ? named(compras.grupos[0]!.tarjeta) : null;
  const termina = laQueTerminaAntes(compras);
  const ficha = (
    <Ficha
      e={elegido}
      compradores={compradores}
      deVenta={deVenta}
      deCompra={deCompra}
      dePrestamo={dePrestamo}
      acciones={
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      }
    />
  );

  const alGuardar = (id: string, mensaje: string) => {
    hecho(mensaje);
    nav().ir(url(id), { reemplazar: dir.id !== null });
  };
  // Ya no está en la lista: su detalle se cierra.
  const alQuitar = (mensaje: string) => {
    hecho(mensaje);
    nav().ir(url(), { reemplazar: true });
  };
  const deHoja = { hoy: data.hoy, onCerrar: () => setHoja(null) };
  const selector =
    hoja?.tipo === "nueva" ? (
      <Campos>
        <Segmentos
          etiqueta={tv.queHiciste}
          opciones={[
            { v: "compra", texto: tv.compre },
            { v: "venta", texto: tv.vendi },
            { v: "prestamo", texto: tr.etiqueta },
          ]}
          valor={hoja.que}
          onChange={(que) => setHoja({ tipo: "nueva", que })}
        />
      </Campos>
    ) : null;
  const hojas = !hoja ? null : hoja.tipo === "nueva" ? (
    hoja.que === "compra" ? (
      <HojaFormCuotas c={null} tarjetas={tarjetas} selector={selector} onGuardado={alGuardar} {...deHoja} />
    ) : hoja.que === "venta" ? (
      <HojaFormVenta venta={null} compradores={compradores} selector={selector} onGuardado={alGuardar} {...deHoja} />
    ) : (
      <HojaFormPrestamo p={null} subcategoria={data.subcategoria_prestamos} selector={selector} onGuardado={alGuardar} {...deHoja} />
    )
  ) : hoja.tipo === "editar" && !hoja.c.editable && suTarjeta(hoja.c) ? (
    <HojaSaldoEnCuotas parte={hoja.c} tarjeta={suTarjeta(hoja.c)!} hoy={data.hoy} onCerrar={deHoja.onCerrar} onGuardado={(m) => hecho(m)} />
  ) : hoja.tipo === "editar" ? (
    <HojaFormCuotas c={hoja.c} tarjetas={tarjetas} onGuardado={alGuardar} {...deHoja} />
  ) : hoja.tipo === "quitar" && !hoja.c.editable ? (
    <HojaDevolverSaldo parte={hoja.c} onCerrar={deHoja.onCerrar} onDevuelta={alQuitar} />
  ) : hoja.tipo === "quitar" ? (
    <HojaQuitar c={hoja.c} onCerrar={deHoja.onCerrar} onQuitada={alQuitar} />
  ) : hoja.tipo === "adelantar" ? (
    <HojaAdelantar c={hoja.c} onCerrar={deHoja.onCerrar} onAdelantada={hecho} />
  ) : hoja.tipo === "editar-venta" ? (
    <HojaFormVenta venta={hoja.v} compradores={compradores} onGuardado={alGuardar} {...deHoja} />
  ) : hoja.tipo === "cobrar" ? (
    <HojaCobro v={hoja.v} forma={hoja.forma} onCobrado={hecho} {...deHoja} />
  ) : hoja.tipo === "borrar-venta" ? (
    <HojaBorrarVenta v={hoja.v} onCerrar={deHoja.onCerrar} onBorrada={alQuitar} />
  ) : hoja.tipo === "editar-prestamo" ? (
    <HojaFormPrestamo p={hoja.p} onGuardado={alGuardar} {...deHoja} />
  ) : hoja.tipo === "terminar-prestamo" ? (
    <HojaTerminarPrestamo p={hoja.p} onCerrar={deHoja.onCerrar} onEditar={() => dePrestamo.editar(hoja.p)} onTerminado={(m) => hecho(m)} />
  ) : (
    <HojaBorrarPrestamo p={hoja.p} onCerrar={deHoja.onCerrar} onBorrado={alQuitar} />
  );

  return (
    <>
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      {aviso ? (
        <div className="note-y cuo-aviso" role="status">
          {aviso.texto}
          {aviso.deshacer ? (
            <button className="btn-s btn-xs" type="button" onClick={deshacer}>
              {tPagos.form.deshacer}
            </button>
          ) : null}
        </div>
      ) : null}
      <div className="cuo-par" ref={par}>
        <div className="cuo-col">
          {sinNada ? (
            <section className="cd">
              <Vacio de="cuotas" accion={nueva} />
            </section>
          ) : compras && compras.grupos.length > 0 ? (
            <section className="cd cuo-cab" aria-label={tq.esteMesPagas}>
              <div>
                <span className="cuo-rot">{tq.esteMesPagas}</span>
                {compras.este_mes.map((l) => (
                  <Monto key={l.divisa} importe={l.importe} divisa={l.divisa} tam="grande" className="amt" />
                ))}
                <span className="cuo-rot">{nota(tq.cuantas(compras.cuantas), unaTarjeta)}</span>
              </div>
              {nueva}
            </section>
          ) : (
            nueva
          )}
          {sinNada ? null : compras ? <LoQuePagas compras={compras} {...props} /> : <NoCargo onRetry={reintentar} />}
          {!prestamos && compras ? <NoCargo onRetry={reintentar} /> : null}
          {prestamos && prestamos.length > 0 ? (
            <section className="cd cuo-cd" aria-label={tq.prestamos}>
              <h2>{tq.prestamos}</h2>
              <div className="cuo-filas">
                {prestamos.map((p) => (
                  <FilaPrestamo key={p.id} p={p} abierta={props.abierta === p.id} onOpen={() => props.abrir(p.id)} />
                ))}
              </div>
            </section>
          ) : null}
          {compras && compras.terminadas.length > 0 ? (
            <section className="cd cuo-cd" aria-label={tq.terminadas}>
              <h2>{tq.terminadas}</h2>
              <div className="cuo-filas">
                {compras.terminadas.map((c) => (
                  <FilaCompra key={c.id} c={c} abierta={props.abierta === c.id} onOpen={() => props.abrir(c.id)} />
                ))}
              </div>
            </section>
          ) : null}
        </div>
        {ancho && dir.id !== null ? (
          // Enfocable: al abrir una, el foco viene aquí, y con el teclado se desplaza.
          <aside className="reg-det" aria-label={tituloDe(elegido)} tabIndex={0} ref={costado}>
            {ficha}
          </aside>
        ) : (
          <div className="cuo-col">
            {ventas ? <LoQueTePagan ventas={ventas} hoy={data.hoy} compradores={compradores} {...props} /> : <NoCargo onRetry={reintentar} />}
            {termina ? <Consejo c={termina} /> : null}
          </div>
        )}
      </div>
      <div className="cuo-pies">
        {lineas.length > 0 ? <p className="note-y">{lineas.join(" ")}</p> : null}
        <p className="fade small">{te.notaWeb}</p>
      </div>
      {!ancho && dir.id !== null ? (
        <Hoja className="det-sheet" etiqueta={tituloDe(elegido)} onClose={cerrar}>
          {ficha}
        </Hoja>
      ) : null}
      {hojas}
    </>
  );
}
