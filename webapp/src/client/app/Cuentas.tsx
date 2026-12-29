/**
 * Cuentas (lote 6 de la auditoría del 16-dic-2026): todas, con sus líneas en otra divisa dentro, y debajo las archivadas. Lo
 * que no suma en «Tu saldo hoy» va marcado. Se llega desde «Tus finanzas», en el Panel.
 *
 * Aquí vive también la hoja «¿Por qué este monto?» del Panel: qué cuentas suman en «Tu saldo hoy» y en «Tu dinero hoy», con lo
 * que aporta cada una, y cuáles no y por qué.
 *
 * Los datos los pide `Shell.tsx`, que los comparte con el Panel. El detalle está en `CuentaDetalle.tsx`.
 *
 * En «Solo gastos» cada cuenta enseña lo gastado en el período del Panel en lugar de su saldo, como su tarjeta en el iPhone.
 *
 * Escritura directa, parte 4: «Nueva cuenta», arriba de la lista, abre la hoja de la cuenta (`HojaFormCuenta`); al crearla
 * se vuelve a pedir la lista y se abre su detalle. Editar y archivar viven en el detalle.
 */
import { useState, useSyncExternalStore } from "react";
import { Plus, X } from "lucide-react";
import { texts } from "../i18n";
import { tCuentas as tc } from "../i18n/areas/cuentas";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import type { Cuentas as Data, CuentaVista, GrupoDeCuentas } from "../../worker/lecturas/cuentas";
import { alNavegar, CuentaDetalle, debeTodo, HojaCuenta, HojaFormCuenta, IconoCuenta, Marca, subtituloDe, urlCuenta } from "./CuentaDetalle";
import { money, named } from "./format";
import { Hoja } from "./Hoja";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { nav, type Direccion } from "./navegacion";
import { cifraDeCuenta } from "./panel/cuentas";
import { usePreferencias } from "./preferencias";
import { Desactualizado, NoCargo, rotuloDeLoGastado } from "./Shell";

const t = texts();
const comun = deArea(TEXTOS);

const aprox = (v: boolean) => (v ? "≈ " : "");

/** Lo gastado con la cuenta en cada divisa y, con varias, el total en la principal. Nada mientras no llega. */
function LoGastado({ c, divisa }: { c: GrupoDeCuentas; divisa: string }) {
  const cifra = cifraDeCuenta(c, true);
  if (!cifra) return null;
  return (
    <span className="fila-a">
      {[c, ...c.lineas].map((l) => (
        <Monto key={l.id} importe={l.gastado ?? 0} divisa={l.divisa} className="amt" />
      ))}
      {cifra.total ? <span className="cta-pie amt-s">≈ {money(cifra.importe, divisa)}</span> : null}
    </span>
  );
}

/** `gastadoEn`: en «Solo gastos», el período de lo gastado; el detalle abre en él. */
function FilaCuenta({ c, divisa, abierta, reemplazar, soloGastos, gastadoEn }: { c: GrupoDeCuentas; divisa: string; abierta: boolean; reemplazar: boolean; soloGastos: boolean; gastadoEn: string | null }) {
  const url = urlCuenta(c.id, soloGastos && gastadoEn ? { periodo: gastadoEn } : {});
  const pagar = debeTodo(c);
  const visto = (v: number) => (pagar ? 0 - v : v);
  // En la divisa principal: de una cuenta en otra o de una tarjeta con varias.
  const convertido = c.lineas.length > 0 ? c.total : c.divisa !== divisa ? c.en_principal : null;
  return (
    <a className={`fila fila-btn${c.fuera ? " cta-fuera" : ""}`} href={url} aria-current={abierta ? "true" : undefined} onClick={alNavegar(url, () => nav().ir(url, { reemplazar }))}>
      <IconoCuenta c={c} />
      <span className="fila-t">
        <b>{named(c.nombre)}</b>
        <span>{subtituloDe(c)}</span>
        <Marca c={c} />
      </span>
      {soloGastos ? (
        <LoGastado c={c} divisa={divisa} />
      ) : (
        <span className="fila-a">
          {[c, ...c.lineas].map((l) => (
            <Monto key={l.id} importe={visto(l.saldo)} divisa={l.divisa} className="amt" />
          ))}
          {pagar ? <span className="cta-pie">{tc.porPagar}</span> : null}
          {convertido !== null ? <span className="cta-pie amt-s">≈ {money(visto(convertido), divisa)}</span> : null}
        </span>
      )}
    </a>
  );
}

/** Desde qué ancho el detalle va a la derecha: el de Registros. */
const mq = () => window.matchMedia("(min-width: 1100px)");
const seguirAncho = (f: () => void) => {
  const m = mq();
  m.addEventListener("change", f);
  return () => m.removeEventListener("change", f);
};

export function Cuentas({ dir, data, error, reintentar, refresco }: { dir: Direccion; data: Data | null; error: boolean; reintentar: () => void; refresco: number }) {
  const ancho = useSyncExternalStore(seguirAncho, () => mq().matches);
  const [creando, setCreando] = useState(false);
  const { soloGastos } = usePreferencias();
  const { id } = dir;
  if (!data && id === null) {
    if (error) return <NoCargo onRetry={reintentar} />;
    return (
      <div className="cd" aria-busy="true">
        <div className="skel" style={{ width: "30%" }} />
        <div className="skel" />
        <div className="skel" />
      </div>
    );
  }
  const todas = data?.cuentas ?? [];
  // Con sitio siempre hay una abierta a la derecha: la elegida o la primera.
  const abierta = id ?? (ancho ? (todas[0]?.id ?? null) : null);
  const grupo = (titulo: string | null, lista: GrupoDeCuentas[], pie?: string) =>
    lista.length > 0 ? (
      <section aria-label={titulo ?? tc.cuentas}>
        {titulo ? <h2 className="cta-h2">{titulo}</h2> : null}
        {pie ? <p className="fade small cta-h2p">{pie}</p> : null}
        <div className="filas">
          {lista.map((c) => (
            // Con una ya abierta al lado, la siguiente ocupa su paso: Atrás vuelve a la lista.
            <FilaCuenta key={c.id} c={c} divisa={data!.divisa} abierta={[c, ...c.lineas].some((m) => m.id === abierta)} reemplazar={id !== null} soloGastos={soloGastos} gastadoEn={data!.gastado_en} />
          ))}
        </div>
      </section>
    ) : null;
  const nueva = (
    <div className="cta-nueva">
      <button className="btn-p" type="button" onClick={() => setCreando(true)} disabled={!data}>
        <Plus aria-hidden={true} focusable={false} />
        {tc.form.nueva}
      </button>
    </div>
  );
  const creada = (nuevaId: string) => {
    setCreando(false);
    reintentar();
    const url = urlCuenta(nuevaId);
    nav().ir(url, { reemplazar: id !== null });
  };
  const sinNada = data !== null && todas.length === 0;
  const rotulo = soloGastos && !sinNada ? rotuloDeLoGastado(data) : null;
  const lista = (
    <div className="cta-lista">
      {sinNada ? null : nueva}
      {!data && error ? <NoCargo onRetry={reintentar} /> : null}
      {sinNada ? <Vacio estado="ayuda" titulo={tc.vacioTitulo} texto={tc.vacioTexto} accion={nueva} /> : null}
      {grupo(null, todas.filter((c) => !c.archivada), rotulo ?? undefined)}
      {grupo(tc.archivadas, todas.filter((c) => c.archivada), tc.archivadasPie)}
      {data?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      <p className="fade small">{tc.nota}</p>
    </div>
  );
  return (
    <>
      {data && error ? <Desactualizado onRetry={reintentar} /> : null}
      {ancho && abierta !== null ? (
        <div className="cta-split">
          {lista}
          <aside className="reg-det" aria-label={tc.cuentas}>
            <CuentaDetalle key={abierta} dir={dir} id={abierta} refresco={refresco} alCambiar={reintentar} />
          </aside>
        </div>
      ) : (
        lista
      )}
      {!ancho && id !== null ? <HojaCuenta dir={{ ...dir, id }} refresco={refresco} alCambiar={reintentar} /> : null}
      {creando ? <HojaFormCuenta id={null} divisa={data?.divisa ?? "PEN"} onCerrar={() => setCreando(false)} onGuardado={(nuevaId) => creada(nuevaId)} /> : null}
    </>
  );
}

// ─── «¿Por qué este monto?» ────────────────────────────────────────────────────────────────────────────────────

/** Una cuenta del desglose: lo que aporta en la divisa principal y, debajo, en la suya. */
function Aporte({ c, divisa, nota }: { c: CuentaVista; divisa: string; nota?: string | null }) {
  const otra = c.divisa !== divisa;
  return (
    <div className="det-row">
      <span>
        {named(c.nombre)}
        {nota ? <small>{nota}</small> : null}
      </span>
      <span className="amt-s">
        {c.en_principal === null ? "—" : `${aprox(otra)}${money(c.en_principal, divisa)}`}
        {otra ? <small>{money(c.saldo, c.divisa)}</small> : null}
      </span>
    </div>
  );
}

export function PorQueEsteMonto({ data, error, reintentar, aproximado }: { data: Data | null; error: boolean; reintentar: () => void; aproximado: boolean }) {
  const cerrar = () => nav().cerrar();
  // Con el Panel filtrado por cuentas, la cifra es la de esas cuentas y aquí salen solo ellas.
  const todas = (data?.cuentas.flatMap((c) => [c, ...c.lineas]) ?? []).filter((c) => !data?.filtradas || data.filtradas.includes(c.id));
  const suman = todas.filter((c) => c.fuera === null);
  const fuera = todas.filter((c) => c.fuera !== null);
  const url = urlCuenta(null);
  return (
    <Hoja className="det-sheet cta-hoja" etiqueta={t.app.porQueMonto} onClose={cerrar}>
      <div className="det-h">
        <h2>{tc.saldoYDinero}</h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="cta-cifra">
        <h3>{t.app.saldoHoy}</h3>
        {data ? (
          <span className="amt">
            {aprox(data.saldo.aproximado)}
            <Monto importe={data.saldo.importe} divisa={data.divisa} />
          </span>
        ) : null}
        <p>{t.app.saldoExplica}</p>
      </div>
      {data?.dinero ? (
        <div className="cta-cifra">
          <h3>{tc.dineroHoy}</h3>
          <span className="amt">
            {aprox(data.dinero.aproximado)}
            <Monto importe={data.dinero.importe} divisa={data.divisa} />
          </span>
          <p>{tc.dineroExplica}</p>
        </div>
      ) : null}
      {!data ? (
        error ? (
          <NoCargo onRetry={reintentar} />
        ) : (
          <div aria-busy="true">
            <div className="skel" />
            <div className="skel" style={{ width: "70%" }} />
          </div>
        )
      ) : (
        <>
          <section className="cta-sec">
            <h3>{tc.queSuma}</h3>
            <div className="det-list">
              {suman.map((c) => (
                <Aporte key={c.id} c={c} divisa={data.divisa} nota={data.dinero && !c.dinero ? tc.noEsDinero : null} />
              ))}
              <div className="det-row cta-total">
                <span>{t.app.saldoHoy}</span>
                <span className="amt-s">
                  {aprox(data.saldo.aproximado)}
                  {money(data.saldo.importe, data.divisa)}
                </span>
              </div>
            </div>
          </section>
          {fuera.length > 0 ? (
            <section className="cta-sec">
              <h3>{tc.noSuman}</h3>
              <div className="det-list">
                {fuera.map((c) => (
                  <Aporte key={c.id} c={c} divisa={data.divisa} nota={c.fuera === "archivada" ? tc.archivada : tc.excluida} />
                ))}
              </div>
            </section>
          ) : null}
          {aproximado || data.saldo.aproximado ? <p className="note-y">{t.app.aproximado}</p> : null}
          {suman.some((c) => c.en_principal === null) ? <p className="note-y">{comun.saldoSinConvertir}</p> : null}
          <p className="fade small">{tc.elegir}</p>
        </>
      )}
      <a className="btn-s cta-ver" href={url} onClick={alNavegar(url)}>
        {tc.verTodas}
      </a>
    </Hoja>
  );
}
