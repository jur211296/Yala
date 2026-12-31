/**
 * El principio en el Panel (AJU-25, YAL-882): a quien no tiene registros, la Gota lo saluda y le propone los primeros pasos, que se quedan
 * arriba después del primer registro hasta que los termina o los cierra. Qué paso está hecho lo decide `pasos.ts`.
 */
import { useEffect, useState } from "react";
import { Check, ChevronRight, Download, ExternalLink, X } from "lucide-react";
import type { ListaDePresupuestos } from "../../worker/lecturas/presupuestos";
import type { MesDePagos } from "../../worker/lecturas/pagos";
import { GUIAS } from "../i18n/areas/ajustes";
import { tPanel } from "../i18n/areas/panel";
import { tPasos } from "../i18n/areas/primeros-pasos";
import { getJson, type GruposLista } from "./api";
import { Gota } from "./mascota/Gota";
import { nav, type Sec } from "./navegacion";
import { anotarPasos, avance, estadoDePasos, PASOS, vePasos, type PasoInicial } from "./pasos";
import { NuevaCuenta } from "./tarjeta/NuevaCuenta";

const I = { "aria-hidden": true, focusable: false } as const;
const NOMBRE: Record<PasoInicial, { titulo: string; nota: string }> = {
  cuenta: { titulo: tPasos.cuenta, nota: tPasos.cuentaNota },
  registro: { titulo: tPasos.pasoRegistro, nota: tPasos.pasoRegistroNota },
  presupuesto: { titulo: tPasos.presupuesto, nota: tPasos.presupuestoNota },
  pagos: { titulo: tPasos.pagos, nota: tPasos.pagosNota },
  grupo: { titulo: tPasos.grupo, nota: tPasos.grupoNota },
  dinero: { titulo: tPasos.dinero, nota: tPasos.dineroNota },
};
const VA_A: Partial<Record<PasoInicial, Sec>> = { presupuesto: "presupuestos", pagos: "pagos", grupo: "grupos", dinero: "estadisticas" };

type DelServidor = Pick<Record<PasoInicial, boolean>, "presupuesto" | "pagos" | "grupo">;

/** Lo que el Panel no trae: si hay presupuestos, pagos y grupos. Lo que no conteste cuenta como por hacer. */
async function mirar(): Promise<DelServidor> {
  const si = <T,>(ruta: string, hay: (d: T) => boolean) => getJson<T>(ruta).then(hay, () => false);
  const [presupuesto, pagos, grupo] = await Promise.all([
    si<ListaDePresupuestos>("/api/presupuestos", (d) => Object.values(d.tipos).some((n) => n > 0)),
    si<MesDePagos>("/api/pagos/mes", (d) => d.hay_pagos),
    si<GruposLista>("/api/grupos", (d) => d.grupos.length > 0),
  ]);
  return { presupuesto, pagos, grupo };
}

/** La hoja de «Crear cuenta» desde el Panel. */
function CrearCuenta({ divisa, onCuenta, abierta, onCerrar }: { divisa: string; onCuenta: () => void; abierta: boolean; onCerrar: () => void }) {
  return abierta ? (
    <NuevaCuenta
      divisa={divisa}
      usados={[]}
      onCerrar={onCerrar}
      onGuardado={() => {
        onCerrar();
        onCuenta();
      }}
    />
  ) : null;
}

/** Sin ninguna cuenta y con registros (PANEL-48): se crea aquí mismo. */
export function SinCuentas({ divisa, onCuenta }: { divisa: string; onCuenta: () => void }) {
  const [creando, setCreando] = useState(false);
  const { titulo, texto, boton } = tPanel.nuevo.cuenta;
  return (
    <section className="cd pt-sin" aria-label={titulo}>
      <div>
        <h2>{titulo}</h2>
        <p>{texto}</p>
      </div>
      <button type="button" className="btn-p" onClick={() => setCreando(true)}>
        {boton}
      </button>
      <CrearCuenta divisa={divisa} onCuenta={onCuenta} abierta={creando} onCerrar={() => setCreando(false)} />
    </section>
  );
}

export function PrimerosPasos({ sinRegistros, conCuentas, divisa, onCuenta, onGo }: {
  sinRegistros: boolean;
  conCuentas: boolean;
  divisa: string;
  onCuenta: () => void;
  onGo: (s: Sec) => void;
}) {
  const [estado, setEstado] = useState(estadoDePasos);
  const [creando, setCreando] = useState(false);
  const [servidor, setServidor] = useState<DelServidor | null>(null);
  const ve = vePasos(estado, sinRegistros);
  useEffect(() => {
    if (sinRegistros && !estado.empezo) setEstado(anotarPasos({ empezo: true }));
  }, [sinRegistros, estado.empezo]);
  useEffect(() => {
    if (!ve) return;
    let vivo = true;
    void mirar().then((d) => vivo && setServidor(d));
    return () => {
      vivo = false;
    };
  }, [ve]);

  const importar = () => {
    onGo("registros");
    nav().abrir({ tipo: "importar" });
  };
  const hechos = { cuenta: conCuentas, registro: !sinRegistros, dinero: estado.dinero, ...(servidor ?? { presupuesto: false, pagos: false, grupo: false }) };
  const { actual, numero } = avance(hechos);
  // Con registros, la lista espera a saber qué falta: si no, quien ya terminó la vería un instante.
  const lista = ve && (sinRegistros || (servidor !== null && actual !== null));
  if (!sinRegistros && !lista) return null;

  const abrir = (p: PasoInicial) => {
    if (p === "cuenta") return conCuentas ? onGo("cuentas") : setCreando(true);
    if (p === "registro") return nav().abrir({ tipo: "nuevo" });
    if (p === "dinero") setEstado(anotarPasos({ dinero: true }));
    onGo(VA_A[p]!);
  };
  const cabecera = tPasos.contador.replace("{n}", String(numero)).replace("{t}", String(PASOS.length));
  const tn = tPanel.nuevo;
  return (
    <section className="pt-nuevo" aria-label={sinRegistros ? tn.hola : cabecera}>
      {sinRegistros ? (
        <div className="pt-hola">
          <Gota estado="bienvenida" lado={112} mov="gesto" amplia />
          <div>
            <h2>{tn.hola}</h2>
            <p>{tn.texto}</p>
          </div>
        </div>
      ) : null}
      {lista ? (
        <div className="cd pp">
          <div className="pp-h">
            <h2>{cabecera}</h2>
            <button className="ib" type="button" aria-label={tPasos.cerrar} title={tPasos.cerrar} onClick={() => setEstado(anotarPasos({ cerrada: true }))}>
              <X {...I} />
            </button>
          </div>
          <div className="pp-barra" aria-hidden="true">
            {PASOS.map((p) => (
              <i key={p} className={hechos[p] ? "si" : p === actual ? "ahora" : ""} />
            ))}
          </div>
          <ol>
            {PASOS.map((p, i) => (
              <li key={p}>
                <button type="button" className={`pp-f${hechos[p] ? " si" : ""}`} aria-current={p === actual ? "step" : undefined} onClick={() => abrir(p)}>
                  <span className="pp-n" aria-hidden="true">
                    {hechos[p] ? <Check {...I} /> : i + 1}
                  </span>
                  <span className="pp-t">
                    <b>{NOMBRE[p].titulo}</b>
                    {hechos[p] ? <span className="solo-lectores">, {tPasos.hecho}</span> : null}
                    {p === actual ? <span>{NOMBRE[p].nota}</span> : null}
                  </span>
                  <ChevronRight className="pp-ir" {...I} />
                </button>
              </li>
            ))}
          </ol>
          <a className="pt-ir pp-guias" href={GUIAS} target="_blank" rel="noopener noreferrer">
            {tPasos.aprende}
            <ExternalLink {...I} />
          </a>
        </div>
      ) : null}
      {!lista && !conCuentas ? <SinCuentas divisa={divisa} onCuenta={onCuenta} /> : null}
      {sinRegistros ? (
        <div className="cd pt-sin">
          <Download {...I} />
          <div>
            <h2>{tn.importar.titulo}</h2>
            <p>{tn.importar.texto}</p>
          </div>
          <button type="button" className="btn-s" onClick={importar}>
            {tn.importar.boton}
          </button>
        </div>
      ) : null}
      <CrearCuenta divisa={divisa} onCuenta={onCuenta} abierta={creando} onCerrar={() => setCreando(false)} />
    </section>
  );
}
