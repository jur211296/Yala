import { defineConfig } from "vitest/config";

// Suite unitaria del Worker: sin red. La de punta a punta contra staging va aparte (vitest.e2e.config.ts).
export default defineConfig({
  // Como la compila Vite (`react-jsx`): una pantalla que se importa en una prueba no necesita `React` a la vista.
  esbuild: { jsx: "automatic" },
  test: {
    include: ["test/**/*.test.ts"],
    exclude: ["test/e2e/**"],
    environment: "node",
    // La sesión falsa vence con su reloj y no con el de la máquina.
    setupFiles: ["test/reloj-de-la-sesion.ts"],
  },
});
