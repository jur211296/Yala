import { createHash } from "node:crypto";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { defineConfig, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import { letraDelNavegador } from "./letraRelativa";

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

/**
 * Los logos de los comercios, que son los del iPhone (`MerchantLogos.xcassets`): se publican tal cual en `/assets/logos-<huella>/` sin
 * copiarlos al repo. La huella cambia con cualquier imagen, así que el navegador puede guardarlos para siempre (`app/logos/`).
 */
function logosDeComercio(): Plugin {
  const raiz = join(import.meta.dirname, "../Yala/App/Logic/MerchantLogos/MerchantLogos.xcassets");
  const logos = readdirSync(raiz)
    .filter((d) => d.endsWith(".imageset") && existsSync(join(raiz, d, "logo.png")))
    .sort()
    .map((d) => ({ nombre: d.slice(0, -".imageset".length), datos: readFileSync(join(raiz, d, "logo.png")) }));
  const huella = createHash("sha256");
  for (const l of logos) huella.update(l.nombre).update(l.datos);
  const carpeta = `assets/logos-${huella.digest("hex").slice(0, 10)}/`;
  return {
    name: "logos-de-comercio",
    config: () => ({ define: { __LOGOS_DE_COMERCIO__: JSON.stringify(`/${carpeta}`) } }),
    generateBundle() {
      for (const l of logos) this.emitFile({ type: "asset", fileName: `${carpeta}${l.nombre}.png`, source: l.datos });
    },
  };
}

// Solo la página del navegador. El Worker lo empaqueta wrangler (`main` en wrangler.toml) y sirve esta carpeta como
// sus «assets»: misma origen, sin CORS y con las cabeceras de seguridad que pone el Worker a todo.
export default defineConfig({
  plugins: [letraDelNavegador(), react(), archivosDePdf(), logosDeComercio()],
  build: { outDir: "dist/client", emptyOutDir: true, sourcemap: false },
});
