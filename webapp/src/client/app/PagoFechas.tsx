/**
 * Lo que se hace con una fecha de un pago planificado (YAL-851), como en el detalle de la app: la etiqueta de arriba con «Ya lo pagué»
 * y «Saltar», la hoja de «Ya lo pagué» y la pregunta de «Ya no está pagado». El menú de cada fecha está en `pagos/MenuDeFecha.tsx`.
 *
 * Referencias de Mobbin: marcar una factura como pagada en Stripe (un pago nuevo o uno que ya estaba registrado), «Find matching
 * transaction» de Monarch (la lista para elegir el registro) y «Receive Payment» de Bonsai (el monto ya puesto).
 */
import { useEffect, useId, useRef, useState } from "react";
import { CheckCircle2, ChevronsRight, Trash2, X } from "lucide-react";
import type { ArribaDelDetalle, DetalleDePago, FechaDelDetalle, RegistroCandidato } from "../../worker/lecturas/pagos";
import { locale, texts } from "../i18n";
import { tApuntar } from "../i18n/areas/apuntar";
import { tCuentas } from "../i18n/areas/cuentas";
import { tMetas } from "../i18n/areas/metas";
import { tPagos as tp } from "../i18n/areas/pagos";
import { tPagoForm as tl } from "../i18n/areas/pagos-formulario";
import { tFechas as tx } from "../i18n/areas/pagos-fechas";
import { asociarAPago, deshacerPago, getJson, pagarFecha, soltarPago } from "./api";
import { Campo, Campos, numeroDe, textoDeFallo, useOpciones } from "./formulario";
import { moneyCompleto, named } from "./format";
import { Hoja } from "./Hoja";
import { fechaLarga } from "./PagosCalendario";
import "./pagos.css";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

/** Lo que se acaba de hacer, para el aviso con «Deshacer». */
export interface Hecho {
  texto: string;
  deshacer?: () => Promise<unknown>;
  /** A dónde lleva «Ver». */
  ver?: { texto: string; url: string };
}

// ─── Cómo se dicen las fechas ─────────────────────────────────────────────────────────────────────────────────

const conFormato = (o: Intl.DateTimeFormatOptions) => (dia: string) => new Intl.DateTimeFormat(locale(), { ...o, timeZone: "UTC" }).format(new Date(`${dia}T00:00:00Z`));
/** «15 de octubre». */
export const diaYMes = conFormato({ day: "numeric", month: "long" });
const MES_EN_MINUSCULA = new Set(["es", "pt", "fr", "it", "nl", "pl"]);
/** «diciembre», dentro de una frase: el mes suelto sale con mayúscula en algunos idiomas (`ScheduledPaymentDateText.monthName`). */
const mesSolo = (dia: string) => {
  const s = conFormato({ month: "long" })(dia);
  return MES_EN_MINUSCULA.has(locale().slice(0, 2)) ? s.charAt(0).toLocaleLowerCase(locale()) + s.slice(1) : s;
};
const mesYAnio = conFormato({ month: "long", year: "numeric" });
const alEmpezar = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

/** «Vence en 3 días · 18 de enero», «Vencido · 12 de enero», «Pausado» (`topPillText`). */
export function textoDeArriba(a: ArribaDelDetalle, ingreso: boolean): string {
  const con = (s: string) => (a.dia ? `${s} · ${diaYMes(a.dia)}` : s);
  switch (a.estado) {
    case "terminado":
      return tp.terminado;
    case "pausado":
      return tp.pausado;
    case "vencido":
      return con(tp.vencido);
    case "hoy":
      return tp.venceHoy;
    case "pagado":
      return con(ingreso ? tp.recibido : tp.pagado);
    case "saltado":
      return con(tp.saltado);
    case "proximo":
      return con(a.en_dias === 1 ? tx.venceManana : tx.venceEn(a.en_dias));
  }
}

/** Con el mes en curso hecho: «Enero de 2027 ya está pagado», «Saltaste enero de 2027» o «… ya está al día». */
export function textoDelMes(a: ArribaDelDetalle, hoy: string): string | null {
  if (!a.mes_hecho) return null;
  const mes = mesYAnio(hoy);
  return a.mes_hecho === "saltado" ? tx.mesSaltado(mes) : (a.mes_hecho === "pagado" ? tx.mesPagado : tx.mesAlDia)(alEmpezar(mes));
}

/** Los textos de las dos acciones: del mes en curso o, si ya está hecho, nombrando la que toca. */
export function textosDeAccion(a: ArribaDelDetalle, ingreso: boolean): { titulo: string | null; pagar: string; saltar: string; nota: string } {
  if (!a.nombrar || !a.dia) return { titulo: null, pagar: ingreso ? tx.yaRecibi : tx.yaPague, saltar: tx.saltarEsteMes, nota: tx.saltarNota };
  if (a.nombrar === "mes") {
    const mes = mesSolo(a.dia);
    return { titulo: tx.proximo(mesYAnio(a.dia)), pagar: (ingreso ? tx.yaRecibiMes : tx.yaPagueMes)(mes), saltar: tx.saltarMes(mes), nota: tx.saltarMesNota(mes) };
  }
  const dia = diaYMes(a.dia);
  return { titulo: tx.proximo(dia), pagar: (ingreso ? tx.yaRecibiDia : tx.yaPagueDia)(dia), saltar: tx.saltarDia(dia), nota: tx.saltarDiaNota(dia) };
}

// ─── Lo de arriba ─────────────────────────────────────────────────────────────────────────────────────────────

/** «Ya lo pagué» y «Saltar este mes», o «Reanudar» si está en pausa. Lo que ya se resolvió no ofrece nada. */
export function AccionesDeArriba({ d, ocupado, onPagar, onSaltar, onReanudar, onApuntar }: { d: DetalleDePago; ocupado: boolean; /** Uno que se comparte se apunta en su grupo. */ onApuntar?: () => void; onPagar: (dia: string) => void; onSaltar: (dia: string) => void; onReanudar: () => void }) {
  const a = d.arriba;
  const mes = textoDelMes(a, d.hoy);
  const x = textosDeAccion(a, d.movimiento === "ingreso");
  const abierta = a.estado === "vencido" || a.estado === "hoy" || a.estado === "proximo";
  return (
    <>
      {mes ? (
        <p className={`pdet-mes${a.mes_hecho === "saltado" ? " saltado" : ""}`}>
          {a.mes_hecho === "saltado" ? <ChevronsRight {...I} /> : <CheckCircle2 {...I} />}
          {mes}
        </p>
      ) : null}
      {d.de_grupo && !d.compartido ? (
        <p className="fade small">{tp.form.bloqueado}</p>
      ) : a.estado === "pausado" ? (
        <div className="pdet-acc">
          <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={onReanudar}>
            {tx.reanudar}
          </button>
          <p className="fade small">{tx.pausarNota}</p>
        </div>
      ) : d.compartido ? (
        abierta && a.dia && onApuntar ? (
          <div className="pdet-acc">
            {x.titulo ? <h3>{x.titulo}</h3> : null}
            <div>
              <button className="btn-p" type="button" disabled={ocupado} onClick={onApuntar}>
                {tl.apuntarEnGrupo}
              </button>
            </div>
          </div>
        ) : null
      ) : abierta && a.dia ? (
        <div className="pdet-acc">
          {x.titulo ? <h3>{x.titulo}</h3> : null}
          <div>
            <button className="btn-p" type="button" onClick={() => onPagar(a.dia!)}>
              {x.pagar}
            </button>
            {d.tipo === "unico" ? null : (
              <button className="btn-s" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => onSaltar(a.dia!)}>
                {x.saltar}
              </button>
            )}
          </div>
          {d.tipo === "unico" ? null : <p className="fade small">{x.nota}</p>}
        </div>
      ) : null}
    </>
  );
}

// ─── «Ya lo pagué» ────────────────────────────────────────────────────────────────────────────────────────────

/** `ahora`: «Pagar ahora», solo apuntarlo. */
export function HojaPagado({ d, dia, ahora, onCerrar, onHecho }: { d: DetalleDePago; dia: string; ahora: boolean; onCerrar: () => void; onHecho: (h: Hecho) => void }) {
  const ingreso = d.movimiento === "ingreso";
  const [monto, setMonto] = useState(d.importe.toFixed(2));
  const [cuenta, setCuenta] = useState("");
  const [sub, setSub] = useState("");
  const [candidatos, setCandidatos] = useState<RegistroCandidato[] | null | "error">(null);
  const [elegido, setElegido] = useState<RegistroCandidato | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const montoRef = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const uid = useId();
  const o = opciones && opciones !== "error" ? opciones : null;

  useEffect(() => {
    if (ahora) return;
    let vivo = true;
    getJson<{ registros: RegistroCandidato[] }>(`/api/pagos/candidatos?${new URLSearchParams({ id: d.id, dia })}`).then(
      (r) => vivo && setCandidatos(r.registros),
      () => vivo && setCandidatos("error"),
    );
    return () => {
      vivo = false;
    };
  }, [d.id, dia, ahora]);

  const hacer = async (f: () => Promise<Hecho>) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      onHecho(await f());
    } catch (err) {
      setError(textoDeFallo(err, { monto: tp.form.errores.monto, cuenta: tp.form.errores.cuenta }));
      setOcupado(false);
    }
  };
  const n = numeroDe(monto);
  const apuntar = () => {
    if (n === null || n <= 0) {
      setError(tp.form.errores.monto);
      montoRef.current?.focus();
      return;
    }
    if (d.sin_cuenta && !cuenta) return setError(tp.form.errores.cuenta);
    if (d.sin_subcategoria && !sub) return setError(tApuntar.noGuardado.subcategoria);
    void hacer(async () => {
      const r = await pagarFecha(d.id, dia, n, { ...(cuenta ? { cuenta } : {}), ...(sub ? { subcategoria: sub } : {}) });
      const cifra = moneyCompleto(n, d.divisa);
      const donde = d.sin_cuenta ? o?.cuentas.find((c) => c.id === cuenta)?.nombre : d.cuenta;
      return { texto: donde ? tx.apuntaste(cifra, named(donde)) : tx.apuntasteSinCuenta(cifra), deshacer: () => deshacerPago(r) };
    });
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={elegido ? undefined : apuntar} inicial={montoRef}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ahora ? tx.pagarAhoraTitulo(diaYMes(dia)) : ingreso ? tx.yaRecibi : tx.yaPague}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <div className="fm-form">
        <p className="pag-que">
          <b>{named(d.nombre)}</b>
          <span>{fechaLarga(dia)}</span>
        </p>
        <Campos titulo={ahora ? undefined : tx.apuntarAhora}>
          <Campo etiqueta={`${tp.form.monto} (${d.divisa})`} htmlFor={`${uid}-m`}>
            <input id={`${uid}-m`} ref={montoRef} inputMode="decimal" value={monto} placeholder="0.00" autoComplete="off" onChange={(e) => setMonto(e.target.value)} onFocus={(e) => e.target.select()} />
          </Campo>
          {d.sin_cuenta ? (
            <Campo etiqueta={tp.cuenta} htmlFor={`${uid}-c`}>
              <select id={`${uid}-c`} value={cuenta} onChange={(e) => setCuenta(e.target.value)}>
                <option value="">—</option>
                {(o?.cuentas ?? []).filter((c) => !c.archivada).map((c) => (
                  <option key={c.id} value={c.id}>
                    {named(c.nombre)}
                  </option>
                ))}
              </select>
            </Campo>
          ) : null}
          {d.sin_subcategoria ? (
            <Campo etiqueta={tp.form.subcategoria} htmlFor={`${uid}-s`}>
              <select id={`${uid}-s`} value={sub} onChange={(e) => setSub(e.target.value)}>
                <option value="">—</option>
                {(o?.categorias ?? []).filter((g) => g.es_ingreso === ingreso).map((g) => (
                  <optgroup key={g.id} label={named(g.nombre)}>
                    {g.subcategorias.filter((s) => !s.oculta).map((s) => (
                      <option key={s.id} value={s.id}>
                        {named(s.nombre)}
                      </option>
                    ))}
                  </optgroup>
                ))}
              </select>
            </Campo>
          ) : null}
        </Campos>
        {d.cuenta && !d.sin_cuenta ? <p className="fm-nota">{tx.apuntarNota(named(d.cuenta))}</p> : null}
        <button className="btn-p pag-apuntar" type="submit" disabled={ocupado || n === null || n <= 0 || elegido !== null} aria-busy={ocupado && !elegido}>
          <span className="amt-s">{tx.apuntar(moneyCompleto(n ?? 0, d.divisa))}</span>
        </button>
        {ahora ? null : (
          <section className="pag-ya" aria-label={tx.yaApunte}>
            <h3 className="fm-h">{tx.yaApunte}</h3>
            <p className="fm-nota">{tx.yaApunteNota}</p>
            {candidatos === null ? (
              <div aria-busy="true">
                <div className="skel" />
                <div className="skel" style={{ width: "70%" }} />
              </div>
            ) : candidatos === "error" ? (
              <p className="fm-nota">{t.app.noCargo}</p>
            ) : candidatos.length === 0 ? (
              <p className="fm-nota">{tx.sinCandidatos}</p>
            ) : (
              <ul className="pag-cand" aria-label={ingreso ? tx.tusIngresos : tx.tusGastos}>
                {candidatos.map((c) => (
                  <li key={c.id}>
                    <button type="button" aria-pressed={elegido?.id === c.id} disabled={ocupado} onClick={() => setElegido(elegido?.id === c.id ? null : c)}>
                      <span>
                        <b>{c.nota ?? named(c.categoria ?? d.nombre)}</b>
                        <small>{[diaYMes(c.dia), c.cuenta ? named(c.cuenta) : null].filter(Boolean).join(" · ")}</small>
                      </span>
                      <span className="amt-s">{moneyCompleto(c.importe, c.divisa)}</span>
                    </button>
                  </li>
                ))}
              </ul>
            )}
          </section>
        )}
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        {elegido ? (
          <div className="pag-conf" role="group" aria-label={tx.esEste(named(d.nombre))}>
            <b>{tx.esEste(named(d.nombre))}</b>
            <p>{tx.esEsteNota}</p>
            <div className="fm-acciones">
              <button className="btn-s" type="button" onClick={() => setElegido(null)}>
                {tCuentas.form.cancelar}
              </button>
              <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void hacer(async () => (await asociarAPago(d.id, dia, elegido.id), { texto: tMetas.form.movido }))}>
                {tx.siEsEste}
              </button>
            </div>
          </div>
        ) : null}
      </div>
    </Hoja>
  );
}

// ─── «Ya no está pagado» ──────────────────────────────────────────────────────────────────────────────────────

/** Qué hacer con el registro que la pagaba: borrarlo, dejarlo suelto o nada. */
export function PreguntaSoltar({ d, f, onCerrar, onHecho }: { d: DetalleDePago; f: FechaDelDetalle; onCerrar: () => void; onHecho: (h: Hecho) => void }) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const uid = useId();
  const con = f.pagado_con!;
  // Van todos los registros de ese pago de ese día: la cifra los suma.
  const suyos = d.registros.filter((r) => r.dia === con.dia && r.divisa === con.divisa);
  const cifra = moneyCompleto(suyos.length ? suyos.reduce((s, r) => s + r.importe, 0) : con.importe, con.divisa);
  const hacer = async (borrar: boolean) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await soltarPago(d.id, con.id!, borrar);
      onHecho({ texto: tMetas.form.movido });
    } catch (err) {
      setError(textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{d.movimiento === "ingreso" ? tx.queHacemosIngreso : tx.queHacemosGasto}</h2>
      </div>
      <div className="fm-form">
        <p className="pag-pregunta amt-s">{tx.queHacemosNota(cifra)}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="pag-opciones">
          <button className="btn-s" type="button" disabled={ocupado} onClick={() => void hacer(false)}>
            {tx.dejarSuelto}
          </button>
          <button className="btn-s danger" type="button" disabled={ocupado} onClick={() => void hacer(true)}>
            <Trash2 {...I} />
            {tx.borrarRegistro}
          </button>
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tCuentas.form.cancelar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
