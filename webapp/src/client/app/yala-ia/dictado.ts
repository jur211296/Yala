/**
 * Dictar en el chat (YAL-861, BAN-42): se graba como en «Apuntar con IA» y vuelve escrito a la caja; la persona lo revisa y lo
 * envía. El micrófono se suelta al parar y al salir de la pantalla.
 */
import { useEffect, useRef, useState } from "react";
import { idiomaDeVoz } from "../preferencias";
import { dictadoIA } from "../api";
import { nombreDeAudio, VOZ_MAX_SEGUNDOS } from "../apuntar/CapturaIA";

export type FallaDelDictado = "microfono" | "nada" | "escribir";

export function useDictado({ onTexto, onFalla }: { onTexto: (texto: string) => void; onFalla: (f: FallaDelDictado, err?: unknown) => void }) {
  const [fase, setFase] = useState<"quieto" | "grabando" | "escribiendo">("quieto");
  const [segundos, setSegundos] = useState(0);
  const grabadora = useRef<MediaRecorder | null>(null);
  const reloj = useRef<number | null>(null);
  const viva = useRef(true);
  const puede = typeof MediaRecorder !== "undefined" && !!navigator.mediaDevices?.getUserMedia;

  const soltar = () => {
    if (reloj.current !== null) window.clearInterval(reloj.current);
    reloj.current = null;
    grabadora.current?.stream.getTracks().forEach((p) => p.stop());
    grabadora.current = null;
  };
  useEffect(() => {
    viva.current = true;
    return () => {
      viva.current = false;
      const g = grabadora.current;
      if (g) g.onstop = null;
      soltar();
    };
  }, []);

  const escribir = async (trozos: Blob[], tipo: string) => {
    if (trozos.length === 0) {
      setFase("quieto");
      return onFalla("nada");
    }
    setFase("escribiendo");
    try {
      const texto = await dictadoIA(new Blob(trozos, { type: tipo }), nombreDeAudio(tipo), idiomaDeVoz());
      if (!viva.current) return;
      if (texto) onTexto(texto);
      else onFalla("nada");
    } catch (err) {
      if (viva.current) onFalla("escribir", err);
    } finally {
      if (viva.current) setFase("quieto");
    }
  };

  const parar = () => {
    const g = grabadora.current;
    if (g && g.state !== "inactive") g.stop();
    soltar();
  };

  const empezar = async () => {
    if (fase !== "quieto") return;
    let stream: MediaStream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    } catch {
      return onFalla("microfono");
    }
    // Se fue de la pantalla mientras el navegador preguntaba.
    if (!viva.current) return stream.getTracks().forEach((p) => p.stop());
    const g = new MediaRecorder(stream);
    const trozos: Blob[] = [];
    g.ondataavailable = (e) => {
      if (e.data.size > 0) trozos.push(e.data);
    };
    g.onstop = () => void escribir(trozos, g.mimeType || "audio/webm");
    grabadora.current = g;
    g.start();
    setSegundos(0);
    setFase("grabando");
    const inicio = Date.now();
    reloj.current = window.setInterval(() => {
      const s = Math.floor((Date.now() - inicio) / 1000);
      setSegundos(s);
      if (s >= VOZ_MAX_SEGUNDOS) parar();
    }, 250);
  };

  return { fase, segundos, puede, empezar, parar };
}
