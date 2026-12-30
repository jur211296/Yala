/**
 * Lo que se hace con el dinero de las metas, además de agregar y retirar (YAL-851), con las hojas de `MetaHojas.swift` de la app:
 *
 * - `HojaUsar`: un gasto pagado con la meta. La meta baja y el gasto no cuenta en el presupuesto.
 * - `HojaSalio`: «¿De qué meta salen?», cuando una cuenta bajó más de lo que tenía sin asignar.
 * - `HojaCuentaDeMetas`: la TREA de la cuenta, si es un depósito a plazo, el interés que daría y registrar el que pagó el banco.
 * - `ParaEmpezar`: al crear una meta, lo que aparta de lo que ya hay en cada cuenta.
 *
 * Referencia de Mobbin: la hoja corta de Bonsai («Receive Payment»), con el monto arriba y lo que pasará debajo.
 */
import { NOTA_MAX } from "../../worker/topes";
import { useId, useRef, useState } from "react";
import { X } from "lucide-react";
import { interesDelMes, interesHastaVencer } from "../../worker/lecturas/metasCalculo";
import type { CuentaDeMetas, MetaLeida, Metas } from "../../worker/lecturas/metas";
import { locale, texts } from "../i18n";
import { tCuentas } from "../i18n/areas/cuentas";
import { tDinero as td } from "../i18n/areas/metas-dinero";
import { tMetas as tm } from "../i18n/areas/metas";
import { guardarTasa, registrarInteres, salioDeMeta, usarMeta, type DisponibleEnCuenta } from "./api";
import { Campo, Campos, Interruptor, numeroDe, textoDeFallo, useOpciones } from "./formulario";
import { moneyCompleto, named } from "./format";
import { Hoja } from "./Hoja";
import "./metas.css";
import "./pagos.css";

const t = texts();
const tf = tm.form;
const tcf = tCuentas.form;
const I = { "aria-hidden": true, focusable: false } as const;

const centimos = (v: number) => Math.round(v * 100);
/** «30 de junio de 2027». */
const diaLargo = (d: string) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(`${d}T00:00:00Z`));

function Cabeza({ id, titulo, onCerrar }: { id: string; titulo: string; onCerrar: () => void }) {
  return (
    <div className="det-h">
      <h2 id={id}>{titulo}</h2>
      <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
        <X {...I} />
      </button>
    </div>
  );
}

function Fallo({ texto }: { texto: string | null }) {
  return texto ? (
    <p className="fm-error" role="alert">
      {texto}
    </p>
  ) : null;
}

/** Guardar de una hoja: una vez, con su error en la hoja. Con `sigue`, la hoja se queda abierta. */
function useGuardar(propios: Readonly<Record<string, string>>) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const guardar = async (f: () => Promise<void>) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await f();
    } catch (err) {
      setError(textoDeFallo(err, propios));
    } finally {
      setOcupado(false);
    }
  };
  return { ocupado, error, setError, guardar };
}

// ─── Usar ─────────────────────────────────────────────────────────────────────────────────────────────────────

export function HojaUsar({ m, hoy, onCerrar, onHecho }: { m: MetaLeida; hoy: string; onCerrar: () => void; onHecho: () => void }) {
  const cuentas = m.por_cuenta.filter((c) => c.nombre !== null && c.monto > 0);
  const [cuenta, setCuenta] = useState(cuentas[0]?.id ?? "");
  const [monto, setMonto] = useState("");
  const [nota, setNota] = useState("");
  const [sub, setSub] = useState("");
  const [fecha, setFecha] = useState(hoy);
  const { ocupado, error, setError, guardar } = useGuardar({ importe: tf.errores.monto, monto_tope: tf.errores.monto_tope });
  const montoRef = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const uid = useId();
  const elegida = cuentas.find((c) => c.id === cuenta);
  const divisa = elegida?.divisa ?? m.divisa;
  const tope = elegida?.monto ?? 0;
  const n = numeroDe(monto);
  const excede = n !== null && centimos(n) > centimos(tope);

  const enviar = () => {
    if (n === null || n <= 0) {
      montoRef.current?.focus();
      return setError(tf.errores.monto);
    }
    if (excede) return setError(tf.errores.monto_tope);
    void guardar(async () => {
      await usarMeta(m.id, { cuenta, importe: n, fecha, ...(nota.trim() ? { nota: nota.trim() } : {}), ...(sub ? { subcategoria: sub } : {}) });
      onHecho();
    });
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={enviar} inicial={montoRef}>
      <Cabeza id={`${uid}-t`} titulo={td.usarTitulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <div className="fm-cab">
          <b>{named(m.nombre)}</b>
        </div>
        <Campos>
          <Campo etiqueta={`${tm.moveAmount} (${divisa})`} htmlFor={`${uid}-m`}>
            <input id={`${uid}-m`} ref={montoRef} inputMode="decimal" value={monto} placeholder="0.00" autoComplete="off" aria-invalid={excede} aria-describedby={`${uid}-d`} onChange={(e) => setMonto(e.target.value)} />
          </Campo>
          <Campo etiqueta={td.descripcion} htmlFor={`${uid}-n`}>
            <input id={`${uid}-n`} value={nota} maxLength={NOTA_MAX} placeholder={td.descripcionEj} autoComplete="off" onChange={(e) => setNota(e.target.value)} />
          </Campo>
          <Campo etiqueta={tm.moveAccount} htmlFor={`${uid}-c`}>
            <select id={`${uid}-c`} value={cuenta} onChange={(e) => setCuenta(e.target.value)}>
              {cuentas.map((c) => (
                <option key={c.id} value={c.id}>
                  {named(c.nombre)}
                </option>
              ))}
            </select>
          </Campo>
          <Campo etiqueta={td.categoria} htmlFor={`${uid}-s`}>
            <select id={`${uid}-s`} value={sub} onChange={(e) => setSub(e.target.value)}>
              <option value="">{td.sinCategoria}</option>
              {(opciones && opciones !== "error" ? opciones.categorias : [])
                .filter((g) => !g.es_ingreso)
                .map((g) => (
                  <optgroup key={g.id} label={named(g.nombre)}>
                    {g.subcategorias.filter((x) => !x.oculta).map((x) => (
                      <option key={x.id} value={x.id}>
                        {named(x.nombre)}
                      </option>
                    ))}
                  </optgroup>
                ))}
            </select>
          </Campo>
          <Campo etiqueta={td.fecha} htmlFor={`${uid}-f`}>
            <input id={`${uid}-f`} type="date" value={fecha} max={hoy} required onChange={(e) => setFecha(e.target.value)} />
          </Campo>
        </Campos>
        <p className={`fm-nota amt-s${excede ? " met-excede" : ""}`} id={`${uid}-d`}>
          {tf.disponible(moneyCompleto(tope, divisa))}
        </p>
        <p className="fm-nota">{td.usarNota}</p>
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tcf.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado || !cuenta || excede} aria-busy={ocupado}>
            {ocupado ? tcf.guardando : tm.actionUse}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

// ─── ¿De qué meta salen? ──────────────────────────────────────────────────────────────────────────────────────

/** Se toca la meta de la que salió. Si tenía menos de lo que falta, `onHecho` vuelve a leer y la hoja sigue con el resto. */
export function HojaSalio({ d, onCerrar, onHecho }: { d: Metas; onCerrar: () => void; onHecho: (queda: boolean) => void }) {
  const baja = d.baja;
  const { ocupado, error, guardar } = useGuardar({});
  const uid = useId();
  const tiene = (m: MetaLeida) => m.por_cuenta.find((c) => c.id === baja?.cuenta)?.monto ?? 0;
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <Cabeza id={`${uid}-t`} titulo={baja ? td.deCualTitulo(moneyCompleto(baja.faltan, baja.divisa)) : td.deCual} onCerrar={onCerrar} />
      <div className="fm-form">
        {baja ? (
          <>
            <ul className="pag-cand" aria-busy={ocupado}>
              {d.metas
                .filter((m) => tiene(m) > 0)
                .map((m) => (
                  <li key={m.id}>
                    <button
                      type="button"
                      disabled={ocupado}
                      onClick={() =>
                        void guardar(async () => {
                          await salioDeMeta(m.id, baja.cuenta);
                          onHecho(centimos(tiene(m)) < centimos(baja.faltan));
                        })
                      }
                    >
                      <b>{named(m.nombre)}</b>
                      <small className="amt-s">{td.tieneAqui(moneyCompleto(tiene(m), baja.divisa))}</small>
                    </button>
                  </li>
                ))}
            </ul>
            <p className="fm-nota">{td.deCualNota}</p>
          </>
        ) : (
          <p className="fm-nota">{tf.movido}</p>
        )}
        <Fallo texto={error} />
      </div>
    </Hoja>
  );
}

// ─── El interés de una cuenta ─────────────────────────────────────────────────────────────────────────────────

/** La TREA escrita en %, como fracción; vacía, sin TREA. `undefined` si no vale. */
export function treaDe(texto: string): number | null | undefined {
  if (texto.trim() === "") return null;
  const v = numeroDe(texto);
  if (v === null || v > 1000) return undefined;
  return v > 0 ? Math.round(v * 100) / 10_000 : null;
}

const porCiento = (trea: number | null) => (trea ? String(Math.round(trea * 10_000) / 100) : "");

export function HojaCuentaDeMetas({ c, hoy, onCerrar, onGuardado, onInteres }: { c: CuentaDeMetas; hoy: string; onCerrar: () => void; onGuardado: () => void; onInteres: () => void }) {
  const [texto, setTexto] = useState(porCiento(c.trea));
  const [plazo, setPlazo] = useState(c.vence !== null);
  // Como la app: un plazo nuevo vence dentro de seis meses.
  const [vence, setVence] = useState(() => {
    if (c.vence) return c.vence;
    const d = new Date(`${hoy}T00:00:00Z`);
    d.setUTCMonth(d.getUTCMonth() + 6);
    return d.toISOString().slice(0, 10);
  });
  const [interes, setInteres] = useState("");
  const { ocupado, error, setError, guardar } = useGuardar({ trea: td.treaMal, importe: tf.errores.monto });
  const treaRef = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  const trea = treaDe(texto);
  const saldo = centimos(c.saldo);
  const n = numeroDe(interes);
  const cifra = (v: number) => moneyCompleto(v / 100, c.divisa);

  const enviar = () => {
    if (trea === undefined) {
      treaRef.current?.focus();
      return setError(td.treaMal);
    }
    void guardar(async () => {
      await guardarTasa(c.id, trea, plazo && vence ? vence : null);
      onGuardado();
    });
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={enviar} inicial={treaRef}>
      <Cabeza id={`${uid}-t`} titulo={named(c.nombre)} onCerrar={onCerrar} />
      <div className="fm-form">
        <Campos titulo={td.interesTitulo}>
          <Campo etiqueta={td.trea} htmlFor={`${uid}-r`}>
            <input id={`${uid}-r`} ref={treaRef} inputMode="decimal" value={texto} placeholder="0" autoComplete="off" aria-invalid={trea === undefined} onChange={(e) => setTexto(e.target.value)} />
          </Campo>
          <Interruptor etiqueta={td.plazo} valor={plazo} onChange={setPlazo} />
          {plazo ? (
            <Campo etiqueta={td.vence} htmlFor={`${uid}-v`}>
              <input id={`${uid}-v`} type="date" value={vence} min={hoy} required onChange={(e) => setVence(e.target.value)} />
            </Campo>
          ) : null}
        </Campos>
        {trea ? (
          <p className="fm-nota amt-s">
            {td.proyectado(cifra(interesDelMes(saldo, trea)))}
            {plazo && vence ? (
              <>
                <br />
                {td.hastaVencer(cifra(interesHastaVencer(saldo, trea, Date.parse(`${hoy}T12:00:00Z`), Date.parse(`${vence}T12:00:00Z`), "UTC")), diaLargo(vence))}
              </>
            ) : null}
          </p>
        ) : null}
        <p className="fm-nota">{td.interesNota}</p>
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tcf.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {tcf.guardar}
          </button>
        </div>
        <Campos titulo={td.registrarInteres}>
          <Campo etiqueta={`${td.interesPagado} (${c.divisa})`} htmlFor={`${uid}-i`}>
            <input
              id={`${uid}-i`}
              inputMode="decimal"
              value={interes}
              placeholder="0.00"
              autoComplete="off"
              onChange={(e) => setInteres(e.target.value)}
              // Intro aquí registra el interés; en los de arriba, guarda la TREA.
              onKeyDown={(e) => {
                if (e.key !== "Enter") return;
                e.preventDefault();
                (e.currentTarget.closest(".fm-form")?.querySelector(".met-registrar") as HTMLButtonElement | null)?.click();
              }}
            />
          </Campo>
        </Campos>
        <p className="fm-nota">{td.registrarNota}</p>
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button
            className="btn-s met-registrar"
            type="button"
            disabled={ocupado || n === null || n <= 0}
            aria-busy={ocupado}
            onClick={() =>
              void guardar(async () => {
                await registrarInteres(c.id, n!, tm.interestNote);
                onInteres();
              })
            }
          >
            {td.registrarInteres}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

// ─── Para empezar, de lo que ya hay ───────────────────────────────────────────────────────────────────────────

/** Lo apartado de cada cuenta, listo para mandar; `"monto"` si algo no es un número y `"tope"` si pasa de lo que hay. */
export function inicialDe(textos: Readonly<Record<string, string>>, cuentas: readonly string[], disponible: readonly DisponibleEnCuenta[]): Record<string, number> | "monto" | "tope" {
  const out: Record<string, number> = {};
  for (const id of cuentas) {
    const texto = textos[id]?.trim();
    if (!texto) continue;
    const n = numeroDe(texto);
    if (n === null) return "monto";
    if (centimos(n) > centimos(disponible.find((c) => c.id === id)?.disponible ?? 0)) return "tope";
    if (n > 0) out[id] = n;
  }
  return out;
}

/** «Arranca en S/ 3,000.00 + US$ 20.00.»: una cifra por moneda. */
function arrancaEn(textos: Readonly<Record<string, string>>, cuentas: readonly { id: string; divisa: string }[]): string | null {
  const porDivisa = new Map<string, number>();
  for (const c of cuentas) {
    const n = numeroDe(textos[c.id] ?? "");
    if (n) porDivisa.set(c.divisa, (porDivisa.get(c.divisa) ?? 0) + n);
  }
  return porDivisa.size ? td.arranca([...porDivisa].map(([d, n]) => moneyCompleto(n, d)).join(" + ")) : null;
}

export function ParaEmpezar({ cuentas, textos, onChange }: { cuentas: readonly (DisponibleEnCuenta & { nombre: string })[]; textos: Readonly<Record<string, string>>; onChange: (id: string, texto: string) => void }) {
  const uid = useId();
  const suma = arrancaEn(textos, cuentas);
  if (cuentas.length === 0) return null;
  return (
    <>
      <Campos titulo={td.empezar}>
        {cuentas.map((c) => {
          const n = numeroDe(textos[c.id] ?? "");
          const excede = n !== null && centimos(n) > centimos(c.disponible);
          return (
            <div className="fm-campo met-empezar" key={c.id}>
              <label htmlFor={`${uid}-${c.id}`}>
                {td.de(named(c.nombre))}
                <small className={`amt-s${excede ? " met-excede" : ""}`}>{tf.disponible(moneyCompleto(c.disponible, c.divisa))}</small>
              </label>
              <input id={`${uid}-${c.id}`} inputMode="decimal" value={textos[c.id] ?? ""} placeholder="0.00" autoComplete="off" aria-invalid={excede} disabled={c.disponible <= 0} onChange={(e) => onChange(c.id, e.target.value)} />
            </div>
          );
        })}
      </Campos>
      {suma ? <p className="fm-nota amt-s">{suma}</p> : null}
    </>
  );
}
