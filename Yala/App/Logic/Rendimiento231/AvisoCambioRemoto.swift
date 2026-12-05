//
//  AvisoCambioRemoto.swift
//  Yala
//
//  Tirones de 2.3.1 (encargo 1, 5-dic-2026). `NSPersistentStoreRemoteChange` llega con CADA guardado de cualquier
//  almacén, no solo con lo que baja de iCloud, y el observador de `AppBootstrapper` lo apunta como «cambio remoto
//  pendiente»: la siguiente pantalla que aparece sube `dataVersion` y recalcula. El almacén de contabilidad de la nube
//  (`YalaSyncMeta*`: outbox, cursores, relojes, el journal de la migración) se guarda en cada ciclo de 60 s aunque no
//  cambie nada que la app enseñe, así que casi cada navegación recalculaba.
//
//  La regla: un aviso de ese almacén no cuenta. Los demás siguen contando, y sobre todo el del almacén personal: con el
//  espejo de iCloud montado es la única señal de lo que baja de otro iPhone. Sin URL en el aviso, cuenta (no se sabe de
//  dónde viene, y callarlo podría esconder un cambio de verdad).
//

import CoreData
import Foundation

nonisolated enum AvisoCambioRemoto {

    /// Prefijo de los ficheros del almacén de contabilidad de la nube (`YalaSyncMeta`, `-Dev`, `-UITest`), el mismo que
    /// arma `SwiftDataConfiguration` a partir del nombre de la base.
    static let prefijoContabilidadDeLaNube = "YalaSyncMeta"

    /// ¿Este aviso puede traer algo que la app enseña? `storeURL` es `userInfo["storeURL"]` del aviso.
    static func cuentaParaLaApp(storeURL: URL?) -> Bool {
        guard let storeURL else { return true }
        return !storeURL.lastPathComponent.hasPrefix(prefijoContabilidadDeLaNube)
    }

    /// Lo mismo, leído del aviso tal como llega.
    static func cuentaParaLaApp(_ aviso: Notification) -> Bool {
        cuentaParaLaApp(storeURL: aviso.userInfo?[NSPersistentStoreURLKey] as? URL)
    }
}
