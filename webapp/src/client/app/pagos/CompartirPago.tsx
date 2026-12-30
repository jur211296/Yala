/**
 * «¿Es un gasto compartido?» en el formulario de un pago (PAGO-24), como la sección del editor de la app: con qué grupo, en qué moneda
 * y cómo se divide. Se escribe el total de la factura y aquí se ve lo que te toca, que es lo que suma en tus cuentas.
 */
import { useEffect, useId, useState } from "react";
import { texts } from "../../i18n";
import { tPagoForm as tl } from "../../i18n/areas/pagos-formulario";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { TIPOS_DE_REPARTO } from "../../../worker/repartoDePago";
import { getJson, type GrupoDetalle, type GruposLista } from "../api";
import { Campo, Campos, Interruptor, Segmentos } from "../formulario";
import { moneyCompleto } from "../format";
import { compartidoNuevo, partesEscritas, type CompartidoEscrito } from "./compartido";

const t = texts();

/** El grupo elegido, con sus miembros. `null` mientras llega; `"error"` si no se pudo leer. */
export function useGrupo(id: string | null): GrupoDetalle | null | "error" {
  const [g, setG] = useState<GrupoDetalle | null | "error">(null);
  useEffect(() => {
    setG(null);
    if (!id) return;
    let vivo = true;
    getJson<GrupoDetalle>(`/api/grupos/detalle?${new URLSearchParams({ id })}`).then(
      (r) => vivo && setG(r),
      () => vivo && setG("error"),
    );
    return () => {
      vivo = false;
    };
  }, [id]);
  return g;
}

export function CompartirPago({ activo, valor, total, onActivo, onChange }: { activo: boolean; valor: CompartidoEscrito | null; /** Lo que cuesta entero. */ total: number | null; onActivo: (v: boolean) => void; onChange: (v: CompartidoEscrito | null) => void }) {
  const [lista, setLista] = useState<GruposLista | null | "error">(null);
  const [elegido, setElegido] = useState<string | null>(valor?.grupo ?? null);
  const grupo = useGrupo(activo ? elegido : null);
  const uid = useId();
  useEffect(() => {
    if (!activo || lista) return;
    let vivo = true;
    getJson<GruposLista>("/api/grupos").then(
      (r) => vivo && setLista(r),
      () => vivo && setLista("error"),
    );
    return () => {
      vivo = false;
    };
  }, [activo, lista]);
  const g = grupo && grupo !== "error" ? grupo : null;
  // Un grupo recién elegido empieza entre todos y a partes iguales.
  useEffect(() => {
    if (g && valor?.grupo !== g.id) onChange(compartidoNuevo(g));
  }, [g, valor?.grupo, onChange]);

  const v = g && valor?.grupo === g.id ? valor : null;
  const partes = v && g ? partesEscritas(v, total, g.ordenReparto) : null;
  const yo = g?.miembros.find((m) => m.esTu)?.clave;
  const mia = partes ? (partes.get(yo ?? "") ?? 0) / 100 : null;
  const grupos = lista && lista !== "error" ? lista.grupos.filter((x) => !x.archivado || x.id === elegido) : [];
  const sufijo = v?.tipo === "percentage" ? "%" : null;

  return (
    <>
      <Campos>
        <Interruptor etiqueta={tl.compartir} nota={tl.compartirNota} valor={activo} onChange={onActivo} />
        {activo ? (
          <Campo etiqueta={tl.grupo} htmlFor={`${uid}-g`}>
            <select
              id={`${uid}-g`}
              value={elegido ?? ""}
              onChange={(e) => {
                setElegido(e.target.value || null);
                onChange(null);
              }}
            >
              <option value="">{lista === null ? t.cargando : "—"}</option>
              {grupos.map((x) => (
                <option key={x.id} value={x.id}>
                  {x.nombre}
                </option>
              ))}
            </select>
          </Campo>
        ) : null}
        {v && g ? (
          <>
            <Campo etiqueta={tl.moneda} htmlFor={`${uid}-m`}>
              {g.unaSolaMoneda ? (
                <b>{v.divisa}</b>
              ) : (
                <select id={`${uid}-m`} value={v.divisa} onChange={(e) => onChange({ ...v, divisa: e.target.value })}>
                  {[...new Set([v.divisa, ...g.divisas])].map((d) => (
                    <option key={d} value={d}>
                      {d}
                    </option>
                  ))}
                </select>
              )}
            </Campo>
            <Segmentos etiqueta={tl.division} valor={v.tipo} onChange={(tipo) => onChange({ ...v, tipo, valores: {} })} opciones={TIPOS_DE_REPARTO.map((x) => ({ v: x, texto: tv.tipos[x] }))} />
            <fieldset className="pag-entre">
              <legend>{tl.entreQuienes}</legend>
              {g.miembros.map((m) => {
                const si = v.participantes.includes(m.clave);
                const parte = partes?.get(m.clave);
                const nombre = m.esTu ? t.grp.tu : m.nombre || t.grp.sinNombre;
                return (
                  <div className="pag-quien" key={m.clave}>
                    <label>
                      <input type="checkbox" checked={si} onChange={() => onChange({ ...v, participantes: si ? v.participantes.filter((x) => x !== m.clave) : [...v.participantes, m.clave] })} />
                      <span>{nombre}</span>
                    </label>
                    {si && v.tipo !== "equal" ? (
                      <span className="pag-valor">
                        <input inputMode="decimal" value={v.valores[m.clave] ?? ""} placeholder="0" autoComplete="off" aria-label={`${nombre}: ${tv.tipos[v.tipo]}`} onChange={(e) => onChange({ ...v, valores: { ...v.valores, [m.clave]: e.target.value } })} />
                        {sufijo}
                      </span>
                    ) : null}
                    {v.tipo === "exact" ? null : <span className="amt-s">{si && parte !== undefined ? moneyCompleto(parte / 100, v.divisa) : ""}</span>}
                  </div>
                );
              })}
            </fieldset>
          </>
        ) : null}
      </Campos>
      {activo && lista && lista !== "error" && grupos.length === 0 ? <p className="fm-nota">{tl.sinGrupos}</p> : null}
      {activo && (grupo === "error" || lista === "error") ? (
        <p className="fm-error" role="alert">
          {t.app.noCargo}
        </p>
      ) : null}
      {v && partes && mia !== null ? (
        <p className="fm-nota" role="status">
          {tl.reparto(partes.size, tv.tipos[v.tipo], moneyCompleto(mia, v.divisa))}
        </p>
      ) : null}
    </>
  );
}
