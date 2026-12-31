/**
 * Traer un grupo de Splitwise o Tricount (GRU-19, YAL-934), con los pasos de la app (`ImportarGrupoHoja`): qué es, el archivo, la
 * vista previa con «¿Quién eres?» y usar sus saldos. El archivo se lee aquí y no se sube (`importarGrupo.ts`).
 *
 * Al crear el grupo, sus saldos esperan en este navegador (`almacenDeGrupos.ts`): cada uno necesita que sus dos personas estén
 * dentro. El grupo lo avisa y abre «Emparejar personas», que los pone como saldos iniciales.
 */
import { useRef, useState } from "react";
import { ChevronRight, CircleAlert, FileUp, Users } from "lucide-react";
import { locale, texts } from "../i18n";
import { tAdmin as tx } from "../i18n/areas/grupos-administrar";
import { postJson, type GrupoDetalle } from "./api";
import { guardarPendiente, miPendiente, useAlmacenDeGrupos, type PendienteGuardado } from "./almacenDeGrupos";
import { moneyCompleto } from "./format";
import { ElegirPersona, Fallo, gestionaSaldos } from "./GrupoAdministrar";
import { Confirmar, MONEDAS, textoDeError } from "./GrupoGestion";
import { Sheet, who } from "./Grupos";
import { deudasDe, ErrorDeImportar, leerGrupo, monedasDe, ponibles, porEmparejar, propuestas, textoDelArchivo, type FalloDeImportar, type GrupoImportado, type OtraApp, type Traido } from "./importarGrupo";
import { capaDe, nav, usePaso } from "./navegacion";
import "./grupos-detalle.css";

const t = texts();

const APP: Record<OtraApp, string> = { splitwise: "Splitwise", tricount: "Tricount" };
const enLista = (l: readonly string[]) => new Intl.ListFormat(locale(), { type: "conjunction" }).format(l);

/** Lo que queda esperando al crear el grupo. */
export const pendienteDe = ({ grupo, yo }: Traido, nuevoId?: () => string): PendienteGuardado => ({
  origen: grupo.origen,
  personas: grupo.personas,
  deudas: deudasDe(grupo.saldos, nuevoId),
  quienEs: {},
  yo,
});

const apuntados = new WeakSet<Traido>();
/** Deja esperando lo traído al crear el grupo. Una sola vez: reintentar los ajustes del grupo no repite los saldos que ya se pusieron. */
export function apuntarTraido(grupo: string, traido: Traido): void {
  if (apuntados.has(traido)) return;
  apuntados.add(traido);
  guardarPendiente(grupo, pendienteDe(traido));
}

/** La moneda que se propone para el grupo: la que más mueve el archivo, si Yala la tiene. */
export function monedaDelTraido({ grupo }: Traido): string | null {
  const suya = monedasDe(grupo)[0];
  return suya && (MONEDAS as readonly string[]).includes(suya) ? suya : null;
}

export function textoDelFallo(f: FalloDeImportar): string {
  switch (f.tipo) {
    case "formato":
      return tx.errorFormato;
    case "vacio":
      return tx.errorVacio;
    case "moneda":
      return tx.errorMoneda(f.moneda || "?");
    case "monto":
      return tx.errorMonto(f.fila);
    case "fila":
      return tx.errorFila(f.fila);
    case "saldos":
      return tx.errorSaldos(f.moneda);
    case "archivo":
      return tx.errorArchivo;
  }
}

/** El saldo de una persona del archivo, una línea por moneda: «Le deben S/ 40.00». */
export function saldosDe(saldos: GrupoImportado["saldos"], persona: string): string[] {
  return Object.keys(saldos)
    .sort()
    .flatMap((m) => {
      const c = saldos[m]![persona] ?? 0;
      return c === 0 ? [] : [`${c > 0 ? tx.leDeben : tx.debe} ${moneyCompleto(Math.abs(c) / 100, m)}`];
    });
}

const fecha = (dia: string) => {
  const [y, m, d] = dia.split("-").map(Number);
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" }).format(new Date(Date.UTC(y!, m! - 1, d)));
};

// ─── En «Nuevo grupo» ───────────────────────────────────────────────────────────────────────────────────────────

/** La entrada, y lo elegido una vez leído. La hoja va aparte (`HojaDeTraer`): no puede ir dentro del formulario. */
export function TraerGrupo({ traido, onQuitar }: { traido: Traido | null; onQuitar: () => void }) {
  if (traido) {
    return (
      <div className="gaviso gad-traido">
        <b>{tx.traerListo(APP[traido.grupo.origen])}</b>
        <span>{tx.traerListoNota}</span>
        <button className="btn-s btn-xs" type="button" onClick={onQuitar}>
          {tx.traerQuitar}
        </button>
      </div>
    );
  }
  return (
    <button className="gad-fila gad-traer" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "traerGrupo" })}>
      <FileUp aria-hidden={true} focusable={false} />
      <span>
        {tx.traer}
        <small>{tx.traerNota}</small>
      </span>
      <ChevronRight aria-hidden={true} focusable={false} />
    </button>
  );
}

const NO_ESTOY = "\u0001no";

export function VistaDelArchivo({ g, yo, onYo, falta }: { g: GrupoImportado; yo: string | null; onYo: (v: string) => void; falta: boolean }) {
  const dato = (rotulo: string, valor: string | number) => (
    <div className="det-row">
      <span>{rotulo}</span>
      <span>{valor}</span>
    </div>
  );
  return (
    <>
      <p className="gru-nota">{tx.archivoDe(APP[g.origen])}</p>
      <div className="det-list">
        {dato(tx.personas, g.personas.length)}
        {dato(tx.gastos, g.gastos)}
        {g.pagos > 0 ? dato(tx.pagosEntre, g.pagos) : null}
        {g.desde && g.hasta ? dato(tx.fechas, g.desde === g.hasta ? fecha(g.desde) : `${fecha(g.desde)} – ${fecha(g.hasta)}`) : null}
      </div>
      <h3 className="fm-h">{tx.saldoDeCada}</h3>
      <div className="det-list">
        {g.personas.map((p) => {
          const lineas = saldosDe(g.saldos, p);
          return (
            <div key={p} className="det-row">
              <span>{p}</span>
              <span className="gad-lineas">{lineas.length === 0 ? tx.alDia : lineas.map((l) => <span key={l}>{l}</span>)}</span>
            </div>
          );
        })}
      </div>
      {monedasDe(g).length > 1 ? <p className="gru-nota">{tx.sinConvertir}</p> : null}
      <div className={falta ? "gad-falta" : undefined}>
        <ElegirPersona titulo={tx.quienEres} nombre="quien-eres" personas={[...g.personas.map((p) => ({ clave: p, nombre: p })), { clave: NO_ESTOY, nombre: tx.noEstoy }]} valor={yo} onChange={onYo} />
      </div>
      {falta ? <Fallo texto={tx.eligeQuienEres} /> : <p className="gru-nota">{tx.quienEresNota}</p>}
    </>
  );
}

type Fase = { tipo: "intro" } | { tipo: "leyendo" } | { tipo: "vista"; g: GrupoImportado } | { tipo: "fallo"; texto: string };
/** Un CSV de un grupo pesa unos KB: algo enorme no lo es, y congelaría la página. */
const TOPE = 10 * 1024 * 1024;

/** La hoja, si está abierta. */
export function HojaDeTraer({ onTraer }: { onTraer: (x: Traido) => void }) {
  const capa = capaDe(usePaso(), "traerGrupo");
  return capa ? (
    <Asistente
      onClose={() => nav().cerrar()}
      onTraer={(x) => {
        onTraer(x);
        nav().cerrarSuya(capa);
      }}
    />
  ) : null;
}

function Asistente({ onClose, onTraer }: { onClose: () => void; onTraer: (x: Traido) => void }) {
  const [fase, setFase] = useState<Fase>({ tipo: "intro" });
  const [yo, setYo] = useState<string | null>(null);
  const [falta, setFalta] = useState(false);
  const archivo = useRef<HTMLInputElement>(null);
  const elegir = () => archivo.current?.click();

  const leer = async (f: File | undefined) => {
    if (!f) return;
    setFase({ tipo: "leyendo" });
    setYo(null);
    setFalta(false);
    try {
      if (f.size > TOPE) throw new ErrorDeImportar({ tipo: "archivo" });
      setFase({ tipo: "vista", g: leerGrupo(textoDelArchivo(new Uint8Array(await f.arrayBuffer())), f.name) });
    } catch (err) {
      setFase({ tipo: "fallo", texto: textoDelFallo(err instanceof ErrorDeImportar ? err.fallo : { tipo: "archivo" }) });
    }
  };

  return (
    <Sheet title={fase.tipo === "vista" ? tx.revisa : tx.traer} onClose={onClose}>
      <input
        ref={archivo}
        type="file"
        hidden
        accept=".csv,.tsv,.txt,text/csv,text/tab-separated-values,text/plain"
        onChange={(e) => {
          void leer(e.target.files?.[0]);
          // Elegir otra vez el mismo archivo también cuenta.
          e.target.value = "";
        }}
      />
      {fase.tipo === "intro" ? (
        <div className="gad-intro">
          <Users aria-hidden={true} focusable={false} />
          <p>{tx.traerNota}</p>
          <p className="note-y">{tx.comoExportar}</p>
        </div>
      ) : null}
      {fase.tipo === "leyendo" ? (
        <p className="empty" aria-busy="true">
          {tx.leyendo}
        </p>
      ) : null}
      {fase.tipo === "fallo" ? (
        <div className="gad-intro mal" role="alert">
          <CircleAlert aria-hidden={true} focusable={false} />
          <b>{tx.errorTitulo}</b>
          <p>{fase.texto}</p>
          <p className="note-y">{tx.comoExportar}</p>
        </div>
      ) : null}
      {fase.tipo === "vista" ? (
        <>
          <VistaDelArchivo
            g={fase.g}
            yo={yo}
            falta={falta}
            onYo={(v) => {
              setYo(v);
              setFalta(false);
            }}
          />
          <button className="btn-p" type="button" onClick={() => (yo === null ? setFalta(true) : onTraer({ grupo: fase.g, yo: yo === NO_ESTOY ? null : yo }))}>
            {tx.usarSaldos}
          </button>
          <button className="btn-s" type="button" onClick={elegir}>
            {tx.otroArchivo}
          </button>
        </>
      ) : (
        <button className="btn-p" type="button" disabled={fase.tipo === "leyendo"} onClick={elegir}>
          {fase.tipo === "fallo" ? tx.otroArchivo : tx.elegirArchivo}
        </button>
      )}
    </Sheet>
  );
}

// ─── En el grupo: lo que falta y emparejar ──────────────────────────────────────────────────────────────────────

/** Con «yo» ya emparejado con el miembro de la persona. */
export function conmigo(p: PendienteGuardado, miembros: GrupoDetalle["miembros"]): PendienteGuardado {
  const mio = miembros.find((m) => m.esTu)?.clave;
  return p.yo && mio && !p.quienEs[p.yo] ? { ...p, quienEs: { ...p.quienEs, [p.yo]: mio } } : p;
}

/** El aviso de que faltan saldos, con a quién falta emparejar. Solo lo ve quien puede ponerlos. */
export function FaltanSaldos({ data, onEmparejar }: { data: GrupoDetalle; onEmparejar: () => void }) {
  useAlmacenDeGrupos();
  const guardado = gestionaSaldos(data) ? miPendiente(data.id) : null;
  if (!guardado) return null;
  const faltan = porEmparejar(conmigo(guardado, data.miembros), new Set(data.miembros.map((m) => m.clave)));
  return (
    <p className="gaviso pend">
      <b>{tx.faltanSaldos(APP[guardado.origen])}</b>
      {faltan.length > 0 ? <span>{tx.porEmparejar(enLista(faltan))}</span> : null}
      <button className="btn-s btn-xs" type="button" aria-haspopup="dialog" onClick={onEmparejar}>
        {tx.emparejar}
      </button>
    </p>
  );
}

/** Quién es cada persona del archivo en el grupo, y poner los saldos de quienes ya están. */
export function EmparejarHoja({ data, onClose, onDone, onPuestos }: { data: GrupoDetalle; onClose: () => void; /** No queda ninguno. */ onDone: (msg: string) => void; /** Se puso alguno y faltan más. */ onPuestos: () => void }) {
  const [p, setP] = useState<PendienteGuardado | null>(() => {
    const g = miPendiente(data.id);
    if (!g) return null;
    const mio = conmigo(g, data.miembros);
    const conDeuda = mio.personas.filter((x) => mio.deudas.some((d) => d.debe === x || d.aQuien === x));
    return { ...mio, quienEs: { ...mio.quienEs, ...propuestas(conDeuda, data.miembros, mio.quienEs) } };
  });
  const [descarta, setDescarta] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [puestos, setPuestos] = useState(false);
  const [sending, setSending] = useState(false);
  if (!p) return null;
  const listos = ponibles(p, new Set(data.miembros.map((m) => m.clave)));
  const deudasSuyas = (x: string) => p.deudas.filter((d) => d.debe === x || d.aQuien === x);
  const gente = p.personas.filter((x) => deudasSuyas(x).length > 0);
  const saldoDe = (x: string) => {
    const s: GrupoImportado["saldos"] = {};
    for (const d of p.deudas) for (const [quien, v] of [[d.debe, -d.centimos], [d.aQuien, d.centimos]] as const) ((s[d.moneda] ??= {})[quien] = (s[d.moneda]![quien] ?? 0) + v);
    return saldosDe(s, x);
  };

  const poner = async () => {
    setSending(true);
    setError(null);
    setPuestos(false);
    let actual = p;
    guardarPendiente(data.id, actual);
    try {
      for (const { deuda, debe, aQuien } of listos) {
        await postJson("/api/grupos/saldo-inicial", { grupo: data.id, id: deuda.id, debe, aQuien, importe: deuda.centimos / 100, divisa: deuda.moneda, fecha: new Date().toISOString(), descripcion: tx.saldoInicial });
        // Se apunta uno a uno: si el siguiente falla, los de antes no se repiten.
        actual = { ...actual, deudas: actual.deudas.map((d) => (d.id === deuda.id ? { ...d, puesta: true } : d)) };
        guardarPendiente(data.id, actual);
        setP(actual);
      }
      if (actual.deudas.every((d) => d.puesta)) return onDone(tx.saldosPuestos);
      setPuestos(true);
      onPuestos();
    } catch (err) {
      setError(`${tx.emparejarFallo} ${textoDeError(err)}`);
      if (actual !== p) onPuestos();
    } finally {
      setSending(false);
    }
  };

  return (
    <Sheet title={tx.emparejarTitulo} onClose={onClose}>
      <p className="gru-nota">{tx.emparejarNota}</p>
      <div className="det-list">
        {gente.map((x) => {
          const suyas = deudasSuyas(x);
          const atada = suyas.some((d) => d.puesta);
          const usadas = new Set(Object.entries(p.quienEs).flatMap(([y, k]) => (y === x ? [] : [k])));
          return (
            <div key={x} className="det-row gad-pareja">
              <span className="gad-lineas">
                <b>{x}</b>
                {saldoDe(x).map((l) => (
                  <small key={l}>{l}</small>
                ))}
              </span>
              {atada ? (
                // Con algún saldo puesto, cambiar de miembro repartiría su saldo entre dos.
                <span>{suyas.every((d) => d.puesta) ? tx.listo : who(data.miembros.find((m) => m.clave === p.quienEs[x])?.nombre ?? x)}</span>
              ) : (
                <select
                  aria-label={tx.quienEs(x)}
                  value={data.miembros.some((m) => m.clave === p.quienEs[x]) ? p.quienEs[x] : ""}
                  disabled={sending}
                  onChange={(e) => {
                    const { [x]: _, ...otros } = p.quienEs;
                    setP({ ...p, yo: p.yo === x ? null : p.yo, quienEs: e.target.value ? { ...otros, [x]: e.target.value } : otros });
                  }}
                >
                  <option value="">{tx.aunNoSeUne}</option>
                  {data.miembros
                    .filter((m) => !usadas.has(m.clave))
                    .map((m) => (
                      <option key={m.clave} value={m.clave}>
                        {m.esTu ? `${who(m.nombre)} (${t.grp.tu})` : who(m.nombre)}
                      </option>
                    ))}
                </select>
              )}
            </div>
          );
        })}
      </div>
      <p className="note-y">
        {tx.emparejarLuego} {tx.soloEsteNavegador}
      </p>
      {puestos ? (
        <p className="ok-line" role="status">
          {tx.saldosPuestos}
        </p>
      ) : null}
      <Fallo texto={error} />
      <button className="btn-p" type="button" disabled={sending || listos.length === 0} onClick={() => void poner()}>
        {sending ? t.grp.guardando : tx.ponerSaldos}
      </button>
      <div className="gm-salidas">
        {descarta ? (
          <Confirmar
            pregunta={tx.descartarTitulo}
            detalle={tx.descartarCuerpo}
            accion={tx.descartar}
            onCancel={() => setDescarta(false)}
            onConfirm={() => {
              guardarPendiente(data.id, null);
              onClose();
            }}
          />
        ) : (
          <button className="btn-s danger" type="button" disabled={sending} onClick={() => setDescarta(true)}>
            {tx.descartar}
          </button>
        )}
      </div>
    </Sheet>
  );
}
