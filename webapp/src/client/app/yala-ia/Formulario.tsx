/**
 * El formulario de lo que la persona pidió crear en el chat (YAL-861, BAN-41): el mismo de su sección, con lo que ya dijo. Nada
 * se guarda hasta que ella lo guarda.
 */
import { useEffect, useState } from "react";
import { texts } from "../../i18n";
import { getJson, type Categoria, type CosaQueCrear, type Cuenta, type GrupoDetalle } from "../api";
import { HojaFormCategoria, HojaFormSubcategoria } from "../ajustes/Listas";
import { HojaFormCuenta } from "../CuentaDetalle";
import { EditorFavorito, useFavoritos } from "../Favoritos";
import { todayKey } from "../format";
import { NuevoGrupoHoja } from "../GrupoGestion";
import { ExpenseSheet, Sheet } from "../Grupos";
import { HojaFormPago } from "../PagoDetalle";
import { HojaFormPresupuesto } from "../PresupuestoDetalle";
import { cuentaInicial, favoritoInicial, gastoInicial, pagoInicial, presupuestoInicial } from "./inicial";
import type { Dicho } from "./intencion";
import { personasDeLinea } from "../../../worker/nombresDeBoleta";
import { tAyuda } from "../../i18n/areas/grupos-ayuda";

const t = texts();

export interface FormularioProps {
  que: CosaQueCrear;
  dicho: Dicho;
  divisa: string;
  cuentas: Cuenta[] | null;
  categorias: Categoria[] | null;
  miNombre: string | null;
  onCerrar: () => void;
  onGuardado: (mensaje: string) => void;
}

function Favorito({ dicho, cuentas, categorias, onCerrar, onGuardado }: FormularioProps) {
  const { lista } = useFavoritos();
  return (
    <EditorFavorito
      favorito={null}
      inicial={favoritoInicial(dicho)}
      cuentas={cuentas}
      categorias={categorias}
      siguienteOrden={lista?.length ? Math.max(...lista.map((f) => f.orden)) + 1 : 0}
      onCerrar={onCerrar}
      onGuardado={onGuardado}
    />
  );
}

function GastoDeGrupo({ dicho, onCerrar, onGuardado }: FormularioProps) {
  const [grupo, setGrupo] = useState<GrupoDetalle | null | "error">(null);
  const id = dicho.grupo!;
  useEffect(() => {
    let vivo = true;
    getJson<GrupoDetalle>(`/api/grupos/detalle?id=${encodeURIComponent(id)}`).then(
      (g) => vivo && setGrupo(g.puedeEscribir ? g : "error"),
      () => vivo && setGrupo("error"),
    );
    return () => {
      vivo = false;
    };
  }, [id]);
  if (grupo === null || grupo === "error") {
    return (
      <Sheet title={t.app.grupos} onClose={onCerrar}>
        {grupo === null ? (
          <div aria-busy="true">
            <div className="skel" />
            <div className="skel" />
          </div>
        ) : (
          <p className="err" role="alert">
            {t.grp.noDisponible}
          </p>
        )}
      </Sheet>
    );
  }
  // Los nombrados van marcados; el que no está en el grupo se dice, en vez de repartir a ciegas (YAL-936).
  const { claves, sinCasar } = personasDeLinea(dicho.personas ?? [], grupo.miembros);
  const quienes = { ...(claves.some((k) => !grupo.miembros.find((m) => m.clave === k)?.esTu) ? { participan: claves } : {}), ...(sinCasar.length ? { aviso: tAyuda.noEsta(sinCasar.join(", ")) } : {}) };
  return <ExpenseSheet data={grupo} inicial={{ ...gastoInicial(dicho, todayKey()), ...quienes }} onClose={onCerrar} onDone={onGuardado} />;
}

export function Formulario(p: FormularioProps) {
  const { que, dicho, divisa, categorias, miNombre, onCerrar, onGuardado } = p;
  const con = (_: string, mensaje: string) => onGuardado(mensaje);
  switch (que) {
    case "presupuesto":
      return <HojaFormPresupuesto id={null} divisa={divisa} inicial={presupuestoInicial(dicho)} onCerrar={onCerrar} onGuardado={con} />;
    case "pago":
      return <HojaFormPago id={null} divisa={divisa} inicial={pagoInicial(dicho, todayKey())} onCerrar={onCerrar} onGuardado={con} />;
    case "cuenta":
      return <HojaFormCuenta id={null} divisa={divisa} inicial={cuentaInicial(dicho)} onCerrar={onCerrar} onGuardado={con} />;
    case "favorito":
      return <Favorito {...p} />;
    case "grupo":
      return <NuevoGrupoHoja miNombre={miNombre} inicial={dicho.nombre} divisaPrincipal={divisa} onClose={onCerrar} onDone={con} />;
    case "gasto_de_grupo":
      return dicho.grupo ? <GastoDeGrupo {...p} /> : null;
    case "categoria": {
      const madre = dicho.esSubcategoria ? categorias?.find((c) => c.id === dicho.categoria) : undefined;
      if (madre) return <HojaFormSubcategoria c={madre} s={null} inicial={dicho.nombre} onCerrar={onCerrar} onGuardado={onGuardado} />;
      return dicho.esSubcategoria ? null : <HojaFormCategoria c={null} inicial={{ nombre: dicho.nombre, primera: dicho.nombres?.[0] }} onCerrar={onCerrar} onGuardado={onGuardado} />;
    }
    case "deuda_de_antes":
      return null;
  }
}
