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
 * YAL-869, como Ajustes › Cuentas de la app: arriba, cuántas activas y cuánto suman; el orden es el de la persona y «Ordenar» lo cambia
 * con flechas; las que Yala crea para tus grupos van en «Sistema», solo para ver; y en Archivadas se eligen varias para desarchivarlas,
 * con «Deshacer». En «¿Por qué este monto?», un interruptor por cuenta dice cuáles suman en «Tu dinero hoy».
 *
 * Escritura directa, parte 4: «Nueva cuenta», arriba de la lista, abre las preguntas (`tarjeta/NuevaCuenta.tsx`); al crearla
 * se vuelve a pedir la lista y se abre su detalle. Editar y archivar viven en el detalle.
 */
import { useEffect, useMemo, useState, useSyncExternalStore, type ReactNode } from "react";
import { ArrowDown, ArrowUp, ArrowUpDown, Check, Plus, X } from "lucide-react";
import { texts } from "../i18n";
import { tAjustes } from "../i18n/areas/ajustes";
import { tCuentas as tc } from "../i18n/areas/cuentas";
import { conTexto } from "../i18n/areas/flujo-linea";
import { tTarjetas as tj } from "../i18n/areas/tarjetas";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import type { Cuentas as Data, CuentaVista, GrupoDeCuentas } from "../../worker/lecturas/cuentas";
import { archivarCuentas, motivoDeEscritura, ordenarCuentas, sumarEnTuDinero } from "./api";
import { alNavegar, CuentaDetalle, debeTodo, HojaCuenta, IconoCuenta, Marca, subtituloDe, urlCuenta } from "./CuentaDetalle";
import { money, named } from "./format";
import { Campos, Interruptor, textoDeFallo } from "./formulario";
import { Hoja } from "./Hoja";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { nav, type Direccion } from "./navegacion";
import { cifraDeCuenta } from "./panel/cuentas";
import { limiteAlGuardar, LimiteDelPlan } from "./PlanGratis/LimiteDelPlan";
import { LIMITE_CUENTAS } from "./planGratis";
import { usePreferencias } from "./preferencias";
import { Desactualizado, NoCargo, rotuloDeLoGastado } from "./Shell";
import { NuevaCuenta } from "./tarjeta/NuevaCuenta";
import "./registros/elegir.css";

const t = texts();
const comun = deArea(TEXTOS);
const ed = tAjustes.edicion;
const I = { "aria-hidden": true, focusable: false } as const;
/** Lo que dura «Deshacer», como en la app. */
const DESHACER_MS = 6000;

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
function FilaCuenta({ c, divisa, abierta, reemplazar, soloGastos, gastadoEn, eleccion, quieta }: { c: GrupoDeCuentas; divisa: string; abierta: boolean; reemplazar: boolean; soloGastos: boolean; gastadoEn: string | null; /** Al elegir varias: tocarla la marca. */ eleccion?: { marcada: boolean; onMarcar: () => void }; /** Al ordenar: no abre nada. */ quieta?: boolean }) {
  const url = urlCuenta(c.id, soloGastos && gastadoEn ? { periodo: gastadoEn } : {});
  const pagar = debeTodo(c);
  const visto = (v: number) => (pagar ? 0 - v : v);
  // En la divisa principal: de una cuenta en otra o de una tarjeta con varias.
  const convertido = c.lineas.length > 0 ? c.total : c.divisa !== divisa ? c.en_principal : null;
  const clase = `fila${c.fuera ? " cta-fuera" : ""}`;
  const dentro = (
    <>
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
    </>
  );
  if (quieta) return <div className={clase}>{dentro}</div>;
  if (eleccion) {
    return (
      <button type="button" role="checkbox" aria-checked={eleccion.marcada} className={`${clase} fila-btn`} onClick={eleccion.onMarcar}>
        <span className={`eleg-casilla${eleccion.marcada ? " on" : ""}`}>{eleccion.marcada ? <Check {...I} size={14} strokeWidth={3} /> : null}</span>
        {dentro}
      </button>
    );
  }
  return (
    <a className={`${clase} fila-btn`} href={url} aria-current={abierta ? "true" : undefined} onClick={alNavegar(url, () => nav().ir(url, { reemplazar }))}>
      {dentro}
    </a>
  );
}

/** «5 activas · S/ 12,480.00 en total» (`CuentasCabecera24`). En «Solo gastos» no hay saldos: solo cuántas. */
function Cabecera({ data, soloGastos, children }: { data: Data; soloGastos: boolean; children: ReactNode }) {
  const { cuantas, importe, aproximado } = data.activas;
  return (
    <div className="cta-resumen">
      {cuantas > 0 ? (
        <p>
          {cuantas === 1 ? tj.lista.activasUna : conTexto(tj.lista.activasVarias, cuantas)}
          {soloGastos ? null : (
            <span className="amt">
              {aprox(aproximado)}
              <Monto importe={importe} divisa={data.divisa} tam="media" /> <small>{tj.lista.enTotal}</small>
            </span>
          )}
        </p>
      ) : (
        <span />
      )}
      {children}
    </div>
  );
}

const conLineas = (c: GrupoDeCuentas) => [c.id, ...c.lineas.map((l) => l.id)];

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
  const [ordenando, setOrdenando] = useState(false);
  /** El orden recién cambiado, hasta que llega una lectura nueva. */
  const [orden, setOrden] = useState<readonly string[] | null>(null);
  /** Las archivadas elegidas; `null`, no se está eligiendo. */
  const [elegidas, setElegidas] = useState<ReadonlySet<string> | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [lleno, setLleno] = useState(false);
  const [aviso, setAviso] = useState<{ texto: string; error?: boolean; deshacer?: string[] } | null>(null);
  useEffect(() => setOrden(null), [data]);
  useEffect(() => {
    if (!aviso || aviso.error) return;
    const reloj = setTimeout(() => setAviso(null), DESHACER_MS);
    return () => clearTimeout(reloj);
  }, [aviso]);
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
  const activas = todas.filter((c) => !c.archivada && !c.sistema);
  const tuyas = orden ? orden.flatMap((x) => activas.find((c) => c.id === x) ?? []).concat(activas.filter((c) => !orden.includes(c.id))) : activas;
  const archivadas = todas.filter((c) => c.archivada);
  // Las de tus grupos que archivó Yala no se sacan a mano.
  const elegibles = archivadas.filter((c) => !c.sistema);
  const fallo = (err: unknown) => {
    setAviso({ texto: motivoDeEscritura(err) === "conflicto" ? tc.eliminar.cambio : textoDeFallo(err, {}), error: true });
    setOrden(null);
    reintentar();
  };
  const mover = (i: number, paso: -1 | 1) => {
    const ids = tuyas.map((c) => c.id);
    [ids[i], ids[i + paso]] = [ids[i + paso]!, ids[i]!];
    setOrden(ids);
    ordenarCuentas(ids).then(() => setAviso({ texto: ed.ordenGuardado }), fallo);
  };
  const terminarDeOrdenar = () => {
    setOrdenando(false);
    // El Panel y la barra lateral también lo siguen.
    if (orden) reintentar();
  };
  const desarchivar = async () => {
    const suyas = elegibles.filter((c) => elegidas?.has(c.id));
    if (suyas.length === 0 || ocupado) return;
    setOcupado(true);
    try {
      const ids = suyas.flatMap(conLineas);
      await archivarCuentas(ids, false);
      setElegidas(null);
      setAviso({ texto: suyas.length === 1 ? tj.lista.vueltaUna : conTexto(tj.lista.vueltaVarias, suyas.length), deshacer: ids });
      reintentar();
    } catch (err) {
      if (limiteAlGuardar(err)) setLleno(true);
      else fallo(err);
    } finally {
      setOcupado(false);
    }
  };
  const deshacer = (ids: string[]) => {
    setAviso(null);
    archivarCuentas(ids, true).then(reintentar, fallo);
  };
  // Con sitio siempre hay una abierta a la derecha: la elegida o la primera.
  const abierta = id ?? (ancho ? (todas[0]?.id ?? null) : null);
  const grupo = (titulo: string | null, lista: GrupoDeCuentas[], pie?: string, extra?: { boton?: ReactNode; barra?: ReactNode; elegir?: boolean }) =>
    lista.length > 0 ? (
      <section aria-label={titulo ?? tc.cuentas}>
        {titulo ? (
          <div className="cta-h2f">
            <h2 className="cta-h2">{titulo}</h2>
            {extra?.boton}
          </div>
        ) : null}
        {extra?.barra}
        {pie ? <p className="fade small cta-h2p">{pie}</p> : null}
        <div className="filas">
          {lista.map((c) => (
            // Con una ya abierta al lado, la siguiente ocupa su paso: Atrás vuelve a la lista.
            <FilaCuenta key={c.id} c={c} divisa={data!.divisa} abierta={[c, ...c.lineas].some((m) => m.id === abierta)} reemplazar={id !== null} soloGastos={soloGastos} gastadoEn={data!.gastado_en} eleccion={extra?.elegir && elegidas && !c.sistema ? { marcada: elegidas.has(c.id), onMarcar: () => setElegidas((s) => { const n = new Set(s); if (!n.delete(c.id)) n.add(c.id); return n; }) } : undefined} />
          ))}
        </div>
      </section>
    ) : null;
  const nueva = (
    <div className="cta-nueva">
      {tuyas.length > 1 || ordenando ? (
        <button className="btn-s" type="button" aria-pressed={ordenando} onClick={() => (ordenando ? terminarDeOrdenar() : setOrdenando(true))}>
          {ordenando ? <Check {...I} /> : <ArrowUpDown {...I} />}
          {ordenando ? ed.listo : ed.ordenar}
        </button>
      ) : null}
      {ordenando ? null : (
        <button className="btn-p" type="button" onClick={() => setCreando(true)} disabled={!data}>
          <Plus {...I} />
          {tc.form.nueva}
        </button>
      )}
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
      {sinNada ? null : data ? (
        <Cabecera data={data} soloGastos={soloGastos}>
          {nueva}
        </Cabecera>
      ) : (
        nueva
      )}
      {aviso && !aviso.deshacer ? (
        <p className={aviso.error ? "fm-error" : "cta-aviso"} role={aviso.error ? "alert" : "status"}>
          {aviso.texto}
        </p>
      ) : null}
      {!data && error ? <NoCargo onRetry={reintentar} /> : null}
      {sinNada ? <Vacio estado="ayuda" titulo={tc.vacioTitulo} texto={tc.vacioTexto} accion={nueva} /> : null}
      {ordenando ? (
        <section aria-label={tc.cuentas}>
          <p className="fade small cta-h2p">{tj.lista.ordenNota}</p>
          <div className="filas">
            {tuyas.map((c, i) => (
              <div className="cta-orden" key={c.id}>
                <FilaCuenta c={c} divisa={data!.divisa} abierta={false} reemplazar={false} soloGastos={soloGastos} gastadoEn={null} quieta />
                <button className="ib" type="button" disabled={i === 0} onClick={() => mover(i, -1)} aria-label={`${ed.subir}: ${named(c.nombre)}`}>
                  <ArrowUp {...I} />
                </button>
                <button className="ib" type="button" disabled={i === tuyas.length - 1} onClick={() => mover(i, 1)} aria-label={`${ed.bajar}: ${named(c.nombre)}`}>
                  <ArrowDown {...I} />
                </button>
              </div>
            ))}
          </div>
        </section>
      ) : (
        <>
          {grupo(null, tuyas, rotulo ?? undefined)}
          {grupo(tj.lista.sistema, todas.filter((c) => !c.archivada && c.sistema), tc.form.deSistema)}
          {grupo(tc.archivadas, archivadas, tc.archivadasPie, {
            elegir: true,
            boton:
              elegibles.length > 0 ? (
                <button className="tj-enlace" type="button" onClick={() => setElegidas(elegidas ? null : new Set())}>
                  {elegidas ? tc.form.cancelar : tj.lista.seleccionar}
                </button>
              ) : null,
            barra: elegidas ? (
              <div className="cta-barra-e" role="toolbar" aria-label={tj.lista.seleccionar}>
                <span role="status">{elegidas.size === 1 ? tj.lista.elegidaUna : conTexto(tj.lista.elegidasVarias, elegidas.size)}</span>
                <button className="btn-s" type="button" onClick={() => setElegidas(new Set(elegibles.map((c) => c.id)))}>
                  {tj.lista.todas}
                </button>
                <button className="btn-p" type="button" disabled={elegidas.size === 0 || ocupado} aria-busy={ocupado} onClick={() => void desarchivar()}>
                  {tj.lista.desarchivar}
                </button>
              </div>
            ) : null,
          })}
          {lleno ? <LimiteDelPlan que="cuentas" hay={LIMITE_CUENTAS} onCerrar={() => setLleno(false)} /> : null}
        </>
      )}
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
      {creando ? <NuevaCuenta divisa={data?.divisa ?? "PEN"} usados={todas.flatMap((c) => [c.nombre, ...c.lineas.map((l) => l.nombre)])} onCerrar={() => setCreando(false)} onGuardado={(nuevaId) => creada(nuevaId)} /> : null}
      {aviso?.deshacer ? (
        <div className="toast eleg-aviso" role="status">
          <span>{aviso.texto}</span>
          <button className="btn-s" type="button" onClick={() => deshacer(aviso.deshacer!)}>
            {tj.lista.deshacer}
          </button>
        </div>
      ) : null}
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

/** Qué cuentas suman en «Tu dinero hoy» (`PanelMoneyAccountsList`): un interruptor por cuenta; una tarjeta lleva el suyo para todas sus divisas. */
function EnTuDinero({ grupos, onCambio }: { grupos: readonly GrupoDeCuentas[]; onCambio: () => void }) {
  /** Lo que se acaba de tocar, hasta que llega una lectura nueva. */
  const [puesto, setPuesto] = useState<Readonly<Record<string, boolean>>>({});
  const [error, setError] = useState<string | null>(null);
  useEffect(() => setPuesto({}), [grupos]);
  const poner = (c: GrupoDeCuentas, suma: boolean) => {
    setPuesto((p) => ({ ...p, [c.id]: suma }));
    setError(null);
    sumarEnTuDinero(c.id, suma).then(onCambio, (err: unknown) => {
      setPuesto((p) => ({ ...p, [c.id]: !suma }));
      setError(motivoDeEscritura(err) === "conflicto" ? tc.eliminar.cambio : textoDeFallo(err, {}));
    });
  };
  return (
    <section className="cta-sec">
      <h3>{tj.dinero.titulo}</h3>
      <Campos>
        {grupos.map((c) => (
          <Interruptor key={c.id} etiqueta={named(c.nombre)} valor={puesto[c.id] ?? c.dinero} onChange={(v) => poner(c, v)} />
        ))}
      </Campos>
      <p className="fm-nota">{tj.dinero.nota}</p>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </section>
  );
}

/** `alCambiar`: se eligió qué cuentas suman; las cifras de todas partes se vuelven a pedir. */
export function PorQueEsteMonto({ data, error, reintentar, aproximado, alCambiar }: { data: Data | null; error: boolean; reintentar: () => void; aproximado: boolean; alCambiar: () => void }) {
  const cerrar = () => nav().cerrar();
  // Las que suman en el saldo, estén o no en el filtro del Panel. Memorizadas por lectura: un cambio las renueva.
  const grupos = useMemo(() => data?.cuentas.filter((c) => c.fuera === null) ?? [], [data]);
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
          {grupos.length > 0 ? <EnTuDinero grupos={grupos} onCambio={alCambiar} /> : null}
        </>
      )}
      <a className="btn-s cta-ver" href={url} onClick={alNavegar(url)}>
        {tc.verTodas}
      </a>
    </Hoja>
  );
}
