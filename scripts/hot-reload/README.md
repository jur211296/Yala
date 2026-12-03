# Recarga en caliente de Yala (prueba, 3-dic-2026)

Herramienta de **simulador** para ver un cambio de interfaz en ~2 s sin recompilar la app.
Es una prueba con veredicto: el informe y la matriz de casos están en
[`docs/hot-reload-swift.md`](../../docs/hot-reload-swift.md). Borrar esta carpeta no deja
rastro en el proyecto: nada de aquí entra en `Yala.xcodeproj` ni en el binario de la app.

## Piezas

| Pieza | Qué hace |
|---|---|
| `shim/` | Paquete Swift aparte. Compila InjectionLite **3.0.3** (fijado con `exact:`) y un shim en un único dylib de simulador. |
| `hr.sh` | `shim` · `build [--plano]` · `launch [args]` · `wait <fichero> [s]` · `stop`. |
| `medir-ciclo.sh` | Mide el ciclo normal (compilar + instalar + relanzar + volver a la pantalla). |
| `muestrear.sh` | Muestrea CPU y memoria del Mac a un CSV mientras se mide. |

## Uso

```bash
scripts/hot-reload/hr.sh build                    # Yala Dev con -interposable y log completo
scripts/hot-reload/hr.sh launch -uitest -uitest-seed-marketing -uitest-skip-onboarding
# … editar un archivo .swift de una vista …
scripts/hot-reload/hr.sh wait Yala/App/Views/Panel/FXPnLCard.swift
#   0 recargó · 1 no compiló (archivo:línea) · 2 no hubo recarga · 3 recargó y la app murió
scripts/hot-reload/hr.sh stop
```

`HR_REFRESH` (`layout`, `traits`, `reroot`, `none`, `dump`) elige cómo intenta repintar el
shim; `HR_PILL=0` quita la píldora; `HR_DETAIL=1` vuelca el detalle del motor al log de eventos.

## Lo que hay que saber antes de usarlo

- **SwiftUI no repinta solo.** El código nuevo entra en la app, pero una vista ya montada no
  vuelve a evaluar su `body` hasta que SwiftUI la reconstruye por su cuenta (reabrir la hoja,
  navegar). Desde el dylib no hay forma de forzarlo; hace falta un ayudante dentro de la app
  (ver el informe).
- **Cambiar la forma del `body` tumba la app** (añadir o quitar un modificador, cambiar el
  tipo de un estilo). `wait` lo detecta y sale con 3.
- Solo vigila este worktree y su DerivedData (`~/Library/Caches/yala-hotreload/<worktree>/`).
- Todo vive fuera del repo: DerivedData propia (~3 GB), caché de paquetes y el log de eventos.
  Para limpiar: `rm -rf ~/Library/Caches/yala-hotreload`.
