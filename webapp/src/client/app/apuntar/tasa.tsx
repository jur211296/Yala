/**
 * El tipo de cambio de «Nuevo registro», como la cápsula de la app (`ExchangeRateCapsule`): «Tipo de cambio de hoy: 1 $ = S/ 3.55»
 * con un lápiz. Se toca y se escribe la que usó tu banco. Una tasa menor que 1 se enseña al revés («1 $ = S/ 3.55» y no
 * «1 S/ = $ 0.28»).
 */
import { useEffect, useRef, useState } from "react";
import { Pencil } from "lucide-react";
import { lang, localeNumeros } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { getJson, type PaginaRegistros } from "../api";
import { moneyParts, todayKey } from "../format";
import { formatoTasa } from "../registro";
import { alReves, tasaEscrita } from "./tasaEscrita";

/** Lo que vale una unidad de `de` en `a` ese día, con la tasa con la que se guardaría. `null`: aún no llegó, o no hay. */
export function useTasa(de: string, a: string, dia: string, activa: boolean): number | null {
  const clave = activa && de !== a ? `/api/tasa?${new URLSearchParams({ de, a, dia }).toString()}` : null;
  const [leida, setLeida] = useState<{ clave: string; tasa: number | null } | null>(null);
  useEffect(() => {
    if (!clave) return;
    let vigente = true;
    getJson<{ tasa: number | null }>(clave).then(
      (r) => vigente && setLeida({ clave, tasa: r.tasa }),
      // Sin la tasa a la vista el registro se guarda igual: la pone el servidor.
      () => vigente && setLeida({ clave, tasa: null }),
    );
    return () => {
      vigente = false;
    };
  }, [clave]);
  return leida && leida.clave === clave ? leida.tasa : null;
}

/**
 * La tasa con la que se guardó un registro, para editarlo sin que cambie sola. `sin_tasa`: no tiene una exacta en tu divisa de
 * hoy, y vale la del día. `null`: aún no llegó, o no hay que pedirla.
 */
export function useTasaDelRegistro(id: string | null, divisa: string): number | "sin_tasa" | null {
  const [leida, setLeida] = useState<{ id: string; tasa: number | "sin_tasa" } | null>(null);
  useEffect(() => {
    if (!id) return;
    let vigente = true;
    const poner = (tasa: number | "sin_tasa") => vigente && setLeida({ id, tasa });
    getJson<PaginaRegistros>(`/api/registros?${new URLSearchParams({ id, detalle: "1" }).toString()}`).then(
      (r) => {
        const c = r.detalle?.conversion;
        poner(c && "tasa" in c && c.tasa > 0 && !c.provisional && c.divisa === divisa ? c.tasa : "sin_tasa");
      },
      () => poner("sin_tasa"),
    );
    return () => {
      vigente = false;
    };
  }, [id, divisa]);
  return leida && leida.id === id ? leida.tasa : null;
}

/** «Tipo de cambio de hoy» o «Tipo de cambio del 19 oct». */
export function rotuloDeTasa(dia: string): string {
  if (dia === todayKey()) return tApuntar.tasaDeHoy;
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  return tApuntar.tasaDel(new Intl.DateTimeFormat(lang(), { day: "numeric", month: "short", timeZone: "UTC" }).format(Date.UTC(y, m - 1, d)));
}

/** Cómo se nombra cada divisa en la tasa: con su símbolo, o con su código si las dos tienen el mismo («1 USD = MXN 18.20»). */
export function nombresEnLaTasa(izq: string, der: string): [string, string] {
  const s = (c: string) => (moneyParts(1, c)?.antes || c).trim();
  return s(izq) === s(der) ? [izq, der] : [s(izq), s(der)];
}

export function CapsulaTasa({
  de,
  a,
  tasa,
  escrita,
  dia,
  onCambio,
}: {
  de: string;
  a: string;
  /** La que se enseña. */
  tasa: number;
  /** La que escribió la persona; `null`: la de `tasa` es la del día o la guardada. */
  escrita: number | null;
  dia: string;
  onCambio: (tasa: number | null) => void;
}) {
  const [texto, setTexto] = useState<string | null>(null);
  const boton = useRef<HTMLButtonElement>(null);
  const campo = useRef<HTMLInputElement>(null);
  /** Se fija al empezar a editar: escribir «0,9» no le da la vuelta a la cápsula a mitad de camino. */
  const [reves, setReves] = useState(false);
  const antes = useRef(escrita);
  const editando = texto !== null;
  const inverso = editando ? reves : alReves(tasa);
  const [izq, der] = inverso ? [a, de] : [de, a];
  const rotulo = rotuloDeTasa(dia);
  const cifra = formatoTasa(inverso ? 1 / tasa : tasa, localeNumeros());
  const [uno, otro] = nombresEnLaTasa(izq, der);
  const linea = `1 ${uno} = ${otro}`;
  useEffect(() => {
    if (editando) campo.current?.select();
  }, [editando]);

  const cerrar = () => {
    setTexto(null);
    window.setTimeout(() => boton.current?.focus(), 0);
  };
  if (!editando) {
    return (
      <button
        ref={boton}
        type="button"
        className="nr-tasa"
        aria-label={`${rotulo}: ${linea} ${cifra}. ${tApuntar.tasaCambiar}`}
        onClick={() => {
          antes.current = escrita;
          setReves(alReves(tasa));
          setTexto(cifra);
        }}
      >
        <span>
          {rotulo}: <b>{`${linea} ${cifra}`}</b>
        </span>
        <Pencil aria-hidden={true} focusable={false} />
      </button>
    );
  }
  return (
    <label className="nr-tasa on">
      <span aria-hidden="true">{linea}</span>
      <input
        ref={campo}
        inputMode="decimal"
        autoComplete="off"
        aria-label={`${rotulo}: ${linea}`}
        value={texto}
        maxLength={20}
        style={{ width: `${Math.max(4, texto.length) + 1}ch` }}
        onChange={(e) => {
          setTexto(e.target.value);
          const n = tasaEscrita(e.target.value);
          if (n !== null) onCambio(reves ? 1 / n : n);
        }}
        onBlur={() => setTexto(null)}
        onKeyDown={(e) => {
          if (e.key !== "Enter" && e.key !== "Escape") return;
          // Intro termina de escribir la tasa, sin guardar el registro; Esc la deja como estaba, sin cerrar la hoja.
          e.preventDefault();
          e.stopPropagation();
          if (e.key === "Escape") onCambio(antes.current);
          cerrar();
        }}
      />
    </label>
  );
}
