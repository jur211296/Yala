/**
 * «Más» del celular y su «Personalizar» (PANEL-39 y PANEL-40, YAL-882), como en la app: dos accesos grandes arriba y, debajo, cada
 * sección con una fila por pantalla. En «Personalizar» se eligen esos dos, el orden de las secciones y las pestañas de abajo; lo
 * elegido se ve al momento y se guarda en este navegador (`disposicion.ts`).
 */
import { useId, type ReactNode } from "react";
import { ChartNoAxesColumnIncreasing, ChartPie, Check, ChevronRight, LayoutGrid, ListChecks, SlidersHorizontal, TrendingUp, Wrench, X } from "lucide-react";
import { texts } from "../i18n";
import { tCuotas } from "../i18n/areas/cuotas";
import { tLista } from "../i18n/areas/grupos-lista";
import { tMas } from "../i18n/areas/mas";
import { tMetas } from "../i18n/areas/metas";
import { tReportes } from "../i18n/areas/reportes";
import { alNavegar } from "./CuentaDetalle";
import { accesosDe, alternarPestana, armarMas, destinoDe, elegirArriba, guardarDisposicion, useDisposicion, type Acceso, type SeccionMas } from "./disposicion";
import { Hoja } from "./Hoja";
import { Icons } from "./icons";
import { Gota, useGotaVisible } from "./mascota/Gota";
import { capaDe, ELEGIBLES, ELEGIBLES_MAX, nav, usePaso, type Sec } from "./navegacion";
import { FilaConfig } from "./Panel";
import { mover, usePreferencias } from "./preferencias";
import "./mas.css";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

/** Cómo se ve cada acceso: su nombre, la frase de cuando va arriba, su ícono y su color. */
const ACCESO: Record<Acceso, { nombre: string; nota: string; icono: ReactNode; color: string }> = {
  panel: { nombre: t.app.panel, nota: tMas.panelNota, icono: <LayoutGrid {...I} />, color: "#6063f1" },
  registros: { nombre: t.app.registros, nota: tMas.registrosNota, icono: Icons.registros, color: "#a16207" },
  resumen: { nombre: tMas.resumen, nota: tMas.resumenNota, icono: <ListChecks {...I} />, color: "#2563eb" },
  tendencias: { nombre: tMas.tendencias, nota: tMas.tendenciasNota, icono: <TrendingUp {...I} />, color: "#15803d" },
  distribucion: { nombre: tMas.distribucion, nota: tMas.distribucionNota, icono: <ChartPie {...I} />, color: "#c2410c" },
  presupuestos: { nombre: t.app.presupuestos, nota: tMas.presupuestosNota, icono: Icons.presupuestos, color: "#9333ea" },
  pagos: { nombre: tMas.pagos, nota: tMas.pagosNota, icono: Icons.pagos, color: "#0f766e" },
  cuotas: { nombre: tCuotas.chip, nota: tMas.cuotasNota, icono: Icons.cuotas, color: "#4f46e5" },
  metas: { nombre: tMetas.chip, nota: tMas.metasNota, icono: Icons.metas, color: "#0e7490" },
  comparativa: { nombre: tMas.comparativa, nota: tMas.comparativaNota, icono: Icons.reportes, color: "#92400e" },
  flujo: { nombre: tMas.flujo, nota: tMas.flujoNota, icono: <ChartNoAxesColumnIncreasing {...I} />, color: "#0369a1" },
  grupos: { nombre: tLista.compartido, nota: tMas.gruposNota, icono: Icons.grupos, color: "#db006e" },
  bandeja: { nombre: t.app.bandeja, nota: tMas.bandejaNota, icono: Icons.bandeja, color: "#6063f1" },
  ia: { nombre: t.app.ia, nota: tMas.iaNota, icono: Icons.ia, color: "#6063f1" },
  buscar: { nombre: t.bus.abrir, nota: tMas.buscarNota, icono: Icons.search, color: "#62626d" },
  ajustes: { nombre: t.app.configurar, nota: tMas.ajustesNota, icono: Icons.configurar, color: "#62626d" },
};
const SECCION: Record<SeccionMas, { nombre: string; icono: ReactNode }> = {
  estadisticas: { nombre: t.app.estadisticas, icono: Icons.estadisticas },
  planificacion: { nombre: t.app.planificacion, icono: Icons.planificacion },
  reportes: { nombre: tReportes.reportes, icono: Icons.reportes },
  herramientas: { nombre: tMas.herramientas, icono: <Wrench {...I} /> },
};
const PESTANA: Partial<Record<Sec, string>> = {
  registros: t.app.registros,
  planificacion: t.app.planificacion,
  grupos: tLista.compartido,
  estadisticas: t.app.estadisticas,
  reportes: tReportes.reportes,
};

export function Mas({ home, pendientes, onBuscar }: { home: Sec; /** Cuántos esperan en la Bandeja, ya escrito; `null` si ninguno. */ pendientes: string | null; onBuscar: () => void }) {
  const d = useDisposicion();
  const { soloGastos } = usePreferencias();
  const conGota = useGotaVisible();
  const { arriba, secciones } = armarMas(d, soloGastos);
  const abierta = capaDe(usePaso(), "personalizar-mas") !== undefined;

  const acceso = (a: Acceso, grande: boolean) => {
    const { nombre, nota, icono, color } = ACCESO[a];
    const dibujo = a === "ia" && conGota ? (
      <Gota lado={grande ? 40 : 30} mov="quieta" />
    ) : (
      <span className={grande ? "tic" : "aj-sq"} style={{ background: color }}>
        {icono}
      </span>
    );
    const globo = a === "bandeja" && pendientes ? <span className="badge">{pendientes}</span> : null;
    const dentro = grande ? (
      <>
        {dibujo}
        <span className="tile-t">
          <b>{nombre}</b>
          <span>{nota}</span>
        </span>
        {globo}
      </>
    ) : (
      <>
        {dibujo}
        <span className="aj-t">{nombre}</span>
        {globo}
        <ChevronRight className="aj-chev" {...I} />
      </>
    );
    const clase = grande ? "tile" : "aj-fila aj-ir";
    const destino = destinoDe(a, home);
    if (!destino) {
      return (
        <button key={a} className={clase} type="button" onClick={onBuscar}>
          {dentro}
        </button>
      );
    }
    const ir = () => {
      nav().ir(destino.url, { texto: destino.texto });
      window.scrollTo(0, 0);
    };
    return (
      <a key={a} className={clase} href={destino.url} onClick={alNavegar(destino.url, ir)}>
        {dentro}
      </a>
    );
  };

  return (
    <div className="mas">
      <div className="tiles">{arriba.map((a) => acceso(a, true))}</div>
      {secciones.map((s) => (
        <section key={s.id} aria-labelledby={`mas-${s.id}`}>
          <h2 id={`mas-${s.id}`}>
            {SECCION[s.id].icono}
            {SECCION[s.id].nombre}
          </h2>
          <div className="aj-grupo">{s.accesos.map((a) => acceso(a, false))}</div>
        </section>
      ))}
      <button className="btn-s mas-personalizar" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "personalizar-mas" })}>
        <SlidersHorizontal size={16} {...I} />
        {tMas.personalizar}
      </button>
      {abierta ? <HojaPersonalizar soloGastos={soloGastos} onCerrar={() => nav().cerrar()} /> : null}
    </div>
  );
}

export function HojaPersonalizar({ soloGastos, onCerrar }: { soloGastos: boolean; onCerrar: () => void }) {
  const d = useDisposicion();
  const uid = useId();
  const { arriba } = armarMas(d, soloGastos);
  const lleno = d.pestanas.length >= ELEGIBLES_MAX;
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tMas.personalizar}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <div className="fm-form">
        <section aria-labelledby={`${uid}-p`}>
          <h3 className="aj-h" id={`${uid}-p`}>
            {tMas.pestanas}
          </h3>
          <div className="aj-grupo">
            {[...d.pestanas, ...ELEGIBLES.filter((s) => !d.pestanas.includes(s))].map((s, i) => {
              const puesta = d.pestanas.includes(s);
              return (
                <FilaConfig
                  key={s}
                  nombre={PESTANA[s] ?? s}
                  visible={puesta}
                  bloqueada={!puesta && lleno}
                  onVisible={() => guardarDisposicion({ pestanas: alternarPestana(s, d.pestanas) })}
                  i={i}
                  total={d.pestanas.length}
                  onMover={puesta ? (paso) => guardarDisposicion({ pestanas: mover(d.pestanas, i, paso) }) : undefined}
                />
              );
            })}
          </div>
          <p className="aj-pie">
            {tMas.pestanasPie} {tMas.reglas}
          </p>
        </section>
        <section aria-labelledby={`${uid}-a`}>
          <h3 className="aj-h" id={`${uid}-a`}>
            {tMas.arriba}
          </h3>
          <div className="mas-arriba" role="group" aria-labelledby={`${uid}-a`}>
            {accesosDe(soloGastos).map((a) => (
              <button key={a} type="button" className="mas-op" aria-pressed={arriba.includes(a)} onClick={() => guardarDisposicion({ arriba: elegirArriba(a, arriba) })}>
                {arriba.includes(a) ? <Check {...I} /> : null}
                {ACCESO[a].nombre}
              </button>
            ))}
          </div>
          <p className="aj-pie">{tMas.arribaPie}</p>
        </section>
        <section aria-labelledby={`${uid}-s`}>
          <h3 className="aj-h" id={`${uid}-s`}>
            {tMas.orden}
          </h3>
          <div className="aj-grupo">
            {d.secciones.map((s, i) => (
              <FilaConfig key={s} nombre={SECCION[s].nombre} i={i} total={d.secciones.length} onMover={(paso) => guardarDisposicion({ secciones: mover(d.secciones, i, paso) })} />
            ))}
          </div>
          <p className="aj-pie">{tMas.nota}</p>
        </section>
      </div>
    </Hoja>
  );
}
