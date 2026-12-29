/**
 * Borrar con unos segundos para deshacerlo (PAGO-07, 29-dic-2026), como `ScheduledPaymentPendingDeletion` de la app: lo
 * borrado se esconde al momento y la nube se toca al terminar el aviso, porque un borrado hecho no se puede devolver igual.
 *
 * Cerrar la pestaña en esos segundos no borra nada, como cerrar la app. Salir de la pantalla (`terminar`) sí borra ya: el
 * aviso con «Deshacer» se va con ella. Otro borrado mientras uno espera borra el primero y empieza su propio plazo.
 */
export const PLAZO_PARA_DESHACER_MS = 5_000;

export interface BorradoAplazado {
  /** Esconde `id` y lo borra al terminar el plazo. */
  pedir: (id: string) => void;
  deshacer: () => void;
  /** Borra ya lo que espera, si algo espera. */
  terminar: () => void;
}

export function borradoAplazado(o: {
  borrar: (id: string) => Promise<unknown>;
  /** Cuál espera su borrado, o `null`. */
  alEsperar: (id: string | null) => void;
  /** Terminó: `error` si la nube no lo borró. */
  alTerminar: (error: unknown) => void;
  plazoMs?: number;
}): BorradoAplazado {
  let espera: { id: string; reloj: ReturnType<typeof setTimeout> } | null = null;
  const soltar = () => {
    if (!espera) return null;
    clearTimeout(espera.reloj);
    const { id } = espera;
    espera = null;
    return id;
  };
  const terminar = () => {
    const id = soltar();
    if (!id) return;
    o.borrar(id).then(
      () => {
        if (!espera) o.alEsperar(null);
        o.alTerminar(null);
      },
      (err: unknown) => {
        if (!espera) o.alEsperar(null);
        o.alTerminar(err ?? new Error("borrado"));
      },
    );
  };
  return {
    pedir: (id) => {
      terminar();
      espera = { id, reloj: setTimeout(terminar, o.plazoMs ?? PLAZO_PARA_DESHACER_MS) };
      o.alEsperar(id);
    },
    deshacer: () => {
      if (soltar()) o.alEsperar(null);
    },
    terminar,
  };
}
