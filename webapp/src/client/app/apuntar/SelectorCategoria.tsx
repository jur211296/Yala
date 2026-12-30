/**
 * El selector de categoría de «Nuevo registro»: la cápsula «Categoría» abre, dentro de la hoja, un buscador con la lista
 * de subcategorías agrupadas por categoría, con su ícono y su color, como el selector de la app. Sustituye a la lista del
 * navegador, que no enseñaba ni íconos ni colores y no se podía buscar.
 *
 * Teclado: la cápsula lo abre (Intro o espacio); en el buscador, flechas para moverse, Intro elige y Esc cierra el panel
 * (no la hoja). Con `ninguna`, la primera opción la deja sin categoría. Sin buscar, arriba salen hasta ocho «Recientes», y
 * al buscar valen también las palabras de cada día («taxi» → Transporte por app; `palabras.ts`), como en la app.
 *
 * Es un `combobox` con `listbox` (patrón de ARIA): el foco se queda en el buscador y la opción activa va en
 * `aria-activedescendant`, así que un lector de pantalla la anuncia sin perder lo escrito.
 */
import { useEffect, useId, useMemo, useRef, useState, type KeyboardEvent } from "react";
import { ChevronDown, Search, Tag } from "lucide-react";
import { texts } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import type { Categoria } from "../api";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "../simbolos";
import { tNuevo } from "../../i18n/areas/nuevo-registro";
import { casaPorPalabra } from "./palabras";
import { normalizar } from "./sugerencias";

const t = texts();

interface Opcion {
  id: string;
  nombre: string;
  grupo: string;
  icono: string | null;
  color: string | null;
  /** Sale en «Recientes», además de en su sitio. */
  reciente?: boolean;
}

/** Las subcategorías visibles, con el ícono y el color con que las pinta la app (los de su categoría si no tienen). */
export function opcionesDe(grupos: readonly Categoria[]): Opcion[] {
  return grupos.flatMap((c) =>
    c.subcategorias.filter((s) => !s.oculta).map((s) => ({ id: s.id, nombre: s.nombre, grupo: c.nombre, icono: s.icono ?? c.icono, color: c.color })),
  );
}

/** Lo que casa con lo buscado: el nombre de la subcategoría, el de su categoría o una de sus palabras, sin mayúsculas ni tildes. */
export function filtrar(opciones: readonly Opcion[], q: string): Opcion[] {
  const n = normalizar(q);
  if (!n) return [...opciones];
  return opciones.filter((o) => normalizar(o.nombre).includes(n) || normalizar(o.grupo).includes(n) || casaPorPalabra(o.nombre, q));
}

export function SelectorCategoria({
  grupos,
  valor,
  onCambio,
  deshabilitado,
  ninguna,
  falta = false,
  siempreAbierto = false,
  vacio,
  recientes = [],
  onAbrir,
}: {
  grupos: readonly Categoria[];
  valor: string;
  onCambio: (id: string) => void;
  deshabilitado: boolean;
  /** El texto de la opción «Sin categoría». Sin él no sale: la categoría es obligatoria. */
  ninguna?: string;
  /** Se intentó guardar sin elegirla. */
  falta?: boolean;
  /** Sin la cápsula: solo el buscador y la lista («Cambiar categoría»). Esc cierra la hoja. */
  siempreAbierto?: boolean;
  /** Lo que dice la cápsula sin elegir nada. */
  vacio?: string;
  /** Las que más se usan últimamente, de la más reciente a la más antigua. */
  recientes?: readonly string[];
  /** Se abrió la lista: el momento de pedir las recientes. */
  onAbrir?: () => void;
}) {
  const [abierto, setAbierto] = useState(siempreAbierto);
  const [q, setQ] = useState("");
  const [activa, setActiva] = useState(() => (siempreAbierto ? Math.max(0, opcionesDe(grupos).findIndex((o) => o.id === valor)) : 0));
  const boton = useRef<HTMLButtonElement>(null);
  const buscador = useRef<HTMLInputElement>(null);
  const lista = useRef<HTMLDivElement>(null);
  const id = useId();

  const opciones = useMemo(() => opcionesDe(grupos), [grupos]);
  const elegida = opciones.find((o) => o.id === valor);
  const vistas = useMemo(() => filtrar(opciones, q), [opciones, q]);
  // La primera fila es «sin categoría»; solo sale sin buscar.
  const deSiempre = q.trim() ? [] : recientes.flatMap((r) => opciones.find((o) => o.id === r) ?? []).map((o) => ({ ...o, grupo: tNuevo.recientes, reciente: true }));
  const filas: (Opcion | null)[] = [...(q.trim() || ninguna === undefined ? [] : [null]), ...deSiempre, ...vistas];

  useEffect(() => {
    if (abierto) buscador.current?.focus();
  }, [abierto]);
  useEffect(() => {
    lista.current?.querySelector<HTMLElement>(`[data-i="${activa}"]`)?.scrollIntoView({ block: "nearest" });
  }, [activa, abierto]);

  const cerrar = (devolverFoco = true) => {
    if (siempreAbierto) return;
    setAbierto(false);
    setQ("");
    if (devolverFoco) boton.current?.focus();
  };
  const elegir = (o: Opcion | null) => {
    onCambio(o?.id ?? "");
    cerrar();
  };
  const abrir = () => {
    const i = filas.findIndex((f) => (f?.id ?? "") === valor);
    setActiva(Math.max(0, i));
    setAbierto(true);
    onAbrir?.();
  };

  const alTeclear = (e: KeyboardEvent<HTMLInputElement>) => {
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      if (filas.length === 0) return;
      setActiva((a) => (a + (e.key === "ArrowDown" ? 1 : -1) + filas.length) % filas.length);
    } else if (e.key === "Home" || e.key === "End") {
      e.preventDefault();
      setActiva(e.key === "Home" ? 0 : Math.max(0, filas.length - 1));
    } else if (e.key === "Enter") {
      // Intro elige; no envía el formulario.
      e.preventDefault();
      if (filas.length > 0) elegir(filas[Math.min(activa, filas.length - 1)] ?? null);
    } else if (e.key === "Escape" && !siempreAbierto) {
      // Esc cierra el panel y no la hoja: la hoja escucha en `document`, y aquí no llega.
      e.preventDefault();
      e.stopPropagation();
      cerrar();
    }
  };

  const Icono = iconoLucide(elegida?.icono ?? null);
  const listaId = `${id}-lista`;
  const opcionId = (i: number) => `${id}-op-${i}`;

  return (
    <>
      {siempreAbierto ? null : (
      <button
        ref={boton}
        type="button"
        className={`cap-sel cap-cat${elegida ? " on" : ""}${falta ? " falta" : ""}`}
        aria-haspopup="listbox"
        aria-expanded={abierto}
        aria-controls={abierto ? `${id}-panel` : undefined}
        aria-label={elegida ? `${t.app.categoria}: ${elegida.nombre}` : t.app.categoria}
        disabled={deshabilitado}
        onClick={() => (abierto ? cerrar() : abrir())}
      >
        {elegida ? (
          <span className="nr-chip-ic" style={{ background: colorSeguro(elegida.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
            <Icono size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
          </span>
        ) : (
          <Tag aria-hidden={true} focusable={false} />
        )}
        <span className="cap-txt">{elegida?.nombre ?? vacio ?? t.app.categoria}</span>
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
              aria-controls={listaId}
              aria-autocomplete="list"
              aria-activedescendant={filas.length > 0 ? opcionId(Math.min(activa, filas.length - 1)) : undefined}
              aria-label={tApuntar.buscarCategoria}
              placeholder={tApuntar.buscarCategoria}
              autoComplete="off"
              enterKeyHint="done"
              value={q}
              onChange={(e) => {
                setQ(e.target.value);
                setActiva(0);
              }}
              onKeyDown={alTeclear}
              onBlur={(e) => {
                // Tabular fuera del panel lo cierra; tocar una opción no (el foco no sale del panel).
                const panel = e.currentTarget.closest(".nr-cats");
                if (e.relatedTarget instanceof Node && panel && !panel.contains(e.relatedTarget)) cerrar(false);
              }}
            />
          </label>
          <div className="nr-cats-lista" role="listbox" id={listaId} ref={lista} aria-label={t.app.categoria}>
            {filas.length === 0 ? (
              <p className="nr-cats-vacio" role="status">
                {tApuntar.sinCategoria(q.trim())}
              </p>
            ) : (
              filas.map((o, i) => {
                const Ic = iconoLucide(o?.icono ?? null);
                const sel = (o?.id ?? "") === valor;
                // El nombre de la categoría solo cuando cambia, como el encabezado de una sección.
                const grupo = o && (i === 0 || filas[i - 1]?.grupo !== o.grupo) ? o.grupo : null;
                return (
                  <div key={o ? `${o.reciente ? "r-" : ""}${o.id}` : "-"} className="nr-cats-fila">
                    {grupo ? (
                      <p className="nr-cats-grupo" aria-hidden="true">
                        {grupo}
                      </p>
                    ) : null}
                    <div
                      id={opcionId(i)}
                      data-i={i}
                      role="option"
                      aria-selected={sel}
                      className={`nr-cats-op${i === Math.min(activa, filas.length - 1) ? " activa" : ""}`}
                      // El ratón no le quita el foco al buscador.
                      onMouseDown={(e) => e.preventDefault()}
                      onMouseMove={() => setActiva(i)}
                      onClick={() => elegir(o)}
                    >
                      {o ? (
                        <span className="nr-chip-ic" style={{ background: colorSeguro(o.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
                          <Ic size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
                        </span>
                      ) : (
                        <span className="nr-chip-ic nr-cats-ninguna" aria-hidden="true">
                          <Tag size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
                        </span>
                      )}
                      <span className="nr-cats-nombre">{o ? o.nombre : ninguna}</span>
                      {o ? <span className="solo-lectores">, {o.grupo}</span> : null}
                    </div>
                  </div>
                );
              })
            )}
          </div>
        </div>
      ) : null}
    </>
  );
}
