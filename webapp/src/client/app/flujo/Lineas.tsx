/**
 * Los ingresos y los gastos de un mes, con las líneas del plan dentro de cada categoría (`CashFlowMonthDetailView` y
 * `FlujoDetalleMesGrupoView`). Una categoría se pliega; una línea abre su detalle; lo no considerado, su hoja.
 *
 * Lo real va lleno; lo que falta, a media tinta; lo que se prevé gastar de aquí a fin de mes, rayado. Ámbar si pasa lo
 * planeado y verde si queda por debajo, siempre con su texto.
 */
import { useState, type ReactNode } from "react";
import { ArrowLeftRight, ChevronDown, ChevronRight, Sparkles } from "lucide-react";
import { tFlujo as tf } from "../../i18n/areas/flujo";
import { tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tReportes as tr } from "../../i18n/areas/reportes";
import type { Cierre as DatosDelCierre, Convertidos, Fila, FilaLinea, MesDelFlujo } from "../../../worker/lecturas/flujo";
import { round2 } from "../../../../../shared-core/src/logic/types";
import { Monto } from "../Monto";
import { diferencia, estadoDeLinea, lineaUnica } from "./logica";
import { conHuecos, cuantosPagos, diaYMes, Dinero, Disco, nombreMes, Original, tasaEnTexto } from "./piezas";
import "./lineas.css";

type Lado = "ingresos" | "gastos";
export const total = (f: Pick<Fila, "real" | "falta">) => round2(f.real + f.falta);

/** Las filas de un lado, con lo que no está en el plan al final si la persona lo ve en su plan. */
export function filasDe(m: MesDelFlujo, lado: Lado): Fila[] {
  const otros = m[`otros_${lado}`];
  return otros ? [...m[lado], otros] : m[lado];
}
export const nombreFila = (f: Fila, lado: Lado) => f.nombre ?? (f.id === "otros" ? (lado === "ingresos" ? tl.otrosIngresos : tf.otros) : tr.sinCategoria);

/** Cómo va una categoría este mes contra lo planeado. `null` si no está en el plan. */
export function comoVa(f: Fila): { como: "pasaste" | "faltan" | "justo" | "quedan"; importe: number } | null {
  if (f.plan === null) return null;
  const dif = round2(total(f) - f.plan);
  if (dif > 0.5) return { como: "pasaste", importe: dif };
  if (f.falta > 0) return { como: "faltan", importe: f.falta };
  return dif > -0.5 ? { como: "justo", importe: 0 } : { como: "quedan", importe: -dif };
}

/** Lo que dice una categoría plegada, debajo de su nombre. */
function EstadoDeCategoria({ f, m, lado, divisa }: { f: Fila; m: MesDelFlujo; lado: Lado; divisa: string }): ReactNode {
  if (m.tipo === "estimado") return tf.estimado;
  if (m.tipo === "real") return null;
  const de = (plantilla: string, importe: number) => conHuecos(plantilla, <Dinero importe={importe} divisa={divisa} />);
  if (lado === "ingresos") return f.falta > 0 ? de(tl.quedan.ingreso, f.falta) : null;
  const va = comoVa(f);
  if (va === null) return f.falta > 0 ? de(tf.faltan, f.falta) : null;
  if (va.como === "justo") return tf.justo;
  return de(va.como === "pasaste" ? tf.tePasaste : va.como === "faltan" ? tf.faltan : tf.teQuedan, va.importe);
}

function EstadoDeUnaLinea({ l, m, lado, divisa }: { l: FilaLinea; m: MesDelFlujo; lado: Lado; divisa: string }) {
  if (m.tipo === "estimado") return <span>{tf.estimado}</span>;
  const va = estadoDeLinea(l, m.tipo, lado === "ingresos");
  const dinero = va && <Dinero importe={va.importe} divisa={divisa} />;
  return (
    <>
      <span>{conHuecos(tl.deLimite, <Dinero importe={l.plan} divisa={divisa} aproximado={l.plan_aproximado} />)}</span>
      {va ? (
        <span className={va.como === "pasaste" ? "paso" : undefined}>
          {va.como === "pasaste"
            ? conHuecos(tf.tePasaste, dinero)
            : va.como === "faltan"
              ? conHuecos(tf.faltan, dinero)
              : va.como === "falta_recibir"
                ? conHuecos(tl.quedan.ingreso, dinero)
                : <>{va.como === "de_mas" ? tl.recibisteDeMas : va.como === "sobro" ? tl.sobro : tl.faltoRecibir} {dinero}</>}
        </span>
      ) : null}
    </>
  );
}

/** «Cierras en ~S/ 1,160.00 · S/ 260.00 sobre lo planeado» (`PrediccionGastoFrase`). */
export function FraseDeCierre({ c, plan, divisa }: { c: DatosDelCierre; plan: number; divisa: string }) {
  const dinero = (importe: number) => <Dinero importe={importe} divisa={divisa} />;
  if (c.tipo === "pagos") return <span className="flu-cie">{conHuecos(tl.pagosCierran.fila, dinero(c.cierre))}</span>;
  return (
    <span className="flu-cie">
      {c.poca_certeza ? conHuecos(tl.entre, dinero(c.minimo), dinero(c.maximo)) : conHuecos(tl.cierras, dinero(c.cierre))}
      <Diferencia cierre={c.cierre} plan={plan} divisa={divisa} antes=" · " />
      {c.poca_certeza ? <small>{conHuecos(c.meses === 1 ? tl.poca.uno : tl.poca.varios, c.meses)}</small> : null}
    </span>
  );
}

export function Diferencia({ cierre, plan, divisa, antes = "" }: { cierre: number; plan: number; divisa: string; antes?: string }) {
  const d = diferencia(cierre, plan);
  if (!d) return null;
  return (
    <>
      {antes}
      <span className={d.como === "sobre" ? "paso" : "bien"}>{d.como === "justo" ? tl.justo : conHuecos(tl[d.como], <Dinero importe={d.importe} divisa={divisa} />)}</span>
    </>
  );
}

/** Lo real, lo que falta —o lo que se prevé— y la marca de lo planeado, a la escala de la propia línea. */
export function BarraDeLinea({ real, falta, plan, cierre }: { real: number; falta: number; plan: number; cierre: DatosDelCierre | null }) {
  const hasta = cierre ? Math.max(cierre.cierre, real) : real + falta;
  const maximo = Math.max(hasta, plan, 0.01) * (cierre ? 1.05 : 1);
  const ancho = (v: number) => `${(Math.max(0, v) / maximo) * 100}%`;
  return (
    <span className="flu-barra" aria-hidden="true">
      <i style={{ width: ancho(real) }} />
      {hasta > real ? <i className={cierre ? `r${cierre.cierre - plan >= 0.005 ? " paso" : ""}` : "f"} style={{ width: ancho(hasta - Math.max(0, real)) }} /> : null}
      {plan > 0 ? <s style={{ left: ancho(plan) }} /> : null}
    </span>
  );
}

function FilaDeLinea({ l, m, lado, divisa, suelta, onAbrir }: { l: FilaLinea; m: MesDelFlujo; lado: Lado; divisa: string; suelta?: boolean; onAbrir: (l: FilaLinea) => void }) {
  return (
    <li className={suelta ? "flu-cat" : "flu-lin"}>
      <button type="button" className="flu-fila" onClick={() => onAbrir(l)}>
        <Disco de={l} chico={!suelta} />
        <span className="flu-tx">
          <b>{l.nombre || tr.sinCategoria}</b>
          <small className="flu-datos">
            <EstadoDeUnaLinea l={l} m={m} lado={lado} divisa={divisa} />
            {l.original ? (
              <span className="flu-orig">
                <ArrowLeftRight size={12} aria-hidden={true} focusable={false} /> <Original de={l.original} />
              </span>
            ) : null}
            {l.pagos ? <span>{cuantosPagos(tl.filaPagos, l.pagos.cuantos, l.pagos.extra)}</span> : null}
          </small>
        </span>
        <Monto importe={m.tipo === "hoy" ? l.real : total(l)} divisa={divisa} className="amt-s" />
        <ChevronRight className="flu-ch" size={16} aria-hidden={true} focusable={false} />
        {m.tipo === "estimado" ? null : <BarraDeLinea {...l} />}
        {l.cierre ? <FraseDeCierre c={l.cierre} plan={l.plan} divisa={divisa} /> : null}
      </button>
      {l.partes.length > 0 ? (
        <ul className="flu-partes">
          {l.partes.map((p) => (
            <li key={p.nombre ?? ""}>
              <span>{p.nombre ?? tl.sinSub}</span>
              <Monto importe={p.real} divisa={divisa} className="amt-s" />
            </li>
          ))}
        </ul>
      ) : null}
    </li>
  );
}

/** Los ingresos o los gastos de un mes. `plegadas`: las categorías que la persona cerró; vive mientras se ve la pantalla. */
export function Lineas({ m, lado, divisa, onAbrir, onOtros }: { m: MesDelFlujo; lado: Lado; divisa: string; onAbrir: (l: FilaLinea) => void; onOtros?: () => void }) {
  const [plegadas, setPlegadas] = useState<ReadonlySet<string>>(new Set());
  const conAlgo = (f: Pick<Fila, "real" | "falta" | "plan">) => total(f) !== 0 || f.real !== 0 || (m.tipo !== "estimado" && (f.plan ?? 0) > 0);
  // Lo no considerado sale también en cero si hay algo dentro: un gasto fijo que se apagó se vuelve a encender ahí.
  const dentro = m[`otros_${lado}`]?.partidas?.length ?? 0;
  const filas = filasDe(m, lado)
    .filter((f) => conAlgo(f) || (f.id === "otros" && dentro > 0))
    .sort((a, b) => Number(a.id === "otros") - Number(b.id === "otros") || total(b) - total(a));
  if (filas.length === 0) return <p className="flu-nada">{tr.sinDatos}</p>;
  const plegar = (id: string) => setPlegadas((v) => new Set(v.has(id) ? [...v].filter((x) => x !== id) : [...v, id]));
  return (
    <ul className="flu-rp">
      {filas.map((f) => {
        const una = lineaUnica(f);
        if (una) return <FilaDeLinea key={f.id} l={una} m={m} lado={lado} divisa={divisa} suelta onAbrir={onAbrir} />;
        const otros = f.id === "otros" && dentro > 0 ? onOtros : undefined;
        const lineas = (f.lineas ?? []).filter(conAlgo).sort((a, b) => total(b) - total(a));
        const abre = lineas.length > 0;
        const abierta = abre && !plegadas.has(f.id);
        const cabeza = (
          <>
            <Disco de={f} />
            <span className="flu-tx">
              <b>{nombreFila(f, lado)}</b>
              <small className={lado === "gastos" && m.tipo === "hoy" && comoVa(f)?.como === "pasaste" ? "paso" : undefined}>
                <EstadoDeCategoria f={f} m={m} lado={lado} divisa={divisa} />
              </small>
            </span>
            <Monto importe={m.tipo === "hoy" ? f.real : total(f)} divisa={divisa} className="amt-s" />
            {abre ? <ChevronDown className="flu-ch" size={16} aria-hidden={true} focusable={false} /> : otros ? <ChevronRight className="flu-ch" size={16} aria-hidden={true} focusable={false} /> : <span className="flu-ch" />}
            {abierta || m.tipo === "estimado" || f.plan === null ? null : <BarraDeLinea real={f.real} falta={f.falta} plan={f.plan} cierre={null} />}
          </>
        );
        return (
          <li key={f.id} className="flu-cat">
            {abre ? (
              <button type="button" className="flu-fila" aria-expanded={abierta} onClick={() => plegar(f.id)}>
                {cabeza}
              </button>
            ) : otros ? (
              <button type="button" className="flu-fila" onClick={otros}>
                {cabeza}
              </button>
            ) : (
              <div className="flu-fila">{cabeza}</div>
            )}
            {abierta ? (
              <ul>
                {lineas.map((l) => (
                  <FilaDeLinea key={l.id} l={l} m={m} lado={lado} divisa={divisa} onAbrir={onAbrir} />
                ))}
                {f.sin_sub ? (
                  <li className="flu-lin flu-sin">
                    <span>{tl.sinSub}</span>
                    <Monto importe={f.sin_sub} divisa={divisa} className="amt-s" />
                  </li>
                ) : null}
              </ul>
            ) : null}
          </li>
        );
      })}
    </ul>
  );
}

/** «Desde el 1 de enero, con un mes completo de registros, cada línea te dice cómo cierra el mes.» */
export function SinHistoria({ desde }: { desde: string }) {
  return (
    <p className="flu-aviso">
      <Sparkles size={16} aria-hidden={true} focusable={false} />
      <span>{conHuecos(tl.sinHistoria.aviso, diaYMes(desde))}</span>
    </p>
  );
}

/** «Incluye 2 límites en USD convertidos al promedio de noviembre (3.70).» */
export function NotaDeMonedas({ c, m }: { c: Convertidos; m: MesDelFlujo }) {
  const t = tl.incluye;
  const futuro = m.tipo === "estimado";
  const tasa = c.tasa === null ? null : tasaEnTexto(c.tasa, c.aproximada);
  let texto: ReactNode;
  if (c.divisa === null || tasa === null) texto = conHuecos(futuro ? t.mezclaFuturo : t.mezcla, c.cuantos);
  else if (futuro) texto = c.cuantos === 1 ? conHuecos(t.unoFuturo, c.divisa, tasa) : conHuecos(t.variosFuturo, c.cuantos, c.divisa, tasa);
  else texto = c.cuantos === 1 ? conHuecos(t.uno, c.divisa, nombreMes(m.mes), tasa) : conHuecos(t.varios, c.cuantos, c.divisa, nombreMes(m.mes), tasa);
  return (
    <p className="flu-aviso">
      <ArrowLeftRight size={16} aria-hidden={true} focusable={false} />
      <span>{texto}</span>
    </p>
  );
}
