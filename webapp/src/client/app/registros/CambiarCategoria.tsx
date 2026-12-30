/**
 * «Cambiar categoría» de un registro, con un toque (`RecordSubcategoryChangeSheet` de la app): se guarda al elegir y el aviso trae
 * «Deshacer». Va por la edición de varios, que ya sabe devolver lo que cambia.
 */
import { useState } from "react";
import { X } from "lucide-react";
import { texts } from "../../i18n";
import { tAcciones as ta } from "../../i18n/areas/registros-acciones";
import { SelectorCategoria } from "../apuntar/SelectorCategoria";
import { editarVarios, type Movimiento, type OpcionesRegistros, type ParaDeshacer } from "../api";
import { Hoja } from "../Hoja";
import { tituloDe } from "../registro";
import { textoDeFalloEnLote } from "./seleccion";
import "../apuntar/apuntar.css";

const t = texts();

export function CambiarCategoria({ m, opciones, fallo, onReintentar, onClose, onHecho }: {
  m: Movimiento;
  /** `null`: las categorías aún no llegaron. */
  opciones: OpcionesRegistros | null;
  fallo: boolean;
  onReintentar: () => void;
  onClose: () => void;
  onHecho: (r: { cambiados: number; deshacer: ParaDeshacer; categoria: string | null }) => void;
}) {
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const grupos = (opciones?.categorias ?? []).filter((c) => !c.oculta && c.es_ingreso === (m.tipo === "ingreso") && c.subcategorias.some((s) => !s.oculta));
  const elegir = async (id: string) => {
    if (guardando || !id) return;
    if (id === m.subcategoria_id) return onClose();
    setGuardando(true);
    setError(null);
    try {
      const r = await editarVarios([m.id], { subcategoria: id });
      onHecho({ ...r, categoria: grupos.flatMap((c) => c.subcategorias).find((s) => s.id === id)?.nombre ?? null });
    } catch (err) {
      setError(textoDeFalloEnLote(err));
      setGuardando(false);
    }
  };
  return (
    <Hoja className="nr cat-rapida" etiquetadaPor="cat-rapida-t" onClose={onClose}>
      <div className="nr-h">
        <h2 id="cat-rapida-t">{ta.cambiarCategoria}</h2>
        <button className="ib" type="button" onClick={onClose} aria-label={t.app.cancelar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <p className="nr-pista">{tituloDe(m)}</p>
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      {opciones ? (
        <div aria-busy={guardando}>
          <SelectorCategoria grupos={grupos} valor={m.subcategoria_id ?? ""} onCambio={(id) => void elegir(id)} deshabilitado={guardando} siempreAbierto />
        </div>
      ) : fallo ? (
        <p className="err" role="alert">
          {t.app.noCargo}{" "}
          <button className="btn-s" type="button" onClick={onReintentar}>
            {t.app.reintentar}
          </button>
        </p>
      ) : (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "70%" }} />
        </div>
      )}
    </Hoja>
  );
}
