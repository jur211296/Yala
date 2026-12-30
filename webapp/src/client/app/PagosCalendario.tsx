/**
 * El calendario compacto de Pagos planificados (rediseño del 28-dic-2026, pieza 7; antes, lote 8 de la auditoría del
 * 16-dic-2026). La marca de cada día va en su círculo: pagado en tinte, por pagar con aro índigo, vencido con aro ámbar y
 * saltado tachado; hoy, relleno en tinta, con el aro por fuera si le falta algo. Debajo, la leyenda; y para los lectores de
 * pantalla, la misma información en una tabla.
 *
 * Tocar un día enseña solo sus pagos en la lista; tocarlo otra vez vuelve al mes entero.
 */
import { locale } from "../i18n";
import { tPagos as tp } from "../i18n/areas/pagos";
import { celdasDelMes, marcaDelDia, type FechaDePago, type Marca } from "../../worker/lecturas/pagos";
import { simboloPorNombre, type Cats } from "./categorias";
import { named } from "./format";
import { LogoDePago } from "./logos/LogoDePago";

function nombresDeDias(fw: 1 | 2): string[] {
  const f = new Intl.DateTimeFormat(locale(), { weekday: "narrow", timeZone: "UTC" });
  // El 2 de enero de 2028 es domingo.
  return Array.from({ length: 7 }, (_, i) => f.format(new Date(Date.UTC(2028, 0, 2 + i + (fw === 1 ? 0 : 1)))));
}

export function fechaLarga(dia: string): string {
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  return new Intl.DateTimeFormat(locale(), { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, d)));
}

const ESTADO: Record<FechaDePago["estado"], () => string> = {
  pagado: () => tp.pagado,
  saltado: () => tp.saltado,
  pausado: () => tp.pausado,
  vencido: () => tp.vencido,
  hoy: () => tp.venceHoy,
  proximo: () => tp.pendiente,
};
export function textoEstado(f: Pick<FechaDePago, "estado" | "movimiento">): string {
  if (f.estado === "pagado" && f.movimiento === "ingreso") return tp.recibido;
  return ESTADO[f.estado]();
}

/** Los logos de los pagos del día (PAGO-25), como en la app: uno solo, grande; hasta cuatro, juntos; con más, tres y «+N». */
function LogosDelDia({ pagos, cats }: { pagos: readonly FechaDePago[]; cats: Cats }) {
  const ver = pagos.length > 4 ? pagos.slice(0, 3) : pagos;
  return (
    <span className={`pcal-l${pagos.length === 1 ? " uno" : ""}`} aria-hidden="true">
      {ver.map((f) => {
        const sim = simboloPorNombre(cats, f.categoria, { primero: "subcategoria" });
        const clase = f.estado === "pagado" || f.estado === "saltado" ? "hecho" : "";
        return (
          <LogoDePago key={f.id} nombre={f.nombre} logo={f.logo} foto={f.foto} clase={clase}>
            <span className={`circ ${clase}`} style={{ background: sim.color }}>
              <sim.Icono size={12} strokeWidth={2.4} aria-hidden={true} focusable={false} />
            </span>
          </LogoDePago>
        );
      })}
      {pagos.length > 4 ? <small>+{pagos.length - 3}</small> : null}
    </span>
  );
}

export function PagosCalendario({
  mes,
  rotuloMes,
  hoy,
  fw,
  fechas,
  cats,
  elegido,
  onDia,
}: {
  mes: string;
  rotuloMes: string;
  hoy: string;
  fw: 1 | 2;
  fechas: readonly FechaDePago[];
  cats: Cats;
  elegido: string | null;
  onDia: (dia: string) => void;
}) {
  const porDia = new Map<string, FechaDePago[]>();
  for (const f of fechas) porDia.set(f.dia, [...(porDia.get(f.dia) ?? []), f]);
  const celdas = celdasDelMes(mes, fw);
  const conPagos = [...porDia.keys()].sort();

  return (
    <div className="pcal">
      <div className="pcal-sem" aria-hidden="true">
        {nombresDeDias(fw).map((n, i) => (
          <span key={i}>{n}</span>
        ))}
      </div>
      <div className="pcal-grid">
        {celdas.map((dia, i) => {
          if (!dia) return <span key={`h${i}`} aria-hidden="true" />;
          const del = porDia.get(dia) ?? [];
          const marca = marcaDelDia(del);
          const n = Number(dia.slice(8));
          const cls = ["pcal-d", dia === hoy ? "hoy" : "", elegido === dia ? "on" : "", marca ? `m-${marca}` : ""].filter(Boolean).join(" ");
          if (del.length === 0) {
            return (
              <span key={dia} className={cls} aria-hidden="true">
                <span className="pcal-n">{n}</span>
              </span>
            );
          }
          return (
            <button
              key={dia}
              type="button"
              className={cls}
              aria-pressed={elegido === dia}
              aria-label={`${tp.abrirDia(fechaLarga(dia), del.length)} · ${[...new Set(del.map(textoEstado))].join(", ")}`}
              onClick={() => onDia(dia)}
            >
              <span className="pcal-n">{n}</span>
              <LogosDelDia pagos={del} cats={cats} />
            </button>
          );
        })}
      </div>
      <ul className="pcal-ley" aria-label={tp.leyenda}>
        {(["pagado", "pendiente", "vencido", "saltado"] as Marca[]).map((m) => (
          <li key={m}>
            <i className={`m-${m}`} aria-hidden="true" />
            {m === "pagado" ? tp.pagado : m === "pendiente" ? tp.pendiente : m === "vencido" ? tp.vencido : tp.saltado}
          </li>
        ))}
      </ul>
      <table className="solo-lectores">
        <caption>{tp.porDia(rotuloMes)}</caption>
        <thead>
          <tr>
            <th scope="col">{tp.dia}</th>
            <th scope="col">{tp.pagos}</th>
          </tr>
        </thead>
        <tbody>
          {conPagos.map((dia) => (
            <tr key={dia}>
              <th scope="row">{fechaLarga(dia)}</th>
              <td>
                {porDia
                  .get(dia)!
                  .map((f) => `${named(f.nombre)} (${textoEstado(f)})`)
                  .join(", ")}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
