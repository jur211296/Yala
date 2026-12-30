/**
 * «Gastos no considerados» e «Ingresos no considerados» de un mes (EST-65, `CashFlowOthersSheet` del iPhone): por categoría y
 * subcategoría, con «+» para agregarla al plan y, en un mes que viene, «Considerar a futuro» en cada gasto fijo.
 */
import { useId, type ReactNode } from "react";
import { Plus } from "lucide-react";
import { tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tFlujo as tf } from "../../i18n/areas/flujo";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import { tReportes as tr } from "../../i18n/areas/reportes";
import type { FijoDeOtros, FilaOtros, MesDelFlujo, PartidaDeOtros } from "../../../worker/lecturas/flujo";
import { round2 } from "../../../../../shared-core/src/logic/types";
import { postJson } from "../api";
import { Interruptor } from "../formulario";
import { Hoja } from "../Hoja";
import { Monto } from "../Monto";
import { Cabeza, Fallo, useEnvio } from "../Ventas";
import { conHuecos, Dinero, Disco, nombreDelMes } from "./piezas";
import "./plan.css";

const o = tp.otros;
/** Los meses completos que hacen falta para distinguir lo que se repite. */
const MESES_MINIMOS = 3;

export const totalDePartida = (p: PartidaDeOtros) => round2(p.real + p.programado + p.proyectado);

/** Las partidas por su categoría, de mayor a menor. */
export function porCategoria(partidas: readonly PartidaDeOtros[]): { nombre: string | null; partidas: PartidaDeOtros[]; total: number }[] {
  const grupos = new Map<string | null, PartidaDeOtros[]>();
  for (const p of partidas) grupos.set(p.categoria, [...(grupos.get(p.categoria) ?? []), p]);
  return [...grupos].map(([nombre, suyas]) => ({ nombre, partidas: suyas, total: round2(suyas.reduce((a, p) => a + totalDePartida(p), 0)) })).sort((a, b) => b.total - a.total);
}

function Partida({ p, futuro, divisa, ocupado, onAgregar, onConsiderar }: { p: PartidaDeOtros; futuro: boolean; divisa: string; ocupado: boolean; onAgregar: () => void; onConsiderar: (f: FijoDeOtros, si: boolean) => void }) {
  const nombre = p.tipo === "madre" ? tl.sinSub : (p.nombre ?? tr.sinCategoria);
  const fijo = p.fijos[0];
  const datos: ReactNode[] = [];
  if (p.tipo === "madre" && p.categoria) datos.push(conTexto(o.madre, p.categoria));
  if (fijo) datos.push(futuro && !fijo.considerado ? o.noConsiderado : fijo.dia === null ? conTexto(o.cadaMes, fijo.vistos, fijo.de) : conTexto(o.cadaMesDia, fijo.dia, fijo.vistos, fijo.de));
  if (p.aislado > 0.005) datos.push(o.aislado);
  if (p.programado > 0.005) datos.push(conHuecos(o.programado, <Dinero importe={p.programado} divisa={divisa} />));
  return (
    <li className="flu-otra">
      <div>
        <span className="flu-tx">
          <b>{nombre}</b>
          <small>
            {datos.map((d, i) => (
              <span key={i}>
                {i ? " · " : ""}
                {d}
              </span>
            ))}
          </small>
        </span>
        <Monto importe={totalDePartida(p)} divisa={divisa} className="amt-s" />
        {p.ref ? (
          <button type="button" className="ib" disabled={ocupado} aria-label={conTexto(o.agregar, nombre)} onClick={onAgregar}>
            <Plus aria-hidden={true} focusable={false} />
          </button>
        ) : (
          <span className="flu-hueco" />
        )}
      </div>
      {futuro ? p.fijos.map((f) => <Interruptor key={f.clave} etiqueta={p.fijos.length === 1 ? o.considerar : `${o.considerar} · ${f.comercio ?? nombre}`} valor={f.considerado} disabled={ocupado} onChange={(si) => onConsiderar(f, si)} />) : null}
    </li>
  );
}

export function HojaOtros({ m, lado, divisa, hoy, onCambio, onCerrar }: { m: MesDelFlujo; lado: "ingresos" | "gastos"; divisa: string; hoy: string; onCambio: () => void; onCerrar: () => void }) {
  const uid = useId();
  const { error, ocupado, enviar } = useEnvio({});
  const fila: FilaOtros | null = m[`otros_${lado}`];
  const de = lado === "gastos" ? "gasto" : "ingreso";
  const futuro = m.tipo === "estimado";
  const hacer = (ruta: string, cuerpo: object) =>
    void enviar(async () => {
      await postJson(ruta, cuerpo);
      onCambio();
    });
  const grupos = porCategoria(fila?.partidas ?? []);
  return (
    <Hoja className="fm-hoja" etiquetadaPor={uid} onClose={onCerrar}>
      <Cabeza id={uid} titulo={lado === "gastos" ? tf.otros : tl.otrosIngresos} onCerrar={onCerrar} />
      <div className="fm-form">
        <p className="flu-limite">
          <span>{conTexto(o.total, nombreDelMes(m.mes, hoy))}</span>
          <Monto importe={round2((fila?.real ?? 0) + (fila?.falta ?? 0))} divisa={divisa} tam="media" className="amt-s" />
        </p>
        <p className="flu-sub">{futuro ? o.futuro[de] : o.texto[de]}</p>
        <Fallo texto={error} />
        {grupos.length === 0 && futuro ? <p className="flu-sub">{o.futuroVacio[de]}</p> : null}
        {grupos.map((g) => (
          <section key={g.nombre ?? ""} className="flu-otros">
            <h3>
              <Disco de={g.partidas[0]!} chico />
              <span>{g.nombre ?? tr.sinCategoria}</span>
              <Monto importe={g.total} divisa={divisa} className="amt-s" />
            </h3>
            <ul>
              {g.partidas.map((p) => (
                <Partida
                  key={p.id}
                  p={p}
                  futuro={futuro}
                  divisa={divisa}
                  ocupado={ocupado}
                  onAgregar={() => hacer("/api/flujo-de-caja/linea/agregar", { [p.tipo === "subcategoria" ? "subcategoria" : "categoria"]: p.ref, metodo: "average6m" })}
                  onConsiderar={(f, si) => hacer("/api/flujo-de-caja/considerar", { clave: f.clave, si })}
                />
              ))}
            </ul>
          </section>
        ))}
        {fila && fila.variable > 0.005 ? (
          <p className="flu-limite">
            <span>{o.variable}</span>
            <Monto importe={fila.variable} divisa={divisa} className="amt-s" />
          </p>
        ) : null}
        {fila && !fila.detecta && m.tipo !== "real" ? <p className="flu-sub">{conTexto(o.historiaCorta, MESES_MINIMOS)}</p> : null}
        {futuro ? null : <p className="flu-sub">{o.pista[de]}</p>}
      </div>
    </Hoja>
  );
}
