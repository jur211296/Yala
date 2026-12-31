/**
 * El «+» del celular (PANEL-41, YAL-882): un toque abre Manual, Voz, Imagen y Yala IA, en el orden de la app (`FABStackView.swift`).
 * En la computadora «Registrar» y la N siguen abriendo directo «Nuevo registro».
 */
import { useRef, useState, type ReactNode } from "react";
import { Camera, Mic, SquarePen } from "lucide-react";
import { texts } from "../i18n";
import { tMas } from "../i18n/areas/mas";
import type { ModoCaptura } from "./apuntar/CapturaIA";
import { Icons } from "./icons";
import { Gota, useGotaVisible } from "./mascota/Gota";
import { MenuFlotante } from "./menu/MenuFlotante";
import "./mas.css";

const I = { "aria-hidden": true, focusable: false } as const;
export type QueRegistrar = "manual" | Extract<ModoCaptura, "voz" | "foto"> | "ia";

const pastilla = (color: string, icono: ReactNode) => (
  <span className="tic" style={{ background: color }} aria-hidden="true">
    {icono}
  </span>
);

/** Las cuatro, con los colores de la app. Yala IA es la Gota si la persona la tiene a la vista. */
export function opcionesDelMas(conGota: boolean): { id: QueRegistrar; texto: string; icono: ReactNode }[] {
  return [
    { id: "manual", texto: tMas.manual, icono: pastilla("#5053d9", <SquarePen {...I} />) },
    { id: "voz", texto: tMas.voz, icono: pastilla("#db006e", <Mic {...I} />) },
    { id: "foto", texto: tMas.imagen, icono: pastilla("#007f86", <Camera {...I} />) },
    { id: "ia", texto: texts().app.ia, icono: conGota ? <Gota lado={32} mov="quieta" /> : pastilla("#7a5600", Icons.ia) },
  ];
}

export function BotonMas({ onElegir }: { onElegir: (que: QueRegistrar) => void }) {
  const boton = useRef<HTMLButtonElement>(null);
  const [abierto, setAbierto] = useState(false);
  const conGota = useGotaVisible();
  return (
    <>
      <button ref={boton} className="fab" type="button" aria-label={tMas.nuevo} aria-haspopup="menu" aria-expanded={abierto} onClick={() => setAbierto((a) => !a)}>
        {Icons.plus}
      </button>
      {abierto && boton.current ? (
        <MenuFlotante etiqueta={tMas.nuevo} className="mas-menu" opciones={opcionesDelMas(conGota)} desde={boton.current} onElegir={onElegir} onCerrar={() => setAbierto(false)} />
      ) : null}
    </>
  );
}
