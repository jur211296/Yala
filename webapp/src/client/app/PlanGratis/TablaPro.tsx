/**
 * «Qué incluye Yala Pro» en la web (YAL-860): la tabla Gratis | Pro de la app (`OfertaProBeneficiosLogic.groups`), con las
 * mismas filas, y la oferta de hoy con su último día. Aquí no se compra: el camino a Pro es el iPhone (`CandadoProIPhone`).
 *
 * Las cifras: cuentas, presupuestos y prueba salen de `planGratis.ts`; las de temas e iconos, de la app. Todas las compara con
 * el código de la app `test/paridad2-plan-gratis/tabla-y-oferta.test.ts`.
 */
import { useEffect, useState } from "react";
import { ChevronDown, CircleCheck, Minus, Tag } from "lucide-react";
import { lang, locale } from "../../i18n";
import { tPlan as tp } from "../../i18n/areas/plan-gratis";
import type { OfertaPro } from "../../../worker/lecturas/plan";
import { getJson } from "../api";
import { todayKey } from "../format";
import { LIMITE_CUENTAS, LIMITE_PRESUPUESTOS, PRUEBA_FOTOS, PRUEBA_VOZ } from "../planGratis";
import { ofertaDeHoy, tituloDeOferta } from "./oferta";
import "./plan-gratis.css";

export const TEMAS = { gratis: 4, todos: 9 } as const;
export const ICONOS = { gratis: 1, todos: 4 } as const;

const I = { "aria-hidden": true, focusable: false } as const;

/** `si`, `no` o un texto que se pinta tal cual. */
type Marca = string;
interface Fila {
  id: string;
  titulo: string;
  gratis: Marca;
  pro: Marca;
}

/** Los grupos de la tabla, en el orden de la app. */
export function gruposDePro(): { titulo: string; filas: Fila[] }[] {
  return [
    {
      titulo: tp.gAnotar,
      filas: [
        { id: "aMano", titulo: tp.aMano, gratis: "si", pro: "si" },
        { id: "dictando", titulo: tp.dictando, gratis: tp.prueba(PRUEBA_VOZ), pro: "si" },
        { id: "foto", titulo: tp.foto, gratis: tp.prueba(PRUEBA_FOTOS), pro: "si" },
      ],
    },
    {
      titulo: tp.gIA,
      filas: [
        { id: "pregunta", titulo: tp.pregunta, gratis: "no", pro: "si" },
        { id: "resumenes", titulo: tp.resumenes, gratis: "no", pro: "si" },
      ],
    },
    {
      titulo: tp.gOrganizar,
      filas: [
        { id: "cuentas", titulo: tp.cuentas, gratis: String(LIMITE_CUENTAS), pro: tp.sinLimite },
        { id: "presupuestos", titulo: tp.presupuestos, gratis: String(LIMITE_PRESUPUESTOS), pro: tp.sinLimite },
      ],
    },
    {
      titulo: tp.gEstilo,
      filas: [
        { id: "temas", titulo: tp.temas, gratis: String(TEMAS.gratis), pro: String(TEMAS.todos) },
        { id: "iconos", titulo: tp.iconos, gratis: String(ICONOS.gratis), pro: String(ICONOS.todos) },
      ],
    },
  ];
}

const dicho = (m: Marca) => (m === "si" ? tp.si : m === "no" ? tp.no : m);

function Casilla({ m, pro }: { m: Marca; pro?: boolean }) {
  return (
    <span className={`tpro-c${pro ? " tpro-c-pro" : ""}`}>
      {m === "si" ? <CircleCheck {...I} /> : m === "no" ? <Minus {...I} /> : m}
    </span>
  );
}
export function TablaPro() {
  return (
    <div className="tpro">
      <div className="tpro-f tpro-cab" aria-hidden="true">
        <span />
        <span className="tpro-c">{tp.gratis}</span>
        <span className="tpro-c tpro-c-pro">{tp.pro}</span>
      </div>
      {gruposDePro().map((g) => (
        <section key={g.titulo} aria-label={g.titulo}>
          <h4>{g.titulo}</h4>
          <ul>
            {g.filas.map((f) => (
              <li key={f.id} data-fila={f.id}>
                <span className="solo-voz">{tp.filaDeTabla(f.titulo, dicho(f.gratis), dicho(f.pro))}</span>
                <div className="tpro-f" aria-hidden="true">
                  <span>{f.titulo}</span>
                  <Casilla m={f.gratis} />
                  <Casilla m={f.pro} pro />
                </div>
              </li>
            ))}
          </ul>
        </section>
      ))}
      <p className="tpro-pie">{tp.pie}</p>
    </div>
  );
}

/** La tabla con su título, que la pliega. */
export function QueIncluyePro({ abierta = false }: { abierta?: boolean }) {
  return (
    <details className="cpi-incluye" open={abierta}>
      <summary>
        {tp.titulo}
        <ChevronDown {...I} />
      </summary>
      <TablaPro />
    </details>
  );
}

const diaLargo = (d: string) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(`${d}T00:00:00Z`));

/** «Vuelve a Pro · hasta el 15 de enero». Sin oferta que te toque hoy, nada: ni hueco ni aviso de error. */
export function OfertaDePro() {
  const [oferta, setOferta] = useState<OfertaPro | null>(null);
  useEffect(() => {
    let vivo = true;
    getJson<{ ofertas: OfertaPro[] }>("/api/plan/oferta").then(
      (r) => vivo && setOferta(ofertaDeHoy(r.ofertas, todayKey())),
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, []);
  if (!oferta) return null;
  return (
    <p className="tpro-oferta">
      <Tag {...I} />
      {tp.oferta(tituloDeOferta(oferta, lang()), diaLargo(oferta.hasta))}
    </p>
  );
}
