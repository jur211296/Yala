/**
 * Cómo se parte un consumo entre quienes lo pagan (paridad, NUEVO-54), como la hoja de la línea de la app: iguales,
 * porciones, % o monto. Las cuentas son de `worker/groupsWrite.ts`; aquí solo se escribe y se enseña lo que toca a cada uno.
 */
import { Minus, Plus } from "lucide-react";
import { useState } from "react";
import { centimos, completarDivision, desgloseDeBoleta, faltaEnDivision, pesoEnDivision, PORCIONES_MAX, type LineaDeBoleta, type ModoDeDivision, type PersonaDeBoleta } from "../../../worker/groupsWrite";
import { locale } from "../../i18n";
import { tBoleta as tb } from "../../i18n/areas/grupos";
import { Avatar } from "../Avatar";
import { parseAmount } from "../importe";

const MODOS: readonly (ModoDeDivision | null)[] = [null, "porciones", "porcentaje", "monto"];
const nombreDeModo = (m: ModoDeDivision | null) => (m === null ? tb.iguales : m === "porciones" ? tb.porciones : m === "porcentaje" ? "%" : tb.monto);

/** Lo escrito en un % o un monto → sus centésimas. Vacío o ilegible, 0: la línea dice cuánto falta. */
export function aCentesimas(texto: string): number {
  const n = parseAmount(texto);
  return n !== null && n > 0 ? Math.round(n * 100) : 0;
}

const deCentesimas = (n: number) => (n % 100 === 0 ? String(n / 100) : (n / 100).toFixed(2));

export function EditorDeLinea({
  linea,
  personas,
  tono,
  dinero,
  onCambio,
}: {
  linea: LineaDeBoleta;
  /** Todas las de la boleta, en orden. */
  personas: readonly PersonaDeBoleta[];
  tono: (clave: string) => number;
  dinero: (centimos: number) => string;
  onCambio: (cambios: Partial<LineaDeBoleta>) => void;
}) {
  const modo = linea.division?.modo ?? null;
  /** Lo que se está escribiendo, tal cual («33,3»): el valor guardado son centésimas. */
  const [textos, setTextos] = useState<Record<string, string>>({});
  const pagan = personas.filter((p) => linea.personas.includes(p.clave));
  const elegir = (m: ModoDeDivision | null) => {
    if (m === modo) return;
    setTextos({});
    // Una línea «entre todos» que se quiere partir distinto empieza con todos marcados.
    onCambio({ division: m ? { modo: m, valores: {} } : undefined, ...(m && linea.personas.length === 0 ? { personas: personas.map((p) => p.clave), todos: false } : {}) });
  };
  const poner = (clave: string, valor: number) => onCambio({ division: { modo: modo!, valores: { ...linea.division!.valores, [clave]: valor } } });
  const falta = faltaEnDivision(linea);
  const enSuUnidad = (n: number) => (modo === "porcentaje" ? new Intl.NumberFormat(locale(), { style: "percent", maximumFractionDigits: 2 }).format(n / 10_000) : dinero(n));
  const total = centimos(linea.importe);
  const partes = modo ? desgloseDeBoleta([linea], linea.personas, "todos").porPersona : null;
  const porciones = modo === "porciones" ? pagan.reduce((s, p) => s + pesoEnDivision(linea.division!, p.clave), 0) : 0;
  const hayVacios = pagan.some((p) => pesoEnDivision(linea.division ?? { modo: "monto", valores: {} }, p.clave) === 0);

  return (
    <div className="bol-div">
      <div className="bol-modos" role="group" aria-label={tb.modoDeLinea}>
        {MODOS.map((m) => (
          <button key={m ?? "iguales"} type="button" className="bol-modo" aria-pressed={modo === m} aria-label={m === "porcentaje" ? tb.porcentaje : undefined} onClick={() => elegir(m)}>
            {nombreDeModo(m)}
          </button>
        ))}
      </div>
      {modo ? (
        <>
          <ul className="bol-partes">
            {pagan.map((p) => {
              const peso = pesoEnDivision(linea.division!, p.clave);
              return (
                <li key={p.clave}>
                  <Avatar nombre={p.nombre} tono={tono(p.clave)} chico />
                  <span className="bol-parte-n">{p.nombre}</span>
                  {modo === "porciones" ? (
                    <span className="bol-pasos">
                      <button type="button" className="ib" aria-label={tb.menosPorcion(p.nombre)} disabled={peso === 0} onClick={() => poner(p.clave, peso - 1)}>
                        <Minus aria-hidden={true} focusable={false} />
                      </button>
                      <b aria-live="polite">{peso}</b>
                      <button type="button" className="ib" aria-label={tb.masPorcion(p.nombre)} disabled={peso >= PORCIONES_MAX} onClick={() => poner(p.clave, peso + 1)}>
                        <Plus aria-hidden={true} focusable={false} />
                      </button>
                    </span>
                  ) : (
                    <input
                      className="bol-imp"
                      inputMode="decimal"
                      placeholder={modo === "porcentaje" ? "0 %" : "0.00"}
                      maxLength={12}
                      aria-label={modo === "porcentaje" ? tb.porcentajeDe(p.nombre) : tb.montoDe(p.nombre)}
                      value={textos[p.clave] ?? (peso ? deCentesimas(peso) : "")}
                      onChange={(e) => {
                        setTextos((x) => ({ ...x, [p.clave]: e.target.value }));
                        poner(p.clave, aCentesimas(e.target.value));
                      }}
                    />
                  )}
                  {modo === "monto" ? null : <span className="bol-parte-m">{dinero(falta === 0 ? (partes!.get(p.clave) ?? []).reduce((s, x) => s + x.centimos, 0) : modo === "porcentaje" ? Math.round((total * peso) / 10_000) : 0)}</span>}
                </li>
              );
            })}
          </ul>
          {modo === "porciones" ? (
            <p className={falta ? "err" : "bol-nota"}>{falta ? tb.sinPorciones : tb.porPorcion(dinero(Math.round(total / porciones)), porciones)}</p>
          ) : (
            <p className={falta ? "err" : "bol-nota"} role="status">
              {falta > 0 ? tb.falta(enSuUnidad(falta)) : falta < 0 ? tb.sobra(enSuUnidad(-falta)) : tb.cuadra(dinero(total))}
            </p>
          )}
          {modo !== "porciones" && falta > 0 && hayVacios ? (
            <button
              type="button"
              className="chip bol-completar"
              onClick={() => {
                setTextos({});
                onCambio({ division: completarDivision(linea).division });
              }}
            >
              {tb.completar}
            </button>
          ) : null}
        </>
      ) : null}
    </div>
  );
}
