/**
 * Borrar registros con unos segundos para deshacerlo, en Registros y en la búsqueda ⌘K: lo borrado se esconde al momento
 * (`ocultos`), sale el aviso con «Deshacer» (`aviso`) y la nube se toca al terminar el plazo o al salir de la pantalla
 * (`borradoAplazado.ts`). Si la nube no lo borra, vuelve a salir.
 */
import { useEffect, useRef, useState } from "react";
import { borrarRegistros, type ConDevoluciones, type QueHacerConEllas } from "../api";
import { borradoAplazado } from "../borradoAplazado";
import { textoDeFalloEnLote } from "./seleccion";

export interface Borrado {
  /** Los que esperan su borrado o ya se borraron en esta visita. */
  ocultos: ReadonlySet<string>;
  /** Lo que espera su borrado. `enviado`: ya va de camino y no se puede deshacer. */
  esperando: { ids: string[]; texto: string; enviado?: boolean } | null;
  /** `con`: qué se hace con las devoluciones de los gastos elegidos. Las que también se eliminan se esconden ya. */
  pedir: (ids: string[], texto: string, con?: ConDevoluciones) => void;
  deshacer: () => void;
}

export function useBorrado(o: { onToast?: (s: string) => void; onCambio?: () => void }): Borrado {
  const [ocultos, setOcultos] = useState<ReadonlySet<string>>(new Set());
  const [esperando, setEsperando] = useState<Borrado["esperando"]>(null);
  /** El borrado termina aunque la pantalla ya no esté: por eso lo de fuera se lee al usarlo. */
  const fuera = useRef(o);
  fuera.current = o;
  /** Lo que se manda de cada borrado que espera, por los ids que esconde. */
  const pedidos = useRef(new Map<string, { ids: string[]; devoluciones?: QueHacerConEllas }>());
  const [borrado] = useState(() =>
    borradoAplazado({
      borrar: (x) => {
        const suyos = x.split(",");
        // Ya va de camino: «Deshacer» se retira.
        setEsperando((e) => (e && e.ids.join(",") === x ? { ...e, enviado: true } : e));
        const p = pedidos.current.get(x);
        pedidos.current.delete(x);
        return borrarRegistros(p?.ids ?? suyos, p?.devoluciones).catch((err: unknown) => {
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
    pedir: (ids, texto, con) => {
      if (ids.length === 0) return;
      const todos = con?.que === "eliminar" ? [...new Set([...ids, ...con.ids])] : ids;
      if (con) pedidos.current.set(todos.join(","), { ids, devoluciones: con.que });
      borrado.pedir(todos.join(","));
      setEsperando({ ids: todos, texto });
      setOcultos((prev) => new Set([...prev, ...todos]));
    },
    deshacer: () => {
      const ids = esperando?.ids ?? [];
      pedidos.current.delete(ids.join(","));
      borrado.deshacer();
      setOcultos((prev) => new Set([...prev].filter((id) => !ids.includes(id))));
    },
  };
}
