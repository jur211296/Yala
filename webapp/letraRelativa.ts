import type { Plugin } from "vite";

/**
 * La letra de la web sigue a la del navegador (YAL-883), como en el iPhone. En las hojas de estilo los tamaños se escriben en px, que se
 * leen mejor, y al compilar pasan a `rem` (16 px = 1 rem): con la letra de fábrica se ve igual y con la letra al doble, al doble. Los
 * cortes de ancho, igual, también los que mira el código con `matchMedia`: con la letra grande, la página cambia a menos columnas en
 * vez de apretarlas. Por eso `html` no lleva `font-size`: cambiaría lo que mide un `rem`.
 */
const entre16 = (px: string) => Number((Number(px) / 16).toFixed(5));

export function letraRelativa(codigo: string, css: boolean): string {
  const conCortes = codigo.replace(/\((min|max)-width: ([\d.]+)px\)/g, (_, lado, px) => `(${lado}-width: ${entre16(px)}rem)`);
  if (!css) return conCortes;
  return conCortes.replace(/(?<![-\w])(font-size:\s*|font:\s*(?:\d{3}\s+)?)([\d.]+)px/g, (_, antes, px) => `${antes}${entre16(px)}rem`);
}

/** Todo lo de `src/client`: así una hoja nueva entra sola. */
export function letraDelNavegador(): Plugin {
  return {
    name: "letra-del-navegador",
    enforce: "pre",
    transform(codigo, id) {
      const archivo = id.split("?")[0]!;
      if (!archivo.includes("/src/client/") || !/\.(css|tsx?)$/.test(archivo)) return null;
      return { code: letraRelativa(codigo, archivo.endsWith(".css")), map: null };
    },
  };
}
