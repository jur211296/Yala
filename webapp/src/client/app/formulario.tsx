/**
 * Las piezas de los formularios de cuentas, categorías, subcategorías y etiquetas (escritura directa, parte 4): el grupo
 * de campos en una tarjeta (`fm-campos`, el mismo aire que el formulario de la Bandeja), el selector de color en
 * muestras y el de ícono en una rejilla. Referencias de Mobbin: el selector compacto de ícono y color de Mercury y el
 * formulario con bloque condicional de Bonsai.
 *
 * Los íconos son SF Symbols (lo que guarda la app) que `simbolos.ts` sabe pintar; los colores, los de la paleta de la app.
 */
import { useId, type ReactNode } from "react";
import { Check } from "lucide-react";
import { tApuntar } from "../i18n/areas/apuntar";
import { motivoDeEscritura } from "./api";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "./simbolos";
import "./formulario.css";

const I = { "aria-hidden": true, focusable: false } as const;

/** La paleta de la app (colores del sistema de iOS y el índigo de Yala). */
export const COLORES = ["#6366F1", "#007AFF", "#30B0C7", "#34C759", "#22C55E", "#FFCC00", "#FF9500", "#F59E0B", "#FF3B30", "#FF2D55", "#AF52DE", "#8E8E93"] as const;

export const ICONOS_CUENTA = [
  "building.columns.fill", "creditcard.fill", "banknote.fill", "wallet.bifold.fill", "dollarsign.circle.fill", "chart.line.uptrend.xyaxis",
  "briefcase.fill", "house.fill", "giftcard.fill", "iphone", "globe.americas.fill", "star.fill",
] as const;

export const ICONOS_CATEGORIA = [
  "tag.fill", "cart.fill", "fork.knife", "cup.and.saucer.fill", "car.fill", "bus.fill", "fuelpump.fill", "airplane", "house.fill", "bolt.fill",
  "drop.fill", "wifi", "phone.fill", "tv.fill", "film.fill", "gamecontroller.fill", "music.note", "heart.fill", "cross.case.fill", "pill.fill",
  "dumbbell.fill", "tshirt.fill", "scissors", "book.fill", "graduationcap.fill", "pawprint.fill", "gift.fill", "party.popper.fill", "suitcase.fill",
  "wrench.fill", "briefcase.fill", "banknote.fill", "chart.line.uptrend.xyaxis", "person.2.fill", "sparkles", "bookmark.fill",
] as const;

/**
 * Por qué no se guardó: un dato que no vale con el texto del formulario (`propios`, por campo) y lo demás (la cuenta
 * volviendo a iCloud, la escritura aún apagada, la sesión sin permiso…) con los textos de Apuntar.
 */
export function textoDeFallo(err: unknown, propios: Readonly<Record<string, string>>): string {
  const m = motivoDeEscritura(err);
  const campo = m.startsWith("campo:") ? m.slice(6) : null;
  if (campo && propios[campo]) return propios[campo]!;
  const otros = tApuntar.noGuardado as Readonly<Record<string, string>>;
  return otros[campo ?? m] ?? otros.otro!;
}

/** Un grupo de campos en su tarjeta, con un título opcional encima. */
export function Campos({ titulo, children }: { titulo?: string; children: ReactNode }) {
  return (
    <section className="fm-grupo">
      {titulo ? <h3 className="fm-h">{titulo}</h3> : null}
      <div className="fm-campos">{children}</div>
    </section>
  );
}

/** Una fila: la etiqueta a la izquierda y el control a la derecha. */
export function Campo({ etiqueta, htmlFor, children, columna }: { etiqueta: string; htmlFor?: string; children: ReactNode; columna?: boolean }) {
  return (
    <div className={`fm-campo${columna ? " fm-col" : ""}`}>
      {htmlFor ? <label htmlFor={htmlFor}>{etiqueta}</label> : <span>{etiqueta}</span>}
      {children}
    </div>
  );
}

/** Un interruptor con su texto y, debajo, una nota. */
export function Interruptor({ etiqueta, nota, valor, onChange, disabled }: { etiqueta: string; nota?: string; valor: boolean; onChange: (v: boolean) => void; disabled?: boolean }) {
  const id = useId();
  return (
    <div className="fm-campo fm-sw">
      <label htmlFor={id}>
        {etiqueta}
        {nota ? <small>{nota}</small> : null}
      </label>
      <input id={id} type="checkbox" role="switch" checked={valor} disabled={disabled} onChange={(e) => onChange(e.target.checked)} />
    </div>
  );
}

/** Las muestras de color, como un grupo de botones: el elegido lleva la marca. */
export function SelectorColor({ etiqueta, valor, onChange }: { etiqueta: string; valor: string; onChange: (c: string) => void }) {
  const actual = valor.toUpperCase();
  return (
    <div className="fm-campo fm-col">
      <span>{etiqueta}</span>
      <div className="fm-colores" role="radiogroup" aria-label={etiqueta}>
        {COLORES.map((c) => (
          <button key={c} type="button" role="radio" aria-checked={actual === c} aria-label={c} style={{ background: c }} onClick={() => onChange(c)}>
            {actual === c ? <Check {...I} /> : null}
          </button>
        ))}
      </div>
    </div>
  );
}

/** La rejilla de íconos sobre el color elegido. Un ícono que ya tenía y no está en la lista sale primero. */
export function SelectorIcono({ etiqueta, valor, opciones, color, onChange }: { etiqueta: string; valor: string; opciones: readonly string[]; color: string; onChange: (i: string) => void }) {
  const lista = opciones.includes(valor) || !valor ? opciones : [valor, ...opciones];
  const fondo = colorSeguro(color, COLOR_POR_DEFECTO);
  return (
    <div className="fm-campo fm-col">
      <span>{etiqueta}</span>
      <div className="fm-iconos" role="radiogroup" aria-label={etiqueta}>
        {lista.map((s) => {
          const Icono = iconoLucide(s);
          const elegido = s === valor;
          return (
            <button key={s} type="button" role="radio" aria-checked={elegido} aria-label={s} style={elegido ? { background: fondo, color: "#fff" } : undefined} onClick={() => onChange(s)}>
              <Icono {...I} />
            </button>
          );
        })}
      </div>
    </div>
  );
}

/** El círculo de vista previa: el ícono sobre su color. */
export function Vista({ icono, color, tam = 44 }: { icono: string; color: string; tam?: number }) {
  const Icono = iconoLucide(icono);
  return (
    <span className="fm-vista" style={{ background: colorSeguro(color, COLOR_POR_DEFECTO), width: tam, height: tam }} aria-hidden="true">
      <Icono {...I} />
    </span>
  );
}
