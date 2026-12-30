/**
 * «Pagos que se repiten» y los pagos que cambiaron (PAGO-33 y PAGO-34), como en la app: un aviso de una frase que abre la hoja con
 * las propuestas, y una tarjeta por cada pago que subió, bajó o dejó de cobrarse. Al pie, el enlace para volver a encenderlo o ver lo
 * descartado.
 *
 * Lo detecta el servidor (`worker/lecturas/repetidos.ts`); lo contestado se queda en este navegador (`respuestas.ts`). «Actualizar» y
 * «Pausar el pago» guardan el pago y dejan «Deshacer». Si la lectura falla no sale nada: es una sugerencia, no un dato del mes.
 */
import { useEffect, useId, useRef, useState, type ReactNode } from "react";
import { CalendarSync, ChevronRight, X } from "lucide-react";
import { locale, texts } from "../../i18n";
import { tPagos as tp } from "../../i18n/areas/pagos";
import { tPagoForm as tl } from "../../i18n/areas/pagos-formulario";
import { tRepetidos as tx } from "../../i18n/areas/pagos-repetidos";
import type { Cadencia, CambioDePagoVisto, PropuestaDePago, Repetidos } from "../../../worker/lecturas/repetidosTipos";
import { getJson, guardarPago } from "../api";
import { Interruptor, textoDeFallo } from "../formulario";
import { moneyCompleto, named } from "../format";
import { Hoja } from "../Hoja";
import { LogoDePago } from "../logos/LogoDePago";
import { HojaFormPago } from "../PagoDetalle";
import type { Hecho } from "../PagoFechas";
import { almacen, quienEs } from "../yala-ia/permisos";
import { borradorDePropuesta } from "./propuesta";
import { ahoraNo, cambiosVisibles, dejarAsi, descartados, guardarRespuestas, leerRespuestas, noEsFijo, olvidarPropuesta, propuestasVisibles, type Respuestas } from "./respuestas";
import { fechaDicha } from "./resumen";

const t = texts();

/** 1 = domingo: el 4 de enero de 1970 lo fue. */
const nombreDelDia = (dia: number) => new Intl.DateTimeFormat(locale(), { weekday: "long", timeZone: "UTC" }).format(new Date(Date.UTC(1970, 0, 3 + dia)));
export const cadenciaDicha = (c: Cadencia): string => (c.tipo === "semanal" ? tx.cadaSemana(nombreDelDia(c.dia)) : c.aprox ? tx.cadaMesAprox(c.dia) : tx.cadaMes(c.dia));

function Marca({ nombre, logo, foto }: { nombre: string; logo?: string; foto?: string }) {
  return (
    <LogoDePago nombre={nombre} logo={logo} foto={foto}>
      <span className="circ prep-circ" aria-hidden="true">
        <CalendarSync size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
      </span>
    </LogoDePago>
  );
}

function TarjetaDeCambio({ c, hoy, ocupado, onHacer, onDejar }: { c: CambioDePagoVisto; hoy: string; ocupado: boolean; onHacer: () => void; onDejar: () => void }) {
  const precio = c.tipo === "precio";
  const nombre = named(c.nombre);
  const cifra = (v: number) => moneyCompleto(v, c.divisa);
  const titulo = precio ? (c.nuevo > c.importe ? tx.subio : tx.bajo)(nombre, cifra(c.nuevo)) : tx.dejaste(nombre);
  return (
    <section className="cd prep-cambio" aria-label={titulo}>
      <Marca nombre={c.nombre} logo={c.logo} foto={c.foto} />
      <div className="prep-t">
        <b className="amt-s">{titulo}</b>
        <small className="amt-s">{precio ? tx.cobros(cifra(c.nuevo), cifra(c.importe)) : tx.sinCobro(fechaDicha(c.desde, hoy))}</small>
      </div>
      <div className="prep-b">
        <button type="button" className="btn-p" disabled={ocupado} onClick={onHacer}>
          {precio ? tx.actualizar : tx.pausar}
        </button>
        <button type="button" className="btn-s" disabled={ocupado} onClick={onDejar}>
          {precio ? tx.dejarAsi : tx.sigueActivo}
        </button>
      </div>
    </section>
  );
}

function FilaPropuesta({ p, onCrear, onAhoraNo, onNoEsFijo }: { p: PropuestaDePago; onCrear: () => void; onAhoraNo: () => void; onNoEsFijo: () => void }) {
  return (
    <li className="prep-fila">
      <Marca nombre={p.nombre} />
      <div className="prep-t">
        <b>{named(p.nombre)}</b>
        <small>{[cadenciaDicha(p.cadencia), p.cuenta_nombre ? named(p.cuenta_nombre) : null].filter(Boolean).join(" · ")}</small>
      </div>
      <span className="amt amt-s">
        {p.variable ? "≈ " : ""}
        {moneyCompleto(p.importe, p.divisa)}
      </span>
      <div className="prep-b">
        <button type="button" className="btn-p" onClick={onCrear}>
          {tx.crear}
        </button>
        <button type="button" className="btn-s" onClick={onAhoraNo}>
          {tx.ahoraNo}
        </button>
        <button type="button" className="btn-s" onClick={onNoEsFijo}>
          {tx.noEsFijo}
        </button>
      </div>
    </li>
  );
}

/** Lo que se ve de las propuestas y los cambios: `arriba` va sobre la lista del mes y `pie`, al final. */
export function usePagosRepetidos({ version, divisa, hoy, urlPago, alHacer, alFallar }: { version: number; divisa: string; hoy: string; urlPago: (id: string) => string; alHacer: (h: Hecho) => void; alFallar: (texto: string) => void }): { arriba: ReactNode; pie: ReactNode; hojas: ReactNode } {
  const [visto, setVisto] = useState<Repetidos | null>(null);
  const [r, setR] = useState<Respuestas>(() => leerRespuestas(almacen(), quienEs().persona));
  const [abierta, setAbierta] = useState(false);
  const [creando, setCreando] = useState<PropuestaDePago | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const uid = useId();
  const titulo = useRef<HTMLHeadingElement | null>(null);

  useEffect(() => {
    let vivo = true;
    getJson<Repetidos>("/api/pagos/repetidos").then(
      (x) => vivo && setVisto(x),
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, [version]);

  const contestar = (nuevas: Respuestas) => {
    setR(nuevas);
    guardarRespuestas(almacen(), quienEs().persona, nuevas);
  };
  const todas = visto?.propuestas ?? [];
  const propuestas = propuestasVisibles(r, todas);
  const cambios = cambiosVisibles(r, visto?.cambios ?? []);
  const fuera = descartados(r, todas);

  /** Contesta una propuesta: la fila se va, el foco sube al título y, sin nada más que ver, la hoja se cierra. */
  const responder = (nuevas: Respuestas) => {
    contestar(nuevas);
    if (propuestasVisibles(nuevas, todas).length === 0 && descartados(nuevas, todas).length === 0) setAbierta(false);
    else titulo.current?.focus();
  };
  const cambiar = async (c: CambioDePagoVisto) => {
    if (ocupado) return;
    setOcupado(true);
    const precio = c.tipo === "precio";
    try {
      await guardarPago(c.pago, precio ? { monto: c.nuevo } : { activo: false });
      alHacer({
        texto: `${named(c.nombre)} · ${precio ? moneyCompleto(c.nuevo, c.divisa) : tp.pausado}`,
        deshacer: () => guardarPago(c.pago, precio ? { monto: c.importe } : { activo: true }),
      });
    } catch (err) {
      alFallar(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };

  const arriba =
    propuestas.length + cambios.length === 0 ? null : (
      <div className="prep">
        {propuestas.length > 0 ? (
          <button type="button" className="cd prep-aviso" onClick={() => setAbierta(true)}>
            <span className="circ prep-circ" aria-hidden="true">
              <CalendarSync size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
            </span>
            <span>{tx.encontramos(propuestas.length)}</span>
            <span className="prep-ver">
              {tx.verPagos}
              <ChevronRight size={18} aria-hidden={true} focusable={false} />
            </span>
          </button>
        ) : null}
        {cambios.map((c) => (
          <TarjetaDeCambio key={c.pago} c={c} hoy={hoy} ocupado={ocupado} onHacer={() => void cambiar(c)} onDejar={() => contestar(dejarAsi(r, c))} />
        ))}
      </div>
    );

  const pie =
    visto && (r.apagado || (fuera.length > 0 && propuestas.length === 0)) ? (
      <button type="button" className="prep-pie" onClick={() => setAbierta(true)}>
        <CalendarSync size={16} aria-hidden={true} focusable={false} />
        {r.apagado ? `${tx.titulo} · ${tx.apagado}` : tx.titulo}
        <ChevronRight size={16} aria-hidden={true} focusable={false} />
      </button>
    ) : null;

  const hojas = (
    <>
      {abierta ? (
        <Hoja className="det-sheet prep-hoja" etiquetadaPor={`${uid}-t`} onClose={() => setAbierta(false)} inicial={titulo}>
          <div className="det-h">
            <h2 id={`${uid}-t`} ref={titulo} tabIndex={-1}>
              {tx.titulo}
            </h2>
            <button className="ib cerrar" type="button" onClick={() => setAbierta(false)} aria-label={t.app.cerrar}>
              <X aria-hidden={true} focusable={false} />
            </button>
          </div>
          {propuestas.length > 0 ? (
            <>
              <p className="prep-sub">{tx.subtitulo}</p>
              <ul className="prep-lista">
                {propuestas.map((p) => (
                  <FilaPropuesta key={p.clave} p={p} onCrear={() => setCreando(p)} onAhoraNo={() => responder(ahoraNo(r, p))} onNoEsFijo={() => responder(noEsFijo(r, p, hoy))} />
                ))}
              </ul>
            </>
          ) : null}
          {fuera.length > 0 ? (
            <section aria-label={tx.descartados}>
              <h3 className="prep-h3">{tx.descartados}</h3>
              <ul className="prep-lista">
                {fuera.map(({ p, dia }) => (
                  <li key={p.clave} className="prep-fila">
                    <div className="prep-t">
                      <b>{named(p.nombre)}</b>
                      <small>{tx.descartadoEl(fechaDicha(dia, hoy))}</small>
                    </div>
                    <button type="button" className="btn-s" onClick={() => responder(olvidarPropuesta(r, p))}>
                      {tx.volver}
                    </button>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}
          <Interruptor etiqueta={tx.proponer} nota={tx.dondeSeGuarda} valor={!r.apagado} onChange={(v) => contestar({ ...r, apagado: !v })} />
        </Hoja>
      ) : null}
      {creando ? (
        <HojaFormPago
          id={null}
          divisa={divisa}
          hoy={hoy}
          inicial={borradorDePropuesta(creando)}
          onCerrar={() => setCreando(null)}
          onGuardado={(id) => {
            const nuevas = olvidarPropuesta(r, creando);
            contestar(nuevas);
            setCreando(null);
            // El servidor ya no la propondrá: mientras vuelve la lectura, fuera de la hoja.
            const quedan = todas.filter((p) => p.clave !== creando.clave);
            setVisto((x) => x && { ...x, propuestas: quedan });
            if (propuestasVisibles(nuevas, quedan).length === 0) setAbierta(false);
            alHacer({ texto: tx.creado(named(creando.nombre)), ver: { texto: tl.ver, url: urlPago(id) } });
          }}
        />
      ) : null}
    </>
  );
  return { arriba, pie, hojas };
}
