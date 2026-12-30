/**
 * Presupuestos (lote 2b), en lectura. Las cifras son las de la pantalla de Presupuestos del iPhone: las calcula
 * `estado_presupuestos` del núcleo compartido (`shared-core/src/logic/budgets.ts`, paridad en `mcp/test/golden.test.ts`).
 *
 * Rediseño del 28-dic-2026 (pieza 7): arriba, lo que te queda entre todos si se pueden sumar (`totalDePresupuestos`); debajo,
 * lo que te queda en cada uno, en Excedidos, Activos e Inactivos. Desde 1.121 px el
 * detalle va al costado y, sin elegir ninguno, enseña el primero; más angosto se abre en su hoja. El ícono y el color son
 * los de lo que cuenta el presupuesto, como en la app (los manda el servidor).
 *
 * Lote 9 de la auditoría del 16-dic-2026: cada fila abre su detalle (`PresupuestoDetalle`, en `/presupuestos/<id>`),
 * lleva la estrella si es favorito y dentro de cada sección van por nombre, como en la app. Los días y «Cerrado» salen del `hoy` que manda el servidor en la zona guardada, no del reloj del navegador.
 *
 * «Nuevo presupuesto» abre el asistente (`presupuestos/Asistente.tsx`), que deja pasar al formulario (`HojaFormPresupuesto`); al
 * crearlo se vuelve a pedir la lista y se abre su detalle. Editar y borrar viven en el detalle.
 *
 * Paridad con la app (YAL-870): se ve un tipo a la vez —Semanal, Mensual, Mi mes, Anual o Único— en el período que se elija, así que
 * se ve cómo quedaron todos los de noviembre en una pantalla. Sin elegir, el primero que tenga presupuestos.
 */
import "./presupuestos.css";
import { useCallback, useEffect, useState } from "react";
import { Plus, Star } from "lucide-react";
import { texts } from "../i18n";
import { tMiMes as tm } from "../i18n/areas/mi-mes";
import { tPresupuestos as tb } from "../i18n/areas/presupuestos";
import { tPres } from "../i18n/areas/presupuestos-paridad";
import type { ListaDePresupuestos as Data, PresupuestoDeLaLista as Presupuesto, TipoDePeriodo } from "../../worker/lecturas/presupuestos";
import { getJson } from "./api";
import { alNavegar } from "./CuentaDetalle";
import { money, named } from "./format";
import { textoDeFallo } from "./formulario";
import { HojaDiaDeCobro } from "./MiMes";
import { guardarYRecargar, prefs, textoDePreferencia, usePreferencias } from "./preferencias";
import { ultimoPedido } from "./Shell";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { simboloPorNombre } from "./categorias";
import { leerDireccion, nav, usePaso } from "./navegacion";
import {
  avisoDeIngreso,
  BarraPresupuesto,
  cuentaTodo,
  divisaDeUnoNuevo,
  etiquetaDias,
  HojaFormPresupuesto,
  limiteEscrito,
  lineaDeLaRegla,
  nombreDelCiclo,
  nombreDelPeriodo,
  NotaCuentaTodo,
  palabraDelEstado,
  PresupuestoDetalle,
  rotuloDeLaCifra,
  totalDePresupuestos,
  type BorradorP,
} from "./PresupuestoDetalle";
import { AsistenteDePresupuesto } from "./presupuestos/Asistente";
import { CierreEnLaFila } from "./presupuestos/Cierre";
import { HojaFavoritos } from "./presupuestos/Favoritos";
import { GotaDePresupuesto, useAviso } from "./presupuestos/Gota";
import { PresupuestosParaTi } from "./presupuestos/ParaTi";
import { SelectorDePeriodo } from "./presupuestos/Periodo";
import { useAncho } from "./Registros";
import "./formulario.css";

const t = texts();

const TIPOS: readonly TipoDePeriodo[] = ["semanal", "mensual", "anual", "unico"];
const TIPO_DE: Record<BorradorP["periodo"], TipoDePeriodo> = { weekly: "semanal", monthly: "mensual", yearly: "anual", unique: "unico" };
const PERIODO_DE: Record<TipoDePeriodo, BorradorP["periodo"]> = { semanal: "weekly", mensual: "monthly", anual: "yearly", unico: "unique" };

/** El tipo con que se abre: mensual o, si no hay, el primero que tenga presupuestos. */
export const tipoInicial = (tipos: Data["tipos"]): TipoDePeriodo => (tipos.mensual > 0 ? "mensual" : (TIPOS.find((x) => tipos[x] > 0) ?? "mensual"));

/** Desde qué ancho de ventana el detalle va al costado: donde la barra lateral ya va completa. */
const ANCHO_DETALLE = "(min-width: 1121px)";

/** `sinDias`: los días que quedan ya están en la cifra de arriba, que es del mismo período. */
function FilaPresupuesto({ p, hoy, sinDias, elegida, url, onAbrir }: { p: Presupuesto; url: string; hoy: string; sinDias: boolean; elegida: boolean; onAbrir: () => void }) {
  const over = p.limite > 0 && p.restante < 0;
  const sim = simboloPorNombre(null, null, { sf: p.simbolo.icono, color: p.simbolo.color ?? "var(--fill)" });
  const palabra = over ? null : palabraDelEstado(p.estado);
  const regla = [lineaDeLaRegla(p), avisoDeIngreso(p)].filter(Boolean).join(" · ");
  const dias = p.activo ? (sinDias ? null : etiquetaDias(p.periodo, hoy, p.dias_restantes)) : tPres.inactivo;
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
        <CierreEnLaFila p={p} />
        {regla ? <small className="pre-regla">{regla}</small> : null}
        {cuentaTodo(p.filtros) ? <NotaCuentaTodo /> : null}
      </span>
      {p.limite > 0 ? (
        <span className={`pre-q${over ? " paso" : ""}`}>
          <small>{rotuloDeLaCifra({ ...p, hoy })}</small>
          <Monto importe={Math.abs(p.restante)} divisa={p.divisa} className="amt" />
        </span>
      ) : null}
      {p.limite > 0 ? <BarraPresupuesto p={p} /> : null}
    </a>
  );
}

/**
 * Semanal, Mensual, Mi mes, Anual o Único (el menú de tipo de la app). «Mi mes» cuenta los mensuales desde el día de cobro: sin día
 * elegido, pregunta «¿Qué día te pagan?»; con él, deja cambiarlo.
 */
function SelectorDeTipo({ hoy, tipo, porCobro, onElegir }: { hoy: string; tipo: TipoDePeriodo; porCobro: boolean; onElegir: (tipo: TipoDePeriodo, porCobro?: boolean) => void }) {
  const { diaDeCobro } = usePreferencias();
  const [eligiendoDia, setEligiendoDia] = useState(false);
  const deCobro = tipo === "mensual" && porCobro;
  const boton = (texto: string, puesto: boolean, alPulsar: () => void) => (
    <button key={texto} type="button" aria-pressed={puesto} onClick={alPulsar}>
      {texto}
    </button>
  );
  return (
    <>
      <div className="seg pre-tipos" role="group" aria-label={tPres.tipoDePeriodo}>
        {boton(tPres.periodos.semanal, tipo === "semanal", () => onElegir("semanal"))}
        {boton(tPres.periodos.mensual, tipo === "mensual" && !porCobro, () => onElegir("mensual", false))}
        {boton(tm.nombre, deCobro, () => (diaDeCobro === null ? setEligiendoDia(true) : onElegir("mensual", true)))}
        {boton(tPres.periodos.anual, tipo === "anual", () => onElegir("anual"))}
        {boton(tPres.periodos.unico, tipo === "unico", () => onElegir("unico"))}
      </div>
      {deCobro && diaDeCobro !== null ? (
        <button className="mm-dia" type="button" aria-haspopup="dialog" onClick={() => setEligiendoDia(true)}>
          {tm.fila(diaDeCobro)}
        </button>
      ) : null}
      {eligiendoDia ? (
        <HojaDiaDeCobro
          hoy={hoy}
          onClose={() => setEligiendoDia(false)}
          onGuardado={() => {
            setEligiendoDia(false);
            onElegir("mensual", true);
          }}
        />
      ) : null}
    </>
  );
}

/** Lo que se está creando: con el asistente, o en el formulario con lo que ya se respondió. */
type Creando = "asistente" | Partial<BorradorP>;

export function Presupuestos() {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const paso = usePaso();
  const { sec, id, q } = leerDireccion(paso.url, "presupuestos");
  const abierto = sec === "presupuestos" ? id : null;
  const [creando, setCreando] = useState<Creando | null>(null);
  const [ajustando, setAjustando] = useState<{ id: string; divisa: string } | null>(null);
  const [ordenando, setOrdenando] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);

  const ancho = useAncho(ANCHO_DETALLE);
  const [refresco, setRefresco] = useState(0);
  /** Cambia con cada cosa que se guarda: «Presupuestos para ti» se vuelve a calcular. */
  const [cambios, setCambios] = useState(0);

  /** `null`: la persona no lo eligió y se abre en el que toque. */
  const [tipoElegido, setTipo] = useState<TipoDePeriodo | null>(null);
  const tipo = tipoElegido ?? "mensual";
  const [n, setN] = useState(0);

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
    return pedir(
      getJson<Data>(`/api/presupuestos?periodo=${tipo}&desplazamiento=${n}${porCobro ? "&mensual=cobro" : ""}`),
      (r) => {
        const otro = tipoInicial(r.tipos);
        // Sin mensuales, se abre en el primer tipo que tenga alguno: lo que llegó no se enseña.
        if (tipoElegido === null && otro !== tipo) setTipo(otro);
        else setData(r);
      },
      () => setError(true),
    );
  }, [pedir, porCobro, tipo, tipoElegido, n]);
  useEffect(() => load(), [load]);

  const elegirTipo = (nuevo: TipoDePeriodo, cobro?: boolean) => {
    setTipo(nuevo);
    if (nuevo !== tipo || (cobro !== undefined && cobro !== porCobro)) setN(0);
    // El que estaba abierto es de otro tipo: ya no está en la lista.
    if (abierto && nuevo !== tipo) nav().ir(urlLista, { reemplazar: true });
    if (cobro === undefined) return;
    setElegido(cobro);
    setFalloAlElegir(null);
    if (q.mensual) nav().ir(abierto && nuevo === tipo ? `/presupuestos/${encodeURIComponent(abierto)}` : "/presupuestos", { reemplazar: true });
    if (cobro !== prefs().presupuestosPorCobro) guardarYRecargar(textoDePreferencia("presupuestosPorCobro", cobro)!).catch((err: unknown) => setFalloAlElegir(textoDeFallo(err, {})));
  };

  const alCambiar = (mensaje: string, borrado?: boolean) => {
    if (borrado) setAviso(mensaje);
    setCambios((x) => x + 1);
    load();
  };
  /** Algo cambió fuera del detalle: se vuelven a pedir la lista y el detalle del costado. */
  const recargarTodo = () => {
    setRefresco((x) => x + 1);
    setCambios((x) => x + 1);
    load();
  };
  // Dentro de cada parte, por nombre, como en la app.
  const vivos = data?.presupuestos.filter((p) => p.activo) ?? [];
  const partes = [
    { titulo: t.pre.excedidos, de: vivos.filter((p) => p.estado === "excedido") },
    { titulo: t.pre.activos, de: vivos.filter((p) => p.estado !== "excedido") },
    { titulo: t.pre.inactivos, de: data?.presupuestos.filter((p) => !p.activo) ?? [] },
  ].filter((x) => x.de.length > 0);
  /** El del costado: el elegido o, sin elegir, el primero de la lista. */
  const alLado = ancho && data ? (abierto ?? partes[0]?.de[0]?.id ?? null) : null;
  const toca = useAviso(n === 0 && data ? data.presupuestos.map((p) => ({ ...p, tipo: p.periodo.tipo as TipoDePeriodo })) : [], data?.hoy ?? "");
  const cerrar = () => {
    if (!ancho) nav().cerrar(urlLista);
    else if (abierto) nav().ir(urlLista, { reemplazar: true });
  };
  /** Al llegar por un enlace, la lista pasa al tipo de ese presupuesto. */
  const alSaberTipo = (x: TipoDePeriodo) => setTipo((y) => y ?? x);
  const detalle = (x: string, lado: boolean) => (
    <PresupuestoDetalle key={`${x}|${n}`} id={x} desde={n} porCobro={porCobro} lado={lado} refresco={refresco} sinGota={lado && toca?.p.id === x} onTipo={alSaberTipo} onClose={cerrar} alCambiar={alCambiar} />
  );
  const divisa = divisaDeUnoNuevo(data?.presupuestos[0]?.divisa);
  const creado = (nuevo: string, mensaje: string, periodo: BorradorP["periodo"]) => {
    setCreando(null);
    setAviso(mensaje);
    setTipo(TIPO_DE[periodo]);
    setN(0);
    recargarTodo();
    nav().ir(urlDe(nuevo), { reemplazar: abierto !== null });
  };
  const hojas = (
    <>
      {abierto && !ancho ? detalle(abierto, false) : null}
      {creando === "asistente" ? (
        <AsistenteDePresupuesto hoy={data?.hoy ?? new Date().toISOString().slice(0, 10)} divisa={divisa} periodo={PERIODO_DE[tipo]} onCerrar={() => setCreando(null)} onFormulario={setCreando} onGuardado={creado} />
      ) : creando ? (
        <HojaFormPresupuesto id={null} divisa={divisa} inicial={creando} onCerrar={() => setCreando(null)} onGuardado={creado} />
      ) : null}
      {ajustando ? (
        <HojaFormPresupuesto
          id={ajustando.id}
          divisa={ajustando.divisa}
          onCerrar={() => setAjustando(null)}
          onGuardado={(_, mensaje) => {
            setAjustando(null);
            setAviso(mensaje);
            recargarTodo();
          }}
        />
      ) : null}
      {ordenando ? <HojaFavoritos onClose={() => setOrdenando(false)} onCambio={recargarTodo} /> : null}
    </>
  );
  const crear = (
    <button className="btn-p" type="button" onClick={() => setCreando("asistente")}>
      <Plus aria-hidden={true} focusable={false} />
      {tb.form.nuevo}
    </button>
  );
  const avisoDeArriba = aviso ? (
    <p className="pl-aviso" role="status">
      {aviso}
    </p>
  ) : null;

  // El detalle se abre aunque la lista falle o no haya llegado: la dirección `/presupuestos/<id>` vale sola.
  if (error && !data) {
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

  const total = totalDePresupuestos(data.presupuestos);
  const rotulo = total ? rotuloDeLaCifra({ ...total, periodo: total.de.periodo, hoy: data.hoy }) : "";
  const fila = (p: Presupuesto) => (
    <FilaPresupuesto key={p.id} p={p} url={urlDe(p.id)} hoy={data.hoy} sinDias={total !== null && p.limite > 0} elegida={p.id === alLado} onAbrir={() => nav().ir(urlDe(p.id), { reemplazar: ancho && abierto !== null })} />
  );
  // Mientras llega otro período u otro tipo se queda lo anterior, atenuado.
  const cargando = !error && (data.desplazamiento !== n || data.tipo !== tipo || (tipo === "mensual" && (data.dia_de_cobro !== null) !== porCobro));
  const hayAlguno = TIPOS.some((x) => data.tipos[x] > 0);

  return (
    <>
      {hayAlguno ? <div className="plan-nuevo">{crear}</div> : null}
      {avisoDeArriba}
      <div className="pre-barra-sup">
        <SelectorDeTipo hoy={data.hoy} tipo={tipo} porCobro={porCobro} onElegir={elegirTipo} />
        {tipo !== "unico" && data.fechas && data.tipo === tipo ? <SelectorDePeriodo tipo={tipo} fechas={data.fechas} n={data.desplazamiento} hoy={data.hoy} porCobro={data.dia_de_cobro !== null} onElegir={setN} /> : null}
        {hayAlguno ? (
          <button className="ib pre-ordenar" type="button" aria-haspopup="dialog" aria-label={tPres.favoritos.orden} title={tPres.favoritos.orden} onClick={() => setOrdenando(true)}>
            <Star aria-hidden={true} focusable={false} />
          </button>
        ) : null}
      </div>
      {falloAlElegir ? (
        <p className="fm-error" role="alert">
          {falloAlElegir}
        </p>
      ) : null}
      {error ? (
        <p className="fm-error" role="alert">
          {t.app.noCargo}{" "}
          <button className="btn-s" type="button" onClick={load}>
            {t.app.reintentar}
          </button>
        </p>
      ) : null}
      <div className={alLado ? "plan-par con" : "plan-par"}>
        <div className={`plan-col${cargando ? " cargando" : ""}`} aria-busy={cargando || undefined}>
          {toca ? <GotaDePresupuesto p={toca.p} nivel={toca.nivel} onAjustar={() => setAjustando({ id: toca.p.id, divisa: toca.p.divisa })} /> : null}
          {total ? (
            <section className="cd pre-total" aria-label={rotulo}>
              <span className="pre-total-r">
                {rotulo} · {data.dia_de_cobro !== null && total.de.periodo.tipo === "mensual"
                  ? nombreDelCiclo(total.de.periodo, data.desplazamiento, data.hoy)
                  : nombreDelPeriodo(total.de.periodo.tipo as TipoDePeriodo, total.de.periodo, data.desplazamiento, data.hoy)}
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
          {partes.length === 0 ? (
            <div className="cd">
              <Vacio de="presupuestos" titulo={tPres.vacio[data.tipo ?? tipo]} accion={hayAlguno ? undefined : crear} />
            </div>
          ) : null}
          {partes.map((x) => (
            <section className="cd plan-lista" aria-label={x.titulo} key={x.titulo}>
              <h2>{x.titulo}</h2>
              {x.de.map(fila)}
            </section>
          ))}
          <PresupuestosParaTi
            hoy={data.hoy}
            refresco={cambios}
            onAplicado={() => {
              setRefresco((x) => x + 1);
              load();
            }}
          />
          {data.presupuestos.some((p) => p.aproximado) ? <p className="note-y">{t.pre.aproximado}</p> : null}
          {hayAlguno ? <p className="fade small">{tb.form.nota}</p> : null}
        </div>
        {alLado ? detalle(alLado, true) : null}
      </div>
      {hojas}
    </>
  );
}
