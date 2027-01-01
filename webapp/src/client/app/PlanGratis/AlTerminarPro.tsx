/**
 * Al abrir la web con Yala Pro terminado y más cuentas o presupuestos de los que caben, la hoja de elegir (YAL-860). Espera a
 * que no haya otra hoja abierta y, tras «Más tarde», no vuelve hasta la próxima visita. Si no se puede preguntar, no sale.
 */
import { useEffect, useState } from "react";
import { anotarPro, aplicarTema, temaElegido } from "../../tema";
import { getJson } from "../api";
import { porElegir, type LimitesDelPlan } from "../planGratis";
import { ElegirQueConservar } from "./ElegirQueConservar";

const CLAVE = "yala-web-fin-de-pro";

function yaDijoLuego(): boolean {
  try {
    return sessionStorage.getItem(CLAVE) === "1";
  } catch {
    return false; // Sin almacenamiento, vuelve a salir al recargar.
  }
}

export function AlTerminarPro({ libre, onHecho }: { /** No hay otra hoja abierta. */ libre: boolean; onHecho: () => void }) {
  const [limites, setLimites] = useState<LimitesDelPlan | null>(null);
  const [abierta, setAbierta] = useState(false);
  useEffect(() => {
    if (yaDijoLuego()) return;
    let vivo = true;
    getJson<LimitesDelPlan>("/api/plan/limites").then(
      (l) => {
        if (!vivo) return;
        // Un tema de Pro no se queda puesto cuando Pro termina, como en la app.
        anotarPro(l.pro);
        aplicarTema(temaElegido());
        if (porElegir(l)) setLimites(l);
      },
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, []);
  // Una vez abierta se queda, aunque debajo cambie la dirección.
  useEffect(() => {
    if (limites && libre) setAbierta(true);
  }, [limites, libre]);
  if (!limites || !abierta) return null;
  const cerrar = () => {
    setLimites(null);
    try {
      sessionStorage.setItem(CLAVE, "1");
    } catch {
      // Se queda para esta carga.
    }
  };
  return (
    <ElegirQueConservar
      limites={limites}
      onCerrar={cerrar}
      onHecho={() => {
        setLimites(null);
        onHecho();
      }}
    />
  );
}
