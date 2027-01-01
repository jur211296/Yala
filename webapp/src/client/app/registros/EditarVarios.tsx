/**
 * «Editar N registros» (`BulkEditSheet` de la app): se elige primero qué cambia —cuenta, categoría, etiquetas, nota o monto— y
 * se aplica todo junto. Cada campo dice qué tienen hoy los elegidos; abajo, lo que va a cambiar, que se puede descartar línea a
 * línea, y por qué no se puede si alguno no lo admite. Es todo o nada.
 */
import { NOTA_MAX } from "../../../worker/topes";
import { useEffect, useState } from "react";
import { Check, ChevronDown, CreditCard, TriangleAlert, X } from "lucide-react";
import { texts } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { editarVarios, verVarios, type CambiosDeVarios, type Cuenta, type LoElegido, type OpcionesRegistros, type ParaDeshacer } from "../api";
import { SelectorCategoria } from "../apuntar/SelectorCategoria";
import { moneyCompleto, moneyParts } from "../format";
import { Hoja } from "../Hoja";
import { importeDeLaCuenta } from "../importe";
import { monedaDelMonto, pendientes, porQueNo, textoDeFalloEnLote } from "./seleccion";
import { AvisoDeConservan } from "./MiParteGasto";
import "../apuntar/apuntar.css";

const t = texts();

export function EditarVarios({
  ids,
  cuentas,
  opciones,
  onClose,
  onHecho,
}: {
  ids: readonly string[];
  cuentas: Cuenta[];
  /** Las categorías y las etiquetas; `null`: aún no llegaron. */
  opciones: OpcionesRegistros | null;
  onClose: () => void;
  /** `categoria`: el nombre, si fue lo único que cambió. */
  onHecho: (r: { cambiados: number; deshacer: ParaDeshacer; categoria: string | null }) => void;
}) {
  const [e, setE] = useState<LoElegido | null>(null);
  const [fallo, setFallo] = useState<string | null>(null);
  const [intento, setIntento] = useState(0);
  const [cuenta, setCuenta] = useState("");
  const [subcategoria, setSubcategoria] = useState("");
  const [poner, setPoner] = useState<string[]>([]);
  const [quitar, setQuitar] = useState<string[]>([]);
  /** `null`: no se toca; «»: se borra la de todos. */
  const [nota, setNota] = useState<string | null>(null);
  const [monto, setMonto] = useState("");
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  useEffect(() => {
    let vigente = true;
    setFallo(null);
    verVarios(ids).then(
      (r) => vigente && setE(r),
      (err: unknown) => vigente && setFallo(textoDeFalloEnLote(err)),
    );
    return () => {
      vigente = false;
    };
  }, [ids, intento]);

  const cabecera = (
    <div className="nr-h">
      <h2 id="varios-t">{tv.editarN(ids.length)}</h2>
      <button className="ib" type="button" onClick={onClose} aria-label={t.app.cancelar}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );
  if (!e || !opciones) {
    return (
      <Hoja className="nr" etiquetadaPor="varios-t" onClose={onClose}>
        {cabecera}
        {fallo ? (
          <p className="err" role="alert">
            {fallo}{" "}
            <button className="btn-s" type="button" onClick={() => setIntento((n) => n + 1)}>
              {t.app.reintentar}
            </button>
          </p>
        ) : (
          <div aria-busy="true">
            <div className="skel" style={{ width: "40%" }} />
            <div className="skel" />
            <div className="skel" style={{ width: "70%" }} />
          </div>
        )}
      </Hoja>
    );
  }

  const laCuenta = cuentas.find((c) => c.id === cuenta);
  const divisaNueva = laCuenta?.divisa ?? null;
  const moneda = monedaDelMonto(e, divisaNueva);
  const importe = moneda && monto.trim() ? importeDeLaCuenta(monto) : null;
  const cambios = pendientes({ cuenta, subcategoria, poner, quitar, ...(nota !== null ? { nota } : {}), ...(importe !== null ? { monto: importe } : {}) });
  const bloqueo = cambios ? porQueNo(e, cambios, divisaNueva) : null;
  const montoMal = moneda !== null && monto.trim() !== "" && importe === null;

  const grupos = opciones.categorias.filter((c) => !c.oculta && (e.lado === null || c.es_ingreso === (e.lado === "ingreso")) && c.subcategorias.some((x) => !x.oculta));
  const subs = new Map(opciones.categorias.flatMap((c) => c.subcategorias.map((x) => [x.id, x.nombre] as const)));
  const nombreDeCuenta = (id: string | null) => opciones.cuentas.find((c) => c.id === id)?.nombre ?? cuentas.find((c) => c.id === id)?.nombre ?? t.app.sinCuenta;
  const etiqueta = (id: string) => opciones.etiquetas.find((x) => x.id === id)?.nombre ?? "";
  const ahora = (distintos: (string | null)[], nombre: (id: string | null) => string, varios: (n: number) => string) => tv.ahora(distintos.length === 1 ? nombre(distintos[0]!) : varios(distintos.length));

  /** Una etiqueta que tienen todos se quita; una de algunos se pone a todos y después se quita; las demás se ponen. */
  const tocar = (id: string, deTodas: boolean, deAlgunas: boolean) => {
    const enPoner = poner.includes(id);
    const enQuitar = quitar.includes(id);
    setPoner(poner.filter((x) => x !== id).concat(!deTodas && !enPoner && !enQuitar ? [id] : []));
    setQuitar(quitar.filter((x) => x !== id).concat((deTodas && !enQuitar) || (deAlgunas && enPoner) ? [id] : []));
  };
  const chips = (titulo: string, lista: string[], deTodas: boolean, deAlgunas: boolean) =>
    lista.length > 0 ? (
      <div className="varios-tags">
        <span className="nr-pista">{titulo}</span>
        <div className="nr-sug" role="group" aria-label={titulo}>
          {lista.map((id) => (
            <button
              key={id}
              type="button"
              className={`nr-chip${quitar.includes(id) ? " varios-fuera" : ""}`}
              aria-pressed={poner.includes(id) || (deTodas && !quitar.includes(id))}
              onClick={() => tocar(id, deTodas, deAlgunas)}
            >
              {quitar.includes(id) ? "− " : poner.includes(id) ? "+ " : "#"}
              {etiqueta(id)}
            </button>
          ))}
        </div>
      </div>
    ) : null;
  const usadas = new Set([...e.etiquetas.todas, ...e.etiquetas.algunas]);

  const lineas: { k: string; v: string; fuera: () => void; tapa?: boolean }[] = [
    ...(laCuenta ? [{ k: t.app.cuenta, v: laCuenta.nombre, fuera: () => setCuenta("") }] : []),
    ...(subcategoria ? [{ k: t.app.categoria, v: subs.get(subcategoria) ?? "", fuera: () => setSubcategoria("") }] : []),
    ...(poner.length + quitar.length > 0
      ? [{ k: t.app.etiquetas, v: [...poner.map((x) => `+${etiqueta(x)}`), ...quitar.map((x) => `−${etiqueta(x)}`)].join(", "), fuera: () => (setPoner([]), setQuitar([])) }]
      : []),
    ...(nota !== null ? [{ k: t.app.nota, v: nota.trim() || tv.sinNota, fuera: () => setNota(null) }] : []),
    ...(importe !== null && moneda ? [{ k: t.app.importe, v: moneyCompleto(importe, moneda), fuera: () => setMonto(""), tapa: true }] : []),
  ];

  const aplicar = async () => {
    if (!cambios || bloqueo || montoMal || guardando) return;
    setGuardando(true);
    setError(null);
    try {
      const r = await editarVarios(ids, cambios);
      onHecho({ ...r, categoria: Object.keys(cambios).join() === "subcategoria" ? (subs.get(subcategoria) ?? null) : null });
    } catch (err) {
      setError(textoDeFalloEnLote(err));
      setGuardando(false);
    }
  };

  return (
    <Hoja className="nr varios" etiquetadaPor="varios-t" onClose={onClose} onSubmit={() => void aplicar()}>
      {cabecera}
      <div className="nr-campo">
        <span className="nr-l">{t.app.cuenta}</span>
        <div className="nr-sug">
          <label className={`cap-sel${cuenta ? " on" : ""}`}>
            <CreditCard aria-hidden={true} focusable={false} />
            <select aria-label={t.app.cuenta} value={cuenta} onChange={(x) => setCuenta(x.target.value)}>
              <option value="">{t.app.cuenta}</option>
              {cuentas
                .filter((c) => !c.archivada)
                .map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.nombre} · {c.divisa}
                  </option>
                ))}
            </select>
            <ChevronDown aria-hidden={true} focusable={false} />
          </label>
        </div>
        <span className="nr-pista">{ahora(e.cuentas, nombreDeCuenta, tv.cuentasDistintas)}</span>
      </div>

      <div className="nr-campo">
        <span className="nr-l">{t.app.categoria}</span>
        <div className="nr-sug">
          <SelectorCategoria grupos={grupos} valor={subcategoria} onCambio={setSubcategoria} deshabilitado={false} />
        </div>
        <span className="nr-pista">{ahora(e.subcategorias, (id) => (id ? (subs.get(id) ?? "") : t.app.sinCategoria), tv.categoriasDistintas)}</span>
        <AvisoDeConservan ids={ids} visible={subcategoria !== ""} />
      </div>

      <div className="nr-campo">
        <span className="nr-l">{t.app.etiquetas}</span>
        {opciones.etiquetas.length === 0 ? <span className="nr-pista">{tv.sinEtiquetas}</span> : null}
        {chips(tv.enTodas, e.etiquetas.todas, true, false)}
        {chips(tv.enAlgunas, e.etiquetas.algunas, false, true)}
        {chips(
          tv.disponibles,
          opciones.etiquetas.map((x) => x.id).filter((id) => !usadas.has(id)),
          false,
          false,
        )}
      </div>

      <div className="nr-campo">
        <span className="nr-l">{t.app.nota}</span>
        <input className="nr-desc" aria-label={t.app.nota} value={nota ?? ""} maxLength={NOTA_MAX} autoComplete="off" onChange={(x) => setNota(x.target.value === "" ? null : x.target.value)} />
        <div className="nr-sug">
          <button type="button" className="nr-chip" aria-pressed={nota === ""} onClick={() => setNota(nota === "" ? null : "")}>
            {tv.sinNota}
          </button>
        </div>
        <span className="nr-pista">{tv.ahora(e.nota.igual ? (e.nota.valor ?? tv.sinNota) : tv.notasDistintas)}</span>
      </div>

      <div className="nr-campo">
        <span className="nr-l">{t.app.importe}</span>
        {moneda ? (
          <>
            <label className="varios-monto nr-tapa">
              <span aria-hidden="true">{(moneyParts(1, moneda)?.antes || moneda).trim()}</span>
              <input inputMode="decimal" autoComplete="off" placeholder="0.00" aria-label={`${t.app.importe} (${moneda})`} aria-invalid={montoMal} value={monto} maxLength={40} onChange={(x) => setMonto(x.target.value)} />
            </label>
            <span className="nr-pista nr-tapa">{importe !== null ? tv.quedaranEn(e.n, moneyCompleto(importe, moneda)) : tv.ahora(e.monto !== null ? moneyCompleto(e.monto, e.divisas[0]) : tv.montosDistintos)}</span>
          </>
        ) : (
          <span className="nr-pista">{tv.monedasDistintas}</span>
        )}
      </div>

      {lineas.length > 0 ? (
        <div className="varios-res" role="status">
          <b>{tv.vasACambiar(e.n)}</b>
          <ul>
            {lineas.map((l) => (
              <li key={l.k}>
                <span>
                  {l.k} → <span className={l.tapa ? "nr-tapa" : undefined}>{l.v}</span>
                </span>
                <button className="ib" type="button" onClick={l.fuera} aria-label={`${tv.descartarCambio}: ${l.k}`}>
                  <X aria-hidden={true} focusable={false} />
                </button>
              </li>
            ))}
          </ul>
          {divisaNueva && e.divisas.some((d) => d !== divisaNueva) && !bloqueo ? <p className="nr-pista">{tv.avisoMoneda}</p> : null}
        </div>
      ) : null}
      {bloqueo ? (
        <p className="varios-no" role="alert">
          <TriangleAlert aria-hidden={true} focusable={false} />
          <span>
            <b>{tv.noSePuede}.</b> {tv.bloqueos[bloqueo]}
          </span>
        </p>
      ) : null}
      {montoMal || error ? (
        <p className="err" role="alert">
          {error ?? t.grp.errores.importe}
        </p>
      ) : null}
      <div className="nr-botones">
        <button className="btn-p nr-enviar" type="submit" disabled={!cambios || bloqueo !== null || montoMal || guardando}>
          <Check aria-hidden={true} focusable={false} />
          {guardando ? tApuntar.guardando : tv.aplicar(e.n)}
        </button>
      </div>
    </Hoja>
  );
}
