/**
 * La cifra grande y cómo se cambia (PANEL-14): el nombre, que abre «Qué ver en grande», y las cifras de un período para Estadísticas y
 * Registros. Se guarda en la cuenta y vale en toda la web y en el iPhone, como `CifraGrandeRotulo` y `CifraGrandeStore` en la app.
 */
import { useEffect, useRef, useState } from "react";
import { Banknote, Calendar, ChevronDown, Landmark } from "lucide-react";
import { tCifra as tc } from "../i18n/areas/cifra-grande";
import type { CifraDeCuentas } from "../../worker/lecturas/cifraGrande";
import { escribirPeriodo, limites, type Calendario, type Periodo } from "../../worker/lecturas/periodos";
import { getJson, type Filtros } from "./api";
import { CIFRAS, nombreDeCifra, pintada, QUE_SUMA, quedaDe, rotuloDeCifra, type CifraGrande, type Figura } from "./cifraLogica";
import { textoDeFallo } from "./formulario";
import { MenuFlotante } from "./menu/MenuFlotante";
import { anotarPreferencia, guardarYRecargar, prefs, usePreferencias } from "./preferencias";

const I = { size: 18, "aria-hidden": true, focusable: false } as const;
const ICONO = { saldo: <Landmark {...I} />, dinero: <Banknote {...I} />, queda: <Calendar {...I} /> };

/** Se ve al momento; si no se pudo guardar, vuelve la de antes y se dice. */
export async function elegirCifra(cifra: CifraGrande): Promise<string | null> {
  const antes = prefs().cifra;
  if (cifra === antes) return null;
  anotarPreferencia({ cifra });
  try {
    await guardarYRecargar({ "cifraGrande.elegida": cifra });
    return null;
  } catch (err) {
    anotarPreferencia({ cifra: antes });
    return textoDeFallo(err, {});
  }
}

export function RotuloDeCifra({ texto, periodo, cerrado, enElPanel, id }: { texto: string; periodo: Periodo; cerrado: boolean; enElPanel?: boolean; id?: string }) {
  const { cifra } = usePreferencias();
  const boton = useRef<HTMLButtonElement>(null);
  const [abierto, setAbierto] = useState(false);
  const [fallo, setFallo] = useState<string | null>(null);
  return (
    <>
      <button ref={boton} id={id} type="button" className="cifra-r" aria-haspopup="menu" aria-expanded={abierto} title={tc.menu} onClick={() => setAbierto(!abierto)}>
        {texto}
        <ChevronDown aria-hidden={true} focusable={false} />
      </button>
      {fallo ? (
        <span className="cifra-fallo" role="alert">
          {fallo}
        </span>
      ) : null}
      {abierto && boton.current ? (
        <MenuFlotante<CifraGrande>
          etiqueta={tc.menu}
          desde={boton.current}
          elegida={cifra}
          opciones={CIFRAS.map((c) => ({ id: c, texto: nombreDeCifra(c, { periodo: periodo.tipo, cerrado, enElPanel }), nota: QUE_SUMA[c], icono: ICONO[c] }))}
          onCerrar={() => setAbierto(false)}
          onElegir={(c) => {
            setFallo(null);
            void elegirCifra(c).then(setFallo);
          }}
        />
      ) : null}
    </>
  );
}

export interface CifraDelPeriodo {
  cifra: CifraGrande;
  rotulo: string;
  cerrado: boolean;
  /** Lista para pintar; `null` mientras llega o si falló. */
  figura: Figura | null;
  /** Solo si no es la de los importes de la pantalla. */
  divisa: string | null;
  fallo: boolean;
}

/**
 * La elegida en un período que ya se está viendo. `neto`: lo que queda, de las cifras de la pantalla. El saldo y el dinero se piden aparte
 * y solo si hacen falta: solo los mueven el período y las cuentas.
 */
export function useCifraDelPeriodo({ periodo, cal, filtros, neto, refresco = 0, pide = true }: { periodo: Periodo; cal: Calendario; filtros: Filtros; neto: Figura | null; refresco?: number; pide?: boolean }): CifraDelPeriodo {
  const { cifra } = usePreferencias();
  const q = new URLSearchParams({ periodo: escribirPeriodo(periodo), ...(filtros.cuenta ? { cuenta: filtros.cuenta } : {}), ...(filtros.no_cuenta ? { no_cuenta: filtros.no_cuenta } : {}) }).toString();
  const [leida, setLeida] = useState<{ q: string; d: CifraDeCuentas | null } | null>(null);
  const deCuentas = pide && cifra !== "queda";
  useEffect(() => {
    if (!deCuentas) return;
    let vivo = true;
    getJson<CifraDeCuentas>(`/api/cuentas/cifra?${q}`).then(
      (d) => vivo && setLeida({ q, d }),
      () => vivo && setLeida((x) => (x?.q === q && x.d ? x : { q, d: null })),
    );
    return () => {
      vivo = false;
    };
  }, [q, deCuentas, refresco]);
  const cerrado = limites(periodo, cal).hasta < cal.hoy;
  const suya = leida?.q === q ? leida : null;
  const cruda = cifra === "queda" ? neto && quedaDe(neto.importe, neto.aproximado) : suya?.d ? (cifra === "dinero" ? (suya.d.dinero ?? suya.d.saldo) : suya.d.saldo) : null;
  return {
    cifra,
    cerrado,
    rotulo: rotuloDeCifra(cifra, cruda?.importe ?? 0, { periodo: periodo.tipo, cerrado }),
    figura: cruda && pintada(cifra, cruda),
    divisa: cifra === "queda" ? null : (suya?.d?.divisa ?? null),
    fallo: cifra !== "queda" && suya !== null && suya.d === null,
  };
}
