/**
 * La Gota, trazo a trazo desde `Yala/App/DesignSystem/Mascota/MascotaDibujo.swift`: el mismo lienzo de 200 × 200, las
 * mismas caras y el mismo objeto por estado. Los gestos (`MascotaPose.swift`) viven en `mascota.css`. Los colores de aquí
 * son del dibujo y no cambian con el tema; su degradado es el único de la web.
 *
 * Reglas de uso: una sola se mueve por página (lo reparte `turno`), hasta 64 px salvo con `amplia` (vacíos, esperas y la
 * entrada) y nunca encima de un monto. Si la persona la ocultó en Ajustes, no pinta nada: quien la monte tiene que
 * entenderse sin ella (`useGotaVisible`). Es decorativa: lo que dice va siempre en texto.
 */
import { useEffect, useId, useRef, useState, useSyncExternalStore, type AnimationEvent, type ReactNode } from "react";
import { gotaVisible, ladoVisible, suscribirGotaVisible, turno, type Estado, type Movimiento, type Sitio } from "./mascota";
import "./mascota.css";

const C = {
  tinta: "#17151F", papel: "#FFFFFF", bordePapel: "#D9D5EA", trazo: "#8A87A8", trazoOscuro: "#56536A", marca: "#4338CA",
  cuerpo: "#6063F1", cuerpoClaro: "#7679F3", sombra: "#494BB7", ranura: "#2B2D6C", chispa: "#F5A524", turquesa: "#00C2CB",
  desborde: "#F59E0B", rosa: "#FF4FA8", exito: "#0F7A4B", proFondo: "#16152B", proTexto: "#F5C451",
} as const;

const SILUETA = "M100 28C115 52 158 84 158 124C158 158 132 182 100 182C68 182 42 158 42 124C42 84 85 52 100 28Z";

// ─── La cara: centro en (100, 134), ojos a 18 del centro ───────────────────────────────────────────────────────────

type Ojo = "abierto" | "feliz" | "grande" | "arriba" | "derecha" | "sereno";
type Boca = "chica" | "sonrisa" | "o" | "lado" | "plana" | "ondulada";
type Ceja = "curioso" | "pensando" | "uy" | "sereno";
type Cara = "reposo" | "feliz" | "curioso" | "pensando" | "mira" | "uy" | "sereno";

const CARAS: Record<Cara, { ojo: Ojo; boca: Boca; ceja?: Ceja }> = {
  reposo: { ojo: "abierto", boca: "chica" },
  feliz: { ojo: "feliz", boca: "sonrisa" },
  curioso: { ojo: "grande", boca: "o", ceja: "curioso" },
  pensando: { ojo: "arriba", boca: "lado", ceja: "pensando" },
  mira: { ojo: "derecha", boca: "chica" },
  uy: { ojo: "abierto", boca: "ondulada", ceja: "uy" },
  sereno: { ojo: "sereno", boca: "plana", ceja: "sereno" },
};

const CARA_DE: Record<Estado, Cara> = {
  reposo: "reposo", bienvenida: "feliz", primerRegistro: "feliz", ayuda: "curioso", pidePermiso: "curioso",
  presupuestoPasado: "sereno", error: "uy", sincronizando: "pensando", hito: "feliz", escucha: "mira", pensando: "pensando",
  propone: "curioso", loHizo: "feliz", iaNoPudo: "uy", insigniaPro: "feliz", invita: "curioso",
  cuentaSinTomarPartido: "reposo", cuentasClaras: "feliz",
};

const OJO: Partial<Record<Ojo, { dx?: number; dy?: number; alto?: number }>> = {
  grande: { alto: 22.8 }, sereno: { alto: 14.4 }, arriba: { dx: -2.5, dy: -3 }, derecha: { dx: 3.5, dy: 1.5 },
};
const BOCA: Record<Exclude<Boca, "o">, string> = {
  chica: "M94 156Q100 161 106 156", sonrisa: "M90 155Q100 166 110 155", plana: "M94 157L106 157",
  ondulada: "M91 158Q95.5 154 100 158Q104.5 162 109 158", lado: "M97 158Q103 160 108 155",
};
const CEJA: Record<Ceja, string> = {
  curioso: "M76 114L87 113M113 108L124 105", pensando: "M76 109L87 111M113 114L124 114",
  uy: "M76 115L87 110M113 110L124 115", sereno: "M76 114L87 114M113 114L124 114",
};

function Ojos({ ojo }: { ojo: Ojo }) {
  return (
    <g className="g-ojos">
      {[82, 118].map((x) => {
        if (ojo === "feliz") return <path key={x} d={`M${x - 8.7} 137Q${x} 121.6 ${x + 8.7} 137`} fill="none" stroke={C.tinta} strokeWidth="4.2" strokeLinecap="round" />;
        const { dx = 0, dy = 0, alto = 20 } = OJO[ojo] ?? {};
        return (
          <g key={x}>
            <ellipse cx={x + dx} cy={134 + dy} rx="7" ry={alto / 2} fill={C.tinta} />
            <circle cx={x + dx - 1.96} cy={134 + dy - alto * 0.2} r="2.4" fill="#FFFFFF" opacity=".9" />
          </g>
        );
      })}
    </g>
  );
}

function CaraDe({ cara, clase }: { cara: Cara; clase: string }) {
  const { ojo, boca, ceja } = CARAS[cara];
  return (
    <g className={clase}>
      <Ojos ojo={ojo} />
      {ceja ? <path d={CEJA[ceja]} fill="none" stroke={C.tinta} strokeWidth="3.4" strokeLinecap="round" /> : null}
      {boca === "o" ? (
        <ellipse cx="100" cy="158" rx="3.4" ry="4.2" fill={C.tinta} />
      ) : (
        <path d={BOCA[boca]} fill="none" stroke={C.tinta} strokeWidth="3.6" strokeLinecap="round" strokeLinejoin="round" />
      )}
    </g>
  );
}

// ─── El objeto de cada estado ──────────────────────────────────────────────────────────────────────────────────────

/** La chispa de cuatro puntas: la firma de «esto lo hizo Yala IA». */
function Chispa({ x, y, s, color, clase }: { x: number; y: number; s: number; color: string; clase?: string }) {
  return (
    <g transform={`translate(${x} ${y}) scale(${s})`}>
      <path className={clase} d="M0 -14C2 -4 4 -2 14 0C4 2 2 4 0 14C-2 4 -4 2 -14 0C-4 -2 -2 -4 0 -14Z" fill={color} />
    </g>
  );
}

function Estrella({ x, y, s, color }: { x: number; y: number; s: number; color: string }) {
  return <path transform={`translate(${x} ${y}) scale(${s})`} d="M0 -10L3 -3L10 0L3 3L0 10L-3 3L-10 0L-3 -3Z" fill={color} />;
}

function Papel({ x, y, w, h, r }: { x: number; y: number; w: number; h: number; r: number }) {
  return <rect x={x} y={y} width={w} height={h} rx={r} fill={C.papel} stroke={C.bordePapel} strokeWidth="2" />;
}

const NUBE = (
  <g className="g-pop">
    <circle cx="166" cy="40" r="20" fill={C.papel} stroke={C.bordePapel} strokeWidth="2" />
    <path d="M155 45Q155 36 164 36Q167 29 174 32Q181 33 180 41Q185 42 184 47ZM152 54L180 26" fill="none" stroke={C.trazoOscuro} strokeWidth="2.6" strokeLinecap="round" strokeLinejoin="round" />
  </g>
);

const OBJETO: Partial<Record<Estado, ReactNode>> = {
  bienvenida: (
    <g className="g-pop">
      <Chispa x={166} y={38} s={1.1} color={C.chispa} />
      <Chispa x={34} y={70} s={0.6} color={C.turquesa} />
    </g>
  ),
  primerRegistro: (
    <g className="g-papel">
      <Papel x={88} y={8} w={24} h={30} r={4} />
      <path d="M93 18h14M93 24h10M93 30h12" stroke={C.trazo} strokeWidth="2.4" strokeLinecap="round" />
    </g>
  ),
  ayuda: (
    <g className="g-pop">
      <Papel x={146} y={20} w={40} h={38} r={13} />
      <text x="166" y="48" textAnchor="middle" fontSize="24" fontWeight="700" fill={C.marca}>
        ?
      </text>
    </g>
  ),
  pidePermiso: (
    <g className="g-pop">
      <Papel x={146} y={20} w={40} h={38} r={13} />
      <path d="M156 46Q156 30 166 30Q176 30 176 46L179 51L153 51ZM162 54Q166 59 170 54" fill="none" stroke={C.marca} strokeWidth="2.6" strokeLinejoin="round" />
    </g>
  ),
  presupuestoPasado: (
    <>
      <rect x="182" y="60" width="12" height="120" rx="6" fill={C.cuerpo} />
      <rect className="g-pop" x="182" y="44" width="12" height="18" rx="6" fill={C.desborde} />
    </>
  ),
  error: NUBE,
  iaNoPudo: NUBE,
  sincronizando: (
    <g className="g-spin" fill="none" stroke={C.trazo} strokeWidth="4" strokeLinecap="round" strokeLinejoin="round">
      <path d="M150 40a16 16 0 1 1 6 12" />
      <path d="M149 51L156 52L155 45" />
    </g>
  ),
  hito: (
    <g className="g-pop">
      <Estrella x={40} y={40} s={1.1} color={C.desborde} />
      <Estrella x={164} y={34} s={1.3} color={C.turquesa} />
      <Estrella x={178} y={92} s={0.8} color={C.rosa} />
      <Estrella x={24} y={96} s={0.8} color={C.cuerpo} />
    </g>
  ),
  escucha: (
    <g className="g-onda" fill={C.cuerpo}>
      {[10, 22, 30, 18, 8].map((h, i) => (
        <rect key={h} x={150 + i * 9} y={40 - h / 2} width="5" height={h} rx="2.5" />
      ))}
    </g>
  ),
  pensando: (
    <>
      <g className="g-puntos" fill={C.trazo}>
        <circle cx="152" cy="34" r="5" />
        <circle cx="165" cy="34" r="5" />
        <circle cx="178" cy="34" r="5" />
      </g>
      <Chispa x={40} y={44} s={0.8} color={C.chispa} clase="g-tw" />
    </>
  ),
  propone: (
    <>
      <g className="g-pop">
        <Papel x={140} y={14} w={50} h={40} r={8} />
        <path d="M148 26h26M148 34h20M148 42h24" stroke={C.trazo} strokeWidth="3" strokeLinecap="round" />
      </g>
      <Chispa x={188} y={14} s={0.7} color={C.chispa} clase="g-tw" />
    </>
  ),
  loHizo: (
    <g className="g-pop">
      <Chispa x={166} y={40} s={1.3} color={C.chispa} />
      <Chispa x={144} y={16} s={0.55} color={C.turquesa} />
    </g>
  ),
  insigniaPro: (
    <g className="g-pop">
      <rect x="136" y="22" width="56" height="28" rx="14" fill={C.proFondo} />
      <text x="164" y="42" textAnchor="middle" fontSize="16" fontWeight="800" fill={C.proTexto}>
        PRO
      </text>
    </g>
  ),
  invita: (
    <g className="g-pop">
      <Papel x={144} y={24} w={42} h={30} r={5} />
      <path d="M146 27L165 42L184 27" fill="none" stroke={C.cuerpo} strokeWidth="2.6" strokeLinejoin="round" />
    </g>
  ),
  // En gris claro, como la maqueta: el gris oscuro de la app se pierde sobre el azul noche.
  cuentaSinTomarPartido: (
    <g className="g-bal" fill="none" stroke={C.trazo} strokeLinecap="round" strokeLinejoin="round">
      <path strokeWidth="3.4" d="M166 16V52M144 24H188M154 54H178" />
      <path strokeWidth="2.6" d="M144 24L136 40H152ZM188 24L180 40H196Z" />
    </g>
  ),
  cuentasClaras: (
    <g className="g-pop">
      <circle cx="166" cy="40" r="19" fill={C.exito} />
      <text x="166" y="47" textAnchor="middle" fontSize="20" fontWeight="800" fill="#FFFFFF">
        0
      </text>
    </g>
  ),
};

// ─── El componente ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Si la persona la tiene a la vista en ese sitio (Ajustes › Mascota de Yala IA), y la vista se repinta cuando lo cambia. */
export function useGotaVisible(sitio?: Sitio): boolean {
  const ver = () => gotaVisible(sitio);
  return useSyncExternalStore(suscribirGotaVisible, ver, ver);
}

export interface GotaProps {
  estado?: Estado;
  /** El lado en px; en una pantalla de uso se topa en 64. */
  lado?: number;
  mov?: Movimiento;
  /** Vacíos, esperas y la entrada: sin el tope de 64. */
  amplia?: boolean;
  /** Dónde está, si ese sitio tiene interruptor propio. */
  sitio?: Sitio;
}

export function Gota({ sitio, ...props }: GotaProps) {
  return useGotaVisible(sitio) ? <Dibujo {...props} /> : null;
}

function Dibujo({ estado = "reposo", lado = 56, mov = "saluda", amplia = false }: GotaProps) {
  const uid = useId().replace(/[^a-zA-Z0-9]/g, "");
  const ref = useRef<SVGSVGElement>(null);
  const [yo] = useState(() => ({}));
  const leToca = useSyncExternalStore(turno.suscribir, () => turno.leToca(yo), () => false);

  useEffect(() => {
    const svg = ref.current;
    if (mov === "quieta" || !svg) return;
    if (typeof IntersectionObserver === "undefined") {
      turno.pedir(yo, mov, true);
      return () => turno.soltar(yo);
    }
    // Hasta saber que se ve no pide el turno: la de la barra lateral también está montada en el celular, escondida.
    turno.pedir(yo, mov, false);
    const io = new IntersectionObserver((e) => turno.ver(yo, e[e.length - 1]!.isIntersecting));
    io.observe(svg);
    return () => {
      io.disconnect();
      turno.soltar(yo);
    };
  }, [mov, yo]);

  const cara = CARA_DE[estado];
  // «Pensando» no vuelve a la cara de reposo a mitad del ciclo (`MascotaEstado.alternaCara`).
  const alterna = mov === "gesto" && cara !== "reposo" && estado !== "pensando";
  const px = ladoVisible(lado, amplia);
  const alTerminar = (e: AnimationEvent) => {
    if (e.animationName === "g-saluda") turno.soltar(yo);
  };

  return (
    <svg ref={ref} className={`gota e-${estado}${leToca ? ` m-${mov}` : ""}`} width={px} height={px} viewBox="0 0 200 200" aria-hidden="true" focusable="false" onAnimationEnd={alTerminar}>
      <defs>
        <linearGradient id={`gc${uid}`} gradientUnits="userSpaceOnUse" x1="100" y1="28" x2="100" y2="182">
          <stop stopColor={C.cuerpoClaro} />
          <stop offset="1" stopColor={C.cuerpo} />
        </linearGradient>
        <clipPath id={`gs${uid}`}>
          <path d={SILUETA} />
        </clipPath>
      </defs>
      <ellipse cx="100" cy="190" rx="44" ry="5.5" fill="#000000" opacity=".16" />
      <g className="g-todo">
        <g className="g-cuerpo">
          <path d={SILUETA} fill={`url(#gc${uid})`} />
          <ellipse cx="130" cy="178" rx="70" ry="34" fill={C.sombra} opacity=".32" clipPath={`url(#gs${uid})`} />
          <path d="M60 134Q60 112 71 97" fill="none" stroke="#FFFFFF" strokeOpacity=".5" strokeWidth="6.5" strokeLinecap="round" />
          <rect x="84" y="78" width="32" height="7" rx="3.5" fill={C.ranura} />
          <path d="M86 88.5Q100 91.5 114 88.5" fill="none" stroke="#FFFFFF" strokeOpacity=".5" strokeWidth="2.2" strokeLinecap="round" />
        </g>
        {alterna ? <CaraDe cara="reposo" clase="g-cara0" /> : null}
        <CaraDe cara={cara} clase={alterna ? "g-cara" : ""} />
      </g>
      {OBJETO[estado] ?? null}
    </svg>
  );
}
