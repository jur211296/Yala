/**
 * «Nuevo presupuesto» en pasos (`AsistentePresupuesto` de la app): qué cuenta, cada cuánto se renueva, el tope —con lo que gastaste el
 * período anterior y tres atajos—, el nombre, los avisos y un resumen donde cada respuesta se cambia con un toque. «Usar formulario» se
 * lleva lo respondido.
 */
import { useEffect, useId, useMemo, useState, type ReactNode } from "react";
import { Check, ChevronLeft, ChevronRight, X } from "lucide-react";
import { addDays } from "../../../../../shared-core/src/logic/dates";
import { texts } from "../../i18n";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tCuentas } from "../../i18n/areas/cuentas";
import { tPresupuestos as tb } from "../../i18n/areas/presupuestos";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { getJson, guardarPresupuesto, type DatosPresupuesto, type GastadoDelPeriodo } from "../api";
import { simboloPorNombre } from "../categorias";
import { Campo, Campos, numeroDe, textoDeFallo, useOpciones } from "../formulario";
import { conHuecos, Dinero } from "../flujo/piezas";
import { money, named } from "../format";
import { Hoja } from "../Hoja";
import { limiteAlGuardar, LimiteDelPlan, useLimite } from "../PlanGratis/LimiteDelPlan";
import { LIMITE_PRESUPUESTOS } from "../planGratis";
import { mensajeAlCrear, MONEDAS, rango, type BorradorP } from "../PresupuestoDetalle";
import { ALERTAS_AL_CREAR } from "./Alertas";
import { useLimiteEnMoneda } from "./moneda";

const t = texts();
const ta = tPres.asistente;
const tcf = tCuentas.form;

type Periodo = NonNullable<DatosPresupuesto["periodo"]>;
type Paso = "alcance" | "categorias" | "periodo" | "fechas" | "tope" | "nombre" | "aviso" | "resumen";

export interface Respuestas {
  alcance: "todos" | "algunas";
  subcategorias: string[];
  periodo: Periodo;
  desde: string;
  hasta: string;
  limite: string;
  divisa: string;
  /** `null`: el que se sugiere. */
  nombre: string | null;
  alertas: number[];
}

/** Los días de uno de fechas propias si no se tocan (`AsistentePresupuestoEstado`). */
const DIAS_DE_UNO_SUELTO = 14;

export const respuestasIniciales = (hoy: string, divisa: string, periodo: Periodo): Respuestas => ({
  alcance: "todos",
  subcategorias: [],
  periodo,
  desde: hoy,
  hasta: addDays(hoy, DIAS_DE_UNO_SUELTO),
  limite: "",
  divisa,
  nombre: null,
  alertas: [...ALERTAS_AL_CREAR],
});

/** Los pasos según lo respondido: las categorías y las fechas solo si hacen falta. */
export function pasosDe(r: Pick<Respuestas, "alcance" | "periodo">): Paso[] {
  return ["alcance", ...(r.alcance === "algunas" ? (["categorias"] as const) : []), "periodo", ...(r.periodo === "unique" ? (["fechas"] as const) : []), "tope", "nombre", "aviso", "resumen"];
}

/** Los tres atajos del tope: lo mismo, 10 % y 20 % menos, redondeados hacia arriba. Sin repetidos ni ceros. */
export function atajosDelTope(gastado: number): { como: "loMismo" | "menos10" | "menos20"; monto: number }[] {
  const vistos = new Set<number>();
  return ([["loMismo", 100], ["menos10", 90], ["menos20", 80]] as const).flatMap(([como, pct]) => {
    // En céntimos enteros: 0.9 × 700 no da 630 justo y subiría un escalón.
    const v = Math.round(gastado * pct) / 100;
    const paso = v < 100 ? 10 : v < 1_000 ? 50 : v < 10_000 ? 100 : 1_000;
    const monto = Math.ceil(v / paso) * paso;
    if (monto <= 0 || vistos.has(monto)) return [];
    vistos.add(monto);
    return [{ como, monto }];
  });
}

/** El nombre que se propone: el del período si cuenta todo; con una o dos categorías, las suyas. */
export function nombreSugerido(r: Pick<Respuestas, "alcance" | "periodo">, categorias: readonly string[]): string {
  if (r.alcance === "todos") return ta.nombres[r.periodo];
  if (categorias.length === 1) return categorias[0]!;
  return categorias.length === 2 ? conTexto(ta.nombreUnido, categorias[0]!, categorias[1]!) : ta.nombreSuelto;
}

/** Lo gastado en lo que se eligió: todo, o la suma de sus subcategorías. */
export function gastadoEn(g: GastadoDelPeriodo, r: Pick<Respuestas, "alcance" | "subcategorias">): number {
  return r.alcance === "todos" ? g.total : Math.round(r.subcategorias.reduce((a, s) => a + (g.por_subcategoria[s] ?? 0), 0) * 100) / 100;
}

const TIPO = { weekly: "semanal", monthly: "mensual", yearly: "anual" } as const;

/** Lo gastado en un período, o `null` mientras llega o si no llegó: el asistente sigue sin esa ayuda. */
function useGastado(periodo: keyof typeof TIPO | null, desplazamiento: number, divisa: string): GastadoDelPeriodo | null {
  const clave = periodo && `/api/presupuestos/gastado?periodo=${TIPO[periodo]}&desplazamiento=${desplazamiento}&divisa=${divisa}`;
  const [g, setG] = useState<{ clave: string; r: GastadoDelPeriodo } | null>(null);
  useEffect(() => {
    if (!clave) return;
    let vivo = true;
    getJson<GastadoDelPeriodo>(clave).then(
      (r) => vivo && setG({ clave, r }),
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, [clave]);
  return g && g.clave === clave ? g.r : null;
}

function Opcion({ grupo, elegida, titulo, nota, onElegir }: { grupo: string; elegida: boolean; titulo: string; nota?: string; onElegir: () => void }) {
  return (
    <label className="fm-campo pre-op">
      <input type="radio" name={grupo} checked={elegida} onChange={onElegir} />
      <span>
        <b>{titulo}</b>
        {nota ? <small>{nota}</small> : null}
      </span>
    </label>
  );
}

export function AsistenteDePresupuesto({ hoy, divisa, periodo, onCerrar, onFormulario, onGuardado }: {
  hoy: string;
  divisa: string;
  /** El tipo que se está viendo: con ese empieza. */
  periodo: Periodo;
  onCerrar: () => void;
  onFormulario: (inicial: Partial<BorradorP>) => void;
  onGuardado: (id: string, mensaje: string, periodo: Periodo) => void;
}) {
  const uid = useId();
  const [inicial] = useState(() => respuestasIniciales(hoy, divisa, periodo));
  const [r, setR] = useState<Respuestas>(inicial);
  const [paso, setPaso] = useState<Paso>("alcance");
  /** Se cambia una respuesta desde el resumen: al continuar, se vuelve a él. */
  const [corrige, setCorrige] = useState(false);
  const [saliendo, setSaliendo] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [frenado, setFrenado] = useState(false);
  const alCrear = useLimite("presupuestos", true);
  const limite = frenado ? LIMITE_PRESUPUESTOS : alCrear;
  const opciones = useOpciones();
  const poner = (c: Partial<Respuestas>) => {
    setR((x) => ({ ...x, ...c }));
    setError(null);
  };

  const categorias = useMemo(
    () =>
      (opciones && opciones !== "error" ? opciones.categorias : [])
        .filter((c) => !c.es_ingreso && !c.oculta)
        .map((c) => ({ ...c, subs: c.subcategorias.filter((s) => !s.oculta).map((s) => s.id) }))
        .filter((c) => c.subs.length > 0),
    [opciones],
  );
  const elegidas = categorias.filter((c) => c.subs.some((s) => r.subcategorias.includes(s)));
  const nombres = elegidas.map((c) => named(c.nombre));
  const sugerido = nombreSugerido(r, nombres);
  const nombre = r.nombre ?? sugerido;
  const esteMes = useGastado(paso === "categorias" ? "monthly" : null, 0, r.divisa);
  const anterior = useGastado(paso === "tope" && r.periodo !== "unique" ? r.periodo : null, -1, r.divisa);

  /** La persona eligió la moneda: el formulario ya no la cambia por la de una cuenta. */
  const [divisaElegida, setDivisaElegida] = useState(false);
  const enMoneda = useLimiteEnMoneda();
  /** El tope puesto pasa a la moneda nueva al cambio de hoy. Sin la tasa, la moneda se queda como estaba. */
  const elegirDivisa = async (divisa: string) => {
    setError(null);
    try {
      const limite = await enMoneda.convertir(r.limite, r.divisa, divisa);
      if (limite === null) return;
      setDivisaElegida(true);
      poner({ divisa, limite });
    } catch {
      setError(t.app.noCargo);
    }
  };

  const pasos = pasosDe(r);
  const i = pasos.indexOf(paso);
  const tocado = JSON.stringify(r) !== JSON.stringify(inicial);
  const cerrar = () => (tocado && !saliendo ? setSaliendo(true) : onCerrar());
  const ir = (a: Paso) => {
    setError(null);
    setPaso(a);
  };
  const atras = () => {
    if (corrige) {
      setCorrige(false);
      return ir("resumen");
    }
    ir(pasos[i - 1]!);
  };
  const monto = numeroDe(r.limite);
  const falta = (p: Paso): string | null => {
    if (p === "categorias" && elegidas.length === 0) return ta.categorias.detalle;
    if (p === "fechas" && !r.desde) return tb.form.errores.desde;
    if (p === "fechas" && (!r.hasta || r.hasta < r.desde)) return tb.form.errores.hasta;
    if (p === "tope" && !(monto !== null && monto > 0)) return tb.form.errores.limite;
    if (p === "nombre" && !nombre.trim()) return tcf.errores.nombre;
    return null;
  };
  const crear = async () => {
    setOcupado(true);
    setError(null);
    try {
      const g = await guardarPresupuesto(null, {
        nombre: nombre.trim(),
        limite: monto!,
        divisa: r.divisa,
        periodo: r.periodo,
        ...(r.periodo === "unique" ? { desde: r.desde, hasta: r.hasta } : {}),
        subcategorias: r.alcance === "algunas" ? r.subcategorias : [],
        alertas: r.alertas,
      });
      onGuardado(g.id, mensajeAlCrear(g), r.periodo);
    } catch (err) {
      setFrenado(limiteAlGuardar(err) !== null);
      setError(textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  const seguir = () => {
    if (enMoneda.convirtiendo) return;
    const que = falta(paso);
    if (que) return setError(que);
    if (paso === "resumen") {
      // Una respuesta que se cambió pudo abrir un paso que aún no se contestó.
      const pendiente = pasos.find((p) => falta(p));
      if (pendiente) {
        setCorrige(true);
        setPaso(pendiente);
        return setError(falta(pendiente));
      }
      return void crear();
    }
    const siguiente = pasos[i + 1]!;
    // Al corregir, «Algunas» y «Una sola vez» llevan antes a su paso.
    if (corrige && siguiente !== "categorias" && siguiente !== "fechas") {
      setCorrige(false);
      return ir("resumen");
    }
    ir(siguiente);
  };
  const cambiar = (p: Paso) => {
    setCorrige(true);
    ir(p);
  };
  const usarFormulario = () =>
    onFormulario({
      nombre: r.nombre ?? (i > pasos.indexOf("tope") ? sugerido : ""),
      limite: r.limite,
      ...(divisaElegida ? { divisa: r.divisa } : {}),
      periodo: r.periodo,
      ...(r.periodo === "unique" ? { desde: r.desde, hasta: r.hasta } : {}),
      subcategorias: r.alcance === "algunas" ? r.subcategorias : [],
      alertas: r.alertas,
    });

  const textos: Record<Paso, { titulo: string; detalle?: string }> = {
    alcance: ta.alcance,
    categorias: ta.categorias,
    periodo: ta.periodo,
    fechas: ta.fechas,
    tope: { titulo: ta.tope[r.periodo], detalle: ta.tope.redondo },
    nombre: ta.nombre,
    aviso: ta.aviso,
    resumen: ta.resumen,
  };
  const renueva = r.periodo === "unique" ? ta.periodo.unaVez : tPres.periodos[TIPO[r.periodo]];
  const avisa = r.alertas.length === 0 ? ta.sinAvisos : r.alertas.length === 1 ? ta.aviso.dice100 : ta.aviso.dice75;

  let cuerpo: ReactNode = null;
  if (paso === "alcance") {
    cuerpo = (
      <Campos>
        <Opcion grupo={`${uid}-a`} elegida={r.alcance === "todos"} titulo={ta.alcance.todos} nota={ta.alcance.todosNota} onElegir={() => poner({ alcance: "todos" })} />
        <Opcion grupo={`${uid}-a`} elegida={r.alcance === "algunas"} titulo={ta.alcance.algunas} nota={ta.alcance.algunasNota} onElegir={() => poner({ alcance: "algunas" })} />
      </Campos>
    );
  } else if (paso === "categorias") {
    cuerpo =
      opciones === "error" ? (
        <p className="empty">{t.app.noCargo}</p>
      ) : opciones === null ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : categorias.length === 0 ? (
        <p className="empty">{ta.sinCategorias}</p>
      ) : (
        <div className="pre-as-cats" role="group" aria-label={ta.categorias.titulo}>
          {categorias.map((c) => {
            const on = elegidas.includes(c);
            const s = simboloPorNombre(null, null, { sf: c.icono ?? "tag.fill", color: c.color ?? "var(--fill)" });
            const lleva = esteMes ? c.subs.reduce((a, x) => a + (esteMes.por_subcategoria[x] ?? 0), 0) : 0;
            return (
              <button key={c.id} type="button" aria-pressed={on} onClick={() => poner({ subcategorias: on ? r.subcategorias.filter((x) => !c.subs.includes(x)) : [...r.subcategorias, ...c.subs] })}>
                <span className="circ" style={{ background: s.color }} aria-hidden="true">
                  <s.Icono size={18} strokeWidth={2.2} aria-hidden={true} focusable={false} />
                </span>
                <b>{named(c.nombre)}</b>
                <small>{lleva > 0 ? conHuecos(ta.categorias.llevas, <Dinero importe={lleva} divisa={r.divisa} />) : "\u00a0"}</small>
                {on ? <Check className="pre-as-si" aria-hidden={true} focusable={false} /> : null}
              </button>
            );
          })}
        </div>
      );
  } else if (paso === "periodo") {
    cuerpo = (
      <Campos>
        {(["weekly", "monthly", "yearly", "unique"] as const).map((p) => (
          <Opcion key={p} grupo={`${uid}-p`} elegida={r.periodo === p} titulo={p === "unique" ? ta.periodo.unaVez : tPres.periodos[TIPO[p]]} nota={ta.periodo.notas[p]} onElegir={() => poner({ periodo: p })} />
        ))}
      </Campos>
    );
  } else if (paso === "fechas") {
    cuerpo = (
      <Campos>
        <Campo etiqueta={ta.fechas.desde} htmlFor={`${uid}-d`}>
          <input id={`${uid}-d`} type="date" value={r.desde} onChange={(e) => poner({ desde: e.target.value })} />
        </Campo>
        <Campo etiqueta={ta.fechas.hasta} htmlFor={`${uid}-h`}>
          <input id={`${uid}-h`} type="date" value={r.hasta} min={r.desde || undefined} onChange={(e) => poner({ hasta: e.target.value })} />
        </Campo>
      </Campos>
    );
  } else if (paso === "tope") {
    const gastado = anterior ? gastadoEn(anterior, r) : 0;
    cuerpo = (
      <>
        <Campos>
          <Campo etiqueta={tb.limite} htmlFor={`${uid}-l`}>
            <input id={`${uid}-l`} inputMode="decimal" value={r.limite} placeholder="0.00" autoComplete="off" disabled={enMoneda.convirtiendo} onChange={(e) => { enMoneda.escribio(); poner({ limite: e.target.value }); }} />
          </Campo>
          <Campo etiqueta={tcf.moneda} htmlFor={`${uid}-m`}>
            <select id={`${uid}-m`} value={r.divisa} disabled={enMoneda.convirtiendo} onChange={(e) => void elegirDivisa(e.target.value)}>
              {MONEDAS.map((x) => (
                <option key={x} value={x}>
                  {x}
                </option>
              ))}
            </select>
          </Campo>
        </Campos>
        {gastado > 0 && r.periodo !== "unique" ? (
          <div className="pre-as-ant">
            <p>
              {anterior!.aproximado ? "≈ " : ""}
              {conHuecos(ta.gastaste[r.periodo], <Dinero importe={gastado} divisa={r.divisa} />)}
            </p>
            <div className="fm-chips">
              {atajosDelTope(gastado).map((a) => (
                <button key={a.como} type="button" aria-pressed={monto === a.monto} disabled={enMoneda.convirtiendo} onClick={() => { enMoneda.escribio(); poner({ limite: String(a.monto) }); }}>
                  {ta[a.como]} · {money(a.monto, r.divisa)}
                </button>
              ))}
            </div>
          </div>
        ) : null}
      </>
    );
  } else if (paso === "nombre") {
    cuerpo = (
      <Campos>
        <Campo etiqueta={ta.nombre.campo} htmlFor={`${uid}-n`}>
          <input id={`${uid}-n`} value={nombre} maxLength={120} autoComplete="off" onChange={(e) => poner({ nombre: e.target.value })} />
        </Campo>
      </Campos>
    );
  } else if (paso === "aviso") {
    cuerpo = (
      <Campos>
        <Opcion grupo={`${uid}-v`} elegida={r.alertas.length > 1} titulo={ta.aviso.en75} nota={ta.aviso.en75Nota} onElegir={() => poner({ alertas: [...ALERTAS_AL_CREAR] })} />
        <Opcion grupo={`${uid}-v`} elegida={r.alertas.length === 1} titulo={ta.aviso.en100} onElegir={() => poner({ alertas: [100] })} />
        <Opcion grupo={`${uid}-v`} elegida={r.alertas.length === 0} titulo={ta.noGracias} onElegir={() => poner({ alertas: [] })} />
      </Campos>
    );
  } else {
    const filas: { p: Paso; k: string; v: ReactNode }[] = [
      { p: r.alcance === "algunas" ? "categorias" : "alcance", k: ta.resumen.cuenta, v: r.alcance === "todos" ? ta.alcance.todos : nombres.join(", ") },
      { p: "periodo", k: ta.resumen.periodo, v: renueva },
      ...(r.periodo === "unique" ? [{ p: "fechas" as const, k: ta.resumen.fechas, v: rango(r, hoy) }] : []),
      { p: "tope", k: ta.resumen.tope, v: money(monto, r.divisa) },
      { p: "nombre", k: ta.resumen.nombre, v: nombre },
      { p: "aviso", k: ta.resumen.avisos, v: avisa },
    ];
    cuerpo = (
      <div className="fm-campos">
        {filas.map((f) => (
          <button key={f.k} type="button" className="fm-campo pre-as-r" title={ta.cambiar} onClick={() => cambiar(f.p)}>
            <span>{f.k}</span>
            <b>{f.v}</b>
            <ChevronRight aria-hidden={true} focusable={false} />
          </button>
        ))}
      </div>
    );
  }

  return (
    <Hoja className="det-sheet fm-hoja pre-as" etiquetadaPor={`${uid}-t`} onClose={cerrar} onSubmit={saliendo || limite !== "cabe" ? undefined : seguir}>
      <div className="det-h">
        <span className="pre-as-n">{saliendo || limite !== "cabe" ? tb.form.nuevo : conTexto(ta.paso, i + 1, pasos.length)}</span>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {typeof limite === "number" ? (
        <>
          <h2 id={`${uid}-t`} className="solo-lectores">
            {tb.form.nuevo}
          </h2>
          <LimiteDelPlan que="presupuestos" hay={limite} onCerrar={onCerrar} />
        </>
      ) : limite === "mirando" ? (
        <div aria-busy="true">
          <h2 id={`${uid}-t`} className="solo-lectores">
            {tb.form.nuevo}
          </h2>
          <div className="skel" />
          <div className="skel" style={{ width: "60%" }} />
        </div>
      ) : saliendo ? (
        <div className="fm-form">
          <h2 id={`${uid}-t`}>{ta.descartarTitulo}</h2>
          <p className="pre-as-d">{ta.pierdes}</p>
          <div className="fm-acciones">
            <button className="btn-s danger" type="button" onClick={onCerrar}>
              {ta.descartar}
            </button>
            <button className="btn-p" type="button" onClick={() => setSaliendo(false)}>
              {ta.seguir}
            </button>
          </div>
        </div>
      ) : (
        <div className="fm-form">
          <progress className="pre-as-b" value={i + 1} max={pasos.length} aria-hidden="true" />
          <div aria-live="polite">
            <h2 id={`${uid}-t`}>{textos[paso].titulo}</h2>
            {textos[paso].detalle ? <p className="pre-as-d">{textos[paso].detalle}</p> : null}
          </div>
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
            <button className="btn-p" type="submit" disabled={ocupado || (paso === "categorias" && elegidas.length === 0)} aria-busy={ocupado}>
              {paso === "resumen" ? (ocupado ? tcf.guardando : ta.crear) : ta.continuar}
            </button>
          </div>
          <button className="pre-as-f" type="button" onClick={usarFormulario} disabled={ocupado}>
            {ta.formulario}
          </button>
        </div>
      )}
    </Hoja>
  );
}
