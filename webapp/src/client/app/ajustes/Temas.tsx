/**
 * «Temas» en Ajustes (YAL-883): los de la app, cada uno con su miniatura, y el candado en los de Yala Pro. Se aplica al tocarlo y la hoja
 * se queda abierta, para comparar (`ThemeSettingsView`). «Como en tu iPhone» sale si el iPhone ya dijo cuál lleva.
 *
 * Referencias de Mobbin (31-dic-2026): ClickUp y Cal.com, una miniatura por tema con el nombre debajo y la elegida con borde.
 */
import { useId, useState } from "react";
import { Check, LockKeyhole, X } from "lucide-react";
import { texts } from "../../i18n";
import { tApariencia as tx } from "../../i18n/areas/apariencia";
import { aplicarTema, esDePro, FONDO, guardarTema, temaDelIPhone, temaElegido, temaPropio, TEMAS, type Tema } from "../../tema";
import { CandadoProIPhone } from "../CandadoProIPhone/CandadoProIPhone";
import { Hoja } from "../Hoja";
import "./temas.css";

const I = { "aria-hidden": true, focusable: false } as const;

export const NOMBRE_DE_TEMA: Record<Tema, string> = {
  sistema: tx.sistema,
  claro: tx.claro,
  oscuro: tx.oscuro,
  liquid: tx.liquid,
  indigo: tx.indigo,
  rosa: tx.rosa,
  teal: tx.teal,
  minimalista: tx.minimalista,
  traslucido: `${tx.traslucido} · ${tx.indigo}`,
  "traslucido-rosa": `${tx.traslucido} · ${tx.rosa}`,
  "traslucido-teal": `${tx.traslucido} · ${tx.teal}`,
};

/** El orden de la app (`AppTheme.displayOrder`). */
const ORDEN: readonly Tema[] = ["liquid", ...TEMAS.filter((t) => t !== "liquid")];

/** La tarjeta y el color de los botones de cada tema, para su miniatura. El fondo es `FONDO`. */
const PIEZAS: Record<Exclude<Tema, "sistema">, readonly [tarjeta: string, acento: string]> = {
  claro: ["#ffffff", "#6063f1"],
  oscuro: ["#1f1f2e", "#6063f1"],
  liquid: ["#3d3e78", "#6063f1"],
  indigo: ["#1e293b", "#6063f1"],
  rosa: ["#48203c", "#ff0080"],
  teal: ["#163a3a", "#00c2cb"],
  minimalista: ["#262626", "#bfbfbf"],
  traslucido: ["#5253a6", "#8f91ff"],
  "traslucido-rosa": ["#ad3070", "#ff5cab"],
  "traslucido-teal": ["#1f8a90", "#4de0e6"],
};

function Miniatura({ tema }: { tema: Tema }) {
  const una = (t: Exclude<Tema, "sistema">, x: number) => (
    <g key={t}>
      <rect x={x} width={tema === "sistema" ? 60 : 120} height={72} fill={FONDO[t]} />
      <rect x={x + 10} y={12} width={tema === "sistema" ? 40 : 60} height={8} rx={4} fill={PIEZAS[t][1]} />
      <rect x={x + 10} y={28} width={tema === "sistema" ? 40 : 100} height={32} rx={8} fill={PIEZAS[t][0]} />
    </g>
  );
  return (
    <svg className="tema-mini" viewBox="0 0 120 72" preserveAspectRatio="xMidYMid slice" {...I}>
      {tema === "sistema" ? [una("claro", 0), una("oscuro", 60)] : una(tema, 0)}
    </svg>
  );
}

export function HojaTemas({ pro, soloGratis, onCambio, onClose }: { /** `null`: todavía no se sabe. */ pro: boolean | null; /** Una cuenta solo de Grupos no ve los de Pro, como en la app. */ soloGratis: boolean; onCambio: () => void; onClose: () => void }) {
  const uid = useId();
  const delIPhone = temaDelIPhone();
  const [propio, setPropio] = useState(temaPropio);
  const [conCandado, setConCandado] = useState(false);
  const elegir = (t: Tema | null) => {
    if (t && esDePro(t) && pro === false) return setConCandado(true);
    setConCandado(false);
    guardarTema(t);
    setPropio(t);
    aplicarTema(temaElegido());
    onCambio();
  };
  const opcion = (clave: string, t: Tema | null, nombre: string, mini: Tema, elegida: boolean) => {
    const cerrada = t !== null && esDePro(t) && pro === false;
    return (
      <button key={clave} type="button" className="tema-op" aria-pressed={elegida} onClick={() => elegir(t)}>
        <span className="tema-marco">
          <Miniatura tema={mini} />
          {elegida ? <Check className="tema-si" {...I} /> : cerrada ? <LockKeyhole className="tema-si cerrada" {...I} /> : null}
        </span>
        <span className="tema-n">
          {nombre}
          {t && esDePro(t) ? <small>Pro</small> : null}
        </span>
      </button>
    );
  };
  const puesto = propio && esDePro(propio) && pro === false ? "liquid" : (propio ?? (delIPhone ? null : "sistema"));
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tx.temas}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={texts().app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <p className="aj-pie">{tx.temasNota}</p>
      {conCandado ? (
        <div role="status" ref={(el) => el?.scrollIntoView({ block: "center" })}>
          <CandadoProIPhone compacto />
        </div>
      ) : null}
      <div className="temas" role="group" aria-label={tx.temas}>
        {delIPhone ? opcion("iphone", null, tx.comoEnTuIphone, esDePro(delIPhone) && pro === false ? "liquid" : delIPhone, puesto === null) : null}
        {ORDEN.filter((t) => !soloGratis || !esDePro(t)).map((t) => opcion(t, t, NOMBRE_DE_TEMA[t], t, puesto === t))}
      </div>
      {soloGratis ? null : <p className="aj-pie">{tx.temaAqui}</p>}
    </Hoja>
  );
}
