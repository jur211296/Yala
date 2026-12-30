/**
 * «Partir tu parte» de un gasto de grupo (`GroupSplitLinesSheet` y `GroupSplitLinesCard` de la app): tu parte en líneas, cada una un
 * gasto con su categoría o una recarga a una cuenta tuya. «Guardar» espera a que cuadren. En la web cada línea se edita en su
 * sitio, sin abrir otra hoja encima. Las reglas y lo que se guarda, en `worker/recetaDeTuParte.ts` y `worker/partirTuParte.ts`.
 */
import { useEffect, useMemo, useState } from "react";
import { Check, ChevronDown, CircleAlert, CreditCard, Plus, Scissors, Trash2, X } from "lucide-react";
import { falta, lineaCompleta, LINEAS_MAX, sePuedeGuardar, type Linea, type ParaPartir } from "../../../worker/recetaDeTuParte";
import { texts } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tAcciones as ta } from "../../i18n/areas/registros-acciones";
import { SelectorCategoria } from "../apuntar/SelectorCategoria";
import { ApiError, getJson, motivoDeEscritura, partirTuParte, verPartir, type GrupoDetalle, type OpcionesRegistros } from "../api";
import { moneyCompleto, moneyParts } from "../format";
import { Hoja } from "../Hoja";
import { importeDeLaCuenta } from "../importe";
import { MontoCompleto } from "../Monto";
import "../apuntar/apuntar.css";
import "./acciones.css";

const t = texts();

/** Lo leído de cada registro de grupo en esta visita, y con qué refresco. */
const leidos = new Map<string, { v: ParaPartir | null; refresco: number }>();

/** Si se puede partir tu parte de este registro. `null`: no, o aún no se sabe. Solo se pregunta en lo de un grupo. */
export function usePartir(id: string, deGrupo: boolean, refresco: number): ParaPartir | null {
  const [, setVersion] = useState(0);
  useEffect(() => {
    if (!deGrupo || leidos.get(id)?.refresco === refresco) return;
    let vigente = true;
    verPartir(id).then(
      (v) => {
        leidos.set(id, { v, refresco });
        if (vigente) setVersion((n) => n + 1);
      },
      (err: unknown) => {
        // La nube aún no lo tiene (409) o no es de los que se parten: no se ofrece. Otro fallo se vuelve a preguntar al volver.
        if (err instanceof ApiError && err.status < 500) leidos.set(id, { v: null, refresco });
      },
    );
    return () => {
      vigente = false;
    };
  }, [id, deGrupo, refresco]);
  return deGrupo ? (leidos.get(id)?.v ?? null) : null;
}

/** Una línea mientras se escribe: el monto es lo escrito, y la categoría y la cuenta se recuerdan al cambiar de tipo. */
interface Escrita {
  id: string;
  tipo: Linea["tipo"];
  monto: string;
  subcategoria: string;
  cuenta: string;
}
const texto = (n: number) => (Number.isInteger(n) ? String(n) : n.toFixed(2));
const escrita = (l: Linea): Escrita => ({ id: l.id, tipo: l.tipo, monto: texto(l.importe), subcategoria: l.subcategoria ?? "", cuenta: l.cuenta ?? "" });
const lineaDe = (e: Escrita): Linea => ({ id: e.id, tipo: e.tipo, importe: importeDeLaCuenta(e.monto) ?? 0, subcategoria: e.tipo === "gasto" ? e.subcategoria || null : null, cuenta: e.tipo === "recarga" ? e.cuenta || null : null });

export function PartirTuParte({ p, opciones, onClose, onHecho }: { p: ParaPartir; opciones: OpcionesRegistros | null; onClose: () => void; onHecho: () => void }) {
  const [lineas, setLineas] = useState<Escrita[]>(() => p.lineas.map(escrita));
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [pagador, setPagador] = useState<string | null>(null);
  // Quién pagó, para «Debes S/ 510 a Pía». Si no llega, el resumen no lo dice.
  useEffect(() => {
    if (p.pagasteTu || !p.grupo) return;
    let vigente = true;
    getJson<Pick<GrupoDetalle, "gastos">>(`/api/grupos/detalle?${new URLSearchParams({ id: p.grupo })}`).then(
      (g) => {
        const quien = g.gastos.find((x) => x.id.toLowerCase() === p.gasto)?.pagadoPor;
        if (vigente && quien && quien !== "__deleted_user__") setPagador(quien);
      },
      () => undefined,
    );
    return () => {
      vigente = false;
    };
  }, [p]);

  const grupos = useMemo(() => (opciones?.categorias ?? []).filter((c) => !c.oculta && !c.es_ingreso && c.subcategorias.some((s) => !s.oculta)), [opciones]);
  const dinero = (n: number) => moneyCompleto(n, p.divisa);
  const simbolo = (moneyParts(1, p.divisa)?.antes || p.divisa).trim();
  const listas = lineas.map(lineaDe);
  const resto = falta(listas, p.parte, p.divisa);
  const listo = sePuedeGuardar(listas, p);
  const cambiar = (id: string, c: Partial<Escrita>) => {
    setLineas((ls) => ls.map((l) => (l.id === id ? { ...l, ...c } : l)));
    setError(null);
  };
  const anadir = () => setLineas((ls) => [...ls, { id: crypto.randomUUID().toUpperCase(), tipo: "gasto", monto: resto > 0 ? texto(resto) : "", subcategoria: "", cuenta: "" }]);
  const cuenta = (id: string | null) => p.destinos.find((d) => d.id === id)?.nombre ?? null;
  const resumen = [
    ...(pagador ? [ta.debes(dinero(p.parte), pagador)] : []),
    ...listas.filter((l) => l.tipo === "recarga" && lineaCompleta(l, p.divisa, p.destinos)).map((l) => ta.sube(cuenta(l.cuenta)!, dinero(l.importe))),
  ].join(" · ");

  const guardar = async () => {
    if (guardando) return;
    if (!listo) return setError(ta.noCuadra);
    setGuardando(true);
    setError(null);
    try {
      await partirTuParte(p.id, listas);
      onHecho();
    } catch (err) {
      const motivo = motivoDeEscritura(err).replace(/^campo:/, "");
      setError(motivo === "lineas" ? ta.noCuadra : ((tApuntar.noGuardado as Record<string, string>)[motivo] ?? tApuntar.noGuardado.otro));
      setGuardando(false);
    }
  };

  return (
    <Hoja className="nr partir" etiquetadaPor="partir-t" onClose={onClose} onSubmit={() => void guardar()}>
      <div className="nr-h">
        <h2 id="partir-t">{ta.partirTuParte}</h2>
        <button className="ib" type="button" onClick={onClose} aria-label={t.app.cancelar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="det-top">
        <b>{p.nombre || "—"}</b>
        <MontoCompleto importe={p.total} divisa={p.divisa} className="amt det-amt" />
      </div>
      <div className="partir-cab">
        <h3 className="nr-tapa">{ta.tuParteDe(dinero(p.parte))}</h3>
        <span className={`partir-cuadre${resto === 0 ? " si" : ""}`} role="status">
          {resto === 0 ? <Check size={16} aria-hidden={true} focusable={false} /> : <CircleAlert size={16} aria-hidden={true} focusable={false} />}
          <span className={resto === 0 ? undefined : "nr-tapa"}>{resto === 0 ? ta.cuadra : resto > 0 ? ta.faltan(dinero(resto)) : ta.sobran(dinero(-resto))}</span>
        </span>
      </div>

      <ol className="partir-lineas">
        {lineas.map((l, i) => {
          const noSirve = l.tipo === "recarga" && l.cuenta !== "" && !cuenta(l.cuenta);
          return (
            <li key={l.id}>
              <div className="partir-fila">
                <div className="nr-tipo" role="group" aria-label={ta.tipoDeLinea}>
                  <button type="button" aria-pressed={l.tipo === "gasto"} onClick={() => cambiar(l.id, { tipo: "gasto" })}>
                    {t.app.gasto}
                  </button>
                  <button type="button" aria-pressed={l.tipo === "recarga"} onClick={() => cambiar(l.id, { tipo: "recarga" })}>
                    {ta.recarga}
                  </button>
                </div>
                <label className="partir-monto">
                  <span aria-hidden="true">{simbolo}</span>
                  <input className="nr-tapa" inputMode="decimal" autoComplete="off" aria-label={`${t.app.importe} ${i + 1}`} placeholder="0.00" value={l.monto} maxLength={20} onChange={(e) => cambiar(l.id, { monto: e.target.value })} />
                </label>
                {lineas.length > 1 ? (
                  <button className="ib" type="button" aria-label={`${ta.eliminarLinea} ${i + 1}`} title={ta.eliminarLinea} onClick={() => setLineas((ls) => ls.filter((x) => x.id !== l.id))}>
                    <Trash2 aria-hidden={true} focusable={false} />
                  </button>
                ) : null}
              </div>
              {l.tipo === "gasto" ? (
                <div className="nr-sug">
                  <SelectorCategoria grupos={grupos} valor={l.subcategoria} onCambio={(id) => cambiar(l.id, { subcategoria: id })} deshabilitado={opciones === null} vacio={ta.eligeCategoria} falta={error !== null && !l.subcategoria} />
                </div>
              ) : (
                <>
                  <label className={`cap-sel${cuenta(l.cuenta) ? " on" : ""}`}>
                    <CreditCard aria-hidden={true} focusable={false} />
                    <select aria-label={ta.eligeCuenta} value={cuenta(l.cuenta) ? l.cuenta : ""} onChange={(e) => cambiar(l.id, { cuenta: e.target.value })}>
                      <option value="">{ta.eligeCuenta}</option>
                      {p.destinos.map((d) => (
                        <option key={d.id} value={d.id}>
                          {d.nombre}
                        </option>
                      ))}
                    </select>
                    <ChevronDown aria-hidden={true} focusable={false} />
                  </label>
                  <p className={noSirve ? "err" : "nr-pista"}>{noSirve ? ta.cuentaNoSirve : cuenta(l.cuenta) ? ta.pasaACuenta(cuenta(l.cuenta)!) : ta.pasaAUna}</p>
                </>
              )}
            </li>
          );
        })}
      </ol>
      {lineas.length < LINEAS_MAX ? (
        <button className="btn-s partir-mas" type="button" onClick={anadir}>
          <Plus aria-hidden={true} focusable={false} />
          {ta.anadirLinea}
        </button>
      ) : null}
      {resumen ? <p className="nr-pista partir-resumen nr-tapa">{resumen}</p> : null}
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <button className="btn-p nr-enviar" type="submit" disabled={guardando || !listo} aria-busy={guardando}>
        <Scissors aria-hidden={true} focusable={false} />
        {guardando ? tApuntar.guardando : tApuntar.guardar}
      </button>
    </Hoja>
  );
}
