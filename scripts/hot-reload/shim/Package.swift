// swift-tools-version:5.9
//
// Shim de recarga en caliente para Yala, SOLO simulador.
//
// Se compila aparte del proyecto (nunca se enlaza al target de la app) y se
// inyecta al lanzar con SIMCTL_CHILD_DYLD_INSERT_LIBRARIES. Así no puede
// llegar a TestFlight ni a release: el binario de la app no lo conoce.
//
// Motor: InjectionLite de John Holdsworth (MIT, un solo mantenedor).
// Versión FIJADA con `exact:` — subirla es una decisión, no un `update`.
//   3.0.3 · a74f69ece85789c565760a8fca2d6eb8bea57eda · 10-nov-2026
// Sus dependencias quedan fijadas en Package.resolved.

import PackageDescription

let package = Package(
    name: "YalaHotReload",
    platforms: [.iOS("26.0")],
    products: [
        .library(name: "YalaHotReload", type: .dynamic, targets: ["YalaHotReload"]),
    ],
    dependencies: [
        .package(url: "https://github.com/johnno1962/InjectionLite.git", exact: "3.0.3"),
    ],
    targets: [
        // Arranque en C: un constructor que corre al cargar el dylib.
        .target(name: "YalaHotReloadBoot"),
        // El shim: log JSON al host, refresco de pantalla y píldora.
        .target(
            name: "YalaHotReload",
            dependencies: [
                "YalaHotReloadBoot",
                .product(name: "InjectionLite", package: "InjectionLite"),
            ]
        ),
    ]
)
