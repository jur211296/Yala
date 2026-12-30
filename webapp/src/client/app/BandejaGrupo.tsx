/**
 * Completar un pendiente de grupo en la web (YAL-852), como las hojas de la app (`GroupExpenseAccountDraftSheet` y las demás):
 * - Pagaste tú: la cuenta, en la moneda del gasto, y la categoría si falta. O el registro que ya habías apuntado.
 * - Pagó otro: solo la categoría de tu parte.
 * - Un pago del grupo: la cuenta a la que entró o de la que salió.
 * - Cambió el monto de un pago que ya registraste: ajustarlo o dejarlo.
 *
 * El importe, la descripción y tu parte los manda el Worker, que los lee del grupo: aquí solo se elige.
 */
import { useCallback, useEffect, useState } from "react";
import { Check, Link2 } from "lucide-react";
import type { Borrador, OpcionesDeGrupo } from "../../worker/lecturas/bandeja";
import { texts } from "../i18n";
import { deArea } from "../i18n/areas/comun";
import { TEXTOS } from "../i18n/areas/bandeja";
import { tBandejaGrupos as tg } from "../i18n/areas/bandeja-grupos";
import { completarDeGrupo, enlazarDeGrupo, montoDeGrupo, motivoDeEscritura, opcionesDeGrupo, type Categoria, type Cuenta } from "./api";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import { gruposDe } from "./bandejaMotor";
import { moneyCompleto, shortDate } from "./format";

const t = texts();
const tb = deArea(TEXTOS);

/** La categoría con la que se abre: la del pendiente o, si no trae, la tuya que se llama como la del gasto en el grupo. */
export function categoriaInicial(o: Pick<OpcionesDeGrupo, "categoria" | "categoriaDelGrupo">, cats: readonly Categoria[] | null): string {
  const subs = gruposDe(cats, "gasto").flatMap((c) => c.subcategorias);
  if (o.categoria) return subs.some((s) => s.id.toLowerCase() === o.categoria) ? o.categoria : "";
  const nombre = o.categoriaDelGrupo?.trim().toLocaleLowerCase();
  const iguales = nombre ? subs.filter((s) => !s.oculta && s.nombre.trim().toLocaleLowerCase() === nombre) : [];
  return iguales.length === 1 ? iguales[0]!.id.toLowerCase() : "";
}

export function CompletarDeGrupo({
  b,
  cats,
  cuentas,
  textoDeFallo,
  onHecho,
}: {
  b: Borrador;
  cats: readonly Categoria[] | null;
  cuentas: readonly Cuenta[] | null;
  textoDeFallo: (err: unknown) => string;
  onHecho: (mensaje: string, resuelto: boolean) => void;
}) {
  const [o, setO] = useState<OpcionesDeGrupo | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [cuenta, setCuenta] = useState("");
  const [sub, setSub] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);

  const leer = useCallback(() => {
    setError(null);
    let vigente = true;
    opcionesDeGrupo(b.sync_id).then(
      (r) => vigente && setO(r),
      (err) => vigente && setError(textoDeFallo(err)),
    );
    return () => {
      vigente = false;
    };
  }, [b.sync_id]);
  useEffect(leer, [leer]);

  if (!o)
    return error ? (
      <div className="bd-bloque">
        <p className="err" role="alert">
          {error}
        </p>
        <button className="btn-s" type="button" onClick={leer}>
          {t.app.reintentar}
        </button>
      </div>
    ) : (
      <div className="bd-bloque" aria-busy="true">
        <div className="skel" style={{ width: "60%" }} />
        <div className="skel" />
      </div>
    );

  const dinero = (n: number) => moneyCompleto(Math.abs(n), o.divisa);
  const correr = async (fn: () => Promise<{ ya?: boolean }>, mensaje: string) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      const { ya } = await fn();
      onHecho(ya ? tg.yaEnTusCuentas : mensaje, true);
    } catch (err) {
      const m = motivoDeEscritura(err);
      if (m === "no_existe" || (m === "conflicto" && o.clase !== "change")) onHecho(textoDeFallo(err), true);
      else {
        // Algo cambió mientras se miraba: se enseña lo de ahora, y se decide otra vez.
        if (m === "cambio") opcionesDeGrupo(b.sync_id).then(setO, () => {});
        setError(m === "conflicto" ? tg.cambioPerdido : textoDeFallo(err));
      }
    } finally {
      setOcupado(false);
    }
  };
  const fallo = error ? (
    <p className="err" role="alert">
      {error}
    </p>
  ) : null;

  if (o.clase === "change") {
    const c = o.cambio;
    const donde = cuentas?.find((x) => x.id.toLowerCase() === c?.cuenta?.toLowerCase())?.nombre ?? "";
    const cifras = c ? ([dinero(c.antes), dinero(o.importe), donde, dinero(c.registrado)] as const) : null;
    return (
      <div className="bd-bloque bd-grupo">
        <h4>{tg.cambioMonto}</h4>
        <p>{!cifras ? tg.cambioPerdido : !o.persona ? tg.cambioSinNombre(o.grupo, ...cifras) : o.importe > 0 ? tg.cambioRecibido(o.persona, o.grupo, ...cifras) : tg.cambioEnviado(o.persona, o.grupo, ...cifras)}</p>
        {fallo}
        <div className="bd-acciones bd-largas">
          <button className="btn-s" type="button" disabled={ocupado} onClick={() => void correr(() => montoDeGrupo(b.sync_id, false, o.importe), tb.cambiosGuardados)}>
            {c ? tg.dejarEn(dinero(c.registrado)) : t.app.descartar}
          </button>
          {c ? (
            <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void correr(() => montoDeGrupo(b.sync_id, true, o.importe), tb.cambiosGuardados)}>
              {tg.ajustarA(dinero(o.importe))}
            </button>
          ) : null}
        </div>
      </div>
    );
  }

  if (o.yaRegistrado)
    return (
      <div className="bd-bloque bd-grupo">
        <p>{tg.yaEnTusCuentas}</p>
        {fallo}
        <div className="bd-acciones">
          <button className="btn-p" type="button" disabled={ocupado} onClick={() => void correr(() => completarDeGrupo(b.sync_id, {}), tg.yaEnTusCuentas)}>
            {t.app.descartar}
          </button>
        </div>
      </div>
    );

  const pideCuenta = o.clase !== "classify";
  const elegida = sub ?? categoriaInicial(o, cats);
  const listo = (!pideCuenta || !!cuenta) && (!o.pideCategoria || !!elegida);
  const id = `bdg-${b.sync_id}`;
  return (
    <form
      className="bd-form bd-grupo"
      aria-labelledby={`${id}-t`}
      onSubmit={(e) => {
        e.preventDefault();
        if (listo) void correr(() => completarDeGrupo(b.sync_id, { visto: o.importe, ...(pideCuenta ? { cuenta } : {}), ...(o.pideCategoria ? { subcategoria: elegida } : {}) }), tb.aprobado);
      }}
    >
      <div className="bd-bloque">
        <h4 id={`${id}-t`}>{!pideCuenta ? tg.eligeCategoria : o.pideCategoria ? tg.eligeAmbas : tg.eligeCuenta}</h4>
        <p>{tg.vieneDe(o.grupo)}</p>
        {o.tuParte !== null ? <p className="bd-pista">{t.grp.tuParte(dinero(o.tuParte))}</p> : null}
      </div>
      {o.candidatos.length ? (
        <div className="bd-bloque bd-apuntado" role="group" aria-labelledby={`${id}-ya`}>
          <h4 id={`${id}-ya`}>{tg.yaApuntado}</h4>
          <p className="bd-pista">{tg.yaApuntadoNota}</p>
          {o.candidatos.map((c) => (
            <button key={c.id} type="button" className="bd-cand" disabled={ocupado} onClick={() => void correr(() => enlazarDeGrupo(b.sync_id, c.id, o.importe), tb.aprobado)}>
              <Link2 aria-hidden={true} focusable={false} />
              <span className="fila-t">
                <b>{c.nota ?? tb.sinDescripcion}</b>
                <span>{[cuentas?.find((x) => x.id.toLowerCase() === c.cuenta)?.nombre, shortDate(`${c.dia}T12:00:00`)].filter(Boolean).join(" · ")}</span>
              </span>
              <span className="amt">{moneyCompleto(Math.abs(c.importe), o.divisa)}</span>
            </button>
          ))}
        </div>
      ) : null}
      <div className="bd-campos">
        {pideCuenta ? (
          <label className="bd-campo" htmlFor={`${id}-cuenta`}>
            <span>{o.importe > 0 ? tg.cuentaDestino : tg.cuentaOrigen}</span>
            <select id={`${id}-cuenta`} value={cuenta} onChange={(e) => setCuenta(e.target.value)} disabled={!o.cuentas.length}>
              <option value="">—</option>
              {o.cuentas.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.nombre}
                </option>
              ))}
            </select>
          </label>
        ) : null}
        {o.pideCategoria ? (
          <div className="bd-campo bd-campo-cat">
            <span>{tb.categoria}</span>
            <SelectorCategoria grupos={gruposDe(cats, "gasto")} valor={elegida} onCambio={setSub} deshabilitado={cats === null} />
          </div>
        ) : null}
      </div>
      {pideCuenta && !o.cuentas.length ? <p className="bd-pista">{tg.sinCuentasEn(o.divisa)}</p> : null}
      {fallo}
      <div className="bd-acciones">
        <button className="btn-p" type="submit" disabled={!listo || ocupado} aria-busy={ocupado}>
          <Check aria-hidden={true} focusable={false} />
          {tg.finalizar}
        </button>
      </div>
    </form>
  );
}
