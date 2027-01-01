/**
 * «Presupuestos para ti» (`PresupuestosParaTiEntrada` de la app): con Yala Pro, lo que conviene crear o ajustar sale sin pedirlo, ya
 * marcado, con un solo botón y «Ahora no», que lo guarda hasta el mes siguiente. La cifra la calcula el servidor con lo que gastas; el
 * porqué lo escribe Yala IA solo si se pide. Sin nada que proponer, no sale.
 */
import { useEffect, useState } from "react";
import { Sparkles } from "lucide-react";
import { locale } from "../../i18n";
import { tInsights as ti } from "../../i18n/areas/ia";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { datosDeSugerencia, getJson, guardarPresupuesto, olvidarCacheIA, type PropuestasDePresupuesto, type RespuestaDePresupuestosSugeridos, type SugerenciaDePresupuesto } from "../api";
import { textoDeFallo } from "../formulario";
import { money, named } from "../format";
import { GotaDice } from "../mascota/GotaDice";
import { ConNegritas, ErrorDeIA, PresupuestosSugeridosIA, useInsightsIA } from "../panel/InsightsIA";

const tp = tPres.paraTi;
type Propuesta = PropuestasDePresupuesto["propuestas"][number];

/** El mes en que se dijo «Ahora no»: no vuelve hasta el siguiente. */
const CLAVE = "yala-web-presupuestos-para-ti";

/** «Crear 2 y ajustar 1», «Crear 2», «Ajustar 1» o «Elige al menos uno». */
export function textoDelBoton(elegidas: readonly Pick<Propuesta, "clase">[]): string {
  const nuevas = elegidas.filter((p) => p.clase === "nuevo").length;
  const ajustes = elegidas.length - nuevas;
  if (nuevas > 0 && ajustes > 0) return conTexto(tp.crearYAjustar, nuevas, ajustes);
  if (nuevas > 0) return conTexto(tp.crear, nuevas);
  return ajustes > 0 ? conTexto(tp.ajustar, ajustes) : tp.elige;
}

/** «1 de enero»: el primer día del mes siguiente. */
export function primeroDelSiguiente(hoy: string): string {
  const d = new Date(Date.UTC(Number(hoy.slice(0, 4)), Number(hoy.slice(5, 7)), 1));
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long", timeZone: "UTC" }).format(d);
}

export function PresupuestosParaTi({ hoy, refresco, onAplicado }: { hoy: string; /** Cambia al guardar o borrar un presupuesto: lo propuesto ya no vale. */ refresco: number; onAplicado: () => void }) {
  const mes = hoy.slice(0, 7);
  const [r, setR] = useState<PropuestasDePresupuesto | "error" | null>(null);
  const [quitadas, setQuitadas] = useState<ReadonlySet<string>>(new Set());
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [aviso, setAviso] = useState<string | null>(null);
  const [pospuesta, setPospuesta] = useState(() => {
    try {
      return localStorage.getItem(CLAVE) === mes;
    } catch {
      return false; // Sin almacenamiento, se propone en cada visita.
    }
  });
  const ia = useInsightsIA<RespuestaDePresupuestosSugeridos>("presupuestos-sugeridos", "");
  useEffect(() => {
    if (pospuesta) return;
    let vivo = true;
    getJson<PropuestasDePresupuesto>("/api/presupuestos/para-ti").then(
      (x) => vivo && setR(x),
      () => vivo && setR("error"),
    );
    return () => {
      vivo = false;
    };
  }, [pospuesta, refresco]);

  const dicho = aviso ? (
    <p className="pl-aviso" role="status">
      {aviso}
    </p>
  ) : null;
  if (pospuesta || r === null || r === "error") return dicho;
  // Sin Pro, la tarjeta de siempre, que se pide y dice cómo tenerlo.
  if (!r.pro) return <PresupuestosSugeridosIA onAplicado={onAplicado} />;
  if (r.propuestas.length === 0) return dicho;

  const elegidas = r.propuestas.filter((p) => !quitadas.has(p.id));
  const porques = new Map(ia.e.fase === "listo" ? ia.e.datos.sugerencias.map((s: SugerenciaDePresupuesto) => [s.id, s.porque]) : []);
  const primera = r.propuestas[0]!;
  const aplicar = async () => {
    setOcupado(true);
    setError(null);
    setAviso(null);
    const hechas = new Set<string>();
    try {
      for (const p of elegidas) {
        const q = datosDeSugerencia(p);
        if (!q) continue;
        await guardarPresupuesto(q.id, q.datos);
        hechas.add(p.id);
      }
      setAviso(tp.listo);
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
      if (hechas.size > 0) {
        // Lo ya guardado sale de la lista aunque otra fallara: repetir no crea dos veces.
        olvidarCacheIA("presupuestos-sugeridos");
        setR({ pro: true, propuestas: r.propuestas.filter((p) => !hechas.has(p.id)) });
        onAplicado();
      }
    }
  };
  const ahoraNo = () => {
    setPospuesta(true);
    setAviso(conTexto(tp.pospuesta, primeroDelSiguiente(hoy)));
    try {
      localStorage.setItem(CLAVE, mes);
    } catch {
      // Se calla solo mientras la página siga abierta.
    }
  };
  return (
    <section className="cd pre-pt" aria-label={tp.titulo}>
      <h2>{tp.titulo}</h2>
      <GotaDice
        sitio="presupuestos"
        estado="propone"
        acciones={
          <>
            <button className="btn-p" type="button" disabled={ocupado || elegidas.length === 0} aria-busy={ocupado} onClick={() => void aplicar()}>
              {textoDelBoton(elegidas)}
            </button>
            <button className="btn-s" type="button" disabled={ocupado} onClick={ahoraNo}>
              {tp.ahoraNo}
            </button>
          </>
        }
      >
        <b>{conTexto(tp.propuesta, money(primera.monto, primera.divisa), named(primera.nombre))}</b>
        <ul className="pre-pt-l">
          {r.propuestas.map((p) => (
            <li key={p.id}>
              <label>
                <input
                  type="checkbox"
                  checked={!quitadas.has(p.id)}
                  disabled={ocupado}
                  onChange={(e) => {
                    const s = new Set(quitadas);
                    if (e.target.checked) s.delete(p.id);
                    else s.add(p.id);
                    setQuitadas(s);
                  }}
                />
                <span className="pre-pt-t">
                  <b>{named(p.nombre)}</b>
                  <small>{p.limite_actual === null ? tp.nuevo : conTexto(tp.ajuste, money(p.limite_actual, p.divisa))}</small>
                  {porques.has(p.id) ? (
                    <small>
                      <ConNegritas texto={porques.get(p.id)!} />
                    </small>
                  ) : null}
                </span>
                <span className="amt">{money(p.monto, p.divisa)}</span>
              </label>
            </li>
          ))}
        </ul>
        {ia.e.fase === "listo" || ia.e.fase === "error" ? null : (
          <button className="pre-pt-ia" type="button" disabled={ia.e.fase === "cargando"} aria-busy={ia.e.fase === "cargando"} onClick={ia.pedir}>
            <Sparkles aria-hidden={true} focusable={false} />
            {ia.e.fase === "cargando" ? ti.analizando : tp.porQue}
          </button>
        )}
        {ia.e.fase === "error" ? <ErrorDeIA error={ia.e.error} onPedir={ia.pedir} /> : null}
      </GotaDice>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      {ia.hoja}
    </section>
  );
}
