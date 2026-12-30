/**
 * «Nuevo favorito» paso a paso (NUEVO-35), como `AsistenteFavoritoView` de la app: una pregunta por pantalla con lo de siempre ya
 * elegido, «Usar formulario» arriba y, al final, el resumen que crea. Las etiquetas, la necesidad y la nota no se preguntan: van en el
 * formulario. Las reglas, en `pasos.ts`.
 */
import { useEffect, useMemo, useRef, useState } from "react";
import { ArrowDownCircle, ArrowLeft, ArrowLeftRight, ArrowUpCircle, Check, CreditCard, Star, Tag, X, type LucideIcon } from "lucide-react";
import { texts } from "../../i18n";
import { tApuntar, tFavoritos as tf } from "../../i18n/areas/apuntar";
import { tAjustes } from "../../i18n/areas/ajustes";
import { tNuevo } from "../../i18n/areas/nuevo-registro";
import { getJson, guardarFavorito, type Categoria, type Movimiento } from "../api";
import type { CuentaFav, InicialFavorito } from "../Favoritos";
import { categoriasRecientes } from "../apuntar/menciones";
import { opcionesDe, SelectorCategoria } from "../apuntar/SelectorCategoria";
import { useDescartar } from "../Descartar";
import { moneyCompleto, moneyParts } from "../format";
import { textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { importeDeLaCuenta } from "../importe";
import { usePreferencias } from "../preferencias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "../simbolos";
import { destinoSugerido, pasosDe, puedeSeguir, type Paso, type Respuestas } from "./pasos";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;
const ICONO_TIPO = { gasto: ArrowUpCircle, ingreso: ArrowDownCircle, transferencia: ArrowLeftRight } as const;

function Opcion({ titulo, nota, Icono, color, elegida, onClick }: { titulo: string; nota?: string | null; Icono: LucideIcon; color?: string | null; elegida: boolean; onClick: () => void }) {
  return (
    <button type="button" role="radio" aria-checked={elegida} className="fasis-op" onClick={onClick}>
      <span className="fav-ic" style={{ background: colorSeguro(color, COLOR_POR_DEFECTO), width: 34, height: 34 }} aria-hidden="true">
        <Icono {...I} />
      </span>
      <span className="fasis-op-t">
        <b>{titulo}</b>
        {nota ? <small>{nota}</small> : null}
      </span>
      {elegida ? <Check className="fasis-ok" {...I} /> : null}
    </button>
  );
}

export function AsistenteFavorito({ cuentas, categorias, divisaPreferida, siguienteOrden, onFormulario, onCerrar, onGuardado }: {
  cuentas: readonly CuentaFav[] | null;
  categorias: readonly Categoria[] | null;
  /** La del monto mientras no hay cuenta. `null`: no se sabe, y va sin símbolo. */
  divisaPreferida: string | null;
  siguienteOrden: number;
  /** «Usar formulario», con lo respondido. */
  onFormulario: (inicial: InicialFavorito) => void;
  onCerrar: () => void;
  onGuardado: (mensaje: string) => void;
}) {
  const { soloGastos } = usePreferencias();
  const vacias: Respuestas = { tipo: "gasto", subcategoria: "", nombre: "", monto: "", cuenta: "", destino: "" };
  const [r, setR] = useState(vacias);
  const [paso, setPaso] = useState<Paso>(soloGastos ? "categoria" : "tipo");
  /** El nombre propuesto (el de la categoría) se cambia con ella hasta que la persona escribe el suyo. */
  const [nombreSuyo, setNombreSuyo] = useState(false);
  /** Se llegó desde el resumen a cambiar una respuesta: «Siguiente» vuelve a él. */
  const [desdeResumen, setDesdeResumen] = useState(false);
  const [ultimos, setUltimos] = useState<Movimiento[]>([]);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const campo = useRef<HTMLInputElement>(null);
  const pregunta = useRef<HTMLHeadingElement>(null);
  const pasos = pasosDe(r.tipo, soloGastos);
  const i = Math.max(0, pasos.indexOf(paso));
  const poner = (c: Partial<Respuestas>) => {
    setR((x) => ({ ...x, ...c }));
    setError(null);
  };

  useEffect(() => {
    let vigente = true;
    getJson<{ movimientos: Movimiento[] }>("/api/registros?limite=200").then(
      (x) => vigente && setUltimos(x.movimientos),
      () => {
        // Sin las recientes se elige con el buscador.
      },
    );
    return () => {
      vigente = false;
    };
  }, []);
  // Cada pregunta se anuncia: el foco va a su campo o, si no tiene, a ella.
  useEffect(() => (campo.current ?? pregunta.current)?.focus(), [paso]);

  const vivas = (cuentas ?? []).filter((c) => !c.archivada);
  const cuenta = vivas.find((c) => c.id === r.cuenta);
  const destino = vivas.find((c) => c.id === r.destino);
  const grupos = useMemo(() => (categorias ?? []).filter((c) => !c.oculta && c.es_ingreso === (r.tipo === "ingreso") && c.subcategorias.some((s) => !s.oculta)), [categorias, r.tipo]);
  const opciones = useMemo(() => opcionesDe(grupos), [grupos]);
  const elegida = opciones.find((o) => o.id === r.subcategoria);
  const cuatro = categoriasRecientes(ultimos, r.tipo, new Set(opciones.map((o) => o.id)))
    .slice(0, 4)
    .flatMap((id) => opciones.find((o) => o.id === id) ?? []);
  const aLaVista = elegida && !cuatro.includes(elegida) ? [elegida, ...cuatro] : cuatro;
  const divisa = cuenta?.divisa ?? divisaPreferida;
  const importe = r.monto.trim() ? importeDeLaCuenta(r.monto) : null;
  const dicho = (n: number) => (divisa ? moneyCompleto(n, divisa) : n.toFixed(2));

  const irA = (p: Paso) => {
    if (p === "nombre" && !nombreSuyo) setR((x) => ({ ...x, nombre: x.tipo === "transferencia" ? tApuntar.transferencia : (elegida?.nombre ?? "") }));
    if (p === "destino") setR((x) => ({ ...x, destino: destinoSugerido(x.destino, x.cuenta, vivas.map((c) => c.id)) }));
    setPaso(p);
  };
  const inicial = (): InicialFavorito => ({
    tipo: r.tipo,
    nombre: r.nombre.trim(),
    importe,
    cuenta: r.cuenta || null,
    destino: r.tipo === "transferencia" ? r.destino || null : null,
    subcategoria: r.tipo === "transferencia" ? null : r.subcategoria || null,
    divisa: cuenta?.divisa ?? null,
  });
  const seguir = async () => {
    if (ocupado || !puedeSeguir(paso, r)) return;
    if (paso !== "resumen") {
      // De vuelta al resumen, salvo que ahora falte una respuesta (otro tipo tiene otras preguntas).
      if (desdeResumen && puedeSeguir("resumen", r)) return irA("resumen");
      return irA(pasos[i + 1]!);
    }
    setOcupado(true);
    setError(null);
    try {
      await guardarFavorito({ ...inicial(), nombre: r.nombre.trim(), tipo: r.tipo, orden: siguienteOrden });
      onGuardado(tf.guardado);
    } catch (err) {
      setError(textoDeFallo(err, { nombre: tf.faltaNombre, importe: tApuntar.noGuardado.otro, cuenta: tApuntar.noGuardado.cuenta, destino: tApuntar.noGuardado.cuenta_destino }));
      setOcupado(false);
    }
  };
  const cambiar = (p: Paso) => {
    setDesdeResumen(true);
    irA(p);
  };
  const { intentar, pregunta: descarte } = useDescartar(i > 0 || JSON.stringify(r) !== JSON.stringify(vacias), onCerrar, tNuevo.descartarFavorito, tNuevo.aSePierde);

  const porTipo = <T,>(gasto: T, ingreso: T, transferencia: T): T => (r.tipo === "gasto" ? gasto : r.tipo === "ingreso" ? ingreso : transferencia);
  const [titulo, nota] = {
    tipo: [tNuevo.aTipo, tNuevo.aTipoNota],
    categoria: [tNuevo.aCategoria, tNuevo.aCategoriaNota],
    nombre: [tNuevo.aNombre, tNuevo.aNombreNota],
    monto: [porTipo(tNuevo.aMontoGasto, tNuevo.aMontoIngreso, tNuevo.aMontoTransferencia), tNuevo.aMontoNota],
    cuenta: [porTipo(tNuevo.aCuentaGasto, tNuevo.aCuentaIngreso, tNuevo.aCuentaTransferencia), tNuevo.aCuentaNota],
    destino: [tNuevo.aDestino, tNuevo.aDestinoNota],
    resumen: [tNuevo.aResumen, tNuevo.aResumenNota],
  }[paso] as [string, string];
  const nombreTipo = { gasto: t.app.gasto, ingreso: t.app.ingreso, transferencia: tApuntar.transferencia };
  const deCuentas = (valor: string, menos: string, alElegir: (id: string) => void) => (
    <>
      {vivas
        .filter((c) => c.id !== menos)
        .map((c) => (
          <Opcion key={c.id} titulo={c.nombre} nota={c.divisa} Icono={iconoLucide(c.icono)} color={c.color} elegida={valor === c.id} onClick={() => alElegir(c.id)} />
        ))}
      <Opcion titulo={tNuevo.aSinCuenta} nota={tNuevo.aAlUsarlo} Icono={CreditCard} color="#8E8E93" elegida={valor === ""} onClick={() => alElegir("")} />
    </>
  );
  const filas: [Paso, string, string][] = [
    ...(soloGastos ? [] : [["tipo", t.app.tipo, nombreTipo[r.tipo]] as [Paso, string, string]]),
    ...(r.tipo === "transferencia" ? [] : [["categoria", t.app.categoria, elegida?.nombre ?? tNuevo.aSinCategoria] as [Paso, string, string]]),
    ["nombre", tAjustes.edicion.nombre, r.nombre.trim() || "—"],
    ["monto", t.app.importe, importe !== null ? dicho(importe) : tNuevo.aMontoVacio],
    ["cuenta", r.tipo === "transferencia" ? tNuevo.origen : t.app.cuenta, cuenta?.nombre ?? tNuevo.aSinCuenta],
    ...(r.tipo === "transferencia" ? [["destino", tNuevo.destino, destino?.nombre ?? tNuevo.aSinCuenta] as [Paso, string, string]] : []),
  ];

  return (
    <>
      <Hoja className="det-sheet fm-hoja fasis" etiqueta={tf.nuevo} onClose={intentar} onSubmit={() => void seguir()} inicial={pregunta}>
        <div className="det-h">
          {i > 0 ? (
            <button className="ib" type="button" onClick={() => (setDesdeResumen(false), setPaso(pasos[i - 1]!))} aria-label={tNuevo.atras}>
              <ArrowLeft {...I} />
            </button>
          ) : null}
          <h2>{tf.nuevo}</h2>
          <button className="btn-s btn-xs" type="button" onClick={() => onFormulario(inicial())}>
            {tNuevo.aFormulario}
          </button>
          <button className="ib cerrar" type="button" onClick={intentar} aria-label={t.app.cerrar}>
            <X {...I} />
          </button>
        </div>
        <div className="fasis-avance" role="progressbar" aria-valuemin={1} aria-valuemax={pasos.length} aria-valuenow={i + 1} aria-valuetext={tNuevo.aPaso(i + 1, pasos.length)}>
          <span style={{ width: `${((i + 1) / pasos.length) * 100}%` }} />
        </div>
        <div className="fasis-q">
          <h3 ref={pregunta} tabIndex={-1}>
            {titulo}
          </h3>
          <p>{nota}</p>
        </div>
        {paso === "tipo" ? (
          <div className="fasis-ops" role="radiogroup" aria-label={titulo}>
            {(["gasto", "ingreso", "transferencia"] as const).map((x) => (
              <Opcion
                key={x}
                titulo={nombreTipo[x]}
                nota={{ gasto: tNuevo.aGasto, ingreso: tNuevo.aIngreso, transferencia: tNuevo.aTransferencia }[x]}
                Icono={ICONO_TIPO[x]}
                elegida={r.tipo === x}
                onClick={() => (x === r.tipo ? undefined : poner({ tipo: x, subcategoria: "", destino: "" }))}
              />
            ))}
          </div>
        ) : paso === "categoria" ? (
          <>
            <div className="fasis-ops" role="radiogroup" aria-label={titulo}>
              {aLaVista.map((o) => (
                <Opcion key={o.id} titulo={o.nombre} nota={o.grupo} Icono={iconoLucide(o.icono)} color={o.color} elegida={r.subcategoria === o.id} onClick={() => poner({ subcategoria: o.id })} />
              ))}
              <Opcion titulo={tNuevo.aSinCategoria} nota={tNuevo.aAlUsarlo} Icono={Tag} color="#8E8E93" elegida={r.subcategoria === ""} onClick={() => poner({ subcategoria: "" })} />
            </div>
            <div className="nr-sug fasis-otra">
              <SelectorCategoria grupos={grupos} valor="" vacio={tNuevo.aOtraCategoria} onCambio={(id) => id && poner({ subcategoria: id })} deshabilitado={categorias === null} />
            </div>
          </>
        ) : paso === "nombre" ? (
          <input
            ref={campo}
            className="fasis-campo"
            aria-label={titulo}
            value={r.nombre}
            placeholder={tf.nombre}
            maxLength={120}
            autoComplete="off"
            onChange={(e) => {
              setNombreSuyo(true);
              poner({ nombre: e.target.value });
            }}
          />
        ) : paso === "monto" ? (
          <div className="fasis-monto">
            <span aria-hidden="true">{divisa ? (moneyParts(1, divisa)?.antes || divisa).trim() : ""}</span>
            <input
              ref={campo}
              className="fasis-campo"
              aria-label={titulo}
              aria-invalid={!puedeSeguir("monto", r)}
              inputMode="decimal"
              value={r.monto}
              placeholder="0"
              maxLength={40}
              autoComplete="off"
              onChange={(e) => poner({ monto: e.target.value })}
            />
          </div>
        ) : paso === "cuenta" ? (
          <div className="fasis-ops" role="radiogroup" aria-label={titulo}>
            {deCuentas(r.cuenta, "", (id) => poner({ cuenta: id }))}
          </div>
        ) : paso === "destino" ? (
          <div className="fasis-ops" role="radiogroup" aria-label={titulo}>
            {deCuentas(r.destino, r.cuenta, (id) => poner({ destino: id }))}
          </div>
        ) : (
          <div className="fasis-ops">
            {filas.map(([p, que, valor]) => (
              <button key={p} type="button" className="fasis-op fasis-fila" onClick={() => cambiar(p)}>
                <span>{que}</span>
                <b className={p === "monto" ? "amt-s" : undefined}>{valor}</b>
              </button>
            ))}
          </div>
        )}
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <button className="btn-p fasis-seguir" type="submit" disabled={ocupado || !puedeSeguir(paso, r)} aria-busy={ocupado}>
          {paso === "resumen" ? <Star {...I} /> : null}
          {paso === "resumen" ? tNuevo.aCrear : tNuevo.siguiente}
        </button>
      </Hoja>
      {descarte}
    </>
  );
}
