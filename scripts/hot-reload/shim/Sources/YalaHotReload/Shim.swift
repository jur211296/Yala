// Shim de recarga en caliente para Yala — SOLO simulador, SOLO DEBUG.
//
// Qué hace, sin tocar el código de la app:
//  1. Escribe una línea JSON por evento en YALA_HOTRELOAD_LOG (ruta del host;
//     el simulador comparte el sistema de ficheros del Mac).
//  2. Duplica stdout para leer los mensajes de InjectionLite (vigila, compila,
//     falla con archivo:línea) sin depender de `simctl --stdout`.
//  3. Tras cada recarga, refresca la interfaz con la estrategia elegida en
//     YALA_HOTRELOAD_REFRESH y enseña una píldora con el tiempo o el error.
//
// Nada de esto se enlaza a la app: llega por DYLD_INSERT_LIBRARIES.

#if DEBUG && targetEnvironment(simulator)
import Foundation
import UIKit
import InjectionLite
import YalaHotReloadBoot

private enum HR {
    static let logPath = ProcessInfo.processInfo.environment["YALA_HOTRELOAD_LOG"]
    static let refresh = ProcessInfo.processInfo.environment["YALA_HOTRELOAD_REFRESH"] ?? "layout"
    static let pill = ProcessInfo.processInfo.environment["YALA_HOTRELOAD_PILL"] != "0"
    static let lock = NSLock()
    static var compileStart: [String: Date] = [:]
    static var lastFile: String?
    static var lastRebound = -1
    static var capturingErrors = false
    static var originalStdout: Int32 = -1

    static func emit(_ event: String, _ extra: [String: Any] = [:]) {
        guard let path = logPath else { return }
        var obj: [String: Any] = ["t": Date().timeIntervalSince1970, "event": event,
                                  "pid": ProcessInfo.processInfo.processIdentifier]
        for (k, v) in extra { obj[k] = v }
        let data: Data
        do {
            data = try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
        } catch {
            print("YalaHotReload: Error: \(error)")
            return
        }
        guard var line = String(data: data, encoding: .utf8) else { return }
        line += "\n"
        lock.lock(); defer { lock.unlock() }
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            handle.closeFile()
        } else {
            FileManager.default.createFile(atPath: path, contents: Data(line.utf8))
        }
    }

    /// Tee de stdout: todo sigue saliendo por el stdout original y, además,
    /// las líneas de InjectionLite se traducen a eventos.
    static func teeStdout() {
        setvbuf(stdout, nil, _IOLBF, 0)
        var fds: [Int32] = [0, 0]
        guard pipe(&fds) == 0 else { return }
        originalStdout = dup(STDOUT_FILENO)
        dup2(fds[1], STDOUT_FILENO)
        let reader = fds[0]
        Thread.detachNewThread {
            var buffer = Data()
            var chunk = [UInt8](repeating: 0, count: 4096)
            while true {
                let n = read(reader, &chunk, chunk.count)
                if n <= 0 { break }
                _ = chunk.withUnsafeBytes { write(originalStdout, $0.baseAddress, n) }
                buffer.append(contentsOf: chunk[0..<n])
                while let nl = buffer.firstIndex(of: 0x0A) {
                    let lineData = buffer[buffer.startIndex..<nl]
                    buffer.removeSubrange(buffer.startIndex...nl)
                    if let line = String(data: lineData, encoding: .utf8) { scan(line) }
                }
            }
        }
    }

    static func scan(_ line: String) {
        if line.contains("Watching for source changes") {
            emit("watching", ["msg": line])
        } else if line.contains("Compilation failed") {
            capturingErrors = true
        } else if capturingErrors, let range = line.range(of: #"^(/[^:]+):(\d+):(\d+): error: (.*)$"#,
                                                          options: .regularExpression) {
            let parts = line[range].components(separatedBy: ":")
            emit("compile_error", ["file": parts[0], "line": Int(parts[1]) ?? 0,
                                   "message": parts.dropFirst(4).joined(separator: ":")
                                       .trimmingCharacters(in: .whitespaces)])
        } else if line.hasPrefix("🔥") {
            capturingErrors = false
            emit("log", ["msg": String(line.prefix(400))])
            if let r = line.range(of: #"Rebound (\d+) symbols"#, options: .regularExpression) {
                let digits = line[r].filter(\.isNumber)
                lock.lock(); lastRebound = Int(digits) ?? -1; lock.unlock()
            }
            // Fallos de carga o de parcheo que no pasan por el gancho de compilación.
            if line.contains("⚠️") || line.contains("❌") || line.lowercased().contains("failed") {
                emit("warning", ["msg": line])
            }
            // Compiló pero no pudo cargar: para quien espera, es un fallo.
            if line.contains("Valid object path not found") || line.contains("Could not locate command") || line.contains("dlopen failed") {
                lock.lock(); let file = lastFile ?? "?"; lock.unlock()
                emit("failed", ["file": file, "detail": "no cargó: " + String(line.prefix(200))])
            }
            if line.contains("Falling back to \"builtin\" compilation") {
                emit("warning", ["msg": "recompiló el módulo entero: faltaba el comando del archivo en los logs"])
            }
        }
    }

    static func onCompilation(file: String, status: String, detail: String?) {
        switch status {
        case "compiling":
            lock.lock(); compileStart[file] = Date(); lastFile = file; lock.unlock()
            emit("compiling", ["file": file])
        case "compiled":
            emit("compiled", ["file": file, "detail": detail ?? ""])
        case "failed":
            emit("failed", ["file": file, "detail": detail ?? ""])
            DispatchQueue.main.async { showPill("✗ \(file) no compiló", ok: false) }
        default:
            emit(status, ["file": file])
        }
    }

    @MainActor static func onReloaded(_ note: Notification) {
        let classes = (note.object as? [AnyClass])?.count ?? 0
        lock.lock()
        let file = lastFile ?? "?"
        let started = compileStart[file]
        let symbols = lastRebound
        lastRebound = -1
        lock.unlock()
        let ms = started.map { Int(Date().timeIntervalSince($0) * 1000) } ?? -1
        let refreshed = refreshUI()
        emit("reloaded", ["file": file, "ms": ms, "classes": classes, "symbols": symbols,
                          "refresh": refresh, "views": refreshed])
        showPill(String(format: "♻︎ %@ · %.1f s", file, Double(ms) / 1000), ok: true)
    }

    /// Ayudante de refresco. SwiftUI no repinta solo un cuerpo inyectado:
    /// cada estrategia es un intento distinto de forzarlo desde fuera.
    @MainActor static func refreshUI() -> Int {
        var count = 0
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .filter { !($0 is PillWindow) }
        func walk(_ view: UIView) {
            count += 1
            view.setNeedsLayout()
            view.setNeedsDisplay()
            view.subviews.forEach(walk)
        }
        for window in windows {
            switch refresh {
            case "none":
                break
            case "traits":
                // Cambia un rasgo y lo devuelve: SwiftUI reevalúa lo que lee el entorno.
                let original = window.overrideUserInterfaceStyle
                let current = window.traitCollection.userInterfaceStyle
                window.overrideUserInterfaceStyle = current == .dark ? .light : .dark
                window.overrideUserInterfaceStyle = original
                walk(window)
            case "dump":
                // Diagnóstico: qué métodos ObjC ofrece el contenedor SwiftUI.
                var cls: AnyClass? = window.rootViewController.map { object_getClass($0.view) } ?? nil
                var names: [String] = []
                while let c = cls, c != UIView.self {
                    var n: UInt32 = 0
                    if let list = class_copyMethodList(c, &n) {
                        for i in 0..<Int(n) {
                            let sel = NSStringFromSelector(method_getName(list[i]))
                            if sel.range(of: "pdate|nvalidat|ender|efresh|raph|nvironment", options: .regularExpression) != nil {
                                names.append("\(NSStringFromClass(c)).\(sel)")
                            }
                        }
                        free(list)
                    }
                    cls = class_getSuperclass(c)
                }
                emit("dump", ["root": window.rootViewController.map { NSStringFromClass(type(of: $0)) } ?? "nil",
                              "methods": names])
            case "reroot":
                // Saca y vuelve a poner el controlador raíz (mismo objeto, sin perder estado propio).
                if let root = window.rootViewController {
                    window.rootViewController = nil
                    window.rootViewController = root
                }
                walk(window)
            default: // "layout", lo del artículo
                walk(window)
            }
            window.layoutIfNeeded()
        }
        return count
    }

    final class PillWindow: UIWindow {}
    @MainActor static var pillWindow: PillWindow?

    @MainActor static func showPill(_ text: String, ok: Bool) {
        guard pill, let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = pillWindow ?? PillWindow(windowScene: scene)
        pillWindow = window
        window.windowLevel = .statusBar + 1
        window.isUserInteractionEnabled = false
        window.backgroundColor = .clear
        let label = UILabel()
        label.text = "  \(text)  "
        label.font = .monospacedSystemFont(ofSize: 12, weight: .semibold)
        label.textColor = .white
        label.backgroundColor = ok ? UIColor.systemGreen.withAlphaComponent(0.9)
                                   : UIColor.systemRed.withAlphaComponent(0.9)
        label.layer.cornerRadius = 11
        label.layer.masksToBounds = true
        label.sizeToFit()
        let width = min(label.bounds.width, scene.screen.bounds.width - 24)
        window.frame = CGRect(x: (scene.screen.bounds.width - width) / 2, y: 54, width: width, height: 22)
        label.frame = window.bounds
        window.subviews.forEach { $0.removeFromSuperview() }
        window.addSubview(label)
        window.isHidden = false
        let shownAt = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + (ok ? 1.2 : 4)) {
            if Date().timeIntervalSince(shownAt) >= (ok ? 1.15 : 3.9) { window.isHidden = true }
        }
    }
}

@_cdecl("yhr_start")
public func yhrStart() {
    HR.teeStdout()
    HR.emit("boot", ["bundle": Bundle.main.bundleIdentifier ?? "?",
                     "refresh": HR.refresh,
                     "dirs": ProcessInfo.processInfo.environment["INJECTION_DIRECTORIES"] ?? ""])
    Recompiler.onCompilationEvent = { file, status, detail in
        HR.onCompilation(file: file, status: status, detail: detail)
    }
    NotificationCenter.default.addObserver(
        forName: Notification.Name("INJECTION_BUNDLE_NOTIFICATION"), object: nil, queue: .main
    ) { note in
        MainActor.assumeIsolated { HR.onReloaded(note) }
    }
}
#else
@_cdecl("yhr_start")
public func yhrStart() {}
#endif
