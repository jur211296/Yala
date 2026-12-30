/**
 * Borrar registros con unos segundos para deshacerlo, en Registros y en la búsqueda ⌘K: lo borrado se esconde al momento
 * (`ocultos`), sale el aviso con «Deshacer» (`aviso`) y la nube se toca al terminar el plazo o al salir de la pantalla
 * (`borradoAplazado.ts`). Si la nube no lo borra, vuelve a salir.
 */
import { useEffect, useRef, useState } from "react";
import { borrarRegistros } from "../api";
import { borradoAplazado } from "../borradoAplazado";
import { textoDeFalloEnLote } from "./seleccion";

export interface Borrado {
  /** Los que esperan su borrado o ya se borraron en esta visita. */
  ocultos: ReadonlySet<string>;
  /** Lo que espera su borrado. `enviado`: ya va de camino y no se puede deshacer. */
  esperando: { ids: string[]; texto: string; enviado?: boolean } | null;
  pedir: (ids: string[], texto: string) => void;
  deshacer: () => void;
}

export function useBorrado(o: { onToast?: (s: string) => void; onCambio?: () => void }): Borrado {
  const [ocultos, setOcultos] = useState<ReadonlySet<string>>(new Set());
  const [esperando, setEsperando] = useState<Borrado["esperando"]>(null);
  /** El borrado termina aunque la pantalla ya no esté: por eso lo de fuera se lee al usarlo. */
  const fuera = useRef(o);
  fuera.current = o;
  const [borrado] = useState(() =>
    borradoAplazado({
      borrar: (x) => {
        const suyos = x.split(",");
        // Ya va de camino: «Deshacer» se retira.
        setEsperando((e) => (e && e.ids.join(",") === x ? { ...e, enviado: true } : e));
        return borrarRegistros(suyos).catch((err: unknown) => {
          // No se borró: vuelve a salir.
          setOcultos((prev) => new Set([...prev].filter((id) => !suyos.includes(id))));
          throw err;
        });
      },
      alEsperar: (x) => {
        if (x === null) setEsperando(null);
      },
      alTerminar: (err) => {
        if (err) fuera.current.onToast?.(textoDeFalloEnLote(err));
        fuera.current.onCambio?.();
      },
    }),
  );
  useEffect(() => borrado.terminar, [borrado]);
  return {
    ocultos,
    esperando,
    pedir: (ids, texto) => {
      if (ids.length === 0) return;
      borrado.pedir(ids.join(","));
      setEsperando({ ids, texto });
      setOcultos((prev) => new Set([...prev, ...ids]));
    },
    deshacer: () => {
      const ids = esperando?.ids ?? [];
      borrado.deshacer();
      setOcultos((prev) => new Set([...prev].filter((id) => !ids.includes(id))));
    },
  };
}
