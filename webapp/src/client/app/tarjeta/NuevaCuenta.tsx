/** «Nueva cuenta»: las preguntas paso a paso y, con «Usar formulario», la hoja de siempre con lo respondido (CTA-32). */
import { useState } from "react";
import type { Borrador } from "../cuentaBorrador";
import { HojaFormCuenta } from "../CuentaDetalle";
import { AsistenteDeCuenta } from "./AsistenteCuenta";

export function NuevaCuenta({ divisa, usados, onCerrar, onGuardado }: { divisa: string; usados: readonly string[]; onCerrar: () => void; onGuardado: (id: string, mensaje: string) => void }) {
  const [inicial, setInicial] = useState<Partial<Borrador> | null>(null);
  if (inicial) return <HojaFormCuenta id={null} divisa={divisa} inicial={inicial} onCerrar={onCerrar} onGuardado={onGuardado} />;
  return <AsistenteDeCuenta divisa={divisa} usados={usados} onCerrar={onCerrar} onFormulario={setInicial} onGuardado={onGuardado} />;
}
