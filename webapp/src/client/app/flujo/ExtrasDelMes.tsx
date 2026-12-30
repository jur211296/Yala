/**
 * Lo que va debajo de las líneas de un mes: la devolución de cada préstamo con una persona (EST-68), que suma si tiene fecha, y dos
 * avisos que no suman (EST-69): lo que va a tus metas y el pago de cada tarjeta, que ya está en tus gastos.
 */
import { CircleCheck, CreditCard, Target, User } from "lucide-react";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import type { MesDelFlujo } from "../../../worker/lecturas/flujo";
import { named } from "../format";
import { Monto, MontoCompleto } from "../Monto";
import { escribirDireccion, nav } from "../navegacion";
import { conHuecos, diaCorto, Dinero } from "./piezas";
import "./plan.css";

const I = { size: 16, "aria-hidden": true, focusable: false } as const;

export function PrestamosDelMes({ m, lado, divisa }: { m: MesDelFlujo; lado: "ingresos" | "gastos"; divisa: string }) {
  const suyos = m.prestamos.filter((p) => (p.sentido === "lePreste") === (lado === "ingresos"));
  if (!suyos.length) return null;
  return (
    <ul className="flu-rp">
      {suyos.map((p) => (
        <li key={p.id} className="flu-cat">
          <div className={`flu-fila${p.fecha === null ? " flu-gris" : ""}`}>
            <span className="circ flu-disco flu-persona" aria-hidden="true">
              <User {...I} />
            </span>
            <span className="flu-tx">
              <b>{conTexto(p.sentido === "lePreste" ? tp.prestamo.teDevuelve : tp.prestamo.aPersona, named(p.persona))}</b>
              <small>{p.fecha === null ? tp.prestamo.sinFecha : diaCorto(p.fecha)}</small>
            </span>
            <span>
              {p.aproximado ? "≈ " : ""}
              <Monto importe={p.importe} divisa={divisa} className="amt-s" />
            </span>
            <span className="flu-ch" />
          </div>
        </li>
      ))}
    </ul>
  );
}

export function MetasYTarjetas({ m, divisa }: { m: MesDelFlujo; divisa: string }) {
  if (!m.metas && !m.tarjetas.length) return null;
  const { metas } = m;
  return (
    <div className="flu-extras">
      {m.tarjetas.map((x) => (
        <div key={x.id} className="flu-extra tar">
          <CreditCard {...I} />
          <span>
            <b>{conTexto(tp.tarjeta.pago, named(x.nombre), diaCorto(x.fecha))}</b>
            <small>{tp.tarjeta.nota}</small>
          </span>
          <span>
            {x.importes.map((i) => (
              <MontoCompleto key={i.divisa} importe={i.importe} divisa={i.divisa} className="amt-s" />
            ))}
          </span>
        </div>
      ))}
      {metas && metas.para > 0.004 ? (
        <button type="button" className="flu-extra" onClick={() => nav().ir(escribirDireccion({ sec: "metas" }, "panel"))}>
          <Target {...I} />
          <span>
            <b>{tp.metas.para}</b>
            <small>{conHuecos(tp.metas.despues, <Dinero importe={metas.despues} divisa={divisa} aproximado={metas.despues_aproximado} />)}</small>
          </span>
          <span>
            {metas.aproximado ? "≈ " : ""}
            <Monto importe={-metas.para} divisa={divisa} className="amt-s" />
          </span>
        </button>
      ) : null}
      {metas?.llegan.map((nombre) => (
        <p key={nombre} className="flu-llega">
          <CircleCheck {...I} />
          {conTexto(tp.metas.llega, named(nombre))}
        </p>
      ))}
    </div>
  );
}
