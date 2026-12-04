import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { defineConfig } from "vitest/config";

// Las opciones de compilación del gateway, dadas en texto a esbuild. Con un objeto, vite busca además el tsconfig más
// cercano a CADA fichero; `test/web-detect-language.test.ts` importa `Web/src/i18n/translations.ts`, y el tsconfig de
// `Web/` hereda de `astro/tsconfigs/strict`, que el job `gateway` no instala (TSConfckParseError). En texto, vite no
// busca ninguno y todo se transforma con las del gateway, que son las que ya regían sus propios ficheros.
const gatewayCompilerOptions = JSON.parse(readFileSync(new URL("./tsconfig.json", import.meta.url), "utf8")).compilerOptions;

export default defineConfig({
  esbuild: { tsconfigRaw: JSON.stringify({ compilerOptions: gatewayCompilerOptions }) },
  resolve: {
    // `cloudflare:workers` solo existe en el runtime de Workers; la clase RPC del conector (src/connector/entrypoint.ts)
    // lo importa. En Node basta la clase vacía del stub.
    alias: { "cloudflare:workers": fileURLToPath(new URL("./test/stubs/cloudflare-workers.ts", import.meta.url)) },
  },
  test: {
    environment: "node", // Node 25 trae WebCrypto global (crypto.subtle), atob/btoa, TextEncoder
    include: ["test/**/*.test.ts"],
    // `fetch` HTTP/1 de undici 7: el de Node 26 encola los POST en paralelo (ver el fichero).
    setupFiles: ["test/setup.fetch-http1.ts"],
  },
});
