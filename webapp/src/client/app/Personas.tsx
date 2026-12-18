/**
 * Personas (lote 7 de la auditoría del 16-dic-2026): con quién compartes gastos y lo que se deben, sumando todos tus grupos.
 * Es la otra mitad de Grupos, como Compartido en la app: la lista, con las liquidadas plegadas, y el detalle de una persona con
 * su cifra, el desglose por grupo, sus préstamos, y los gastos y los pagos con ella.
 *
 * La lista viene con los grupos (`useListaGrupos`), así que la suma de las personas es la de la cabecera. El cálculo del detalle
 * es de `worker/lecturas/personas.ts`: el servidor manda las deudas del par en cada grupo y aquí se suman según lo que se mira.
 *
 * Saldar apunta un pago en UN grupo, con la hoja de siempre. Los préstamos son de lectura: se apuntan en el iPhone.
 */
import "./personas.css";
import { ReceiptText } from "lucide-react";
import { useState, type ReactNode } from "react";
import type { PersonaDetalle, PersonaTarjeta } from "../../worker/groups";
import { cifra, divisasAproximadas, enFiltro, filtrosDe, filtroValido, neto, porSaldar, restoSinPrestamos, sentidosOpuestos, SIN_GRUPO, TODOS, type Prestamo } from "../../worker/lecturas/personas";
import { locale, texts } from "../i18n";
import { tBoleta } from "../i18n/areas/grupos";
import { tPersonas as tp } from "../i18n/areas/personas";
import { DividirBoleta } from "./DividirBoleta";
import type { Dinero } from "./api";
import { money, shortDate } from "./format";
import { Abierto, Cabecera, Failed, FilaGasto, FilaPago, ListaYDetalle, Pestanas, SettleSheet, Skeleton, TABS, useAbierto, who, type ListaGrupos, type Pedido, type Tab } from "./Grupos";
import { Monto } from "./Monto";
import { capaDe, escribirDireccion, nav, usePaso, type Direccion, type Sec } from "./navegacion";
import { Desactualizado } from "./Shell";

const t = texts();

/** Los rellenos de las iniciales en la app, con blanco encima (`DividirBoletaPalette.avatars`). */
const TONOS = ["#4338ca", "#b0005a", "#0b6f75", "#8a5200", "#1d6b42", "#6d28d9", "#9f1239", "#155e75"];

function Avatar({ nombre, tono, grande }: { nombre: string; tono: number; grande?: boolean }) {
  const iniciales = nombre.split(/\s+/).filter(Boolean).slice(0, 2).map((w) => [...w][0]!).join("").toLocaleUpperCase(locale());
  return (
    <span className={`circ per-av${grande ? " medio" : ""}`} style={{ background: TONOS[tono % TONOS.length] }} aria-hidden="true">
      {iniciales || "?"}
    </span>
  );
}

const nombreDe = (grupo: string | null) => (grupo === null ? tp.sinGrupo : grupo || t.grp.sinNombre);

function Cabeza({ p, grande }: { p: PersonaTarjeta; grande?: boolean }) {
  const donde = p.grupos.map(nombreDe).join(" · ");
  return (
    <>
      <Avatar nombre={who(p.nombre)} tono={p.tono} grande={grande} />
      <span className="fila-t">
        <b>{who(p.nombre)}</b>
        <span>{p.filas.length === 0 ? tp.aMano(donde) : p.grupos.every((g) => g === null) ? donde : tp.en(donde)}</span>
      </span>
      {p.prestamo ? <span className="lk arch">{tp.prestamo}</span> : null}
    </>
  );
}

function Tarjeta({ p, abierta, onOpen }: { p: PersonaTarjeta; abierta: boolean; onOpen: () => void }) {
  return (
    <button className="cd gcard" type="button" data-grupo={p.id} onClick={onOpen} aria-current={abierta ? "true" : undefined}>
      <span className="gcard-h">
        <Cabeza p={p} />
      </span>
      {p.filas.length > 0 ? (
        <span className="gpeople">
          {p.filas.map((f) => (
            <span className="gp" key={f.divisa}>
              <span>{f.sentido === "debes" ? t.grp.leDebes(who(p.nombre)) : t.grp.teDebe(who(p.nombre))}</span>
              <Monto importe={f.importe} divisa={f.divisa} className={`amt ${f.sentido === "debes" ? "owe" : "owed"}`} />
            </span>
          ))}
        </span>
      ) : null}
    </button>
  );
}

/** La entrada a «Dividir una boleta» (paridad 4/9): con quien sea, aunque no use Yala; se registra solo tu parte. */
function EntradaBoleta({ hecho, onAbrir }: { hecho: string | null; onAbrir: () => void }) {
  return (
    <section className="cd per-boleta">
      <button className="fila-btn per-boleta-btn" type="button" onClick={onAbrir}>
        <span className="circ" aria-hidden="true">
          <ReceiptText aria-hidden={true} focusable={false} />
        </span>
        <span className="fila-t">
          <b>{tBoleta.titulo}</b>
          <span>{tBoleta.pista}</span>
        </span>
      </button>
      {hecho ? (
        <p className="ok-line" role="status">
          {hecho}
        </p>
      ) : null}
    </section>
  );
}

function Lista({ data, viejo, abierto, onOpen, verLiquidadas, onLiquidadas, boleta }: {
  data: ListaGrupos;
  viejo: (() => void) | null;
  abierto: string | null;
  onOpen: (id: string) => void;
  verLiquidadas: boolean;
  onLiquidadas: () => void;
  boleta: ReactNode;
}) {
  const { activas, liquidadas, conArchivados } = data.personas;
  const tarjetas = (lista: PersonaTarjeta[]) => (
    <div className="ggrid">
      {lista.map((p) => (
        <Tarjeta key={p.id} p={p} abierta={abierto === p.id} onOpen={() => onOpen(p.id)} />
      ))}
    </div>
  );
  return (
    <div className="glista">
      {viejo ? <Desactualizado onRetry={viejo} /> : null}
      <Cabecera resumen={data.resumen} />
      {boleta}
      {conArchivados ? <p className="note-y">{tp.conArchivados}</p> : null}
      {activas.length + liquidadas.length === 0 ? (
        <section className="cd">
          <h2>{tp.vacioTitulo}</h2>
          <p className="empty">{tp.vacio}</p>
        </section>
      ) : null}
      {activas.length > 0 ? tarjetas(activas) : null}
      {liquidadas.length > 0 ? (
        <>
          <button className="btn-s per-liq" type="button" aria-expanded={verLiquidadas} onClick={onLiquidadas}>
            {verLiquidadas ? tp.ocultarLiquidadas : tp.verLiquidadas(liquidadas.length)}
          </button>
          {verLiquidadas ? tarjetas(liquidadas) : null}
        </>
      ) : null}
      {data.incompleto ? <p className="note-y">{t.grp.incompleto}</p> : null}
      <p className="note-y">{data.puedeEscribir ? t.grp.notaEscribe : t.grp.nota}</p>
    </div>
  );
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

/** La cifra grande y su frase, como `CompartidoPersonHero`: con varias divisas, las demás van en la frase. */
function CifraDePersona({ data, filtro }: { data: PersonaDetalle; filtro: string }) {
  const { teDebe, debes } = cifra(data.cortes, filtro);
  const aprox = divisasAproximadas(data.cortes, filtro);
  const texto = (d: Dinero) => `${aprox.has(d.divisa) ? "≈ " : ""}${money(d.importe, d.divisa)}`;
  const meDebe = teDebe.length > 0;
  const lado = meDebe ? teDebe : debes;
  const principal = lado[0];
  const grupo = data.cortes.find((c) => c.grupo === filtro);
  const sujeto = grupo ? nombreDe(grupo.nombre) : who(data.nombre);
  const rotulo = !principal
    ? (grupo ? tp.enAMano : tp.conAMano)(sujeto)
    : meDebe
      ? (grupo ? tp.enTeDeben : tp.conTeDeben)(sujeto)
      : (grupo ? tp.enDebes : tp.conDebes)(sujeto);
  const soloEsto = filtro === TODOS ? null : filtro === SIN_GRUPO ? tp.soloSinGrupo : tp.soloGrupo;
  const frase = !principal
    ? soloEsto
    : meDebe && debes.length > 0
      ? tp.yTuDebes(debes.map(texto).join(" + "))
      : (soloEsto ?? (sentidosOpuestos(data.cortes, filtro) ? null : meDebe ? tp.tuNada : tp.nadaTe));
  const demas = lado.slice(1).map(texto);
  return (
    <div className="per-cifra">
      <span className="cap">{rotulo}</span>
      {principal ? (
        <span className="big">
          {aprox.has(principal.divisa) ? "≈ " : ""}
          <Monto importe={principal.importe} divisa={principal.divisa} tam="hero" className={meDebe ? "owed" : "owe"} />
        </span>
      ) : null}
      {demas.length > 0 || frase ? <span className="amt per-frase">{[demas.length > 0 ? `+ ${demas.join(" + ")}` : null, frase].filter(Boolean).join(" · ")}</span> : null}
    </div>
  );
}

function FilaPrestamo({ p }: { p: Prestamo }) {
  const abono = (p.sentido === "lePreste" ? tp.abono : tp.abonaste)(money(p.abonado, p.divisa), money(p.importe, p.divisa));
  return (
    <li className="per-pre">
      <div className="per-pre-l">
        <b>{tp.prestamoDel(shortDate(p.fecha))}</b>
        <span className={`amt ${p.sentido === "lePreste" ? "owed" : "owe"}`}>{money(p.pendiente, p.divisa)}</span>
      </div>
      <span className="per-sub">{[p.sentido === "lePreste" ? tp.lePreste : tp.mePresto, p.nota].filter(Boolean).join(" · ")}</span>
      {p.abonado > 0 ? (
        <>
          <span className="bar" aria-hidden="true">
            <i style={{ width: `${Math.min(100, (p.abonado / p.importe) * 100)}%` }} />
          </span>
          <span className="per-sub amt">{abono}</span>
        </>
      ) : null}
      <div className="per-pre-l per-sub">
        <span>{tp.fechaParaDevolver}</span>
        <span>{p.fechaAcordada ? shortDate(p.fechaAcordada) : tp.sinFecha}</span>
      </div>
    </li>
  );
}

/** Los préstamos abiertos y, debajo, lo que queda del saldo: juntos suman la cifra de arriba. */
function Prestamos({ data, filtro }: { data: PersonaDetalle; filtro: string }) {
  const abiertos = data.prestamos.filter((p) => p.pendiente > 0);
  if (abiertos.length === 0 || (filtro !== TODOS && filtro !== SIN_GRUPO)) return null;
  const total = neto(data.cortes, filtro);
  const conGrupos = filtro === TODOS && data.cortes.some((c) => !c.esPersona);
  const restos = [...new Set(abiertos.map((p) => p.divisa))].sort().flatMap((divisa) => {
    const resto = restoSinPrestamos(total[divisa] ?? 0, divisa, abiertos);
    return resto ? [{ divisa, resto }] : [];
  });
  return (
    <section className="cd">
      <h2>{tp.prestamos}</h2>
      <ul className="per-pres">
        {abiertos.map((p) => (
          <FilaPrestamo key={p.id} p={p} />
        ))}
        {restos.map(({ divisa, resto }) => (
          <li className="per-pre" key={divisa}>
            <div className="per-pre-l">
              <b>{conGrupos ? tp.resto : tp.sinGrupo}</b>
              <span className={`amt ${resto > 0 ? "owed" : "owe"}`}>{(resto > 0 ? tp.teDebe : tp.leDebes)(money(Math.abs(resto) / 100, divisa))}</span>
            </div>
          </li>
        ))}
      </ul>
      <p className="note-y">{tp.notaPrestamos}</p>
    </section>
  );
}

function Detalle({ id, dir, home, tarjeta, refresco, onSaved, onBack }: {
  id: string;
  dir: Direccion;
  home: Sec;
  tarjeta: PersonaTarjeta | undefined;
  refresco: number;
  /** Se apuntó un pago: la lista y la cabecera también cambian. */
  onSaved: () => void;
  onBack?: () => void;
}) {
  const { data, error, load } = useAbierto<PersonaDetalle>(id, refresco);
  const paso = usePaso();
  const [hecho, setHecho] = useState<string | null>(null);
  const tab = TABS.find((x) => x === dir.q.pestana) ?? "saldos";
  const marco = { titulo: data || tarjeta ? who((data ?? tarjeta)!.nombre) : tp.personas, volver: tp.personas, noExiste: tp.noExiste, error, load, onBack };
  if (!data) return <Abierto {...marco} />;

  const filtro = filtroValido(dir.q.grupo, data.cortes);
  const url = (o: { tab?: Tab; filtro?: string }) => {
    const [x, f] = [o.tab ?? tab, o.filtro ?? filtro];
    return escribirDireccion({ sec: "personas", id, q: { pestana: x === "saldos" ? undefined : x, grupo: f === TODOS ? undefined : f } }, home);
  };
  const dentro = new Set(enFiltro(data.cortes, filtro).map((c) => c.grupo));
  const donde = (grupo: string) => {
    const c = data.cortes.find((x) => x.grupo === grupo);
    return c ? nombreDe(c.esPersona ? null : c.nombre) : "";
  };
  const filtros = filtrosDe(data.cortes);
  const pendientes = porSaldar(data.cortes, filtro);
  const gastos = data.gastos.filter((g) => dentro.has(g.grupo));
  const pagos = data.pagos.filter((p) => dentro.has(p.grupo));
  const capa = capaDe(paso, "pago");
  // El importe no viaja en el historial: es el de lo que se está saldando.
  const saldando = capa ? porSaldar(data.cortes, TODOS).find((p) => p.corte.grupo === capa.grupo && p.divisa === capa.divisa) : undefined;
  return (
    <Abierto {...marco}>
      <section className="gdet-h" aria-label={who(data.nombre)}>
        <div className="gdet-t">
          <Cabeza p={data} grande />
        </div>
        <CifraDePersona data={data} filtro={filtro} />
        {filtros.length > 2 ? (
          <select className="per-filtro" aria-label={tp.filtrar} value={filtro} onChange={(e) => nav().ir(url({ filtro: e.target.value }), { reemplazar: true })}>
            {filtros.map((f) => (
              <option key={f} value={f}>
                {f === TODOS ? tp.todos : f === SIN_GRUPO ? tp.sinGrupo : donde(f)}
              </option>
            ))}
          </select>
        ) : null}
      </section>
      {hecho ? (
        <p className="ok-line" role="status">
          {hecho}
        </p>
      ) : null}

      <Pestanas tab={tab} url={(x) => url({ tab: x })} etiqueta={who(data.nombre)} />

      {tab === "saldos" ? (
        <>
          <section className="cd per-grupos">
            <h2>{tp.porGrupo}</h2>
            {pendientes.length === 0 ? <p className="empty">{t.grp.todoSaldado}</p> : null}
            {pendientes.map((p) => {
              const importe = `${p.corte.convertido ? "≈ " : ""}${money(p.importe, p.divisa)}`;
              // Archivado, o alguno de los dos ya no está en el grupo: se ve, pero el pago no se puede apuntar.
              const puede = p.corte.puedeEscribir && [p.de, p.a].every((k) => p.corte.miembros.some((m) => m.clave === k));
              return (
                <div className="row" key={`${p.corte.grupo}-${p.divisa}`}>
                  <span className="t">
                    <b>{donde(p.corte.grupo)}</b>
                    {p.corte.archivado ? <span>{t.grp.archivado}</span> : null}
                  </span>
                  <span className={`amt ${p.pagasTu ? "owe" : "owed"}`}>{(p.pagasTu ? tp.leDebes : tp.teDebe)(importe)}</span>
                  {puede ? (
                    <button
                      className="btn-s btn-xs"
                      type="button"
                      aria-label={`${t.grp.saldar}: ${donde(p.corte.grupo)}, ${p.divisa}`}
                      onClick={() => {
                        // La hoja va sobre la dirección de ESTA persona: en escritorio la primera se ve sin estar en ella.
                        nav().ir(url({}), { reemplazar: true });
                        nav().abrir({ tipo: "pago", grupo: p.corte.grupo, divisa: p.divisa });
                      }}
                    >
                      {t.grp.saldar}
                    </button>
                  ) : null}
                </div>
              );
            })}
          </section>
          <Prestamos data={data} filtro={filtro} />
        </>
      ) : null}

      {tab === "gastos" ? (
        <section className="cd">
          {gastos.length === 0 ? <p className="empty">{tp.sinGastos}</p> : null}
          {gastos.map((g) => (
            <FilaGasto key={g.id} g={g} donde={donde(g.grupo)} />
          ))}
        </section>
      ) : null}

      {tab === "pagos" ? (
        <section className="cd">
          {pagos.length === 0 ? <p className="empty">{tp.sinPagos}</p> : null}
          {pagos.map((p) => (
            <FilaPago key={p.id} p={p} donde={donde(p.grupo)} marca={p.prestamo ? tp.prestamo : undefined} />
          ))}
        </section>
      ) : null}

      {data.incompleto ? <p className="note-y">{t.grp.incompleto}</p> : null}

      {saldando ? (
        <SettleSheet
          data={{ ...saldando.corte, id: saldando.corte.grupo }}
          inicial={saldando}
          onClose={() => nav().cerrar()}
          onDone={(msg) => {
            nav().cerrarSuya(capa);
            setHecho(msg);
            load();
            onSaved();
          }}
        />
      ) : null}
    </Abierto>
  );
}

export function Personas({ dir, home, refresco, lista }: { dir: Direccion; home: Sec; refresco: number; lista: Pedido<ListaGrupos> }) {
  const { data, error, load } = lista;
  const [verLiquidadas, setVerLiquidadas] = useState(false);
  const [hecho, setHecho] = useState<string | null>(null);
  const boleta = capaDe(usePaso(), "boleta");
  if (error && !data) return <Failed message={t.grp.noDisponible} retry={load} />;
  if (!data) return <Skeleton />;
  const { activas, liquidadas } = data.personas;
  const todas = [...activas, ...liquidadas];
  const enLiquidadas = liquidadas.some((p) => p.id === dir.id);
  // La divisa con que nace la boleta: la de lo que te deben o debes; la persona la cambia en la hoja.
  const divisa = data.resumen.teDeben[0]?.divisa ?? data.resumen.debes[0]?.divisa ?? "PEN";
  return (
    <>
      <ListaYDetalle
      dir={dir}
      ids={todas.map((p) => p.id)}
      url={(id) => escribirDireccion({ sec: "personas", id }, home)}
      lista={(abierto, abrir) => (
        <Lista
          data={data}
          viejo={error ? load : null}
          abierto={abierto}
          onOpen={abrir}
          // Sin nadie pendiente, o con una liquidada abierta, la lista no se queda vacía ni sin marcar.
          verLiquidadas={verLiquidadas || activas.length === 0 || enLiquidadas}
          onLiquidadas={() => setVerLiquidadas((v) => !v)}
          boleta={
            <EntradaBoleta
              hecho={hecho}
              onAbrir={() => {
                setHecho(null);
                nav().abrir({ tipo: "boleta" });
              }}
            />
          }
        />
      )}
      detalle={(id, onBack) => (
        <Detalle key={id} id={id} dir={dir} home={home} tarjeta={todas.find((p) => p.id === id)} refresco={refresco} onSaved={load} onBack={onBack} />
      )}
      />
      {boleta ? (
        <DividirBoleta
          destino={{ tipo: "personas", divisa }}
          onClose={() => nav().cerrar()}
          onDone={(msg) => {
            nav().cerrarSuya(boleta);
            setHecho(msg);
          }}
        />
      ) : null}
    </>
  );
}
