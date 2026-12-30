/**
 * Las monedas de un formulario de cuenta (CTA-46): las tuyas arriba y con su nombre, y todas las demás debajo, por nombre. Y, tras
 * guardar una cuenta en otra moneda, la pregunta de la app: ¿la ves en tu Panel? (`SecondaryCurrencySuggestionLogic`).
 */
import { useId, useState } from "react";
import { lang, texts } from "../../i18n";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tDivisas } from "../../i18n/areas/divisas";
import { tTarjetas } from "../../i18n/areas/tarjetas";
import { DIVISAS, nombreDivisa } from "../alta";
import { postJson } from "../api";
import { textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { anotarPreferencia, usePreferencias } from "../preferencias";
import { tusMonedas, type Sugerencia } from "./monedas";

const t = texts();
const ts = tTarjetas.secundaria;

const rotulo = (c: string) => `${nombreDivisa(c)} · ${c}`;
const porNombre = (l: readonly string[]) => l.map((c) => ({ c, n: rotulo(c) })).sort((a, b) => a.n.localeCompare(b.n, lang())).map((x) => x.c);

/** Las opciones de un `<select>`. `elegida`: sale arriba aunque no sea de las tuyas. */
export function OpcionesDeMoneda({ elegida, principal, apagadas = [] }: { elegida?: string; principal?: string; apagadas?: readonly string[] }) {
  const p = usePreferencias();
  const suyas = tusMonedas(p.divisa ?? principal ?? null, p.divisasSecundarias, elegida);
  const opcion = (c: string) => (
    <option key={c} value={c} disabled={apagadas.includes(c)}>
      {rotulo(c)}
    </option>
  );
  return (
    <>
      <optgroup label={tDivisas.tuyas}>{suyas.map(opcion)}</optgroup>
      <optgroup label={tTarjetas.form.otraMoneda}>{porNombre(DIVISAS.filter((c) => !suyas.includes(c))).map(opcion)}</optgroup>
    </>
  );
}

export function VerEnTuPanel({ s, onListo }: { s: Sugerencia; onListo: () => void }) {
  const uid = useId();
  const { divisasSecundarias } = usePreferencias();
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const poner = async (quitar: string | null) => {
    const secundarias = quitar ? divisasSecundarias.map((c) => (c === quitar ? s.nueva : c)) : [...divisasSecundarias, s.nueva];
    setOcupado(true);
    setError(null);
    try {
      await postJson("/api/divisas/guardar", { secundarias });
      anotarPreferencia({ divisasSecundarias: secundarias });
      onListo();
    } catch (err) {
      setError(textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  const cambiar = s.actuales.length > 0;
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={uid} onClose={onListo}>
      <h2 id={uid}>{cambiar ? ts.cambiarTitulo : conTexto(ts.titulo, s.nueva)}</h2>
      <p className="tj-nota">{cambiar ? conTexto(ts.cambiarNota, ...s.actuales, s.nueva) : conTexto(ts.nota, s.nueva, s.principal, t.app.configurar, tDivisas.seccion)}</p>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={onListo}>
          {cambiar ? ts.dejar : ts.no}
        </button>
        {cambiar ? (
          s.actuales.map((c) => (
            <button key={c} className="btn-p" type="button" disabled={ocupado} onClick={() => void poner(c)}>
              {conTexto(ts.cambiar, c, s.nueva)}
            </button>
          ))
        ) : (
          <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void poner(null)}>
            {ts.ver}
          </button>
        )}
      </div>
    </Hoja>
  );
}
