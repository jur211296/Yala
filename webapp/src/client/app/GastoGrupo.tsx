/**
 * Un gasto de grupo abierto, buscar dentro del grupo y los gastos por día (lote 10 de la auditoría del 16-dic-2026).
 *
 * La hoja es la de `GroupExpenseDetailSheet` de la app: importe con «descripción · fecha», «Tu parte» con su frase
 * (`GroupExpenseAmountResolver`), «Reparto» con su tipo y lo que le toca a cada persona (primero quien pagó, con «Pagó …»
 * debajo), y categoría y nota. La cuenta personal enlazada no está: la web no tiene el puente del iPhone. Las partes y el
 * tipo los calcula el servidor (`webapp/src/worker/groups.ts`, `repartoDe`).
 *
 * Buscar no viaja en la dirección: lo que se busca es de la página.
 */
import type { ReactNode } from "react";
import { X } from "lucide-react";
import { texts } from "../i18n";
import { tGrupos as tg } from "../i18n/areas/grupos";
import { diaDe, tuParteDe, type GrupoDetalle, type TuParte } from "./api";
import { Avatar } from "./Avatar";
import { tonoDe } from "./saldosDeGrupo";
import { simboloPorNombre, useCategorias } from "./categorias";
import { dayLabel, moneyCompleto } from "./format";
import { Hoja } from "./Hoja";
import { MontoCompleto } from "./Monto";
import "./grupos-detalle.css";

const t = texts();

export type GastoDeGrupo = GrupoDetalle["gastos"][number];
type Parte = GastoDeGrupo["partes"][number];

/** El nombre que se enseña: el de quien borró su cuenta llega como marca (`resolvedDisplayName`). */
function nombre(n: string, esTu: boolean): string {
  if (esTu) return t.grp.tu;
  if (n === "__deleted_user__") return t.grp.usuarioEliminado;
  return n || t.grp.sinNombre;
}

/** La frase de «Tu parte», según el caso que calcula `tuParteDe` (`api.ts`). */
function fraseDeTuParte(tu: TuParte): string {
  switch (tu.caso) {
    case "teDebe":
      return t.grp.teDebe(nombre(tu.quien, false));
    case "teDeben":
      return t.grp.rotTeDeben;
    case "leDebes":
      return t.grp.leDebes(nombre(tu.quien, false));
    case "noParticipaste":
      return tg.noParticipaste;
  }
}

/** La etiqueta junto a «Reparto» (`GruposPulidoDivisionDetalleText.splitLabel`). */
export function etiquetaDeReparto(r: GastoDeGrupo["reparto"]): string {
  switch (r.tipo) {
    case "equal":
      return tg.iguales;
    case "allForMe":
      return tg.todoTuyo;
    case "allFor":
      return tg.todoDe(nombre(r.nombre ?? "", r.esTu));
    case "exact":
      return tg.exacto;
    case "percentage":
      return tg.porcentaje;
    case "shares":
      return tg.proporciones;
    default:
      return tg.personalizado;
  }
}

function FilaParte({ p, g }: { p: Parte; g: GastoDeGrupo }) {
  const n = nombre(p.nombre, p.esTu);
  const total = moneyCompleto(g.importe, g.divisa);
  return (
    <div className="gg-parte">
      <Avatar nombre={nombre(p.nombre, false)} tono={tonoDe(p.clave ?? p.nombre)} />
      <span className="fila-t">
        <b>{n}</b>
        {p.pago ? <span>{p.esTu ? tg.pagaste(total) : tg.pago(total)}</span> : null}
      </span>
      <MontoCompleto importe={p.importe} divisa={g.divisa} className="amt" />
    </div>
  );
}

/** `pie` (paridad 5/9): Editar y Eliminar, si la web puede escribir en el grupo. */
export function GastoGrupoHoja({ g, onClose, pie }: { g: GastoDeGrupo; onClose: () => void; pie?: ReactNode }) {
  const sim = simboloPorNombre(useCategorias(), g.categoria, { primero: "subcategoria" });
  const titulo = g.descripcion || g.categoria || t.app.gasto;
  const tu = tuParteDe(g);
  const dia = dayLabel(diaDe(g.fecha));
  return (
    <Hoja className="det-sheet gg" etiqueta={titulo} onClose={onClose}>
      <div className="det-h">
        <h2>{titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="det-top">
        <span className="circ" style={{ background: sim.color }} aria-hidden="true">
          <sim.Icono size={22} strokeWidth={2.2} aria-hidden={true} focusable={false} />
        </span>
        <MontoCompleto importe={g.importe} divisa={g.divisa} className="amt det-amt" />
        <span className="gg-linea">{[g.descripcion || null, dia || null].filter(Boolean).join(" · ")}</span>
        {g.saldado || g.saldoInicial ? (
          <span className="gg-chips">
            {g.saldoInicial ? <span className="pest">{t.grp.saldoInicial}</span> : null}
            {g.saldado ? <span className="pest e-pagado">{t.grp.saldado}</span> : null}
          </span>
        ) : null}
      </div>

      <section className="gg-card" aria-label={tg.tuParte}>
        <div className="gg-tu">
          <span className="fila-t">
            <span>{tg.tuParte}</span>
            <b>{fraseDeTuParte(tu)}</b>
          </span>
          {tu.importe !== null ? <MontoCompleto importe={tu.importe} divisa={g.divisa} tam="media" className={tu.caso === "leDebes" ? "amt" : "amt in"} /> : null}
        </div>
      </section>

      <section className="gg-card" aria-labelledby={`gg-rep-${g.id}`}>
        <div className="gg-rep-h">
          <h3 id={`gg-rep-${g.id}`}>{tg.reparto}</h3>
          <span className="gg-tipo">{etiquetaDeReparto(g.reparto)}</span>
        </div>
        {g.partes.map((p, i) => (
          <FilaParte key={i} p={p} g={g} />
        ))}
      </section>

      {g.categoria || g.nota ? (
        <div className="det-list">
          {g.categoria ? (
            <div className="det-row">
              <span>{tg.categoria}</span>
              <span>{g.categoria}</span>
            </div>
          ) : null}
          {g.nota ? (
            <div className="det-row gg-nota">
              <span>{tg.nota}</span>
              <span>{g.nota}</span>
            </div>
          ) : null}
        </div>
      ) : null}
      {pie}
    </Hoja>
  );
}
