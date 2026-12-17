/**
 * La nota de salud financiera (lote 21 de la auditoría del 16-dic-2026): la tarjeta con su anillo, en el Panel y en
 * Estadísticas › Resumen, y la hoja con el detalle de cada parte. Como en la app (`FinancialScoreCompactCard`,
 * `ResumenSaludFranja`, `SaludFinancieraDetalle`): el porqué, qué mirar y la racha, solo por reglas. La IA no sale en
 * la web: sin Pro se enseña la línea de Pro con «Ver Pro»; con Pro, nada.
 *
 * Las cifras salen de `/api/salud-financiera` (`worker/lecturas/saludFinanciera.ts`), con el período de quien la monta.
 * Sin datos suficientes no se enseña ningún número: el anillo dice «—» y la línea de abajo, lo que falta.
 */
import { useEffect, useId, useState } from "react";
import { ChevronRight } from "lucide-react";
import { locale, texts } from "../i18n";
import { tSalud as ts } from "../i18n/areas/salud-financiera";
import { escribirPeriodo, type Periodo } from "../../worker/lecturas/periodos";
import type { Parte } from "../../worker/lecturas/saludCalculo";
import type { SaludFinanciera as Salud } from "../../worker/lecturas/saludFinanciera";
import { getJson } from "./api";
import { money, shortDate } from "./format";
import { Hoja } from "./Hoja";
import { capaDe, nav, usePaso } from "./navegacion";
import "./salud-financiera.css";

const t = texts();

function useLectura<T>(path: string | null): { d: T | null; error: boolean; retry: () => void } {
  const [leido, setLeido] = useState<{ path: string; d: T } | null>(null);
  const [fallo, setFallo] = useState<string | null>(null);
  const [vez, setVez] = useState(0);
  useEffect(() => {
    if (!path) return;
    let vivo = true;
    setFallo(null);
    getJson<T>(path).then(
      (d) => vivo && setLeido({ path, d }),
      () => vivo && setFallo(path),
    );
    return () => {
      vivo = false;
    };
  }, [path, vez]);
  const d = leido && leido.path === path ? leido.d : null;
  return { d, error: !d && fallo !== null && fallo === path, retry: () => setVez((v) => v + 1) };
}

const NOMBRE: Record<Parte, () => string> = { budget: () => ts.parteBudget, activity: () => ts.parteActivity, bills: () => ts.parteBills, savings: () => ts.tqNombre };

/** Índigo arriba y rosa abajo, como `FinancialScoreTint`: nada de rojo de alarma. */
export function tinteDe(nota: number): string {
  const t = (100 - Math.max(50, Math.min(100, nota))) / 50;
  return `color-mix(in oklab, var(--sf-indigo) ${Math.round((1 - t) * 100)}%, var(--sf-rosa))`;
}

function Anillo({ nota, tam = 46, etiqueta }: { nota: number | null; tam?: number; etiqueta?: string }) {
  const r = 18;
  const c = 2 * Math.PI * r;
  const progreso = nota === null ? 0 : nota / 100;
  return (
    <span className="sf-anillo" style={{ width: tam, height: tam }} role="img" aria-label={etiqueta ?? (nota === null ? ts.sinDatosVoz : ts.deCien(nota))}>
      <svg viewBox="0 0 44 44" width={tam} height={tam} aria-hidden="true" focusable="false">
        <circle cx="22" cy="22" r={r} className="sf-carril" />
        {nota === null ? null : (
          <circle cx="22" cy="22" r={r} className="sf-arco" style={{ stroke: tinteDe(nota) }} strokeDasharray={`${c * progreso} ${c}`} transform="rotate(-90 22 22)" />
        )}
      </svg>
      <b className={nota === null ? "sf-vacia" : undefined} aria-hidden="true">
        {nota ?? "—"}
      </b>
    </span>
  );
}

/** El mensaje corto de la tarjeta (`FinancialScoreCopy.cardMessage`). */
function mensaje(s: Salud): string {
  switch (s.mensaje) {
    case "startActivity":
      return ts.startActivity;
    case "startBudget":
      return ts.startBudget;
    case "startBills":
      return ts.startBills;
    case "stepActivity":
      return ts.stepActivity;
    case "stepBudget":
      return ts.stepBudget;
    case "stepBills":
      return ts.stepBills;
    case "stepSavings":
      return ts.tqStep;
    case "highWithAlerts":
      return ts.titHighWithAlerts;
    case "stepGood":
      return ts.stepGood;
  }
}

/** Sin nota: qué falta para tenerla (`missingLine`). */
function lineaFaltan(s: Salud): string | null {
  if (s.faltan === null) return null;
  if (s.faltan === "todas") return ts.faltanTodas;
  const [a, b] = s.faltan.cuales;
  return ts.faltanDos(NOMBRE[a](), NOMBRE[b]());
}

/** Lo que va mal y la nota no ve, una vez cada cosa (`unseenLine`). */
function lineaNoVe(s: Salud): string | null {
  const items = [...new Set(s.no_ve.map((n) => ts.enNegativo(n)))];
  return items.length ? ts.noVe(items.join(" · ")) : null;
}

function partesVisibles(s: Salud): Parte[] {
  return s.solo_gastos ? ["budget", "activity", "bills"] : ["budget", "activity", "bills", "savings"];
}

/**
 * La tarjeta. `panel`: la fila baja de «Tus finanzas» (anillo, título, mensaje). `resumen`: la franja de Estadísticas,
 * con las partes en barras cortas debajo.
 */
export function TarjetaSalud({ periodo, variante }: { periodo: Periodo; variante: "panel" | "resumen" }) {
  const path = `/api/salud-financiera?${new URLSearchParams({ periodo: escribirPeriodo(periodo) })}`;
  const { d, error, retry } = useLectura<Salud>(path);
  const paso = usePaso();
  const abierta = capaDe(paso, "salud");

  if (error) {
    return (
      <section className="cd sf-tarjeta" aria-label={ts.titulo}>
        <p className="empty">{t.app.noCargo}</p>
        <button className="btn-s" type="button" onClick={retry}>
          {t.app.reintentar}
        </button>
      </section>
    );
  }
  if (!d) {
    return (
      <section className="cd sf-tarjeta" aria-busy="true" aria-label={`${ts.titulo}, ${ts.cargando}`}>
        <div className="sf-fila">
          <span className="skel sf-skel-anillo" />
          <span className="sf-textos">
            <span className="skel" style={{ width: "45%" }} />
            <span className="skel" style={{ width: "70%" }} />
          </span>
        </div>
      </section>
    );
  }
  const faltan = lineaFaltan(d);
  const noVe = lineaNoVe(d);
  return (
    <section className={`cd sf-tarjeta sf-${variante}`} aria-label={ts.titulo}>
      <button type="button" className="sf-fila sf-abrir" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "salud" })}>
        <Anillo nota={d.total} />
        <span className="sf-textos">
          <b>{ts.titulo}</b>
          <span className="sf-msg">{mensaje(d)}</span>
        </span>
        <ChevronRight className="sf-chev" aria-hidden={true} focusable={false} />
      </button>
      {variante === "resumen" ? (
        <ul className="sf-barras">
          {partesVisibles(d).map((p) => (
            <li key={p}>
              <span className="sf-barra-t">
                <span>{NOMBRE[p]()}</span>
                <b>{d.partes[p] ?? "—"}</b>
              </span>
              <span className="sf-barra" aria-hidden="true">
                {d.partes[p] === null ? null : <span style={{ width: `${d.partes[p]}%`, background: tinteDe(d.partes[p]!) }} />}
              </span>
            </li>
          ))}
        </ul>
      ) : null}
      {faltan ? <p className="sf-linea fade">{faltan}</p> : null}
      {noVe ? <p className="sf-linea">{noVe}</p> : null}
      {abierta ? <HojaSalud s={d} onClose={() => nav().cerrar()} /> : null}
    </section>
  );
}

function titular(s: Salud): string {
  switch (s.titular) {
    case "high":
      return ts.titHigh;
    case "highWithAlerts":
      return ts.titHighWithAlerts;
    case "mid":
      return ts.titMid;
    case "low":
      return ts.titLow;
    case "notYet":
      return ts.titNotYet;
    case "empty":
      return ts.titEmpty;
  }
}

const NOMBRE_SECCION = { budgets: () => ts.secBudgets, commitments: () => ts.secCommitments, rhythm: () => ts.secRhythm, teQueda: () => ts.tqNombre } as const;
const PARTE_DE = { budgets: "budget", commitments: "bills", rhythm: "activity", teQueda: "savings" } as const;

function capsula(m: Salud["hoja"]["secciones"][number]["motivo"]): string {
  switch (m) {
    case "createOne":
      return ts.capCreateOne;
    case "addPayments":
      return ts.capAddPayments;
    case "recordToday":
      return ts.capRecordToday;
    case "teQuedaEmpty":
      return ts.tqCapsula;
    case "noData":
      return ts.capNoData;
  }
}

/** Fecha corta del día (`2026-12-22` → «22 dic»), sin que la zona horaria del navegador la mueva. */
/** «22 dic», sin el punto de la abreviatura: varias frases acaban en la fecha y ponen el suyo. */
export const dia = (d: string) => shortDate(`${d}T12:00:00`).replace(/\.$/, "");

function consejo(s: Salud): string {
  const c = s.hoja.consejo;
  switch (c.tipo) {
    case "noAlcanza":
      return ts.adviceNotEnough(dia(s.hoja.compromisos.fin_de_mes));
    case "presupuestoPasado":
      return ts.adviceOverBudget(c.nombre);
    case "variosPasados":
      return ts.adviceOverMany(c.n);
    case "pagoVencido":
      return ts.adviceOverdue(c.nombre);
    case "creaPresupuesto":
      return ts.adviceCreateBudget;
    case "agregaPagos":
      return ts.adviceAddPayments;
    case "registraMasSeguido":
      return ts.adviceRhythm;
    case "todoBien":
      return ts.adviceAllGood;
  }
}

function HojaSalud({ s, onClose }: { s: Salud; onClose: () => void }) {
  const titulo = useId();
  const plan = useLectura<{ pro: boolean }>("/api/ajustes/plan");
  const total = s.total;
  return (
    <Hoja etiquetadaPor={titulo} onClose={onClose} className="sf-hoja">
      <header className="sf-cab">
        <h2 id={titulo}>{ts.titulo}</h2>
        <button type="button" className="btn-s" onClick={onClose}>
          {t.app.cerrar}
        </button>
      </header>
      <div className="sf-hero">
        <Anillo nota={total} tam={96} />
        <div>
          <p className="sf-titular">{titular(s)}</p>
          <p className="fade small">{ts.escala}</p>
        </div>
      </div>
      {lineaFaltan(s) ? <p className="sf-linea fade">{lineaFaltan(s)}</p> : null}
      {lineaNoVe(s) ? <p className="sf-linea">{lineaNoVe(s)}</p> : null}
      <p className="sf-consejo">{consejo(s)}</p>

      {/* Tabla para lectores de pantalla: cada parte con su nota y su peso. */}
      <table className="sf-oculto">
        <caption>{ts.titulo}</caption>
        <tbody>
          {partesVisibles(s).map((p) => (
            <tr key={p}>
              <th scope="row">{NOMBRE[p]()}</th>
              <td>{s.partes[p] === null ? ts.sinDatosVoz : ts.deCien(s.partes[p]!)}</td>
              <td>{ts.pesa(s.pesos[p])}</td>
            </tr>
          ))}
        </tbody>
      </table>

      {s.hoja.secciones.map(({ seccion, estado, motivo }) => {
        const parte = PARTE_DE[seccion];
        const nota = s.partes[parte];
        return (
          <section key={seccion} className="sf-sec" aria-labelledby={`${titulo}-${seccion}`}>
            <div className="sf-sec-cab">
              <Anillo nota={nota} tam={40} />
              <div>
                <h3 id={`${titulo}-${seccion}`}>{NOMBRE_SECCION[seccion]()}</h3>
                <span className="fade small">{ts.pesa(s.pesos[parte])}</span>
              </div>
              <span className={`sf-estado sf-${estado}`}>{nota === null ? capsula(motivo) : estado === "good" ? ts.good : ts.review}</span>
            </div>
            <Detalle s={s} seccion={seccion} />
          </section>
        );
      })}

      {s.regla_del_limite ? <p className="note-y">{ts.reglaDelLimite}</p> : null}
      {s.aproximado ? <p className="note-y">{t.est.aproximado}</p> : null}
      {s.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}

      <details className="sf-como">
        <summary>{ts.secComo}</summary>
        <p>{ts.explicaTotal}</p>
        <p>
          <b>{ts.parteBudget}</b> · {ts.explicaBudget}
        </p>
        <p>
          <b>{ts.parteActivity}</b> · {ts.explicaActivity}
        </p>
        <p>
          <b>{ts.parteBills}</b> · {s.solo_gastos ? ts.explicaBillsSoloGastos : ts.explicaBills}
        </p>
        {s.solo_gastos ? null : (
          <p>
            <b>{ts.tqNombre}</b> · {ts.tqExplica}
          </p>
        )}
      </details>

      {plan.d && !plan.d.pro ? (
        <p className="sf-pro">
          <span>{ts.pro}</span>
          <a className="btn-s" href="/configurar" onClick={(e) => { if (e.metaKey || e.ctrlKey || e.button !== 0) return; e.preventDefault(); nav().ir("/configurar"); }}>
            {ts.proCta}
          </a>
        </p>
      ) : null}
    </Hoja>
  );
}

function Detalle({ s, seccion }: { s: Salud; seccion: Salud["hoja"]["secciones"][number]["seccion"] }) {
  const h = s.hoja;
  switch (seccion) {
    case "budgets": {
      if (h.presupuestos.length === 0) return <p className="sf-texto">{ts.bEmptyLead(s.pesos.budget)}</p>;
      const pasados = h.presupuestos.filter((p) => p.gastado > p.limite);
      const dentro = h.presupuestos.length - pasados.length;
      const p0 = pasados[0];
      const frase =
        pasados.length === 0
          ? h.presupuestos.length === 1
            ? ts.bOneWithin(h.presupuestos[0]!.nombre)
            : ts.bAllWithin(h.presupuestos.length)
          : pasados.length > 1
            ? ts.bManyOver(pasados.length)
            : dentro === 0
              ? ts.bOnlyOver(p0!.nombre, money(p0!.gastado - p0!.limite, p0!.divisa))
              : dentro === 1
                ? ts.bOverOneOther(p0!.nombre, money(p0!.gastado - p0!.limite, p0!.divisa))
                : ts.bOverOthers(p0!.nombre, money(p0!.gastado - p0!.limite, p0!.divisa), dentro);
      return (
        <>
          <p className="sf-texto">{frase}</p>
          <ul className="sf-presupuestos">
            {h.presupuestos.map((p) => {
              const pasado = p.gastado > p.limite;
              const ratio = p.limite > 0 ? Math.min(1, p.gastado / p.limite) : 1;
              return (
                <li key={p.id}>
                  <span className="sf-barra-t">
                    <span>{p.nombre}</span>
                    <span className="small">
                      {pasado ? ts.bOver : ts.bLeft} <b className="amt">{money(Math.abs(p.limite - p.gastado), p.divisa)}</b>
                    </span>
                  </span>
                  <span className="sf-barra" aria-hidden="true">
                    <span className={pasado ? "sf-pasado" : undefined} style={{ width: `${Math.round(ratio * 100)}%` }} />
                  </span>
                </li>
              );
            })}
          </ul>
        </>
      );
    }
    case "commitments": {
      const c = h.compromisos;
      if (!c.hay_pagos) return <p className="sf-texto">{s.solo_gastos ? ts.cEmptyLeadSinDinero : ts.cEmptyLead(money(c.saldo, s.divisa))}</p>;
      // Lo apuntado con fecha futura también cuenta para saber si alcanza (`Comparacion.diferencia`).
      const falta = c.pendiente - (c.saldo + c.diferencia_futura);
      return (
        <>
          {c.pendiente > 0 ? (
            <>
              <p className="sf-texto">{s.solo_gastos ? ts.cLeadSoloGastos(money(c.pendiente, s.divisa)) : ts.cLead(money(c.pendiente, s.divisa), money(c.saldo, s.divisa))}</p>
              {s.solo_gastos ? null : <p className="sf-texto">{falta > 0 ? ts.cShort(money(falta, s.divisa)) : ts.cEnough(money(-falta, s.divisa))}</p>}
              <p className="fade small">{c.fechas_pendientes === 1 ? ts.cPendingOne(dia(c.fin_de_mes)) : ts.cPendingOther(c.fechas_pendientes, dia(c.fin_de_mes))}</p>
            </>
          ) : (
            <p className="sf-texto">{ts.cAllPaid(mesDe(s.hoy))}</p>
          )}
          {!s.solo_gastos && c.diferencia_futura !== 0 ? (
            <p className="fade small">{c.diferencia_futura < 0 ? ts.cFutureOut(money(-c.diferencia_futura, s.divisa)) : ts.cFutureIn(money(c.diferencia_futura, s.divisa))}</p>
          ) : null}
          {c.vencidos.map((v) => (
            <p key={`${v.nombre}-${v.dia}`} className="sf-texto sf-vencido">
              {ts.cOverdueDate(v.nombre, dia(v.dia))}
            </p>
          ))}
          {c.proximo ? <p className="sf-texto">{ts.cNext(c.proximo.nombre, dia(c.proximo.dia))}</p> : null}
        </>
      );
    }
    case "rhythm": {
      const r = h.ritmo;
      return (
        <>
          {r.racha > 0 ? <p className="sf-racha">{r.racha === 1 ? ts.rachaUno(r.racha) : ts.rachaVarios(r.racha)}</p> : null}
          <p className="sf-texto">{r.hoy ? ts.rachaHoy : r.racha > 0 ? ts.rachaSigue : ts.rachaEmpieza}</p>
          <ol className="sf-tira" aria-label={ts.rachaPie(r.tira.length)}>
            {r.tira.map((x) => (
              <li key={x.dia} className={x.registro ? "si" : undefined}>
                <span className="sf-oculto">
                  {dia(x.dia)}: {x.registro ? "✓" : "—"}
                </span>
              </li>
            ))}
          </ol>
          <p className="fade small" aria-hidden="true">
            {ts.rachaPie(r.tira.length)}
          </p>
        </>
      );
    }
    case "teQueda": {
      const q = h.te_queda;
      if (!q || q.ingresos <= 0) return <p className="sf-texto">{ts.tqLeadEmpty}</p>;
      const queda = q.ingresos - q.gastos;
      return (
        <p className="sf-texto">
          {queda >= 0
            ? ts.tqLeft(money(q.ingresos, s.divisa), money(q.gastos, s.divisa), money(queda, s.divisa), Math.round((queda / q.ingresos) * 100))
            : ts.tqOver(money(q.ingresos, s.divisa), money(q.gastos, s.divisa), money(-queda, s.divisa))}
        </p>
      );
    }
  }
}

/** «diciembre», el mes de hoy, para «Ya pagaste todo lo planificado de diciembre». */
function mesDe(hoy: string): string {
  const [a, m] = hoy.split("-").map(Number);
  return new Intl.DateTimeFormat(locale(), { month: "long", timeZone: "UTC" }).format(Date.UTC(a!, m! - 1, 15));
}
