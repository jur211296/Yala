/**
 * Buscar en todo (⌘K, lote 2b): una paleta que abre ⌘K o Ctrl+K desde cualquier sección, el campo «Buscar» de la barra
 * lateral en escritorio o la lupa redonda junto a las pestañas en el celular, como en la app (lote 3 de «Yala web como
 * la app»). Al cerrarla, el foco vuelve a donde estaba (`Hoja`). Busca en:
 *
 * - las secciones (ir a), Planificación y sus dos segmentos incluidos;
 * - las cuentas y las categorías, también las archivadas (abren Registros con ese filtro, en el mes);
 * - los presupuestos (abren Presupuestos);
 * - los registros, en el servidor (`/api/registros?texto=`, la misma búsqueda que Registros: nota, categoría, cuenta,
 *   etiqueta e importe); uno abre su detalle encima, y al cerrarlo siguen los resultados. La última fila abre Registros
 *   con ese texto en todo el tiempo.
 *
 * Con el campo vacío, primero salen las búsquedas recientes (solo en este navegador; se borran al cerrar sesión).
 *
 * Lo de la propia página (secciones, cuentas) se filtra aquí, sin tildes ni mayúsculas. Una cuenta «solo Grupos» solo
 * busca secciones: lo demás vive en la nube completa.
 *
 * Accesible como un combobox con lista: flechas para moverse, Intro para abrir, Esc para cerrar.
 */
import { useEffect, useMemo, useRef, useState, type KeyboardEvent, type ReactNode } from "react";
import { Copy, CreditCard, X } from "lucide-react";
import { texts } from "../i18n";
import { tAcciones as ta } from "../i18n/areas/registros-acciones";
import { tRegistros as tr } from "../i18n/areas/registros";
import { anotarReciente, borrarRecientes, getJson, recientes, type Cuenta, type Movimiento, type OpcionesRegistros, type PaginaRegistros, type Presupuestos } from "./api";
import { dayLabel, moneyCompleto, named } from "./format";
import { Icons } from "./icons";
import { Hoja } from "./Hoja";
import { Gota } from "./mascota/Gota";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { accionesDe } from "./registros/acciones";
import { Detalle, recordar, useRegistro, type FiltroInicial } from "./Registros";

const t = texts();

export interface Destino {
  key: string;
  label: string;
  icon: ReactNode;
}

interface Item {
  id: string;
  group: string;
  label: string;
  hint?: string;
  amount?: ReactNode;
  icon?: ReactNode;
  /** El ícono ya trae su círculo. */
  circulo?: boolean;
  run: () => void;
}

/** El círculo de color de una cuenta, una categoría o un registro, como en su lista. */
function Circulo({ color, children }: { color: string | null; children: ReactNode }) {
  return (
    <span className="kic color" style={{ background: colorSeguro(color, COLOR_POR_DEFECTO) }} aria-hidden="true">
      {children}
    </span>
  );
}
function deSimbolo(icono: string | null, color: string | null): ReactNode {
  const Icono = iconoLucide(icono);
  return (
    <Circulo color={color}>
      <Icono aria-hidden={true} focusable={false} />
    </Circulo>
  );
}

/** Sin tildes ni mayúsculas: «cafe» encuentra «Café». */
export function fold(s: string): string {
  return s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLocaleLowerCase();
}

export function matches(name: string, q: string): boolean {
  const n = fold(q.trim());
  return n.length > 0 && fold(name).includes(n);
}

// Al cerrar sesión no queda escrito qué se buscó.
if (typeof document !== "undefined") {
  document.addEventListener("submit", (e) => {
    if (e.target instanceof HTMLFormElement && e.target.action.endsWith("/auth/logout")) borrarRecientes();
  });
}

const MAX_PER_GROUP = 5;
const NINGUNO: readonly Movimiento[] = [];

export function Busqueda({
  solo,
  destinos,
  cuentas,
  detalle,
  onClose,
  onGo,
  onRegistros,
  onDetalle,
  onDuplicar,
}: {
  solo: boolean;
  destinos: Destino[];
  cuentas: Cuenta[];
  /** El registro abierto encima de los resultados. */
  detalle: string | null;
  /** Cierra lo de arriba: el registro si está abierto; si no, la búsqueda. */
  onClose: () => void;
  onGo: (key: string) => void;
  onRegistros: (f: FiltroInicial) => void;
  onDetalle: (id: string) => void;
  /** «Duplicar» en el detalle, como en el Buscar de la app. */
  onDuplicar: (m: Movimiento) => void;
}) {
  const [q, setQ] = useState("");
  const [active, setActive] = useState(0);
  const [opciones, setOpciones] = useState<OpcionesRegistros | null>(null);
  const [ultimas, setUltimas] = useState<string[]>([]);
  const [budgets, setBudgets] = useState<{ id: string; nombre: string }[]>([]);
  const [records, setRecords] = useState<Movimiento[] | null>(null);
  const [searching, setSearching] = useState(false);
  const { hallado, reintentar } = useRegistro(detalle, NINGUNO);
  const input = useRef<HTMLInputElement>(null);
  const seq = useRef(0);

  // Lo que no trae el Panel se pide al abrir, una vez.
  useEffect(() => {
    if (solo) return;
    getJson<OpcionesRegistros>("/api/registros/filtros").then(setOpciones, () => undefined);
    recientes().then((r) => setUltimas(r.lista), () => undefined);
    getJson<Presupuestos>("/api/presupuestos").then((r) => setBudgets(r.presupuestos.map((b) => ({ id: b.id, nombre: named(b.nombre) }))), () => undefined);
  }, [solo]);

  // Los registros se buscan en el servidor al dejar de escribir.
  useEffect(() => {
    const text = q.trim();
    const mine = ++seq.current;
    if (solo || text.length < 2) {
      setRecords(null);
      setSearching(false);
      return;
    }
    setSearching(true);
    const id = window.setTimeout(() => {
      getJson<PaginaRegistros>(`/api/registros?${new URLSearchParams({ periodo: "todo", texto: text })}`).then(
        (p) => mine === seq.current && setRecords(p.movimientos),
        // Sin respuesta no se sabe si hay: queda «Ver todos los registros».
        () => mine === seq.current && setRecords(null),
      ).finally(() => mine === seq.current && setSearching(false));
    }, 250);
    return () => window.clearTimeout(id);
  }, [q, solo]);

  const items = useMemo<Item[]>(() => {
    const text = q.trim();
    const out: Item[] = [];
    if (!text) {
      for (const u of ultimas) out.push({ id: `u-${u}`, group: tr.recientes, label: u, icon: Icons.search, run: () => setQ(u) });
      if (ultimas.length > 0) {
        out.push({
          id: "u-limpiar",
          group: tr.recientes,
          label: tr.limpiar,
          run: () => {
            borrarRecientes();
            setUltimas([]);
          },
        });
      }
    }
    const shownDest = text ? destinos.filter((d) => matches(d.label, text)) : destinos;
    for (const d of shownDest) out.push({ id: `s-${d.key}`, group: t.bus.secciones, label: d.label, icon: d.icon, run: () => onGo(d.key) });
    if (!text || solo) return out;

    // Lo elegido desde aquí cuenta como búsqueda usada.
    const conTexto = (run: () => void) => () => {
      anotarReciente(text);
      run();
    };
    const deCuentas = opciones?.cuentas ?? cuentas.filter((c) => !c.archivada);
    for (const c of deCuentas.filter((x) => matches(x.nombre, text)).slice(0, MAX_PER_GROUP)) {
      const repetida = deCuentas.filter((x) => x.nombre === c.nombre).length > 1;
      out.push({
        id: `c-${c.id}`,
        group: t.bus.cuentas,
        label: c.nombre,
        hint: [repetida ? c.divisa : null, c.archivada ? tr.archivada : null].filter(Boolean).join(" · ") || undefined,
        circulo: true,
        icon: (
          <Circulo color={c.color}>
            <CreditCard aria-hidden={true} focusable={false} />
          </Circulo>
        ),
        run: conTexto(() => onRegistros({ cuenta: c.id })),
      });
    }
    let n = 0;
    for (const c of opciones?.categorias ?? []) {
      if (c.oculta || n >= MAX_PER_GROUP) continue;
      const sub = matches(c.nombre, text) ? null : c.subcategorias.find((s) => !s.oculta && matches(s.nombre, text));
      if (sub === undefined) continue;
      out.push({
        id: `k-${(sub ?? c).id}`,
        group: t.bus.categorias,
        label: (sub ?? c).nombre,
        hint: sub ? c.nombre : undefined,
        circulo: true,
        icon: deSimbolo(sub?.icono ?? c.icono, sub?.color ?? c.color),
        run: conTexto(() => onRegistros({ categoria: (sub ?? c).id })),
      });
      n += 1;
    }
    for (const b of budgets.filter((x) => matches(x.nombre, text)).slice(0, MAX_PER_GROUP)) {
      out.push({ id: `p-${b.id}`, group: t.bus.presupuestos, label: b.nombre, icon: Icons.presupuestos, run: () => onGo("presupuestos") });
    }
    for (const m of (records ?? []).slice(0, MAX_PER_GROUP)) {
      out.push({
        id: `r-${m.id}`,
        group: t.bus.registros,
        label: m.nota || t.app.detalle,
        hint: [dayLabel(m.fecha), m.categoria].filter(Boolean).join(" · "),
        circulo: true,
        icon: deSimbolo(m.icono, m.color),
        amount: <span className={`amt${m.tipo === "ingreso" ? " in" : ""}`}>{moneyCompleto(m.importe, m.divisa, { sign: m.tipo === "ingreso" })}</span>,
        run: conTexto(() => {
          recordar(m);
          onDetalle(m.id);
        }),
      });
    }
    // Buscado ya en todo el tiempo y sin ninguno, Registros tampoco los tendría.
    if (text.length >= 2 && (records === null || records.length > 0)) {
      out.push({ id: "r-all", group: t.bus.registros, label: t.bus.verTodos(text), icon: Icons.registros, run: conTexto(() => onRegistros({ texto: text })) });
    }
    return out;
  }, [q, destinos, cuentas, opciones, ultimas, budgets, records, solo, onGo, onRegistros, onDetalle]);

  useEffect(() => setActive(0), [q]);
  useEffect(() => {
    document.getElementById(`kopt-${active}`)?.scrollIntoView({ block: "nearest" });
  }, [active]);

  const onKey = (e: KeyboardEvent) => {
    if (e.key === "ArrowDown") {
      e.preventDefault();
      setActive((a) => (items.length ? (a + 1) % items.length : 0));
    } else if (e.key === "ArrowUp") {
      e.preventDefault();
      setActive((a) => (items.length ? (a - 1 + items.length) % items.length : 0));
    } else if (e.key === "Enter") {
      e.preventDefault();
      items[active]?.run();
    }
  };

  let lastGroup = "";
  return (
    <>
      <Hoja fondo={hallado ? "kmodal tapada" : "kmodal"} className="kpal" etiqueta={t.bus.abrir} onClose={onClose} inicial={input}>
        <div className="kin">
          {Icons.search}
          <input
            ref={input}
            type="search"
            role="combobox"
            aria-expanded="true"
            aria-controls="klist"
            aria-autocomplete="list"
            aria-activedescendant={items.length ? `kopt-${active}` : undefined}
            aria-label={t.bus.campo}
            placeholder={t.bus.campo}
            value={q}
            maxLength={60}
            onChange={(e) => setQ(e.target.value)}
            onKeyDown={onKey}
          />
          <kbd>Esc</kbd>
          <button className="ib" type="button" onClick={onClose} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        </div>
        {/* Pulsar un resultado no le quita el foco al campo: al volver del detalle se sigue escribiendo. */}
        <div className="klist" id="klist" role="listbox" aria-label={t.bus.abrir} onMouseDown={(e) => e.preventDefault()}>
          {items.map((it, i) => {
            const head = it.group !== lastGroup ? it.group : null;
            lastGroup = it.group;
            return (
              <div key={it.id} role="presentation">
                {head ? (
                  <div className="kgrp" role="presentation">
                    {head}
                  </div>
                ) : null}
                <div
                  id={`kopt-${i}`}
                  role="option"
                  aria-selected={i === active}
                  className="kopt"
                  onMouseMove={() => setActive(i)}
                  onClick={() => it.run()}
                >
                  {it.circulo ? it.icon : <span className="kic">{it.icon}</span>}
                  <span className="t">
                    <b>{it.label}</b>
                    {it.hint ? <span>{it.hint}</span> : null}
                  </span>
                  {it.amount ?? null}
                </div>
              </div>
            );
          })}
          {q.trim() && !solo && searching ? <p className="kstate">{t.bus.buscando}</p> : null}
          {q.trim() && !searching && items.length === 0 ? (
            <div className="knada" role="status">
              <Gota estado="ayuda" lado={64} mov="gesto" />
              <p>{t.bus.sinResultados(q.trim())}</p>
            </div>
          ) : null}
        </div>
        <p className="khelp">{t.bus.ayuda}</p>
      </Hoja>
      {hallado ? <Detalle
          r={hallado}
          onRetry={reintentar}
          onClose={onClose}
          pie={(extra, m) =>
            extra && accionesDe(m, extra)?.duplicar ? (
              <div className="reg-acc">
                <button className="btn-s" type="button" onClick={() => onDuplicar(m)}>
                  <Copy aria-hidden={true} focusable={false} />
                  {ta.duplicar}
                </button>
              </div>
            ) : (
              <p className="note-y">{t.app.registrosNota}</p>
            )
          }
        /> : null}
    </>
  );
}
