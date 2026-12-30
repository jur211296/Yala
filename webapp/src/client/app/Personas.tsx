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
import { ChevronRight, ReceiptText } from "lucide-react";
import { useState } from "react";
import type { PersonaDetalle, PersonaTarjeta } from "../../worker/groups";
import { cifra, divisasAproximadas, enFiltro, filtrosDe, filtroValido, neto, porSaldar, restoSinPrestamos, sentidosOpuestos, SIN_GRUPO, TODOS, ventasEnFiltro, type Prestamo } from "../../worker/lecturas/personas";
import { texts } from "../i18n";
import { tCuotas, tVender as tv } from "../i18n/areas/cuotas";
import { tBoleta } from "../i18n/areas/grupos";
import { tPersonas as tp } from "../i18n/areas/personas";
import { tSaldos as ts } from "../i18n/areas/grupos-saldos";
import type { InicialDeRegistro } from "./Apuntar";
import { Avatar } from "./Avatar";
import { DividirBoleta } from "./DividirBoleta";
import type { Dinero } from "./api";
import { moneyCompleto, shortDate } from "./format";
import { Abierto, Cabecera, EncabezadoDeLista, Failed, FilaGasto, FilaPago, ListaYDetalle, Pestanas, SaldoDeFila, SettleSheet, Skeleton, TABS, useAbierto, who, type ListaGrupos, type Pedido, type Tab } from "./Grupos";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { MontoCompleto } from "./Monto";
import { capaDe, escribirDireccion, nav, usePaso, type Direccion, type Sec } from "./navegacion";

const t = texts();

const nombreDe = (grupo: string | null) => (grupo === null ? tp.sinGrupo : grupo || t.grp.sinNombre);

const dondeDe = (p: PersonaTarjeta) => {
  const donde = p.grupos.map(nombreDe).join(" · ");
  return p.filas.length === 0 ? tp.aMano(donde) : p.grupos.every((g) => g === null) ? donde : tp.en(donde);
};

function Fila({ p, abierta, onOpen }: { p: PersonaTarjeta; abierta: boolean; onOpen: () => void }) {
  const lado = (sentido: "teDebe" | "debes") => p.filas.filter((f) => f.sentido === sentido);
  return (
    <button className="gru-fila" type="button" data-grupo={p.id} onClick={onOpen} aria-current={abierta ? "true" : undefined}>
      <Avatar nombre={who(p.nombre)} tono={p.tono} />
      <span className="fila-t">
        <b>{who(p.nombre)}</b>
        <span>{[p.prestamo ? tp.prestamo : null, dondeDe(p)].filter(Boolean).join(" · ")}</span>
      </span>
      <SaldoDeFila teDeben={lado("teDebe")} debes={lado("debes")} dice={{ teDeben: ts.teDebe, debes: ts.leDebes }} />
    </button>
  );
}

function Lista({ data, abierto, onOpen, verLiquidadas, onLiquidadas }: {
  data: ListaGrupos;
  abierto: string | null;
  onOpen: (id: string) => void;
  verLiquidadas: boolean;
  onLiquidadas: () => void;
}) {
  const { activas, liquidadas, conArchivados } = data.personas;
  const filas = (lista: PersonaTarjeta[]) => (
    <div className="cd gru-filas">
      {lista.map((p) => (
        <Fila key={p.id} p={p} abierta={abierto === p.id} onOpen={() => onOpen(p.id)} />
      ))}
    </div>
  );
  return (
    <div className="gru-lista">
      {activas.length > 0 ? filas(activas) : null}
      {liquidadas.length > 0 ? (
        <>
          <button className="btn-s btn-xs per-liq" type="button" aria-expanded={verLiquidadas} onClick={onLiquidadas}>
            {verLiquidadas ? tp.ocultarLiquidadas : tp.verLiquidadas(liquidadas.length)}
          </button>
          {verLiquidadas ? filas(liquidadas) : null}
        </>
      ) : null}
      {conArchivados ? <p className="gru-nota">{tp.conArchivados}</p> : null}
      {data.incompleto ? <p className="note-y">{t.grp.incompleto}</p> : null}
      <p className="gru-nota">{data.puedeEscribir ? t.grp.notaEscribe : t.grp.nota}</p>
    </div>
  );
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

/** La Gota con la cifra y su frase, como `CompartidoPersonHero`: con varias divisas, las demás van en la frase. */
function CifraDePersona({ data, filtro }: { data: PersonaDetalle; filtro: string }) {
  const { teDebe, debes } = cifra(data.cortes, filtro, data.ventas);
  const aprox = divisasAproximadas(data.cortes, filtro);
  const texto = (d: Dinero) => `${aprox.has(d.divisa) ? "≈ " : ""}${moneyCompleto(d.importe, d.divisa)}`;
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
    <GotaDice estado={principal ? "cuentaSinTomarPartido" : "cuentasClaras"}>
      <span className="per-cifra">
        <b>{rotulo}</b>
        {principal ? (
          <span className={`amt per-monto${meDebe ? " in" : ""}`}>
            {aprox.has(principal.divisa) ? "≈ " : ""}
            <MontoCompleto importe={principal.importe} divisa={principal.divisa} tam="grande" />
          </span>
        ) : null}
        {demas.length > 0 || frase ? <span className="amt-s">{[demas.length > 0 ? `+ ${demas.join(" + ")}` : null, frase].filter(Boolean).join(" · ")}</span> : null}
      </span>
    </GotaDice>
  );
}

function FilaPrestamo({ p }: { p: Prestamo }) {
  const abono = (p.sentido === "lePreste" ? tp.abono : tp.abonaste)(moneyCompleto(p.abonado, p.divisa), moneyCompleto(p.importe, p.divisa));
  return (
    <li className="per-pre">
      <div className="per-pre-l">
        <b>{tp.prestamoDel(shortDate(p.fecha))}</b>
        <span className={p.sentido === "lePreste" ? "amt in" : "amt"}>{moneyCompleto(p.pendiente, p.divisa)}</span>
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
              <span className={resto > 0 ? "amt in" : "amt"}>{(resto > 0 ? tp.teDebe : tp.leDebes)(moneyCompleto(Math.abs(resto) / 100, divisa))}</span>
            </div>
          </li>
        ))}
      </ul>
      <p className="note-y">{tp.notaPrestamos}</p>
    </section>
  );
}

/** Lo que le vendiste en cuotas y aún te debe. Suma en la cifra de arriba, pero no es un saldo de grupo: se cobra en Cuotas. */
function VentasALaPersona({ data, filtro }: { data: PersonaDetalle; filtro: string }) {
  const ventas = ventasEnFiltro(data.ventas, filtro);
  if (ventas.length === 0) return null;
  return (
    <section className="cd per-grupos">
      <h2>{tv.enFicha}</h2>
      {ventas.map((v) => (
        <button className="gru-deuda per-venta" type="button" key={v.id} onClick={() => nav().ir(escribirDireccion({ sec: "cuotas", id: v.id }, "panel"))}>
          <span className="fila-t">
            <b>{tv.ventaDe(v.titulo)}</b>
            <span>{tCuotas.teFalta}</span>
          </span>
          <span className="amt in">
            <MontoCompleto importe={v.faltan} divisa={v.divisa} />
          </span>
          <ChevronRight aria-hidden={true} focusable={false} />
        </button>
      ))}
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
  const hoja = saldando ? (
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
  ) : null;
  return (
    <Abierto {...marco} hojas={hoja}>
      <header className="gru-h">
        <Avatar nombre={who(data.nombre)} tono={data.tono} />
        <div className="gru-h-t">
          <h2>
            {who(data.nombre)}
            {data.prestamo ? <span className="lk arch">{tp.prestamo}</span> : null}
          </h2>
          <small>{dondeDe(data)}</small>
        </div>
        {filtros.length > 2 ? (
          <select className="per-filtro" aria-label={tp.filtrar} value={filtro} onChange={(e) => nav().ir(url({ filtro: e.target.value }), { reemplazar: true })}>
            {filtros.map((f) => (
              <option key={f} value={f}>
                {f === TODOS ? tp.todos : f === SIN_GRUPO ? tp.sinGrupo : donde(f)}
              </option>
            ))}
          </select>
        ) : null}
      </header>
      {hecho ? (
        <p className="ok-line" role="status">
          {hecho}
        </p>
      ) : null}

      <Pestanas tab={tab} url={(x) => url({ tab: x })} etiqueta={who(data.nombre)} />

      {tab === "saldos" ? (
        <>
          <CifraDePersona data={data} filtro={filtro} />
          <section className="cd per-grupos">
            <h2>{tp.porGrupo}</h2>
            {pendientes.length === 0 ? <p className="empty">{t.grp.todoSaldado}</p> : null}
            {pendientes.map((p) => {
              // Archivado, o alguno de los dos ya no está en el grupo: se ve, pero el pago no se puede apuntar.
              const puede = p.corte.puedeEscribir && [p.de, p.a].every((k) => p.corte.miembros.some((m) => m.clave === k));
              return (
                <div className="gru-deuda" key={`${p.corte.grupo}-${p.divisa}`}>
                  <span className="fila-t">
                    <b>{donde(p.corte.grupo)}</b>
                    <span>{[p.pagasTu ? ts.leDebes : ts.teDebe, p.corte.archivado ? t.grp.archivado : null].filter(Boolean).join(" · ")}</span>
                  </span>
                  <span className={p.pagasTu ? "amt" : "amt in"}>
                    {p.corte.convertido ? "≈ " : ""}
                    <MontoCompleto importe={p.importe} divisa={p.divisa} />
                  </span>
                  {puede ? (
                    <span className="gru-deuda-b">
                      <button
                        className={p.pagasTu ? "btn-p" : "btn-s"}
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
                    </span>
                  ) : null}
                </div>
              );
            })}
          </section>
          <Prestamos data={data} filtro={filtro} />
          <VentasALaPersona data={data} filtro={filtro} />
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
    </Abierto>
  );
}

export function Personas({
  dir,
  home,
  refresco,
  lista,
  miNombre,
  onRegistrarParte,
}: {
  dir: Direccion;
  home: Sec;
  refresco: number;
  lista: Pedido<ListaGrupos>;
  /** Cómo sales en la imagen de una boleta dividida, si tus grupos no lo saben. */
  miNombre: string;
  /** Abre «Nuevo registro» con tu parte de la boleta. Sin él, la cuenta es solo de Grupos y no registra gastos. */
  onRegistrarParte?: (inicial: InicialDeRegistro, alGuardar: () => void) => void;
}) {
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
      <EncabezadoDeLista
        dir={dir}
        viejo={error ? load : null}
        cabecera={
          <>
            <Cabecera
              resumen={data.resumen}
              accion={
                // «Dividir una boleta» (paridad 4/9): con quien sea, aunque no use Yala; se registra solo tu parte.
                <button
                  className="btn-s"
                  type="button"
                  title={tBoleta.pista}
                  onClick={() => {
                    setHecho(null);
                    nav().abrir({ tipo: "boleta" });
                  }}
                >
                  <ReceiptText aria-hidden={true} focusable={false} />
                  {tBoleta.titulo}
                </button>
              }
            />
            {hecho ? (
              <p className="ok-line" role="status">
                {hecho}
              </p>
            ) : null}
          </>
        }
      />
      {todas.length === 0 ? (
        <div className="cd">
          <Vacio estado="invita" titulo={tp.vacioTitulo} texto={tp.vacio} />
        </div>
      ) : null}
      <ListaYDetalle
      dir={dir}
      ids={todas.map((p) => p.id)}
      url={(id) => escribirDireccion({ sec: "personas", id }, home)}
      lista={(abierto, abrir) => (
        <Lista
          data={data}
          abierto={abierto}
          onOpen={abrir}
          // Sin nadie pendiente, o con una liquidada abierta, la lista no se queda vacía ni sin marcar.
          verLiquidadas={verLiquidadas || activas.length === 0 || enLiquidadas}
          onLiquidadas={() => setVerLiquidadas((v) => !v)}
        />
      )}
      detalle={(id, onBack) => (
        <Detalle key={id} id={id} dir={dir} home={home} tarjeta={todas.find((p) => p.id === id)} refresco={refresco} onSaved={load} onBack={onBack} />
      )}
      />
      {boleta ? (
        <DividirBoleta
          destino={{ tipo: "personas", divisa }}
          miNombre={data.miNombre ?? miNombre}
          onRegistrar={onRegistrarParte}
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
