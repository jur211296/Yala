/**
 * Presupuestos (lote 2b), en lectura. Las cifras son las de la pantalla de Presupuestos del iPhone: las calcula
 * `estado_presupuestos` del núcleo compartido (`shared-core/src/logic/budgets.ts`, paridad en `mcp/test/golden.test.ts`).
 *
 * Rediseño del 28-dic-2026 (pieza 7): arriba, lo que te queda entre todos si se pueden sumar (`totalDePresupuestos`); debajo,
 * una lista con lo que te queda en cada uno, los pasados primero y en rosa; los inactivos, aparte. Desde 1.121 px el
 * detalle va al costado y, sin elegir ninguno, enseña el primero; más angosto se abre en su hoja. El ícono y el color son
 * los de lo que cuenta el presupuesto, como en la app (los manda el servidor).
 *
 * Lote 9 de la auditoría del 16-dic-2026: cada fila abre su detalle (`PresupuestoDetalle`, en `/presupuestos/<id>`),
 * lleva la estrella si es favorito y dentro de cada sección van por nombre, como en la app. Los días y «Cerrado» salen del `hoy` que manda el servidor en la zona guardada, no del reloj del navegador.
 *
 * Escritura directa, parte 5: «Nuevo presupuesto», arriba de la lista, abre la hoja del presupuesto
 * (`HojaFormPresupuesto`); al crearlo se vuelve a pedir la lista y se abre su detalle. Editar y borrar viven en el detalle.
 */
import "./presupuestos.css";
import { useCallback, useEffect, useState } from "react";
import { Plus, Star } from "lucide-react";
import { payCycle } from "../../../../shared-core/src/logic/payCycle";
import { texts } from "../i18n";
import { tMiMes as tm } from "../i18n/areas/mi-mes";
import { tPresupuestos as tb } from "../i18n/areas/presupuestos";
import type { ListaDePresupuestos as Data, PresupuestoDeLaLista as Presupuesto } from "../../worker/lecturas/presupuestos";
import { getJson } from "./api";
import { alNavegar } from "./CuentaDetalle";
import { money, named } from "./format";
import { textoDeFallo } from "./formulario";
import { fechasDelCiclo, HojaDiaDeCobro } from "./MiMes";
import { guardarYRecargar, prefs, textoDePreferencia, usePreferencias } from "./preferencias";
import { ultimoPedido } from "./Shell";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { simboloPorNombre } from "./categorias";
import { leerDireccion, nav, usePaso } from "./navegacion";
import { avisoDeIngreso, BarraPresupuesto, etiquetaDias, HojaFormPresupuesto, limiteEscrito, lineaDeLaRegla, nombreDelCiclo, nombreDelPeriodo, palabraDelEstado, PresupuestoDetalle, totalDePresupuestos } from "./PresupuestoDetalle";
import { useAncho } from "./Registros";
import "./formulario.css";
import { PresupuestosSugeridosIA } from "./panel/InsightsIA";

const t = texts();

/** Desde qué ancho de ventana el detalle va al costado: donde la barra lateral ya va completa. */
const ANCHO_DETALLE = "(min-width: 1121px)";

/** `sinDias`: los días que quedan ya están en la cifra de arriba, que es del mismo período. */
function FilaPresupuesto({ p, hoy, sinDias, elegida, url, onAbrir }: { p: Presupuesto; url: string; hoy: string; sinDias: boolean; elegida: boolean; onAbrir: () => void }) {
  const over = p.limite > 0 && p.restante < 0;
  const sim = simboloPorNombre(null, null, { sf: p.simbolo.icono, color: p.simbolo.color ?? "var(--fill)" });
  const palabra = over ? null : palabraDelEstado(p.estado);
  const regla = [lineaDeLaRegla(p), avisoDeIngreso(p)].filter(Boolean).join(" · ");
  const dias = p.activo ? (sinDias ? null : etiquetaDias(p.periodo, hoy, p.dias_restantes)) : t.pre.estados.inactivo;
  return (
    <a className="pre-f" data-estado={p.estado} href={url} aria-current={elegida || undefined} onClick={alNavegar(url, onAbrir)}>
      <span className="circ" style={{ background: sim.color }} aria-hidden="true">
        <sim.Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
      </span>
      <span className="pre-t">
        <b>
          <span>{named(p.nombre)}</span>
          {p.favorito ? <Star className="bud-fav" aria-label={tb.favorito} role="img" focusable={false} /> : null}
        </b>
        <small>
          {p.aproximado ? "≈ " : ""}
          {p.limite > 0 ? t.pre.deLimite(money(p.gastado, p.divisa), limiteEscrito(p)) : money(p.gastado, p.divisa)}
          {dias ? <span> · {dias}</span> : null}
          {palabra ? <em> · {palabra}</em> : null}
        </small>
        {regla ? <small className="pre-regla">{regla}</small> : null}
      </span>
      {p.limite > 0 ? (
        <span className={`pre-q${over ? " paso" : ""}`}>
          <small>{over ? t.pre.tePasastePor : t.pre.teQuedan}</small>
          <Monto importe={Math.abs(p.restante)} divisa={p.divisa} className="amt" />
        </span>
      ) : null}
      {p.limite > 0 ? <BarraPresupuesto p={p} /> : null}
    </a>
  );
}

/**
 * «Mensual | Mi mes»: por qué mes cuentan los presupuestos mensuales, como el menú de la app. Sin día elegido, «Mi mes» pregunta
 * «¿Qué día te pagan?»; con él, enseña sus fechas y deja cambiarlo.
 */
function MesDeLosMensuales({ hoy, porCobro, onElegir }: { hoy: string; porCobro: boolean; onElegir: (porCobro: boolean) => void }) {
  const { diaDeCobro } = usePreferencias();
  const [eligiendoDia, setEligiendoDia] = useState(false);
  return (
    <div className="mm-mes">
      <div className="seg" role="group" aria-label={tb.periodo}>
        <button type="button" aria-pressed={!porCobro} onClick={() => onElegir(false)}>
          {tm.mensual}
        </button>
        <button type="button" aria-pressed={porCobro} onClick={() => (diaDeCobro === null ? setEligiendoDia(true) : onElegir(true))}>
          {tm.nombre}
        </button>
      </div>
      {diaDeCobro === null ? <span>{`${tm.nombre} · ${tm.queEs}`}</span> : null}
      {porCobro && diaDeCobro !== null ? (
        <>
          <span>{fechasDelCiclo(payCycle(hoy, diaDeCobro))}</span>
          <button className="mm-dia" type="button" aria-haspopup="dialog" onClick={() => setEligiendoDia(true)}>
            {tm.fila(diaDeCobro)}
          </button>
        </>
      ) : null}
      {eligiendoDia ? (
        <HojaDiaDeCobro
          hoy={hoy}
          onClose={() => setEligiendoDia(false)}
          onGuardado={() => {
            setEligiendoDia(false);
            onElegir(true);
          }}
        />
      ) : null}
    </div>
  );
}

export function Presupuestos() {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const paso = usePaso();
  const { sec, id, q } = leerDireccion(paso.url, "presupuestos");
  const abierto = sec === "presupuestos" ? id : null;
  const [creando, setCreando] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);

  const ancho = useAncho(ANCHO_DETALLE);
  const [refresco, setRefresco] = useState(0);

  const { presupuestosPorCobro, diaDeCobro } = usePreferencias();
  /** Lo que se acaba de tocar: vale aunque no se haya podido guardar. */
  const [elegido, setElegido] = useState<boolean | null>(null);
  const [falloAlElegir, setFalloAlElegir] = useState<string | null>(null);
  // El mes de la cifra que trajo hasta aquí manda en esta visita; si no, lo elegido.
  const visita = q.mensual === "cobro" ? true : q.mensual === "calendario" ? false : null;
  const porCobro = diaDeCobro !== null && (elegido ?? visita ?? presupuestosPorCobro);
  const deLaVisita = elegido === null && visita !== null ? `?mensual=${visita ? "cobro" : "calendario"}` : "";
  const urlLista = `/presupuestos${deLaVisita}`;
  const urlDe = (x: string) => `/presupuestos/${encodeURIComponent(x)}${deLaVisita}`;

  const [pedir] = useState(ultimoPedido);
  const load = useCallback(() => {
    setError(false);
    return pedir(getJson<Data>(`/api/presupuestos${porCobro ? "?mensual=cobro" : ""}`), setData, () => setError(true));
  }, [pedir, porCobro]);
  useEffect(() => load(), [load]);

  const elegirMes = (cobro: boolean) => {
    setElegido(cobro);
    setFalloAlElegir(null);
    if (q.mensual) nav().ir(abierto ? `/presupuestos/${encodeURIComponent(abierto)}` : "/presupuestos", { reemplazar: true });
    if (cobro !== prefs().presupuestosPorCobro) guardarYRecargar(textoDePreferencia("presupuestosPorCobro", cobro)!).catch((err: unknown) => setFalloAlElegir(textoDeFallo(err, {})));
  };

  const alCambiar = (mensaje: string, borrado?: boolean) => {
    if (borrado) setAviso(mensaje);
    load();
  };
  // Los pasados primero, como en la app; dentro de cada parte, por nombre. Los inactivos, aparte.
  const vivos = data?.presupuestos.filter((p) => p.activo) ?? [];
  const activos = [...vivos.filter((p) => p.estado === "excedido"), ...vivos.filter((p) => p.estado !== "excedido")];
  const inactivos = data?.presupuestos.filter((p) => !p.activo) ?? [];
  /** El del costado: el elegido o, sin elegir, el primero de la lista. */
  const alLado = ancho && data ? (abierto ?? activos[0]?.id ?? inactivos[0]?.id ?? null) : null;
  const cerrar = () => {
    if (!ancho) nav().cerrar(urlLista);
    else if (abierto) nav().ir(urlLista, { reemplazar: true });
  };
  const hojas = (
    <>
      {abierto && !ancho ? <PresupuestoDetalle key={abierto} id={abierto} porCobro={porCobro} onClose={cerrar} alCambiar={alCambiar} /> : null}
      {creando ? (
        <HojaFormPresupuesto
          id={null}
          divisa={data?.presupuestos[0]?.divisa ?? "PEN"}
          onCerrar={() => setCreando(false)}
          onGuardado={(nuevo) => {
            setCreando(false);
            load();
            nav().ir(urlDe(nuevo), { reemplazar: abierto !== null });
          }}
        />
      ) : null}
    </>
  );
  const crear = (clase: string) => (
    <button className={clase} type="button" onClick={() => setCreando(true)}>
      <Plus aria-hidden={true} focusable={false} />
      {tb.form.nuevo}
    </button>
  );
  // Lo que se crea o ajusta desde las sugerencias cambia también el detalle del costado.
  const sugeridos = (
    <PresupuestosSugeridosIA
      onAplicado={() => {
        setRefresco((n) => n + 1);
        load();
      }}
    />
  );
  const avisoBorrado = aviso ? (
    <p className="pl-aviso" role="status">
      {aviso}
    </p>
  ) : null;

  // El detalle se abre aunque la lista falle o no haya llegado: la dirección `/presupuestos/<id>` vale sola.
  if (error) {
    return (
      <>
        <div className="cd">
          <p className="empty">{t.app.noCargo}</p>
          <button className="btn-s" type="button" onClick={load}>
            {t.app.reintentar}
          </button>
        </div>
        {hojas}
      </>
    );
  }
  if (!data) {
    return (
      <>
        <div className="cd" aria-busy="true">
          <div className="skel" style={{ width: "30%" }} />
          <div className="skel" />
          <div className="skel" />
        </div>
        {hojas}
      </>
    );
  }
  if (data.presupuestos.length === 0) {
    return (
      <>
        {avisoBorrado}
        <div className="cd">
          <Vacio de="presupuestos" accion={crear("btn-p")} />
        </div>
        {sugeridos}
        {hojas}
      </>
    );
  }

  const total = totalDePresupuestos(data.presupuestos);
  const fila = (p: Presupuesto) => (
    <FilaPresupuesto key={p.id} p={p} url={urlDe(p.id)} hoy={data.hoy} sinDias={total !== null && p.limite > 0} elegida={p.id === alLado} onAbrir={() => nav().ir(urlDe(p.id), { reemplazar: ancho && abierto !== null })} />
  );

  return (
    <>
      <div className="plan-nuevo">{crear("btn-s")}</div>
      {avisoBorrado}
      {data.presupuestos.some((p) => p.periodo.tipo === "mensual") ? <MesDeLosMensuales hoy={data.hoy} porCobro={porCobro} onElegir={elegirMes} /> : null}
      {falloAlElegir ? (
        <p className="fm-error" role="alert">
          {falloAlElegir}
        </p>
      ) : null}
      <div className={alLado ? "plan-par con" : "plan-par"}>
        <div className="plan-col">
          {total ? (
            <section className="cd pre-total" aria-label={total.restante < 0 ? t.pre.tePasastePor : t.pre.teQuedan}>
              <span className="pre-total-r">
                {total.restante < 0 ? t.pre.tePasastePor : t.pre.teQuedan} · {data.dia_de_cobro !== null && total.de.periodo.tipo === "mensual"
                  ? nombreDelCiclo(total.de.periodo, 0, data.hoy)
                  : nombreDelPeriodo(total.de.periodo.tipo as Parameters<typeof nombreDelPeriodo>[0], total.de.periodo, 0, data.hoy)}
              </span>
              <div className="pre-total-l">
                <span className={total.restante < 0 ? "paso" : undefined}>
                  {total.aproximado ? "≈ " : ""}
                  <Monto importe={Math.abs(total.restante)} divisa={total.de.divisa} tam="grande" className="amt" />
                </span>
                <span className="pre-total-d">
                  {tb.gastadoDe(money(total.gastado, total.de.divisa), money(total.limite, total.de.divisa))} · {etiquetaDias(total.de.periodo, data.hoy, total.de.dias_restantes)}
                </span>
              </div>
              <BarraPresupuesto p={{ nombre: t.pre.teQuedan, porcentaje: (total.gastado / total.limite) * 100, estado: "en_camino" }} />
            </section>
          ) : null}
          {activos.length > 0 ? (
            <section className="cd plan-lista" aria-label={t.pre.activos}>
              {activos.map(fila)}
            </section>
          ) : null}
          {inactivos.length > 0 ? (
            <section className="cd plan-lista" aria-label={t.pre.inactivos}>
              <h2>{t.pre.inactivos}</h2>
              {inactivos.map(fila)}
            </section>
          ) : null}
          {/* Parte 9 de la IA web: presupuestos sugeridos con la cifra calculada, que se crean o ajustan con un botón. */}
          {sugeridos}
          {data.presupuestos.some((p) => p.aproximado) ? <p className="note-y">{t.pre.aproximado}</p> : null}
          <p className="fade small">{tb.form.nota}</p>
        </div>
        {alLado ? <PresupuestoDetalle key={alLado} id={alLado} porCobro={porCobro} lado refresco={refresco} onClose={cerrar} alCambiar={alCambiar} /> : null}
      </div>
      {hojas}
    </>
  );
}
