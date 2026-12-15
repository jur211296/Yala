//
//  RemoteWipeGraceLogicTests.swift
//  YalaTests
//
//  **Un borrado hecho en ESTE teléfono no arranca la gracia del aviso «tus datos fueron eliminados de iCloud»**
//  (ticket `wipe-data-does-not-cancel-the-remote-wipe-grace`).
//
//  Dos celdas lo arrancaban porque reponen `hasCompletedOnboarding` y dejan abierto el guard que salvaba a los
//  demás borrados: «Vaciar datos» en solo-grupos y el restore remoto con el onboarding ya hecho en otro
//  dispositivo. **Todo se mide con el eje de sesión a `true`**: en solo-grupos el eje da `false` y calla el aviso
//  por su cuenta, así que con el eje apagado el arreglo y el tapón no se distinguen.
//
//  Dos mitades, en una sola `@Suite` a propósito (`-only-testing` filtra por TIPO: una segunda suite en este
//  fichero no correría cuando el gate acota por la primera):
//    · el COMPORTAMIENTO del tipo puro que `ContentView` usa tal cual;
//    · el CABLEADO en los tres sitios que no son invocables (`ContentView` y `UserDataResetView` son vistas, sus
//      funciones son `private`). Sin él, quitar una llamada deja la primera mitad en verde con el bug vivo.
//

import Foundation
import Testing

@testable import Yala

@Suite("La gracia del vaciado remoto · un borrado deliberado de este teléfono no la arranca")
struct RemoteWipeGraceLogicTests {

    // MARK: - Comportamiento

    /// **Cómo se fuerza el eje a `true`**: la decisión de la transición NO lo lee —el eje solo interviene al vencer
    /// la gracia, dentro de la tarea—, así que todo lo de abajo vale igual con el eje encendido. Lo que sí hay que
    /// fijar es que el eje de la celda con daño real —el restore remoto, que solo corre en una sesión privada— está
    /// encendido: si no lo estuviera, el aviso se callaría solo y el arreglo no se distinguiría del tapón.
    @Test("el eje de la sesión privada da `true`: el arreglo no se apoya en el tapón")
    func theAxisIsOnWhereTheDamageWas() {
        #expect(DestructiveScopeLogic.wipeSignalObeyedByThisSession(confirmedPrivateSession: true,
                                                                    storageMode: .icloud, personalMountAttachesMirror: false), """
            el eje de una sesión privada ya no obedece la señal. Estos tests suponen que sí: con el eje en `false` el \
            aviso se calla solo y no distinguen el arreglo del tapón.
            """)
    }

    @Test("«Vaciar datos» en solo-grupos: la caída se absorbe aunque el aterrizaje reponga el onboarding")
    func wipeDataInGroupsOnly_doesNotStartTheGrace() {
        var grace = RemoteWipeGraceLogic()
        grace.settleAfterDeliberateWipe(measuredPersonalData: false)
        let reaction = grace.personalDataChanged(from: true, to: false,
                                                 hasCompletedOnboarding: true,   // `applyWipeLanding(.groupsShell)`
                                                 isShowingFullModeActivation: false)
        #expect(reaction == .absorbDeliberateDrop, """
            a quien acaba de vaciar sus datos le salta, cinco segundos después, que se los borraron desde otro \
            dispositivo.
            """)
    }

    @Test("restore remoto, las dos ramas de `skipOnboarding`: la caída se absorbe en las dos",
          arguments: [true, false])
    func remoteRestore_doesNotStartTheGrace(onboardingRestored: Bool) {
        var grace = RemoteWipeGraceLogic()
        grace.settleAfterDeliberateWipe(measuredPersonalData: false)
        let reaction = grace.personalDataChanged(from: true, to: false,
                                                 hasCompletedOnboarding: onboardingRestored,
                                                 isShowingFullModeActivation: false)
        #expect(reaction == .absorbDeliberateDrop, """
            el aviso «tus datos fueron eliminados de iCloud» sale justo después del toast que dice lo contrario.
            """)
    }

    @Test("el vaciado remoto DE VERDAD —nadie borró aquí— sigue arrancando la gracia y pidiendo el aviso")
    func aRealRemoteWipe_stillStartsTheGrace() {
        var grace = RemoteWipeGraceLogic()
        let reaction = grace.personalDataChanged(from: true, to: false,
                                                 hasCompletedOnboarding: true,
                                                 isShowingFullModeActivation: false)
        #expect(reaction == .startGrace, "el vaciado remoto real se quedó sin aviso")
    }

    @Test("la absorción vale para UNA caída: la siguiente, tras volver los datos, vuelve a arrancar la gracia")
    func theAbsorptionIsSingleUse() {
        var grace = RemoteWipeGraceLogic()
        grace.settleAfterDeliberateWipe(measuredPersonalData: false)
        #expect(grace.personalDataChanged(from: true, to: false, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: false) == .absorbDeliberateDrop)
        #expect(grace.personalDataChanged(from: false, to: true, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: false) == .cancelGrace)
        #expect(grace.personalDataChanged(from: true, to: false, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: false) == .startGrace, """
            la absorción sobrevivió a su caída: un vaciado remoto posterior quedaría mudo.
            """)
    }

    @Test("sin caída que absorber —la señal ya era `false`—, la subida siguiente desarma la absorción")
    func aRiseDisarmsAnAbsorptionThatNeverFired() {
        var grace = RemoteWipeGraceLogic()
        grace.settleAfterDeliberateWipe(measuredPersonalData: false)
        #expect(grace.personalDataChanged(from: false, to: true, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: false) == .cancelGrace)
        #expect(!grace.absorbsNextDrop)
        #expect(grace.personalDataChanged(from: true, to: false, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: false) == .startGrace)
    }

    @Test("si la medida dice que los datos siguen —el borrado lanzó antes de tocar nada—, no se arma nada")
    func aWipeThatLeftTheDataArmsNothing() {
        var grace = RemoteWipeGraceLogic()
        grace.settleAfterDeliberateWipe(measuredPersonalData: true)
        #expect(!grace.absorbsNextDrop)
        #expect(grace.personalDataChanged(from: true, to: false, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: false) == .startGrace)
    }

    /// Los cuatro hermanos —el «empiezo de cero» del Welcome, el corpus del dispositivo, la puerta privada y
    /// «Restaurar → empezar desde cero»— se salvan por los dos guards de siempre. Sin absorción armada, siguen igual.
    @Test("los guards de siempre no regresan: sin onboarding, o con la activación en pantalla, no hay gracia")
    func theExistingGuardsStillHold() {
        var grace = RemoteWipeGraceLogic()
        #expect(grace.personalDataChanged(from: true, to: false, hasCompletedOnboarding: false,
                                          isShowingFullModeActivation: false) == .ignore)
        #expect(grace.personalDataChanged(from: true, to: false, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: true) == .ignore)
        #expect(grace.personalDataChanged(from: false, to: true, hasCompletedOnboarding: true,
                                          isShowingFullModeActivation: false) == .cancelGrace)
    }

    // MARK: - Qué aviso, y cuándo (ticket `tablero-apagar-icloud-drive-hace-que-yala-diga-t-i1o5`)

    private static let now = Date(timeIntervalSince1970: 1_760_000_000)

    private static func decide(token: Bool = true, notAuthenticated: Bool = false, firstImportDone: Bool = true,
                               importing: Bool = false, lastImport: TimeInterval? = nil,
                               sinceDrop: TimeInterval = 5) -> RemoteWipeGraceLogic.NoticeDecision {
        RemoteWipeGraceLogic.noticeDecision(
            iCloudAccountPresent: token, mirrorReportedNotAuthenticated: notAuthenticated,
            firstImportCompleted: firstImportDone, isImporting: importing,
            lastImportActivityAt: lastImport.map { now.addingTimeInterval(-$0) },
            droppedAt: now.addingTimeInterval(-sinceDrop), now: now)
    }

    /// El caso de la card: iCloud Drive apagado, sin cambiar de cuenta. El token de iCloud desaparece, iOS vacía la
    /// copia local y las filas caen. El aviso de borrado mentía y su «Empezar de cero» mezclaba después los datos.
    @Test("iCloud Drive apagado (sin token): el aviso es «iCloud no está disponible», no el de borrado")
    func driveOff_isTheUnavailableNotice() {
        #expect(Self.decide(token: false) == .present(.iCloudUnavailable), """
            con iCloud Drive apagado Yala vuelve a decir «tus datos fueron eliminados de iCloud» y a ofrecer empezar \
            de cero, con los datos intactos en iCloud.
            """)
    }

    @Test("CloudKit dice que no hay cuenta (`notAuthenticated`): el mismo aviso, aunque el token siga")
    func notAuthenticated_isTheUnavailableNotice() {
        #expect(Self.decide(notAuthenticated: true) == .present(.iCloudUnavailable))
    }

    /// Sin cuenta no hay importación que esperar: un `.syncing(.importing)` o una actividad de hace un segundo no
    /// pueden retener el aviso que explica por qué no están los datos.
    @Test("sin iCloud, la importación no retiene: el aviso de iCloud va primero")
    func noICloud_winsOverAnImport() {
        #expect(Self.decide(token: false, importing: true, lastImport: 1) == .present(.iCloudUnavailable))
        #expect(Self.decide(notAuthenticated: true, importing: true) == .present(.iCloudUnavailable))
    }

    /// La segunda cara medida: con Drive encendido otra vez, el espejo vacía y reimporta, y el aviso salió con la
    /// importación a medias (las 34 filas volvieron tres segundos después).
    @Test("importación en curso: se espera, no se avisa")
    func importing_waits() {
        #expect(Self.decide(importing: true) == .waitForImport, """
            el aviso de borrado sale con la importación de iCloud a medias, sobre unas filas que están volviendo.
            """)
    }

    /// El hueco medido en el arranque con Drive recién encendido: las filas cayeron ~3 s antes de que empezara la
    /// importación. Con el primer import de este proceso pendiente, no se sabe aún qué hay en iCloud.
    @Test("primer import de este arranque sin terminar: se espera, aunque no haya importación en curso")
    func firstImportPending_waits() {
        #expect(Self.decide(firstImportDone: false) == .waitForImport, """
            el aviso de borrado sale antes de que el espejo haya terminado su primera importación, en el hueco entre \
            que iOS vacía la copia local y la importación empieza.
            """)
        #expect(Self.decide(token: false, firstImportDone: false) == .present(.iCloudUnavailable),
                "sin iCloud no hay primer import que esperar: el aviso de iCloud no puede quedarse retenido")
    }

    /// **El techo, con sus dos vecinos** (review del 15-oct). `hasCompletedFirstImport` no se enciende con un import
    /// que falla —la zona borrada desde Ajustes › iCloud, que es un vaciado de verdad— ni con un iCloud sin nada que
    /// importar. Sin techo, ese vaciado se quedaba sin aviso para siempre. Una caída con fecha futura no retiene.
    @Test("el primer import pendiente retiene 60 s desde la caída, ni uno más")
    func firstImportPending_hasACeiling() {
        #expect(RemoteWipeGraceLogic.firstImportCeilingSeconds == 60)
        #expect(Self.decide(firstImportDone: false, sinceDrop: 59.999) == .waitForImport)
        #expect(Self.decide(firstImportDone: false, sinceDrop: 60) == .present(.dataRemoved), """
            un vaciado de verdad cuyo primer import no termina nunca (con error, o sin nada que importar) se queda \
            sin aviso para siempre: en el arranque siguiente no hay caída que lo vuelva a pedir.
            """)
        #expect(Self.decide(firstImportDone: false, sinceDrop: -30) == .present(.dataRemoved))
        // Lo que SÍ no tiene techo es una importación en curso: la acaba su propio evento.
        #expect(Self.decide(firstImportDone: false, importing: true, sinceDrop: 3600) == .waitForImport)
    }

    /// El plazo, con sus dos vecinos: 4,999 s retiene y 5 s ya no.
    @Test("actividad de importación reciente retiene; a los 5 s exactos, ya no")
    func recentImportActivity_holdsUntilTheQuietWindow() {
        #expect(RemoteWipeGraceLogic.importQuietSeconds == 5)
        #expect(Self.decide(lastImport: 0) == .waitForImport)
        #expect(Self.decide(lastImport: 4.999) == .waitForImport)
        #expect(Self.decide(lastImport: 5) == .present(.dataRemoved))
        #expect(Self.decide(lastImport: 3600) == .present(.dataRemoved))
    }

    @Test("una actividad con fecha futura (reloj atrasado) no retiene")
    func futureImportActivity_doesNotHold() {
        #expect(Self.decide(lastImport: -60) == .present(.dataRemoved))
    }

    /// El vaciado remoto de verdad sigue avisando, y con su botón: es lo que el arreglo no puede llevarse por delante.
    @Test("con iCloud disponible y la importación asentada, sigue el aviso de borrado")
    func iCloudAvailable_andSettled_isTheRemovedNotice() {
        #expect(Self.decide() == .present(.dataRemoved), "el vaciado remoto real se quedó sin aviso")
        #expect(Self.decide(lastImport: nil) == .present(.dataRemoved))
    }

    // MARK: - El arranque en frío (ticket `tablero-con-icloud-drive-apagado-antes-de-abrir-n5zw`)

    /// Medido en el iPhone de QA el 19-oct: con Yala CERRADA al apagar iCloud Drive, iOS vacía la copia local antes de
    /// que la app mida nada. `hasPersonalData` nace en `false` y la primera medida también da `false`, así que no hay
    /// caída, no hay gracia y no salía ningún aviso: la app vacía y muda. El arranque pide el aviso por su cuenta.
    private static func coldStart(personal: Bool = false, onboarding: Bool = true, obeys: Bool = true,
                                  token: Bool = false, notAuthenticated: Bool = false) -> Bool {
        RemoteWipeGraceLogic.coldStartRequestsICloudNotice(
            hasPersonalData: personal, hasCompletedOnboarding: onboarding, sessionObeysWipeSignal: obeys,
            iCloudAccountPresent: token, mirrorReportedNotAuthenticated: notAuthenticated)
    }

    @Test("arranque en frío con Drive apagado, store vacío, onboarding hecho y sesión privada: pide el aviso")
    func coldStart_driveOff_requestsTheNotice() {
        #expect(Self.coldStart(), """
            con Yala cerrada al apagar iCloud Drive la app vuelve a arrancar vacía y sin decir nada: el arranque no \
            pide el aviso de «iCloud no está disponible».
            """)
        #expect(Self.coldStart(token: true, notAuthenticated: true),
                "CloudKit sin cuenta (`notAuthenticated`) es la otra puerta de iCloud no disponible")
    }

    /// Los cuatro controles, uno por término: cada uno, solo, apaga la petición.
    @Test("controles: con datos, sin onboarding, sesión que no obedece o iCloud disponible, no se pide nada")
    func coldStart_controls() {
        #expect(!Self.coldStart(personal: true), "con datos en el store no hay nada que explicar")
        #expect(!Self.coldStart(onboarding: false), "sin onboarding la persona está en el Welcome: el aviso estorba")
        #expect(!Self.coldStart(obeys: false), """
            el aviso habla del iCloud del Apple ID del teléfono, y una sesión solo-grupos o de la nube no guarda ahí lo suyo
            """)
        #expect(!Self.coldStart(token: true), """
            con iCloud disponible el store vacío puede ser una importación en camino: el arranque no afirma nada
            """)
    }

    /// El eje que entra es el de producción: la celda de la nube no obedece aunque la sesión sea privada. En XCUITest
    /// no hay seam que ponga el modo nube, así que la celda se fija aquí con el predicado real.
    @Test("la sesión de la nube no obedece la señal: el arranque no pide el aviso")
    func coldStart_cloudSession_doesNotRequest() {
        let obeys = DestructiveScopeLogic.wipeSignalObeyedByThisSession(confirmedPrivateSession: true,
                                                                        storageMode: .cloud, personalMountAttachesMirror: false)
        #expect(!obeys, "el eje dejó de cerrar la celda de la nube")
        #expect(!Self.coldStart(obeys: obeys))
    }

    /// El drenaje de una petición del ARRANQUE solo enseña el aviso de iCloud. Si al drenar iCloud ya volvió, el store
    /// vacío es la importación que trae los datos de vuelta: nunca hubo caída que justifique «tus datos fueron eliminados»,
    /// así que ni ese aviso ni la espera que lo acabaría pidiendo.
    @Test("el drenaje de la petición en frío solo presenta «iCloud no está disponible»")
    func coldStartDrain_onlyPresentsTheUnavailableNotice() {
        #expect(RemoteWipeGraceLogic.coldStartDrainPresents(.present(.iCloudUnavailable)))
        #expect(!RemoteWipeGraceLogic.coldStartDrainPresents(.present(.dataRemoved)), """
            una petición del arranque en frío acaba en «Tus datos fueron eliminados de iCloud» con «Empezar de cero» \
            sobre unos datos que están volviendo con iCloud.
            """)
        #expect(!RemoteWipeGraceLogic.coldStartDrainPresents(.waitForImport))
    }

    /// **El arranque cede a la gracia cuando la caída es suya** (review del 19-oct): si ya había filas antes de re-medir,
    /// o la gracia está armada, o hay un aviso pendiente. Cada término, solo, cede; sin ninguno, pide.
    @Test("el arranque cede a la gracia si vio filas, si la gracia está armada o si ya hay aviso pendiente")
    func coldStart_defersToTheGrace() {
        #expect(!RemoteWipeGraceLogic.coldStartDefersToTheGrace(sawRowsBeforeRemeasuring: false, graceArmed: false,
                                                                 noticePending: false),
                "el caso de la card —store vacío desde la primera medida— ya no pide el aviso")
        #expect(RemoteWipeGraceLogic.coldStartDefersToTheGrace(sawRowsBeforeRemeasuring: true, graceArmed: false,
                                                                noticePending: false), """
            las filas cayeron durante el arranque y el arranque pide el aviso además de la gracia: sale dos veces
            """)
        #expect(RemoteWipeGraceLogic.coldStartDefersToTheGrace(sawRowsBeforeRemeasuring: false, graceArmed: true,
                                                                noticePending: false))
        #expect(RemoteWipeGraceLogic.coldStartDefersToTheGrace(sawRowsBeforeRemeasuring: false, graceArmed: false,
                                                                noticePending: true))
    }

    /// Las dos preguntas —la del arranque y la de la gracia— dicen «iCloud no disponible» con el MISMO predicado. Si
    /// divergieran, el arranque pediría un aviso que el drenaje no enseñaría, o al revés.
    @Test("el arranque y la gracia leen «iCloud no disponible» igual, en las cuatro combinaciones")
    func coldStart_andTheGrace_shareTheUnavailablePredicate() {
        for token in [false, true] {
            for notAuthenticated in [false, true] {
                let grace = Self.decide(token: token, notAuthenticated: notAuthenticated) == .present(.iCloudUnavailable)
                #expect(Self.coldStart(token: token, notAuthenticated: notAuthenticated) == grace,
                        "token \(token), notAuthenticated \(notAuthenticated): el arranque y la gracia no coinciden")
            }
        }
    }

    @Test("pedir el asentamiento avanza el contador que observa `ContentView`")
    @MainActor
    func requestingTheSettleIsObservable() {
        let session = SessionState()
        let before = session.deliberateWipeSettleRequests
        session.requestDeliberateWipeSettle()
        session.requestDeliberateWipeSettle()
        #expect(session.deliberateWipeSettleRequests == before &+ 2, """
            la petición de «Vaciar datos» ya no cambia nada que `ContentView` observe: el cableado de abajo sigue en \
            verde y el aviso vuelve.
            """)
    }

    // MARK: - Cableado

    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // …/YalaTests
        .deletingLastPathComponent()   // raíz

    /// Texto sin comentarios —también los de cola— y con los espacios colapsados a uno.
    private static func code(_ path: String) throws -> String {
        var raw = try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
        raw = raw.replacingOccurrences(of: #"/\*[\s\S]*?\*/"#, with: " ", options: .regularExpression)
        raw = raw.replacingOccurrences(of: #"(?m)//.*$"#, with: " ", options: .regularExpression)
        return raw.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// El cuerpo entre llaves balanceadas que abre la primera `{` tras `marker`, sin las llaves de fuera.
    private static func body(of marker: String, in source: String) throws -> String {
        let start = try #require(source.range(of: marker), "marcador no encontrado: \(marker)")
        let tail = source[start.upperBound...]
        let open = try #require(tail.firstIndex(of: "{"), "sin llave tras el marcador: \(marker)")
        var depth = 0
        var index = open
        while index < tail.endIndex {
            if tail[index] == "{" { depth += 1 }
            if tail[index] == "}" {
                depth -= 1
                if depth == 0 { break }
            }
            index = tail.index(after: index)
        }
        return String(tail[tail.index(after: open)..<index]).trimmingCharacters(in: .whitespaces)
    }

    /// El tramo entre la primera aparición de `from` y la primera de `to` que la sigue.
    private static func between(_ from: String, and to: String, in source: String) throws -> String {
        let start = try #require(source.range(of: from), "no aparece «\(from)»")
        let end = try #require(source[start.upperBound...].range(of: to), "«\(to)» no aparece detrás de «\(from)»")
        return String(source[start.upperBound..<end.lowerBound])
    }

    private static func count(_ needle: String, in source: String) -> Int {
        source.components(separatedBy: needle).count - 1
    }

    private static let abre = "("

    @Test("MUTACIÓN: `ContentView` decide la transición con el tipo puro, y absorber CANCELA")
    func contentViewReactsThroughTheLogic() throws {
        let vista = try Self.code("Yala/App/ContentView.swift")
        // El marcador acaba ANTES de la llave del closure: `body(of:)` abre en la primera `{` que lo sigue.
        let onChange = try Self.body(of: ".onChange(of: hasPersonalData)", in: vista)
        let cabecera = "oldValue, newValue in switch wipeGrace.personalDataChanged(from: oldValue, to: newValue, "
            + "hasCompletedOnboarding: hasCompletedOnboarding, "
            + "isShowingFullModeActivation: showFullModeActivation) {"
        #expect(onChange.hasPrefix(cabecera), """
            el `onChange` de `hasPersonalData` ya no decide por `RemoteWipeGraceLogic`, o delante hay algo que \
            corre antes de la decisión. Los tests de comportamiento de arriba quedarían en verde sin medir nada.
            Cuerpo leído: \(onChange.prefix(300))
            """)
        #expect(onChange.contains("case .absorbDeliberateDrop: cancelWipeGrace() case .startGrace:"), """
            la caída absorbida ya no cancela la gracia: una que ya corría —por un hueco de CloudKit de antes del \
            borrado— seguiría y pediría el aviso sobre datos que la persona acaba de borrar.
            """)
        // **Desde el 2026-10-15 la gracia vive en `startRemoteWipeGrace()`**, porque el drenaje la re-arma cuando
        // encuentra una importación en marcha. Por eso se fija la rama por IGUALDAD y se cuentan los llamadores.
        let arranque = try Self.between("case .startGrace:", and: "case .cancelGrace:", in: onChange)
        #expect(arranque.trimmingCharacters(in: .whitespaces) == "remoteWipeDropAt = .now startRemoteWipeGrace()", """
            la rama `.startGrace` ya no es solo arrancar la gracia. Leído: \(arranque)
            """)
        let gracia = try Self.body(of: "private func startRemoteWipeGrace()", in: vista)
        #expect(gracia.hasPrefix("wipeGraceTask?.cancel() wipeGraceTask = Task {")
                && gracia.contains("RouterEntryGate.shared.submit(.presentRemoteWipeNotice)"), """
            la gracia ya no cancela la anterior y pide el aviso desde su tarea. Leído: \(gracia.prefix(300))
            """)
        #expect(Self.count("startRemoteWipeGrace()", in: vista) == 3, """
            la gracia se arranca desde un número inesperado de sitios. Son tres apariciones: su definición, la rama \
            `.startGrace` de la caída y el re-armado del drenaje con una importación en marcha. Un tercer llamador \
            arrancaría la gracia sin una caída detrás.
            """)
    }

    /// **Lo que conecta las señales con la decisión, fijado por IGUALDAD** (review del 15-oct). La función pura se
    /// prueba arriba; sin esto, pasar `isImporting: false`, `firstImportCompleted: true` o cambiar el `while` por un
    /// `if` dejaba la reimportación sin red y los tests en verde.
    @Test("MUTACIÓN: la decisión lee las señales vivas de `iCloudSyncService`, y la espera re-mide y no sale antes")
    func theDecisionReadsTheLiveSignalsAndTheWaitRemeasures() throws {
        let vista = try Self.code("Yala/App/ContentView.swift")
        let decision = try Self.body(of: "private func currentRemoteWipeNoticeDecision()", in: vista)
        #expect(decision == "let sync = iCloudSyncService.shared "
                + "return RemoteWipeGraceLogic.noticeDecision( "
                + "iCloudAccountPresent: sync.hasICloudAccount, "
                + "mirrorReportedNotAuthenticated: sync.mirrorReportedNotAuthenticated, "
                + "firstImportCompleted: sync.hasCompletedFirstImport, "
                + "isImporting: sync.status.isImporting, "
                + "lastImportActivityAt: sync.lastImportActivityAt, "
                + "droppedAt: remoteWipeDropAt, now: .now)", """
            la decisión del aviso ya no lee las señales vivas tal cual. Leído: \(decision)
            """)
        let espera = try Self.body(of: "private func waitWhileAnImportCouldStillBringTheRowsBack()", in: vista)
        #expect(espera == "while true { remeasurePersonalData() "
                + "if hasPersonalData { throw CancellationError() } "
                + "guard currentRemoteWipeNoticeDecision() == .waitForImport else { return } "
                + "try await Task.sleep(for: .seconds(1)) }", """
            la espera de la importación cambió de forma. Tiene que re-medir las filas en cada vuelta —un import de \
            CloudKit no recalcula `hasPersonalData` solo— y salir SOLO cuando la decisión deja de ser esperar.
            Leído: \(espera)
            """)
        let remedir = try Self.body(of: "private func remeasurePersonalData()", in: vista)
        #expect(remedir == "let measured = checkHasPersonalData() "
                + "if measured != hasPersonalData { hasPersonalData = measured }", "Leído: \(remedir)")
        // La caída apunta su hora y el re-armado no: el techo se cuenta desde la caída.
        #expect(Self.count("remoteWipeDropAt = .now", in: vista) == 1,
                "la hora de la caída se apunta fuera de `.startGrace`: el re-armado del drenaje estrenaría el techo")
    }

    /// **El arranque pide el aviso DESPUÉS del bootstrap, re-midiendo, y retirar la petición retira su marca**
    /// (card `tablero-con-icloud-drive-apagado-antes-de-abrir-n5zw`). El cuerpo del productor y el
    /// drenaje los fijan por igualdad `RemoteWipeSignalWiringTests`; aquí, quién lo llama y quién apaga la marca.
    @Test("MUTACIÓN: el arranque en frío pide el aviso tras el bootstrap y re-midiendo, y cancelar retira la marca")
    func theColdStartRequestsAfterTheBootstrap() throws {
        let vista = try Self.code("Yala/App/ContentView.swift")
        // Medido en el XCUITest de la card: decidido en el splash, el eje (que escribe el backfill del bootstrap) aún
        // no estaba y el aviso no salía. Por eso espera al bootstrap, y re-mide porque la medida del splash ya no vale.
        let espera = try Self.body(of: "private func requestColdStartICloudNoticeAfterBootstrap()", in: vista)
        // Y una vez por PROCESO, cediendo a la gracia cuando la caída es suya (review del 19-oct): con un `@State` el
        // `ContentView` que asciende con otra ventana volvía a pedirlo, y pedir los dos sacaba el aviso dos veces.
        #expect(espera == "await waitForBootstrap() "
                + "await iCloudSyncService.shared.awaitCloudKitAccountStatus() "
                + "guard !ColdStartICloudNotice.checkedThisProcess else { return } "
                + "ColdStartICloudNotice.checkedThisProcess = true "
                + "let sawRowsBeforeRemeasuring = hasPersonalData remeasurePersonalData() "
                + "guard !RemoteWipeGraceLogic.coldStartDefersToTheGrace( "
                + "sawRowsBeforeRemeasuring: sawRowsBeforeRemeasuring, graceArmed: wipeGraceTask != nil, "
                + "noticePending: remoteWipeNoticePending) else { return } "
                + "requestColdStartICloudNoticeIfNeeded()", """
            el arranque en frío ya no espera al bootstrap, ya no decide una vez por proceso, ya no re-mide el store o ya \
            no cede a la gracia. Leído: \(espera)
            """)
        #expect(Self.count("await checkInitialSyncState() ForceUpdateGate.shared.recompute() "
                           + "await requestColdStartICloudNoticeAfterBootstrap() }", in: vista) == 1, """
            el arranque en frío dejó de ir el ÚLTIMO de la tarea del arranque: delante, su espera al bootstrap retrasaría \
            el chequeo inicial o el forzado de actualización.
            """)
        #expect(Self.count("requestColdStartICloudNoticeIfNeeded()", in: vista) == 2,
                "el productor del arranque tiene que tener un solo llamador (más su definición)")
        #expect(Self.count("requestColdStartICloudNoticeAfterBootstrap()", in: vista) == 2,
                "la espera del arranque en frío tiene que tener un solo llamador (más su definición)")

        let cancel = try Self.body(of: "private func cancelWipeGrace()", in: vista)
        #expect(cancel.hasSuffix("AppRouter.shared.drop { $0.id == RouterIntent.presentRemoteWipeNotice.id } "
                                 + "ColdStartICloudNotice.requestPending = false"), """
            retirar la petición del aviso ya no apaga la marca del arranque en frío: el siguiente intent de la gracia \
            se drenaría como si fuera del arranque y no enseñaría el aviso de borrado de un vaciado de verdad.
            Leído: \(cancel)
            """)
        #expect(Self.count("ColdStartICloudNotice.requestPending = ", in: vista) == 3, """
            la marca del arranque en frío la escriben tres sitios: el productor (`true`), el drenaje y la cancelación \
            (`false`). Un cuarto escritor puede dejarla puesta sobre una petición de la gracia.
            """)
    }

    /// **Por IGUALDAD, no por `contains`**: una sentencia antepuesta —un `hasPersonalData = …` delante de
    /// `settleAfterDeliberateWipe`— escribe la señal con la absorción todavía desarmada, y un `contains` lo deja pasar.
    @Test("MUTACIÓN: el asentamiento arma la absorción ANTES de escribir la señal")
    func theSettleArmsBeforeItWrites() throws {
        let vista = try Self.code("Yala/App/ContentView.swift")
        let cuerpo = try Self.body(of: "private func settleSignalsAfterDeliberateWipe()", in: vista)
        #expect(cuerpo == "cancelWipeGrace() hasExistingData = checkHasExistingData() "
                + "let measuredPersonalData = checkHasPersonalData() "
                + "wipeGrace.settleAfterDeliberateWipe(measuredPersonalData: measuredPersonalData) "
                + "hasPersonalData = measuredPersonalData", """
            el asentamiento cambió de forma. Tiene que medir, armar la absorción y SOLO ENTONCES escribir la señal: \
            al revés, el `onChange` de la caída puede encontrarla desarmada y arrancar la gracia.
            Cuerpo leído: \(cuerpo)
            """)
        #expect(vista.contains(".onChange(of: SessionState.shared.deliberateWipeSettleRequests) { _, _ in "
                               + "settleSignalsAfterDeliberateWipe() }"), """
            `ContentView` ya no atiende las peticiones de asentamiento: «Vaciar datos» las pide y nadie las oye.
            """)
        #expect(Self.count("settleSignalsAfterDeliberateWipe()", in: vista) == 6, """
            el asentamiento tiene un número inesperado de apariciones: la definición, el observador de «Vaciar \
            datos», el receptor de la señal remota y, desde el 2026-10-06, los tres borrados del Welcome que \
            conservan los grupos del aviso tardío (el de iCloud, el del teléfono y el del alert, por su closure).
            """)
    }

    @Test("MUTACIÓN: el restore remoto asienta tras borrar, antes de cualquier `await` y fuera de las dos ramas")
    func theRemoteRestoreSettlesInBothBranches() throws {
        let vista = try Self.code("Yala/App/ContentView.swift")
        let receptor = try Self.body(of: "private func performLocalWipeForRemoteSync(", in: vista)
        // **Por igualdad del tramo, no por ausencia de `await`** (review adversarial): con un `between` sobrevivían
        // el asentamiento movido SOLO al `catch` —la primera aparición caía ahí y el éxito se quedaba sin él— y el
        // envuelto en un `Task { }`, que lo difiere detrás del render sin escribir la palabra `await`.
        let tramo = "print(\"ContentView: Remote wipe failed: \\(error)\") #endif } "
            + "settleSignalsAfterDeliberateWipe() try? await Task.sleep(for: .milliseconds(200))"
        #expect(Self.count(tramo, in: receptor) == 1, """
            el asentamiento del restore remoto ya no va justo DETRÁS del `do/catch` del borrado y antes de su primer \
            `await`. Dentro del `do` se pierde el caso de fallo; dentro del `catch`, el de éxito; detrás del `sleep` o \
            en un `Task`, un render intermedio baja la señal sin la absorción; en una rama de `skipOnboarding`, la \
            otra vuelve a arrancar la gracia.
            Esperado: \(tramo)
            """)
        #expect(Self.count("settleSignalsAfterDeliberateWipe()", in: receptor) == 1)
        let borrado = "try DataWipeService.wipeLocallyForRemoteWipeSignal" + Self.abre
        _ = try Self.between(borrado, and: tramo, in: receptor)
        _ = try Self.between(tramo, and: "if skipOnboarding {", in: receptor)
    }

    @Test("MUTACIÓN: «Vaciar datos» pide el asentamiento en la vuelta del borrado, en éxito y en fallo")
    func wipeDataRequestsTheSettle() throws {
        let vista = try Self.code("Yala/App/Views/Settings/UserDataResetView.swift")
        let cuerpo = try Self.body(of: "private func handleWipeAllData() async", in: vista)
        let borrado = "try DataWipeService.wipePersonalDataKeepingGroups" + Self.abre
        let peticion = "sessionState.requestDeliberateWipeSettle()"
        let tramo = try Self.between(borrado, and: peticion, in: cuerpo)
        #expect(!tramo.contains("await"), """
            entre el borrado y la petición hay un `await`: un render intermedio puede bajar la señal con la absorción \
            desarmada, y en solo-grupos vuelve el aviso a los cinco segundos. Tramo: \(tramo)
            """)
        // Por igualdad, pegada al aterrizaje: un `Task { }` alrededor la difiere sin escribir `await`.
        #expect(Self.count("applyWipeLanding(landing) " + peticion + " if keepsPersonSettings {", in: cuerpo) == 1, """
            la petición ya no va pegada al aterrizaje, en la misma vuelta del borrado. Tramo: \(tramo)
            """)
        let fallo = try Self.body(of: "} catch", in: String(cuerpo[try #require(cuerpo.range(of: borrado)).upperBound...]))
        #expect(fallo.hasPrefix(peticion + " isProcessing = false"), """
            un borrado que falla a media lista baja la señal igual, y ya no lo anuncia como deliberado.
            Rama leída: \(fallo)
            """)
        #expect(Self.count(peticion, in: cuerpo) == 2)
    }
}
