/**
 * Varios a la vez en la Bandeja (BAN-14): la barra de abajo, como la de Registros, y la hoja para ponerles la misma cuenta o la
 * misma categoría (`InboxBulkActionsSheet` de la app). En Pendientes: cuenta, categoría, guardar, descartar y eliminar; en
 * Archivados: devolver y eliminar. Eliminar pregunta antes, en la misma barra.
 */
import type { ReactNode } from "react";
import { Archive, Check, Landmark, Tag, Trash2, Undo2, X } from "lucide-react";
import { texts } from "../i18n";
import { deArea } from "../i18n/areas/comun";
import { TEXTOS } from "../i18n/areas/bandeja";
import { tVarios as tv } from "../i18n/areas/registros-varios";
import type { Categoria, Cuenta } from "./api";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import { Hoja } from "./Hoja";
import "./registros/elegir.css";

const t = texts();
const tb = deArea(TEXTOS);

function Accion({ icono, texto, n, peligro, onClick }: { icono: ReactNode; texto: string; n?: number; peligro?: boolean; onClick: () => void }) {
  return (
    <button className={`btn-s${peligro ? " eleg-borrar" : ""}`} type="button" onClick={onClick} disabled={n === 0}>
      {icono}
      {n ? `${texto} · ${n}` : texto}
    </button>
  );
}

const oculto = { "aria-hidden": true, focusable: false } as const;

export function BarraDeVarios({ n, todos, borrando, archivados, onTodos, onCuenta, onCategoria, onGuardar, onDescartar, onDevolver, onPedirEliminar, onEliminar, onSalir }: {
  n: number;
  todos: { total: number; marcados: boolean };
  /** Se está preguntando si eliminar de verdad. */
  borrando: boolean;
  /** Cuántos de los elegidos se pueden devolver y eliminar; `null`: son pendientes. */
  archivados: { devolver: number; eliminar: number } | null;
  onTodos: () => void;
  onCuenta: () => void;
  onCategoria: () => void;
  /** `n`: cuántos de los elegidos tienen todo. */
  onGuardar: { n: number; hacer: () => void };
  onDescartar: () => void;
  onDevolver: () => void;
  /** Sin él, la nube aún no deja eliminar. */
  onPedirEliminar?: (si: boolean) => void;
  onEliminar: () => void;
  onSalir: () => void;
}) {
  const aEliminar = archivados?.eliminar ?? n;
  return (
    <div className="eleg-barra band-barra" role="toolbar" aria-label={tb.seleccionar}>
      <button className="ib" type="button" onClick={() => (borrando ? onPedirEliminar?.(false) : onSalir())} aria-label={t.app.cancelar}>
        <X {...oculto} />
      </button>
      <span className="eleg-n" role="status">
        {borrando ? tb.sinVuelta : n === 0 ? tb.pistaVarios : tb.seleccionados(n)}
      </span>
      {borrando ? (
        <button className="btn-s eleg-borrar" type="button" autoFocus onClick={onEliminar}>
          <Trash2 {...oculto} />
          {tb.eliminarSiempre} · {aEliminar}
        </button>
      ) : (
        <>
          <button className="btn-s" type="button" onClick={onTodos} disabled={todos.total === 0}>
            {todos.marcados ? tv.ninguno : tv.todos(todos.total)}
          </button>
          {n === 0 ? null : archivados ? (
            <span className="eleg-acc">
              <Accion icono={<Undo2 {...oculto} />} texto={tb.volverAPendientes} n={archivados.devolver} onClick={onDevolver} />
              <Accion icono={<Trash2 {...oculto} />} texto={tb.eliminar} n={archivados.eliminar} peligro onClick={() => onPedirEliminar?.(true)} />
            </span>
          ) : (
            <span className="eleg-acc">
              <Accion icono={<Landmark {...oculto} />} texto={tb.cuenta} onClick={onCuenta} />
              <Accion icono={<Tag {...oculto} />} texto={tb.categoria} onClick={onCategoria} />
              <Accion icono={<Check {...oculto} />} texto={tb.aprobar} n={onGuardar.n} onClick={onGuardar.hacer} />
              <Accion icono={<Archive {...oculto} />} texto={t.app.descartar} onClick={onDescartar} />
              {onPedirEliminar ? <Accion icono={<Trash2 {...oculto} />} texto={tb.eliminar} peligro onClick={() => onPedirEliminar(true)} /> : null}
            </span>
          )}
        </>
      )}
    </div>
  );
}

/** La misma cuenta o la misma categoría para todos: se toca y se aplica. */
export function HojaParaVarios({ que, n, cuentas, grupos, onElegir, onCerrar }: {
  que: "cuenta" | "categoria";
  n: number;
  cuentas: readonly Cuenta[];
  grupos: readonly Categoria[];
  onElegir: (id: string) => void;
  onCerrar: () => void;
}) {
  return (
    <Hoja className="band-varios" etiquetadaPor="band-varios-t" onClose={onCerrar}>
      <div className="det-h">
        <h2 id="band-varios-t">{que === "cuenta" ? tb.cuenta : tb.categoria}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X {...oculto} />
        </button>
      </div>
      <p className="bd-pista">{tb.seleccionados(n)}</p>
      {que === "cuenta" ? (
        <ul className="bd-quien">
          {cuentas
            .filter((c) => !c.archivada)
            .map((c) => (
              <li key={c.id}>
                <button className="band-cuenta" type="button" onClick={() => onElegir(c.id.toLowerCase())}>
                  <span>{c.nombre}</span>
                  <small>{c.divisa}</small>
                </button>
              </li>
            ))}
        </ul>
      ) : (
        <SelectorCategoria grupos={grupos} valor="" siempreAbierto deshabilitado={false} onCambio={(id) => (id ? onElegir(id.toLowerCase()) : undefined)} />
      )}
    </Hoja>
  );
}
