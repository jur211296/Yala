/**
 * El detalle de una cuenta, como la hoja que abre su tarjeta en el Panel de la app (`AccountDetailSheet`): el saldo, el estado
 * de cuenta si es una tarjeta de crédito, lo que rinde si es un ahorro y, en un período, el saldo por día, lo que entró y
 * salió, en qué se fue, los gastos más grandes y los últimos registros (lote 6 de la auditoría del 16-dic-2026).
 *
 * Va a la derecha de la lista en una ventana ancha y en una hoja en el resto, también encima del Panel (`Shell.tsx`). La
 * dirección dice cuál es, en qué período y, en una tarjeta con varias divisas, cuál se mira.
 *
 * Todo lo calcula el servidor (`worker/lecturas/cuentas.ts`). Las cifras de antes se quedan mientras llega otro período.
 *
 * En «Solo gastos» (`solo_gastos`, lo dice el servidor) no hay saldos: la cifra y la línea son lo gastado, y no salen el
 * estado de cuenta ni «Así se forma tu saldo». «Nueva cuenta» no pregunta el saldo.
 *
 * Escritura directa, parte 4: «Editar» abre la hoja de la cuenta (`HojaFormCuenta`, también la de «Nueva cuenta» de la
 * lista) y «Archivar» la archiva con un segundo toque; directo en la nube. Tras guardar se vuelve a pedir el detalle y,
 * con `alCambiar`, la lista.
 *
 * Paridad 2: «¿No cuadra con tu banco?» abre el conciliador (`Conciliador.tsx`) en las cuentas no archivadas, bancarias y
 * tarjetas. Lo que registra o corrige vuelve a pedir el detalle y la lista.
 *
 * YAL-847: al editar, «Tu saldo» (`CuentaSaldo.tsx`), el cambio de moneda con su confirmación (`CuentaMoneda.tsx`) y «Eliminar
 * cuenta» (`CuentaEliminar.tsx`), como en la app. Salen solo si la nube los tiene (web9_07): si no, la hoja es la de antes.
 *
 * YAL-869: arriba, la tarjeta con su diseño (`tarjeta/Cara.tsx`), que se cambia en «Diseñar tarjeta»; «Entradas y salidas» y cuánto
 * cambió frente al período anterior; «Filtrar por esta cuenta» deja el Panel solo con ella; y archivar dice qué pasa y pregunta por las
 * líneas de una tarjeta. En la hoja, el número, las reglas de captura, las otras divisas (`tarjeta/OtrasDivisas.tsx`) y las explicaciones
 * del ciclo y del aviso. Las cuentas que Yala crea para tus grupos son solo para ver.
 */
import { useEffect, useId, useRef, useState, type PointerEvent, type ReactNode } from "react";
import { Archive, ArchiveRestore, ChevronRight, FileSearch, Funnel, Palette, Pencil, Trash2, X } from "lucide-react";
import { lang, locale, localeNumeros, texts } from "../i18n";
import { tCuentas as tc } from "../i18n/areas/cuentas";
import { tConciliador } from "../i18n/areas/conciliador";
import { tCuotas } from "../i18n/areas/cuotas";
import { tEstadisticas } from "../i18n/areas/estadisticas";
import { conTexto } from "../i18n/areas/flujo-linea";
import { tPanel } from "../i18n/areas/panel";
import { tTarjetas as tj } from "../i18n/areas/tarjetas";
import { tTendencias } from "../i18n/areas/tendencias";
import type { DetalleDeCuenta, FlujoDeCuenta, GrupoDeCuentas, MiembroDeCuenta, PuntoDeSaldo } from "../../worker/lecturas/cuentas";
import type { Tarjeta } from "../../worker/lecturas/tarjeta";
import { escribirPeriodo, leerPeriodo, type Periodo } from "../../worker/lecturas/periodos";
import { HojaReglas } from "./ajustes/CorreoYAlertas";
import { HojaConciliar } from "./Conciliador";
import { DIVISAS, leerSaldo } from "./alta";
import { HojaEliminarCuenta } from "./CuentaEliminar";
import { ConfirmarMoneda, hayQueConvertir } from "./CuentaMoneda";
import { TuSaldo } from "./CuentaSaldo";
import { AVISOS, datosDeCuenta, textoDelAviso, textoDelCiclo, type Borrador } from "./cuentaBorrador";
import { correccionVacia, esDeuda, leerDeuda, leerLimite, planDeCorreccion, porCorregir, variacion, type Correccion } from "./cuentaLogica";
import { archivarCuentas, cambiarMoneda, contenidoDeCuenta, corregirSaldo, getJson, guardarCuenta, motivoDeEscritura, verCambioDeMoneda, type CambioDeMoneda, type ContenidoDeCuenta, type CuentaEditable, type DatosCuenta, type Movimiento } from "./api";
import { Cambio, Trozos } from "./estadisticas/Distribucion";
import { Barras, type Serie } from "./estadisticas/Grafica";
import { nombres } from "./estadisticas/Tendencias";
import { FilaRegistro } from "./FilaRegistro";
import { Campo, Campos, COLORES_CUENTA, ICONOS_CUENTA, Interruptor, SelectorColor, SelectorIcono, textoDeFallo, Vista } from "./formulario";
import { money, moneyCompleto, named, todayKey } from "./format";
import { useDescartar } from "./Descartar";
import { Hoja } from "./Hoja";
import { Monto, MontoCompleto } from "./Monto";
import { capaDe, escribirDireccion, nav, usePaso, type Direccion } from "./navegacion";
import { guardarEstadoPanel } from "./panel/Tarjetas";
import { limiteAlGuardar, LimiteDelPlan, useLimite } from "./PlanGratis/LimiteDelPlan";
import { LIMITE_CUENTAS } from "./planGratis";
import { prefs, usePreferencias } from "./preferencias";
import { recordar, urlRegistros } from "./Registros";
import { nombrePeriodo, SelectorPeriodo } from "./RegistrosFiltros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { aspectoDe } from "../../worker/lecturas/disenoTarjeta";
import { CaraDeTarjeta, fondoDe } from "./tarjeta/Cara";
import { HojaDisenar } from "./tarjeta/Disenar";
import { OtrasDivisas } from "./tarjeta/OtrasDivisas";
import { OpcionesDeMoneda } from "./tarjeta/SelectorMoneda";
import { sugerirSecundaria } from "./tarjeta/monedas";
import { TrasGuardar, type Guardada } from "./tarjeta/TrasGuardar";
import "./cuentas.css";

const t = texts();

const TIPOS: Record<string, string> = { General: tc.general, Efectivo: tc.efectivo, "Cuenta corriente": tc.corriente, "Cuenta de ahorros": tc.ahorros, "Tarjeta de crédito": tc.tarjeta };
const esTarjeta = (c: { tipo: string | null }) => c.tipo === "Tarjeta de crédito";

// ─── Lo que comparten la lista y el detalle ────────────────────────────────────────────────────────────────────

/** «Tarjeta de crédito · PEN · USD»; de las de tus grupos, «Sistema · PEN». Un tipo que no se conoce no se dice. */
export const subtituloDe = (c: GrupoDeCuentas) => [c.sistema ? tj.lista.sistema : TIPOS[c.tipo ?? ""], c.divisa, ...c.lineas.map((l) => l.divisa)].filter(Boolean).join(" · ");

/** Con el diseño que eligió la persona, el de su tarjeta; si no, su ícono sobre su color. */
export function IconoCuenta({ c, tam = 20 }: { c: Pick<GrupoDeCuentas, "icono" | "color"> & Partial<Pick<GrupoDeCuentas, "tipo" | "sistema" | "diseno">>; tam?: number }) {
  const a = c.diseno && !c.sistema ? aspectoDe({ ...c, tipo: c.tipo ?? null, sistema: false, diseno: c.diseno }) : null;
  const Icono = iconoLucide(a?.icono ?? c.icono, "building.columns.fill");
  return (
    <span className="cta-ic" style={a ? fondoDe(a) : { background: colorSeguro(c.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
      <Icono size={tam} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

/** Lo que se debe en una tarjeta va en positivo con «Por pagar», como en la app; lo demás es su saldo. */
export const debe = (c: { tipo: string | null }, saldo: number) => esTarjeta(c) && esDeuda(saldo);

/** Lo mismo con varias divisas: «Por pagar» solo si lo dicen todas las que tienen saldo. */
export const debeTodo = (c: GrupoDeCuentas) => {
  const conSaldo = [c, ...c.lineas].filter((l) => Math.abs(l.saldo) >= 0.005);
  return conSaldo.length > 0 && conSaldo.every((l) => debe(c, l.saldo));
};

/** Por qué una cuenta no suma, o que una archivada por Yala sí suma. */
export function Marca({ c }: { c: GrupoDeCuentas }) {
  const texto = c.fuera === "excluida" ? tc.excluida : c.archivada ? (c.fuera || prefs().soloGastos ? tc.archivada : `${tc.archivada} · ${tc.sumaIgual}`) : null;
  return texto ? <span className="cta-marca">{texto}</span> : null;
}

/** La dirección de una cuenta. Este mes es lo de siempre y no se escribe. */
export function urlCuenta(id: string | null, q: { periodo?: string; linea?: string } = {}): string {
  return escribirDireccion({ sec: "cuentas", id, q: { periodo: q.periodo === "mes" ? undefined : q.periodo, linea: q.linea } }, "panel");
}

// ─── Días ──────────────────────────────────────────────────────────────────────────────────────────────────────

const conFormato = (o: Intl.DateTimeFormatOptions) => {
  const f = new Intl.DateTimeFormat(locale(), o);
  return (d: string) => f.format(new Date(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10))));
};
const corto = conFormato({ day: "numeric", month: "short" });
const conAnio = conFormato({ day: "numeric", month: "short", year: "numeric" });
const conSemana = conFormato({ weekday: "long", day: "numeric", month: "short" });
const mesAnio = conFormato({ month: "short", year: "numeric" });
/** Sin el año si es el de hoy. */
const fecha = (d: string, hoy: string) => (d.slice(0, 4) === hoy.slice(0, 4) ? corto(d) : conAnio(d));
const porcentaje = (v: number, decimales: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: decimales }).format(v);
const numeroDeDia = (d: string) => Date.parse(d) / 86_400_000;

// ─── El saldo por día ──────────────────────────────────────────────────────────────────────────────────────────

/** Las filas de la tabla: los días en que cambia o, si son muchos, el cierre de cada mes. */
function paraLaTabla(serie: PuntoDeSaldo[]): PuntoDeSaldo[] {
  const cambios = serie.filter((p, i) => i === 0 || i === serie.length - 1 || serie[i - 1]!.saldo !== p.saldo);
  if (cambios.length <= 40) return cambios;
  return serie.filter((p, i) => p.dia.slice(0, 7) !== serie[i + 1]?.dia.slice(0, 7));
}

const [ANCHO, ALTO] = [100, 40];

/** La línea del período: el saldo de cada día o, en «Solo gastos», lo gastado hasta ese día. */
function SaldoPorDia({ serie, divisa, hoy, soloGastos }: { serie: PuntoDeSaldo[]; divisa: string; hoy: string; soloGastos: boolean }) {
  const titulo = soloGastos ? tc.gastoAcumulado : tc.saldoPorDia;
  const [mirado, setMirado] = useState<string | null>(null);
  const [primero, ultimo] = [serie[0]!, serie[serie.length - 1]!];
  const [d0, d1] = [numeroDeDia(primero.dia), numeroDeDia(ultimo.dia)];
  const saldos = serie.map((p) => p.saldo);
  const [min, max] = [Math.min(...saldos), Math.max(...saldos)];
  // Sin cambios, la línea va por el medio.
  const x = (dia: string) => (d1 > d0 ? ((numeroDeDia(dia) - d0) / (d1 - d0)) * ANCHO : ANCHO);
  const y = (v: number) => (max > min ? 2 + ((max - v) / (max - min)) * (ALTO - 4) : ALTO / 2);
  // Un día solo es una raya de lado a lado.
  const linea = `M${[...(d1 > d0 ? [] : [`0,${y(primero.saldo)}`]), ...serie.map((p) => `${x(p.dia)},${y(p.saldo)}`)].join(" L")}`;
  // Entre dos puntos el saldo no cambia hasta el segundo.
  const enElDia = (dia: string) => serie.filter((p) => p.dia <= dia).pop() ?? primero;
  const mover = (e: PointerEvent<HTMLElement>) => {
    const r = e.currentTarget.getBoundingClientRect();
    const n = Math.round(d0 + Math.min(1, Math.max(0, (e.clientX - r.left) / r.width)) * (d1 - d0));
    setMirado(new Date(n * 86_400_000).toISOString().slice(0, 10));
  };
  return (
    <section className="cta-sec">
      <h3>{titulo}</h3>
      <div className="cta-graf" onPointerMove={mover} onPointerDown={mover} onPointerLeave={() => setMirado(null)}>
        <svg viewBox={`0 0 ${ANCHO} ${ALTO}`} preserveAspectRatio="none" aria-hidden="true" focusable="false">
          <path className="cta-area" d={`${linea} L${ANCHO},${ALTO} L0,${ALTO} Z`} />
          {min < 0 && max > 0 ? <line className="cta-cero" x1={0} x2={ANCHO} y1={y(0)} y2={y(0)} /> : null}
          <path className="cta-linea" d={linea} />
        </svg>
        {mirado ? <i className="cta-punto" style={{ left: `${x(mirado)}%`, top: `${(y(enElDia(mirado).saldo) / ALTO) * 100}%` }} aria-hidden="true" /> : null}
      </div>
      <p className="cta-ejes" aria-hidden="true">
        {mirado ? (
          <span>
            {fecha(mirado, hoy)} <b className="amt">{money(enElDia(mirado).saldo, divisa)}</b>
          </span>
        ) : (
          [primero, ...(ultimo === primero ? [] : [ultimo])].map((p) => (
            <span key={p.dia}>
              {fecha(p.dia, hoy)} <b className="amt">{money(p.saldo, divisa)}</b>
            </span>
          ))
        )}
      </p>
      <table className="solo-lectores">
        <caption>{titulo}</caption>
        <thead>
          <tr>
            <th scope="col">{t.app.fecha}</th>
            <th scope="col">{soloGastos ? tEstadisticas.gastado : tc.saldo}</th>
          </tr>
        </thead>
        <tbody>
          {paraLaTabla(serie).map((p) => (
            <tr key={p.dia}>
              <th scope="row">{conAnio(p.dia)}</th>
              <td>{money(p.saldo, divisa)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}

// ─── La tarjeta de crédito ─────────────────────────────────────────────────────────────────────────────────────

function Parte({ titulo, tono, lineas }: { titulo: string; tono: string; lineas: { divisa: string; importe: number }[] }) {
  return (
    <div className={`cta-parte ${tono}`}>
      <span>{titulo}</span>
      {lineas.map((l) => (
        <Monto key={l.divisa} importe={l.importe} divisa={l.divisa} className="amt" />
      ))}
    </div>
  );
}

function EstadoDeCuenta({ t: tarjeta, hoy, onReintentar, onFechas }: { t: Tarjeta; hoy: string; onReintentar: () => void; /** «Añadir fechas»: abre la hoja de la cuenta. */ onFechas: () => void }) {
  if (tarjeta.tipo === "fallo") return <NoCargo onRetry={onReintentar} />;
  const { uso } = tarjeta;
  const linea = uso ? (
    <p className="cta-uso">
      <span className="amt-s">{tc.uso(porcentaje(uso.usado / uso.limite, 0), money(uso.disponible, uso.divisa), money(uso.limite, uso.divisa))}</span>
      {uso.convertidas.length > 0 ? <small>{tc.conversion(new Intl.ListFormat(locale(), { type: "conjunction" }).format(uso.convertidas))}</small> : null}
    </p>
  ) : null;
  if (tarjeta.tipo === "sin_fechas") {
    return (
      <section className="cta-caja">
        <h3>{tc.sinFechasTitulo}</h3>
        <p className="fade">{tc.sinFechas}</p>
        <button className="btn-s cta-fechas" type="button" onClick={onFechas}>
          {tj.detalle.anadirFechas}
        </button>
        {linea}
      </section>
    );
  }
  const { ciclo, lineas, pago, cuotas } = tarjeta;
  const de = (k: "facturado" | "proximo_corte" | "en_cuotas") => lineas.map((l) => ({ divisa: l.divisa, importe: l[k] }));
  const hayCuotas = cuotas.length > 0 || lineas.some((l) => l.en_cuotas > 0);
  // Entre divisas no se suma: con más de una no hay barra.
  const una = lineas.length === 1 && lineas[0]!.deuda > 0 ? lineas[0]! : null;
  return (
    <>
      <section className="cta-caja">
        <h3>{tc.estadoDeCuenta(fecha(ciclo.corte, hoy))}</h3>
        <div className="cta-partes">
          <Parte titulo={tc.pagasEnElCorte} tono="a" lineas={de("facturado")} />
          <Parte titulo={tc.proximoCorte} tono="b" lineas={de("proximo_corte")} />
          {hayCuotas ? <Parte titulo={tc.enCuotas} tono="c" lineas={de("en_cuotas")} /> : null}
        </div>
        {una ? (
          <div className="cta-barra" aria-hidden="true">
            <i className="a" style={{ flexGrow: una.facturado }} />
            <i className="b" style={{ flexGrow: una.proximo_corte }} />
            <i className="c" style={{ flexGrow: una.en_cuotas }} />
          </div>
        ) : null}
        <p className={`cta-pago${pago === "vencido" ? " tarde" : ""}`}>
          <b>{pago === "nada" ? tc.nadaPendiente : pago === "vencido" ? tc.vencio(fecha(ciclo.pago, hoy)) : tc.pagaAntes(conSemana(ciclo.pago))}</b>
          <span>{tc.proximoCorteEl(fecha(ciclo.siguiente, hoy))}</span>
        </p>
        {linea}
      </section>
      {cuotas.length > 0 ? (
        <section className="cta-sec">
          <h3>{tCuotas.cuantas(cuotas.length)}</h3>
          {tarjeta.cuotas_corte.some((x) => x.importe > 0) ? (
            <p className="cta-corte">
              <span>{tCuotas.esteCorteBajan}</span>
              <b className="amt-s">{tarjeta.cuotas_corte.filter((x) => x.importe > 0).map((x) => moneyCompleto(x.importe, x.divisa)).join(" + ")}</b>
            </p>
          ) : null}
          <div className="filas">
            {cuotas.map((c) => {
              const url = escribirDireccion({ sec: "cuotas", id: c.id }, "panel");
              const e = c.estado;
              return (
                <a className="fila fila-btn" key={c.id} href={url} onClick={alNavegar(url)}>
                  <span className="fila-t">
                    <b>{c.titulo ?? tCuotas.compra}</b>
                    <span className="amt-s">{e.tipo === "en_curso" ? tCuotas.cuotaDeMonto(e.numero, c.cuotas, moneyCompleto(e.cuota, c.divisa)) : tCuotas.empieza(mesAnio(c.calendario[0]!.fecha))}</span>
                    <span>{tCuotas.termina(mesAnio(c.termina))}</span>
                  </span>
                  <span className="fila-a">
                    <MontoCompleto importe={e.tipo === "en_curso" ? e.quedan : c.total} divisa={c.divisa} className="amt" />
                  </span>
                </a>
              );
            })}
          </div>
        </section>
      ) : null}
    </>
  );
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

/** Un enlace de verdad, que con el clic normal navega dentro de la página. */
export const alNavegar = (url: string, abrir: () => void = () => nav().ir(url)) => (e: React.MouseEvent) => {
  if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
  e.preventDefault();
  abrir();
};

/** Lo que había + lo que entró − lo que salió = lo que hay. */
function AsiSeForma({ m, d }: { m: MiembroDeCuenta; d: DetalleDeCuenta }) {
  const { hoy } = d.calendario;
  const inicio = m.serie[0]?.dia ?? d.limites.desde;
  const alFinal = d.limites.hasta >= hoy ? tc.saldoHoy : tc.saldoAl(fecha(d.limites.hasta, hoy));
  return (
    <section className="cta-sec">
      <h3>{tc.asiSeForma}</h3>
      <dl className="cta-suma">
        {(
          [
            ["", tc.saldoAl(fecha(inicio, hoy)), m.empezo, ""],
            ["+", tc.entro, m.entro, "in"],
            ["−", tc.salio, m.salio, ""],
            ["=", alFinal, m.termino, "fin"],
          ] as const
        ).map(([signo, rotulo, importe, clase]) => (
          <div key={rotulo + signo} className={clase === "fin" ? "fin" : undefined}>
            <dt>
              <i>{signo}</i>
              {rotulo}
            </dt>
            <dd>
              <Monto importe={importe} divisa={m.divisa} className={`amt${clase === "in" ? " in" : ""}`} />
            </dd>
          </div>
        ))}
      </dl>
    </section>
  );
}

/**
 * «Entradas y salidas» de la cuenta, por día o por mes, con su neto y cuánto cambió frente al período anterior hasta hoy. En «Solo
 * gastos», «Gasto por día» y solo lo que salió.
 */
function EntradasYSalidas({ f, m, d }: { f: FlujoDeCuenta; m: MiembroDeCuenta; d: DetalleDeCuenta }) {
  const { variaciones } = usePreferencias();
  const { hoy } = d.calendario;
  const solo = d.solo_gastos;
  const titulo = !solo ? tTendencias.entradasYSalidas : f.agrupacion === "dia" ? tj.detalle.gastoPorDia : tj.detalle.gastoPorMes;
  const conAnio = f.tramos[0]!.desde.slice(0, 4) !== f.tramos[f.tramos.length - 1]!.hasta.slice(0, 4);
  const n = f.tramos.map((x) => nombres(x, f.agrupacion, conAnio));
  const series: Serie[] = [
    ...(solo ? [] : [{ nombre: t.est.entradas, valores: f.tramos.map((x) => x.ingresos), clase: "in" }]),
    { nombre: t.est.salidas, valores: f.tramos.map((x) => x.gastos), clase: "out" },
  ];
  const enCurso = f.tramos.findIndex((x) => x.desde <= hoy && hoy <= x.hasta);
  return (
    <section className="cta-sec">
      <h3 className="cta-h">
        {titulo}
        <span>
          <Monto importe={solo ? m.gastado : f.neto} divisa={m.divisa} signo={!solo} className="amt" />{" "}
          {variaciones && m.antes ? <Cambio valor={solo ? variacion(m.gastado, m.antes.gastado) : variacion(f.neto, m.antes.neto)} subir={solo ? "peor" : "mejor"} /> : null}
        </span>
      </h3>
      <Barras titulo={titulo} columna={tTendencias.periodo} etiquetas={n.map((x) => x.largo)} ejes={n.map((x) => x.corto)} series={series} formato={(v) => money(v, m.divisa)} alto={180} fuerte={enCurso >= 0 ? enCurso : null} limpia />
      {solo ? null : (
        <div className="est-ley">
          {series.map((x) => (
            <span key={x.clase}>
              <i className={x.clase} aria-hidden={true} /> {x.nombre}
            </span>
          ))}
        </div>
      )}
    </section>
  );
}

function EnElPeriodo({ m, d, onRegistro }: { m: MiembroDeCuenta; d: DetalleDeCuenta; onRegistro: (x: Movimiento) => void }) {
  const { hoy } = d.calendario;
  const { variaciones } = usePreferencias();
  const filas = (lista: Movimiento[]) => (
    <div className="filas">
      {lista.map((x) => (
        <FilaRegistro key={x.id} m={x} onOpen={onRegistro} />
      ))}
    </div>
  );
  return (
    <>
      {m.serie.length > 0 ? <SaldoPorDia serie={m.serie} divisa={m.divisa} hoy={hoy} soloGastos={d.solo_gastos} /> : null}
      {d.solo_gastos ? null : <AsiSeForma m={m} d={d} />}
      {m.flujo ? <EntradasYSalidas f={m.flujo} m={m} d={d} /> : null}
      {m.categorias.length > 0 ? (
        <section className="cta-sec">
          <h3 className="cta-h">
            {tc.enQueSeFue}
            <span>
              {tEstadisticas.gastado} <Monto importe={m.gastado} divisa={m.divisa} className="amt" />{" "}
              {variaciones && m.antes ? <Cambio valor={variacion(m.gastado, m.antes.gastado)} subir="peor" /> : null}
            </span>
          </h3>
          <Trozos lista={m.categorias} divisa={m.divisa} subir="peor" />
        </section>
      ) : null}
      {m.mayores.length > 0 ? (
        <section className="cta-sec">
          <h3>{tc.mayores}</h3>
          {filas(m.mayores)}
        </section>
      ) : null}
      <section className="cta-sec">
        <h3>{t.app.ultimos}</h3>
        {m.ultimos.length > 0 ? filas(m.ultimos) : <p className="empty">{tc.sinRegistros}</p>}
      </section>
    </>
  );
}

/** El saldo de la cuenta; en una tarjeta con varias divisas, el de cada una y el total en la principal. */
function Saldo({ c, principal }: { c: GrupoDeCuentas; principal: string }) {
  const partes = [c, ...c.lineas];
  // La divisa que no diga lo mismo que las demás lleva su rótulo.
  const rotulo = (saldo: number) => (debe(c, saldo) ? tc.porPagar : tc.saldo);
  const comun = debeTodo(c) ? tc.porPagar : tc.saldo;
  return (
    <div className="cta-saldo">
      <span className="cap">{comun}</span>
      {partes.map((p) => (
        <span key={p.id} className={c.lineas.length > 0 ? "cta-linea-s" : undefined}>
          <Monto importe={debe(c, p.saldo) ? -p.saldo : p.saldo} divisa={p.divisa} className="amt det-amt" />
          {p.saldo !== 0 && rotulo(p.saldo) !== comun ? <small>{rotulo(p.saldo)}</small> : null}
        </span>
      ))}
      {c.total !== null ? (
        <small>
          {tc.total} <span className="amt-s">≈ {money(comun === tc.porPagar ? -c.total : c.total, principal)}</span>
        </small>
      ) : null}
    </div>
  );
}

/** «Gastado · Este mes», en lugar del saldo, en «Solo gastos»; con varias divisas, lo de cada una y el total en la principal. */
function Gastado({ c, d }: { c: GrupoDeCuentas; d: DetalleDeCuenta }) {
  const periodo = leerPeriodo(d.periodo);
  return (
    <div className="cta-saldo">
      <span className="cap">{periodo ? tPanel.gastadoEn(nombrePeriodo(periodo, d.calendario)) : tEstadisticas.gastado}</span>
      {[c, ...c.lineas].map((p) => (
        <span key={p.id} className={c.lineas.length > 0 ? "cta-linea-s" : undefined}>
          <Monto importe={p.gastado ?? 0} divisa={p.divisa} className="amt det-amt" />
        </span>
      ))}
      {c.total_gastado != null ? (
        <small>
          {tc.total} <span className="amt-s">≈ {money(c.total_gastado, d.divisa)}</span>
        </small>
      ) : null}
    </div>
  );
}

/** El detalle de la cuenta `dir.id`. `acciones`: la ✕ de la hoja. `alCambiar`: se guardó algo de la cuenta (la lista se vuelve a pedir). */
export function CuentaDetalle({ dir, id, refresco, acciones, alCambiar, alEliminar }: { dir: Direccion; id: string; refresco: number; acciones?: ReactNode; alCambiar?: () => void; alEliminar?: () => void }) {
  const periodo = leerPeriodo(dir.q.periodo) ?? ({ tipo: "mes" } as Periodo);
  const enDireccion = escribirPeriodo(periodo);
  const [d, setD] = useState<DetalleDeCuenta | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const reintentar = () => setIntento((n) => n + 1);
  const [editando, setEditando] = useState(false);
  const [disenando, setDisenando] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);
  const hojaConciliar = capaDe(usePaso(), "conciliar");
  const trasGuardar = (mensaje: string) => {
    setEditando(false);
    setDisenando(false);
    setAviso(mensaje);
    reintentar();
    alCambiar?.();
  };
  /** La cuenta ya no está: la lista se vuelve a pedir y el detalle se cierra. */
  const trasEliminar = () => {
    setEditando(false);
    alCambiar?.();
    if (alEliminar) alEliminar();
    else nav().ir(urlCuenta(null), { reemplazar: true });
  };
  useEffect(() => {
    setError(false);
    return pedir(getJson<DetalleDeCuenta>(`/api/cuentas/detalle?${new URLSearchParams({ id, periodo: enDireccion })}`), setD, () => setError(true));
  }, [id, enDireccion, intento, refresco, pedir]);

  /** Otro período u otra divisa: el mismo paso, sin soltar lo que hay debajo. */
  const cambiar = (q: { periodo?: string; linea?: string }) => {
    const { debajo, texto } = nav().paso();
    nav().ir(urlCuenta(id, { periodo: enDireccion, linea: dir.q.linea, ...q }), { reemplazar: true, debajo, texto });
  };

  const cabecera = (titulo: string) => (
    <div className="det-h">
      <h2>{titulo}</h2>
      {acciones}
    </div>
  );
  if (!d || (d.cuenta && ![d.cuenta, ...d.cuenta.lineas].some((m) => m.id === id))) {
    return (
      <>
        {cabecera(tc.cuentas)}
        {error ? (
          <NoCargo onRetry={reintentar} />
        ) : (
          <div aria-busy="true">
            <div className="skel" style={{ width: "40%" }} />
            <div className="skel" style={{ width: "60%", height: 30 }} />
            <div className="skel" />
          </div>
        )}
      </>
    );
  }
  const c = d.cuenta;
  if (!c) {
    return (
      <>
        {cabecera(tc.cuentas)}
        <p className="empty" role="status">
          {tc.noEsta}
        </p>
      </>
    );
  }
  // La divisa elegida; con el enlace a una línea, la suya.
  const m = d.miembros.find((x) => x.id === (dir.q.linea ?? id)) ?? d.miembros[0]!;
  // Registros no enseña los de una cuenta excluida: se abre el registro sin ese filtro.
  const filtro = c.fuera === "excluida" ? {} : { periodo: enDireccion, cuenta: c.id };
  const aRegistros = urlRegistros(filtro);
  return (
    <>
      {cabecera(named(c.nombre))}
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      <CaraDeTarjeta c={c} nombre={named(c.nombre)} pie={subtituloDe(c)} />
      <div className="cta-top">
        {d.solo_gastos ? <Gastado c={c} d={d} /> : <Saldo c={c} principal={d.divisa} />}
        <Marca c={c} />
      </div>
      {c.sistema ? (
        <p className="note-y">{f.deSistema}</p>
      ) : (
        <AccionesDeCuenta
          key={c.id}
          c={c}
          onEditar={() => setEditando(true)}
          onDisenar={() => setDisenando(true)}
          onFiltrar={() => {
            nav().ir("/", { texto: guardarEstadoPanel({ periodo, filtros: { cuenta: c.id } }) });
            window.scrollTo(0, 0);
          }}
          onCambio={trasGuardar}
        />
      )}
      {disenando ? <HojaDisenar c={c} pie={subtituloDe(c)} onCerrar={() => setDisenando(false)} onGuardado={() => trasGuardar(f.guardada)} /> : null}
      {aviso ? (
        <p className="cta-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      {editando ? <HojaFormCuenta id={c.id} divisa={c.divisa} onCerrar={() => setEditando(false)} onGuardado={(_, m) => trasGuardar(m)} onEliminada={trasEliminar} /> : null}
      {!c.archivada && !c.sistema ? (
        <button className="cta-caja con-entrada" type="button" onClick={() => nav().abrir({ tipo: "conciliar" })}>
          <FileSearch aria-hidden={true} focusable={false} />
          <span>
            <b>{tConciliador.entrada}</b>
            <small>{tConciliador.entradaSub}</small>
          </span>
          <ChevronRight aria-hidden={true} focusable={false} />
        </button>
      ) : null}
      {hojaConciliar ? (
        <HojaConciliar
          cuenta={c.id}
          onClose={() => nav().cerrar()}
          onHecho={() => {
            nav().cerrarSuya(hojaConciliar);
            // Lo registrado ya está en la nube: el detalle, sus saldos y la lista se vuelven a pedir.
            reintentar();
            alCambiar?.();
          }}
        />
      ) : null}
      {d.tarjeta ? <EstadoDeCuenta t={d.tarjeta} hoy={d.calendario.hoy} onReintentar={reintentar} onFechas={() => setEditando(true)} /> : null}
      {d.ahorro ? (
        <p className="cta-caja cta-ahorro">
          {d.ahorro.trea !== null ? <b>{tc.trea(porcentaje(d.ahorro.trea, 2))}</b> : null}
          {d.ahorro.vence ? (
            <span>
              {tc.plazo} · {tc.vence}: {conAnio(d.ahorro.vence)}
            </span>
          ) : null}
        </p>
      ) : null}
      {d.miembros.length > 1 ? (
        <div className="seg cta-seg" role="group" aria-label={tc.divisaDeLaTarjeta}>
          {d.miembros.map((x) => (
            <button key={x.id} type="button" aria-pressed={x === m} onClick={() => cambiar({ linea: x.id === c.id ? (id === c.id ? undefined : c.id) : x.id })}>
              {x.divisa}
            </button>
          ))}
        </div>
      ) : null}
      <SelectorPeriodo periodo={periodo} cal={d.calendario} onChange={(p) => cambiar({ periodo: escribirPeriodo(p) })} />
      <div className="cta-periodo" aria-busy={d.periodo !== enDireccion && !error}>
        <EnElPeriodo
          key={m.id}
          m={m}
          d={d}
          onRegistro={(x) => {
            recordar(x);
            nav().ir(urlRegistros(filtro, x.id));
          }}
        />
      </div>
      {c.fuera !== "excluida" && m.ultimos.length > 0 ? (
        <a className="btn-s cta-ver" href={aRegistros} onClick={alNavegar(aRegistros)}>
          {tc.verRegistros}
        </a>
      ) : null}
      {d.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      <p className="fade small">{tc.nota}</p>
    </>
  );
}

/** El detalle en una hoja: en una ventana estrecha y encima del Panel. */
export function HojaCuenta({ dir, refresco, alCambiar }: { dir: Direccion & { id: string }; refresco: number; alCambiar?: () => void }) {
  const cerrar = () => nav().cerrar(urlCuenta(null));
  return (
    <Hoja className="det-sheet cta-hoja" etiqueta={tc.cuentas} onClose={cerrar}>
      <CuentaDetalle
        dir={dir}
        id={dir.id}
        refresco={refresco}
        alCambiar={alCambiar}
        alEliminar={cerrar}
        acciones={
          <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        }
      />
    </Hoja>
  );
}

// ─── Crear y editar una cuenta (escritura directa, parte 4) ────────────────────────────────────────────────────

const TIPOS_DE_CUENTA = ["General", "Efectivo", "Cuenta corriente", "Cuenta de ahorros", "Tarjeta de crédito"] as const;
const DIAS = Array.from({ length: 28 }, (_, i) => i + 1);
const f = tc.form;

function borradorDe(c: CuentaEditable | null, divisa: string): Borrador {
  if (!c) return { nombre: "", tipo: "General", divisa, color: COLOR_POR_DEFECTO, icono: "building.columns.fill", excluida: false, corte: null, pago: 1, aviso: false, diasAntes: 0, limite: "", numero: "", saldo: "" };
  const dias = (AVISOS as readonly number[]).includes(c.tarjeta.dias_antes) ? (c.tarjeta.dias_antes as (typeof AVISOS)[number]) : 0;
  return {
    nombre: c.nombre,
    tipo: c.tipo,
    divisa: c.divisa,
    color: colorSeguro(c.color, COLOR_POR_DEFECTO).toUpperCase(),
    icono: c.icono || "building.columns.fill",
    excluida: c.excluida,
    corte: c.tarjeta.corte,
    pago: c.tarjeta.pago ?? 1,
    aviso: c.tarjeta.aviso,
    diasAntes: dias,
    limite: c.tarjeta.limite === null ? "" : String(c.tarjeta.limite),
    numero: c.numero ?? "",
    saldo: "",
  };
}

/** Por qué no se puede cambiar la moneda, o `null` si se puede. */
function monedaFija(m: ContenidoDeCuenta["moneda"]): string | null {
  const y = tc.moneda;
  if (m.linea) return y.linea;
  if (m.bloqueos.length === 0) return null;
  const nombres = { transfer: y.transferencias, group: y.gastosDeGrupo, settlement: y.pagosDeGrupo };
  return y.bloqueada(new Intl.ListFormat(locale(), { type: "conjunction" }).format(m.bloqueos.map((b) => nombres[b])));
}

/**
 * La hoja para crear (`id` null) o editar una cuenta. Al editar, primero lee lo editable (`/api/cuentas/editable`). Los días
 * y el límite de una tarjeta solo aparecen si el tipo es tarjeta de crédito y no es una línea en otra moneda.
 */
export function HojaFormCuenta({ id, divisa, inicial, onCerrar, onGuardado, onEliminada }: { id: string | null; divisa: string; /** Al crear, lo que llega escrito. */ inicial?: Partial<Borrador>; onCerrar: () => void; onGuardado: (id: string, mensaje: string) => void; onEliminada?: () => void }) {
  const [leida, setLeida] = useState<CuentaEditable | null | "error" | "cargando">(id ? "cargando" : null);
  const [b, setB] = useState<Borrador>(() => ({ ...borradorDe(null, divisa), ...inicial }));
  const [antes, setAntes] = useState<Borrador | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const { soloGastos, divisa: principal, divisasSecundarias } = usePreferencias();
  const nombreRef = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  /** Al crear: con el plan gratis lleno, el candado ocupa el sitio del formulario. */
  const alCrear = useLimite("cuentas", id === null);
  const [frenada, setFrenada] = useState(false);
  const limite = frenada ? LIMITE_CUENTAS : alCrear;
  // Lo que hay dentro. `null`: aún no llegó, o la nube no lo tiene todavía (web9_07); entonces no sale nada de esto.
  const [dentro, setDentro] = useState<ContenidoDeCuenta | null>(null);
  const [sinLeer, setSinLeer] = useState(false);
  const [vez, setVez] = useState(0);
  const [miembro, setMiembro] = useState<string | null>(null);
  const [correcciones, setCorrecciones] = useState<Record<string, Correccion>>({});
  const [cambio, setCambio] = useState<CambioDeMoneda | null>(null);
  /** Algo ya se guardó aunque lo demás fallara. */
  const [yaEntro, setYaEntro] = useState(false);
  const [eliminando, setEliminando] = useState<{ id: string; linea: string | null } | null>(null);
  const [conReglas, setConReglas] = useState(false);
  /** Lo de una línea que se guardó con la hoja abierta. */
  const [avisoDivisas, setAvisoDivisas] = useState<string | null>(null);
  /** Ya guardada: lo que la app ofrece después, una cosa detrás de otra. */
  const [tras, setTras] = useState<{ g: Guardada; mensaje: string } | null>(null);

  useEffect(() => {
    if (!id) return;
    let vivo = true;
    getJson<{ cuenta: CuentaEditable | null }>(`/api/cuentas/editable?${new URLSearchParams({ id })}`).then(
      (r) => {
        if (!vivo) return;
        if (!r.cuenta) return setLeida("error");
        const x = borradorDe(r.cuenta, divisa);
        setLeida(r.cuenta);
        setB(x);
        setAntes(x);
      },
      () => vivo && setLeida("error"),
    );
    return () => {
      vivo = false;
    };
  }, [id, divisa]);

  useEffect(() => {
    if (!id) return;
    let vivo = true;
    contenidoDeCuenta(id).then(
      (r) => {
        if (!vivo) return;
        setDentro(r);
        setSinLeer(false);
        // Lo escrito se conserva si se vuelve a leer: solo cambia lo que dice Yala.
        setCorrecciones((c) => Object.fromEntries(r.miembros.map((m) => [m.id, c[m.id] ?? correccionVacia(m, r.hoy)])));
      },
      (err) => {
        if (!vivo) return;
        setDentro(null);
        setSinLeer(motivoDeEscritura(err) === "otro");
      },
    );
    return () => {
      vivo = false;
    };
  }, [id, vez]);

  /** Se añadió, vinculó o separó una divisa: se vuelve a leer la cuenta sin tocar lo escrito. */
  const releer = (mensaje?: string) => {
    setYaEntro(true);
    setAvisoDivisas(mensaje ?? f.guardada);
    setVez((n) => n + 1);
    getJson<{ cuenta: CuentaEditable | null }>(`/api/cuentas/editable?${new URLSearchParams({ id: id! })}`).then(
      (r) => r.cuenta && setLeida(r.cuenta),
      () => setSinLeer(true),
    );
  };

  const cuenta = leida && typeof leida === "object" ? leida : null;
  const esLinea = cuenta?.es_linea === true;
  const bloqueada = cuenta?.de_sistema === true;
  const poner = <K extends keyof Borrador>(k: K, v: Borrador[K]) => setB((x) => ({ ...x, [k]: v }));

  const errorDeFormulario = (err: unknown) =>
    textoDeFallo(err, { nombre: f.errores.nombre, nombre_repetido: f.errores.nombre_repetido, divisa: f.errores.divisa, limite: f.errores.limite, corte: f.errores.dia, pago: f.errores.dia, tasas: tc.moneda.faltanTasas });
  const cambiaMoneda = antes !== null && b.divisa !== antes.divisa;
  // Con «Solo gastos» no hay saldo que corregir.
  const conSaldo = dentro !== null && !soloGastos && !bloqueada;

  /**
   * Guarda en orden: los datos, la moneda (ya confirmada) y el saldo. Los datos primero: un nombre repetido se dice antes de una
   * conversión que no se deshace. Lo que ya entró no se repite en otro intento, y al cerrar se vuelve a pedir la cuenta.
   */
  const guardar = async (datos: DatosCuenta, confirmado: CambioDeMoneda | null) => {
    setOcupado(true);
    setError(null);
    try {
      let guardada = { id: id ?? "", creada: false } as Awaited<ReturnType<typeof guardarCuenta>>;
      if (!id || Object.keys(datos).length > 0) {
        guardada = await guardarCuenta(id, datos);
        if (id) {
          setAntes({ ...b, divisa: antes!.divisa });
          setYaEntro(true);
        }
      }
      const suyas = conSaldo ? porCorregir(dentro.miembros, correcciones, confirmado ? id : null) : [];
      if (id && confirmado) {
        await cambiarMoneda(id, confirmado.a, confirmado.huella);
        setAntes({ ...b, divisa: confirmado.a });
        setCambio(null);
        setYaEntro(true);
        // Lo escrito para esta cuenta estaba en la moneda de antes: no puede quedarse en el campo.
        if (!dentro?.miembros.find((m) => m.id === id)?.vacia) setCorrecciones((x) => (x[id] ? { ...x, [id]: { ...x[id], texto: "" } } : x));
        setVez((n) => n + 1);
      }
      try {
        for (const { m, c, plan } of suyas) {
          const nota = `${tc.corregir.notaDelAjuste} - ${conAnio(c.fecha)}`;
          await corregirSaldo({ id: m.id, modo: c.modo, objetivo: plan.objetivo, vi: m.saldo, idioma: lang(), ...(c.modo === "ajuste" ? { fecha: c.fecha, nota } : {}) });
          setYaEntro(true);
          setCorrecciones((x) => ({ ...x, [m.id]: { ...c, texto: "" } }));
        }
      } catch (err) {
        setVez((n) => n + 1);
        const motivo = motivoDeEscritura(err) === "conflicto" ? tc.eliminar.cambio : textoDeFallo(err, { saldo: f.saldoMalo });
        return setError(Object.keys(datos).length > 0 || confirmado ? `${tc.corregir.noSeCorrigio} ${motivo}` : motivo);
      }
      const secundaria = guardada.creada || confirmado ? sugerirSecundaria(b.divisa, principal, divisasSecundarias) : null;
      const linea = guardada.creada === true && b.tipo === "Tarjeta de crédito";
      const mensaje = guardada.creada ? (guardada.saldo === "no_guardado" ? f.creadaSinSaldo : f.creada) : confirmado && Object.keys(datos).length === 0 && suyas.length === 0 ? tc.moneda.hecha : f.guardada;
      if (linea || secundaria) setTras({ g: { id: guardada.id, nombre: b.nombre.trim(), divisa: b.divisa, linea, secundaria }, mensaje });
      else onGuardado(guardada.id, mensaje);
    } catch (err) {
      if (confirmado) {
        // Se vuelve al formulario; si algo cambió desde la vista previa, se pregunta otra vez con lo de ahora.
        setCambio(null);
        setVez((n) => n + 1);
        if (motivoDeEscritura(err) === "conflicto") return setError(tc.eliminar.cambio);
      }
      if (limiteAlGuardar(err)) return setFrenada(true);
      setError(errorDeFormulario(err));
    } finally {
      setOcupado(false);
    }
  };

  const enviar = async () => {
    if (ocupado || bloqueada || leida === "cargando" || leida === "error") return;
    if (!b.nombre.trim()) {
      setError(f.errores.nombre);
      nombreRef.current?.focus();
      return;
    }
    const datos = datosDeCuenta(b, antes, esLinea);
    if (datos === "limite") return setError(f.errores.limite);
    if (datos === "saldo" || datos === "monto") return setError(f.saldoMalo);
    if (conSaldo) {
      const mal = dentro.miembros.find((m) => correcciones[m.id] && planDeCorreccion(m, correcciones[m.id]!) === "malo");
      if (mal) {
        setMiembro(mal.id);
        return setError(f.saldoMalo);
      }
    }
    if (!id || !cambiaMoneda) return guardar(datos, null);
    if (cambio) return cambio.faltan > 0 ? undefined : guardar(datos, cambio);
    setOcupado(true);
    setError(null);
    let visto: CambioDeMoneda;
    try {
      visto = await verCambioDeMoneda(id, b.divisa);
    } catch (err) {
      setError(motivoDeEscritura(err) === "no_permitido" ? tc.moneda.bloqueadaTitulo : errorDeFormulario(err));
      return;
    } finally {
      setOcupado(false);
    }
    // Sin nada dentro, la moneda se cambia sin preguntar, como en la app.
    if (hayQueConvertir(visto)) setCambio(visto);
    else await guardar(datos, visto);
  };

  const titulo = id ? f.tituloEditar : f.tituloNueva;
  const tarjeta = b.tipo === "Tarjeta de crédito" && !esLinea;
  const deTarjeta = b.tipo === "Tarjeta de crédito";
  const mirado = dentro?.miembros.find((m) => m.id === miembro) ?? dentro?.miembros[0];
  const fija = dentro ? monedaFija(dentro.moneda) : null;
  // Cambia de moneda con registros dentro: su saldo se corrige después, ya convertido. Vacía, se corrige en la nueva.
  const conOtraMoneda = cambiaMoneda && mirado?.id === id;
  // Lo escrito que aún no se guardó: antes de cerrar se pregunta, como en la app (CTA-45).
  const [alAbrir] = useState(b);
  const hayCambios = !bloqueada && (JSON.stringify(b) !== JSON.stringify(antes ?? alAbrir) || Object.values(correcciones).some((c) => c.texto.trim() !== ""));
  const { intentar: cerrar, pregunta } = useDescartar(hayCambios, () => (yaEntro && id ? onGuardado(id, f.guardada) : onCerrar()));
  if (tras) return <TrasGuardar g={tras.g} onListo={() => onGuardado(tras.g.id, tras.mensaje)} />;
  if (eliminando) {
    return (
      <HojaEliminarCuenta
        id={eliminando.id}
        linea={eliminando.linea}
        onCerrar={() => setEliminando(null)}
        onEliminada={() => (eliminando.linea ? onGuardado(id!, tc.eliminar.hecha) : (onEliminada ?? onCerrar)())}
      />
    );
  }
  return (
    <>
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={cerrar} onSubmit={() => void enviar()} inicial={nombreRef}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{titulo}</h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {typeof limite === "number" ? (
        <LimiteDelPlan que="cuentas" hay={limite} onCerrar={cerrar} />
      ) : leida === "cargando" || limite === "mirando" ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "60%" }} />
        </div>
      ) : leida === "error" ? (
        <p className="empty" role="status">
          {tc.noEsta}
        </p>
      ) : cambio ? (
        <div className="fm-form">
          <ConfirmarMoneda c={cambio} />
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" disabled={ocupado} onClick={() => setCambio(null)}>
              {tc.eliminar.atras}
            </button>
            {cambio.faltan > 0 ? null : (
              <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
                {ocupado ? tc.moneda.convirtiendo : tc.moneda.convertir}
              </button>
            )}
          </div>
        </div>
      ) : (
        <div className="fm-form">
          <div className="fm-cab">
            <Vista icono={b.icono} color={b.color} />
            <b>{b.nombre.trim() || f.nombreEj}</b>
          </div>
          {bloqueada ? <p className="note-y">{f.deSistema}</p> : null}
          <Campos>
            <Campo etiqueta={f.nombre} htmlFor={`${uid}-n`}>
              <input id={`${uid}-n`} ref={nombreRef} value={b.nombre} maxLength={120} placeholder={f.nombreEj} autoComplete="off" disabled={bloqueada} onChange={(e) => poner("nombre", e.target.value)} />
            </Campo>
            <Campo etiqueta={f.tipo} htmlFor={`${uid}-tipo`}>
              <select id={`${uid}-tipo`} value={b.tipo} disabled={bloqueada || esLinea} onChange={(e) => poner("tipo", e.target.value)}>
                {(TIPOS_DE_CUENTA as readonly string[]).includes(b.tipo) ? null : <option value={b.tipo}>{b.tipo}</option>}
                {TIPOS_DE_CUENTA.map((x) => (
                  <option key={x} value={x}>
                    {TIPOS[x]}
                  </option>
                ))}
              </select>
            </Campo>
            <Campo etiqueta={f.moneda} htmlFor={`${uid}-m`}>
              <select id={`${uid}-m`} value={b.divisa} disabled={!!id && (!dentro || bloqueada || fija !== null)} onChange={(e) => poner("divisa", e.target.value)}>
                {DIVISAS.includes(b.divisa) ? null : <option value={b.divisa}>{b.divisa}</option>}
                <OpcionesDeMoneda elegida={DIVISAS.includes(b.divisa) ? b.divisa : undefined} principal={divisa} apagadas={dentro?.moneda.ocupadas} />
              </select>
            </Campo>
          </Campos>
          {id && !dentro ? null : <p className="fm-nota">{fija ?? f.monedaNota}</p>}
          <Campos>
            <Campo etiqueta={tj.form.numero} htmlFor={`${uid}-num`}>
              <input id={`${uid}-num`} value={b.numero} maxLength={60} autoComplete="off" disabled={bloqueada} onChange={(e) => poner("numero", e.target.value)} />
            </Campo>
          </Campos>
          <p className="fm-nota">{tj.form.numeroNota}</p>
          {sinLeer && !bloqueada ? <p className="note-y">{tc.eliminar.noSeLeyo}</p> : null}
          {conSaldo && mirado && correcciones[mirado.id] && !(conOtraMoneda && !mirado.vacia) ? (
            <TuSaldo
              miembros={dentro.miembros}
              elegido={conOtraMoneda ? { ...mirado, divisa: b.divisa } : mirado}
              onElegir={setMiembro}
              correccion={correcciones[mirado.id]!}
              onCambio={(c) => setCorrecciones((x) => ({ ...x, [mirado.id]: c }))}
              nombre={mirado.id === id ? b.nombre.trim() || mirado.nombre : mirado.nombre}
              esTarjeta={deTarjeta}
              hoy={dentro.hoy}
            />
          ) : null}
          {/* Con «Solo gastos» no se pregunta el saldo: la cuenta nace en 0 (`AsistenteCuentaLogica.pasos`). */}
          {id || soloGastos ? null : (
            <>
              <Campos>
                <Campo etiqueta={`${deTarjeta ? f.debesHoy : f.saldoInicial} · ${b.divisa}`} htmlFor={`${uid}-s`} columna={deTarjeta}>
                  <input id={`${uid}-s`} inputMode="decimal" value={b.saldo} placeholder="0" autoComplete="off" aria-invalid={(deTarjeta ? leerDeuda : leerSaldo)(b.saldo) === null} onChange={(e) => poner("saldo", e.target.value)} />
                </Campo>
              </Campos>
              <p className="fm-nota">{deTarjeta ? f.saldoNotaTarjeta : f.saldoNota}</p>
            </>
          )}
          {tarjeta ? (
            <Campos titulo={f.tarjeta}>
              <Campo etiqueta={f.corte} htmlFor={`${uid}-c`}>
                <select id={`${uid}-c`} value={b.corte ?? ""} onChange={(e) => poner("corte", e.target.value === "" ? null : Number(e.target.value))}>
                  <option value="">{f.sinCorte}</option>
                  {DIAS.map((d) => (
                    <option key={d} value={d}>
                      {d}
                    </option>
                  ))}
                </select>
              </Campo>
              <Campo etiqueta={f.pago} htmlFor={`${uid}-p`}>
                <select id={`${uid}-p`} value={b.pago} onChange={(e) => poner("pago", Number(e.target.value))}>
                  {DIAS.map((d) => (
                    <option key={d} value={d}>
                      {d}
                    </option>
                  ))}
                </select>
              </Campo>
            </Campos>
          ) : null}
          {tarjeta ? <p className="fm-nota">{textoDelCiclo(b.corte, b.pago)}</p> : null}
          {tarjeta ? (
            <Campos>
              <Campo etiqueta={f.limite} htmlFor={`${uid}-l`}>
                <input id={`${uid}-l`} inputMode="decimal" value={b.limite} placeholder={f.sinLimite} autoComplete="off" aria-invalid={leerLimite(b.limite) === "malo"} onChange={(e) => poner("limite", e.target.value)} />
              </Campo>
            </Campos>
          ) : null}
          {tarjeta ? <p className="fm-nota">{tj.form.limiteNota}</p> : null}
          {tarjeta ? (
            <Campos titulo={tj.form.aviso}>
              <Interruptor etiqueta={f.aviso} valor={b.aviso} onChange={(v) => poner("aviso", v)} />
              {b.aviso && b.corte !== null ? (
                <Campo etiqueta={f.cuandoAvisar} htmlFor={`${uid}-a`}>
                  <select id={`${uid}-a`} value={b.diasAntes} onChange={(e) => poner("diasAntes", Number(e.target.value) as (typeof AVISOS)[number])}>
                    {AVISOS.map((d) => (
                      <option key={d} value={d}>
                        {d === 0 ? f.mismoDia : f.diasAntes(d)}
                      </option>
                    ))}
                  </select>
                </Campo>
              ) : null}
            </Campos>
          ) : null}
          {tarjeta && b.aviso ? <p className="fm-nota">{textoDelAviso(b.corte, b.pago, b.diasAntes, dentro?.hoy ?? todayKey())}</p> : null}
          {cuenta && !bloqueada ? <OtrasDivisas cuenta={cuenta} esTarjeta={deTarjeta} onCambio={releer} /> : null}
          {avisoDivisas ? (
            <p className="cta-aviso" role="status">
              {avisoDivisas}
            </p>
          ) : null}
          {cuenta && !bloqueada ? (
            <Campos>
              <button className="fm-campo cta-reglas" type="button" onClick={() => setConReglas(true)}>
                <span>{tj.form.reglas}</span>
                <span>
                  {cuenta.reglas.length > 0 ? cuenta.reglas.length : null}
                  <ChevronRight aria-hidden={true} focusable={false} />
                </span>
              </button>
            </Campos>
          ) : null}
          <Campos>
            <SelectorColor etiqueta={f.color} valor={b.color} colores={COLORES_CUENTA} onChange={(c) => poner("color", c)} />
            <SelectorIcono etiqueta={f.icono} valor={b.icono} opciones={ICONOS_CUENTA} color={b.color} onChange={(i) => poner("icono", i)} />
          </Campos>
          <Campos>
            <Interruptor etiqueta={f.excluida} nota={f.excluidaNota} valor={b.excluida} disabled={bloqueada} onChange={(v) => poner("excluida", v)} />
          </Campos>
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          {id && dentro && !bloqueada ? (
            <div className="cta-quitar">
              {dentro.miembros.slice(1).map((m) => (
                <button key={m.id} className="btn-s danger" type="button" disabled={ocupado} onClick={() => setEliminando({ id: m.id, linea: m.divisa })}>
                  <Trash2 aria-hidden={true} focusable={false} />
                  {tc.eliminar.linea(m.divisa)}
                </button>
              ))}
              <button className="btn-s danger" type="button" disabled={ocupado} onClick={() => setEliminando({ id, linea: null })}>
                <Trash2 aria-hidden={true} focusable={false} />
                {tc.eliminar.titulo}
              </button>
            </div>
          ) : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" onClick={cerrar}>
              {f.cancelar}
            </button>
            <button className="btn-p" type="submit" disabled={ocupado || bloqueada} aria-busy={ocupado}>
              {ocupado ? f.guardando : id ? f.guardar : f.crear}
            </button>
          </div>
        </div>
      )}
    </Hoja>
    {conReglas && cuenta ? <HojaReglas cuenta={cuenta} onCerrar={() => setConReglas(false)} onGuardadas={(reglas) => setLeida({ ...cuenta, reglas })} /> : null}
    {pregunta}
    </>
  );
}

/**
 * Lo que se hace con la cuenta. Archivar dice antes qué pasa y pide un segundo toque; con líneas en otras divisas, pregunta si también
 * ellas (`AccountFormViewModel.askArchiveLinesIfNeeded`).
 */
function AccionesDeCuenta({ c, onEditar, onDisenar, onFiltrar, onCambio }: { c: GrupoDeCuentas; onEditar: () => void; onDisenar: () => void; onFiltrar: () => void; onCambio: (mensaje: string) => void }) {
  const [seguro, setSeguro] = useState(false);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [lleno, setLleno] = useState(false);
  const uid = useId();
  const conLineas = [c.id, ...c.lineas.map((l) => l.id)];
  const archivar = async (ids: string[]) => {
    setOcupado(true);
    setError(null);
    try {
      await archivarCuentas(ids, !c.archivada);
      setSeguro(false);
      onCambio(c.archivada ? f.desarchivadaOk : f.archivadaOk);
    } catch (err) {
      if (limiteAlGuardar(err)) setLleno(true);
      else setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <>
      <div className="cta-acciones">
        <button className="btn-s" type="button" onClick={onEditar}>
          <Pencil aria-hidden={true} focusable={false} />
          {f.editar}
        </button>
        <button className="btn-s" type="button" onClick={onDisenar}>
          <Palette aria-hidden={true} focusable={false} />
          {tj.diseno.abrir}
        </button>
        {c.archivada ? null : (
          <button className="btn-s" type="button" onClick={onFiltrar}>
            <Funnel aria-hidden={true} focusable={false} />
            {tj.detalle.filtrar}
          </button>
        )}
        <button className="btn-s" type="button" disabled={ocupado} aria-busy={ocupado} aria-expanded={c.archivada ? undefined : seguro} onClick={() => (c.archivada ? void archivar(conLineas) : setSeguro((v) => !v))}>
          {c.archivada ? <ArchiveRestore aria-hidden={true} focusable={false} /> : <Archive aria-hidden={true} focusable={false} />}
          {c.archivada ? f.desarchivar : f.archivar}
        </button>
      </div>
      {seguro ? (
        <div className="cta-caja cta-archivar" role="group" aria-labelledby={uid}>
          <h3 id={uid}>{c.lineas.length > 0 ? tj.lineas.archivarTitulo : tj.form.archivarTitulo}</h3>
          {c.lineas.length > 0 ? <p>{conTexto(tj.lineas.archivarNota, named(c.nombre))}</p> : null}
          <p>{tj.form.archivarNota}</p>
          <div className="cta-acciones">
            <button className="btn-s danger" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void archivar(conLineas)}>
              {c.lineas.length > 0 ? tj.lineas.archivarTodas : f.archivar}
            </button>
            {c.lineas.length > 0 ? (
              <button className="btn-s" type="button" disabled={ocupado} onClick={() => void archivar([c.id])}>
                {tj.lineas.soloTarjeta}
              </button>
            ) : null}
            <button className="btn-s" type="button" onClick={() => setSeguro(false)}>
              {f.cancelar}
            </button>
          </div>
        </div>
      ) : null}
      {lleno ? <LimiteDelPlan que="cuentas" hay={LIMITE_CUENTAS} onCerrar={() => setLleno(false)} /> : null}
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </>
  );
}
