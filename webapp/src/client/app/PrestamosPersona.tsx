/**
 * Los préstamos con una persona (YAL-857), como la ficha del iPhone (`Yala/App/Views/Compartido/Prestamos*.swift`): «Le presté» y
 * «Me prestó», registrar un abono, mover la fecha para devolver y recordárselo.
 *
 * Un préstamo es un pago entre los dos con su marca, y un abono, un pago normal al revés que paga primero el préstamo más viejo
 * (`prestamos`, en `worker/lecturas/personas.ts`): por eso el abono solo se ofrece en el más viejo de cada lado y moneda.
 */
import { ArrowDownLeft, ArrowUpRight, CirclePlus } from "lucide-react";
import { useId, useRef, useState } from "react";
import type { CorteDePersona, PersonaDetalle } from "../../worker/groups";
import { centimos, neto, restoSinPrestamos, SIN_GRUPO, TODOS, type Prestamo } from "../../worker/lecturas/personas";
import { texts } from "../i18n";
import { tCuotasEdicion as te } from "../i18n/areas/cuotas";
import { tPersonas as tp } from "../i18n/areas/personas";
import { tPrestar as tr } from "../i18n/areas/prestamos-personas";
import { moverFechaDePrestamo, pagarAPersona, type OpcionesRegistros } from "./api";
import { instantFor, localDay, moneyCompleto, shortDate, todayKey } from "./format";
import { Campo, Campos, Segmentos, useOpciones } from "./formulario";
import { useOnceId, who } from "./Grupos";
import { Hoja } from "./Hoja";
import { importeValido } from "./importe";
import { nav, type Capa } from "./navegacion";
import { Cabeza, Fallo, Recordarle, useEnvio } from "./Ventas";

const t = texts();

type Sentido = Prestamo["sentido"];
/** Abre una hoja sobre la dirección de esta persona (`Detalle`, en `Personas.tsx`). */
type Abrir = (capa: Capa) => void;

/** El grupo de ustedes dos donde se apunta un préstamo, si la web puede escribir en él y los dos siguen. */
export function dondePrestar(cortes: readonly CorteDePersona[]): { corte: CorteDePersona; yo: string; ella: string } | null {
  for (const corte of cortes) {
    const yo = corte.miembros.find((m) => m.esTu)?.clave;
    const ella = corte.miembros.find((m) => !m.esTu)?.clave;
    if (corte.esPersona && corte.puedeEscribir && yo && ella) return { corte, yo, ella };
  }
  return null;
}

/** El que cobra el próximo abono: el abierto más viejo de su lado y su moneda. */
export const cobraElProximo = (p: Prestamo, lista: readonly Prestamo[]) => lista.find((x) => x.pendiente > 0 && x.sentido === p.sentido && x.divisa === p.divisa)?.id === p.id;

/** «Ana te prestó S/ 500.00 · 3 ene. · Pasaje», lo que falta y cada abono. En tercera persona: lo lee quien debe. `null` sin tu nombre. */
export function textoDeRecordatorio(p: Prestamo, miNombre: string): string | null {
  if (!miNombre || p.sentido !== "lePreste") return null;
  const dinero = (n: number) => moneyCompleto(n, p.divisa);
  const cabeza = [tr.recuerdaTitulo(miNombre, dinero(p.importe)), shortDate(p.fecha), p.nota].filter(Boolean).join(" · ");
  return [cabeza, tr.recuerdaFaltan(dinero(p.pendiente)), ...p.abonos.map((a) => tr.recuerdaAbono(dinero(a.importe), shortDate(a.fecha)))].join("\n");
}

function FilaPrestamo({ p, abona, mueve, recuerda, abrir }: { p: Prestamo; abona: boolean; mueve: boolean; recuerda: string | null; abrir: Abrir }) {
  const abono = (p.sentido === "lePreste" ? tp.abono : tp.abonaste)(moneyCompleto(p.abonado, p.divisa), moneyCompleto(p.importe, p.divisa));
  const cuando = p.fechaAcordada ? shortDate(p.fechaAcordada) : tp.sinFecha;
  return (
    <li className="per-pre">
      <div className="per-pre-l">
        <b>{tp.prestamoDel(shortDate(p.fecha))}</b>
        <span className={p.sentido === "lePreste" ? "amt in" : "amt"}>{moneyCompleto(p.pendiente, p.divisa)}</span>
      </div>
      <span className="per-sub">{[p.sentido === "lePreste" ? tp.lePreste : tp.mePresto, p.nota].filter(Boolean).join(" · ")}</span>
      {p.abonado > 0 ? (
        <>
          <span className="bar" aria-hidden="true">
            <i style={{ width: `${Math.min(100, (p.abonado / p.importe) * 100)}%` }} />
          </span>
          <span className="per-sub amt">{abono}</span>
        </>
      ) : null}
      {mueve ? (
        <button className="per-pre-l per-sub per-mover" type="button" onClick={() => abrir({ tipo: "prestamo-fecha", prestamo: p.id })}>
          <span>{tp.fechaParaDevolver}</span>
          <span className="lnk">{cuando}</span>
        </button>
      ) : (
        <div className="per-pre-l per-sub">
          <span>{tp.fechaParaDevolver}</span>
          <span>{cuando}</span>
        </div>
      )}
      {abona || recuerda ? (
        <div className="per-acc">
          {abona ? (
            <button className="btn-s" type="button" onClick={() => abrir({ tipo: "prestamo-abono", prestamo: p.id })}>
              <CirclePlus aria-hidden={true} focusable={false} />
              {tr.registrarAbono}
            </button>
          ) : null}
          {recuerda ? <Recordarle key={recuerda} texto={recuerda} /> : null}
        </div>
      ) : null}
    </li>
  );
}

/** «Le presté» y «Me prestó», los préstamos abiertos y, debajo, lo que queda del saldo: juntos suman la cifra de arriba. */
export function Prestamos({ data, filtro, abrir }: { data: PersonaDetalle; filtro: string; abrir: Abrir }) {
  const abiertos = data.prestamos.filter((p) => p.pendiente > 0);
  const donde = dondePrestar(data.cortes);
  if ((filtro !== TODOS && filtro !== SIN_GRUPO) || (abiertos.length === 0 && !donde)) return null;
  const total = neto(data.cortes, filtro);
  const conGrupos = filtro === TODOS && data.cortes.some((c) => !c.esPersona);
  const restos = [...new Set(abiertos.map((p) => p.divisa))].sort().flatMap((divisa) => {
    const resto = restoSinPrestamos(total[divisa] ?? 0, divisa, abiertos);
    return resto ? [{ divisa, resto }] : [];
  });
  const miNombre = data.cortes.find((c) => c.esPersona)?.miembros.find((m) => m.esTu)?.nombre ?? "";
  const nuevo = (sentido: Sentido) => (
    <button className="btn-s" type="button" onClick={() => abrir({ tipo: "prestamo-alta", sentido })}>
      {sentido === "lePreste" ? <ArrowUpRight aria-hidden={true} focusable={false} /> : <ArrowDownLeft aria-hidden={true} focusable={false} />}
      {sentido === "lePreste" ? tp.lePreste : tp.mePresto}
    </button>
  );
  return (
    <section className="cd">
      <h2>{tp.prestamos}</h2>
      {donde ? (
        <div className="per-acc per-nuevo">
          {nuevo("lePreste")}
          {nuevo("mePresto")}
        </div>
      ) : null}
      <ul className="per-pres" hidden={abiertos.length === 0}>
        {abiertos.map((p) => (
          <FilaPrestamo key={p.id} p={p} abona={!!donde && cobraElProximo(p, abiertos)} mueve={!!donde && p.sentido === "lePreste"} recuerda={textoDeRecordatorio(p, miNombre)} abrir={abrir} />
        ))}
        {restos.map(({ divisa, resto }) => (
          <li className="per-pre" key={divisa}>
            <div className="per-pre-l">
              <b>{conGrupos ? tp.resto : tp.sinGrupo}</b>
              <span className={resto > 0 ? "amt in" : "amt"}>{(resto > 0 ? tp.teDebe : tp.leDebes)(moneyCompleto(Math.abs(resto) / 100, divisa))}</span>
            </div>
          </li>
        ))}
      </ul>
      {donde ? null : <p className="note-y">{tp.notaPrestamos}</p>}
    </section>
  );
}

// ─── Las hojas ─────────────────────────────────────────────────────────────────────────────────────────────────

const TIPOS = ["prestamo-alta", "prestamo-abono", "prestamo-fecha"];
/** La hoja de préstamos abierta, si la hay. */
export const capaDePrestamo = (capas: readonly Capa[]) => capas.find((c) => TIPOS.includes(c.tipo));

/** La que pide la capa. Con un préstamo que ya no está abierto (se saldó en otro lado), ninguna. */
export function HojaDePrestamo({ capa, data, onHecho }: { capa: Capa | undefined; data: PersonaDetalle; onHecho: (mensaje: string) => void }) {
  const donde = dondePrestar(data.cortes);
  if (!capa || !donde) return null;
  const cerrar = () => nav().cerrar();
  const comun = { donde, nombre: who(data.nombre), onCerrar: cerrar, onHecho };
  if (capa.tipo === "prestamo-alta") return <HojaAlta {...comun} sentido={capa.sentido === "mePresto" ? "mePresto" : "lePreste"} />;
  const p = data.prestamos.find((x) => x.id === capa.prestamo && x.pendiente > 0);
  if (!p) return null;
  return capa.tipo === "prestamo-abono" ? <HojaAbono {...comun} p={p} /> : <HojaFecha {...comun} p={p} />;
}

interface DeHoja {
  donde: NonNullable<ReturnType<typeof dondePrestar>>;
  nombre: string;
  onCerrar: () => void;
  onHecho: (mensaje: string) => void;
}

/** La cuenta de la que sale o a la que entra, en esa moneda. Una cuenta «solo Grupos» no tiene: no se pregunta. */
function CampoCuenta({ etiqueta, divisa, valor, opciones, onChange }: { etiqueta: string; divisa: string; valor: string; opciones: OpcionesRegistros | null | "error"; onChange: (id: string) => void }) {
  const id = useId();
  const cuentas = cuentasEn(opciones, divisa);
  if (opciones === "error") return null;
  return (
    <Campo etiqueta={etiqueta} htmlFor={id}>
      <select id={id} value={valor} onChange={(e) => onChange(e.target.value)}>
        <option value="">{tr.elegirCuenta}</option>
        {cuentas.map((c) => (
          <option key={c.id} value={c.id}>
            {c.nombre}
          </option>
        ))}
      </select>
    </Campo>
  );
}
const cuentasEn = (o: OpcionesRegistros | null | "error", divisa: string) => (o && o !== "error" ? o.cuentas.filter((c) => c.divisa === divisa && !c.archivada && !c.sistema) : []);

const Acciones = ({ texto, ocupado, puede, onCerrar }: { texto: string; ocupado: boolean; puede: boolean; onCerrar: () => void }) => (
  <div className="fm-acciones">
    <button className="btn-s" type="button" onClick={onCerrar}>
      {te.cancelar}
    </button>
    <button className="btn-p" type="submit" disabled={ocupado || !puede} aria-busy={ocupado}>
      {ocupado ? te.guardando : texto}
    </button>
  </div>
);

/** Con cuenta elegida y sin llegar a ella, se dice qué falta; sin elegirla, la nota de la hoja ya lo dijo. */
const loQueDice = (hecho: string, cuenta: string, enCuenta: boolean) => (cuenta && !enCuenta ? `${hecho} ${tr.faltaCuenta}` : hecho);

/** «Le presté a Diego» y «Diego me prestó» (`PrestamoAltaSheet`). */
export function HojaAlta({ donde, nombre, sentido, onCerrar, onHecho }: DeHoja & { sentido: Sentido }) {
  const uid = useId();
  const id = useOnceId();
  const campo = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const divisa = donde.corte.divisa ?? donde.corte.divisas[0] ?? "PEN";
  const hoy = todayKey();
  const [b, setB] = useState({ monto: "", cuenta: "", fecha: hoy, para: "", nota: "" });
  const poner = (k: keyof typeof b) => (v: string) => setB((x) => ({ ...x, [k]: v }));
  const { error, setError, ocupado, enviar } = useEnvio({});
  const monto = importeValido(b.monto);
  const presto = sentido === "lePreste";
  const guardar = () => {
    if (monto === null || !b.fecha || b.fecha > hoy || (b.para && b.para < b.fecha)) return setError(t.grp.errores[monto === null ? "importe" : "fecha"]!);
    void enviar(async () => {
      const [de, a] = presto ? [donde.yo, donde.ella] : [donde.ella, donde.yo];
      const pago = { grupo: donde.corte.grupo, id, de, a, importe: monto, divisa, fecha: instantFor(b.fecha), nota: b.nota.trim() };
      const enCuenta = await pagarAPersona(pago, { para: b.para ? alMediodia(b.para) : null }, b.cuenta || null);
      onHecho(loQueDice(tr.guardado, b.cuenta, enCuenta));
    });
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={guardar} inicial={campo}>
      <Cabeza id={`${uid}-t`} titulo={presto ? tr.lePresteA(nombre) : tr.mePrestoDe(nombre)} onCerrar={onCerrar} />
      <div className="fm-form">
        <Campos>
          <Campo etiqueta={`${tr.cuanto} (${divisa})`} htmlFor={`${uid}-m`}>
            <input id={`${uid}-m`} ref={campo} inputMode="decimal" value={b.monto} placeholder="0.00" autoComplete="off" onChange={(e) => poner("monto")(e.target.value)} />
          </Campo>
          <CampoCuenta etiqueta={presto ? tr.desde : tr.entraA} divisa={divisa} valor={b.cuenta} opciones={opciones} onChange={poner("cuenta")} />
          <Campo etiqueta={tr.fecha} htmlFor={`${uid}-f`}>
            <input id={`${uid}-f`} type="date" required max={hoy} value={b.fecha} onChange={(e) => poner("fecha")(e.target.value)} />
          </Campo>
        </Campos>
        {opciones && opciones !== "error" && !b.cuenta ? <p className="fm-nota">{tr.sinCuenta}</p> : null}
        <Campos>
          <Campo etiqueta={tr.paraCuando} htmlFor={`${uid}-p`}>
            <input id={`${uid}-p`} type="date" min={b.fecha} value={b.para} onChange={(e) => poner("para")(e.target.value)} />
          </Campo>
          <Campo etiqueta={tr.nota} htmlFor={`${uid}-n`}>
            <input id={`${uid}-n`} value={b.nota} maxLength={300} onChange={(e) => poner("nota")(e.target.value)} />
          </Campo>
        </Campos>
        {presto && b.para ? <p className="fm-nota">{tr.avisaElIphone}</p> : null}
        <p className="fm-nota">{(presto ? tr.explicaLePreste : tr.explicaMePresto)(nombre)}</p>
        <Fallo texto={error} />
        <Acciones texto={tr.guardar} ocupado={ocupado} puede={monto !== null} onCerrar={onCerrar} />
      </div>
    </Hoja>
  );
}

/** «Abono de Diego»: todo o una parte (`PrestamoAbonoSheet`). */
export function HojaAbono({ donde, nombre, p, onCerrar, onHecho }: DeHoja & { p: Prestamo }) {
  const uid = useId();
  const id = useOnceId();
  const opciones = useOpciones();
  const hoy = todayKey();
  const [todo, setTodo] = useState(true);
  const [texto, setTexto] = useState("");
  const [cuenta, setCuenta] = useState("");
  const [fecha, setFecha] = useState(hoy);
  const { error, setError, ocupado, enviar } = useEnvio({});
  const deElla = p.sentido === "lePreste";
  const dinero = (n: number) => moneyCompleto(n, p.divisa);
  const monto = todo ? p.pendiente : importeValido(texto);
  const queda = monto === null ? null : (centimos(p.pendiente) - centimos(monto)) / 100;
  const excede = queda !== null && queda < 0;
  const desde = localDay(new Date(p.fecha));
  const nombreDeCuenta = cuentasEn(opciones, p.divisa).find((c) => c.id === cuenta)?.nombre;
  const apuntar = () => {
    if (monto === null || excede || !fecha || fecha > hoy || fecha < desde) return setError(excede ? null : t.grp.errores[monto === null ? "importe" : "fecha"]!);
    void enviar(async () => {
      const [de, a] = deElla ? [donde.ella, donde.yo] : [donde.yo, donde.ella];
      // Un abono anterior al préstamo no lo paga: el del mismo día va, como mucho, a su misma hora.
      const instante = new Date(Math.max(Date.parse(instantFor(fecha)), Date.parse(p.fecha))).toISOString();
      const enCuenta = await pagarAPersona({ grupo: donde.corte.grupo, id, de, a, importe: monto, divisa: p.divisa, fecha: instante }, null, cuenta || null);
      onHecho(loQueDice(tr.abonoGuardado, cuenta, enCuenta));
    });
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={apuntar}>
      <Cabeza id={`${uid}-t`} titulo={(deElla ? tr.abonoDe : tr.abonoA)(nombre)} onCerrar={onCerrar} />
      <div className="fm-form">
        <p className="fm-nota amt-s">{(deElla ? tr.teDebe : tr.leDebes)(dinero(p.pendiente), dinero(p.importe))}</p>
        <Campos>
          <Segmentos
            etiqueta={tr.cuanto}
            opciones={[
              { v: "todo", texto: tr.todo(dinero(p.pendiente)) },
              { v: "parte", texto: tr.unaParte },
            ]}
            valor={todo ? "todo" : "parte"}
            onChange={(v) => (setError(null), setTodo(v === "todo"))}
          />
          {todo ? null : (
            <Campo etiqueta={`${tr.unaParte} (${p.divisa})`} htmlFor={`${uid}-m`}>
              <input id={`${uid}-m`} autoFocus inputMode="decimal" value={texto} placeholder="0.00" autoComplete="off" aria-invalid={excede} aria-describedby={`${uid}-x`} onChange={(e) => setTexto(e.target.value)} />
            </Campo>
          )}
          <CampoCuenta etiqueta={deElla ? tr.entraA : tr.saleDe} divisa={p.divisa} valor={cuenta} opciones={opciones} onChange={setCuenta} />
          <Campo etiqueta={tr.fecha} htmlFor={`${uid}-f`}>
            <input id={`${uid}-f`} type="date" required min={desde} max={hoy} value={fecha} onChange={(e) => setFecha(e.target.value)} />
          </Campo>
        </Campos>
        <p className="fm-nota amt-s" id={`${uid}-x`} aria-live="polite">
          {queda === null ? null : excede ? tr.maximo(dinero(p.pendiente)) : tr.despues(dinero(queda))}
        </p>
        {opciones && opciones !== "error" ? <p className="fm-nota">{nombreDeCuenta ? (deElla ? tr.explicaEntra : tr.explicaSale)(nombreDeCuenta) : tr.sinCuenta}</p> : null}
        <Fallo texto={error} />
        <Acciones texto={tr.apuntar} ocupado={ocupado} puede={monto !== null && !excede} onCerrar={onCerrar} />
      </div>
    </Hoja>
  );
}

/** «Fecha para devolver» (`PrestamoFechaSheet`). Vacía: sin fecha. */
export function HojaFecha({ donde, p, onCerrar, onHecho }: DeHoja & { p: Prestamo }) {
  const uid = useId();
  const [fecha, setFecha] = useState(p.fechaAcordada ? localDay(new Date(p.fechaAcordada)) : "");
  const { error, ocupado, enviar } = useEnvio({});
  const guardar = () =>
    void enviar(async () => {
      await moverFechaDePrestamo(donde.corte.grupo, p.id, fecha ? alMediodia(fecha) : null);
      onHecho(tr.fechaGuardada);
    });
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={guardar}>
      <Cabeza id={`${uid}-t`} titulo={tp.fechaParaDevolver} onCerrar={onCerrar} />
      <div className="fm-form">
        <Campos>
          <Campo etiqueta={tr.paraCuando} htmlFor={`${uid}-f`}>
            <input id={`${uid}-f`} type="date" value={fecha} onChange={(e) => setFecha(e.target.value)} />
          </Campo>
          <Campo etiqueta={tp.sinFecha}>
            <button className="btn-s btn-xs" type="button" disabled={!fecha} onClick={() => setFecha("")}>
              {te.quitarConfirmar}
            </button>
          </Campo>
        </Campos>
        <p className="fm-nota">{tr.avisaElIphone}</p>
        <Fallo texto={error} />
        <Acciones texto={te.guardar} ocupado={ocupado} puede onCerrar={onCerrar} />
      </div>
    </Hoja>
  );
}

/** La fecha acordada es un día: al mediodía cae en el mismo en cualquier teléfono de la región. */
const alMediodia = (dia: string) => new Date(`${dia}T12:00:00`).toISOString();
