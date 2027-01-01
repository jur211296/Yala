/**
 * El modo de elegir varios en Registros: la barra de abajo, que siempre está a la vista, y la pregunta antes de borrar
 * (`RecordsSelectionBar` y `RecordBulkActionLogic.DeleteDialog` de la app).
 */
import type { ReactNode } from "react";
import { Pencil, Trash2, X } from "lucide-react";
import { texts } from "../../i18n";
import { tRegistrosDetalle as td } from "../../i18n/areas/registros-detalle";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import type { ConDevoluciones } from "../api";
import { Hoja } from "../Hoja";
import { CuerpoDeBorrado, type Sueltas } from "./MiParteGasto";
import "./elegir.css";

const t = texts();

export function BarraDeEleccion({
  n,
  todos,
  listo,
  onTodos,
  onEditar,
  onBorrar,
  onSalir,
}: {
  n: number;
  /** Cuántos marca «Seleccionar los N», y si ya lo están. */
  todos: { total: number; marcados: boolean };
  /** Ya se sabe qué son los elegidos: se pueden cambiar o borrar. */
  listo: boolean;
  onTodos: () => void;
  onEditar: () => void;
  onBorrar: () => void;
  onSalir: () => void;
}) {
  return (
    <div className="eleg-barra" role="toolbar" aria-label={tv.seleccionar}>
      <button className="ib" type="button" onClick={onSalir} aria-label={t.app.cancelar}>
        <X aria-hidden={true} focusable={false} />
      </button>
      <span className="eleg-n" role="status">
        {n === 0 ? tv.pista : tv.elegidos(n)}
      </span>
      <button className="btn-s" type="button" onClick={onTodos} disabled={todos.total === 0} aria-busy={!listo}>
        {todos.marcados ? tv.ninguno : tv.todos(todos.total)}
      </button>
      {n > 0 ? (
        <span className="eleg-acc">
          <button className="btn-s" type="button" onClick={onEditar} disabled={!listo}>
            <Pencil aria-hidden={true} focusable={false} />
            {td.editar}
          </button>
          <button className="btn-s eleg-borrar" type="button" onClick={onBorrar} disabled={!listo}>
            <Trash2 aria-hidden={true} focusable={false} />
            {td.borrar}
          </button>
        </span>
      ) : null}
    </div>
  );
}

export function PreguntaDeBorrado({ titulo, cifra, mensaje, accion, sueltas = null, enLote = false, onBorrar, onCerrar }: {
  titulo: ReactNode;
  cifra?: string | null;
  mensaje: string;
  accion: string;
  /** Las devoluciones que se quedarían sin su gasto: con ellas se pregunta qué hacer. */
  sueltas?: Sueltas;
  enLote?: boolean;
  onBorrar?: (d?: ConDevoluciones) => void;
  onCerrar: () => void;
}) {
  return (
    <Hoja className="eleg-pregunta" etiquetadaPor="eleg-pregunta-t" onClose={onCerrar}>
      <h2 id="eleg-pregunta-t">
        <span>{titulo}</span>
      </h2>
      <CuerpoDeBorrado
        mensaje={
          <>
            {cifra ? <span className="eleg-cifra">{cifra} </span> : null}
            {mensaje}
          </>
        }
        accion={accion}
        sueltas={sueltas}
        enLote={enLote}
        onBorrar={onBorrar}
        onCerrar={onCerrar}
      />
    </Hoja>
  );
}
