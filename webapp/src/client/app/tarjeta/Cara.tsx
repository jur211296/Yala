/**
 * La tarjeta de una cuenta tal como la diseñó la persona (CTA-35): fondo, patrón, brillo, ícono, chip, nombre y «•••• 1256», como
 * `HojaCuentaTarjetaCara` y `CardFaceComponents` de la app. Qué se pinta lo decide `aspectoDe` (`worker/lecturas/disenoTarjeta.ts`), que
 * garantiza que el texto se lea. El adorno no lo lee un lector de pantalla.
 */
import { useId, type CSSProperties, type ReactNode } from "react";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tTarjetas } from "../../i18n/areas/tarjetas";
import { aspectoDe, type Acabado, type Aspecto, type Diseno, type Patron } from "../../../worker/lecturas/disenoTarjeta";
import { iconoLucide } from "../simbolos";
import "./tarjeta.css";

type ConDiseno = { tipo: string | null; color: string | null; icono: string; sistema: boolean; diseno: Diseno | null };

const BRILLO: Readonly<Record<Acabado, string | null>> = {
  flat: null,
  metallic: "linear-gradient(135deg, rgb(255 255 255 / 0) 30%, rgb(255 255 255 / 0.22) 48%, rgb(255 255 255 / 0) 66%)",
  glow: "radial-gradient(circle farthest-side at 100% 0%, rgb(255 255 255 / 0.18), rgb(255 255 255 / 0) 90%)",
};

/** El fondo, para lo que solo lleva los colores: el ícono de una fila, una cápsula, una miniatura. */
export const fondoDe = (a: Aspecto): CSSProperties => ({ background: [BRILLO[a.acabado], `linear-gradient(135deg, ${a.fondo.join(", ")})`].filter(Boolean).join(", "), color: a.texto });

const [ANCHO, ALTO] = [340, 214];

function curvas(): string[] {
  return Array.from({ length: 10 }, (_, i) => {
    const base = (ALTO * (i + 0.5)) / 10;
    const puntos = Array.from({ length: ANCHO / 4 + 2 }, (__, k) => {
      const x = k * 4;
      const v = (x / ANCHO) * 2 * Math.PI;
      return `${x},${(base + 7 * Math.sin(v * 1.3 + i * 0.7) + 4 * Math.sin(v * 2.7 + i * 1.9)).toFixed(1)}`;
    });
    return `M${puntos.join(" L")}`;
  });
}

/** El patrón, en el color del texto y casi transparente. */
export function PatronDeTarjeta({ patron }: { patron: Patron }) {
  const id = useId();
  if (patron === "none") return null;
  const linea = { fill: "none", stroke: "currentColor", strokeWidth: 0.8 } as const;
  const teja = { id, patternUnits: "userSpaceOnUse" } as const;
  const tejas: Partial<Record<Patron, ReactNode>> = {
    grid: <pattern {...teja} width={16} height={16}><path d="M16 0V16H0" {...linea} /></pattern>,
    lines: <pattern {...teja} width={9} height={9}><path d="M-1 10L10 -1M-1 1L1 -1M8 10L10 8" {...linea} /></pattern>,
    diamonds: <pattern {...teja} width={14} height={14}><path d="M0 14L14 0M0 0L14 14" {...linea} /></pattern>,
    dots: <pattern {...teja} width={12} height={24}><circle cx={6} cy={6} r={1.3} fill="currentColor" /><circle cx={0} cy={18} r={1.3} fill="currentColor" /><circle cx={12} cy={18} r={1.3} fill="currentColor" /></pattern>,
  };
  const teselado = tejas[patron];
  return (
    <svg className="tj-patron" viewBox={`0 0 ${ANCHO} ${ALTO}`} preserveAspectRatio="xMidYMid slice" aria-hidden="true" focusable="false">
      {teselado ? (
        <>
          <defs>{teselado}</defs>
          <rect width={ANCHO} height={ALTO} fill={`url(#${id})`} />
        </>
      ) : patron === "waves" ? (
        Array.from({ length: 44 }, (_, i) => <circle key={i} cx={ANCHO * 0.2} cy={ALTO * 0.62} r={12 + i * 9} {...linea} />)
      ) : (
        curvas().map((d, i) => <path key={i} d={d} {...linea} />)
      )}
    </svg>
  );
}

function Chip({ de }: { de: "oro" | "plata" }) {
  return (
    <svg className={`tj-chip ${de}`} viewBox="0 0 38 28" aria-hidden="true" focusable="false">
      <rect x="0.3" y="0.3" width="37.4" height="27.4" rx="6.8" />
      <path d="M11.4 9.7a3 3 0 0 1 3-3h9.2a3 3 0 0 1 3 3v8.6a3 3 0 0 1-3 3h-9.2a3 3 0 0 1-3-3zM0 14h11.4M26.6 14H38M19 0v6.7M19 21.3V28" />
    </svg>
  );
}

/** `nombre` y `pie` («Tarjeta de crédito · PEN · USD»). `mini`: solo el fondo, para elegir plantilla. */
export function CaraDeTarjeta({ c, nombre, pie, mini }: { c: ConDiseno; nombre?: string; pie?: string; mini?: boolean }) {
  const a = aspectoDe(c);
  const Icono = iconoLucide(a.icono, "building.columns.fill");
  if (mini) {
    return (
      <span className="tj-cara mini" style={fondoDe(a)} aria-hidden="true">
        <PatronDeTarjeta patron={a.patron} />
      </span>
    );
  }
  return (
    <div className="tj-cara" style={fondoDe(a)}>
      <PatronDeTarjeta patron={a.patron} />
      <div className="tj-arriba">
        <span className="tj-ic" aria-hidden="true">
          <Icono size={18} strokeWidth={2.2} aria-hidden={true} focusable={false} />
        </span>
        <b>{nombre}</b>
      </div>
      {a.chip ? <Chip de={a.chip} /> : null}
      <div className="tj-pie">
        <span>{pie}</span>
        {a.ultimos4 ? (
          // `amt-s`: con el ojo cerrado, los dígitos tampoco se enseñan (`CardFaceText.maskedDigits`).
          <span className="tj-num amt-s">
            <span aria-hidden="true">•••• {a.ultimos4}</span>
            <span className="solo-lectores">{conTexto(tTarjetas.diseno.terminada, a.ultimos4)}</span>
          </span>
        ) : null}
      </div>
    </div>
  );
}
