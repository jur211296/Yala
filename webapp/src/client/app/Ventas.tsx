/**
 * Las ventas en cuotas (YAL-855): su fila, su detalle, y las hojas para anotarla, editarla, cobrarla y borrarla. También «Por
 * cobrar · ventas», la sección de Planificados. Como el iPhone (`Yala/App/Views/Planning/VentasEnCuotas24`).
 *
 * Quién compró sale de Grupos (`compradores` en `/api/grupos`): la venta guarda tu grupo de dos con esa persona.
 */
import { useEffect, useId, useRef, useState, type ReactNode } from "react";
import { Check, Pencil, Share, X } from "lucide-react";
import { centimos, fechaDeCuota } from "../../worker/lecturas/cuotasCalculo";
import { montos, type CuotaDeVenta, type Venta, type Ventas } from "../../worker/lecturas/ventasCuotas";
import { texts } from "../i18n";
import { tCuotas as tq, tCuotasEdicion as te, tVender as tv } from "../i18n/areas/cuotas";
import { borrarVenta, cobrarVenta, getJson, guardarVenta, type Comprador } from "./api";
import { Calendario, Datos, dia, diaCorto, FilaCalendario, FilaCuota, mayuscula, mes, nombreDelMes, nota, sinDivisa, Tramos } from "./cuotasPiezas";
import { moneyCompleto, named } from "./format";
import { Campo, Campos, Segmentos, textoDeFallo, useOpciones } from "./formulario";
import { Hoja } from "./Hoja";
import { importeValido } from "./importe";
import { MontoCompleto } from "./Monto";
import { escribirDireccion, nav } from "./navegacion";
import { tramosDeVenta } from "./planes";
import { ultimoPedido } from "./Shell";

const t = texts();

/** Por grupo de dos. `null`: aún no llegan, o no llegaron. */
export type Compradores = ReadonlyMap<string, Comprador> | null;

/** A quién le puedes vender. Solo se pide si hace falta (`si`); si no llega, la venta sale sin nombre. */
export function useCompradores(si: boolean, refresco: number): Compradores {
  const [lista, setLista] = useState<Compradores>(null);
  const [pedir] = useState(ultimoPedido);
  useEffect(() => {
    if (!si) return;
    return pedir(
      getJson<{ personas: { compradores?: Comprador[] } }>("/api/grupos"),
      (r) => setLista(new Map((r.personas.compradores ?? []).map((c) => [c.grupo, c]))),
      () => undefined,
    );
  }, [si, refresco, pedir]);
  return lista;
}

export const conComprador = (v: Ventas | null | undefined) => (v ? [...v.por_cobrar, ...v.cobradas].some((x) => x.persona) : false);

// ─── La fila ───────────────────────────────────────────────────────────────────────────────────────────────────

/** «iPhone 13 · Diego»: el monto, solo si te pagan este mes; debajo, «2 de 6» y «15 feb · faltan S/ 1,200.00». */
export function FilaVenta({ v, compradores, abierta, onOpen }: { v: Venta; compradores: Compradores; abierta: boolean; onOpen: () => void }) {
  const a = v.actual;
  const persona = (v.persona && compradores?.get(v.persona)?.nombre) || null;
  const comun = { tipo: "venta" as const, id: v.id, titulo: nota(named(v.titulo), persona), tramos: tramosDeVenta(v), abierta, onOpen };
  if (!a) return <FilaCuota {...comun} va={tq.cobrada} queda={moneyCompleto(v.total, v.divisa)} />;
  const tarde = a.estado === "atrasada";
  return (
    <FilaCuota
      {...comun}
      cifra={
        v.este_mes > 0 ? (
          <>
            <MontoCompleto importe={v.este_mes} divisa={v.divisa} signo className="amt in" />
            <small>{tq.enEsteMes}</small>
          </>
        ) : undefined
      }
      va={tarde ? <span className="cuo-tarde">{tq.atrasada(a.dias)}</span> : tq.kDeN(a.numero, v.cuotas)}
      queda={tarde ? tq.cuotaDeN(a.numero, v.cuotas) : tq.faltan(diaCorto(a.fecha), moneyCompleto(v.faltan, v.divisa))}
    />
  );
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

type Forma = "todo" | "parte";

export interface AccionesDeVenta {
  cobrar: (v: Venta, forma: Forma) => void;
  editar: (v: Venta) => void;
  borrar: (v: Venta) => void;
}

/** «Ana te vendió iPhone 13 · Cuota 2 de 6: S/ 300.00 · faltan S/ 1,500.00». `null`: sin comprador, sin tu nombre o ya cobrada. */
export function textoRecordatorio(v: Pick<Venta, "titulo" | "actual" | "cuotas" | "divisa" | "faltan">, c: Comprador | undefined): string | null {
  if (!c?.miNombre || !v.actual) return null;
  return tv.recordatorio(c.miNombre, named(v.titulo), v.actual.numero, v.cuotas, moneyCompleto(v.actual.falta, v.divisa), moneyCompleto(v.faltan, v.divisa));
}

/** «Recordarle»: en el teléfono abre la hoja de compartir; en el resto copia el texto. Si no se puede copiar, lo enseña. */
export function Recordarle({ texto }: { texto: string }) {
  const [dicho, setDicho] = useState<string | null>(null);
  const copiar = () => {
    if (!navigator.clipboard) return setDicho(texto);
    navigator.clipboard.writeText(texto).then(
      () => setDicho(tv.copiado),
      () => setDicho(texto),
    );
  };
  const recordar = () => {
    if (typeof navigator.share !== "function" || !window.matchMedia("(pointer: coarse)").matches) return copiar();
    // Cerrar la hoja de compartir no es un fallo.
    navigator.share({ text: texto }).catch((e: unknown) => ((e as Error)?.name === "AbortError" ? undefined : copiar()));
  };
  return (
    <>
      <button className="btn-s" type="button" onClick={recordar}>
        <Share aria-hidden={true} focusable={false} />
        {tv.recordarle}
      </button>
      <span className="cuo-dicho fade small" role="status">
        {dicho}
      </span>
    </>
  );
}

function EstadoDeVenta({ c, divisa }: { c: CuotaDeVenta; divisa: string }) {
  if (c.estado === "cobrada") return <small className="cuo-si">{tq.cuotaCobrada}</small>;
  const parte = c.cobrado > 0 ? <span className="amt-s">{tq.parcial(sinDivisa(c.cobrado, divisa), sinDivisa(c.monto, divisa))}</span> : null;
  return <small className={c.estado === "atrasada" ? "cuo-no" : undefined}>{parte ?? (c.estado === "atrasada" ? tq.cuotaAtrasada : tq.cuotaPorCobrar)}</small>;
}

export function DetalleVenta({ v, compradores, acciones }: { v: Venta; compradores: Compradores; acciones: AccionesDeVenta }) {
  const a = v.actual;
  const ingreso = v.modo === "ingreso";
  const comprador = v.persona ? compradores?.get(v.persona) : undefined;
  const recordatorio = textoRecordatorio(v, comprador);
  // Con persona pero sin su nombre (aún no llega o no llegó), no se dice que no la tiene.
  const quien: ReactNode =
    comprador?.nombre ??
    (v.persona && !compradores ? (
      "—"
    ) : (
      <>
        {tq.sinPersona} ·{" "}
        <button className="lnk" type="button" onClick={() => acciones.editar(v)}>
          {tv.enlazar}
        </button>
      </>
    ));
  return (
    <>
      <div className="det-top">
        <b>{named(v.titulo)}</b>
        <span className="fade">{a ? tq.teFalta : tq.cobrasteTodo}</span>
        <MontoCompleto importe={a ? v.faltan : v.total} divisa={v.divisa} className="amt det-amt" />
        <Tramos llenos={tramosDeVenta(v)} entra />
        {a ? <span className="amt-s">{tq.proximaCuota(a.numero, v.cuotas, moneyCompleto(a.falta, v.divisa), diaCorto(a.fecha))}</span> : null}
        <span className="fade amt-s">{tq.cobraste(moneyCompleto(v.cobrado, v.divisa), moneyCompleto(v.total, v.divisa), mes(v.termina))}</span>
      </div>
      {a ? (
        <div className="cuo-acc cuo-cobrar">
          <button className="btn-p" type="button" onClick={() => acciones.cobrar(v, "todo")}>
            <Check aria-hidden={true} focusable={false} />
            {tv.cobre}
          </button>
          <button className="btn-s" type="button" onClick={() => acciones.cobrar(v, "parte")}>
            {tv.unaParte}
          </button>
          {recordatorio ? <Recordarle key={recordatorio} texto={recordatorio} /> : null}
        </div>
      ) : null}
      <Datos
        filas={[
          [tq.comprador, quien],
          v.vendida ? [tq.vendida, diaCorto(v.vendida)] : null,
          [tq.seCobraEn, v.cuenta ?? "—"],
          [tq.cuentaComo, ingreso ? tq.ingreso : tq.devolucion],
        ]}
      />
      <p className="fade small">{ingreso ? tq.notaIngreso : tq.notaDevolucion}</p>
      <Calendario titulo={tq.calendario}>
        {v.calendario.map((c) => (
          <FilaCalendario
            key={c.numero}
            titulo={mayuscula(tq.cuotaDeN(c.numero, v.cuotas))}
            detalle={dia(c.fecha)}
            importe={c.monto}
            divisa={v.divisa}
            estado={<EstadoDeVenta c={c} divisa={v.divisa} />}
            toca={c.numero === a?.numero}
          />
        ))}
      </Calendario>
      <div className="cuo-acc">
        <button className="btn-s" type="button" onClick={() => acciones.editar(v)}>
          <Pencil aria-hidden={true} focusable={false} />
          {tv.editar}
        </button>
        <button className="btn-s cuo-quitar" type="button" onClick={() => acciones.borrar(v)}>
          {tv.borrar}
        </button>
      </div>
    </>
  );
}

// ─── Las hojas ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Guarda lo escrito una sola vez a la vez y dice por qué no pudo. */
export function useEnvio(propios: Readonly<Record<string, string>>) {
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const enviar = async (hacer: () => Promise<void>) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await hacer();
    } catch (err) {
      setError(textoDeFallo(err, propios));
    } finally {
      setOcupado(false);
    }
  };
  return { error, setError, ocupado, enviar };
}

export function Cabeza({ id, titulo, onCerrar }: { id: string; titulo: string; onCerrar: () => void }) {
  return (
    <div className="det-h">
      <h2 id={id}>{titulo}</h2>
      <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );
}

export const Fallo = ({ texto }: { texto: string | null }) =>
  texto ? (
    <p className="fm-error" role="alert">
      {texto}
    </p>
  ) : null;

/**
 * La venta: qué vendiste, el precio, las cuotas, la primera, la cuenta donde se cobra, la categoría, a quién y cómo cuenta
 * (`VentaCuotasEditorView`). La cuota sale sin intereses y la última absorbe los céntimos que sobran.
 */
export function HojaFormVenta({ venta, compradores, hoy, selector, onCerrar, onGuardado }: {
  venta: Venta | null;
  compradores: Compradores;
  hoy: string;
  /** «Compré | Vendí», solo al anotar una nueva. */
  selector?: ReactNode;
  onCerrar: () => void;
  onGuardado: (id: string, mensaje: string) => void;
}) {
  const uid = useId();
  const inicial = useRef<HTMLInputElement | null>(null);
  const leidas = useOpciones();
  const opciones = leidas && leidas !== "error" ? leidas : null;
  const [b, setB] = useState(() => ({
    titulo: venta?.titulo ?? "",
    precio: venta ? venta.total.toFixed(2) : "",
    cuotas: venta?.cuotas ?? 6,
    primera: venta?.primera ?? fechaDeCuota(2, hoy),
    cuenta: venta?.cuenta_id ?? "",
    subcategoria: venta?.subcategoria ?? "",
    persona: venta?.persona ?? "",
    modo: venta?.modo ?? ("ingreso" as const),
  }));
  const poner = <K extends keyof typeof b>(k: K, v: (typeof b)[K]) => setB((x) => ({ ...x, [k]: v }));
  const { error, setError, ocupado, enviar } = useEnvio({
    titulo: tv.faltan,
    total: tv.menosQueCobrado,
    cuenta: tv.faltan,
    cuotas: te.errorCuotas,
  });

  // Lo cobrado se suma en la moneda de la venta: con algo cobrado, solo cuentas de esa moneda.
  const cobrado = venta?.cobrado ?? 0;
  const cuentas = (opciones?.cuentas ?? []).filter((c) => c.divisa && (c.id === venta?.cuenta_id || (!c.archivada && (cobrado === 0 || c.divisa === venta?.divisa))));
  const cuenta = cuentas.find((c) => c.id === (b.cuenta || cuentas[0]?.id));
  const divisa = cuenta?.divisa ?? venta?.divisa ?? "";
  const total = importeValido(b.precio);
  const cuota = total ? montos(total, b.cuotas)[0] : undefined;
  const grupos = (opciones?.categorias ?? []).filter((x) => x.es_ingreso && !x.oculta);
  // La que ya tiene no se pierde al guardar aunque no salga en la lista (una persona archivada, una subcategoría oculta).
  const personas = [...(compradores?.values() ?? [])];
  const personaSuelta = b.persona !== "" && !personas.some((p) => p.grupo === b.persona);
  const subSuelta = b.subcategoria !== "" && !grupos.some((g) => g.subcategorias.some((s) => s.id === b.subcategoria && !s.oculta));

  const guardar = () => {
    if (!b.titulo.trim() || !total || !cuenta) return setError(tv.faltan);
    if (centimos(total) < centimos(cobrado)) return setError(tv.menosQueCobrado);
    if (!b.primera) return setError(te.errorCuotas);
    void enviar(async () => {
      const r = await guardarVenta(venta?.id ?? null, {
        titulo: b.titulo,
        total,
        cuotas: b.cuotas,
        primera: b.primera,
        cuenta: cuenta.id,
        subcategoria: b.subcategoria || null,
        modo: b.modo,
        persona: b.persona || null,
        ...(venta ? { cobrado } : {}),
      });
      onGuardado(r.id, tv.guardada);
    });
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={guardar} inicial={inicial}>
      <Cabeza id={`${uid}-t`} titulo={venta ? tv.tituloEditar : tv.tituloNueva} onCerrar={onCerrar} />
      <div className="fm-form">
        {selector}
        <Campos>
          <Campo etiqueta={tv.que} htmlFor={`${uid}-q`}>
            <input id={`${uid}-q`} ref={inicial} value={b.titulo} maxLength={120} placeholder={tv.queEj} autoComplete="off" onChange={(e) => poner("titulo", e.target.value)} />
          </Campo>
          <Campo etiqueta={tv.precio} htmlFor={`${uid}-p`}>
            <input id={`${uid}-p`} inputMode="decimal" value={b.precio} placeholder="0.00" autoComplete="off" onChange={(e) => poner("precio", e.target.value)} />
          </Campo>
          <Campo etiqueta={tq.seCobraEn} htmlFor={`${uid}-c`}>
            <select id={`${uid}-c`} value={cuenta?.id ?? ""} disabled={cuentas.length === 0} onChange={(e) => poner("cuenta", e.target.value)}>
              {cuentas.length === 0 ? <option value="">{leidas === null ? t.cargando : "—"}</option> : null}
              {cuentas.map((c) => (
                <option key={c.id} value={c.id}>
                  {nota(named(c.nombre), c.divisa)}
                </option>
              ))}
            </select>
          </Campo>
          <Campo etiqueta={tv.categoria} htmlFor={`${uid}-s`}>
            <select id={`${uid}-s`} value={b.subcategoria} onChange={(e) => poner("subcategoria", e.target.value)}>
              <option value="">{tv.sinCategoria}</option>
              {subSuelta ? <option value={b.subcategoria}>{leidas === null ? t.cargando : "—"}</option> : null}
              {grupos.map((g) => (
                <optgroup key={g.id} label={named(g.nombre)}>
                  {g.subcategorias
                    .filter((x) => !x.oculta)
                    .map((x) => (
                      <option key={x.id} value={x.id}>
                        {named(x.nombre)}
                      </option>
                    ))}
                </optgroup>
              ))}
            </select>
          </Campo>
        </Campos>
        {opciones && cuentas.length === 0 ? <p className="fm-nota">{tv.sinCuentas}</p> : null}
        <Campos>
          <Campo etiqueta={tv.cuotas} htmlFor={`${uid}-n`}>
            <input
              id={`${uid}-n`}
              type="number"
              min={2}
              max={60}
              value={b.cuotas}
              onChange={(e) => poner("cuotas", Math.max(2, Math.min(60, Math.round(Number(e.target.value) || 2))))}
            />
          </Campo>
          <Campo etiqueta={tv.primera} htmlFor={`${uid}-f`}>
            <input id={`${uid}-f`} type="date" required value={b.primera} onChange={(e) => poner("primera", e.target.value)} />
          </Campo>
          <Campo etiqueta={tv.cuota}>
            <output className="amt-s">{cuota ? moneyCompleto(cuota, divisa) : "—"}</output>
          </Campo>
        </Campos>
        {!venta && cuota && b.primera ? <p className="fm-nota amt-s">{tv.resumen(b.cuotas, moneyCompleto(cuota, divisa), dia(b.primera))}</p> : null}
        <Campos>
          <Campo etiqueta={tv.aQuien} htmlFor={`${uid}-a`}>
            <select id={`${uid}-a`} value={b.persona} aria-describedby={`${uid}-an`} onChange={(e) => poner("persona", e.target.value)}>
              <option value="">{tv.nadie}</option>
              {personaSuelta ? <option value={b.persona}>—</option> : null}
              {personas.map((p) => (
                <option key={p.grupo} value={p.grupo}>
                  {p.nombre}
                </option>
              ))}
            </select>
          </Campo>
        </Campos>
        <p className="fm-nota" id={`${uid}-an`}>
          {tv.aQuienNota}
        </p>
        <Campos>
          <Segmentos
            etiqueta={tq.cuentaComo}
            opciones={[
              { v: "ingreso", texto: tq.ingreso },
              { v: "devolucion", texto: tq.devolucion },
            ]}
            valor={b.modo}
            onChange={(v) => poner("modo", v)}
          />
        </Campos>
        <p className="fm-nota">{b.modo === "ingreso" ? tq.notaIngreso : tq.notaDevolucion}</p>
        <p className="fm-nota">{tv.avisaElIphone}</p>
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? te.guardando : tv.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/** «Cobré» y «Una parte» (`VentaCobroSheet`): lo que pase de la cuota sigue con la siguiente. */
export function HojaCobro({ v, forma: inicialForma, hoy, onCerrar, onCobrado }: { v: Venta; forma: Forma; hoy: string; onCerrar: () => void; onCobrado: (mensaje: string) => void }) {
  const uid = useId();
  const campo = useRef<HTMLInputElement | null>(null);
  const [forma, setForma] = useState<Forma>(inicialForma);
  const [texto, setTexto] = useState("");
  const [fecha, setFecha] = useState(hoy);
  const { error, setError, ocupado, enviar } = useEnvio({ monto: tv.maximo(moneyCompleto(v.faltan, v.divisa)) });
  const a = v.actual;
  const monto = forma === "todo" ? (a?.falta ?? 0) : (importeValido(texto) ?? 0);
  const excede = centimos(monto) > centimos(v.faltan);
  const cobrar = () => {
    if (monto <= 0 || excede || !fecha || fecha > hoy) return setError(excede ? null : textoDeFallo(null, {}));
    void enviar(async () => {
      await cobrarVenta({ id: v.id, monto, fecha, cobrado: v.cobrado });
      onCobrado(tv.apuntado);
    });
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={cobrar} inicial={campo}>
      <Cabeza id={`${uid}-t`} titulo={tv.cobrarCuota(a?.numero ?? v.cuotas)} onCerrar={onCerrar} />
      <div className="fm-form">
        <Campos>
          <Segmentos
            etiqueta={tv.cuanto}
            opciones={[
              { v: "todo", texto: tv.todo },
              { v: "parte", texto: tv.unaParte },
            ]}
            valor={forma}
            onChange={(x) => (setError(null), setForma(x))}
          />
          <Campo etiqueta={tv.monto} htmlFor={forma === "parte" ? `${uid}-m` : undefined}>
            {forma === "parte" ? (
              <input id={`${uid}-m`} ref={campo} inputMode="decimal" value={texto} placeholder="0.00" autoComplete="off" aria-invalid={excede} aria-describedby={`${uid}-x`} onChange={(e) => setTexto(e.target.value)} />
            ) : (
              <output className="amt-s">{moneyCompleto(monto, v.divisa)}</output>
            )}
          </Campo>
          <Campo etiqueta={tv.fecha} htmlFor={`${uid}-f`}>
            <input id={`${uid}-f`} type="date" required value={fecha} max={hoy} onChange={(e) => setFecha(e.target.value)} />
          </Campo>
          <Campo etiqueta={tv.entraEn}>
            <span>{v.cuenta ?? "—"}</span>
          </Campo>
        </Campos>
        <p className="fm-nota amt-s" id={`${uid}-x`} aria-live="polite">
          {excede
            ? tv.maximo(moneyCompleto(v.faltan, v.divisa))
            : monto > 0 && fecha
              ? v.modo === "ingreso"
                ? tv.explicaIngreso(nombreDelMes(fecha), moneyCompleto(monto, v.divisa))
                : tv.explicaDevolucion(v.cuenta ?? "—", moneyCompleto(monto, v.divisa))
              : null}
        </p>
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado || monto <= 0 || excede} aria-busy={ocupado}>
            {ocupado ? te.guardando : tv.apuntar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/** Con cobros, se elige si también se van; sin ninguno, solo se confirma. */
export function HojaBorrarVenta({ v, onCerrar, onBorrada }: { v: Venta; onCerrar: () => void; onBorrada: (mensaje: string) => void }) {
  const uid = useId();
  const { error, ocupado, enviar } = useEnvio({});
  const borrar = (conCobros: boolean) =>
    void enviar(async () => {
      await borrarVenta(v.id, conCobros);
      onBorrada(tv.borrada);
    });
  const conCobros = v.cobrado > 0;
  const boton = (texto: string, todo: boolean) => (
    <button className="btn-p cuo-peligro" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => borrar(todo)}>
      {texto}
    </button>
  );
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <Cabeza id={`${uid}-t`} titulo={tv.borrarTitulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <div className="det-top">
          <b>{named(v.titulo)}</b>
          <span className="fade amt-s">{tq.cobraste(moneyCompleto(v.cobrado, v.divisa), moneyCompleto(v.total, v.divisa), mes(v.termina))}</span>
        </div>
        {conCobros ? <p className="fm-nota">{tv.borrarMensaje}</p> : null}
        <Fallo texto={error} />
        <div className="fm-acciones cuo-borrar">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          {conCobros ? (
            <>
              {boton(tv.borrarSoloFalta, false)}
              {boton(tv.borrarTodo, true)}
            </>
          ) : (
            boton(tv.borrar, false)
          )}
        </div>
      </div>
    </Hoja>
  );
}

// ─── En Planificados ───────────────────────────────────────────────────────────────────────────────────────────

/**
 * «Por cobrar · ventas»: las ventas abiertas y lo que te van a pagar este mes. Cada una abre su detalle en Cuotas. Si no se pueden
 * leer, Planificados sale igual: abajo siguen como cobros del mes.
 */
export function VentasPorCobrar({ refresco }: { refresco: number }) {
  const [ventas, setVentas] = useState<Ventas | null>(null);
  const [pedir] = useState(ultimoPedido);
  useEffect(() => pedir(getJson<{ ventas: Ventas | null }>("/api/ventas"), (r) => setVentas(r.ventas), () => undefined), [pedir, refresco]);
  const compradores = useCompradores(conComprador(ventas), refresco);
  if (!ventas || ventas.por_cobrar.length === 0) return null;
  return (
    <section className="cd cuo-cd" aria-label={tv.porCobrarVentas}>
      <h2>{tv.porCobrarVentas}</h2>
      {ventas.resumen
        .filter((r) => r.este_mes > 0)
        .map((r) => (
          <p className="cuo-van amt-s" key={r.divisa}>
            {tv.teVanAPagar(moneyCompleto(r.este_mes, r.divisa))}
          </p>
        ))}
      <div className="cuo-filas">
        {ventas.por_cobrar.map((v) => (
          <FilaVenta key={v.id} v={v} compradores={compradores} abierta={false} onOpen={() => nav().ir(urlVenta(v.id))} />
        ))}
      </div>
    </section>
  );
}

/** El detalle de una venta, desde Planificados o desde la ficha de una persona. */
export const urlVenta = (id: string) => escribirDireccion({ sec: "cuotas", id }, "panel");
