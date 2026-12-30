/**
 * Elegir tus monedas en Ajustes (YAL-859), como en «Moneda y tipo de cambio» del iPhone:
 *
 * - **La principal** (`CurrencyPickerSheet` y `CurrencyChangeConfirmSheet`): la lista con buscador y, al tocar otra, qué va a
 *   pasar antes de cambiarla: tu saldo de hoy en las dos monedas y sus cuatro efectos.
 * - **Las secundarias** (`SecondaryCurrencyPickerSheet`): hasta dos. Aquí se guardan con un botón, no a cada toque.
 *
 * El saldo de la vista previa es «Tu saldo hoy» (`/api/cuentas`) al cambio de hoy, y lleva «≈»: es una referencia, porque después
 * cada registro se convierte con la tasa de su día. Con «Solo gastos» no sale.
 */
import { useEffect, useId, useMemo, useState } from "react";
import { ArrowRight, Check, CircleCheck, Lock, Undo2, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { tCuentaYala as ty } from "../i18n/areas/cuenta-yala";
import { tDivisas as td } from "../i18n/areas/divisas";
import type { Cuentas } from "../../worker/lecturas/cuentas";
import type { Divisas, Tasa } from "../../worker/lecturas/divisas";
import { DIVISAS, divisaSugerida, nombreDivisa } from "./alta";
import { getJson, motivoDeEscritura, postJson } from "./api";
import { textoDeFallo } from "./formulario";
import { Hoja } from "./Hoja";
import { Monto } from "./Monto";
import { prefs } from "./preferencias";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

/** Las que se pueden elegir de secundarias (`SecondaryCurrencyPickerSheet.maxSelections`). */
export const MAX_SECUNDARIAS = 2;

/** Sin tildes ni mayúsculas, para buscar («guarani» encuentra «guaraní»). */
const plano = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();

/** Las recomendadas de la app: la de tu región y dólares, euros y libras, sin repetir. */
export function recomendadas(region: string = divisaSugerida()): string[] {
  return [...new Set([region, "USD", "EUR", "GBP"])];
}

/** Cuánto es el saldo en otra moneda al cambio de hoy. `null` si no hay tasa: entonces no se enseña. */
export function saldoEn(saldo: number, tasas: readonly Tasa[], nueva: string): number | null {
  const tasa = tasas.find((x) => x.divisa === nueva)?.tasa;
  return tasa && tasa > 0 ? saldo / tasa : null;
}

/** La lista con buscador: las elegidas o recomendadas arriba y las demás por nombre. */
function ListaDeMonedas({ grupos, elegida, onElegir, apagada, varias }: {
  grupos: readonly { titulo: string; codigos: readonly string[] }[];
  elegida: (c: string) => boolean;
  onElegir: (c: string) => void;
  apagada?: (c: string) => boolean;
  varias?: boolean;
}) {
  const [q, setQ] = useState("");
  const aguja = plano(q.trim());
  const visibles = grupos
    .map((g) => ({ ...g, filas: g.codigos.map((c) => ({ c, nombre: nombreDivisa(c) })).filter((x) => !aguja || plano(x.c).includes(aguja) || plano(x.nombre).includes(aguja)) }))
    .filter((g) => g.filas.length > 0);
  return (
    <>
      <input className="dv-buscar" type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder={td.buscar} aria-label={td.buscar} />
      {visibles.length === 0 ? <p className="empty">{td.sinCoincidencias}</p> : null}
      {visibles.map((g) => (
        <section className="dv-grupo" key={g.titulo} aria-label={g.titulo}>
          <h3 className="aj-h">{g.titulo}</h3>
          <ul className="aj-grupo dv-lista">
            {g.filas.map(({ c, nombre }) => (
              <li key={c}>
                <button type="button" className="aj-fila dv-abrir dv-elegir" aria-pressed={elegida(c)} disabled={apagada?.(c)} onClick={() => onElegir(c)}>
                  <span className="dv-cod" aria-hidden="true">
                    {c}
                  </span>
                  <span className="aj-t">
                    <b>{nombre}</b>
                    {!varias && elegida(c) ? <span>{ty.actual}</span> : null}
                  </span>
                  {elegida(c) ? <Check className="dv-ok" {...I} /> : null}
                </button>
              </li>
            ))}
          </ul>
        </section>
      ))}
    </>
  );
}

const porNombre = (codigos: readonly string[]) => [...codigos].sort((a, b) => nombreDivisa(a).localeCompare(nombreDivisa(b), locale()));

/** `onListo`: se guardó, y la web vuelve a pedir lo que depende de la moneda. */
export function HojaPrincipal({ d, onClose, onListo }: { d: Divisas; onClose: () => void; onListo: () => Promise<void> }) {
  const titulo = useId();
  const [nueva, setNueva] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const primeras = useMemo(() => recomendadas(), []);
  const resto = useMemo(() => porNombre(DIVISAS.filter((c) => !primeras.includes(c))), [primeras]);

  const cambiar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await postJson("/api/divisas/guardar", { principal: nueva });
      await onListo();
      onClose();
    } catch (err) {
      setError(motivoDeEscritura(err) === "otro" ? ty.monFallo(d.principal) : textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja etiquetadaPor={titulo} onClose={onClose} className="dv-hoja">
      <header className="dv-cab">
        <h2 id={titulo}>{nueva ? ty.monTitulo(nombreDivisa(nueva)) : td.principal}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </header>
      {nueva ? (
        <>
          <AntesYDespues d={d} nueva={nueva} />
          <EfectosDelCambio de={d.principal} a={nueva} />
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" disabled={ocupado} onClick={() => (setError(null), setNueva(null))}>
              {t.app.cancelar}
            </button>
            <button className="btn-p" type="button" disabled={ocupado} autoFocus onClick={() => void cambiar()}>
              {ty.monConfirmar(nueva)}
            </button>
          </div>
        </>
      ) : (
        <ListaDeMonedas
          grupos={[
            { titulo: ty.recomendadas, codigos: primeras },
            { titulo: td.todas, codigos: resto },
          ]}
          elegida={(c) => c === d.principal}
          onElegir={(c) => (c === d.principal ? onClose() : setNueva(c))}
        />
      )}
    </Hoja>
  );
}

/** Tu saldo de hoy en las dos monedas. Sin saldo que leer, o con «Solo gastos», no sale. */
function AntesYDespues({ d, nueva }: { d: Divisas; nueva: string }) {
  const [saldo, setSaldo] = useState<number | null>(null);
  const oculto = prefs().soloGastos;
  useEffect(() => {
    if (oculto) return;
    let vivo = true;
    getJson<Cuentas>("/api/cuentas").then(
      // Si entretanto cambió la moneda, el saldo ya no está en la que dice la hoja.
      (c) => vivo && c.divisa === d.principal && setSaldo(c.saldo.importe),
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, [oculto, d.principal]);
  const despues = saldo === null ? null : saldoEn(saldo, d.tasas, nueva);
  if (saldo === null || despues === null) return null;
  return (
    <div className="dv-cambio">
      <p>
        <span>{ty.monHoy}</span>
        <Monto importe={saldo} divisa={d.principal} tam="media" className="amt" />
      </p>
      <ArrowRight {...I} />
      <p>
        <span>{ty.monEn(nueva)}</span>
        <span className="amt">
          ≈ <Monto importe={despues} divisa={nueva} tam="media" />
        </span>
      </p>
    </div>
  );
}

export function EfectosDelCambio({ de, a }: { de: string; a: string }) {
  return (
    <ul className="dv-efectos">
      <li>
        <CircleCheck {...I} /> {ty.monTotales(a)}
      </li>
      <li>
        <CircleCheck {...I} /> {ty.monTasas}
      </li>
      <li>
        <Lock {...I} /> {ty.monRegistros}
      </li>
      <li>
        <Undo2 {...I} /> {ty.monVolver(de)}
      </li>
    </ul>
  );
}

export function HojaSecundarias({ d, onClose, onListo }: { d: Divisas; onClose: () => void; onListo: () => Promise<void> }) {
  const titulo = useId();
  const [elegidas, setElegidas] = useState<readonly string[]>(d.secundarias);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const primeras = useMemo(() => [...new Set([...d.secundarias, ...recomendadas()])].filter((c) => c !== d.principal), [d]);
  const resto = useMemo(() => porNombre(DIVISAS.filter((c) => c !== d.principal && !primeras.includes(c))), [d, primeras]);
  const lleno = elegidas.length >= MAX_SECUNDARIAS;
  const igual = elegidas.join() === d.secundarias.join();

  const guardar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await postJson("/api/divisas/guardar", { secundarias: elegidas });
      await onListo();
      onClose();
    } catch (err) {
      setError(motivoDeEscritura(err) === "apagada" ? `${ty.secApagada} ${td.rutaAjustes}` : textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja etiquetadaPor={titulo} onClose={onClose} className="dv-hoja">
      <header className="dv-cab">
        <h2 id={titulo}>{td.secundarias}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </header>
      <p className="dv-intro" role="status">
        {lleno ? ty.lleno : ty.limite}
      </p>
      <ListaDeMonedas
        varias
        grupos={[
          { titulo: ty.recomendadas, codigos: primeras },
          { titulo: td.todas, codigos: resto },
        ]}
        elegida={(c) => elegidas.includes(c)}
        apagada={(c) => lleno && !elegidas.includes(c)}
        onElegir={(c) => setElegidas((x) => (x.includes(c) ? x.filter((y) => y !== c) : [...x, c]))}
      />
      <div className="dv-guardar">
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" disabled={ocupado} onClick={onClose}>
            {t.app.cancelar}
          </button>
          <button className="btn-p" type="button" disabled={ocupado || igual} onClick={() => void guardar()}>
            {t.app.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
