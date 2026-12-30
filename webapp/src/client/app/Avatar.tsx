/** El círculo de una persona con sus iniciales, del mismo color en Grupos y en Personas. */
import { locale } from "../i18n";

/** Los rellenos de las iniciales en la app, con blanco encima (`DividirBoletaPalette.avatars`). */
export const TONOS = ["#4338ca", "#b0005a", "#0b6f75", "#8a5200", "#1d6b42", "#6d28d9", "#9f1239", "#155e75"];

export function Avatar({ nombre, tono, chico }: { nombre: string; tono: number; /** Uno de 24 px con una sola letra. */ chico?: boolean }) {
  const iniciales = nombre.split(/\s+/).filter(Boolean).slice(0, chico ? 1 : 2).map((w) => [...w][0]!).join("").toLocaleUpperCase(locale());
  return (
    <span className={`gru-av${chico ? " chico" : ""}`} style={{ background: TONOS[tono % TONOS.length] }} aria-hidden="true">
      {iniciales || "?"}
    </span>
  );
}
