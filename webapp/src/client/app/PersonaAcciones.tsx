/**
 * Lo que se hace desde Personas (YAL-880): añadir a alguien sin crear un grupo, apuntar un gasto con esa persona, corregir uno de los
 * que tienen juntos, saldar todos los grupos de una vez y sus estadísticas. Son los de `CompartidoPersonDetailView` y
 * `CompartidoAddPersonSheet` de la app; qué se puede y en qué grupo lo decide `reglasDePersona.ts`.
 */
import { UserPlus } from "lucide-react";
import { useEffect, useMemo, useRef, useState } from "react";
import type { CorteDePersona, PersonaDetalle, PersonaTarjeta } from "../../worker/groups";
import { conversorDeTasas } from "../../worker/lecturas/grupoEstadisticas";
import { enFiltro, TODOS, type PagoPendiente } from "../../worker/lecturas/personas";
import { texts } from "../i18n";
import { tGestion } from "../i18n/areas/grupos";
import { tPersonas as tp } from "../i18n/areas/personas";
import { tPersonaAcc as ta } from "../i18n/areas/personas-acciones";
import { getJson, postJson, type GrupoDetalle } from "./api";
import { enviarDesdeHoja, useHojaViva } from "./envioDesdeHoja";
import { instantFor, moneyCompleto, todayKey } from "./format";
import { PanelDeEstadisticas } from "./GrupoEstadisticas";
import { EditarGastoHoja, idDeGrupoNuevo, textoDeError } from "./GrupoGestion";
import { ExpenseSheet, InviteSheet, Sheet, Skeleton, who, type GastoInicial } from "./Grupos";
import { MontoCompleto } from "./Monto";
import { barrasPorGrupo, colorDePersona, ELLA, gastosJuntos, gruposParaGasto, personaConNombre, YO } from "./reglasDePersona";

const t = texts();

/** El nombre de un grupo desde una persona: el de ustedes dos no tiene. */
export const nombreDelCorte = (c: Pick<CorteDePersona, "nombre" | "esPersona">) => (c.esPersona ? tp.sinGrupo : c.nombre || t.grp.sinNombre);

// ─── Añadir persona ────────────────────────────────────────────────────────────────────────────────────────────

/** Su nombre y nada más. Después ofrece invitarla, como la app. `onHecha`: el grupo de ustedes dos, ya creado. */
export function AnadirPersonaHoja({ miNombre, divisa, personas, onClose, onHecha }: {
  miNombre: string | null;
  divisa: string;
  personas: readonly PersonaTarjeta[];
  onClose: () => void;
  onHecha: (grupo: string) => void;
}) {
  const [id] = useState(() => idDeGrupoNuevo());
  const [nombre, setNombre] = useState("");
  const [yo, setYo] = useState(miNombre ?? "");
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const [creada, setCreada] = useState<{ grupo: string; nombre: string } | null>(null);
  const [invitando, setInvitando] = useState(false);
  const primero = useRef<HTMLInputElement>(null);
  const viva = useHojaViva();

  const send = async () => {
    const limpio = nombre.trim();
    if (!limpio) return setError(tGestion.errores.nombre!);
    if (!yo.trim()) return setError(tGestion.errores.miNombre!);
    const ya = personaConNombre(limpio, personas);
    if (ya) return setError(ta.yaEsta(who(ya.nombre)));
    setSending(true);
    setError(null);
    await enviarDesdeHoja({
      viva,
      titulo: ta.anadir,
      detalle: limpio,
      enviar: async () => {
        const r = await postJson<{ grupo?: string }>("/api/grupos/persona", { id, nombre: limpio, miNombre: yo.trim(), divisa, color: colorDePersona(limpio) });
        onHecha(r.grupo || id);
        setCreada({ grupo: r.grupo || id, nombre: limpio });
      },
      alFallar: (err) => setError(textoDeError(err)),
      textoDe: textoDeError,
      hecho: ta.anadida(limpio),
    });
    setSending(false);
  };

  if (creada && invitando) return <InviteSheet data={{ id: creada.grupo }} cuerpo={ta.invitala(creada.nombre)} onClose={onClose} />;
  if (creada) {
    return (
      <Sheet title={ta.anadida(creada.nombre)} onClose={onClose}>
        <p className="empty">{ta.invitala(creada.nombre)}</p>
        <button className="btn-p" type="button" onClick={() => setInvitando(true)}>
          <UserPlus aria-hidden={true} focusable={false} />
          {t.grp.invitar}
        </button>
      </Sheet>
    );
  }
  return (
    <Sheet title={ta.anadir} onClose={onClose} onSubmit={() => void send()} inicial={primero}>
      <p className="empty">{ta.anadirNota}</p>
      <label className="fld">
        <span>{ta.nombre}</span>
        <input ref={primero} value={nombre} onChange={(e) => setNombre(e.target.value)} maxLength={80} required autoComplete="off" autoCapitalize="words" />
      </label>
      {/* Solo si tus grupos no lo saben todavía. */}
      {miNombre ? null : (
        <label className="fld">
          <span>{ta.tuNombre}</span>
          <input value={yo} onChange={(e) => setYo(e.target.value)} maxLength={80} required autoComplete="nickname" />
        </label>
      )}
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <button className="btn-p" type="submit" disabled={sending}>
        {sending ? t.grp.guardando : ta.guardar}
      </button>
    </Sheet>
  );
}

// ─── Gastos ────────────────────────────────────────────────────────────────────────────────────────────────────

/** El grupo entero, que hace falta para repartir. Mientras llega, la hoja ya está abierta. */
function ConGrupo({ id, titulo, onClose, children }: { id: string; titulo: string; onClose: () => void; children: (g: GrupoDetalle) => React.ReactNode }) {
  const [grupo, setGrupo] = useState<GrupoDetalle | null>(null);
  const [error, setError] = useState(false);
  useEffect(() => {
    let vigente = true;
    setError(false);
    getJson<GrupoDetalle>(`/api/grupos/detalle?id=${encodeURIComponent(id)}`).then(
      (g) => vigente && setGrupo(g),
      () => vigente && setError(true),
    );
    return () => {
      vigente = false;
    };
  }, [id]);
  if (grupo?.id === id) return children(grupo);
  return (
    <Sheet title={titulo} onClose={onClose}>
      {error ? (
        <p className="err" role="alert">
          {t.grp.noDisponible}
        </p>
      ) : (
        <Skeleton />
      )}
    </Sheet>
  );
}

/** «Nuevo gasto» con la persona: en su grupo, y con más de uno se elige. Cambiar de grupo conserva lo escrito. */
export function NuevoGastoConPersona({ cortes, filtro, onClose, onDone }: { cortes: readonly CorteDePersona[]; filtro: string; onClose: () => void; onDone: (msg: string) => void }) {
  const { grupos, inicial } = gruposParaGasto(cortes, filtro);
  const [elegido, setElegido] = useState<{ id: string; escrito?: GastoInicial } | null>(inicial ? { id: inicial.grupo } : null);
  if (!elegido) return null;
  return (
    <ConGrupo id={elegido.id} titulo={t.grp.nuevoGasto} onClose={onClose}>
      {(g) => (
        <ExpenseSheet
          key={g.id}
          data={g}
          grupos={grupos.map((c) => ({ id: c.grupo, nombre: nombreDelCorte(c) }))}
          onGrupo={(id, escrito) => setElegido({ id, escrito })}
          inicial={elegido.escrito}
          onClose={onClose}
          onDone={onDone}
        />
      )}
    </ConGrupo>
  );
}

export function EditarGastoConPersona({ grupo, gasto, onClose, onDone }: { grupo: string; gasto: string; onClose: () => void; onDone: (msg: string) => void }) {
  return (
    <ConGrupo id={grupo} titulo={tGestion.editarGasto} onClose={onClose}>
      {(data) => {
        const g = data.gastos.find((x) => x.id === gasto);
        return g ? <EditarGastoHoja data={data} g={g} onClose={onClose} onDone={onDone} /> : null;
      }}
    </ConGrupo>
  );
}

// ─── Saldar todo ───────────────────────────────────────────────────────────────────────────────────────────────

/** Un pago ya apuntado, para poder quitarlo. */
export interface PagoApuntado {
  grupo: string;
  id: string;
}

/** Quita esos pagos y devuelve los que no se pudieron. Uno que no llegó a apuntarse cuenta como quitado. */
export async function quitarPagos(pagos: readonly PagoApuntado[]): Promise<PagoApuntado[]> {
  const quedan: PagoApuntado[] = [];
  for (const p of pagos) {
    try {
      await postJson("/api/grupos/pago-borrar", p);
    } catch {
      quedan.push(p);
    }
  }
  return quedan;
}

/**
 * «Saldar todo»: enseña los pagos que va a apuntar, uno por grupo y moneda, y los apunta. O todos o ninguno: si uno falla, quita los
 * de antes (y ese mismo, por si llegó a guardarse sin que se supiera).
 */
export function SaldarTodoHoja({ nombre, plan, onClose, onHecho, onFallo }: {
  nombre: string;
  plan: readonly PagoPendiente<CorteDePersona>[];
  onClose: () => void;
  onHecho: (pagos: PagoApuntado[]) => void;
  /** Cuántos pagos se quedaron apuntados: si alguno, hay que volver a pedir la persona. */
  onFallo: (quedaron: number) => void;
}) {
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const saldar = async () => {
    setSending(true);
    setError(null);
    const intentados: PagoApuntado[] = [];
    try {
      for (const p of plan) {
        const pago = { grupo: p.corte.grupo, id: crypto.randomUUID() };
        intentados.push(pago);
        await postJson("/api/grupos/pago", { ...pago, de: p.de, a: p.a, importe: Number(p.importe.toFixed(2)), divisa: p.divisa, fecha: instantFor(todayKey()), nota: "" });
      }
    } catch {
      const quedan = await quitarPagos(intentados);
      setSending(false);
      setError(ta.saldarFallo);
      return onFallo(quedan.length);
    }
    setSending(false);
    onHecho(intentados);
  };
  return (
    <Sheet title={ta.saldarTitulo(nombre)} onClose={onClose} onSubmit={() => void saldar()}>
      <p className="empty">{ta.saldarMensaje(plan.length)}</p>
      <ul className="per-plan">
        {plan.map((p) => (
          <li className="gru-deuda" key={`${p.corte.grupo}-${p.divisa}`}>
            <span className="fila-t">
              <b>{nombreDelCorte(p.corte)}</b>
              <span>{(p.pagasTu ? ta.lePagas : ta.tePaga)(nombre, `${p.corte.convertido ? "≈ " : ""}${moneyCompleto(p.importe, p.divisa)}`)}</span>
            </span>
            <span className={p.pagasTu ? "amt" : "amt in"}>
              <MontoCompleto importe={p.importe} divisa={p.divisa} />
            </span>
          </li>
        ))}
      </ul>
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <button className="btn-p" type="submit" disabled={sending}>
        {sending ? t.grp.guardando : ta.saldarBoton(plan.length)}
      </button>
    </Sheet>
  );
}

// ─── Estadísticas ──────────────────────────────────────────────────────────────────────────────────────────────

/** Lo que gastaron juntos: las de un grupo con los gastos donde están los dos, y lo que se deben en cada grupo. */
export function EstadisticasDePersona({ data, filtro }: { data: PersonaDetalle; filtro: string }) {
  const gastos = useMemo(() => gastosJuntos(data, filtro), [data, filtro]);
  const convertir = useMemo(() => conversorDeTasas(data.tasas, data.divisaBase), [data.tasas, data.divisaBase]);
  const nombres = useMemo(() => new Map<string, string>(data.gastos.map((g) => [`${g.grupo}|${g.pagadoPorClave}`, g.pagadoPor])), [data.gastos]);
  const barras = filtro === TODOS ? barrasPorGrupo(data.cortes) : [];
  const nombre = (clave: string) => (clave === YO ? t.grp.tu : who(clave === ELLA ? data.nombre : (nombres.get(clave) ?? "")));
  return (
    <PanelDeEstadisticas
      gastos={gastos}
      divisaGrupo={enFiltro(data.cortes, filtro)[0]?.divisa ?? data.divisaBase}
      yo={YO}
      destino={data.divisaPrincipal ?? undefined}
      convertir={convertir}
      nombre={nombre}
      rotuloTotal={ta.totalJuntos}
      extra={
        barras.length > 0 ? (
          <section className="cd gest-quien" aria-label={ta.porGrupo}>
            <h2>{ta.porGrupo}</h2>
            <ul>
              {barras.map((b) => (
                <li key={b.corte.grupo}>
                  <span className="gest-quien-t">
                    <b>{nombreDelCorte(b.corte)}</b>
                    <span>
                      {b.neto
                        .map((n) => (n.centimos > 0 ? tp.teDebe : tp.leDebes)(`${b.corte.convertido ? "≈ " : ""}${moneyCompleto(Math.abs(n.centimos) / 100, n.divisa)}`))
                        .join(" · ")}
                    </span>
                  </span>
                  <span className="bar" aria-hidden="true">
                    <i style={{ width: `${b.parte * 100}%` }} />
                  </span>
                </li>
              ))}
            </ul>
          </section>
        ) : null
      }
    />
  );
}
