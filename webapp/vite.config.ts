import { readdirSync, readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";

/**
 * Lo que `pdfjs-dist` pide aparte al abrir un PDF: las letras que el archivo no trae, las tablas de los idiomas asiáticos y los
 * lectores de imágenes escaneadas (en JavaScript: la CSP no deja usar WebAssembly). Salen en `/assets/pdf-<versión>/`, de este mismo
 * origen, y el navegador solo los baja si el PDF los necesita (`apuntar/pdf.ts`).
 */
function archivosDePdf(): Plugin {
  const paquete = createRequire(import.meta.url).resolve("pdfjs-dist/package.json");
  const raiz = dirname(paquete);
  const carpeta = `assets/pdf-${(JSON.parse(readFileSync(paquete, "utf8")) as { version: string }).version}/`;
  return {
    name: "archivos-de-pdf",
    config: () => ({ define: { __ARCHIVOS_DE_PDF__: JSON.stringify(`/${carpeta}`) } }),
    generateBundle() {
      // Con `.js`: no todos los servidores dan un tipo de JavaScript a `.mjs`, y sin él el navegador no lo ejecuta.
      this.emitFile({ type: "asset", fileName: `${carpeta}lector.js`, source: readFileSync(join(raiz, "legacy/build/pdf.worker.min.mjs")) });
      for (const d of ["cmaps", "standard_fonts", "wasm"])
        for (const f of readdirSync(join(raiz, d))) {
          if (d === "wasm" && !f.endsWith("_nowasm_fallback.js") && !f.startsWith("LICENSE")) continue;
          this.emitFile({ type: "asset", fileName: `${carpeta}${d}/${f}`, source: readFileSync(join(raiz, d, f)) });
        }
    },
  };
}

// Solo la página del navegador. El Worker lo empaqueta wrangler (`main` en wrangler.toml) y sirve esta carpeta como
// sus «assets»: misma origen, sin CORS y con las cabeceras de seguridad que pone el Worker a todo.
export default defineConfig({
  plugins: [react(), archivosDePdf()],
  build: { outDir: "dist/client", emptyOutDir: true, sourcemap: false },
});
