/**
 * Lo que se confirma antes de cambiar la moneda de una cuenta con algo dentro (YAL-847), como la pregunta de la app
 * (`confirmCurrencyConversion`): cuántos registros se convierten, cómo queda el saldo y los pagos y favoritos que cambian de
 * importe. Las cifras son las que se guardan. Si faltan tipos de cambio, no hay nada que confirmar.
 */
import { tCuentas as tc } from "../i18n/areas/cuentas";
import type { CambioDeMoneda } from "./api";
import { money, moneyCompleto, named } from "./format";
import { usePreferencias } from "./preferencias";

const x = tc.moneda;
/** Los que se enseñan antes de «y n más», como la app. */
const PLANES_A_LA_VISTA = 5;

export const hayQueConvertir = (c: CambioDeMoneda) => c.registros + c.pendientes + c.planes.length > 0 || c.faltan > 0;

export function ConfirmarMoneda({ c }: { c: CambioDeMoneda }) {
  const { soloGastos } = usePreferencias();
  if (c.faltan > 0) {
    return (
      <>
        <h3 className="cta-el-t">{x.noSePudo}</h3>
        <p className="cta-el-p">{x.faltanTasas}</p>
      </>
    );
  }
  const resto = c.planes.length - PLANES_A_LA_VISTA;
  const aprox = c.planes_aproximados ? "≈ " : "";
  return (
    <>
      <h3 className="cta-el-t">{c.registros > 0 ? x.convertirRegistros(c.registros) : x.titulo(c.a)}</h3>
      <p className="cta-el-p">{c.registros > 0 ? x.pasaran(c.de, c.a) : x.sinVuelta}</p>
      {c.saldo && !soloGastos ? (
        <p className="cta-queda amt-s">
          {x.saldo(money(c.saldo.antes, c.de), money(c.saldo.despues, c.a))} {c.con_partida ? x.conPartida : null}
        </p>
      ) : null}
      {c.pendientes > 0 ? <p className="cta-el-p">{x.pendientes(c.pendientes, c.a)}</p> : null}
      {c.planes.length > 0 ? (
        <div className="cta-planes">
          <p className="cta-el-p">{x.planes(c.a)}</p>
          {c.planes.slice(0, PLANES_A_LA_VISTA).map((p, i) => (
            <p key={i} className="amt-s">
              {`• ${named(p.nombre)}: ${moneyCompleto(p.de, p.divisa)} → ${aprox}${moneyCompleto(p.a, c.a)}`}
            </p>
          ))}
          {resto > 0 ? <p>{x.mas(resto)}</p> : null}
        </div>
      ) : null}
    </>
  );
}
