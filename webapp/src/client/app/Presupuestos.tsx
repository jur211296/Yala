/**
 * Presupuestos (lote 2b), en lectura. Las cifras son las de la pantalla de Presupuestos del iPhone: las calcula
 * `estado_presupuestos` del núcleo compartido (`shared-core/src/logic/budgets.ts`, paridad en `mcp/test/golden.test.ts`).
 *
 * Lote 5 de «Yala web como la app»: la tarjeta es la de la app (`BudgetRowView`): círculo con el ícono y el color de la
 * categoría, el nombre, «S/ 1,461.00 de S/ 1,800.00 · 15 días», a la derecha «Te quedan» y la cifra (o «Te pasaste por»
 * en rosa), y la barra del color de la categoría, ámbar en riesgo y rosa al pasarse, con «En el límite» o «Te pasaste»
 * debajo. Las secciones (Excedidos, Activos, Inactivos) son títulos sueltos, y en escritorio las tarjetas van de dos en
 * dos. El ícono y el color se buscan por el nombre del presupuesto (`categorias.ts`, decisión D1).
 *
 * Lote 9 de la auditoría del 16-dic-2026: cada tarjeta abre su detalle (`PresupuestoDetalle`, en `/presupuestos/<id>`),
 * lleva la estrella si es favorito y dentro de cada sección van por nombre, como en la app. «Último día» y «Cerrado» salen
 * del `hoy` que manda el servidor en la zona guardada, no del reloj del navegador.
 *
 * Escritura directa, parte 5: «Nuevo presupuesto», arriba de la lista, abre la hoja del presupuesto
 * (`HojaFormPresupuesto`); al crearlo se vuelve a pedir la lista y se abre su detalle. Editar y borrar viven en el detalle.
 */
import "./presupuestos.css";
import { useCallback, useEffect, useState } from "react";
import { Plus, Star, TriangleAlert } from "lucide-react";
import { locale, texts } from "../i18n";
import { tPresupuestos as tb } from "../i18n/areas/presupuestos";
import type { ListaDePresupuestos as Data, PresupuestoDeLaLista as Presupuesto } from "../../worker/lecturas/presupuestos";
import { getJson } from "./api";
import { alNavegar } from "./CuentaDetalle";
import { money, named } from "./format";
import { Monto } from "./Monto";
import { simboloPorNombre, useCategorias } from "./categorias";
import { leerDireccion, nav, usePaso } from "./navegacion";
import { colorBarra } from "./pantallas";
import { etiquetaDias, HojaFormPresupuesto, PresupuestoDetalle } from "./PresupuestoDetalle";
import "./formulario.css";
import { PresupuestosSugeridosIA } from "./panel/InsightsIA";

const t = texts();

function pct(v: number): string {
  return `${new Intl.NumberFormat(locale(), { maximumFractionDigits: 0 }).format(v)} %`;
}

export function BudgetCard({ p, cats, hoy }: { p: Presupuesto; cats: ReturnType<typeof useCategorias>; hoy: string }) {
  const width = p.porcentaje === null ? 0 : Math.min(100, Math.max(0, p.porcentaje));
  const over = p.restante < 0;
  const sim = simboloPorNombre(cats, p.nombre, { sf: "chart.pie.fill", color: "var(--fill)" });
  const linea = [
    p.limite > 0 ? t.pre.deLimite(money(p.gastado, p.divisa), money(p.limite, p.divisa)) : money(p.gastado, p.divisa),
    p.activo ? etiquetaDias(p.periodo, hoy, p.dias_restantes) : t.pre.estados.inactivo,
  ].join(" · ");
  const estado = p.estado === "excedido" ? t.pre.tePasasteEstado : p.estado === "en_riesgo" ? t.pre.enElLimite : null;
  const url = `/presupuestos/${encodeURIComponent(p.id)}`;
  return (
    <a className="bud bud-a" data-estado={p.estado} href={url} onClick={alNavegar(url)}>
      <div className="bud-h">
        <span className="circ" style={{ background: sim.color }} aria-hidden="true">
          <sim.Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
        </span>
        <span className="bud-t">
          <b>
            {named(p.nombre)}
            {p.favorito ? <Star className="bud-fav" aria-label={tb.favorito} role="img" focusable={false} /> : null}
          </b>
          <span className="bud-l">
            {p.aproximado ? "≈ " : ""}
            {linea}
          </span>
        </span>
        {p.limite > 0 ? (
          <span className={`bud-r${over ? " over" : ""}`}>
            <span className="bud-rl">{over ? t.pre.tePasastePor : t.pre.teQuedan}</span>
            <span className="bud-ra">
              {over ? <TriangleAlert aria-hidden={true} focusable={false} /> : null}
              <Monto importe={Math.abs(p.restante)} divisa={p.divisa} className="amt" />
            </span>
          </span>
        ) : null}
      </div>
      {p.limite > 0 ? (
        <div
          className="bar"
          role="meter"
          aria-label={named(p.nombre)}
          aria-valuemin={0}
          aria-valuemax={100}
          aria-valuenow={Math.round(p.porcentaje ?? 0)}
          aria-valuetext={t.pre.gastado(pct(p.porcentaje ?? 0))}
        >
          <i style={{ width: `${width}%`, background: colorBarra(p, sim.color) }} />
        </div>
      ) : null}
      {estado ? <span className={`bud-st st-${p.estado}`}>{estado}</span> : null}
    </a>
  );
}

export function Presupuestos() {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const cats = useCategorias();
  const paso = usePaso();
  const { sec, id } = leerDireccion(paso.url, "presupuestos");
  const abierto = sec === "presupuestos" ? id : null;
  const [creando, setCreando] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);

  const load = useCallback(() => {
    setError(false);
    getJson<Data>("/api/presupuestos").then(setData, () => setError(true));
  }, []);
  useEffect(load, [load]);

  const alCambiar = (mensaje: string, borrado?: boolean) => {
    if (borrado) setAviso(mensaje);
    load();
  };
  const detalle = (
    <>
      {abierto ? <PresupuestoDetalle key={abierto} id={abierto} onClose={() => nav().cerrar("/presupuestos")} alCambiar={alCambiar} /> : null}
      {creando ? (
        <HojaFormPresupuesto
          id={null}
          divisa={data?.presupuestos[0]?.divisa ?? "PEN"}
          onCerrar={() => setCreando(false)}
          onGuardado={(nuevo) => {
            setCreando(false);
            load();
            const url = `/presupuestos/${encodeURIComponent(nuevo)}`;
            nav().ir(url, { reemplazar: abierto !== null });
          }}
        />
      ) : null}
    </>
  );
  const nuevo = (
    <div className="pl-nuevo">
      <button className="btn-p" type="button" onClick={() => setCreando(true)}>
        <Plus aria-hidden={true} focusable={false} />
        {tb.form.nuevo}
      </button>
    </div>
  );
  const avisoBorrado = aviso ? (
    <p className="pl-aviso" role="status">
      {aviso}
    </p>
  ) : null;

  // El detalle se abre aunque la lista falle o no haya llegado: la dirección `/presupuestos/<id>` vale sola.
  if (error) {
    return (
      <>
        <div className="cd">
          <p className="empty">{t.app.noCargo}</p>
          <button className="btn-s" type="button" onClick={load}>
            {t.app.reintentar}
          </button>
        </div>
        {detalle}
      </>
    );
  }
  if (!data) {
    return (
      <>
        <div className="cd" aria-busy="true">
          <div className="skel" style={{ width: "30%" }} />
          <div className="skel" />
          <div className="skel" />
        </div>
        {detalle}
      </>
    );
  }
  if (data.presupuestos.length === 0) {
    return (
      <>
        {nuevo}
        {avisoBorrado}
        <PresupuestosSugeridosIA onAplicado={load} />
        <div className="cd">
          <h2>{t.pre.vacio}</h2>
          <p className="empty">{tb.form.vacioCuerpo}</p>
        </div>
        {detalle}
      </>
    );
  }

  // Los bloques del iPhone (`budgets.status.*`): excedidos, el resto de activos y los inactivos.
  const sections: { title: string; items: Presupuesto[] }[] = [
    { title: t.pre.excedidos, items: data.presupuestos.filter((p) => p.activo && p.estado === "excedido") },
    { title: t.pre.activos, items: data.presupuestos.filter((p) => p.activo && p.estado !== "excedido") },
    { title: t.pre.inactivos, items: data.presupuestos.filter((p) => !p.activo) },
  ].filter((s) => s.items.length > 0);

  return (
    <>
      {nuevo}
      {avisoBorrado}
      {/* Parte 9 de la IA web: presupuestos sugeridos con la cifra calculada, que se crean o ajustan con un botón. */}
      <PresupuestosSugeridosIA onAplicado={load} />
      {sections.map((s) => (
        <section className="bud-sec" key={s.title} aria-label={s.title}>
          <h2 className="bud-sh">{s.title}</h2>
          <div className="buds">
            {s.items.map((p) => (
              <BudgetCard key={p.id} p={p} cats={cats} hoy={data.hoy} />
            ))}
          </div>
        </section>
      ))}
      {data.presupuestos.some((p) => p.aproximado) ? <p className="note-y">{t.pre.aproximado}</p> : null}
      <p className="fade small">{tb.form.nota}</p>
      {detalle}
    </>
  );
}
