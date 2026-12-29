/**
 * Apuntar un gasto, un ingreso o una transferencia desde la web. Desde la escritura directa (parte 2, 17-dic-2026) se
 * guarda en la nube al momento (`/api/movimientos/crear`) y entra en los saldos sin pasar por el iPhone; la cuenta es
 * obligatoria. Con `registro` edita uno que ya existe (`/api/movimientos/editar`): de una transferencia solo cambian la
 * nota y la fecha, el resto se ve pero no se toca. Un error de la nube (409 cuenta volviendo a iCloud, escritura aún
 * apagada…) se dice con su texto (`tApuntar.noGuardado`).
 *
 * Transferencia: «De la cuenta» y «A la cuenta»; el monto va en la divisa de la de origen y, si la de destino tiene
 * otra, «Llegan» deja escribir lo que llegó (vacío: lo convierte el Worker con la tasa del día). La nota por defecto de
 * cada pata («Transferencia a X», «Transferencia de X») va en el idioma de la página.
 *
 * Antes de la parte 2, lo apuntado iba a la Bandeja del iPhone:
 * Con `editar` (lote 3) cambia un borrador que la web dejó y el iPhone aún no recogió: llega con sus datos y guarda en
 * `/api/borradores/editar`. Si el iPhone ya lo recogió, lo dice.
 *
 * El orden es el de la maqueta aprobada (28-dic-2026): el monto grande y la descripción; debajo, con su nombre, la fecha, la
 * categoría (hasta tres sugeridas, las subcategorías de tus últimos registros, y el selector) y la cuenta. Sin Mi parte, Favorito,
 * Recurrente ni Etiquetas: el borrador de la web no los guarda. El foco abre en el monto e Intro envía.
 *
 * Lote 18 de la auditoría del 16-dic-2026, para apuntar más rápido:
 * - Hoy, Ayer y Anteayer a un toque; el calendario, para otro día.
 * - La divisa se elige entre las 54 de la app. Sigue a la cuenta hasta que la persona la cambia a mano.
 * - Descripciones que ya usaste (`apuntar/sugerencias.ts`, el orden de la app), con su categoría y su cuenta.
 * - Sumar y restar en el monto («12+8,50»), con el resultado debajo (`evaluarImporte`).
 * - La categoría se elige con un buscador con íconos y colores (`apuntar/SelectorCategoria.tsx`).
 * - «Enviar y registrar otro» (también ⌘/Ctrl+Intro) deja la hoja abierta para el siguiente.
 * - Un borrador con una cuenta que después se archivó la conserva y la enseña como archivada.
 *
 * Parte 8 de la IA web (YAL-580): en un registro nuevo, «Apuntar con IA» (escribir, foto o boleta, voz) cambia la hoja por
 * `apuntar/CapturaIA.tsx`, que propone los movimientos y los guarda uno a uno tras revisarlos; «Apuntar a mano» vuelve.
 *
 * Paridad 3/9 (favoritos): en un registro nuevo, la fila de favoritos del tipo elegido rellena la hoja con un toque
 * (tipo, monto, cuenta, destino, categoría, nota y etiquetas, como `prefillFromFavorite` de la app); «Ver todos» abre la
 * hoja de Favoritos, donde «Registrar ahora» guarda uno completo con fecha de hoy; y «Guardar como favorito» crea uno con
 * lo escrito (`Favoritos.tsx`).
 *
 * Las cuentas vienen con el Panel. Si aún no llegaron (`cuentas` en `null`) no se puede enviar uno nuevo: la divisa sale
 * de la cuenta y, sin ella, un gasto en dólares se guardaba en soles.
 */
import { useEffect, useMemo, useRef, useState, type KeyboardEvent, type ReactNode } from "react";
import { Calendar, Camera, Check, ChevronDown, CreditCard, ListPlus, Mic, PenLine, Send, Sparkles, Star, X } from "lucide-react";
import { lang, texts } from "../i18n";
import { tApuntar, tFavoritos } from "../i18n/areas/apuntar";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tCuentas } from "../i18n/areas/cuentas";
import { tCaptura } from "../i18n/areas/ia";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import {
  ApiError,
  crearMovimiento,
  editarMovimiento,
  getJson,
  motivoDeEscritura,
  postJson,
  type Categoria,
  type Cuenta,
  type DatosRegistro,
  type Enviado,
  type Favorito,
  type Movimiento,
} from "./api";
import { dayLabel, money, moneyParts, todayKey } from "./format";
import { Hoja } from "./Hoja";
import { evaluarImporte, importeDeLaCuenta } from "./importe";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import { CapturaIA, type ModoCaptura } from "./apuntar/CapturaIA";
import { EditorFavorito, FilaFavoritos, HojaFavoritos, useFavoritos, type InicialFavorito } from "./Favoritos";
import { indice, normalizar, sugerir, MIN_LETRAS, type FilaParaSugerir, type Sugerencia } from "./apuntar/sugerencias";
import "./apuntar/apuntar.css";

const t = texts();
const tc = deArea(TEXTOS);

/** Las 54 divisas de la app, en su orden (`CurrencyCode`, espejadas en el núcleo). */
export const DIVISAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD);

/** El nombre de una divisa en el idioma de la página («Sol peruano»); sin él, nada. */
function nombreDivisa(codigo: string): string {
  try {
    const n = new Intl.DisplayNames([lang()], { type: "currency" }).of(codigo);
    return n && n !== codigo ? n : "";
  } catch {
    // Un navegador sin `DisplayNames` enseña solo el código.
    return "";
  }
}

/** El día de hace `n` días en el calendario del navegador, «AAAA-MM-DD» (con `setDate`, que no se salta el cambio de hora). */
export function haceDias(n: number, desde = new Date()): string {
  const d = new Date(desde.getFullYear(), desde.getMonth(), desde.getDate() - n);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

/** Cuánto se espera entre teclas antes de buscar descripciones, y cuántos registros se leen. */
const ESPERA_MS = 250;
const LIMITE_FILAS = 200;

/** Una parte de la hoja: su nombre en chico y el control debajo. El control lleva su propio nombre para el lector de pantalla. */
function Campo({ nombre, children }: { nombre: string; children: ReactNode }) {
  return (
    <div className="nr-campo">
      <span className="nr-l" aria-hidden="true">
        {nombre}
      </span>
      {children}
    </div>
  );
}

export function Apuntar({
  cuentas,
  divisaPreferida,
  categorias,
  fallo,
  onReintentar,
  onClose,
  onSent,
  editar,
  registro,
  recientes,
}: {
  /** `null`: todavía no llegaron. */
  cuentas: Cuenta[] | null;
  divisaPreferida: string;
  categorias: Categoria[] | null;
  /** No llegaron las cuentas o las categorías. */
  fallo: boolean;
  onReintentar: () => void;
  onClose: () => void;
  /** `otro`: se envió con «Enviar y registrar otro» y la hoja sigue abierta. */
  onSent: (otro?: boolean) => void;
  editar?: Enviado;
  /** Un registro que ya existe: la hoja lo edita en la nube. */
  registro?: Movimiento;
  /** Los últimos registros (los del Panel): de ellos salen las categorías sugeridas. */
  recientes?: Movimiento[];
}) {
  const todas = cuentas ?? [];
  const visibles = todas.filter((c) => !c.archivada);
  /** Lo que la hoja trae para editar: un borrador de la Bandeja (`editar`) o un registro de la nube (`registro`). */
  const previo = registro
    ? {
        tipo: registro.tipo === "ingreso" || registro.tipo === "transferencia" ? registro.tipo : ("gasto" as const),
        importe: Math.abs(registro.importe ?? 0),
        descripcion: registro.nota ?? "",
        subcategoria: registro.subcategoria_id ?? "",
        cuenta: registro.cuenta_id ?? "",
        fecha: registro.fecha ?? todayKey(),
        divisa: registro.divisa,
      }
    : editar
      ? { ...editar, subcategoria: editar.subcategoria ?? "", cuenta: editar.cuenta ?? "" }
      : null;
  const enLaNube = !editar;
  /** Una pata de transferencia que ya existe: solo cambian la nota y la fecha. */
  const pataFija = registro?.tipo === "transferencia";
  const [tipo, setTipo] = useState<"gasto" | "ingreso" | "transferencia">(previo?.tipo ?? "gasto");
  const [importe, setImporte] = useState(previo ? previo.importe.toFixed(2) : "");
  const [descripcion, setDescripcion] = useState(previo?.descripcion ?? "");
  const [subcategoria, setSubcategoria] = useState(previo?.subcategoria ?? "");
  const [cuenta, setCuenta] = useState(previo ? previo.cuenta : (visibles[0]?.id ?? ""));
  const [destino, setDestino] = useState("");
  const [llegan, setLlegan] = useState("");
  const [fecha, setFecha] = useState(previo?.fecha ?? todayKey());
  /** La divisa elegida a mano (o la del borrador o registro que se edita); `null`: la de la cuenta. */
  const [divisaElegida, setDivisaElegida] = useState<string | null>(previo?.divisa || null);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  /** Apuntar con IA (solo en un registro nuevo): el modo elegido, o `null` para la hoja de siempre. */
  const [modoIA, setModoIA] = useState<ModoCaptura | null>(null);
  const conIA = !editar && !registro;
  /** Favoritos (solo en un registro nuevo): la lista, el último usado, sus etiquetas y las hojas abiertas encima. */
  const favs = useFavoritos(conIA);
  const [favElegido, setFavElegido] = useState<string | null>(null);
  const [etiquetasFav, setEtiquetasFav] = useState<string[]>([]);
  const [verFavoritos, setVerFavoritos] = useState(false);
  const [nuevoFavorito, setNuevoFavorito] = useState<InicialFavorito | null>(null);
  const amountRef = useRef<HTMLInputElement>(null);
  const dateRef = useRef<HTMLInputElement>(null);
  /** La persona ya eligió cuenta (o «Cuenta», ninguna): no se le cambia al llegar la lista. */
  const eligio = useRef(false);
  /** La persona cambió la divisa a mano en esta hoja: elegir otra cuenta ya no se la cambia. */
  const eligioDivisa = useRef(false);
  const primera = visibles[0]?.id ?? "";
  useEffect(() => {
    if (!previo && !eligio.current) setCuenta((c) => c || primera);
  }, [primera, previo === null]);
  const faltanCuentas = !editar && cuentas === null;
  const esTransferencia = tipo === "transferencia";

  // La cuenta de un borrador o de un registro puede haberse archivado después: sigue en la lista (solo ella) y se conserva.
  const opcionesCuenta = todas.filter((c) => !c.archivada || (previo && c.id === previo.cuenta));
  const laCuenta = todas.find((c) => c.id === cuenta);
  const elDestino = todas.find((c) => c.id === destino);
  // En una transferencia nueva, el monto va en la divisa de la cuenta de origen.
  const divisa = esTransferencia && !pataFija ? (laCuenta?.divisa ?? divisaPreferida) : (divisaElegida ?? laCuenta?.divisa ?? (previo?.divisa || divisaPreferida));
  const divisaDestino = elDestino?.divisa ?? divisa;
  const otraDivisa = esTransferencia && !pataFija && !!elDestino && divisaDestino !== divisa;
  const titulo = registro ? tApuntar.editarTitulo : editar ? t.app.editarTitulo : t.app.nuevoRegistro;
  // El símbolo de la divisa, como lo escribe la app junto al monto («S/», «$», «€»); sin símbolo conocido, el código.
  const simbolo = useMemo(() => {
    const p = moneyParts(1, divisa);
    return (p?.antes || p?.despues || divisa).trim();
  }, [divisa]);
  const divisas = useMemo(() => {
    const lista = DIVISAS.includes(divisa) ? DIVISAS : [divisa, ...DIVISAS];
    return lista.map((c) => ({ codigo: c, nombre: nombreDivisa(c) }));
  }, [divisa]);
  const grupos = useMemo(
    () => (categorias ?? []).filter((c) => !c.oculta && c.es_ingreso === (tipo === "ingreso") && c.subcategorias.some((s) => !s.oculta)),
    [categorias, tipo],
  );
  const subVisibles = useMemo(() => new Set(grupos.flatMap((c) => c.subcategorias.filter((s) => !s.oculta).map((s) => s.id))), [grupos]);

  // Hasta tres subcategorías sugeridas: las de tus últimos registros del mismo tipo, sin repetir y que sigan visibles.
  const sugeridas = useMemo(() => {
    const visibles = new Map<string, { id: string; nombre: string; icono: string | null; color: string | null }>();
    for (const c of grupos) for (const sc of c.subcategorias) if (!sc.oculta) visibles.set(sc.id, { id: sc.id, nombre: sc.nombre, icono: sc.icono ?? c.icono, color: c.color });
    const out: { id: string; nombre: string; icono: string | null; color: string | null }[] = [];
    for (const m of recientes ?? []) {
      const sc = m.subcategoria_id ? visibles.get(m.subcategoria_id) : undefined;
      if (sc && m.tipo === tipo && !out.some((o) => o.id === sc.id)) out.push(sc);
      if (out.length === 3) break;
    }
    return out;
  }, [grupos, recientes, tipo]);

  // ─── Descripciones que ya usaste ─────────────────────────────────────────────────────────────────────────────
  /** Lo último leído: con menos de 200 filas es TODO lo que contiene ese texto, y sirve para lo que se siga escribiendo. */
  const leido = useRef<{ q: string; filas: FilaParaSugerir[]; completo: boolean } | null>(null);
  const [base, setBase] = useState<Sugerencia[]>([]);
  /** Tras elegir una sugerencia no se vuelve a proponer nada hasta que se escriba otra cosa. */
  const [elegidaDesc, setElegidaDesc] = useState<string | null>(null);
  useEffect(() => {
    const q = normalizar(descripcion);
    if ([...q].length < MIN_LETRAS) return;
    const previo = leido.current;
    if (previo && previo.completo && q.includes(previo.q)) {
      setBase(indice(previo.filas));
      return;
    }
    let vigente = true;
    const id = window.setTimeout(() => {
      getJson<{ movimientos: Movimiento[] }>(`/api/registros?nota=${encodeURIComponent(descripcion.trim())}&limite=${LIMITE_FILAS}`).then(
        (r) => {
          if (!vigente) return;
          leido.current = { q, filas: r.movimientos, completo: r.movimientos.length < LIMITE_FILAS };
          setBase(indice(r.movimientos));
        },
        () => {
          // Las sugerencias son una ayuda: si no llegan, se escribe a mano como siempre.
        },
      );
    }, ESPERA_MS);
    return () => {
      vigente = false;
      window.clearTimeout(id);
    };
  }, [descripcion]);
  const descSugeridas = elegidaDesc === descripcion ? [] : sugerir(descripcion, tipo === "ingreso", base);

  const elegirDescripcion = (s: Sugerencia) => {
    setDescripcion(s.texto);
    setElegidaDesc(s.texto);
    if (s.subcategoria && subVisibles.has(s.subcategoria)) setSubcategoria(s.subcategoria);
    if (s.cuenta && visibles.some((c) => c.id === s.cuenta)) cambiarCuenta(s.cuenta);
    amountRef.current?.focus();
  };

  const cambiarCuenta = (id: string) => {
    eligio.current = true;
    setCuenta(id);
    if (!eligioDivisa.current) setDivisaElegida(null);
  };

  /**
   * Rellenar con un favorito, como `prefillFromFavorite` de la app: tipo, monto (si tiene), cuenta y su divisa, destino de
   * una transferencia (si sigue sin archivar), categoría (si sigue visible), nota (si tiene) y etiquetas. Lo que el
   * favorito no trae se queda como estaba. El foco vuelve al monto.
   */
  const usarFavorito = (f: Favorito) => {
    setTipo(f.tipo);
    setError(null);
    setFavElegido(f.id);
    if (f.importe !== null && f.importe > 0) setImporte(f.importe.toFixed(2));
    const viva = (id: string | null) => !!id && visibles.some((c) => c.id === id);
    if (viva(f.cuenta)) cambiarCuenta(f.cuenta!);
    if (f.tipo === "transferencia") {
      setSubcategoria("");
      setDestino(viva(f.destino) && f.destino !== f.cuenta ? f.destino! : "");
      setEtiquetasFav([]);
    } else {
      // La divisa del favorito si no es la de su cuenta (como la app: el importe la conserva); si no, la de la cuenta.
      const cuentaFav = visibles.find((c) => c.id === f.cuenta);
      const otra = !!f.divisa && !!cuentaFav && f.divisa !== cuentaFav.divisa;
      eligioDivisa.current = otra;
      setDivisaElegida(otra ? f.divisa : null);
      const sigue = (categorias ?? []).some(
        (c) => !c.oculta && c.es_ingreso === (f.tipo === "ingreso") && c.subcategorias.some((s) => !s.oculta && s.id === f.subcategoria),
      );
      setSubcategoria(sigue ? f.subcategoria! : "");
      setEtiquetasFav(f.etiquetas);
    }
    if (f.nota?.trim()) {
      setDescripcion(f.nota.trim());
      setElegidaDesc(f.nota.trim());
    }
    window.setTimeout(() => amountRef.current?.select(), 0);
  };

  /** «Guardar como favorito»: el editor, con lo escrito. El nombre, la descripción o la categoría. */
  const guardarComoFavorito = () => {
    const sub = (categorias ?? []).flatMap((c) => c.subcategorias).find((x) => x.id === subcategoria);
    const n = importeDeLaCuenta(importe);
    setNuevoFavorito({
      tipo,
      nombre: descripcion.trim() || sub?.nombre || "",
      importe: n !== null && n > 0 ? n : null,
      cuenta: cuenta || null,
      destino: esTransferencia ? destino || null : null,
      subcategoria: esTransferencia ? null : subcategoria || null,
      nota: descripcion.trim() || null,
      divisa: esTransferencia ? (laCuenta?.divisa ?? null) : divisa,
      etiquetas: esTransferencia ? [] : etiquetasFav,
    });
  };

  // ─── El monto ────────────────────────────────────────────────────────────────────────────────────────────────
  const cuentaEscrita = evaluarImporte(importe);
  const resultado = cuentaEscrita?.cuenta && cuentaEscrita.valor > 0 ? money(cuentaEscrita.valor, divisa) : null;

  const abrirCalendario = () => {
    const el = dateRef.current;
    if (!el) return;
    try {
      el.showPicker();
    } catch {
      el.focus();
    }
  };

  /** El texto de por qué no se guardó en la nube. */
  const textoDeError = (err: unknown): string => {
    const motivo = motivoDeEscritura(err);
    const campo = motivo.startsWith("campo:") ? motivo.slice(6) : null;
    if (campo === "importe") return t.grp.errores.importe!;
    return tApuntar.noGuardado[(campo ?? motivo) as keyof typeof tApuntar.noGuardado] ?? tApuntar.noGuardado.otro;
  };

  const send = async (otro: boolean) => {
    if (sending || faltanCuentas) return;
    const n = importeDeLaCuenta(importe);
    if (n === null) {
      // El de Grupos dice lo mismo y además lo de los dos decimales.
      setError(t.grp.errores.importe!);
      amountRef.current?.focus();
      return;
    }
    if (enLaNube && !cuenta) {
      setError(tApuntar.noGuardado.cuenta);
      return;
    }
    let destinoLlega: number | null = null;
    if (esTransferencia && !pataFija) {
      if (!destino || destino === cuenta) {
        setError(tApuntar.noGuardado.cuenta_destino);
        return;
      }
      if (otraDivisa && llegan.trim()) {
        destinoLlega = importeDeLaCuenta(llegan);
        if (destinoLlega === null) {
          setError(tApuntar.noGuardado.importe_destino);
          return;
        }
      }
    }
    setSending(true);
    setError(null);
    try {
      if (enLaNube) {
        const nombre = (id: string) => todas.find((c) => c.id === id)?.nombre ?? "";
        const datos: DatosRegistro = esTransferencia
          ? {
              tipo,
              importe: n,
              cuenta,
              nota: descripcion.trim(),
              fecha,
              ...(pataFija
                ? {}
                : {
                    cuenta_destino: destino,
                    importe_destino: destinoLlega,
                    nota_salida: tApuntar.transferenciaA(nombre(destino)),
                    nota_entrada: tApuntar.transferenciaDe(nombre(cuenta)),
                  }),
            }
          : {
              tipo,
              importe: n,
              divisa,
              cuenta,
              subcategoria: subcategoria || null,
              nota: descripcion.trim(),
              fecha,
              // Las etiquetas de un favorito usado (la hoja a mano no tiene su propio selector).
              ...(!registro && etiquetasFav.length > 0 ? { etiquetas: etiquetasFav } : {}),
            };
        // Al editar, la nota solo viaja si cambió: una nota del iPhone con saltos de línea o más larga que el
        // campo no se reescribe por cambiar el importe.
        if (registro && descripcion.trim() === (registro.nota ?? "").trim()) delete datos.nota;
        if (registro) await editarMovimiento(registro.id, datos);
        else await crearMovimiento(datos);
        if (otro) {
          // El siguiente, con el mismo tipo, día, cuenta y divisa: lo que suele repetirse al apuntar varios seguidos.
          setImporte("");
          setLlegan("");
          setDescripcion("");
          setElegidaDesc(null);
          setSubcategoria("");
          setFavElegido(null);
          setEtiquetasFav([]);
          amountRef.current?.focus();
        }
        onSent(otro);
        return;
      }
      const datos = { tipo, importe: n, divisa, descripcion: descripcion.trim(), fecha, cuenta: cuenta || null, subcategoria: subcategoria || null };
      await postJson("/api/borradores/editar", { id: editar!.id, ...datos });
      if (otro) {
        // El siguiente, con el mismo tipo, día, cuenta y divisa: lo que suele repetirse al apuntar varios seguidos.
        setImporte("");
        setDescripcion("");
        setElegidaDesc(null);
        setSubcategoria("");
        amountRef.current?.focus();
      }
      onSent(otro);
    } catch (err) {
      if (enLaNube) {
        setError(textoDeError(err));
        return;
      }
      const body = err instanceof ApiError ? err.body : {};
      const key =
        body.error === "tope_diario" || body.error === "recogido" ? String(body.error) : typeof body.campo === "string" ? body.campo : "otro";
      setError(t.app.errores[key] ?? t.app.errores.otro!);
    } finally {
      setSending(false);
    }
  };

  /** ⌘/Ctrl+Intro: «Enviar y registrar otro». */
  const alTeclear = (e: KeyboardEvent<HTMLElement>) => {
    if (!editar && !registro && e.key === "Enter" && (e.metaKey || e.ctrlKey) && !e.altKey && !e.shiftKey) {
      e.preventDefault();
      void send(true);
    }
  };

  const dias = [haceDias(0), haceDias(1), haceDias(2)];
  const otroDia = !dias.includes(fecha);

  const cabecera = (
    <div className="nr-h">
      <h2>{modoIA ? tCaptura.conIA : titulo}</h2>
      <button className="ib" type="button" onClick={onClose} aria-label={t.app.cancelar}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );

  if (conIA && modoIA) {
    return (
      <Hoja className="nr" etiqueta={tCaptura.conIA} onClose={onClose}>
        {cabecera}
        <CapturaIA
          modo={modoIA}
          onModo={setModoIA}
          cuentas={visibles}
          categorias={categorias}
          divisaPreferida={divisaPreferida}
          onGuardado={() => onSent(true)}
          onTerminado={() => onSent(false)}
          onAMano={() => setModoIA(null)}
        />
        {fallo ? (
          <p className="err" role="alert">
            {tc.sinCuentas}{" "}
            <button className="btn-s" type="button" onClick={onReintentar}>
              {t.app.reintentar}
            </button>
          </p>
        ) : null}
      </Hoja>
    );
  }

  return (
    <>
    <Hoja className="nr" etiqueta={titulo} onClose={onClose} onSubmit={() => void send(false)} inicial={amountRef}>
      {cabecera}

      {conIA ? (
        <div className="nr-ia" role="group" aria-label={tCaptura.conIA}>
          <span className="nr-ia-t">
            <Sparkles aria-hidden={true} focusable={false} />
            {tCaptura.conIA}
          </span>
          <button type="button" className="nr-chip" onClick={() => setModoIA("texto")} disabled={faltanCuentas}>
            <PenLine aria-hidden={true} focusable={false} />
            {tCaptura.modoTexto}
          </button>
          <button type="button" className="nr-chip" onClick={() => setModoIA("foto")} disabled={faltanCuentas}>
            <Camera aria-hidden={true} focusable={false} />
            {tCaptura.modoFoto}
          </button>
          <button type="button" className="nr-chip" onClick={() => setModoIA("voz")} disabled={faltanCuentas}>
            <Mic aria-hidden={true} focusable={false} />
            {tCaptura.modoVoz}
          </button>
        </div>
      ) : null}

      {pataFija ? null : (
        <div className="nr-tipo" role="group" aria-label={t.app.tipo}>
          {/* Un borrador de la Bandeja no puede ser transferencia; un registro no cambia a transferencia ni deja de serlo. */}
          {(editar || registro ? (["gasto", "ingreso"] as const) : (["gasto", "ingreso", "transferencia"] as const)).map((x) => (
            <button
              key={x}
              type="button"
              aria-pressed={tipo === x}
              onClick={() => {
                setTipo(x);
                setSubcategoria("");
                setError(null);
                setFavElegido(null);
                setEtiquetasFav([]);
              }}
            >
              {x === "gasto" ? t.app.gasto : x === "ingreso" ? t.app.ingreso : tApuntar.transferencia}
            </button>
          ))}
        </div>
      )}

      {conIA && favs.lista ? (
        <FilaFavoritos
          favoritos={favs.lista}
          tipo={tipo}
          elegido={favElegido}
          cuentas={todas}
          categorias={categorias}
          onUsar={usarFavorito}
          onVerTodos={() => setVerFavoritos(true)}
        />
      ) : null}

      <div className={`nr-amt${tipo === "ingreso" ? " in" : ""}${esTransferencia ? " tr" : ""}`}>
        <label className="solo-lectores" htmlFor="nr-importe">
          {esTransferencia ? tApuntar.cuantoTransferiste : tipo === "ingreso" ? t.app.cuantoRecibiste : t.app.cuantoGastaste}
        </label>
        <span className="nr-cifra">
          <label className="nr-cur" title={tApuntar.divisa}>
            <span aria-hidden="true">{simbolo}</span>
            <ChevronDown aria-hidden={true} focusable={false} />
            <select
              aria-label={`${tApuntar.divisa}: ${divisa}`}
              value={divisa}
              disabled={esTransferencia}
              onChange={(e) => {
                eligioDivisa.current = true;
                setDivisaElegida(e.target.value);
              }}
              onKeyDown={alTeclear}
            >
              {divisas.map((d) => (
                <option key={d.codigo} value={d.codigo}>
                  {d.nombre ? `${d.codigo} · ${d.nombre}` : d.codigo}
                </option>
              ))}
            </select>
          </label>
          <input
            id="nr-importe"
            ref={amountRef}
            inputMode="decimal"
            autoComplete="off"
            aria-label={t.app.importe}
            aria-describedby={resultado ? "nr-resultado" : undefined}
            placeholder="0.00"
            value={importe}
            onChange={(e) => setImporte(e.target.value)}
            onKeyDown={alTeclear}
            readOnly={pataFija}
            maxLength={40}
            // El ancho sigue a lo escrito, para que la cifra quede centrada con su divisa (como en la app).
            style={{ width: `${Math.max(4, importe.length) + 0.4}ch` }}
          />
        </span>
        {resultado ? (
          <span className="nr-resultado" id="nr-resultado">
            = {resultado}
          </span>
        ) : null}
      </div>

      {otraDivisa ? (
        <label className="nr-llegan">
          <span>{tApuntar.llegan(divisaDestino)}</span>
          <input
            inputMode="decimal"
            autoComplete="off"
            value={llegan}
            onChange={(e) => setLlegan(e.target.value)}
            onKeyDown={alTeclear}
            placeholder="0.00"
            maxLength={40}
            aria-describedby="nr-llegan-pista"
          />
          <small id="nr-llegan-pista">{tApuntar.llegaPista}</small>
        </label>
      ) : null}

      <input
        className="nr-desc"
        aria-label={t.app.descripcion}
        value={descripcion}
        onChange={(e) => setDescripcion(e.target.value)}
        onKeyDown={alTeclear}
        placeholder={t.app.descripcionEj}
        maxLength={120}
        autoComplete="off"
      />
      {descSugeridas.length > 0 && !esTransferencia ? (
        <div className="nr-desc-sug" role="group" aria-label={tApuntar.sugerencias}>
          {descSugeridas.map((s) => (
            <button key={s.normalizado} type="button" className="nr-chip nr-chip-txt" onClick={() => elegirDescripcion(s)}>
              {s.texto}
            </button>
          ))}
        </div>
      ) : null}

      <Campo nombre={t.app.fecha}>
        <div className="nr-dias" role="group" aria-label={t.app.fecha} onKeyDown={alTeclear}>
          {[tApuntar.hoy, tApuntar.ayer, tApuntar.anteayer].map((nombre, i) => (
            <button key={nombre} type="button" className="nr-dia-b" aria-pressed={fecha === dias[i]} onClick={() => setFecha(dias[i]!)}>
              {nombre}
            </button>
          ))}
          <label className={`nr-dia${otroDia ? " on" : ""}`}>
            <Calendar aria-hidden={true} focusable={false} />
            {otroDia ? <span aria-hidden="true">{dayLabel(fecha)}</span> : null}
            <input
              ref={dateRef}
              type="date"
              aria-label={t.app.fecha}
              value={fecha}
              max={todayKey()}
              onChange={(e) => setFecha(e.target.value || todayKey())}
              onClick={abrirCalendario}
              required
            />
          </label>
        </div>
      </Campo>

      {esTransferencia ? null : (
        <Campo nombre={t.app.categoria}>
          <div className="nr-sug" role="group" aria-label={t.app.categoria}>
            {sugeridas.map((sc) => {
              const Icono = iconoLucide(sc.icono);
              return (
                <button key={sc.id} type="button" className="nr-chip" aria-pressed={subcategoria === sc.id} onClick={() => setSubcategoria(subcategoria === sc.id ? "" : sc.id)}>
                  <span className="nr-chip-ic" style={{ background: colorSeguro(sc.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
                    <Icono size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
                  </span>
                  {sc.nombre}
                </button>
              );
            })}
            <SelectorCategoria grupos={grupos} valor={subcategoria} onCambio={setSubcategoria} deshabilitado={categorias === null} />
          </div>
        </Campo>
      )}

      <div className="nr-dos">
        <Campo nombre={esTransferencia && !pataFija ? tApuntar.desde : t.app.cuenta}>
          <label className={`cap-sel${cuenta ? " on" : ""}`}>
            <CreditCard aria-hidden={true} focusable={false} />
            <select
              aria-label={esTransferencia && !pataFija ? tApuntar.desde : t.app.cuenta}
              value={cuenta}
              disabled={cuentas === null || pataFija}
              title={laCuenta?.nombre}
              onChange={(e) => cambiarCuenta(e.target.value)}
              onKeyDown={alTeclear}
            >
              <option value="">{cuentas === null && !fallo ? t.cargando : esTransferencia && !pataFija ? tApuntar.desde : t.app.cuenta}</option>
              {opcionesCuenta.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.nombre} · {c.divisa}
                  {c.archivada ? ` · ${tCuentas.archivada}` : ""}
                </option>
              ))}
            </select>
            <ChevronDown aria-hidden={true} focusable={false} />
          </label>
        </Campo>
        {esTransferencia && !pataFija ? (
          <Campo nombre={tApuntar.hacia}>
            <label className={`cap-sel${destino ? " on" : ""}`}>
              <CreditCard aria-hidden={true} focusable={false} />
              <select aria-label={tApuntar.hacia} value={destino} disabled={cuentas === null} title={elDestino?.nombre} onChange={(e) => setDestino(e.target.value)} onKeyDown={alTeclear}>
                <option value="">{tApuntar.hacia}</option>
                {visibles
                  .filter((c) => c.id !== cuenta)
                  .map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.nombre} · {c.divisa}
                    </option>
                  ))}
              </select>
              <ChevronDown aria-hidden={true} focusable={false} />
            </label>
          </Campo>
        ) : null}
      </div>

      {fallo ? (
        <p className="err" role="alert">
          {tc.sinCuentas}{" "}
          <button className="btn-s" type="button" onClick={onReintentar}>
            {t.app.reintentar}
          </button>
        </p>
      ) : null}
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <div className="nr-botones">
        <button className="btn-p nr-enviar" type="submit" disabled={sending || faltanCuentas}>
          {enLaNube ? <Check aria-hidden={true} focusable={false} /> : <Send aria-hidden={true} focusable={false} />}
          {sending ? (enLaNube ? tApuntar.guardando : t.app.enviando) : registro ? tApuntar.guardar : editar ? t.app.guardar : tApuntar.guardar}
        </button>
        {editar || registro ? null : (
          <button className="btn-s nr-otro" type="button" disabled={sending || faltanCuentas} onClick={() => void send(true)} aria-keyshortcuts="Control+Enter Meta+Enter">
            <ListPlus aria-hidden={true} focusable={false} />
            {tApuntar.guardarYOtro}
          </button>
        )}
      </div>
      <p className="nr-nota">{pataFija ? tApuntar.soloNotaYFecha : enLaNube ? tApuntar.nota : t.app.apuntarNota}</p>
      {conIA && !favs.motivo ? (
        <button className="nr-fav-guardar" type="button" onClick={guardarComoFavorito} disabled={faltanCuentas}>
          <Star aria-hidden={true} focusable={false} />
          {tFavoritos.guardarComo}
        </button>
      ) : null}
    </Hoja>
    {/* Encima, como hermanas y no dentro: la hoja de Apuntar es un <form> y el envío del editor subiría hasta él. */}
      {verFavoritos ? (
        <HojaFavoritos
          desde="apuntar"
          cuentas={todas}
          categorias={categorias}
          onUsar={(f) => {
            setVerFavoritos(false);
            usarFavorito(f);
          }}
          onRegistrado={() => {
            setVerFavoritos(false);
            onSent(false);
          }}
          onClose={() => {
            setVerFavoritos(false);
            favs.recargar();
          }}
        />
      ) : null}
      {nuevoFavorito ? (
        <EditorFavorito
          favorito={null}
          inicial={nuevoFavorito}
          cuentas={todas}
          categorias={categorias}
          siguienteOrden={(favs.lista ?? []).reduce((m, f) => Math.max(m, f.orden + 1), 0)}
          onCerrar={() => setNuevoFavorito(null)}
          onGuardado={() => {
            setNuevoFavorito(null);
            favs.recargar();
          }}
        />
      ) : null}
    </>
  );
}
