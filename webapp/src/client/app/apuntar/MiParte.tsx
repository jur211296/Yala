/**
 * «Mi parte» en la hoja de editar un gasto: la calculadora de la app (`SplitCalculatorSheet`). Se escribe el total, se elige
 * cómo se reparte y «Usar monto» pone lo que te toca. El registro guarda tu parte y de dónde salió.
 *
 * Con un reparto puesto, la cápsula lo dice («Tu parte de S/ 120.00 · ÷ 3 personas»); si después cambió el monto a mano, sale
 * atenuada: ya no salen de la misma cuenta.
 */
import { useId, useState } from "react";
import { Divide, X } from "lucide-react";
import { calcularParte, TIPOS_DE_PARTE, type Parte, type TipoDeParte } from "../../../worker/miParte";
import { texts } from "../../i18n";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { moneyCompleto } from "../format";
import { parteEscrita, textoDeParte } from "./parteEscrita";

const t = texts();

const texto = (n: number | null | undefined) => (n === null || n === undefined ? "" : Number.isInteger(n) ? String(n) : n.toFixed(2));

export function MiParte({ parte, monto, divisa, onCambio }: { parte: Parte | null; monto: number | null; divisa: string; onCambio: (p: Parte | null, monto: number | null) => void }) {
  const [abierta, setAbierta] = useState(false);
  const [tipo, setTipo] = useState<TipoDeParte>("equal");
  const [total, setTotal] = useState("");
  const [valor, setValor] = useState("");
  const [de, setDe] = useState("");
  const id = useId();

  const abrir = () => {
    setTipo(parte?.tipo ?? "equal");
    setTotal(texto(parte?.total ?? monto));
    setValor(texto(parte?.valor));
    setDe(texto(parte?.de));
    setAbierta(true);
  };
  if (!abierta) {
    const alDia = parte !== null && monto !== null && Math.abs((calcularParte(parte) ?? 0) - monto) < 0.005;
    return (
      <div className="nr-sug">
        <button type="button" className={`nr-chip${parte && !alDia ? " nr-parte-vieja" : ""}`} aria-pressed={parte !== null} aria-expanded={false} onClick={abrir}>
          <Divide size={15} aria-hidden={true} focusable={false} />
          {parte ? <span className="nr-tapa">{textoDeParte(parte, divisa)}</span> : tv.calcular}
        </button>
        {parte ? (
          <button type="button" className="nr-chip" onClick={() => onCambio(null, null)}>
            {tv.quitar}
          </button>
        ) : null}
      </div>
    );
  }

  const escrita = parteEscrita(tipo, total, valor, de);
  const toca = escrita ? calcularParte(escrita) : null;
  const nombreDelValor = { equal: tv.personas, percentage: tv.porcentaje, exact: tv.tuParte, shares: tv.tusPartes }[tipo];
  const usar = () => {
    if (!escrita || toca === null) return;
    onCambio(escrita, toca);
    setAbierta(false);
  };
  const campo = (nombre: string, v: string, poner: (s: string) => void, conDecimales: boolean, empezar = false) => (
    <label className="nr-parte-campo">
      <span>{nombre}</span>
      <input
        inputMode={conDecimales ? "decimal" : "numeric"}
        autoComplete="off"
        autoFocus={empezar}
        placeholder="0"
        value={v}
        maxLength={16}
        onChange={(e) => poner(e.target.value)}
        onKeyDown={(e) => {
          if (e.key !== "Enter") return;
          // Intro usa el monto; guardar el registro es otro paso.
          e.preventDefault();
          e.stopPropagation();
          usar();
        }}
      />
    </label>
  );
  return (
    <div className="nr-parte" role="group" aria-labelledby={id}>
      <div className="nr-parte-h">
        <b id={id}>{tv.calcular}</b>
        <button className="ib" type="button" aria-label={t.app.cerrar} onClick={() => setAbierta(false)}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="nr-tipo nr-parte-tipo" role="group" aria-label={tv.calcular}>
        {TIPOS_DE_PARTE.map((x) => (
          <button
            key={x}
            type="button"
            aria-pressed={tipo === x}
            onClick={() => {
              if (x === tipo) return;
              setTipo(x);
              setValor("");
              setDe("");
            }}
          >
            {tv.tipos[x]}
          </button>
        ))}
      </div>
      <div className="nr-parte-campos nr-tapa">
        {campo(`${tv.total} (${divisa})`, total, setTotal, true)}
        {campo(tipo === "exact" ? `${nombreDelValor} (${divisa})` : nombreDelValor, valor, setValor, tipo === "percentage" || tipo === "exact", true)}
        {tipo === "shares" ? campo(tv.totalPartes, de, setDe, false) : null}
      </div>
      <p className="nr-pista">{tv.pistas[tipo]}</p>
      <div className="nr-parte-pie">
        <span role="status" className="nr-tapa">
          {escrita && toca !== null ? (
            <>
              {tv.teToca} <b>{moneyCompleto(toca, divisa)}</b> <small>{tv.losDemas(moneyCompleto(Math.max(0, escrita.total - toca), divisa))}</small>
            </>
          ) : null}
        </span>
        <button className="btn-s" type="button" disabled={toca === null} onClick={usar}>
          {tv.usarMonto}
        </button>
      </div>
    </div>
  );
}
