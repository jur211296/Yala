/**
 * Lo que se puede hacer con una cuenta sin entrar en ella (PANEL-26), como al mantener pulsada la suya en el Panel de la app:
 * «Filtrar por esta cuenta» y «Editar». En la barra lateral y en la tira del Panel, con «⋯» o con el clic derecho.
 */
import { useRef, useState, type ReactNode } from "react";
import { Ellipsis, Funnel, Pencil } from "lucide-react";
import { tCuentas } from "../i18n/areas/cuentas";
import { tAcciones } from "../i18n/areas/registros-acciones";
import { tTarjetas } from "../i18n/areas/tarjetas";
import type { GrupoDeCuentas } from "../../worker/lecturas/cuentas";
import type { Periodo } from "../../worker/lecturas/periodos";
import { HojaFormCuenta } from "./CuentaDetalle";
import { compartir, guardarEstadoPanel } from "./filtrosCompartidos";
import { named } from "./format";
import { MenuFlotante } from "./menu/MenuFlotante";
import { nav } from "./navegacion";

const I = { size: 18, "aria-hidden": true, focusable: false } as const;

/** Qué ofrece cada una (`PanelAccountChipsRow.contextMenu`): la de tus grupos no se edita, y la que junta varias tampoco se filtra. */
export function accionesDeCuenta(c: Pick<GrupoDeCuentas, "sistema" | "lineas" | "archivada">): ("filtrar" | "editar")[] {
  return [...(c.archivada || (c.sistema && c.lineas.length > 0) ? [] : (["filtrar"] as const)), ...(c.sistema ? [] : (["editar"] as const))];
}

/** El Panel con solo esa cuenta. El filtro vale también al entrar en las demás pantallas, como el que se elige en la hoja. */
export function filtrarPorCuenta(id: string, periodo: Periodo): void {
  const filtros = { cuenta: id };
  compartir("panel", periodo, filtros);
  nav().ir("/", { texto: guardarEstadoPanel({ periodo, filtros }) });
  window.scrollTo(0, 0);
}

/** `children`: el enlace a la cuenta. `alCambiar`: se guardó o se eliminó, y los saldos se vuelven a pedir. */
export function ConMenuDeCuenta({ c, periodo, alCambiar, children }: { c: Pick<GrupoDeCuentas, "id" | "nombre" | "divisa" | "sistema" | "lineas" | "archivada">; periodo: Periodo; alCambiar: () => void; children: ReactNode }) {
  const boton = useRef<HTMLButtonElement>(null);
  const [menu, setMenu] = useState<{ en?: { x: number; y: number } } | null>(null);
  const [editando, setEditando] = useState(false);
  const acciones = accionesDeCuenta(c);
  if (acciones.length === 0) return <>{children}</>;
  const etiqueta = tAcciones.opciones(named(c.nombre));
  const listo = () => {
    setEditando(false);
    alCambiar();
  };
  return (
    <div
      className="cta-con"
      onContextMenu={(e) => {
        // Dentro de la hoja de editar, el del navegador: pegar un nombre o un número.
        if (!e.currentTarget.contains(e.target as Node) || editando) return;
        e.preventDefault();
        setMenu({ en: { x: e.clientX, y: e.clientY } });
      }}
    >
      {children}
      <button ref={boton} type="button" className="cta-mas" aria-haspopup="menu" aria-expanded={menu !== null} aria-label={etiqueta} title={etiqueta} onClick={() => setMenu(menu ? null : {})}>
        <Ellipsis {...I} />
      </button>
      {menu && boton.current ? (
        <MenuFlotante
          etiqueta={etiqueta}
          desde={boton.current}
          en={menu.en}
          opciones={acciones.map((a) => (a === "filtrar" ? { id: a, texto: tTarjetas.detalle.filtrar, icono: <Funnel {...I} /> } : { id: a, texto: tCuentas.form.editar, icono: <Pencil {...I} /> }))}
          onCerrar={() => setMenu(null)}
          onElegir={(a) => (a === "filtrar" ? filtrarPorCuenta(c.id, periodo) : setEditando(true))}
        />
      ) : null}
      {editando ? <HojaFormCuenta id={c.id} divisa={c.divisa} onCerrar={() => setEditando(false)} onGuardado={listo} onEliminada={listo} /> : null}
    </div>
  );
}
