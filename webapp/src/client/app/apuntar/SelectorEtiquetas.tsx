/**
 * Las etiquetas de un registro o de un favorito (NUEVO-03 y NUEVO-34): las puestas se quitan con un toque; «Etiquetas» abre un
 * buscador con las demás y, con `onCrear`, «Crear «…»» para una que no existe. Hasta 20, el tope del servidor.
 *
 * Teclado: en el buscador, flechas para moverse, Intro pone o crea, Esc cierra el panel (no la hoja). Se queda abierto para poner varias.
 */
import { useEffect, useId, useRef, useState, type KeyboardEvent } from "react";
import { ChevronDown, Hash, Plus, Search, X } from "lucide-react";
import { texts } from "../../i18n";
import { tAjustes } from "../../i18n/areas/ajustes";
import { tNuevo } from "../../i18n/areas/nuevo-registro";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { getJson, guardarEtiqueta, motivoDeEscritura, type OpcionesRegistros } from "../api";
import { ETIQUETA_MAX, recortar } from "../letras";
import { casan } from "./menciones";
import { normalizar } from "./sugerencias";

const t = texts();

export interface EtiquetaDeSelector {
  id: string;
  nombre: string;
}
/** El tope de etiquetas de un registro (`ETIQUETAS_MAX` de `worker/escrituraMovimientos.ts`). */
export const ETIQUETAS_MAX = 20;

/** El nombre que se puede crear con lo escrito, o `null` si está vacío o ya existe. */
export function porCrear(catalogo: readonly EtiquetaDeSelector[], escrito: string): string | null {
  const nombre = recortar(escrito.trim().replace(/^#+/, "").replace(/\s+/g, " "), ETIQUETA_MAX).trim();
  return nombre && !catalogo.some((e) => normalizar(e.nombre) === normalizar(nombre)) ? nombre : null;
}

/** Las etiquetas de la persona (`null` mientras llegan) y cómo sumar una recién creada. */
export function useEtiquetas(): [EtiquetaDeSelector[] | null, (e: EtiquetaDeSelector) => void] {
  const [catalogo, setCatalogo] = useState<EtiquetaDeSelector[] | null>(null);
  useEffect(() => {
    let vigente = true;
    getJson<OpcionesRegistros>("/api/registros/filtros").then(
      (r) => vigente && setCatalogo(r.etiquetas),
      () => vigente && setCatalogo([]),
    );
    return () => {
      vigente = false;
    };
  }, []);
  return [catalogo, (e) => setCatalogo((c) => [...(c ?? []), e])];
}

/** Crea la etiqueta. Contesta la nueva o por qué no se pudo. */
export async function crearEtiqueta(nombre: string): Promise<EtiquetaDeSelector | { error: string }> {
  try {
    const { id } = await guardarEtiqueta(null, { nombre });
    return { id, nombre };
  } catch (err) {
    return { error: motivoDeEscritura(err) === "nombre_repetido" ? tAjustes.edicion.errores.nombre_repetido : tNuevo.etiquetaNoCreada };
  }
}

export function SelectorEtiquetas({ catalogo, elegidas, onCambio, onCrear }: {
  /** `null`: aún no llegaron. */
  catalogo: readonly EtiquetaDeSelector[] | null;
  elegidas: readonly string[];
  onCambio: (ids: string[]) => void;
  /** Se creó una: quien la usa la suma a su catálogo. Sin él no se puede crear. */
  onCrear?: (e: EtiquetaDeSelector) => void;
}) {
  const [abierto, setAbierto] = useState(false);
  const [q, setQ] = useState("");
  const [activa, setActiva] = useState(0);
  const [creando, setCreando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const boton = useRef<HTMLButtonElement>(null);
  const buscador = useRef<HTMLInputElement>(null);
  const id = useId();
  useEffect(() => {
    if (abierto) buscador.current?.focus();
  }, [abierto]);

  if (!catalogo) return <div className="skel" style={{ width: 140, height: 36, margin: 0 }} aria-busy="true" />;
  if (catalogo.length === 0 && !onCrear) return <p className="nr-pista">{tv.sinEtiquetas}</p>;

  const puestas = elegidas.flatMap((x) => catalogo.find((e) => e.id === x) ?? []);
  const lleno = elegidas.length >= ETIQUETAS_MAX;
  const faltan = casan(catalogo.filter((e) => !elegidas.includes(e.id)), q, (e) => e.nombre, Infinity);
  const nueva = onCrear ? porCrear(catalogo, q) : null;
  const filas = faltan.length + (nueva ? 1 : 0);

  const cerrar = (devolverFoco = true) => {
    setAbierto(false);
    setQ("");
    setError(null);
    if (devolverFoco) boton.current?.focus();
  };
  const poner = (etiqueta: string) => {
    const con = [...elegidas, etiqueta];
    onCambio(con);
    setQ("");
    setActiva(0);
    if (con.length >= ETIQUETAS_MAX) cerrar();
  };
  const crear = async () => {
    if (!nueva || creando) return;
    setCreando(true);
    setError(null);
    const r = await crearEtiqueta(nueva);
    setCreando(false);
    if ("error" in r) return setError(r.error);
    onCrear!(r);
    poner(r.id);
  };
  const elegir = (i: number) => (i < faltan.length ? poner(faltan[i]!.id) : void crear());
  const alTeclear = (e: KeyboardEvent<HTMLInputElement>) => {
    if ((e.key === "ArrowDown" || e.key === "ArrowUp") && filas > 0) {
      e.preventDefault();
      setActiva((a) => (a + (e.key === "ArrowDown" ? 1 : -1) + filas) % filas);
    } else if (e.key === "Enter") {
      e.preventDefault();
      if (!e.nativeEvent.isComposing && filas > 0) elegir(Math.min(activa, filas - 1));
    } else if (e.key === "Escape") {
      e.preventDefault();
      e.stopPropagation();
      cerrar();
    }
  };
  const opcion = (i: number) => ({
    id: `${id}-op-${i}`,
    role: "option",
    "aria-selected": false,
    className: `nr-cats-op${i === Math.min(activa, filas - 1) ? " activa" : ""}`,
    onMouseDown: (e: { preventDefault: () => void }) => e.preventDefault(),
    onMouseMove: () => setActiva(i),
    onClick: () => elegir(i),
  });

  return (
    <div className="nr-sug" role="group" aria-label={t.app.etiquetas}>
      {puestas.map((e) => (
        <button key={e.id} type="button" className="nr-chip" aria-pressed={true} onClick={() => onCambio(elegidas.filter((x) => x !== e.id))}>
          #{e.nombre}
          <X size={14} aria-hidden={true} focusable={false} />
        </button>
      ))}
      {lleno ? null : (
        <button
          ref={boton}
          type="button"
          className="cap-sel cap-cat"
          aria-haspopup="listbox"
          aria-expanded={abierto}
          aria-controls={abierto ? `${id}-panel` : undefined}
          onClick={() => (abierto ? cerrar() : setAbierto(true))}
        >
          <Hash aria-hidden={true} focusable={false} />
          <span className="cap-txt">{t.app.etiquetas}</span>
          <ChevronDown aria-hidden={true} focusable={false} />
        </button>
      )}
      {abierto ? (
        <div className="nr-cats" id={`${id}-panel`}>
          <label className="nr-cats-buscar">
            <Search aria-hidden={true} focusable={false} />
            <input
              ref={buscador}
              role="combobox"
              aria-expanded={true}
              aria-controls={`${id}-lista`}
              aria-autocomplete="list"
              aria-activedescendant={filas > 0 ? `${id}-op-${Math.min(activa, filas - 1)}` : undefined}
              aria-label={tv.disponibles}
              placeholder={onCrear ? tNuevo.nuevaEtiqueta : t.app.etiquetas}
              autoComplete="off"
              enterKeyHint="done"
              value={q}
              onChange={(e) => {
                setQ(e.target.value);
                setActiva(0);
                setError(null);
              }}
              onKeyDown={alTeclear}
              onBlur={(e) => {
                const panel = e.currentTarget.closest(".nr-cats");
                if (e.relatedTarget instanceof Node && panel && !panel.contains(e.relatedTarget)) cerrar(false);
              }}
            />
          </label>
          <div className="nr-cats-lista" role="listbox" id={`${id}-lista`} aria-label={tv.disponibles} aria-busy={creando}>
            {faltan.map((e, i) => (
              <div key={e.id} {...opcion(i)}>
                <span className="nr-cats-nombre">#{e.nombre}</span>
              </div>
            ))}
            {nueva ? (
              <div {...opcion(faltan.length)}>
                <Plus size={18} aria-hidden={true} focusable={false} />
                <span className="nr-cats-nombre">{tNuevo.crearEtiqueta(nueva)}</span>
              </div>
            ) : filas === 0 && !q.trim() ? (
              <p className="nr-cats-vacio">{tv.sinEtiquetas}</p>
            ) : null}
          </div>
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
        </div>
      ) : null}
    </div>
  );
}
