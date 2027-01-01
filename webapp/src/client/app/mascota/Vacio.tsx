/**
 * Una pantalla o tarjeta vacía: la Gota, qué verás ahí y el primer paso. Con `de` toma el estado y los textos aprobados
 * en la maqueta (`i18n/areas/mascota.ts`); `titulo` y `texto` los cambian. Con la Gota oculta quedan el texto y el botón.
 */
import type { ReactNode } from "react";
import { tMascota, type VacioDe } from "../../i18n/areas/mascota";
import { Gota } from "./Gota";
import type { Estado, Sitio } from "./mascota";

const ESTADO_DE: Record<VacioDe, Estado> = {
  registros: "primerRegistro",
  presupuestos: "ayuda",
  pagos: "ayuda",
  cuotas: "ayuda",
  metas: "bienvenida",
  grupos: "invita",
  cuentasClaras: "cuentasClaras",
  reportes: "ayuda",
  estadisticas: "ayuda",
};

type Propio = { de?: undefined; /** Los de grupos y personas van con su interruptor. */ sitio?: Sitio; estado?: Estado; titulo: string; texto: ReactNode };
type DeLaMaqueta = { de: VacioDe; sitio?: undefined; estado?: Estado; titulo?: string; texto?: ReactNode };

export function Vacio({ de, sitio = de === "grupos" || de === "cuentasClaras" ? "grupos" : "vacios", estado, titulo, texto, accion }: (Propio | DeLaMaqueta) & { /** El botón del primer paso. */ accion?: ReactNode }) {
  const t = de ? tMascota.vacios[de] : null;
  return (
    <div className="gota-vacio">
      <Gota estado={estado ?? (de ? ESTADO_DE[de] : "ayuda")} lado={112} mov="gesto" amplia sitio={sitio} />
      <h2>{titulo ?? t?.titulo}</h2>
      <p>{texto ?? t?.texto}</p>
      {accion ? <div className="gota-accion">{accion}</div> : null}
    </div>
  );
}
