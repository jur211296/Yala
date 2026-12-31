/**
 * «Compartido» en un pendiente (YAL-852), como el acceso de la app (`AccesoCompartido`): se elige un grupo o una persona, o se
 * crea un grupo, y se abre el gasto de grupo con lo que trae el pendiente. Al guardarlo, el pendiente se va.
 *
 * `ConQuien` y `CompartirNuevo` sirven también a «Compartido» en un registro nuevo (YAL-867): ahí no hay nada guardado que quitar.
 */
import { useEffect, useState } from "react";
import { Plus, UserRound, Users } from "lucide-react";
import { texts } from "../i18n";
import { tBandejaGrupos as tg } from "../i18n/areas/bandeja-grupos";
import { getJson, prepararParaGrupo, type GrupoDetalle } from "./api";
import { creados, quitarElPendiente } from "./compartirMotor";
import { NuevoGrupoHoja } from "./GrupoGestion";
import { ExpenseSheet, Sheet, type GastoInicial, type ListaGrupos } from "./Grupos";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "./simbolos";

const t = texts();

export function CompartirPendiente({ id, inicial, antes, textoDeFallo, onClose, onHecho }: {
  id: string;
  inicial: GastoInicial;
  /** Lo que haya que guardar del pendiente antes de llevarlo (lo corregido y sin guardar). */
  antes: () => Promise<unknown>;
  textoDeFallo: (err: unknown) => string;
  onClose: () => void;
  onHecho: (mensaje: string, resuelto: boolean) => void;
}) {
  const [grupo, setGrupo] = useState<GrupoDetalle | null>(null);
  // El gasto ya se creó y el pendiente no se fue: solo falta quitarlo.
  const [hecho] = useState(() => creados.get(id));
  useEffect(() => {
    if (!hecho) return;
    let vigente = true;
    void quitarElPendiente(id, hecho.grupo, hecho.gasto).then((ido) => vigente && onHecho(ido ? t.grp.gastoHecho : tg.pendienteSigue, ido));
    return () => {
      vigente = false;
    };
  }, []);

  if (!grupo) return <ConQuien espera={hecho !== undefined} onClose={onClose} onGrupo={setGrupo} />;
  return (
    <ExpenseSheet
      data={grupo}
      inicial={inicial}
      onClose={onClose}
      preparar={async () => {
        try {
          await antes();
          return await prepararParaGrupo(id, grupo.id);
        } catch (err) {
          return { error: textoDeFallo(err) };
        }
      }}
      onDone={async (mensaje, gasto) => {
        const ido = await quitarElPendiente(id, grupo.id, gasto);
        onHecho(ido ? mensaje : tg.pendienteSigue, ido);
      }}
    />
  );
}

/** «Compartido» en un registro nuevo (NUEVO-07): con quién, y el gasto de grupo con lo escrito. El registro personal no se guarda. */
export function CompartirNuevo({ inicial, onClose, onHecho }: { inicial: GastoInicial; onClose: () => void; onHecho: (mensaje: string) => void }) {
  const [grupo, setGrupo] = useState<GrupoDetalle | null>(null);
  if (!grupo) return <ConQuien onClose={onClose} onGrupo={setGrupo} />;
  return <ExpenseSheet data={grupo} inicial={inicial} onClose={onClose} onDone={onHecho} />;
}

/** «¿Con quién lo compartes?»: un grupo, una persona o un grupo nuevo. `espera`: aún no se pregunta. */
function ConQuien({ espera = false, onClose, onGrupo }: { espera?: boolean; onClose: () => void; onGrupo: (g: GrupoDetalle) => void }) {
  const [lista, setLista] = useState<ListaGrupos | null>(null);
  const [lado, setLado] = useState<"grupo" | "persona">("grupo");
  const [creando, setCreando] = useState(false);
  const [abriendo, setAbriendo] = useState(false);
  const [error, setError] = useState<string | null>(null);
  useEffect(() => {
    if (espera) return;
    let vigente = true;
    getJson<ListaGrupos>("/api/grupos").then(
      (r) => vigente && setLista(r),
      () => vigente && setError(t.grp.noDisponible),
    );
    return () => {
      vigente = false;
    };
  }, []);

  const elegir = async (g: string) => {
    setAbriendo(true);
    setError(null);
    try {
      onGrupo(await getJson<GrupoDetalle>(`/api/grupos/detalle?id=${encodeURIComponent(g)}`));
    } catch {
      setError(t.grp.noDisponible);
    } finally {
      setAbriendo(false);
      setCreando(false);
    }
  };

  if (creando) return <NuevoGrupoHoja miNombre={lista?.miNombre ?? null} divisaPrincipal={lista?.divisaPrincipal} onClose={() => setCreando(false)} onDone={(g) => void elegir(g)} />;

  const grupos = (lista?.grupos ?? []).filter((g) => !g.archivado);
  const personas = lista ? [...lista.personas.activas, ...lista.personas.liquidadas].filter((p) => p.propio) : [];
  return (
    <Sheet title={tg.conQuien} onClose={onClose}>
      <span className="seg" role="group" aria-label={tg.compartirCon}>
        {(["grupo", "persona"] as const).map((x) => (
          <button key={x} type="button" aria-pressed={lado === x} onClick={() => setLado(x)}>
            {tg[x]}
          </button>
        ))}
      </span>
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : !lista ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : (
        <ul className="bd-quien" inert={abriendo}>
          {lado === "grupo"
            ? grupos.map((g) => {
                const Icono = iconoLucide(g.icono, "person.2.fill");
                return (
                  <li key={g.id}>
                    <button type="button" className="band-b" onClick={() => void elegir(g.id)}>
                      <span className="circ" style={{ background: colorSeguro(g.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
                        <Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
                      </span>
                      <span className="fila-t">
                        <b>{g.nombre || t.grp.sinNombre}</b>
                      </span>
                    </button>
                  </li>
                );
              })
            : personas.map((p) => (
                <li key={p.id}>
                  <button type="button" className="band-b" onClick={() => void elegir(p.propio!)}>
                    <span className="circ" style={{ background: COLOR_POR_DEFECTO }} aria-hidden="true">
                      <UserRound size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
                    </span>
                    <span className="fila-t">
                      <b>{p.nombre || t.grp.sinNombre}</b>
                    </span>
                  </button>
                </li>
              ))}
        </ul>
      )}
      {lista && lado === "grupo" && !grupos.length ? <p className="bd-pista">{tg.sinGrupos}</p> : null}
      {lista && lado === "persona" ? <p className="bd-pista">{tg.personasNota}</p> : null}
      {lista && lado === "grupo" ? (
        <button className="btn-s" type="button" disabled={abriendo} onClick={() => setCreando(true)}>
          <Plus aria-hidden={true} focusable={false} />
          {tg.crearGrupo}
        </button>
      ) : null}
    </Sheet>
  );
}

/** El botón que la abre, en el formulario del pendiente. */
export function BotonCompartido({ onAbrir }: { onAbrir: () => void }) {
  return (
    <button className="btn-s bd-luego" type="button" onClick={onAbrir}>
      <Users aria-hidden={true} focusable={false} />
      {tg.compartido}
    </button>
  );
}
