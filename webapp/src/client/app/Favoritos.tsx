/**
 * Favoritos en la web (paridad 3/9): las plantillas de los gastos, ingresos y transferencias de siempre, las mismas del
 * iPhone (`FavoritePayment`), directo en la nube por las funciones de web7_01.
 *
 * - `FilaFavoritos`: la fila de Nuevo registro (`IconFavoritesRow` de la app). Solo los del tipo elegido, con su ícono y
 *   su nombre; tocar uno rellena el formulario. «Ver todos» abre la hoja.
 * - `HojaFavoritos`: la lista (`FavoritesListView`), desde Apuntar (elegir) o desde Ajustes (gestionar). Cada favorito
 *   completo (monto y cuenta; una transferencia, también destino) lleva «Registrar ahora»: guarda el registro con fecha
 *   de hoy sin abrir nada. «Ordenar» deja arrastrar las filas (y mover con flechas); el orden es el de la app y del iPhone. La
 *   papelera de la fila elimina, tras preguntar. Cada fila dice sus etiquetas y su necesidad.
 * - `EditorFavorito`: crear, editar y eliminar (`FavoriteEditorView`), con etiquetas y necesidad. Desde Apuntar, «Guardar como
 *   favorito» lo abre relleno con lo escrito. Con cambios, pregunta antes de cerrar.
 * - «Nuevo favorito» abre el asistente por pasos (`favoritos/Asistente.tsx`), y «Usar formulario» sigue en el editor.
 *
 * Con «Solo gastos» solo salen los de gasto, y los nuevos lo son (`FavoritesVisibility`, `FavoriteEditorTypeLogic`).
 *
 * Referencia de diseño: la propia app (Mobbin sin sesión el 18-dic-2026) y las hojas de Categorías de Ajustes
 * (`ajustes/Listas.tsx`): mismas filas, misma barra y la misma hoja de edición.
 *
 * Mientras Dan no aplique web7_01, la lista responde `escritura_apagada`: la fila de Apuntar no sale y la hoja lo dice.
 */
import { useCallback, useEffect, useId, useRef, useState, type PointerEvent as ReactPointerEvent, type ReactNode } from "react";
import { ArrowDown, ArrowLeftRight, ArrowUp, ArrowUpDown, Check, GripVertical, Pencil, Plus, Star, Trash2, X, Zap } from "lucide-react";
import { texts } from "../i18n";
import { tApuntar, tFavoritos as tf } from "../i18n/areas/apuntar";
import { tAjustes } from "../i18n/areas/ajustes";
import { tNuevo } from "../i18n/areas/nuevo-registro";
import { tRegistros } from "../i18n/areas/registros";
import { NOTA_MAX } from "../../worker/topes";
import {
  borrarFavorito,
  cambiosDeFavorito,
  cambiosDeOrden,
  crearMovimiento,
  favoritosDelTipo,
  getJson,
  guardarFavorito,
  listarFavoritos,
  listoParaRegistrar,
  llevarFavorito,
  motivoDeEscritura,
  moverFavorito,
  registroDeFavorito,
  type Categoria,
  type DatosFavorito,
  type Favorito,
  type Necesidad,
} from "./api";
import { moneyCompleto, todayKey } from "./format";
import { textoGuardado, type RecienGuardado } from "./Apuntar";
import { AsistenteFavorito } from "./favoritos/Asistente";
import { Pregunta, useDescartar } from "./Descartar";
import { BotonBorrar, Campo, Campos, Segmentos, textoDeFallo } from "./formulario";
import { Hoja } from "./Hoja";
import { importeDeLaCuenta } from "./importe";
import { usePreferencias } from "./preferencias";
import { favoritosALaVista, ordenConOcultos } from "./soloGastos";
import { recordarCuenta } from "./apuntar/cuentas";
import { COLOR_NECESIDAD, esNecesidad, SelectorNecesidad } from "./apuntar/edicion";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import { SelectorEtiquetas, useEtiquetas } from "./apuntar/SelectorEtiquetas";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "./simbolos";
import type { Cuentas as CuentasData } from "../../worker/lecturas/cuentas";
import "./ajustes/ajustes.css";
import "./favoritos.css";

const t = texts();
const ed = tAjustes.edicion;
const I = { "aria-hidden": true, focusable: false } as const;

/** Lo que los favoritos usan de una cuenta. */
export interface CuentaFav {
  id: string;
  nombre: string;
  divisa: string | null;
  archivada: boolean;
  icono: string;
  color: string | null;
}

/** La lista, o `null` mientras llega, o el motivo de que no llegara (`apagada`: web7_01 aún sin aplicar). */
export function useFavoritos(activo = true): {
  lista: Favorito[] | null;
  motivo: string | null;
  recargar: () => void;
} {
  const [lista, setLista] = useState<Favorito[] | null>(null);
  const [motivo, setMotivo] = useState<string | null>(null);
  const [vuelta, setVuelta] = useState(0);
  useEffect(() => {
    if (!activo) return;
    let vivo = true;
    setMotivo(null);
    listarFavoritos().then(
      (r) => vivo && setLista(r.favoritos),
      (err: unknown) => {
        if (!vivo) return;
        setLista(null);
        setMotivo(motivoDeEscritura(err));
      },
    );
    return () => {
      vivo = false;
    };
  }, [activo, vuelta]);
  return {
    lista,
    motivo,
    recargar: useCallback(() => setVuelta((v) => v + 1), []),
  };
}

/** Las cuentas para la hoja desde Ajustes, que no tiene las del Panel: las de `/api/cuentas`, con sus líneas. */
function useCuentasPropias(dadas: readonly CuentaFav[] | null | undefined): CuentaFav[] | null {
  const [propias, setPropias] = useState<CuentaFav[] | null>(null);
  useEffect(() => {
    if (dadas) return;
    let vivo = true;
    getJson<CuentasData>("/api/cuentas").then(
      (r) =>
        vivo &&
        setPropias(
          (r.cuentas ?? [])
            .flatMap((g) => [g, ...(g.lineas ?? [])])
            .map((c) => ({
              id: c.id,
              nombre: c.nombre,
              divisa: c.divisa,
              archivada: c.archivada,
              icono: c.icono,
              color: c.color,
            })),
        ),
      () => vivo && setPropias([]),
    );
    return () => {
      vivo = false;
    };
  }, [dadas]);
  return dadas ? [...dadas] : propias;
}

/** El ícono y el color de un favorito (`FavoriteChipStyle`): los de su categoría; una transferencia, los de su destino o ⇄. */
export function estiloDe(
  f: Favorito,
  cuentas: readonly CuentaFav[] | null,
  categorias: readonly Categoria[] | null,
): { icono: string | null; color: string; transferencia: boolean } {
  if (f.tipo === "transferencia") {
    const d = cuentas?.find((c) => c.id === f.destino);
    return d
      ? {
          icono: d.icono,
          color: colorSeguro(d.color, COLOR_POR_DEFECTO),
          transferencia: false,
        }
      : { icono: null, color: "#5E5CE6", transferencia: true };
  }
  for (const c of categorias ?? []) {
    const s = c.subcategorias.find((x) => x.id === f.subcategoria);
    if (s)
      return {
        icono: s.icono ?? c.icono ?? "star.fill",
        color: colorSeguro(c.color ?? s.color, COLOR_POR_DEFECTO),
        transferencia: false,
      };
  }
  return { icono: "star.fill", color: COLOR_POR_DEFECTO, transferencia: false };
}

/** La necesidad con la que se registrará: la suya o la de su categoría. `null` si no es un gasto o no tiene. */
export function necesidadDe(f: Pick<Favorito, "tipo" | "naturaleza" | "subcategoria">, categorias: readonly Categoria[] | null): Necesidad | null {
  if (f.tipo !== "gasto") return null;
  const suya = f.naturaleza ?? (categorias ?? []).flatMap((c) => c.subcategorias).find((x) => x.id === f.subcategoria)?.naturaleza;
  return esNecesidad(suya) && suya !== "sin_clasificacion" ? suya : null;
}

/** Cuántas etiquetas dice una fila; las demás, en «+2». */
const ETIQUETAS_EN_FILA = 3;

function Icono({
  f,
  cuentas,
  categorias,
  tam = 28,
}: {
  f: Favorito;
  cuentas: readonly CuentaFav[] | null;
  categorias: readonly Categoria[] | null;
  tam?: number;
}) {
  const e = estiloDe(f, cuentas, categorias);
  const Ic = e.transferencia ? ArrowLeftRight : iconoLucide(e.icono);
  return (
    <span className="fav-ic" style={{ background: e.color, width: tam, height: tam }} aria-hidden="true">
      <Ic aria-hidden={true} focusable={false} />
    </span>
  );
}

// ─── La fila de Nuevo registro ─────────────────────────────────────────────────────────────────────────────────

export function FilaFavoritos({
  favoritos,
  tipo,
  elegido,
  cuentas,
  categorias,
  onUsar,
  onVerTodos,
}: {
  favoritos: readonly Favorito[];
  tipo: Favorito["tipo"];
  elegido: string | null;
  cuentas: readonly CuentaFav[] | null;
  categorias: readonly Categoria[] | null;
  onUsar: (f: Favorito) => void;
  onVerTodos: () => void;
}) {
  const uid = useId();
  const del = favoritosDelTipo(favoritos, tipo);
  if (del.length === 0) return null;
  return (
    <div className="fav-fila" role="group" aria-labelledby={`${uid}-t`}>
      <div className="fav-fila-h">
        <span id={`${uid}-t`}>{tf.titulo}</span>
        <button type="button" className="fav-ver" onClick={onVerTodos}>
          {tf.verTodos}
        </button>
      </div>
      <div className="fav-chips">
        {del.map((f) => (
          <button
            key={f.id}
            type="button"
            className="nr-chip fav-chip"
            aria-pressed={elegido === f.id}
            aria-label={tf.usar(f.nombre)}
            title={f.nombre}
            onClick={() => onUsar(f)}
          >
            <Icono f={f} cuentas={cuentas} categorias={categorias} tam={22} />
            <span className="fav-chip-n">{f.nombre}</span>
          </button>
        ))}
      </div>
    </div>
  );
}

// ─── La hoja con la lista ──────────────────────────────────────────────────────────────────────────────────────

/** Qué hoja de edición está abierta encima de la lista: un favorito, uno nuevo con lo respondido en el asistente, o ninguna. */
type Edicion = { f: Favorito | null; inicial?: InicialFavorito } | null;

export function HojaFavoritos({
  desde,
  cuentas: dadas,
  categorias,
  onUsar,
  onRegistrado,
  onClose,
}: {
  /** `apuntar`: tocar uno lo usa. `ajustes`: tocar uno lo edita. */
  desde: "apuntar" | "ajustes";
  cuentas?: readonly CuentaFav[] | null;
  categorias: readonly Categoria[] | null;
  onUsar?: (f: Favorito) => void;
  /** Se guardó un registro con «Registrar ahora». */
  onRegistrado?: (nuevo: RecienGuardado) => void;
  onClose: () => void;
}) {
  const { lista, motivo, recargar } = useFavoritos();
  const cuentas = useCuentasPropias(dadas);
  const [edicion, setEdicion] = useState<Edicion>(null);
  const [creando, setCreando] = useState(false);
  /** El que se va a eliminar desde la lista, mientras se pregunta. */
  const [borrando, setBorrando] = useState<Favorito | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [etiquetas] = useEtiquetas();
  const filas = useRef<HTMLUListElement>(null);
  /** Se está arrastrando: el orden de antes, para guardar solo lo que cambió al soltar. */
  const arrastre = useRef<{ id: string; antes: Favorito[] } | null>(null);
  const [arrastrado, setArrastrado] = useState<string | null>(null);
  const [ordenando, setOrdenando] = useState(false);
  /** El orden pintado mientras se guarda; `null`: el de la lista. */
  const [orden, setOrden] = useState<Favorito[] | null>(null);
  const [aviso, setAviso] = useState<{ texto: string; error?: boolean } | null>(null);
  const [registrando, setRegistrando] = useState<string | null>(null);
  useEffect(() => setOrden(null), [lista]);
  const todos = orden ?? lista ?? [];
  const favoritos = favoritosALaVista(todos, usePreferencias().soloGastos);

  const guardado = (mensaje: string) => {
    setEdicion(null);
    setCreando(false);
    setAviso({ texto: mensaje });
    recargar();
  };

  const eliminar = async () => {
    if (!borrando || ocupado) return;
    setOcupado(true);
    try {
      await borrarFavorito(borrando.id);
      guardado(tf.borrado);
    } catch (err) {
      setAviso({ texto: textoDeFallo(err, ERRORES), error: true });
    } finally {
      setOcupado(false);
      setBorrando(null);
    }
  };

  const mover = (id: string, paso: -1 | 1) => guardarOrden(todos, ordenConOcultos(todos, moverFavorito(favoritos, id, paso)));

  /** Arrastrar por el asa, con el ratón o con el dedo: la fila sigue al puntero y el orden se guarda al soltar. */
  const empezarArrastre = (e: ReactPointerEvent<HTMLElement>, id: string) => {
    if (e.button !== 0) return;
    e.preventDefault();
    e.currentTarget.setPointerCapture(e.pointerId);
    arrastre.current = { id, antes: todos };
    setArrastrado(id);
  };
  const alArrastrar = (e: ReactPointerEvent<HTMLElement>) => {
    const suyo = arrastre.current;
    if (!suyo || !filas.current) return;
    const cajas = [...filas.current.children].map((x) => x.getBoundingClientRect());
    // La posición es la de la fila cuya mitad ya pasó el puntero.
    const a = cajas.filter((c) => e.clientY > c.top + c.height / 2).length;
    const desde = favoritos.findIndex((f) => f.id === suyo.id);
    const hasta = Math.min(favoritos.length - 1, a > desde ? a - 1 : a);
    if (hasta !== desde) setOrden(ordenConOcultos(todos, llevarFavorito(favoritos, suyo.id, hasta)));
  };
  const soltar = (guarda: boolean) => {
    const suyo = arrastre.current;
    arrastre.current = null;
    setArrastrado(null);
    if (!suyo) return;
    if (guarda) guardarOrden(suyo.antes, todos);
    else setOrden(suyo.antes);
  };

  const guardarOrden = (antes: Favorito[], despues: Favorito[]) => {
    // Lo que se guarda es la posición de cada uno: los del iPhone pueden traer órdenes repetidos o con huecos.
    const cambios = cambiosDeOrden(antes, despues);
    if (cambios.length === 0) return;
    setOrden(despues.map((f, i) => ({ ...f, orden: i })));
    Promise.all(cambios.map((c) => guardarFavorito(c))).then(
      () => setAviso({ texto: ed.ordenGuardado }),
      (err: unknown) => {
        setAviso({ texto: textoDeFallo(err, {}), error: true });
        recargar();
      },
    );
  };

  const registrar = async (f: Favorito) => {
    const datos = cuentas ? registroDeFavorito(f, cuentas, todayKey(), tApuntar) : null;
    if (!datos || registrando) return;
    setRegistrando(f.id);
    setAviso(null);
    try {
      const { id } = await crearMovimiento(datos);
      recordarCuenta(datos.cuenta);
      const texto = textoGuardado(datos, datos.divisa ?? cuentas!.find((c) => c.id === datos.cuenta)?.divisa ?? "");
      setAviso({ texto });
      onRegistrado?.({ id, texto });
    } catch (err) {
      setAviso({ texto: textoDeFallo(err, {}), error: true });
    } finally {
      setRegistrando(null);
    }
  };

  let cuerpo: ReactNode;
  if (motivo) {
    cuerpo = (
      <div className="aj-grupo">
        <div className="aj-fila" role="alert">
          <span className="aj-t err">{motivo === "apagada" ? tApuntar.noGuardado.apagada : t.app.noCargo}</span>
          <button className="btn-s" type="button" onClick={recargar}>
            {t.app.reintentar}
          </button>
        </div>
      </div>
    );
  } else if (lista === null) {
    cuerpo = (
      <div className="aj-grupo" aria-busy="true">
        <div className="aj-fila">
          <div className="skel" />
        </div>
      </div>
    );
  } else if (favoritos.length === 0) {
    cuerpo = (
      <div className="fav-vacio">
        <span className="fav-vacio-ic" aria-hidden="true">
          <Star {...I} />
        </span>
        <b>{tf.vacio}</b>
        <p>{tf.vacioNota}</p>
      </div>
    );
  } else {
    cuerpo = (
      <ul className="aj-grupo cat-lista fav-lista" ref={filas}>
        {favoritos.map((f, i) => {
          const cuenta = cuentas?.find((c) => c.id === f.cuenta);
          const destino = f.tipo === "transferencia" ? cuentas?.find((c) => c.id === f.destino) : undefined;
          const divisa = f.divisa ?? cuenta?.divisa ?? null;
          const linea = [
            f.importe !== null && divisa ? moneyCompleto(f.importe, divisa) : f.importe !== null ? f.importe.toFixed(2) : tf.sinMonto,
            destino && cuenta ? `${cuenta.nombre} → ${destino.nombre}` : cuenta?.nombre,
          ]
            .filter(Boolean)
            .join(" · ");
          const suyas = (etiquetas ?? []).filter((e) => f.etiquetas.includes(e.id));
          const necesidad = necesidadDe(f, categorias);
          const listo = !!cuentas && listoParaRegistrar(f, cuentas);
          const usar = () => (desde === "apuntar" && onUsar ? onUsar(f) : setEdicion({ f }));
          return (
            <li key={f.id} className={`cat-par${arrastrado === f.id ? " fav-arrastra" : ""}`}>
              {ordenando ? (
                <span
                  className="fav-asa"
                  aria-hidden="true"
                  onPointerDown={(e) => empezarArrastre(e, f.id)}
                  onPointerMove={alArrastrar}
                  onPointerUp={() => soltar(true)}
                  onPointerCancel={() => soltar(false)}
                >
                  <GripVertical {...I} />
                </span>
              ) : null}
              <button
                type="button"
                className="cat-fila fav-btn"
                onClick={usar}
                disabled={ordenando}
                aria-label={desde === "apuntar" ? tf.usar(f.nombre) : `${tf.editar}: ${f.nombre}`}
              >
                <Icono f={f} cuentas={cuentas} categorias={categorias} />
                <span className="cat-n fav-n">
                  <b>{f.nombre}</b>
                  <span className={f.tipo === "ingreso" ? "fav-l in" : "fav-l"}>{linea}</span>
                  {suyas.length > 0 || necesidad ? (
                    <span className="fav-l fav-mas">
                      {necesidad ? (
                        <span className="fav-nec" style={{ ["--dot" as string]: COLOR_NECESIDAD[necesidad] }}>
                          {t.app.necesidades[necesidad]}
                        </span>
                      ) : null}
                      {suyas.slice(0, ETIQUETAS_EN_FILA).map((e) => (
                        <span key={e.id}>#{e.nombre}</span>
                      ))}
                      {suyas.length > ETIQUETAS_EN_FILA ? <span>+{suyas.length - ETIQUETAS_EN_FILA}</span> : null}
                    </span>
                  ) : null}
                </span>
              </button>
              <span className="cat-lado">
                {ordenando ? (
                  <>
                    <button className="ib cat-ed" type="button" disabled={i === 0} onClick={() => mover(f.id, -1)} aria-label={`${ed.subir}: ${f.nombre}`}>
                      <ArrowUp {...I} />
                    </button>
                    <button
                      className="ib cat-ed"
                      type="button"
                      disabled={i === favoritos.length - 1}
                      onClick={() => mover(f.id, 1)}
                      aria-label={`${ed.bajar}: ${f.nombre}`}
                    >
                      <ArrowDown {...I} />
                    </button>
                  </>
                ) : (
                  <>
                    {listo ? (
                      <button
                        className="btn-s fav-ya"
                        type="button"
                        disabled={registrando !== null}
                        aria-busy={registrando === f.id}
                        onClick={() => void registrar(f)}
                        aria-label={tf.registrarAhoraDe(f.nombre)}
                        title={tf.registrarAhoraDe(f.nombre)}
                      >
                        <Zap {...I} />
                        <span>{tf.registrarAhora}</span>
                      </button>
                    ) : null}
                    {desde === "apuntar" ? (
                      <button className="ib cat-ed" type="button" onClick={() => setEdicion({ f })} aria-label={`${tf.editar}: ${f.nombre}`}>
                        <Pencil {...I} />
                      </button>
                    ) : null}
                    <button className="ib cat-ed" type="button" onClick={() => setBorrando(f)} aria-label={`${tf.borrar}: ${f.nombre}`} title={tf.borrar}>
                      <Trash2 {...I} />
                    </button>
                  </>
                )}
              </span>
            </li>
          );
        })}
      </ul>
    );
  }

  const siguienteOrden = todos.reduce((m, f) => Math.max(m, f.orden + 1), 0);
  return (
    <Hoja className="cat-sheet fav-sheet" etiquetadaPor="fav-titulo" onClose={onClose}>
      <div className="det-h">
        <h2 id="fav-titulo">{tf.titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <div className="cat-barra">
        {favoritos.length > 1 ? (
          <button className="btn-s" type="button" aria-pressed={ordenando} onClick={() => setOrdenando((v) => !v)}>
            {ordenando ? <Check {...I} /> : <ArrowUpDown {...I} />}
            {ordenando ? ed.listo : ed.ordenar}
          </button>
        ) : null}
        {ordenando ? null : (
          <button className="btn-p" type="button" disabled={lista === null} onClick={() => setCreando(true)}>
            <Plus {...I} />
            {tf.nuevo}
          </button>
        )}
      </div>
      {favoritos.length > 0 ? <p className="aj-pie cat-nota">{ordenando ? tNuevo.arrastra : tf.nota}</p> : null}
      {aviso ? (
        <p className={aviso.error ? "fm-error cat-aviso" : "aj-pie cat-aviso"} role={aviso.error ? "alert" : "status"}>
          {aviso.texto}
        </p>
      ) : null}
      {cuerpo}
      {creando ? (
        <AsistenteFavorito
          cuentas={cuentas}
          categorias={categorias}
          divisaPreferida={cuentas?.find((c) => !c.archivada)?.divisa ?? null}
          siguienteOrden={siguienteOrden}
          onFormulario={(inicial) => {
            setCreando(false);
            setEdicion({ f: null, inicial });
          }}
          onCerrar={() => setCreando(false)}
          onGuardado={guardado}
        />
      ) : null}
      {borrando ? (
        <Pregunta titulo={tf.borrarTitulo} nota={`${borrando.nombre}. ${tf.borrarNota}`} si={tf.borrar} no={ed.cancelar} ocupado={ocupado} onSi={() => void eliminar()} onNo={() => setBorrando(null)} />
      ) : null}
      {edicion ? (
        <EditorFavorito
          favorito={edicion.f}
          inicial={edicion.inicial}
          cuentas={cuentas}
          categorias={categorias}
          siguienteOrden={siguienteOrden}
          onCerrar={() => setEdicion(null)}
          onGuardado={guardado}
        />
      ) : null}
    </Hoja>
  );
}

// ─── Crear, editar y eliminar ──────────────────────────────────────────────────────────────────────────────────

const ERRORES = {
  nombre: tf.faltaNombre,
  importe: tApuntar.noGuardado.otro,
  cuenta: tApuntar.noGuardado.cuenta,
  destino: tApuntar.noGuardado.cuenta_destino,
  no_existe: tf.noExiste,
};

/** Lo que el editor trae escrito: un favorito, o lo de Nuevo registro para «Guardar como favorito». */
export type InicialFavorito = Partial<Omit<Favorito, "id" | "orden">>;

export function EditorFavorito({
  favorito,
  inicial,
  cuentas,
  categorias,
  siguienteOrden,
  onCerrar,
  onGuardado,
}: {
  favorito: Favorito | null;
  inicial?: InicialFavorito;
  cuentas: readonly CuentaFav[] | null;
  categorias: readonly Categoria[] | null;
  siguienteOrden: number;
  onCerrar: () => void;
  onGuardado: (mensaje: string) => void;
}) {
  const base = favorito ?? inicial ?? {};
  const { soloGastos } = usePreferencias();
  const [tipo, setTipo] = useState<Favorito["tipo"]>(base.tipo ?? "gasto");
  const [nombre, setNombre] = useState(base.nombre ?? "");
  const [monto, setMonto] = useState(base.importe ? base.importe.toFixed(2) : "");
  const [cuenta, setCuenta] = useState(base.cuenta ?? "");
  const [destino, setDestino] = useState(base.destino ?? "");
  const [subcategoria, setSubcategoria] = useState(base.subcategoria ?? "");
  const [nota, setNota] = useState(base.nota ?? "");
  const [etiquetas, setEtiquetas] = useState<string[]>(base.etiquetas ?? []);
  const [naturaleza, setNaturaleza] = useState<string | null>(base.naturaleza ?? null);
  const [catalogo, agregarEtiqueta] = useEtiquetas();
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const ref = useRef<HTMLInputElement | null>(null);
  const uid = useId();

  const todas = cuentas ?? [];
  // Una cuenta archivada después de guardar el favorito se conserva (solo ella), como en Nuevo registro.
  const opciones = todas.filter((c) => !c.archivada || c.id === base.cuenta || c.id === base.destino);
  const grupos = (categorias ?? []).filter((c) => !c.oculta && c.es_ingreso === (tipo === "ingreso") && c.subcategorias.some((s) => !s.oculta));
  const esTransferencia = tipo === "transferencia";
  const deCategoria = grupos.flatMap((c) => c.subcategorias).find((x) => x.id === subcategoria)?.naturaleza;
  // «Guardar como favorito» llega ya relleno: cerrarlo sin tocar nada no pierde lo escrito, que sigue en el registro.
  const huella = JSON.stringify([tipo, nombre.trim(), monto.trim(), cuenta, destino, subcategoria, nota.trim(), etiquetas, naturaleza]);
  const [alAbrir] = useState(huella);
  const { intentar: cerrar, pregunta } = useDescartar(huella !== alAbrir, onCerrar);

  const enviar = async () => {
    if (ocupado) return;
    if (!nombre.trim()) {
      setError(tf.faltaNombre);
      ref.current?.focus();
      return;
    }
    let importe: number | null = null;
    if (monto.trim()) {
      importe = importeDeLaCuenta(monto);
      if (importe === null) {
        setError(t.grp.errores.importe!);
        return;
      }
    }
    if (esTransferencia && destino && destino === cuenta) {
      setError(tApuntar.noGuardado.cuenta_destino);
      return;
    }
    const laCuenta = todas.find((c) => c.id === cuenta);
    const ahora: Omit<DatosFavorito, "id"> = {
      nombre: nombre.trim(),
      tipo,
      importe,
      nota: nota.trim() || null,
      cuenta: cuenta || null,
      destino: esTransferencia ? destino || null : null,
      subcategoria: esTransferencia ? null : subcategoria || null,
      // La divisa sigue a la cuenta, como en la app; sin cuenta, la que tuviera.
      divisa: laCuenta?.divisa ?? base.divisa ?? null,
      etiquetas: esTransferencia ? [] : etiquetas,
      naturaleza: tipo === "gasto" && subcategoria ? naturaleza : null,
    };
    const datos: DatosFavorito = favorito
      ? cambiosDeFavorito(favorito, ahora)
      : {
          ...ahora,
          orden: siguienteOrden,
        };
    setOcupado(true);
    setError(null);
    try {
      if (!favorito || Object.keys(datos).length > 1) await guardarFavorito(datos);
      onGuardado(tf.guardado);
    } catch (err) {
      setError(textoDeFallo(err, ERRORES));
    } finally {
      setOcupado(false);
    }
  };

  const borrar = async () => {
    if (!favorito || ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await borrarFavorito(favorito.id);
      onGuardado(tf.borrado);
    } catch (err) {
      setError(textoDeFallo(err, ERRORES));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <>
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={cerrar} onSubmit={() => void enviar()} inicial={ref}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{favorito ? tf.editar : tf.nuevo}</h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <div className="fm-form">
        <Campos>
          {soloGastos ? null : (
            <Segmentos
              etiqueta={t.app.tipo}
              opciones={[
                { v: "gasto", texto: t.app.gasto },
                { v: "ingreso", texto: t.app.ingreso },
                { v: "transferencia", texto: tApuntar.transferencia },
              ]}
              valor={tipo}
              onChange={(v) => {
                setTipo(v);
                setSubcategoria("");
                setNaturaleza(null);
              }}
            />
          )}
          <Campo etiqueta={ed.nombre} htmlFor={`${uid}-n`}>
            <input
              id={`${uid}-n`}
              ref={ref}
              value={nombre}
              onChange={(e) => setNombre(e.target.value)}
              placeholder={tf.nombre}
              maxLength={120}
              autoComplete="off"
              required
            />
          </Campo>
          <Campo etiqueta={tf.montoOpcional} htmlFor={`${uid}-m`}>
            <input
              id={`${uid}-m`}
              inputMode="decimal"
              value={monto}
              onChange={(e) => setMonto(e.target.value)}
              placeholder="0.00"
              maxLength={40}
              autoComplete="off"
            />
          </Campo>
        </Campos>
        <Campos>
          <Campo etiqueta={esTransferencia ? tNuevo.origen : t.app.cuenta} htmlFor={`${uid}-c`}>
            <select id={`${uid}-c`} value={cuenta} disabled={cuentas === null} onChange={(e) => setCuenta(e.target.value)}>
              <option value="">{cuentas === null ? t.cargando : "—"}</option>
              {opciones.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.nombre}
                  {c.divisa ? ` · ${c.divisa}` : ""}
                </option>
              ))}
            </select>
          </Campo>
          {esTransferencia ? (
            <Campo etiqueta={tNuevo.destino} htmlFor={`${uid}-d`}>
              <select id={`${uid}-d`} value={destino} disabled={cuentas === null} onChange={(e) => setDestino(e.target.value)}>
                <option value="">—</option>
                {opciones
                  .filter((c) => c.id !== cuenta)
                  .map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.nombre}
                      {c.divisa ? ` · ${c.divisa}` : ""}
                    </option>
                  ))}
              </select>
            </Campo>
          ) : (
            <div className="fm-campo fav-cat">
              <span>{t.app.categoria}</span>
              <SelectorCategoria grupos={grupos} valor={subcategoria} onCambio={(id) => {
                  // Otra categoría trae su necesidad.
                  if (id !== subcategoria) setNaturaleza(null);
                  setSubcategoria(id);
                }} deshabilitado={categorias === null} ninguna={t.app.sinCategoria} />
            </div>
          )}
          <Campo etiqueta={t.app.descripcion} htmlFor={`${uid}-o`}>
            <input id={`${uid}-o`} value={nota} onChange={(e) => setNota(e.target.value)} placeholder={tf.descripcion} maxLength={NOTA_MAX} autoComplete="off" />
          </Campo>
          {tipo === "gasto" && subcategoria ? (
            <Campo etiqueta={tRegistros.necesidad} columna>
              <SelectorNecesidad valor={naturaleza} deCategoria={esNecesidad(deCategoria) ? deCategoria : "sin_clasificacion"} nombre={tRegistros.necesidad} onCambio={setNaturaleza} />
            </Campo>
          ) : null}
          {esTransferencia ? null : (
            <Campo etiqueta={t.app.etiquetas} columna>
              <SelectorEtiquetas catalogo={catalogo} elegidas={etiquetas} onCambio={setEtiquetas} onCrear={agregarEtiqueta} />
            </Campo>
          )}
        </Campos>
        <p className="aj-pie">{tipo === "transferencia" ? tf.faltaParaRegistrar : tf.faltaParaRegistrarConCategoria}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          {favorito ? (
            <span className="fm-izq" title={tf.borrarNota}>
              <BotonBorrar texto={tf.borrar} seguro={tf.borrarTitulo} ocupado={ocupado} onBorrar={() => void borrar()} />
            </span>
          ) : null}
          <button className="btn-s" type="button" onClick={cerrar}>
            {ed.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? ed.guardando : favorito ? ed.guardar : ed.crear}
          </button>
        </div>
      </div>
    </Hoja>
    {pregunta}
    </>
  );
}
