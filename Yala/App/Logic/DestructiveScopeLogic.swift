//
//  DestructiveScopeLogic.swift
//  Yala
//
//  Lógica PURA de la "hoja de alcance" destructiva (D4, §3.1/§3.3 del estudio MODO-NUBE-GESTION-DATOS-UX,
//  ratificada 2026-07-19). Decide la ESTRUCTURA del sheet de confirmación — qué filas (📱 dispositivo /
//  ☁️ iCloud|cuenta de Yala / 👥 grupos) aparecen y con qué tono, qué etiqueta lleva la fila ☁️, qué
//  líneas condicionales extra y si hay acción secundaria. NO decide el texto localizado (eso lo mapea
//  `DestructiveScopeSheet.Config.make` a partir de este modelo).
//
//  **Paso 9 del rediseño de sesiones (2026-09-11, ADR 2026-09-09 «Sesiones — dos ejes» §5-6).** Dos
//  botones en Ajustes —«Cerrar sesión» y «Vaciar datos»— y un verbo por sesión en las cuatro celdas. Las
//  operaciones de abajo son UNA por celda × lo que cambia el texto de su confirmación, que es donde vive
//  el detalle de qué se borra y qué queda (decisión de Jürgen: nada de subtítulos por fila). Se retiraron
//  `exitYalaLegacy` y `exitYalaGroups` («Salir de Yala en este dispositivo») y `deleteFrozenCopy`, que
//  no tenía ningún call-site.
//
//  Es SOLO capa de presentación: los servicios (`DataWipeService`, `CloudSessionSignOut`,
//  `AccountDeletionService`) NO se deciden aquí. `nonisolated enum` sin estado ni dependencias de
//  UI/SwiftData — testeable por tabla (operación × etiqueta ☁️ × deuda × huella).
//
//  Reutiliza `AccountDeletionMessageLogic.lines(...)` (D5) para las líneas condicionales de eliminar-cuenta:
//  la decisión de qué avisos aparecen (deudas, desvío cruzado, copia iCloud congelada, huella legacy) sigue
//  viviendo en un solo sitio; aquí solo se descarta `.base` (que se reparte en las 3 filas).
//

import Foundation

nonisolated enum DestructiveScopeLogic {

    /// Una variante por celda del ADR × lo que cambia su texto. El callsite la resuelve con
    /// `wipeOperation`, `signOutOperation` y `deleteAccountOperation` (abajo), no a mano.
    enum Operation: Equatable, CaseIterable {
        // MARK: Vaciar datos — «grupos, nunca»
        /// Privada o nube (C · D · E): la vida personal entera. En privada se borra también de iCloud, y
        /// con ello de los dispositivos cuyos datos personales viven en ESE iCloud — que es lo que la hoja
        /// nombra desde el 2026-09-14, y no «cualquier dispositivo con este Apple ID»: uno prestado o con
        /// la cuenta de Yala ya no obedece la señal (`wipeSignalObeyedByThisSession`).
        case wipeDataFull
        /// Solo grupos (F) con un store que no espeja: perfil + preferencias. No hay vida personal que vaciar
        /// ni nada que viaje a otro dispositivo (`wipeOperation`).
        case wipeDataGroupsOnly

        // MARK: Eliminar mi cuenta — vive dentro de «Tu cuenta de Yala»
        /// Nube completa (E): la vida personal vive en la cuenta de Yala.
        case deleteAccountCloud
        /// La cuenta de grupos de una sesión PRIVADA (D). Desde el 2026-10-29 (decisión de Jürgen, encargo S27i) se lleva
        /// también lo personal: de este dispositivo y de su iCloud, y el dispositivo vuelve al Welcome. Hasta ese día lo
        /// personal no se tocaba (L20-10), y quien quería borrar todo tenía que saber que además había que vaciar.
        case deleteAccountGroupsOnly
        /// Solo grupos SIN sesión privada (F): la cuenta, y con ella lo que haya en este dispositivo.
        case deleteAccountGroupsOnlyNoPrivate
        /// iCloud privado SIN cuenta de Yala (C), decisión de Jürgen del 2026-11-19: no hay servidor que borrar; se van los
        /// datos de Yala de su iCloud y de este dispositivo, y el dispositivo vuelve al Welcome. Sin grupos en el teléfono.
        case deleteAccountICloud
        /// La misma celda C con filas de grupos en el teléfono (una sesión de grupos que caducó): el teléfono las olvida y
        /// siguen en esa cuenta, igual que en su «Cerrar sesión» (`signOutPrivateWithGroups`).
        case deleteAccountICloudWithGroups

        // MARK: Cerrar sesión — el mismo verbo en las cuatro celdas
        /// Privada (C) con copia en iCloud: se borra de este dispositivo tras subir lo pendiente.
        case signOutPrivate
        /// Privada (C) SIN iCloud activo: no hay copia en ninguna parte y se borra para siempre.
        case signOutPrivateNoCopy
        /// «Equipo» (D) con copia en iCloud: lo personal queda en iCloud y los grupos en la cuenta.
        case signOutPrivateWithGroups
        /// «Equipo» (D) SIN iCloud activo: lo personal se pierde; los grupos quedan en la cuenta.
        case signOutPrivateWithGroupsNoCopy
        /// Nube completa (E): datos seguros en la cuenta; el dispositivo vuelve a recién instalado.
        case signOutCloud
        /// Solo grupos (F): los grupos siguen en la cuenta; el dispositivo vuelve a recién instalado.
        case signOutGroupsOnly
    }

    /// Etiqueta de la fila ☁️ — mata C2 de raíz (el copy no caduca por modo).
    enum CloudLabel: Equatable { case icloud, cloudAccount }

    enum Location: Equatable { case device, cloud, groups }

    /// Tono del detalle de cada fila. `.destructive` = se borra (destacado, rojo); `.preserved` = no se toca
    /// (secundario); `.neutral` = cambia pero sobrevive (p.ej. "sigues apareciendo como «Usuario eliminado»").
    enum Tone: Equatable { case destructive, preserved, neutral }

    /// Líneas condicionales que van BAJO las 3 filas. Las 4 primeras espejan `AccountDeletionMessageLogic.Line`
    /// (D5); `.multiDeviceResidual` es exclusiva de Vaciar en `.cloud` (D9 — declarar el residual en copy);
    /// `.noICloudCopy` es exclusiva del cierre privado sin iCloud (decisión de Jürgen: se avisa de que no hay
    /// copia en ninguna parte).
    enum ExtraLine: Equatable {
        case debtWarning, crossRefer, frozenICloud, legacyFootprint, multiDeviceResidual, noICloudCopy
    }

    /// Acciones secundarias SEGURAS de la hoja (steer-away de la destrucción), EN ORDEN de aparición. La
    /// lógica pura decide el CONJUNTO y el ORDEN (fiel a "la ESTRUCTURA la decide DestructiveScopeLogic");
    /// la factory mapea cada kind a su label/id/handler/caption. `.viewGroups` = "Ver mis grupos" (→ tab
    /// Grupos; eliminar-cuenta o Vaciar con deuda); `.exportBefore` = "Exportar antes" (red de seguridad
    /// §m.4): Vaciar completo, y desde L20-8 (decisión de Jürgen, 2026-10-18) los cierres de sesión sin copia en
    /// iCloud y el borrado de la cuenta de la nube, los tres sitios donde lo personal se pierde para siempre.
    ///
    /// «También salir de mis grupos» (el batch D10) ya no es de esta hoja: L19-12 (2026-10-18) lo llevó a Ajustes de
    /// Grupos, con su propia confirmación. Aquí parecía el botón principal de Vaciar y salía de todos sin preguntar.
    enum SecondaryKind: Equatable { case viewGroups, exportBefore }

    struct RowSpec: Equatable {
        let location: Location
        let tone: Tone
    }

    struct Model: Equatable {
        /// SIEMPRE 3, en orden `device → cloud → groups` (las 3 filas escaneables del diseño).
        let rows: [RowSpec]
        /// Etiqueta de la fila ☁️ (eco del parámetro — el callsite ya la resolvió).
        let cloudLabel: CloudLabel
        /// ¿Hay nota de conservación ("qué se conserva / vuelta atrás")? El texto lo pone el factory por operación.
        let hasConservationNote: Bool
        /// Líneas condicionales EN ORDEN.
        let extraLines: [ExtraLine]
        /// Acciones secundarias SEGURAS EN ORDEN (steer-away). Vacío = solo [destructiva][Cancelar].
        let secondaryActions: [SecondaryKind]
    }

    // MARK: - Qué operación le toca a cada celda

    /// Etiqueta de la fila ☁️ según dónde viven los datos: `.cloud` → cuenta de Yala; resto → iCloud.
    static func cloudLabel(storageMode: StorageMode) -> CloudLabel {
        storageMode == .cloud ? .cloudAccount : .icloud
    }

    /// Etiqueta de la fila ☁️ para una operación concreta. Por defecto sigue a `storageMode`, salvo las
    /// operaciones cuya fila ☁️ habla SIEMPRE de la cuenta de Yala: eliminar cuenta (se borra la cuenta del
    /// backend) y los cierres de una sesión en la nube cuyo dispositivo está en `.icloud` — solo grupos (F)
    /// y la visita M1 —, donde lo que queda a salvo es la cuenta y no un iCloud que no guarda nada suyo.
    static func cloudLabel(for operation: Operation, storageMode: StorageMode) -> CloudLabel {
        switch operation {
        case .deleteAccountCloud, .deleteAccountGroupsOnly, .deleteAccountGroupsOnlyNoPrivate,
             .signOutGroupsOnly:
            return .cloudAccount
        case .wipeDataFull, .wipeDataGroupsOnly, .signOutPrivate, .signOutPrivateNoCopy,
             .signOutPrivateWithGroups, .signOutPrivateWithGroupsNoCopy, .signOutCloud:
            return cloudLabel(storageMode: storageMode)
        // Sin cuenta de Yala lo que se borra en la nube es la copia de su iCloud.
        case .deleteAccountICloud, .deleteAccountICloudWithGroups:
            return .icloud
        }
    }

    /// Operación de Vaciar según la sesión (C4, §3.3.1) y lo que el store tiene debajo.
    ///
    /// `hasPrivateSession` es EL EJE 1 del ADR 2026-09-09 y distingue "sin vida personal" (solo grupos →
    /// perfil + prefs) de "con vida personal" (todo lo demás → corpus personal completo). Una sesión
    /// backend viva NUNCA baja el scope: el «equipo» (D, onboarding completado + sesión solo-grupos) tiene
    /// `hasPrivateSession == true` ⇒ `.wipeDataFull`, con la fila 👥 reflejando sus grupos. Por eso NO se
    /// recibe la sesión como parámetro.
    ///
    /// El callsite lo lee de `PrivateSessionMark.hasPrivateSession` —la lectura que ante una marca
    /// AUSENTE responde `true`—, y aquí eso significa barrer de más, que es el lado barato: la hoja
    /// nombra todo lo que va a borrar antes de que nadie confirme.
    ///
    /// **`personalMountAttachesMirror` sube el scope de un solo-grupos cuyo store ESPEJA** (review adversarial
    /// del paso 9). «Vaciar datos» borra FILAS, y con el espejo montado esos borrados se exportan: salen a
    /// iCloud, y de ahí a los demás dispositivos que lean de ese mismo iCloud. Pasa, por ejemplo, en una
    /// instalación anterior al paso 5, y ahí la hoja de solo grupos decía «No se tocan» sobre un borrado que
    /// cruzaba a otros dispositivos. Con espejo, la hoja es la completa, cuya fila ☁️ nombra ese cruce.
    static func wipeOperation(hasPrivateSession: Bool, personalMountAttachesMirror: Bool) -> Operation {
        !hasPrivateSession && !personalMountAttachesMirror ? .wipeDataGroupsOnly : .wipeDataFull
    }

    /// Qué alcance nombra el párrafo de la pantalla «Vaciar mis datos», el que se lee ANTES de tocar.
    enum WipeDescription: Equatable {
        /// Cuentas, registros, presupuestos… todo lo personal (`l20d.wipe.sentence.icloud` / `.cloud`).
        case wholePersonalData
        /// Solo el perfil y las preferencias; los grupos no se tocan
        /// (`l20d.wipe.sentence.groupsOnly`).
        case profileAndPreferences
    }

    /// **El párrafo de la pantalla sale de la MISMA operación que la hoja y el borrado** (decisión de
    /// Jürgen, 2026-10-07, ticket `wipe-copy-reads-one-axis-while-the-sheet-reads-two`). Hasta entonces el
    /// párrafo leía un solo término (¿hay sesión privada?) y la operación dos, y en la celda «sin sesión
    /// privada + store que espeja» la pantalla prometía «tu perfil y tus preferencias» sobre un borrado
    /// completo que sale a iCloud. Derivando de la operación ya no pueden discrepar: un término nuevo en
    /// `wipeOperation` mueve los dos a la vez.
    ///
    /// Las operaciones que no son de Vaciar no tienen párrafo (`nil`). El `switch` es exhaustivo a
    /// propósito: una operación de Vaciar nueva no compila hasta que alguien decida qué texto la nombra.
    static func wipeDescription(for operation: Operation) -> WipeDescription? {
        switch operation {
        case .wipeDataFull:
            return .wholePersonalData
        case .wipeDataGroupsOnly:
            return .profileAndPreferences
        case .deleteAccountCloud, .deleteAccountGroupsOnly, .deleteAccountGroupsOnlyNoPrivate,
             .deleteAccountICloud, .deleteAccountICloudWithGroups,
             .signOutPrivate, .signOutPrivateNoCopy, .signOutPrivateWithGroups,
             .signOutPrivateWithGroupsNoCopy, .signOutCloud, .signOutGroupsOnly:
            return nil
        }
    }

    /// ¿«Vaciar datos» avisa a los OTROS dispositivos del Apple ID para que se vacíen también? Solo desde una
    /// sesión PRIVADA (C · D), que es la única cuyos datos son los del Apple ID.
    ///
    /// **La señal viaja por el iCloud KV del Apple ID** (`PreferenceSyncService.signalWipeInitiated` escribe
    /// `lastWipeTimestamp`), y quien la recibe borra FILAS — con el espejo montado, eso borra además su
    /// iCloud. **Desde el 2026-09-14 solo la obedece una sesión privada** (`wipeSignalObeyedByThisSession`,
    /// abajo); hasta entonces la obedecía todo dispositivo con el onboarding hecho, que es el bug que ese
    /// otro extremo cierra. Ojo al leer lo que sigue: describe por qué la señal no debe SALIR de E ni de F. Emitida desde una sesión en la nube (E) o solo-grupos (F)
    /// —la persona que usa el móvil prestado del dueño, el caso que el ADR 2026-09-09 hace normal— vaciaba
    /// el iPad privado del dueño y su iCloud. Lo medió la review adversarial del plan del paso 9. La nube ya
    /// propaga su vaciado por la cuenta (el motor sube los borrados); F no borra nada fuera de este teléfono.
    /// **Lee `confirmedPrivateSession` y no `hasPrivateSession`** (ADR 2026-09-09, eje 1). Los dieciséis
    /// consumidores de la lectura permisiva, ante una marca ausente, fallan hacia «hay vida personal que
    /// proteger» y con eso conservan o esperan de más — barato. Los de la estricta, no: su `true`
    /// equivocado BORRA. Aquí, además, el borrado sale de este teléfono y ordena a los DEMÁS dispositivos
    /// del Apple ID vaciarse, así que fallar hacia `true` reintroduce exactamente el daño que esta función
    /// existe para impedir. Por eso su entrada es la lectura que ante la ausencia responde `false`: sin
    /// marca no se afirma que la sesión sea privada, y sin esa afirmación no se toca nada fuera de aquí.
    ///
    /// **Fue el ÚNICO consumidor de la estricta hasta el 2026-09-14**, y esa frase estaba escrita aquí.
    /// Hoy son varios: éste, los dos extremos del receptor (`wipeSignalObeyedByThisSession`) y el aviso
    /// que ese mismo receptor calla en la celda que no obedece. El conteo exacto lo fija
    /// `PrivateSessionMarkWiringTests`, que es donde hay que mirarlo — **el TIPO, no el fichero**: vive
    /// como segunda `@Suite` dentro de `PrivateSessionMarkTests.swift`, y `-only-testing` filtra por
    /// tipo. Una prosa que cuenta call-sites caduca sin avisar, y ésta ya caducó una vez.
    ///
    /// **Lee el modo O el espejo montado (2026-12-14, ticket `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`,
    /// opción C de Jürgen).** Hasta ese día leía solo `storageMode == .icloud`, que es un PROXY de «¿el store de este
    /// teléfono espeja el iCloud del Apple ID?». El proxy se rompe en las dos ventanas donde `.cloud` convive con el espejo
    /// VIVO, que el repo declara legítimas (`StorageModePersistence.isCloudWithMirrorOn`): la ida a la nube hasta el
    /// relanzamiento y la vuelta a iCloud tras montar el espejo. Ahí la sesión es privada y sus filas son las del Apple ID,
    /// y el receptor dejaba de obedecer: como la detección consume la señal (`WipeKey.localWipe`), la perdía para siempre
    /// (ticket `remote-wipe-signal-is-burned-even-when-the-session-ignores-it`). **Es un O, no un Y, y no sustituye al
    /// modo**: `attachesCloudKitMirror` es `false` para `.neutralNoMirror`, el mount de toda instalación fresca, y como
    /// sustituto apagaría la señal entera (regla de `swiftdata-cloudkit.md`, «`ubiquityIdentityToken` mide iCloud DRIVE»).
    /// El testigo del mount miente en los hosts de test: los llamadores lo leen por `RemoteWipeMirrorWitness`, con su seam.
    static func wipeSignalsAppleIDDevices(confirmedPrivateSession: Bool, storageMode: StorageMode,
                                          personalMountAttachesMirror: Bool) -> Bool {
        confirmedPrivateSession && (storageMode == .icloud || personalMountAttachesMirror)
    }

    /// ¿ESTE dispositivo OBEDECE una señal de vaciado que le llega por el iCloud KV del Apple ID?
    ///
    /// **Es la otra mitad de `wipeSignalsAppleIDDevices`, y delega en ella a propósito.** Las dos
    /// responden la MISMA pregunta —«¿los datos de este dispositivo son los del Apple ID?»— desde los dos
    /// extremos del mismo canal. Copiar el cuerpo dejaba dos predicados que «siempre van juntos» libres de
    /// divergir en el commit siguiente, y la divergencia que importa es silenciosa: un receptor más ancho
    /// que su emisor borra filas que nadie quiso borrar. Delegando, el compilador los mantiene atados.
    ///
    /// **Qué arregla.** El paso 9 cerró el EMISOR: la señal solo SALE de una sesión privada. El receptor
    /// seguía sin mirar qué sesión tiene — la obedecía todo dispositivo con el onboarding hecho
    /// (`RemoteWipeSignalDecider`). Un iPad del mismo Apple ID con una sesión en la nube (E) borraba sus
    /// filas y **el motor subía esos borrados a SU cuenta**; en solo-grupos (F) —el móvil prestado que el
    /// ADR 2026-09-09 hace normal— borraba el perfil de quien lo está usando. En ninguna de las dos son
    /// los datos del Apple ID de este teléfono los que la señal nombra.
    ///
    /// **Con una salvedad que este fichero ya documenta 40 líneas más arriba** (`wipeOperation`, el
    /// término `personalMountAttachesMirror`): un solo-grupos anterior al paso 5 monta un store que SÍ
    /// espeja, y ahí sus borrados sí salen al iCloud del Apple ID. Para esa población la frase de arriba
    /// es falsa por los dos lados —ni el emisor ni el receptor consultan el mount—, y esa población está
    /// MEDIDA en **cero** desde el 2026-09-14: cero altas solo-grupos en la telemetría de producción de los
    /// 90 días, cero identidades en el backend de Grupos, y el camino solo existe en los tres builds de
    /// TestFlight que ni siquiera traen el eje compilado. El desglose y qué la reabriría, en
    /// `PrivateSessionMark.backfillIfNeeded`; el ticket
    /// `remote-wipe-axis-misses-groups-only-installs-before-the-mount-mark` se cerró con ese número.
    ///
    /// **Por qué el emisor arreglado no basta, que es la pregunta obvia.** La señal la escribe la app del
    /// OTRO dispositivo, y esa app puede ser una versión anterior al paso 9 que emita desde cualquier
    /// celda. El timestamp tampoco dice de qué sesión salió: es un `Double` en el KV. El receptor decide
    /// por SU propia sesión, nunca por confianza en quién emitió.
    ///
    /// **Y un tercer consumidor que no borra: el AVISO** (2026-09-14). El alert de «tus datos fueron
    /// eliminados de iCloud» no cuelga de la señal sino de que las filas desaparezcan del store, y quien
    /// las baja es el espejo de CloudKit — montado también en el teléfono prestado. Sin este predicado
    /// delante, el dueño vacía desde su iPad y a quien tiene el móvil en la mano le salta un aviso sobre
    /// datos que no son suyos, con un botón que lo expulsa al onboarding. Comparte eje porque comparte
    /// la pregunta, y porque el signo de su error es el mismo: `true` de más afirma algo falso sobre
    /// datos ajenos, `false` de más solo calla. Vive en el `onChange` de `hasPersonalData` de
    /// `ContentView`, pegado al único punto que enciende ese aviso.
    ///
    /// **Falla CERRADO**, y por eso su entrada es `confirmedPrivateSession` —marca ausente ⇒ `false`— y no
    /// `hasPrivateSession`: equivocarse hacia `true` BORRA filas, que es el lado caro. El parque existente
    /// no se apaga por eso, y está medido: `AppBootstrapper` backfillea la marca en su paso 0.0-bis, que
    /// corre ANTES de `PreferenceSyncService.bootstrap()` (paso 0), el primer sitio del ARRANQUE que mira
    /// la señal. Los otros dos lectores no van por ahí —el pull-to-refresh del Panel y el observer del
    /// iCloud-KV— y para cuando pueden disparar, la marca lleva asentada desde el boot.
    static func wipeSignalObeyedByThisSession(confirmedPrivateSession: Bool, storageMode: StorageMode,
                                              personalMountAttachesMirror: Bool) -> Bool {
        wipeSignalsAppleIDDevices(confirmedPrivateSession: confirmedPrivateSession, storageMode: storageMode,
                                  personalMountAttachesMirror: personalMountAttachesMirror)
    }

    /// Operación de la hoja de «Cerrar sesión» para el camino que el coordinador va a recorrer.
    ///
    /// `hasICloudCopy` solo afecta a las dos celdas privadas: sin iCloud activo no hay copia en ninguna
    /// parte, y la hoja lo tiene que decir antes del gesto (decisión de Jürgen: no se bloquea, se avisa, con
    /// confirmación reforzada). Lo decide `PrivateSignOutExportGateLogic.copyChannel` AL TOCAR, y viaja con
    /// la confirmación: la ejecución no lo recalcula a peor.
    ///
    /// `forgetsBackendGroups`: la privada sin sesión (C) cuyo store de grupos guarda filas del canal backend
    /// —una sesión de grupos que caducó— las OLVIDA al cerrar (`CloudSessionSignOut.hasBackendGroupRows`). Su
    /// hoja es entonces la del «equipo», que dice la verdad sobre ellos: este dispositivo los olvida y siguen
    /// en la cuenta. La privada pura decía «No se tocan» sobre un store que el cierre borraba (review
    /// adversarial del paso 9). Sin valor por defecto: la vista tiene que preguntarlo.
    static func signOutOperation(path: CloudSignOutFlowLogic.Path, hasICloudCopy: Bool,
                                 forgetsBackendGroups: Bool) -> Operation {
        switch path {
        case .privateSignOut where forgetsBackendGroups:
            return hasICloudCopy ? .signOutPrivateWithGroups : .signOutPrivateWithGroupsNoCopy
        case .privateSignOut:
            return hasICloudCopy ? .signOutPrivate : .signOutPrivateNoCopy
        case .privateWithGroupsSignOut:
            return hasICloudCopy ? .signOutPrivateWithGroups : .signOutPrivateWithGroupsNoCopy
        case .cloudSecureSignOut:
            return .signOutCloud
        case .groupsOnlySignOut:
            return .signOutGroupsOnly
        }
    }

    /// Operación de «Eliminar mi cuenta»: la cuenta de la nube completa (E), la de grupos de una sesión
    /// privada (D; desde el encargo S27i se lleva también lo personal, de este dispositivo y de su iCloud) o la de un
    /// solo-grupos sin sesión privada (F, se va también lo local). Misma decisión que el cierre local de
    /// `AccountDeletionService`.
    ///
    /// **Sin cuenta de Yala (C, iCloud privado) desde el 2026-11-19**: `hasYalaAccount == false` en `.icloud` con sesión
    /// privada es la celda C, que no tiene servidor que borrar. `deviceHasGroupRows` elige su fila 👥, como
    /// `forgetsBackendGroups` en su cierre de sesión. Sin valores por defecto: la vista tiene que preguntarlo.
    static func deleteAccountOperation(storageMode: StorageMode, hasPrivateSession: Bool,
                                       hasYalaAccount: Bool, deviceHasGroupRows: Bool) -> Operation {
        if storageMode == .cloud { return .deleteAccountCloud }
        if !hasYalaAccount && hasPrivateSession {
            return deviceHasGroupRows ? .deleteAccountICloudWithGroups : .deleteAccountICloud
        }
        return hasPrivateSession ? .deleteAccountGroupsOnly : .deleteAccountGroupsOnlyNoPrivate
    }

    /// ¿Ajustes ofrece «Eliminar mi cuenta» en la tarjeta del final, junto a «Cerrar sesión»? Solo en la celda C (iCloud
    /// privado sin cuenta de Yala), la de esa tarjeta (`signOutRemovesDeviceData`). Con cuenta de Yala la fila vive
    /// dentro de «Tu cuenta de Yala», a dos toques (App Store 5.1.1(v)).
    static func offersICloudAccountDeletion(path: CloudSignOutFlowLogic.Path, hasYalaAccount: Bool) -> Bool {
        !hasYalaAccount && signOutRemovesDeviceData(path: path)
    }

    /// UX 2.2 · L20-6 (decisión de Jürgen, 2026-10-18): **sin cuenta de Yala, la salida se llama por lo que hace.** En la
    /// celda privada sin sesión en la nube (C) no hay ninguna sesión que «cerrar»: lo que pasa es que los datos se van de
    /// este iPhone y siguen en iCloud. Ahí la fila dice «Quitar mis datos de este iPhone», va sola al final de Ajustes, y la
    /// hoja que abre lleva el mismo verbo. Con cuenta de Yala (D, E, F) se sigue llamando «Cerrar sesión».
    ///
    /// Decide por el CAMINO y no por la operación: `.privateSignOut` con filas de grupos de una sesión caducada resuelve la
    /// operación del «equipo» (`signOutPrivateWithGroups`), y sigue siendo la misma fila sin cuenta viva.
    static func signOutRemovesDeviceData(path: CloudSignOutFlowLogic.Path) -> Bool {
        path == .privateSignOut
    }

    /// ¿La confirmación de la hoja necesita un SEGUNDO gesto? Solo los cierres sin copia en iCloud: son los
    /// únicos «Cerrar sesión» que destruyen algo que no existe en ninguna otra parte (confirmación reforzada,
    /// decisión de Jürgen del 2026-09-09).
    static func requiresNoCopyConfirmation(_ operation: Operation) -> Bool {
        operation == .signOutPrivateNoCopy || operation == .signOutPrivateWithGroupsNoCopy
    }

    // MARK: - A dónde lleva «Vaciar datos»

    /// Dónde aterriza la app tras «Vaciar datos».
    ///
    /// **Decisión de Jürgen del 2026-10-29 (encargo S27i), que supera la del 28-oct (card `l9rw`, onboarding):** ahora que
    /// existe «Cerrar sesión», vaciar borra el contenido y nada más. La sesión, la cuenta, los grupos y los ajustes de la
    /// persona —nombre, divisa, tema, recordatorios— se quedan, y por eso no hay bienvenida que repetir.
    enum WipeLanding: Equatable {
        /// Con vida personal (C · D · E): el Panel vacío, con el aviso de crear la primera cuenta. Las categorías de serie
        /// se vuelven a sembrar en el mismo borrado (`keepsPersonSettings`).
        case panel
        /// Solo grupos (F): la app sigue enseñando sus grupos. No hay vida personal que volver a crear.
        case groupsShell
    }

    static func wipeLanding(hasPrivateSession: Bool) -> WipeLanding {
        hasPrivateSession ? .panel : .groupsShell
    }

    /// ¿El borrado de «Vaciar datos» conserva los ajustes de la persona? Sale del aterrizaje y no de otro predicado: quien se
    /// queda en el Panel no pasa por la bienvenida que los volvería a pedir, y quien vuelve a la shell de grupos no tiene
    /// vida personal cuyos ajustes conservar (su vaciado ES el de perfil y preferencias, `wipeDataGroupsOnly`).
    static func wipeKeepsPersonSettings(_ landing: WipeLanding) -> Bool {
        landing == .panel
    }

    // MARK: - El modelo de la hoja

    /// Modelo estructural de la hoja para una operación. `cloudLabel` la pasa el callsite; `hasOutstandingDebt`
    /// / `hasLegacyCloudKitFootprint` solo influyen en `deleteAccount*` y en las secundarias de Vaciar.
    static func model(
        operation: Operation,
        cloudLabel: CloudLabel,
        hasOutstandingDebt: Bool = false,
        hasLegacyCloudKitFootprint: Bool = false
    ) -> Model {
        switch operation {
        case .wipeDataFull:
            // 📱 y ☁️ se borran de verdad (el export a iCloud es el invariante (a) usado a favor); 👥 intactos.
            return Model(
                rows: [.init(location: .device, tone: .destructive),
                       .init(location: .cloud, tone: .destructive),
                       .init(location: .groups, tone: .preserved)],
                cloudLabel: cloudLabel,
                hasConservationNote: true,
                // D9: en `.cloud` declarar el residual multi-device. `.icloud` → sin línea, y la razón
                // cambió el 2026-09-14: antes era que su fila ☁️ «ya nombra todos los dispositivos del
                // Apple ID» — una promesa que dejó de cumplirse. Hoy esa fila ACOTA el alcance en su propio
                // texto (`wipeScopeCloudICloudPersonal`), así que no hay promesa fuerte que matizar. Reponer
                // aquí la línea se evaluó y se descartó (decisión de Jürgen, 2026-09-14): no afirma que en
                // `.icloud` no exista residual alguno, solo que la hoja no lo declara.
                extraLines: cloudLabel == .cloudAccount ? [.multiDeviceResidual] : [],
                // "Exportar antes" SIEMPRE (red de seguridad §m.4); con deuda, "Ver mis grupos" va PRIMERO
                // (protege a terceros: saldar antes de destruir).
                secondaryActions: hasOutstandingDebt ? [.viewGroups, .exportBefore] : [.exportBefore])

        case .wipeDataGroupsOnly:
            // Solo grupos: perfil + preferencias, en ESTE dispositivo. Desde el paso 9 no se avisa a los demás
            // dispositivos del Apple ID (`wipeSignalsAppleIDDevices`), así que la fila ☁️ no se toca. Sin nota
            // de conservación: no hay cuenta personal ni Pro que mencionar; la fila 👥 ya lo dice.
            return Model(
                rows: [.init(location: .device, tone: .destructive),
                       .init(location: .cloud, tone: .preserved),
                       .init(location: .groups, tone: .preserved)],
                cloudLabel: cloudLabel,
                hasConservationNote: false,
                extraLines: [],
                // Sin export (no hay wizard personal; los grupos se exportan desde la fila de Ajustes).
                // Con deuda de grupos sí ofrece "Ver mis grupos".
                secondaryActions: hasOutstandingDebt ? [.viewGroups] : [])

        case .deleteAccountCloud, .deleteAccountGroupsOnly, .deleteAccountGroupsOnlyNoPrivate:
            let isCloud = (operation == .deleteAccountCloud)
            // `.cloud`: la vida personal muere en device + cuenta. D: desde el 2026-10-29 también (este dispositivo y su
            // iCloud). F: no hay vida privada que conservar y el dispositivo vuelve a recién instalado. Las tres 📱
            // destructive; ☁️ muere siempre la cuenta; 👥 = anonimización.
            return Model(
                rows: [.init(location: .device, tone: .destructive),
                       .init(location: .cloud, tone: .destructive),
                       .init(location: .groups, tone: .neutral)],
                cloudLabel: cloudLabel,
                hasConservationNote: false,
                // Reutiliza la decisión D5 (`AccountDeletionMessageLogic`), descartando `.base` (repartida en
                // filas). `isCloud` es false en las dos de grupos: la copia congelada de iCloud del cutover
                // solo existe para quien migró su vida personal a la nube.
                extraLines: AccountDeletionMessageLogic.lines(
                    isCloud: isCloud,
                    hasOutstandingDebt: hasOutstandingDebt,
                    hasLegacyCloudKitFootprint: hasLegacyCloudKitFootprint
                ).compactMap(Self.mapDeleteAccountLine),
                // L20-8: donde se va lo personal, «Exportar antes» lo deja en un archivo: la nube (E) y, desde el
                // 2026-10-29, la cuenta de grupos con sesión privada (D). F no tiene registros personales que exportar.
                secondaryActions: {
                    let export: [SecondaryKind] = operation == .deleteAccountGroupsOnlyNoPrivate ? [] : [.exportBefore]
                    return (hasOutstandingDebt ? [.viewGroups] : []) + export
                }())

        case .deleteAccountICloud, .deleteAccountICloudWithGroups:
            // C: 📱 y ☁️ (su iCloud) se borran para siempre. 👥: sin grupos en el teléfono no se tocan; con filas de una
            // sesión de grupos que caducó, el teléfono las olvida y siguen en esa cuenta (neutral). Sin cuenta de Yala no
            // hay líneas de deudas ni de copia congelada. «Exportar antes»: lo personal se pierde para siempre (L20-8).
            return Model(
                rows: [.init(location: .device, tone: .destructive),
                       .init(location: .cloud, tone: .destructive),
                       .init(location: .groups,
                             tone: operation == .deleteAccountICloudWithGroups ? .neutral : .preserved)],
                cloudLabel: cloudLabel,
                hasConservationNote: false,
                extraLines: [],
                secondaryActions: [.exportBefore])

        case .signOutPrivate:
            // Se borra de este dispositivo (📱 neutral: cambia, pero sin pérdida — antes se sube lo pendiente);
            // iCloud intacto (☁️ preserved); sin cuenta de grupos (👥 preserved: no se tocan).
            return Model(
                rows: [.init(location: .device, tone: .neutral),
                       .init(location: .cloud, tone: .preserved),
                       .init(location: .groups, tone: .preserved)],
                cloudLabel: cloudLabel,
                hasConservationNote: true,
                extraLines: [],
                secondaryActions: [])

        case .signOutPrivateNoCopy:
            // Sin iCloud activo: lo de este dispositivo es la única copia (📱 y ☁️ destructive — la ☁️ dice que
            // no hay copia). Sin nota de conservación: no hay vuelta atrás que prometer.
            return Model(
                rows: [.init(location: .device, tone: .destructive),
                       .init(location: .cloud, tone: .destructive),
                       .init(location: .groups, tone: .preserved)],
                cloudLabel: cloudLabel,
                hasConservationNote: false,
                extraLines: [.noICloudCopy],
                // L20-8: sin copia en ninguna parte, la salida que no pierde nada es llevarse el archivo.
                secondaryActions: [.exportBefore])

        case .signOutPrivateWithGroups:
            // «Equipo»: lo personal queda en iCloud y los grupos en la cuenta (👥 neutral: el dispositivo los
            // olvida, siguen en la cuenta).
            return Model(
                rows: [.init(location: .device, tone: .neutral),
                       .init(location: .cloud, tone: .preserved),
                       .init(location: .groups, tone: .neutral)],
                cloudLabel: cloudLabel,
                hasConservationNote: true,
                extraLines: [],
                secondaryActions: [])

        case .signOutPrivateWithGroupsNoCopy:
            // «Equipo» sin iCloud: lo personal se pierde; los grupos siguen en la cuenta.
            return Model(
                rows: [.init(location: .device, tone: .destructive),
                       .init(location: .cloud, tone: .destructive),
                       .init(location: .groups, tone: .neutral)],
                cloudLabel: cloudLabel,
                hasConservationNote: false,
                extraLines: [.noICloudCopy],
                secondaryActions: [.exportBefore])

        case .signOutCloud:
            // El device se resetea a "recién instalado" (wipe por archivos al boot) pero los datos están
            // seguros en la cuenta → 📱 neutral (cambia, sin pérdida); ☁️/👥 preserved.
            return Model(
                rows: [.init(location: .device, tone: .neutral),
                       .init(location: .cloud, tone: .preserved),
                       .init(location: .groups, tone: .preserved)],
                cloudLabel: cloudLabel,
                hasConservationNote: true,
                extraLines: [],
                secondaryActions: [])

        case .signOutGroupsOnly:
            // Solo grupos: el dispositivo vuelve a recién instalado (📱 neutral); la cuenta sigue (☁️
            // preserved); el dispositivo olvida los grupos, que siguen en la cuenta (👥 neutral).
            return Model(
                rows: [.init(location: .device, tone: .neutral),
                       .init(location: .cloud, tone: .preserved),
                       .init(location: .groups, tone: .neutral)],
                cloudLabel: cloudLabel,
                hasConservationNote: true,
                extraLines: [],
                secondaryActions: [])

        }
    }

    /// Mapea una `AccountDeletionMessageLogic.Line` (D5) a la `ExtraLine` de la hoja, descartando `.base`
    /// (que en la hoja se reparte en las 3 filas). El orden lo preserva el `compactMap` del callsite.
    private static func mapDeleteAccountLine(_ line: AccountDeletionMessageLogic.Line) -> ExtraLine? {
        switch line {
        case .base:            return nil
        case .debtWarning:     return .debtWarning
        case .crossRefer:      return .crossRefer
        case .frozenICloud:    return .frozenICloud
        case .legacyFootprint: return .legacyFootprint
        }
    }
}

/// **El testigo del espejo que leen los dos extremos de la señal de vaciado**, con su seam (2026-12-14, ticket
/// `storage-mode-is-a-proxy-for-the-mirror-in-the-wipe-signal`). En producción es el mismo testigo que
/// `CloudSessionSignOut.personalMountAttachesMirror`: el del mount de este proceso.
///
/// **En los hosts de test MIENTE** (regla «El testigo del mount MIENTE en los hosts de test» de `swiftdata-cloudkit.md`):
/// ni el host de unit ni el de XCUITest capturan la decisión de mount, y `personalStoreMountedDecision` se queda en
/// `.iCloudMirror`. Con el eje en O, ese `true` haría obedecer la señal a toda sesión privada de la nube en cada test. Por
/// eso el default en un host de test es su verdad (`false`, nada espeja) y el test que quiera la ventana del cutover lo
/// enciende con `override`.
nonisolated enum RemoteWipeMirrorWitness {

    /// Lo que fija un test. `nil` = la lectura normal.
    nonisolated(unsafe) static var override: Bool?

    static func mountAttachesMirror() -> Bool {
        if let override { return override }
        #if DEBUG
        if SwiftDataConfiguration.isRunningTests || SwiftDataConfiguration.isUITesting { return false }
        #endif
        return SwiftDataConfiguration.personalStoreMountedDecision.attachesCloudKitMirror
    }
}
