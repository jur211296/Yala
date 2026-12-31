/**
 * «Nuevo grupo» en pasos (`AsistenteGrupoView` de la app, YAL-936): el nombre —con ideas—, el icono, cómo dividen, si se juntan las
 * deudas, en qué moneda se ven y un resumen donde cada respuesta se cambia con un toque. «Usar formulario» se lleva lo respondido.
 *
 * El grupo se crea con `/api/grupos/nuevo` y lo demás con `/api/grupos/ajustes`. Si lo segundo falla, el grupo ya existe: se dice, se
 * puede reintentar, y cerrar lleva al grupo.
 */
import { useId, useState, type ReactNode } from "react";
import { ChevronLeft, ChevronRight, X } from "lucide-react";
import { MODOS_DE_REPARTO } from "../../../../../shared-core/src/logic/groupSplitModes";
import { texts } from "../../i18n";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tGestion as tx } from "../../i18n/areas/grupos";
import { tAyuda as ty } from "../../i18n/areas/grupos-ayuda";
import { tReparto as tr } from "../../i18n/areas/grupos-reparto";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { tYalaIa } from "../../i18n/areas/yala-ia";
import { postJson } from "../api";
import { enviarDesdeHoja, useHojaViva } from "../envioDesdeHoja";
import { Campo, Campos, Vista } from "../formulario";
import { COLOR_NUEVO, ICONO_NUEVO, idDeGrupoNuevo, MONEDAS, NuevoGrupoHoja, SelectoresDeIconoYColor, textoDeError } from "../GrupoGestion";
import { Hoja } from "../Hoja";
import { apuntarTraido, HojaDeTraer, monedaDelTraido, TraerGrupo } from "../TraerGrupo";
import type { Traido } from "../importarGrupo";
import { AJUSTES_NUEVOS, aplicarAjustes, conIdea, divisaDelGrupo, FaltanAjustes, ICONOS_DEL_ASISTENTE, IDEAS, PASOS, type Paso, type RespuestasDeGrupo } from "./crear";
import "../formulario.css";
import "../presupuestos.css";
import "./asistente-grupo.css";

const t = texts();
const ta = tPres.asistente;

interface Props {
  miNombre: string | null;
  divisaPrincipal?: string | null;
  onClose: () => void;
  /** El grupo ya existe, aunque falte algo suyo: la lista se vuelve a pedir. */
  onCreado?: () => void;
  onDone: (id: string, msg: string) => void;
}

function Opcion({ grupo, elegida, titulo, nota, onElegir }: { grupo: string; elegida: boolean; titulo: string; nota: string; onElegir: () => void }) {
  return (
    <label className="fm-campo pre-op">
      <input type="radio" name={grupo} checked={elegida} onChange={onElegir} />
      <span>
        <b>{titulo}</b>
        <small>{nota}</small>
      </span>
    </label>
  );
}

function AsistenteDeGrupo({ miNombre, divisaPrincipal, onClose, onCreado, onDone, onFormulario }: Props & { onFormulario: (r: RespuestasDeGrupo) => void }) {
  const uid = useId();
  const principal = divisaPrincipal || "PEN";
  const [id] = useState(() => idDeGrupoNuevo());
  const [r, setR] = useState<RespuestasDeGrupo>(() => ({ ...AJUSTES_NUEVOS, nombre: "", yo: miNombre ?? "", icono: ICONO_NUEVO, color: COLOR_NUEVO, divisa: principal }));
  const [paso, setPaso] = useState<Paso>("nombre");
  /** Una idea de nombre ya no cambia el icono. */
  const [aMano, setAMano] = useState(false);
  const [masIconos, setMasIconos] = useState(false);
  /** Se cambia una respuesta desde el resumen: al continuar, se vuelve a él. */
  const [corrige, setCorrige] = useState(false);
  const [saliendo, setSaliendo] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  /** El id del grupo que se creó sin sus ajustes. */
  const [aMedias, setAMedias] = useState<string | null>(null);
  const viva = useHojaViva();

  const i = PASOS.indexOf(paso);
  const poner = (c: Partial<RespuestasDeGrupo>) => {
    setR((x) => ({ ...x, ...c }));
    setError(null);
  };
  const elegirIcono = (c: Partial<RespuestasDeGrupo>) => {
    setAMano(true);
    poner(c);
  };
  const traer = (traido: Traido) => poner({ traido, nombre: r.nombre.trim() ? r.nombre : (traido.grupo.nombre ?? ""), divisa: monedaDelTraido(traido) ?? r.divisa });
  const ir = (p: Paso) => {
    setError(null);
    setPaso(p);
  };
  const cambiar = (p: Paso) => {
    setCorrige(true);
    ir(p);
  };
  const cerrar = () => {
    if (aMedias) return onDone(aMedias, tx.grupoCreado);
    if (ocupado || saliendo || (i === 0 && !r.nombre.trim() && !r.traido)) return onClose();
    setSaliendo(true);
  };
  const atras = () => {
    if (!corrige) return ir(PASOS[i - 1]!);
    setCorrige(false);
    ir("resumen");
  };

  const crear = async () => {
    setOcupado(true);
    setError(null);
    const cuerpo = { id, nombre: r.nombre.trim(), miNombre: r.yo.trim(), divisa: divisaDelGrupo(r, principal), icono: r.icono, color: r.color };
    await enviarDesdeHoja({
      viva,
      titulo: tx.nuevoGrupo,
      detalle: cuerpo.nombre,
      enviar: async () => {
        // El mismo id: si ya se creó, el gateway lo dice y no lo duplica.
        const g = (await postJson<{ grupo: string }>("/api/grupos/nuevo", cuerpo)).grupo || id;
        if (r.traido) apuntarTraido(g, r.traido);
        onCreado?.();
        await aplicarAjustes(g, r);
        onDone(g, tx.grupoCreado);
      },
      alFallar: (err) => (err instanceof FaltanAjustes ? setAMedias(err.grupo) : setError(textoDeError(err))),
      textoDe: (err) => (err instanceof FaltanAjustes ? ty.sinAjustes : textoDeError(err)),
      hecho: tx.grupoCreado,
    });
    setOcupado(false);
  };
  const seguir = () => {
    if (paso === "nombre" || paso === "resumen") {
      const falta = !r.nombre.trim() ? tx.errores.nombre! : !r.yo.trim() ? tx.errores.miNombre! : null;
      if (falta) {
        if (paso === "resumen") cambiar("nombre");
        return setError(falta);
      }
    }
    if (paso === "resumen") return void crear();
    if (corrige) {
      setCorrige(false);
      return ir("resumen");
    }
    ir(PASOS[i + 1]!);
  };

  const monedaDicha = r.unaSolaMoneda ? `${ty.moneda.una} · ${r.divisa}` : ty.moneda.cada;
  let cuerpo: ReactNode;
  if (paso === "nombre") {
    cuerpo = (
      <>
        <Campos>
          <Campo etiqueta={tx.nombre} htmlFor={`${uid}-n`}>
            <input id={`${uid}-n`} value={r.nombre} placeholder={tx.nombrePh} maxLength={120} autoComplete="off" autoFocus onChange={(e) => poner({ nombre: e.target.value })} />
          </Campo>
          {miNombre?.trim() ? null : (
            <Campo etiqueta={tx.tuNombre} htmlFor={`${uid}-y`}>
              <input id={`${uid}-y`} value={r.yo} maxLength={80} autoComplete="nickname" onChange={(e) => poner({ yo: e.target.value })} />
            </Campo>
          )}
        </Campos>
        <div className="agr-ideas" role="group" aria-label={ty.ideas}>
          {IDEAS.map((idea) => (
            <button
              key={idea.id}
              type="button"
              aria-pressed={r.nombre === ty.idea[idea.id]}
              onClick={() => {
                setR((x) => conIdea(x, idea, ty.idea[idea.id], aMano));
                setError(null);
              }}
            >
              <Vista icono={idea.icono} color={idea.color} tam={28} />
              {ty.idea[idea.id]}
            </button>
          ))}
        </div>
        <TraerGrupo traido={r.traido ?? null} onQuitar={() => poner({ traido: null })} />
      </>
    );
  } else if (paso === "icono") {
    cuerpo = (
      <>
        <div className="agr-iconos" role="group" aria-label={ty.pasos.icono.titulo}>
          {ICONOS_DEL_ASISTENTE.map((x, n) => (
            <button key={x.icono} type="button" aria-label={ty.iconoN(n + 1)} aria-pressed={r.icono === x.icono && r.color === x.color} onClick={() => elegirIcono(x)}>
              <Vista icono={x.icono} color={x.color} tam={48} />
            </button>
          ))}
        </div>
        {masIconos ? (
          <SelectoresDeIconoYColor icono={r.icono} color={r.color} setIcono={(icono) => elegirIcono({ icono })} setColor={(color) => elegirIcono({ color })} />
        ) : (
          <button className="pre-as-f" type="button" onClick={() => setMasIconos(true)}>
            {ty.masIconos}
          </button>
        )}
      </>
    );
  } else if (paso === "reparto") {
    cuerpo = (
      <Campos>
        {MODOS_DE_REPARTO.map((m) => (
          <Opcion key={m} grupo={`${uid}-r`} elegida={r.reparto === m} titulo={tr[m]} nota={ty.repartoNota[m]} onElegir={() => poner({ reparto: m })} />
        ))}
      </Campos>
    );
  } else if (paso === "deudas") {
    cuerpo = (
      <Campos>
        <Opcion grupo={`${uid}-d`} elegida={r.menosPagos} titulo={ty.deudas.si} nota={ty.deudas.siNota} onElegir={() => poner({ menosPagos: true })} />
        <Opcion grupo={`${uid}-d`} elegida={!r.menosPagos} titulo={ty.deudas.no} nota={ty.deudas.noNota} onElegir={() => poner({ menosPagos: false })} />
      </Campos>
    );
  } else if (paso === "moneda") {
    cuerpo = (
      <Campos>
        <Opcion grupo={`${uid}-m`} elegida={!r.unaSolaMoneda} titulo={ty.moneda.cada} nota={ty.moneda.cadaNota} onElegir={() => poner({ unaSolaMoneda: false })} />
        <Opcion grupo={`${uid}-m`} elegida={r.unaSolaMoneda} titulo={ty.moneda.una} nota={ty.moneda.unaNota} onElegir={() => poner({ unaSolaMoneda: true })} />
        {r.unaSolaMoneda ? (
          <Campo etiqueta={ty.moneda.elegir} htmlFor={`${uid}-c`}>
            <select id={`${uid}-c`} value={r.divisa} onChange={(e) => poner({ divisa: e.target.value })}>
              {[...new Set([principal, ...MONEDAS])].map((c) => (
                <option key={c} value={c}>
                  {c}
                </option>
              ))}
            </select>
          </Campo>
        ) : null}
      </Campos>
    );
  } else {
    const filas: { p: Paso; k: string; v: string }[] = [
      { p: "nombre", k: ty.resumen.nombre, v: r.nombre.trim() },
      { p: "reparto", k: ty.resumen.reparto, v: tr[r.reparto] },
      { p: "deudas", k: ty.resumen.deudas, v: r.menosPagos ? ty.deudas.si : ty.deudas.no },
      { p: "moneda", k: ty.resumen.moneda, v: monedaDicha },
    ];
    cuerpo = (
      <div className="fm-campos">
        {filas.map((f) => (
          <button key={f.p} type="button" className="fm-campo pre-as-r" title={ta.cambiar} onClick={() => cambiar(f.p)}>
            <span>{f.k}</span>
            <b>{f.v}</b>
            <ChevronRight aria-hidden={true} focusable={false} />
          </button>
        ))}
      </div>
    );
  }
  const tarjeta = (
    <>
      <Vista icono={r.icono} color={r.color} tam={44} />
      <span>
        <b>{r.nombre.trim()}</b>
        {i >= PASOS.indexOf("reparto") ? <small>{tr[r.reparto]}</small> : null}
      </span>
    </>
  );

  return (
    <Hoja className="det-sheet fm-hoja pre-as" etiquetadaPor={`${uid}-t`} onClose={cerrar} onSubmit={saliendo ? undefined : aMedias ? () => void crear() : seguir}>
      <div className="det-h">
        <span className="pre-as-n">{saliendo || aMedias ? tx.nuevoGrupo : conTexto(ta.paso, i + 1, PASOS.length)}</span>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {aMedias ? (
        <div className="fm-form">
          <h2 id={`${uid}-t`}>{r.nombre.trim()}</h2>
          <p className="pre-as-d" role="alert">
            {ty.sinAjustes}
          </p>
          <div className="fm-acciones">
            <button className="btn-s" type="button" disabled={ocupado} onClick={cerrar}>
              {tYalaIa.verGrupo}
            </button>
            <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
              {ocupado ? t.grp.guardando : t.app.reintentar}
            </button>
          </div>
        </div>
      ) : saliendo ? (
        <div className="fm-form">
          <h2 id={`${uid}-t`}>{ty.descartarTitulo}</h2>
          <p className="pre-as-d">{ta.pierdes}</p>
          <div className="fm-acciones">
            <button className="btn-s danger" type="button" onClick={onClose}>
              {ta.descartar}
            </button>
            <button className="btn-p" type="button" onClick={() => setSaliendo(false)}>
              {ta.seguir}
            </button>
          </div>
        </div>
      ) : (
        <div className="fm-form">
          <progress className="pre-as-b" value={i + 1} max={PASOS.length} aria-hidden="true" />
          <div aria-live="polite">
            <h2 id={`${uid}-t`}>{ty.pasos[paso].titulo}</h2>
            <p className="pre-as-d">{ty.pasos[paso].detalle}</p>
          </div>
          {paso === "nombre" ? null : paso === "resumen" ? (
            <button className="agr-tarjeta" type="button" title={ty.resumen.icono} onClick={() => cambiar("icono")}>
              {tarjeta}
              <ChevronRight aria-hidden={true} focusable={false} />
            </button>
          ) : (
            <div className="agr-tarjeta">{tarjeta}</div>
          )}
          {cuerpo}
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            {i > 0 ? (
              <button className="btn-s fm-izq" type="button" onClick={atras} disabled={ocupado}>
                <ChevronLeft aria-hidden={true} focusable={false} />
                {ta.atras}
              </button>
            ) : null}
            <button className="btn-p" type="submit" disabled={ocupado || (paso === "nombre" && !r.nombre.trim())} aria-busy={ocupado}>
              {paso === "resumen" ? (ocupado ? t.grp.guardando : ty.crear) : ta.continuar}
            </button>
          </div>
          <button className="pre-as-f" type="button" onClick={() => onFormulario(r)} disabled={ocupado}>
            {ta.formulario}
          </button>
        </div>
      )}
      <HojaDeTraer onTraer={traer} />
    </Hoja>
  );
}

/** «Nuevo grupo» en Grupos: el asistente y, con «Usar formulario», el formulario con lo respondido. */
export function NuevoGrupo(p: Props) {
  const [respuestas, setRespuestas] = useState<RespuestasDeGrupo | null>(null);
  return respuestas ? <NuevoGrupoHoja {...p} respuestas={respuestas} /> : <AsistenteDeGrupo {...p} onFormulario={setRespuestas} />;
}
