/**
 * El calendario de Registros (lote 15 de la auditoría del 16-dic-2026), como `RecordsCalendarView` de la app: el mes con
 * lo gastado cada día (una barra proporcional al día de más gasto de TODO el período, sin mínimo, y la cifra corta) y un punto si entró dinero, con la
 * leyenda «Días con ingresos» debajo. Los días fuera del período elegido se ven apagados y no se tocan.
 *
 * Las cifras son las del resumen del servidor (`resumenRegistros`: `dias` y `entradas`), las mismas que la cabecera de
 * cada día en la lista, con tu parte de un gasto de grupo. Tocar un día lo elige y la lista enseña solo ese día; tocarlo
 * otra vez vuelve al período. Las flechas y el menú del mes van del primer mes con registros al último, y cambiar de mes suelta el
 * día elegido (YAL-866). Para los lectores de pantalla, la misma información en una tabla.
 */
import { ChevronDown, ChevronLeft, ChevronRight } from "lucide-react";
import { locale } from "../i18n";
import { tPagos as tp } from "../i18n/areas/pagos";
import { tRegistrosDetalle as td } from "../i18n/areas/registros-detalle";
import { tLista as tl } from "../i18n/areas/registros-lista";
import { celdasDelMes } from "../../worker/lecturas/pagos";
import { cifraCorta, largoDeBarra, maximoDelPeriodo, MINIMO, resumenDelDia } from "./registro";
import "./calendario.css";

export function rotuloMes(mes: string): string {
  const [y, m] = mes.split("-").map(Number) as [number, number];
  const s = new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, 1)));
  return s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
}

function nombresDeDias(fw: 1 | 2): string[] {
  const f = new Intl.DateTimeFormat(locale(), { weekday: "narrow", timeZone: "UTC" });
  // El 2 de enero de 2028 es domingo.
  return Array.from({ length: 7 }, (_, i) => f.format(new Date(Date.UTC(2028, 0, 2 + i + (fw === 1 ? 0 : 1)))));
}

function fechaLarga(dia: string): string {
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  return new Intl.DateTimeFormat(locale(), { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, d)));
}

export function RegistrosCalendario({
  mes,
  meses,
  onMes,
  desde,
  hasta,
  hoy,
  fw,
  gastos,
  entradas,
  divisa,
  elegido,
  onDia,
}: {
  mes: string;
  meses: readonly string[];
  onMes: (mes: string) => void;
  desde: string;
  hasta: string;
  hoy: string;
  fw: 1 | 2;
  gastos: Record<string, number>;
  entradas: Record<string, number>;
  divisa: string;
  elegido: string | null;
  onDia: (dia: string | null) => void;
}) {
  const celdas = celdasDelMes(mes, fw);
  const delMes = celdas.filter((d): d is string => !!d && d >= desde && d <= hasta);
  const maximo = maximoDelPeriodo(gastos, desde, hasta);
  const conIngresos = delMes.some((d) => (entradas[d] ?? 0) >= MINIMO);
  const conAlgo = delMes.filter((d) => (gastos[d] ?? 0) >= MINIMO || (entradas[d] ?? 0) >= MINIMO);
  const i = meses.indexOf(mes);
  const rotulo = rotuloMes(mes);

  return (
    <section className="rcal" aria-label={rotulo}>
      {meses.length > 1 ? (
        <div className="rcal-mes">
          <button type="button" className="ib" disabled={i <= 0} onClick={() => onMes(meses[i - 1]!)} aria-label={tp.mesAnterior} title={tp.mesAnterior}>
            <ChevronLeft aria-hidden={true} focusable={false} />
          </button>
          <h3 aria-live="polite">
            <span className="rcal-elegir">
              {rotulo}
              <ChevronDown aria-hidden={true} focusable={false} />
              <select aria-label={tl.otroMes} value={mes} onChange={(e) => onMes(e.target.value)}>
                {[...meses].reverse().map((m) => (
                  <option key={m} value={m}>
                    {rotuloMes(m)}
                  </option>
                ))}
              </select>
            </span>
          </h3>
          <button
            type="button"
            className="ib"
            disabled={i < 0 || i >= meses.length - 1}
            onClick={() => onMes(meses[i + 1]!)}
            aria-label={tp.mesSiguiente}
            title={tp.mesSiguiente}
          >
            <ChevronRight aria-hidden={true} focusable={false} />
          </button>
        </div>
      ) : (
        <h3 className="rcal-solo">{rotulo}</h3>
      )}
      <div className="rcal-sem" aria-hidden="true">
        {nombresDeDias(fw).map((n, k) => (
          <span key={k}>{n}</span>
        ))}
      </div>
      <div className="rcal-grid">
        {celdas.map((dia, k) => {
          if (!dia) return <span key={`h${k}`} aria-hidden="true" />;
          const dentro = dia >= desde && dia <= hasta;
          const gasto = dentro ? (gastos[dia] ?? 0) : 0;
          const entro = dentro ? (entradas[dia] ?? 0) : 0;
          const conGasto = gasto >= MINIMO;
          const conEntrada = entro >= MINIMO;
          const on = elegido === dia;
          const cls = ["rcal-d", dia === hoy ? "hoy" : "", on ? "on" : "", dentro ? "" : "fuera"].filter(Boolean).join(" ");
          const resumen = resumenDelDia(gasto, entro, divisa);
          return (
            <button
              key={dia}
              type="button"
              className={cls}
              disabled={!dentro}
              aria-pressed={on}
              aria-label={resumen ? `${fechaLarga(dia)}, ${resumen}` : fechaLarga(dia)}
              onClick={() => onDia(on ? null : dia)}
              data-dia={dia}
            >
              <span className="rcal-n">{Number(dia.slice(8))}</span>
              {conGasto ? (
                <>
                  <span className="rcal-barra" aria-hidden="true">
                    <span style={{ width: `${largoDeBarra(gasto, maximo)}%` }} />
                  </span>
                  <span className="rcal-c" aria-hidden="true">
                    {cifraCorta(gasto)}
                  </span>
                </>
              ) : null}
              {conEntrada ? <span className="rcal-p" aria-hidden="true" /> : null}
            </button>
          );
        })}
      </div>
      {conIngresos ? (
        <p className="rcal-ley">
          <span className="rcal-p" aria-hidden="true" />
          {td.leyendaIngresos}
        </p>
      ) : null}
      {/* La clase va en la caja: una tabla no se queda en 1 px y ensanchaba la página en el celular (REG-69). */}
      <div className="solo-lectores">
        <table>
          <caption>{rotulo}</caption>
          <tbody>
            {conAlgo.map((dia) => (
              <tr key={dia}>
                <th scope="row">{fechaLarga(dia)}</th>
                <td>{resumenDelDia(gastos[dia] ?? 0, entradas[dia] ?? 0, divisa)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  );
}
