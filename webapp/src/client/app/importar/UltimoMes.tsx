/**
 * «Empieza con tu último mes» en la web (YAL-865): quien aún no tiene registros sube el estado de cuenta de su banco y llega al
 * Panel con su cuenta, su saldo y su mes. Los tres pasos de la app (`ImportarUltimoMesView`):
 *
 *   1 · Elegir: el PDF del banco, o un Excel o CSV. «No lo tengo a mano» dice dónde está y «Empezar en blanco» sale.
 *   2 · Leer: el PDF con el lector de la conciliación (`estadoDeCuentaPdf.ts`) y la tabla con el de Importar.
 *   3 · Esto leí: la cuenta, su saldo y la lista, con lo que se quiera dejar fuera desmarcado. «Guardar» los registra;
 *       «Mejor a la Bandeja», solo con un PDF y hasta lo que su cola admite al día.
 *
 * El PDF se lee aquí, sin IA: no sale del navegador, no gasta la prueba de Pro y no hace falta el permiso de Yala IA.
 *
 * En la web la primera cuenta ya existe al terminar el alta, con el saldo de hoy: si los registros van a ella, ese saldo se queda y
 * se corrige con cuánto empezó. En una cuenta nueva, el saldo es el que diga el banco.
 *
 * Si se corta a mitad, lo guardado sale de la lista y «Guardar» sigue con el resto en la misma cuenta: nada entra dos veces.
 */
import { useEffect, useMemo, useRef, useState } from "react";
import { ArrowLeft, FileSpreadsheet, FileText, FileUp, Lock, X } from "lucide-react";
import { lang, locale, texts } from "../../i18n";
import { tCuentas } from "../../i18n/areas/cuentas";
import { tImportar as ti } from "../../i18n/areas/importar";
import { tOnboarding } from "../../i18n/areas/onboarding";
import { tUltimoMes as tu } from "../../i18n/areas/ultimo-mes";
import { leerSaldo, TIPOS_DEL_ALTA } from "../alta";
import { ApiError, contenidoDeCuenta, corregirSaldo, getJson, postJson, type Categoria, type Cuenta } from "../api";
import { olvidarCategorias } from "../categorias";
import { leerPdf, PDF_MAX_BYTES, PDF_MAX_PAGINAS, PdfIlegible, type Linea } from "../estadoDeCuentaPdf";
import { moneyCompleto, todayKey } from "../format";
import { Hoja } from "../Hoja";
import { elegirHoja, IMPORTAR_MAX_BYTES, IMPORTAR_MAX_FILAS, leerCsv, leerLibro, type FilaConId } from "../importarArchivo";
import { Gota } from "../mascota/Gota";
import { textoDeLimite } from "../PlanGratis/LimiteDelPlan";
import { CATALOGOS, importar, motivoDelCorte, nubeDeVerdad } from "./guardar";
import { BANDEJA_MAX, CUENTA_NUEVA, leerDelPdf, leerDeTabla, saldoObjetivo, type Leido } from "./lecturaUltimoMes";
import "../calendario.css";
import "../importar.css";
import "../onboarding.css";

const t = texts();
const TARJETA = "Tarjeta de crédito";
const TIPOS = [...TIPOS_DEL_ALTA, { valor: TARJETA, nombre: tCuentas.tarjeta }];
const PASOS = 3;

type Paso = "elegir" | "sinArchivo" | "leer" | "revisar" | "guardando" | "listo";
type Documento = { tipo: "pdf"; paginas: Linea[][] } | { tipo: "tabla"; filas: string[][] };

const fechaDe = (dia: string, o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat(locale(), { ...o, timeZone: "UTC" }).format(new Date(`${dia}T00:00:00Z`));

export function UltimoMes({ cuentas, principal, onSalir, onHecho, alTerminar }: {
  cuentas: readonly Cuenta[];
  /** La moneda de la persona, si el documento no dice la suya. */
  principal: string;
  onSalir: () => void;
  /** Se guardó algo: hay que volver a pedir lo que se ve. */
  onHecho: () => void;
  /** Lo que dice el último botón. */
  alTerminar: string;
}) {
  const [paso, setPaso] = useState<Paso>("elegir");
  const [tipo, setTipo] = useState<"pdf" | "tabla">("pdf");
  const [archivo, setArchivo] = useState("");
  const [documento, setDocumento] = useState<Documento | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [cats, setCats] = useState<Categoria[]>([]);
  /** La cuenta elegida; `null`, la que se propone. */
  const [elegida, setElegida] = useState<string | null>(null);
  const [nombre, setNombre] = useState("");
  const [tipoDeCuenta, setTipoDeCuenta] = useState("Cuenta de ahorros");
  const [saldo, setSaldo] = useState("");
  const [fuera, setFuera] = useState<ReadonlySet<string>>(new Set());
  /** Lo que ya se guardó o ya está en la Bandeja, si se cortó a mitad. */
  const [hechas, setHechas] = useState<ReadonlySet<string>>(new Set());
  const [avance, setAvance] = useState({ hechas: 0, total: 0 });
  const [fin, setFin] = useState<{ cuenta: string; nueva: boolean; registros: number; bandeja: boolean; fallidos: number; sinSaldo: boolean } | null>(null);
  /** La cuenta en la que ya se empezó a guardar y cómo estaba antes. */
  const curso = useRef<{ cuenta: string; antes: number | null; enBandeja: number; guardados: number } | null>(null);
  const ids = useRef(new Map<number, string>());
  const titulo = useRef<HTMLHeadingElement | null>(null);
  const campo = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    getJson<{ categorias: Categoria[] }>(CATALOGOS).then(
      (r) => setCats(r.categorias),
      () => undefined,
    );
  }, []);
  useEffect(() => titulo.current?.focus(), [paso]);

  const idDe = (n: number) => {
    const id = ids.current.get(n) ?? crypto.randomUUID();
    ids.current.set(n, id);
    return id;
  };
  const activas = useMemo(() => cuentas.filter((c) => !c.archivada && !c.linea_de), [cuentas]);
  const leerCon = (esTarjeta: boolean): Leido | null => {
    if (!documento) return null;
    const comun = { hoy: todayKey(), principal, id: idDe };
    return documento.tipo === "pdf"
      ? leerDelPdf(documento.paginas, { ...comun, tarjeta: esTarjeta, mdy: lang() === "en" })
      : leerDeTabla(documento.filas, { ...comun, orden: lang() === "en" ? "mdy" : "dmy", categorias: cats });
  };
  // La moneda no depende del tipo de cuenta; los signos de un PDF, sí.
  const primera = useMemo(() => leerCon(false), [documento, cats, principal]);
  const suyas = activas.filter((c) => c.divisa?.toUpperCase() === primera?.divisa);
  const destino = elegida ?? suyas[0]?.id ?? CUENTA_NUEVA;
  const nueva = destino === CUENTA_NUEVA;
  const esTarjeta = (nueva ? tipoDeCuenta : (suyas.find((c) => c.id === destino)?.tipo ?? "")) === TARJETA;
  const leido = useMemo(() => (esTarjeta && documento?.tipo === "pdf" ? leerCon(true) : primera), [primera, esTarjeta]);

  const filas = (leido?.filas ?? []).filter((f) => !hechas.has(f.id));
  const marcadas = filas.filter((f) => !fuera.has(f.id));
  const dias = (leido?.filas ?? []).map((f) => f.fecha).sort();
  const saldoEscrito = saldo.trim() === "" ? null : leerSaldo(saldo);
  const saldoMalo = nueva && saldo.trim() !== "" && saldoEscrito === null;
  const puede = marcadas.length > 0 && !saldoMalo && (!nueva || nombre.trim() !== "" || curso.current !== null);

  const leer = async (f: File) => {
    setError(null);
    setArchivo(f.name);
    setDocumento(null);
    setElegida(null);
    setFuera(new Set());
    ids.current = new Map();
    setPaso("leer");
    try {
      if (/\.pdf$/i.test(f.name) || f.type === "application/pdf") {
        if (f.size > PDF_MAX_BYTES) throw new Error("grande");
        setTipo("pdf");
        setDocumento({ tipo: "pdf", paginas: await leerPdf(new Uint8Array(await f.arrayBuffer()), PDF_MAX_PAGINAS) });
      } else {
        if (f.size > IMPORTAR_MAX_BYTES) throw new Error("grande");
        setTipo("tabla");
        const crudas = /\.xlsx$/i.test(f.name) ? elegirHoja(await leerLibro(new Uint8Array(await f.arrayBuffer()))).leida.filas : leerCsv(await f.text());
        if (crudas.length > IMPORTAR_MAX_FILAS) throw new Error("grande");
        setDocumento({ tipo: "tabla", filas: crudas });
      }
    } catch (err) {
      const motivo = err instanceof PdfIlegible ? err.motivo : null;
      setError(motivo === "cifrado" ? tu.conClave : motivo === "sin_texto" ? tu.escaneado : tu.ilegible);
    } finally {
      if (campo.current) campo.current.value = "";
    }
  };

  /** Deja la cuenta con el saldo que toca. `false`: no se pudo. */
  const ponerSaldo = async (): Promise<boolean> => {
    const c = curso.current!;
    const objetivo = saldoObjetivo({ nueva, delBanco: saldoEscrito, antes: c.antes, enBandeja: c.enBandeja });
    if (objetivo === null) return true;
    try {
      const vi = (await contenidoDeCuenta(c.cuenta)).miembros[0]!.saldo;
      if (Math.abs(vi - objetivo) >= 0.005) await corregirSaldo({ id: c.cuenta, modo: "partida", objetivo, vi, idioma: lang() });
      return true;
    } catch {
      return false;
    }
  };

  const guardar = async (aLaBandeja: boolean) => {
    if (!leido) return;
    const lista = marcadas;
    setError(null);
    setAvance({ hechas: 0, total: lista.length });
    setPaso("guardando");
    const nube = nubeDeVerdad(lang());
    const nombreFinal = nueva ? nombre.trim() : (suyas.find((c) => c.id === destino)?.nombre ?? "");
    let corte: string | null = null;
    let fallidos = 0;
    const listas: string[] = [];
    try {
      if (!curso.current && !nueva) curso.current = { cuenta: destino, antes: (await contenidoDeCuenta(destino)).miembros[0]!.saldo, enBandeja: 0, guardados: 0 };
      if (aLaBandeja) {
        curso.current ??= { cuenta: await nube.crearCuenta({ nombre: nombreFinal, divisa: leido.divisa, tipo: tipoDeCuenta }), antes: null, enBandeja: 0, guardados: 0 };
        for (const f of lista) {
          await postJson("/api/borradores", { tipo: f.importe < 0 ? "gasto" : "ingreso", importe: Math.abs(f.importe), divisa: f.divisa, descripcion: f.nota, fecha: f.fecha, cuenta: curso.current.cuenta, subcategoria: null });
          curso.current.enBandeja += f.importe;
          curso.current.guardados += 1;
          listas.push(f.id);
          setAvance({ hechas: listas.length, total: lista.length });
        }
      } else {
        const cuenta = curso.current?.cuenta ?? CUENTA_NUEVA;
        const r = await importar({
          filas: lista.map((f): FilaConId => ({ ...f, cuenta })),
          parejas: [],
          faltan: { cuentas: cuenta === CUENTA_NUEVA ? [{ id: CUENTA_NUEVA, nombre: nombreFinal, divisa: leido.divisa, tipo: tipoDeCuenta }] : [], subcategorias: leido.subcategorias },
          nube,
          alAvanzar: (n) => setAvance({ hechas: n, total: lista.length }),
        });
        listas.push(...r.creado.registros);
        fallidos = r.fallidos;
        corte = r.corte;
        if (r.creado.categorias.length + r.creado.subcategorias.length > 0) olvidarCategorias();
        if (r.creados > 0) {
          curso.current ??= { cuenta: r.ids.get(CUENTA_NUEVA) ?? cuenta, antes: null, enBandeja: 0, guardados: 0 };
          curso.current.guardados += r.creados;
        }
      }
    } catch (err) {
      corte = err instanceof ApiError && err.body.error === "tope_diario" ? "tope_diario" : motivoDelCorte(err);
    }
    const saldoPuesto = listas.length === 0 || (await ponerSaldo());
    if (listas.length > 0) setHechas((h) => new Set([...h, ...listas]));
    if (corte || listas.length === 0) {
      setError(corte === "tope_diario" ? tu.bandejaLlena : corte === "requiere_pro" ? textoDeLimite("cuentas") : corte === "campo:nombre_repetido" ? tOnboarding.nombreRepetido : tu.noGuardo);
      return setPaso("revisar");
    }
    setFin({ cuenta: nombreFinal, nueva, registros: curso.current!.guardados, bandeja: aLaBandeja, fallidos, sinSaldo: !saldoPuesto });
    setPaso("listo");
  };

  const cerrar = () => {
    if (paso === "guardando") return;
    if (curso.current && curso.current.guardados > 0) onHecho();
    else onSalir();
  };
  const elegirArchivo = (texto: string) => (
    <label className="btn-p imp-archivo">
      <FileUp aria-hidden={true} focusable={false} />
      {texto}
      <input
        ref={campo}
        type="file"
        accept={tipo === "pdf" ? ".pdf,application/pdf" : ".csv,.xlsx,text/csv,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"}
        onChange={(e) => {
          const f = e.target.files?.[0];
          if (f) void leer(f);
        }}
      />
    </label>
  );
  const numero = paso === "elegir" || paso === "sinArchivo" ? 1 : paso === "leer" ? 2 : 3;
  const nada = documento !== null && (leido === null || leido.filas.length === 0);
  const titulos: Record<Paso, string> = {
    elegir: tu.elegirTitulo,
    sinArchivo: tu.sinProblema,
    leer: tu.leerTitulo,
    revisar: tu.revisarTitulo,
    guardando: tu.revisarTitulo,
    listo: tu.listoTitulo,
  };

  return (
    <Hoja className="exp-sheet imp-sheet" etiquetadaPor="um-titulo" onClose={cerrar} inicial={titulo}>
      <div className="um-cab">
        <button
          type="button"
          className="ob-atras"
          aria-label={ti.atras}
          disabled={paso === "elegir" || paso === "guardando" || paso === "listo" || (paso === "revisar" && hechas.size > 0)}
          onClick={() => {
            setError(null);
            setPaso(paso === "revisar" ? "leer" : "elegir");
          }}
        >
          <ArrowLeft aria-hidden={true} focusable={false} />
        </button>
        {paso === "listo" ? null : (
          <ol className="ob-pasos" aria-label={tOnboarding.paso.replace("{n}", String(numero)).replace("{t}", String(PASOS))}>
            {Array.from({ length: PASOS }, (_, i) => (
              <li key={i} className={i < numero ? "hecho" : ""} aria-current={i + 1 === numero ? "step" : undefined} />
            ))}
          </ol>
        )}
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar} disabled={paso === "guardando"}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <h2 id="um-titulo" ref={titulo} tabIndex={-1}>
        {titulos[paso]}
      </h2>

      {paso === "elegir" ? (
        <>
          <p className="exp-sub">{tu.elegirSub}</p>
          <div className="um-tipos" role="radiogroup" aria-label={tu.elegirArchivo}>
            {(
              [
                ["pdf", FileText, tu.pdf, null],
                ["tabla", FileSpreadsheet, tu.tabla, tu.tablaSub],
              ] as const
            ).map(([v, Icono, texto, sub]) => (
              <button key={v} type="button" role="radio" aria-checked={tipo === v} className="um-tipo" onClick={() => setTipo(v)}>
                <Icono aria-hidden={true} focusable={false} />
                <strong>{texto}</strong>
                {sub ? <small>{sub}</small> : null}
              </button>
            ))}
          </div>
          <p className="ob-nota um-privado">
            <Lock aria-hidden={true} focusable={false} />
            {tu.privacidad}
          </p>
          {elegirArchivo(tu.elegirArchivo)}
          <button type="button" className="ob-enlace" onClick={() => setPaso("sinArchivo")}>
            {tu.noLoTengo}
          </button>
          <button type="button" className="ob-enlace" onClick={onSalir}>
            {tu.enBlanco}
          </button>
        </>
      ) : null}

      {paso === "sinArchivo" ? (
        <>
          <p className="exp-sub">{tu.sinProblemaSub}</p>
          <button type="button" className="btn-p" onClick={onSalir}>
            {tu.aMano}
          </button>
        </>
      ) : null}

      {paso === "leer" ? (
        <>
          <div className="imp-bloque" role="status">
            {error ? (
              <p>{error}</p>
            ) : !documento ? (
              <p>{tu.abriendo(archivo)}</p>
            ) : nada ? (
              <>
                <h3>{tu.nadaTitulo}</h3>
                <p>{tu.nadaSub}</p>
              </>
            ) : (
              <>
                <h3>{tu.lei(tu.registros(leido!.filas.length))}</h3>
                <p>{archivo}</p>
              </>
            )}
          </div>
          {error || nada ? (
            elegirArchivo(tu.otroArchivo)
          ) : (
            <button type="button" className="btn-p" disabled={!documento} onClick={() => setPaso("revisar")}>
              {tu.verLoQueLei}
            </button>
          )}
        </>
      ) : null}

      {paso === "revisar" && leido ? (
        <>
          <p className="exp-sub">
            {tu.registros(filas.length)}
            {dias.length > 0 ? ` · ${fechaDe(dias[0]!, { day: "numeric", month: "short" })} – ${fechaDe(dias.at(-1)!, { day: "numeric", month: "short", year: "numeric" })}` : ""}
          </p>
          <section className="imp-bloque">
            <h3>{nueva ? tu.cuentaTitulo : tu.cuentaDonde}</h3>
            {suyas.length > 0 ? (
              <label className="fld">
                <span>{nueva ? tu.cuentaDonde : ti.cCuenta}</span>
                <select value={destino} disabled={curso.current !== null} onChange={(e) => setElegida(e.target.value)}>
                  {suyas.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.nombre}
                    </option>
                  ))}
                  <option value={CUENTA_NUEVA}>{tu.cuentaNueva}</option>
                </select>
              </label>
            ) : null}
            {nueva ? (
              <>
                <label className="fld">
                  <span>{tu.cuentaNombre}</span>
                  <input value={nombre} maxLength={120} disabled={curso.current !== null} placeholder={tOnboarding.nombreEjemplo} onChange={(e) => setNombre(e.target.value)} />
                </label>
                <label className="fld">
                  <span>{tu.cuentaTipo}</span>
                  <select value={tipoDeCuenta} disabled={curso.current !== null} onChange={(e) => setTipoDeCuenta(e.target.value)}>
                    {TIPOS.map((x) => (
                      <option key={x.valor} value={x.valor}>
                        {x.nombre}
                      </option>
                    ))}
                  </select>
                </label>
                <label className="fld um-saldo">
                  <span>
                    {tu.saldoAl(fechaDe(dias.at(-1) ?? todayKey(), { day: "numeric", month: "long" }))} · {leido.divisa}
                  </span>
                  <input inputMode="text" value={saldo} placeholder="0.00" aria-invalid={saldoMalo} onChange={(e) => setSaldo(e.target.value)} />
                </label>
                <p>{tu.saldoSub}</p>
              </>
            ) : (
              <p>{tu.saldoIgual}</p>
            )}
          </section>
          {leido.otraMoneda > 0 ? <p className="exp-sub">{tu.otraMoneda(leido.otraMoneda)}</p> : null}
          <ul className="imp-filas um-filas">
            {filas.map((f) => (
              <li key={f.id}>
                <label className="imp-elige">
                  <input
                    type="checkbox"
                    checked={!fuera.has(f.id)}
                    onChange={() => {
                      const s = new Set(fuera);
                      if (!s.delete(f.id)) s.add(f.id);
                      setFuera(s);
                    }}
                  />
                  <span className="imp-f-t">
                    <span>{f.nota || ti.sinCat}</span>
                    <small>{fechaDe(f.fecha, { day: "numeric", month: "short" })}</small>
                  </span>
                </label>
                <span className={f.importe < 0 ? "imp-f-m" : "imp-f-m ing"}>{moneyCompleto(f.importe, f.divisa, { sign: f.importe > 0 })}</span>
              </li>
            ))}
          </ul>
          {error ? (
            <p className="err" role="alert">
              {error}
            </p>
          ) : null}
          <button type="button" className="btn-p" disabled={!puede} onClick={() => void guardar(false)}>
            {marcadas.length > 0 ? tu.guardar(marcadas.length) : tu.registros(0)}
          </button>
          {documento?.tipo === "pdf" && marcadas.length <= BANDEJA_MAX ? (
            <button type="button" className="ob-enlace" disabled={!puede} onClick={() => void guardar(true)}>
              {tu.aLaBandeja}
            </button>
          ) : null}
        </>
      ) : null}

      {paso === "guardando" ? (
        <div className="imp-avance" role="status" aria-live="polite">
          <Gota estado="sincronizando" lado={64} mov="gesto" />
          <progress max={avance.total || 1} value={avance.hechas} />
          <p>{ti.importando(avance.hechas, avance.total)}</p>
        </div>
      ) : null}

      {paso === "listo" && fin ? (
        <>
          <div className="imp-fin" role="status">
            <Gota estado="loHizo" lado={64} mov="gesto" />
            <p className="imp-hecho">{fin.nueva ? (fin.bandeja ? tu.enLaBandeja : tu.guardados)(fin.cuenta, tu.registros(fin.registros)) : fin.bandeja ? tu.quedaronEnBandeja(tu.registros(fin.registros)) : ti.creados(fin.registros)}</p>
            {fin.fallidos > 0 ? <p>{ti.fallidos(fin.fallidos)}</p> : null}
            {fin.sinSaldo ? <p>{tu.saldoNoSePuso}</p> : null}
          </div>
          <button className="btn-p" type="button" onClick={onHecho}>
            {alTerminar}
          </button>
        </>
      ) : null}
    </Hoja>
  );
}
