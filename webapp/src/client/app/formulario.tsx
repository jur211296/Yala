/**
 * Las piezas de los formularios de cuentas, categorías, subcategorías y etiquetas (escritura directa, parte 4): el grupo
 * de campos en una tarjeta (`fm-campos`, el mismo aire que el formulario de la Bandeja), el selector de color en
 * muestras y el de ícono en una rejilla. Referencias de Mobbin: el selector compacto de ícono y color de Mercury y el
 * formulario con bloque condicional de Bonsai.
 *
 * Los íconos son SF Symbols (lo que guarda la app) que `simbolos.ts` sabe pintar; los colores, los de la paleta de la app.
 */
import { useEffect, useId, useRef, useState, type KeyboardEvent, type ReactNode } from "react";
import { Check, Pipette, Trash2 } from "lucide-react";
import { tApuntar } from "../i18n/areas/apuntar";
import { tTarjetas } from "../i18n/areas/tarjetas";
import { getJson, motivoDeEscritura, type OpcionesRegistros } from "./api";
import { limiteAlGuardar, textoDeLimite } from "./PlanGratis/LimiteDelPlan";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide, vaRelleno } from "./simbolos";
import "./formulario.css";

const I = { "aria-hidden": true, focusable: false } as const;

/** Los de categorías, metas y alertas (`IconColorPickerSheet.presetColors` de la app). */
export const COLORES = ["#22C55E", "#16A34A", "#F59E0B", "#EAB308", "#0EA5E9", "#3B82F6", "#6366F1", "#8B5CF6", "#A855F7", "#D946EF", "#FF0080", "#EC4899", "#EF4444", "#F97316", "#475569"] as const;

/** Los de una etiqueta (`Tag.defaultColors`): propios, para que no se confunda con una categoría. */
export const COLORES_ETIQUETA = ["#FF9F0A", "#30D158", "#0A84FF", "#FF375F", "#5E5CE6", "#FFD60A", "#64D2FF", "#BF5AF2", "#32ADE6", "#FF6482", "#AC8E68", "#FF453A", "#66D4CF", "#DA8FFF", "#7EC8E3"] as const;

/** El color que se propone a una etiqueta nueva: el primero que ninguna usa; con todos en uso, el primero (`Tag.nextAvailableColor`). */
export function siguienteColorDeEtiqueta(enUso: readonly (string | null)[]): string {
  const usados = new Set(enUso.map((c) => c?.toUpperCase()));
  return COLORES_ETIQUETA.find((c) => !usados.has(c)) ?? COLORES_ETIQUETA[0];
}

/** Los de una cuenta (`AccountFormViewModel.colorOptions`). */
export const COLORES_CUENTA = ["#FF0080", "#D62246", "#FF7F11", "#4CB963", "#6366F1", "#1B065E", "#0F172A"] as const;

export const ICONOS_CUENTA = [
  "building.columns.fill", "creditcard.fill", "banknote.fill", "wallet.bifold.fill", "dollarsign.circle.fill", "chart.line.uptrend.xyaxis",
  "briefcase.fill", "house.fill", "giftcard.fill", "iphone", "globe.americas.fill", "star.fill",
] as const;

/**
 * Por qué no se guardó: un dato que no vale con el texto del formulario (`propios`, por campo) y lo demás (la cuenta
 * volviendo a iCloud, la escritura aún apagada, la sesión sin permiso…) con los textos de Apuntar. El límite del plan gratis
 * se dice con los suyos.
 */
export function textoDeFallo(err: unknown, propios: Readonly<Record<string, string>>): string {
  const limite = limiteAlGuardar(err);
  if (limite) return textoDeLimite(limite);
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

/**
 * Las muestras de color, como un grupo de botones: el elegido lleva la marca. Al final, «Otro color», como en la app; si el guardado no
 * está entre las muestras, es él. `deSerie`: además, no elegir ninguno (el de la plantilla de una tarjeta).
 */
export function SelectorColor({ etiqueta, valor, onChange, colores = COLORES, deSerie }: { etiqueta: string; valor: string; onChange: (c: string) => void; colores?: readonly string[]; deSerie?: { texto: string; onElegir: () => void } }) {
  const actual = valor.toUpperCase();
  const propio = actual !== "" && !colores.includes(actual);
  return (
    <div className="fm-campo fm-col">
      <span>{etiqueta}</span>
      <div className="fm-colores" role="radiogroup" aria-label={etiqueta}>
        {deSerie ? (
          <button type="button" role="radio" aria-checked={actual === ""} className="de-serie" onClick={deSerie.onElegir}>
            {deSerie.texto}
          </button>
        ) : null}
        {colores.map((c) => (
          <button key={c} type="button" role="radio" aria-checked={actual === c} aria-label={c} style={{ background: c }} onClick={() => onChange(c)}>
            {actual === c ? <Check {...I} /> : null}
          </button>
        ))}
        <label className={`otro${propio ? " on" : ""}`} style={propio ? { background: actual } : undefined} title={tTarjetas.diseno.otroColor}>
          {propio ? <Check {...I} /> : <Pipette {...I} />}
          <input type="color" value={colorSeguro(actual, COLOR_POR_DEFECTO)} aria-label={propio ? `${tTarjetas.diseno.otroColor}: ${actual}` : tTarjetas.diseno.otroColor} onChange={(e) => onChange(e.target.value.toUpperCase())} />
        </label>
      </div>
    </div>
  );
}

/**
 * La rejilla de íconos sobre el color elegido; con `grupos`, cada uno con su título, en una caja que se desplaza. Un ícono que ya tenía y
 * no está en la lista sale primero. Con el teclado es un solo alto: se llega al elegido y las flechas cambian de ícono.
 */
export function SelectorIcono({ etiqueta, valor, opciones, grupos, color, onChange }: { etiqueta: string; valor: string; color: string; onChange: (i: string) => void } & ({ opciones: readonly string[]; grupos?: undefined } | { opciones?: undefined; grupos: readonly { titulo: string; iconos: readonly string[] }[] })) {
  const bloques = grupos ?? [{ titulo: null, iconos: opciones }];
  const todos = bloques.flatMap((b) => b.iconos);
  const lista = todos.includes(valor) || !valor ? bloques : [{ titulo: null, iconos: [valor] }, ...bloques];
  const alcanzable = valor || todos[0];
  const fondo = colorSeguro(color, COLOR_POR_DEFECTO);
  const uid = useId();
  const caja = useRef<HTMLDivElement | null>(null);
  // Al abrir, el elegido a la vista: puede estar varios grupos más abajo.
  useEffect(() => {
    const c = caja.current;
    const b = c?.querySelector<HTMLElement>('[aria-checked="true"]');
    if (c && b && c.scrollHeight > c.clientHeight) c.scrollTop = b.offsetTop - c.clientHeight / 2;
  }, []);
  const flechas = (e: KeyboardEvent<HTMLDivElement>) => {
    const paso = e.key === "ArrowRight" || e.key === "ArrowDown" ? 1 : e.key === "ArrowLeft" || e.key === "ArrowUp" ? -1 : 0;
    if (!paso) return;
    e.preventDefault();
    const botones = [...e.currentTarget.querySelectorAll<HTMLButtonElement>('[role="radio"]')];
    const otro = botones[(botones.indexOf(document.activeElement as HTMLButtonElement) + paso + botones.length) % botones.length];
    otro?.focus();
    otro?.click();
  };
  return (
    <div className="fm-campo fm-col">
      <span>{etiqueta}</span>
      <div className={`fm-iconos-caja${grupos ? " con-grupos" : ""}`} role="radiogroup" aria-label={etiqueta} ref={caja} onKeyDown={flechas}>
        {lista.map((b, i) => (
          <div key={b.titulo ?? `sin-${i}`} role={b.titulo ? "group" : undefined} aria-labelledby={b.titulo ? `${uid}-${i}` : undefined}>
            {b.titulo ? (
              <h4 className="fm-iconos-h" id={`${uid}-${i}`}>
                {b.titulo}
              </h4>
            ) : null}
            <div className="fm-iconos">
              {b.iconos.map((s) => {
                const Icono = iconoLucide(s);
                const elegido = s === valor;
                return (
                  <button key={s} type="button" role="radio" aria-checked={elegido} aria-label={s} tabIndex={s === alcanzable ? 0 : -1} className={vaRelleno(s) ? "relleno" : undefined} style={elegido ? { background: fondo, color: "#fff" } : undefined} onClick={() => onChange(s)}>
                    <Icono {...I} />
                  </button>
                );
              })}
            </div>
          </div>
        ))}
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

// ─── Piezas de los formularios de planificación (escritura directa, parte 5) ─────────────────────────────────────

/**
 * Lo que se puede elegir en un presupuesto, una meta o un pago: cuentas, categorías con sus subcategorías y etiquetas
 * (`/api/registros/filtros`). `null` mientras llega; `"error"` si no llegó.
 */
export function useOpciones(): OpcionesRegistros | null | "error" {
  const [o, setO] = useState<OpcionesRegistros | null | "error">(null);
  useEffect(() => {
    let vivo = true;
    getJson<OpcionesRegistros>("/api/registros/filtros").then(
      (r) => vivo && setO(r),
      () => vivo && setO("error"),
    );
    return () => {
      vivo = false;
    };
  }, []);
  return o;
}

/** Varias opciones a la vez, como cápsulas que se marcan (referencia de Mobbin: los filtros de Contra y Square). */
export function SelectorMultiple({ etiqueta, opciones, valor, onChange, vacio }: { etiqueta: string; opciones: readonly { id: string; nombre: string }[]; valor: readonly string[]; onChange: (v: string[]) => void; vacio?: string }) {
  const marcadas = new Set(valor);
  return (
    <div className="fm-campo fm-col">
      <span>{etiqueta}</span>
      {opciones.length === 0 ? (
        <small className="fm-vacio">{vacio}</small>
      ) : (
        <div className="fm-chips" role="group" aria-label={etiqueta}>
          {opciones.map((o) => {
            const on = marcadas.has(o.id);
            return (
              <button key={o.id} type="button" aria-pressed={on} onClick={() => onChange(on ? valor.filter((x) => x !== o.id) : [...valor, o.id])}>
                {on ? <Check aria-hidden={true} focusable={false} /> : null}
                {o.nombre}
              </button>
            );
          })}
        </div>
      )}
    </div>
  );
}

/** Un segmentado de pocas opciones (período, gasto o ingreso). */
export function Segmentos<T extends string>({ etiqueta, opciones, valor, onChange }: { etiqueta: string; opciones: readonly { v: T; texto: string }[]; valor: T; onChange: (v: T) => void }) {
  return (
    <div className="fm-campo fm-col">
      <span>{etiqueta}</span>
      <div className="fm-seg" role="radiogroup" aria-label={etiqueta}>
        {opciones.map((o) => (
          <button key={o.v} type="button" role="radio" aria-checked={o.v === valor} onClick={() => onChange(o.v)}>
            {o.texto}
          </button>
        ))}
      </div>
    </div>
  );
}

/** «Borrar» con segundo toque: el primero avisa y el segundo borra. Sale del aviso al perder el foco. */
export function BotonBorrar({ texto, seguro, ocupado, onBorrar }: { texto: string; seguro: string; ocupado: boolean; onBorrar: () => void }) {
  const [armado, setArmado] = useState(false);
  return (
    <button
      className={`btn-s fm-borrar${armado ? " danger" : ""}`}
      type="button"
      disabled={ocupado}
      aria-busy={ocupado}
      onClick={() => (armado ? onBorrar() : setArmado(true))}
      onBlur={() => setArmado(false)}
    >
      <Trash2 aria-hidden={true} focusable={false} />
      {armado ? seguro : texto}
    </button>
  );
}

/** Un texto de monto escrito a mano (coma o punto) a número; `null` si no es un número. */
export function numeroDe(texto: string): number | null {
  const limpio = texto.trim().replace(/\s/g, "").replace(",", ".");
  if (!/^\d+(\.\d{0,2})?$/.test(limpio)) return null;
  const n = Number(limpio);
  return Number.isFinite(n) ? n : null;
}
