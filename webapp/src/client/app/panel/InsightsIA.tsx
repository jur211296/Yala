/**
 * Los análisis con Yala IA (parte 9 de 9, YAL-581): las tarjetas del Panel (insights, flujo del mes y lo que pasó de lo
 * planeado), el resumen de Tendencias, los gastos hormiga de Estadísticas y los presupuestos sugeridos de Presupuestos.
 *
 * - **Solo, con Yala Pro (YAL-884).** En Estadísticas, con Pro y el permiso dado, el texto sale al abrir, con las reglas y los topes del
 *   iPhone (`insightsAuto.ts`). Un fallo de lo automático no se enseña: vuelve el botón.
 * - **Bajo demanda, lo demás.** Cada bloque enseña un botón y solo al pulsarlo gasta cupo. La respuesta se
 *   guarda en la pestaña por ruta, período, filtros e idioma (`pedirInsightsIA` de `api.ts`): ir y volver no pregunta otra
 *   vez, y «Volver a analizar» sí.
 * - **Las cifras son de Yala.** El Worker las calcula con las lecturas de siempre; la IA solo redacta. En los presupuestos
 *   sugeridos, «Crear» y «Ajustar» guardan la cifra calculada con la escritura directa (`guardarPresupuesto`).
 * - **Plan y cupo.** Un 403 enseña que es de Yala Pro (sin reintentar) y un 429 el límite del día o de la ráfaga.
 *
 * Referencias de Mobbin: Monarch (el destello que marca lo escrito por la IA y el «Weekly recap»), Expensify Concierge
 * (viñetas cortas con la cifra en negrita) y N26 (la cifra propuesta junto a lo que sueles gastar).
 */
import { CandadoProIPhone } from "../CandadoProIPhone/CandadoProIPhone";
import { limiteAlGuardar } from "../PlanGratis/LimiteDelPlan";
import "./insights-ia.css";
import { useEffect, useState, type ReactNode } from "react";
import { Check, RefreshCw, Sparkles } from "lucide-react";
import { lang, texts } from "../../i18n";
import { tInsights as ti, tIa } from "../../i18n/areas/ia";
import {
  claveDeCacheIA,
  claveDeErrorInsights,
  datosDeSugerencia,
  estadoDeErrorIA,
  guardarPresupuesto,
  leerCacheIA,
  olvidarCacheIA,
  pedirInsightsIA,
  type EstadoIA,
  type RespuestaDeHormiga,
  type RespuestaDeInsights,
  type RespuestaDePresupuestosSugeridos,
  type RespuestaDeTendencias,
  type RutaDeInsights,
  type SugerenciaDePresupuesto,
} from "../api";
import { money, named } from "../format";
import { textoDeFallo } from "../formulario";
import { usePermiso } from "../yala-ia/Permiso";
import { almacen, leerPermisos, quienEs } from "../yala-ia/permisos";
import { tAvisos } from "../../i18n/areas/avisos";
import { locale } from "../../i18n";
import { esPro } from "../plan";
import { anotarIntento, anotarRespuesta, huellaDe, leerLibro, tocaPedir, type FotoDeCifras, type Guardado, type PaginaIA } from "./insightsAuto";

const t = texts();

// ─── Lo común ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Las negritas (`**así**`) de un texto de la IA. Un `**` sin cierre se enseña tal cual. Sin HTML. */
export function ConNegritas({ texto }: { texto: string }) {
  const trozos = texto.split("**");
  if (trozos.length % 2 === 0) return <>{texto}</>;
  return <>{trozos.map((s, i) => (i % 2 === 1 ? <strong key={i}>{s}</strong> : s))}</>;
}

/** Con qué sale solo: su página, las cifras que cita y los registros del período. */
export interface Solo {
  pagina: PaginaIA;
  foto: FotoDeCifras;
  registros: number;
}

/** ¿Trae algo que leer? Una respuesta vacía que nadie pidió no quita las frases que salen por reglas. */
function traeAlgo(datos: unknown): boolean {
  const d = datos as Partial<RespuestaDeInsights & RespuestaDeTendencias & RespuestaDeHormiga> | null;
  return !!d && (!!d.tarjetas || (d.puntos?.length ?? 0) > 0 || !!d.consejo || (d.uniones?.length ?? 0) > 0);
}

/** Lo que ya va de camino, para que volver a la pestaña lo espere en vez de pedirlo otra vez. */
const enCamino = new Map<string, Promise<unknown>>();
/** Los ajustes que también cambian el texto. */
const ajustesDe = (p: { tono: string; enfoque: string }) => `${p.tono}|${p.enfoque}`;

type Estado<T> = { fase: "inicial" } | { fase: "decidiendo" } | { fase: "cargando" } | { fase: "listo"; datos: T; /** Se escribió con otras cifras: cuándo. */ viejo?: number } | { fase: "error"; error: EstadoIA };

/** Un bloque de IA bajo demanda: lo guardado en la pestaña, o nada hasta pulsar. */
export function useInsightsIA<T>(ruta: RutaDeInsights, consulta: string, solo?: Solo) {
  const idioma = lang();
  const clave = claveDeCacheIA(ruta, consulta, idioma);
  const desdeCache = (): Estado<T> => {
    const c = leerCacheIA<T>(clave);
    return c ? { fase: "listo", datos: c } : { fase: solo ? "decidiendo" : "inicial" };
  };
  const [estado, setEstado] = useState<{ clave: string; e: Estado<T> }>(() => ({ clave, e: desdeCache() }));
  // Otro período u otros filtros: lo guardado para ellos, o el botón otra vez.
  useEffect(() => {
    setEstado((s) => (s.clave === clave ? s : { clave, e: desdeCache() }));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [clave]);
  const e = estado.clave === clave ? estado.e : desdeCache();
  const cifras = solo ? JSON.stringify([solo.registros, solo.foto]) : "";
  useEffect(() => {
    if (!solo || leerCacheIA<T>(clave)) return;
    let vivo = true;
    const poner = (e: Estado<T>) => vivo && setEstado({ clave, e });
    const ranura = `${solo.pagina}|${clave}`;
    void (async () => {
      const [pro, permisos] = await Promise.all([esPro(), leerPermisos().catch(() => null)]);
      if (!vivo) return;
      if (!pro || !permisos?.estadisticas) return poner({ fase: "inicial" });
      const huella = huellaDe(solo.foto, ajustesDe(permisos));
      const { persona } = quienEs();
      const libro = leerLibro(almacen(), persona);
      const g = (libro.guardados[ranura] ?? null) as Guardado<T> | null;
      const loGuardado: Estado<T> = g ? { fase: "listo", datos: g.datos, ...(JSON.stringify(g.foto) === JSON.stringify(solo.foto) ? {} : { viejo: g.en }) } : { fase: "inicial" };
      const yaVa = enCamino.get(`${ranura}|${huella}`) as Promise<T> | undefined;
      const ahora = Date.now();
      const toca = tocaPedir({ pro, permiso: true, foto: solo.foto, registrosDelPeriodo: solo.registros, huella, guardado: g, autosHoy: libro.autos[solo.pagina] ?? 0, todasHoy: libro.todas[solo.pagina] ?? 0, ultimoIntento: libro.intentos[ranura] ?? null, ahora });
      if (!yaVa && (!toca || navigator.onLine === false)) return poner(loGuardado);
      // Lo de antes se queda a la vista mientras se escribe lo nuevo.
      poner(g ? loGuardado : { fase: "cargando" });
      if (!yaVa) anotarIntento(almacen(), persona, solo.pagina, ranura, true, ahora);
      const pedido =
        yaVa ??
        pedirInsightsIA<T>(ruta, consulta, idioma, ruta === "insights" ? { vistas: ["tarjetas"] } : {}, false).then((datos) => {
          if (!traeAlgo(datos)) throw new Error("sin_nada");
          anotarRespuesta(almacen(), persona, ranura, { huella, en: Date.now(), foto: solo.foto, datos });
          return datos;
        });
      enCamino.set(`${ranura}|${huella}`, pedido);
      pedido.then((datos) => poner({ fase: "listo", datos }), () => poner(loGuardado)).finally(() => enCamino.delete(`${ranura}|${huella}`));
    })();
    return () => {
      vivo = false;
    };
    // `cifras` resume `solo`: se repite solo si cambia lo que dice el texto.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [clave, cifras]);
  const { hoja, ...permiso } = usePermiso("estadisticas");
  const leer = () => {
    setEstado({ clave, e: { fase: "cargando" } });
    if (solo) anotarIntento(almacen(), quienEs().persona, solo.pagina, `${solo.pagina}|${clave}`, false, Date.now());
    pedirInsightsIA<T>(ruta, consulta, idioma, {}, !solo).then(
      (datos) => {
        setEstado((s) => (s.clave === clave ? { clave, e: { fase: "listo", datos } } : s));
        // Lo pedido a mano también es lo guardado de esta página: mañana no se vuelve a escribir si las cifras son las mismas.
        if (solo)
          void leerPermisos().then(
            (p) => anotarRespuesta(almacen(), quienEs().persona, `${solo.pagina}|${clave}`, { huella: huellaDe(solo.foto, ajustesDe(p)), en: Date.now(), foto: solo.foto, datos }),
            () => undefined,
          );
      },
      (err) => {
        const falta = permiso.falta(err, leer);
        setEstado((s) => (s.clave !== clave ? s : { clave, e: falta ? { fase: "inicial" } : { fase: "error", error: estadoDeErrorIA(err) } }));
      },
    );
  };
  /** Pide el permiso la primera vez y, con él, el análisis. */
  const pedir = () => void permiso.con(leer);
  return { e, pedir, hoja };
}

export function ErrorDeIA({ error, onPedir }: { error: EstadoIA; onPedir: () => void }) {
  return (
    <div className="iai-error" role="alert">
      <p>{ti[claveDeErrorInsights(error)]}</p>
      {error === "pro" || error === "prueba" ? <CandadoProIPhone /> : (
        <button type="button" className="btn-s" onClick={onPedir}>
          {tIa.reintentar}
        </button>
      )}
    </div>
  );
}

/** El marco de cada bloque: título con el destello, la entrada (texto y botón) y el resultado. */
function Marco({ titulo, intro, reglas, boton, estado, onPedir, hoja, children }: { hoja: ReactNode; titulo: string; intro: string; /** Lo que Yala ya dice por reglas, para todos: sale en vez de `intro` hasta que contesta la IA. */ reglas?: ReactNode; boton: string; estado: Estado<unknown>; onPedir: () => void; children?: ReactNode }) {
  const cargando = estado.fase === "cargando";
  const viejo = estado.fase === "listo" ? estado.viejo : undefined;
  return (
    <section className="cd iai" aria-label={titulo} aria-busy={cargando}>
      {hoja}
      <div className="iai-h">
        <span className="iai-logo" aria-hidden="true">
          <Sparkles focusable={false} />
        </span>
        <b className="iai-t">{titulo}</b>
        {estado.fase === "listo" ? (
          <button type="button" className="iai-otra" onClick={onPedir} aria-label={ti.reanalizar} title={ti.reanalizar}>
            <RefreshCw aria-hidden={true} focusable={false} />
          </button>
        ) : null}
      </div>
      {reglas && estado.fase !== "listo" ? reglas : null}
      {estado.fase === "inicial" ? (
        <div className="iai-entrada">
          {reglas ? null : <p>{intro}</p>}
          <button type="button" className="btn-s iai-btn" onClick={onPedir}>
            <Sparkles aria-hidden={true} focusable={false} />
            {boton}
          </button>
        </div>
      ) : null}
      {cargando ? (
        <div className="iai-cargando" role="status">
          <span />
          <span />
          <span className="corta" />
          <span className="solo-lectores">{ti.analizando}</span>
        </div>
      ) : null}
      {estado.fase === "error" ? <ErrorDeIA error={estado.error} onPedir={onPedir} /> : null}
      {estado.fase === "listo" ? (
        <>
          {children}
          {viejo ? (
            <p className="iai-aviso iai-viejo">
              {tAvisos.escritoCon(new Intl.DateTimeFormat(locale(), { timeStyle: "short" }).format(new Date(viejo)))}{" "}
              <button type="button" className="est-ir" onClick={onPedir}>
                {tAvisos.actualizar}
              </button>
            </p>
          ) : null}
          <p className="iai-aviso">{ti.aviso}</p>
        </>
      ) : null}
    </section>
  );
}

export function Punto({ tono, children }: { tono: string; children: ReactNode }) {
  return (
    <li className="iai-item" data-tono={tono}>
      <span className="iai-punto" aria-hidden="true" />
      <span>{children}</span>
    </li>
  );
}

// ─── Panel: tarjetas, flujo del mes y desviaciones ───────────────────────────────────────────────────────────

/**
 * `consulta`: la de Estadísticas con el período y los filtros del Panel (`consultaDe` de `Tarjetas.tsx`). `titulo` y `reglas`: en
 * Estadísticas › Resumen es «Observaciones», con las que salen sin IA.
 */
export function InsightsIA({ consulta, titulo = ti.titulo, reglas, solo }: { consulta: string; titulo?: string; reglas?: ReactNode; solo?: Solo }) {
  const { e, pedir, hoja } = useInsightsIA<RespuestaDeInsights>("insights", consulta, solo);
  const d = e.fase === "listo" ? e.datos : null;
  const vacio = d && !d.tarjetas && !d.flujo && !d.desviaciones;
  return (
    <Marco titulo={titulo} intro={ti.introPanel} reglas={reglas} boton={ti.analizar} estado={e} onPedir={pedir} hoja={hoja}>
      {vacio ? <p className="iai-vacio">{ti.sinNada}</p> : null}
      {d?.tarjetas ? (
        <>
          <p className="iai-titular">
            <ConNegritas texto={d.tarjetas.titular} />
          </p>
          <ul className="iai-lista">
            {d.tarjetas.tarjetas.map((c, i) => (
              <Punto key={i} tono={c.tono}>
                <ConNegritas texto={c.texto} />
                {c.consejo ? (
                  <span className="iai-consejo">
                    <b>{ti.consejo}:</b> <ConNegritas texto={c.consejo} />
                  </span>
                ) : null}
              </Punto>
            ))}
          </ul>
          {d.tarjetas.dato_curioso ? (
            <p className="iai-curioso">
              <b>{ti.datoCurioso}:</b> <ConNegritas texto={d.tarjetas.dato_curioso} />
            </p>
          ) : null}
        </>
      ) : null}
      {d?.flujo ? (
        <div className="iai-bloque">
          <h3>{ti.flujo}</h3>
          <p>
            <ConNegritas texto={d.flujo.comentario} />
          </p>
        </div>
      ) : null}
      {d?.desviaciones ? (
        <div className="iai-bloque">
          <h3>{ti.desviaciones}</h3>
          {d.desviaciones.comentario ? (
            <p>
              <ConNegritas texto={d.desviaciones.comentario} />
            </p>
          ) : null}
          {d.desviaciones.items.map((x) => (
            <div className="row" key={x.nombre}>
              <div className="t">
                <b>{named(x.nombre)}</b>
                <span>{t.pre.deLimite(money(x.gastado, d.divisa), money(x.limite, d.divisa))}</span>
              </div>
              <span className="amt iai-exceso">{money(x.exceso, d.divisa, { sign: true })}</span>
            </div>
          ))}
        </div>
      ) : null}
    </Marco>
  );
}

/** «Tu mes de un vistazo» de Distribución: la frase por reglas y, si se pide, el titular del mismo análisis (como en la app). */
export function VistazoIA({ consulta, titulo, reglas, solo }: { consulta: string; titulo: string; reglas: ReactNode; solo?: Solo }) {
  const { e, pedir, hoja } = useInsightsIA<RespuestaDeInsights>("insights", consulta, solo);
  const titular = e.fase === "listo" ? e.datos.tarjetas?.titular : null;
  return (
    <Marco titulo={titulo} intro={ti.introPanel} reglas={reglas} boton={ti.analizar} estado={e} onPedir={pedir} hoja={hoja}>
      {titular ? (
        <p className="iai-titular">
          <ConNegritas texto={titular} />
        </p>
      ) : (
        <p className="iai-vacio">{ti.sinNada}</p>
      )}
    </Marco>
  );
}

// ─── Tendencias ───────────────────────────────────────────────────────────────────────────────────────────────

/** `titulo` y `reglas`: «Tu mes en pocas palabras», con las frases que salen sin IA. */
export function ResumenTendenciasIA({ consulta, titulo = ti.titulo, reglas, solo }: { consulta: string; titulo?: string; reglas?: ReactNode; solo?: Solo }) {
  const { e, pedir, hoja } = useInsightsIA<RespuestaDeTendencias>("tendencias", consulta, solo);
  const d = e.fase === "listo" ? e.datos : null;
  return (
    <Marco titulo={titulo} intro={ti.introTendencias} reglas={reglas} boton={ti.analizar} estado={e} onPedir={pedir} hoja={hoja}>
      {d && d.puntos.length === 0 ? <p className="iai-vacio">{ti.sinNada}</p> : null}
      {d && d.puntos.length > 0 ? (
        <ul className="iai-lista">
          {d.puntos.map((p, i) => (
            <Punto key={i} tono="neutral">
              <ConNegritas texto={p.texto} />
            </Punto>
          ))}
        </ul>
      ) : null}
    </Marco>
  );
}

// ─── Gastos hormiga ───────────────────────────────────────────────────────────────────────────────────────────

export function HormigaIA({ consulta, divisa, solo }: { consulta: string; divisa: string; solo?: Solo }) {
  const { e, pedir, hoja } = useInsightsIA<RespuestaDeHormiga>("hormiga", consulta, solo);
  const d = e.fase === "listo" ? e.datos : null;
  return (
    <Marco titulo={ti.titulo} intro={ti.introHormiga} boton={ti.analizar} estado={e} onPedir={pedir} hoja={hoja}>
      {d && !d.consejo && d.uniones.length === 0 ? <p className="iai-vacio">{ti.sinNada}</p> : null}
      {d?.consejo ? (
        <p className="iai-titular">
          <ConNegritas texto={d.consejo} />
        </p>
      ) : null}
      {d?.uniones.map((u) => (
        <div className="row" key={u.nombres.join("|")}>
          <div className="t">
            <b>{u.nombres.join(" · ")}</b>
            <span>{ti.mismoComercio}</span>
          </div>
          <span className="amt">{ti.vecesTotal(u.veces, money(u.total, divisa))}</span>
        </div>
      ))}
    </Marco>
  );
}

// ─── Presupuestos sugeridos ───────────────────────────────────────────────────────────────────────────────────

export function PresupuestosSugeridosIA({ onAplicado }: { onAplicado: () => void }) {
  const { e, pedir, hoja } = useInsightsIA<RespuestaDePresupuestosSugeridos>("presupuestos-sugeridos", "");
  const [hechos, setHechos] = useState<Record<string, boolean>>({});
  const [guardando, setGuardando] = useState<string | null>(null);
  const [fallo, setFallo] = useState<{ id: string; texto: string; limite: boolean } | null>(null);
  const d = e.fase === "listo" ? e.datos : null;

  const aplicar = async (s: SugerenciaDePresupuesto) => {
    const q = datosDeSugerencia(s);
    if (!q || guardando) return;
    setGuardando(s.id);
    setFallo(null);
    try {
      await guardarPresupuesto(q.id, q.datos);
      setHechos((h) => ({ ...h, [s.id]: true }));
      // Lo guardado ya no vale: la próxima vez se calcula con el presupuesto nuevo.
      olvidarCacheIA("presupuestos-sugeridos");
      onAplicado();
    } catch (err) {
      setFallo({ id: s.id, texto: textoDeFallo(err, {}), limite: limiteAlGuardar(err) !== null });
    } finally {
      setGuardando(null);
    }
  };

  return (
    <Marco titulo={ti.presTitulo} intro={ti.presIntro} boton={ti.presVer} estado={e} onPedir={pedir} hoja={hoja}>
      {d && d.sugerencias.length === 0 ? <p className="iai-vacio">{d.vacio === "poca_historia" ? ti.pocaHistoria : ti.nadaQueProponer}</p> : null}
      {d?.consejo ? (
        <p className="iai-titular">
          <ConNegritas texto={d.consejo} />
        </p>
      ) : null}
      {d && d.sugerencias.length > 0 ? (
        <ul className="iai-sug">
          {d.sugerencias.map((s) => (
            <li key={s.id} className="iai-s">
              <div className="iai-s-t">
                <b>{named(s.nombre)}</b>
                <span className="iai-s-cifra">
                  {s.clase === "ajuste" && s.limite_actual !== null
                    ? ti.limiteAntesDespues(money(s.limite_actual, s.divisa), money(s.monto, s.divisa))
                    : ti.nuevoMensual(money(s.monto, s.divisa))}
                </span>
                <span className="iai-s-porque">
                  <Sparkles aria-hidden={true} focusable={false} />
                  <span>
                    <ConNegritas texto={s.porque} />
                  </span>
                </span>
                {fallo?.id === s.id ? (
                  <span className="iai-s-fallo" role="alert">
                    {fallo.texto}
                  </span>
                ) : null}
                {fallo?.id === s.id && fallo.limite ? <CandadoProIPhone compacto /> : null}
              </div>
              {hechos[s.id] ? (
                <span className="iai-s-hecho" role="status">
                  <Check aria-hidden={true} focusable={false} />
                  {s.clase === "ajuste" ? ti.ajustado : ti.creado}
                </span>
              ) : (
                <button type="button" className="btn-s" disabled={guardando !== null} aria-busy={guardando === s.id} onClick={() => void aplicar(s)}>
                  {s.clase === "ajuste" ? ti.ajustar : ti.crear}
                </button>
              )}
            </li>
          ))}
        </ul>
      ) : null}
    </Marco>
  );
}
