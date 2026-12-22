//
//  DevSeedService.swift
//  Yala
//
//  Orchestrator for dev seed data with progress tracking.
//

#if DEBUG
import Foundation
import SwiftData

/// Perfil de datos a sembrar (controla volumen / contenido).
enum DevSeedProfile: String {
    case minimal
    case realista
    case pesado
    case grupos
    /// Como `.grupos` pero desde la perspectiva de un MIEMBRO no-owner recién unido
    /// (saltando el accept de CKShare, imposible en sim) y deudor neto. Combinable con
    /// `-uitest-group-invite` para el modo solo-grupos. Ver `DevSeedGroups.createAsInvitee`.
    case gruposInvitado = "grupos-invitado"
    /// Como `.grupos` (mismo dataset, yo owner) pero con las liquidaciones confirmadas que dejan al
    /// usuario en CERO en todos sus grupos y monedas: grupos VIVOS y SIN deuda. Es el único perfil que
    /// ejercita el batch D10 "También salir de mis grupos" de la hoja de Vaciar por su condición REAL
    /// (`hasGroups && !hasOutstandingDebt`), sin los seams `-uitest-groups-batch-*` que la cortocircuitan.
    /// Ver `DevSeedGroups.createSettled`.
    case gruposSaldado = "grupos-saldado"

    /// Grupo del canal backend con el member propio SIN `isCurrentUser`, que es como llega de
    /// verdad: `GroupsSyncClient.applyMember` nunca escribe ese flag y `refreshCurrentUserFlags`
    /// solo corre en el arranque. Los otros perfiles lo siembran a mano, así que ninguno podía
    /// ejercitar la resolución de identidad — la app te reconoce por `cloudKitUserRecordID`, que
    /// `-uitest-icloud-identity` siembra con el mismo literal.
    case gruposSinFlag = "grupos-sin-flag"

    /// Grupo del canal backend donde **YO** soy el miembro `pendingApproval` — el estado del invitado
    /// que se unió por enlace y aún espera al admin. Ningún otro perfil lo reproduce: `gruposSinFlag`
    /// deja pendiente a OTRA persona (Carla) y a mí me hace admin activo, así que sirve para las
    /// acciones de administración pero no para la puerta del grupo, que es justo la del revés.
    ///
    /// Igual que su hermano, la identidad viaja por `cloudKitUserRecordID` (`-uitest-icloud-identity`
    /// siembra el mismo literal) y el flag `isCurrentUser` se deja APAGADO: es como llega de verdad
    /// por el pull, y encenderlo devolvería la ceguera que `5ca4dd47` arregló.
    case gruposPendiente = "grupos-pendiente"
    /// El dataset de `.grupos` (yo dueño, con deuda a mi favor y en contra) con los co-miembros IDENTIFICADOS:
    /// `userID` y `memberKey` puestos, como los deja el pull del canal backend. Es el único perfil con un heredero
    /// posible, así que es el que pinta «Transferir y salir» en Ajustes del grupo. `.grupos` sigue sin ellos a
    /// propósito: es el callejón «dueño con deuda y sin heredero», y los dos casos hacen falta. Ver
    /// `DevSeedGroups.create(in:identifiedCoMembers:)`.
    case gruposConHeredero = "grupos-con-heredero"
    /// Grupo del canal backend donde a mí me RECHAZARON la solicitud: el estado que solo llega por el pull. Pinta el
    /// aviso de rechazo del detalle y su botón, que quita el grupo de este teléfono. Identidad por
    /// `cloudKitUserRecordID` y sin `isCurrentUser`, como `.gruposPendiente`: se lanza con `-uitest-icloud-identity`.
    /// Ver `DevSeedGroups.createAsRejectedMember`.
    case gruposRechazado = "grupos-rechazado"
    /// SOLO-GRUPOS PURO (escenario 5a legado): siembra únicamente grupos, SIN nada de vida
    /// personal (cuentas, transacciones, presupuestos, tags…). Representa fielmente al usuario
    /// de una sesión solo-grupos. Pensado para combinar con `-uitest-group-invite` en
    /// device-QA (p.ej. verificar la salida "Salir de Yala" y el export de grupos de D6, que en
    /// solo-grupos gatea por `hasExportableGroups`, no por transacciones). Usa el dataset owner
    /// rico de `DevSeedGroups.create` (2 grupos multi-moneda); para la perspectiva invitado/deudor
    /// combina `.gruposInvitado` con el flag.
    case soloGrupos = "solo-grupos"
    /// **El teléfono tal como lo deja el aviso tardío al conservar los grupos**: los grupos de `.soloGrupos` y NADA
    /// personal, tampoco las categorías propias que el seed necesita para construirse (se retiran al final, como las
    /// retira ese borrado). Con `-uitest-late-notice-kept-groups` monta el estado del ticket
    /// `groups-kept-by-the-late-notice-are-purged-by-the-welcome-fresh-start`; sin él, es el control del handover real:
    /// el Welcome solo ve grupos, así que su alert sale por ellos y no por las categorías.
    case soloGruposTrasAviso = "solo-grupos-tras-aviso"
    /// Fixture AISLADO para el AC (c) de `qa_groups-tx-fantasma-al-borrar-gasto-de-grupo`:
    /// una TX personal de cuenta REAL cuyo `splitExpenseID` no resuelve, en una zona
    /// asentada SIN canal backend (para que el editor la trate como puntero muerto).
    /// No arranca el generador aleatorio. Ver `DevSeedTransactions.createDeadPointerFixture`.
    case deadPointer = "dead-pointer"
    /// Usuario recién llegado: categorías y cuentas, y **ningún registro** (tampoco saldos iniciales, que son
    /// `TransactionItem`). Es el único estado en el que guardar un gasto arma «¿era de prueba?»
    /// (`SetupChecklistManager.markFirstCreation` lo ofrece solo si lo guardado es lo único de su tipo). Ver
    /// `FirstExpensePracticeAlertUITests`.
    case sinRegistros = "sin-registros"
    /// Lo que dejaba un onboarding cuya semilla de categorías no corrió (card omw5): cuentas, ninguna categoría y el
    /// centinela de la semilla puesto, como en un teléfono que ya sembró en una vida anterior. Ver
    /// `PanelCreateCategoriesUITests`.
    case sinCategorias = "sin-categorias"
    /// `.sinCategorias` con las categorías de sistema de Grupos, que crear o unirse a un grupo siembra VISIBLES (S12h,
    /// 2026-10-27): el caso de quien tiene grupos y se quedó sin categorías propias. El selector no ofrece las de sistema,
    /// así que el Panel tiene que seguir pidiendo categorías. Ver `PanelCreateCategoriesUITests`.
    case sinCategoriasConGrupos = "sin-categorias-con-grupos"
    /// Capturas de la ficha de la App Store en es-MX: tres grupos con nombres de México, montos en MXN y
    /// saldos abiertos, sin vida personal (la captura es de Grupos y una cuenta en PEN delataría el seed).
    /// Ver `DevSeedGroups.createFichaMX`.
    case fichaMX = "ficha-mx"
    /// La ficha es-MX completa: la vida personal de `.realista` (un año) pasada a MXN, más los tres grupos de
    /// `.fichaMX`. Una sola persona para todas las capturas, así que las cifras cuadran entre pantallas. Ver
    /// `relabelPersonalDataToMXN`.
    case fichaMXVida = "ficha-mx-vida"
    /// Capturas y vídeo de la ficha de la App Store en el idioma de la app: la vida personal de `.realista` en la divisa
    /// preferida (`-defaultCurrencyCode`) y los grupos de la ficha. Las cifras que citan los textos salen con el reloj
    /// en el 13-oct-2026 (lo pone el molde de `ficha-app-store/`). Ver `DevSeedFicha` y `DevSeedGroups.createFicha`.
    case ficha
    /// Eliminar una cuenta con movimientos: «Efectivo QA» (dos gastos en soles), «Banco QA» (soles) y «Dólares QA»
    /// (vacía). Sin nada más, para que el diálogo de eliminar enseñe cifras exactas. Ver `DevSeedAccountRemoval`.
    case cuentaConMovimientos = "cuenta-con-movimientos"
    /// El estado que dejaba eliminar una cuenta antes de la 2.1: el mismo corpus de `.cuentaConMovimientos` con
    /// «Efectivo QA» eliminada a pelo, así que sus dos gastos se quedan sin cuenta (`.nullify`). Ver
    /// `DevSeedAccountRemoval.createOrphaned`.
    case movimientosSinCuenta = "movimientos-sin-cuenta"
    /// Un gasto de grupo en la Bandeja cuyo grupo no está en este teléfono, como lo deja «Sumarlos a mis datos» al
    /// volver a iCloud. Ver `DevSeedGroupRowsWithoutGroup.createForeignGroupDraft`.
    case gastoDeGrupoSinSuGrupo = "gasto-de-grupo-sin-su-grupo"
    /// El estado del bug del 2026-11-09: dos gastos de grupo pagados con cuenta a los que una pasada ciega del puente dejó
    /// un borrador «Elige cuenta» y el «Préstamo a grupos» repetido. Ver `DevSeedGroupBridgeLeftovers`.
    case gruposRepetidos = "grupos-repetidos"
    /// El estado del bug del 2026-12-14 (card YAL-442): un gasto de grupo que pagó Pia con DOS borradores pendientes, el de
    /// este teléfono y el que bajó del otro dispositivo de la cuenta. Ver `DevSeedGastoCompartidoDoble`.
    case gastoCompartidoDoble = "gasto-compartido-doble"
    /// El estado del bug del 2026-12-19 (card YAL-619): un gasto de grupo ya repartido con «Partir» al que le bajó otra vez
    /// el «Falta: Categoría». Ver `DevSeedGastoCompartidoRepartido`.
    case gastoCompartidoRepartido = "gasto-compartido-repartido"
    /// `.movimientosSinCuenta` más la pata real de una cena de grupo pagada desde «Efectivo QA». Ver
    /// `DevSeedGroupRowsWithoutGroup.createGroupLegWithoutAccount`.
    case pataDeGrupoSinCuenta = "pata-de-grupo-sin-cuenta"
    /// Tarjeta con varias divisas (entrega 2): «Visa QA» en soles con su línea en dólares, más dos cuentas sueltas.
    /// Ver `DevSeedAccountLines`.
    case tarjetaDosLineas = "tarjeta-dos-lineas"
    /// Las cuentas de Grupos en una sola tarjeta (card extra del 2026-11-03): una cuenta propia y tres grupos que aportan a
    /// «Grupos PEN» y «Grupos USD». Ver `DevSeedGroupsAccountCard`.
    case cuentasDeGrupos = "cuentas-de-grupos"
    /// `.tarjetaDosLineas` con día de corte (card nmtk): un corte hace 10 días, lo facturado antes y lo gastado después,
    /// el aviso 3 días antes y tres meses de sueldo y gastos para que el flujo de caja proponga un plan. Ver
    /// `DevSeedAccountLines.createWithStatement`.
    case tarjetaCorte = "tarjeta-corte"
    /// `.tarjetaCorte` sin la línea en dólares (límite de la tarjeta, 22-nov-2026): la hoja solo enseña el uso de línea
    /// con UNA divisa. Ver `DevSeedAccountLines.createWithStatement(withDollarLine:)`.
    case tarjetaLimite = "tarjeta-limite"
    /// `.tarjetaCorte` con límite de 5.000 S/ (uso de línea con dos monedas, 22-nov-2026): lo que debes en dólares se
    /// convierte a soles. Ver `DevSeedAccountLines.createWithStatement(creditLimit:)`.
    case tarjetaLimiteDosMonedas = "tarjeta-limite-dos-monedas"
    /// `.tarjetaLimite` con un saldo inicial de S/ 4.000 de deuda en «Visa QA» (card YAL-399): pasar a cuotas una parte
    /// del saldo inicial. Ver `DevSeedAccountLines.createWithStatement(initialDebt:)`.
    case tarjetaSaldoInicial = "tarjeta-saldo-inicial"
    /// El formulario de registro tras un onboarding de una sola cuenta: categorías y «Cuenta Principal», sin registros
    /// (UX 2.2 · L2-1 y L2-6). Ver `DevSeedTransactionForm`.
    case unaCuenta = "una-cuenta"
    /// Cuentas 2.4: 15 activas y 4 archivadas, con una tarjeta con límite y una cuenta en dólares. Ver `DevSeedCuentas24`.
    case cuentas24 = "cuentas-24"
    /// El formulario de registro con favoritos: las dos cuentas de siempre, sin registros, y cuatro favoritos (un gasto, un
    /// ingreso, una transferencia con destino y una transferencia vieja sin destino). UX 2.2 · L2-13 y L2-14.
    case formulario
    /// Medir los tiempos de carga con datos realistas: la vida personal de `.realista` (730 días, varias monedas,
    /// presupuestos, pagos planificados, borradores en la Bandeja) más los grupos de `.grupos` y un plan de flujo de caja
    /// (`DevSeedCashFlow`). Es el corpus de `LoadTimesUITests`.
    case rendimiento

    /// Días de historial de transacciones a generar (escala el volumen).
    /// `minimal`/`grupos`/`gruposInvitado`/`gruposSaldado`/`soloGrupos`/`deadPointer`/`gruposSinFlag`
    /// (~1 semana) son rápidos para XCUITests.
    /// `realista`/`pesado` para escenarios ricos / performance (arranque más lento, riesgo watchdog).
    var daysBack: Int {
        switch self {
        case .minimal, .grupos, .gruposInvitado, .gruposSaldado, .soloGrupos, .deadPointer,
             .gruposSinFlag, .gruposPendiente, .gruposConHeredero, .gruposRechazado, .soloGruposTrasAviso, .sinRegistros, .sinCategorias,
             .sinCategoriasConGrupos, .fichaMX,
             .cuentaConMovimientos, .movimientosSinCuenta, .gastoDeGrupoSinSuGrupo, .gruposRepetidos, .gastoCompartidoDoble, .gastoCompartidoRepartido, .pataDeGrupoSinCuenta,
             .tarjetaDosLineas, .cuentasDeGrupos, .tarjetaCorte, .tarjetaLimite, .tarjetaLimiteDosMonedas, .tarjetaSaldoInicial,
             .unaCuenta, .formulario, .cuentas24: return 7
        case .fichaMXVida: return 365
        case .realista, .ficha, .rendimiento: return 730
        case .pesado: return 3650
        }
    }

    /// Si además siembra un grupo de gastos compartidos (DevSeedGroups).
    var seedsGroups: Bool {
        self == .grupos || self == .gruposInvitado || self == .gruposSaldado || self == .soloGrupos
            || self == .gruposSinFlag || self == .gruposPendiente || self == .soloGruposTrasAviso
            || self == .gruposConHeredero || self == .gruposRechazado
            || self == .fichaMX || self == .fichaMXVida || self == .ficha || self == .rendimiento
    }

    /// Si siembra vida personal (cuentas, transacciones, presupuestos, tags, pagos, drafts).
    /// `.soloGrupos` no — sólo grupos. `.deadPointer` tampoco: va por su fixture aislado.
    var seedsPersonalData: Bool {
        self != .soloGrupos && self != .deadPointer && self != .soloGruposTrasAviso && self != .fichaMX
    }
}

/// Qué hace `-uitest-seed <perfil>` según lo que ya hay en el almacén (ticket `uitest-seed-reseeds-the-corpus-without-reset`).
///
/// Hasta el 2026-11-05 sembraba siempre: relanzar con el mismo perfil y sin `-uitest-reset` duplicaba el corpus entero
/// (2.326 → 4.651 registros con `realista`) y los totales al doble parecían un error de cálculo.
enum UITestSeedRelaunch: Equatable {
    /// Almacén sin corpus o arranque con `-uitest-reset`: se siembra como siempre.
    case seed
    /// El mismo perfil ya está sembrado y sus datos siguen ahí: no se vuelve a sembrar.
    case skipAlreadySeeded
    /// Hay datos de otro perfil (o de antes de existir la marca): se siembra encima, como antes, y se avisa de que un
    /// almacén limpio exige `-uitest-reset`. No se salta porque cambiar de perfil sin reset no haría nada en silencio.
    case seedOverExisting(previous: String?)

    /// La marca del último perfil sembrado. Se escribe tras cada siembra de `-uitest-seed`.
    static let lastSeededProfileKey = "uitest.lastSeededProfile"

    /// La decisión, pura. **Mira el almacén, no solo la marca**: un almacén vaciado a mano con la marca puesta vuelve a
    /// sembrar en vez de dejar al QA sin corpus.
    static func decide(requested: String, lastSeeded: String?, storeHasCorpus: Bool, reset: Bool) -> UITestSeedRelaunch {
        guard !reset, storeHasCorpus else { return .seed }
        return lastSeeded == requested ? .skipAlreadySeeded : .seedOverExisting(previous: lastSeeded)
    }

    /// Si el almacén tiene algo que un perfil siembra además de las categorías (que el arranque y la semilla crean
    /// solas): cuentas, registros, borradores o grupos. Un fallo de lectura se trata como «sin corpus» y lo dice: el
    /// peor caso es la duplicación de antes, en un almacén de pruebas.
    @MainActor
    static func storeHasCorpus(in context: ModelContext) -> Bool {
        do {
            return try context.fetchCount(FetchDescriptor<Account>()) > 0
                || context.fetchCount(FetchDescriptor<TransactionItem>()) > 0
                || context.fetchCount(FetchDescriptor<InboxDraft>()) > 0
                || context.fetchCount(FetchDescriptor<SplitGroup>()) > 0
        } catch {
            print("UITestSeedRelaunch: Error: no se pudo contar el almacén, se siembra: \(error)")
            return false
        }
    }
}

@MainActor @Observable
final class DevSeedService {

    private(set) var isSeeding = false
    private(set) var progress: Double = 0
    private(set) var stepLabel: String = ""

    private(set) var hasSeeded = UserDefaults.standard.bool(forKey: "devSeedDataExecuted")

    // MARK: - Seed

    func seed(in context: ModelContext, profile: DevSeedProfile = .realista) async {
        guard !isSeeding else { return }
        isSeeding = true
        progress = 0

        // Fixture aislado: no arranca el generador aleatorio (contaminaría la lista que Mini
        // tiene que abrir). Gana el perfil; `-uitest-seed-desync` sigue siendo excluyente
        // más arriba, en `applyUITestSeed`.
        if profile == .deadPointer {
            seedDeadPointerFixtures(in: context)
            return
        }
        if profile == .gruposRepetidos {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            DevSeedGroupBridgeLeftovers.create(in: context)
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .gastoCompartidoDoble {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            DevSeedGastoCompartidoDoble.create(in: context)
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .gastoCompartidoRepartido {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            DevSeedGastoCompartidoRepartido.create(in: context)
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .gastoDeGrupoSinSuGrupo {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            DevSeedGroupRowsWithoutGroup.createForeignGroupDraft(in: context)
            do { try context.save() } catch {
                print("DevSeedService: gasto-de-grupo-sin-su-grupo save error: \(error)")
            }
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .cuentaConMovimientos || profile == .movimientosSinCuenta || profile == .pataDeGrupoSinCuenta
            || profile == .tarjetaDosLineas || profile == .tarjetaCorte || profile == .tarjetaLimite
            || profile == .tarjetaLimiteDosMonedas || profile == .tarjetaSaldoInicial
            || profile == .cuentasDeGrupos {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            // Tipos de cambio de la semana: mover a «Dólares QA» convierte con la tasa de cada día, y en el
            // simulador el proveedor de tasas no contesta.
            var rng = SeededRandom(seed: 42)
            let end = Date.now
            let start = Calendar.current.date(byAdding: .day, value: -7, to: end) ?? end
            DevSeedExchangeRates.create(startDate: start, endDate: end, rng: &rng, in: context)
            if profile == .cuentasDeGrupos {
                DevSeedGroupsAccountCard.create(subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            } else if profile == .tarjetaDosLineas {
                DevSeedAccountLines.create(subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            } else if profile == .tarjetaCorte {
                DevSeedAccountLines.createWithStatement(subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            } else if profile == .tarjetaLimiteDosMonedas {
                DevSeedAccountLines.createWithStatement(subcategoryLookup: buildSubcategoryLookup(in: context),
                                                        creditLimit: 5_000, in: context)
            } else if profile == .tarjetaLimite {
                DevSeedAccountLines.createWithStatement(subcategoryLookup: buildSubcategoryLookup(in: context),
                                                        withDollarLine: false, in: context)
            } else if profile == .tarjetaSaldoInicial {
                DevSeedAccountLines.createWithStatement(subcategoryLookup: buildSubcategoryLookup(in: context),
                                                        withDollarLine: false, initialDebt: 4_000, in: context)
            } else if profile == .movimientosSinCuenta {
                DevSeedAccountRemoval.createOrphaned(subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            } else if profile == .pataDeGrupoSinCuenta {
                DevSeedGroupRowsWithoutGroup.createGroupLegWithoutAccount(
                    subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            } else {
                DevSeedAccountRemoval.create(subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            }
            do { try context.save() } catch {
                print("DevSeedService: cuenta-con-movimientos save error: \(error)")
            }
            // Escribió tipos de cambio: el conversor lo tiene que saber (ver el final de `seed`).
            NotificationCenter.default.post(name: .yalaExchangeRatesUpdated, object: nil)
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .cuentas24 {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            DevSeedCuentas24.create(subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            do { try context.save() } catch {
                print("DevSeedService: \(profile.rawValue) save error: \(error)")
            }
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .unaCuenta || profile == .formulario {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            if profile == .unaCuenta {
                DevSeedTransactionForm.createOneAccount(in: context)
            } else {
                DevSeedTransactionForm.createWithFavorites(subcategoryLookup: buildSubcategoryLookup(in: context), in: context)
            }
            do { try context.save() } catch {
                print("DevSeedService: \(profile.rawValue) save error: \(error)")
            }
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .sinCategorias || profile == .sinCategoriasConGrupos {
            defer { isSeeding = false }
            _ = DevSeedAccounts.create(in: context)
            if profile == .sinCategoriasConGrupos {
                seedSystemGroupCategoriesIfNeeded(in: context)
            }
            do { try context.save() } catch {
                print("DevSeedService: sin-categorias save error: \(error)")
            }
            UserDefaults.standard.set(true, forKey: CategorySeedSentinel.currentKey)
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }
        if profile == .sinRegistros {
            defer { isSeeding = false }
            seedCategoriesIfNeeded(in: context)
            _ = DevSeedAccounts.create(in: context)
            do { try context.save() } catch {
                print("DevSeedService: sin-registros save error: \(error)")
            }
            UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
            hasSeeded = true
            SessionState.shared.incrementDataVersion()
            return
        }

        let calendar = Calendar.current
        let endDate = Date.now
        guard let startDate = calendar.date(byAdding: .day, value: -profile.daysBack, to: endDate) else {
            isSeeding = false
            return
        }

        var rng = SeededRandom(seed: 42)

        // Step 1: Ensure categories exist, then build subcategory lookup
        updateStep(L10n.DevSeed.stepCategories, progress: 0.02)
        seedCategoriesIfNeeded(in: context)
        seedSystemGroupCategoriesIfNeeded(in: context)
        let subcategoryLookup = buildSubcategoryLookup(in: context)

        guard !subcategoryLookup.isEmpty else {
            print("DevSeedService: No subcategories found — cannot seed")
            isSeeding = false
            return
        }

        // Steps 2-9.5: vida personal (cuentas, tags, rates, presupuestos, pagos, transacciones,
        // saldos iniciales, drafts). Se OMITEN en `.soloGrupos` (escenario 5a puro: sólo grupos).
        if profile.seedsPersonalData {
            // Step 2: Create accounts
            updateStep(L10n.DevSeed.stepAccounts, progress: 0.05)
            let accounts = DevSeedAccounts.create(in: context)

            // Step 3: Create tags
            updateStep(L10n.DevSeed.stepTags, progress: 0.08)
            let tags = DevSeedTags.create(in: context)

            // Step 4: Create exchange rates
            updateStep(L10n.DevSeed.stepExchangeRates, progress: 0.10)
            DevSeedExchangeRates.create(
                startDate: startDate, endDate: endDate, rng: &rng, in: context
            )

            // Step 5: Create budgets
            updateStep(L10n.DevSeed.stepBudgets, progress: 0.15)
            DevSeedBudgets.create(
                account: accounts.cuentaPrincipal,
                subcategoryLookup: subcategoryLookup,
                in: context
            )

            // Step 6: Create scheduled payments
            updateStep(L10n.DevSeed.stepScheduledPayments, progress: 0.18)
            let spResult = DevSeedScheduledPayments.create(
                account: accounts.cuentaPrincipal,
                subcategoryLookup: subcategoryLookup,
                today: UITestHooks.scheduledSeedToday ?? .now,
                includeEndOfMonthPayment: profile == .minimal,
                in: context
            )

            // Step 7: Flush before massive insert
            updateStep(L10n.DevSeed.stepSavingBase, progress: 0.20)
            do { try context.save() } catch {
                print("DevSeedService: Pre-transaction save error: \(error)")
            }

            // Step 8: Create transactions
            updateStep(L10n.DevSeed.stepTransactions, progress: 0.22)
            await DevSeedTransactions.create(
                startDate: startDate,
                endDate: endDate,
                accounts: accounts,
                tags: tags,
                scheduledPayments: spResult.payments,
                subcategoryLookup: subcategoryLookup,
                rng: &rng,
                progressUpdate: { [weak self] txProgress in
                    // Map transaction progress (0-1) to overall progress (0.22-0.95)
                    let overall = 0.22 + txProgress * 0.73
                    self?.progress = overall
                },
                in: context
            )

            // Step 8.5: del 1 al 4 del mes, un gasto de vivienda (card 04ek). Solo `realista`: la ficha y el perfil de
            // medida conservan sus cifras.
            if profile == .realista {
                DevSeedTransactions.createEarlyMonthHousing(
                    now: endDate,
                    account: accounts.cuentaPrincipal,
                    subcategoryLookup: subcategoryLookup,
                    in: context
                )
            }

            // Step 9: Create initial balances
            updateStep(L10n.DevSeed.stepInitialBalances, progress: 0.96)
            DevSeedTransactions.createInitialBalances(
                startDate: startDate,
                accounts: accounts,
                subcategoryLookup: subcategoryLookup,
                in: context
            )

            // Step 9.5: Inbox drafts (2 pending completos) — Inbox nunca vacío en dev/uitest.
            DevSeedDrafts.create(
                account: accounts.cuentaPrincipal,
                subcategoryLookup: subcategoryLookup,
                in: context
            )
        }

        // Step 9.9: la ficha es-MX quiere pesos. Va ANTES de los grupos: sus gastos ya nacen en MXN y no
        // se deben escalar otra vez.
        if profile == .fichaMXVida {
            relabelPersonalDataToMXN(in: context)
        }
        // La ficha de la App Store en la divisa preferida (dólares en inglés, reales en portugués de Brasil). También
        // antes de los grupos, que ya nacen en esa divisa.
        if profile == .ficha {
            DevSeedFicha.adaptPersonalData(in: context, mainCurrency: CurrencyDefaults.currentPreferred)
        }

        // Step 10: Grupos (perfiles .grupos / .gruposInvitado / .gruposSaldado / .soloGrupos) — grupo local
        // para QA del tab Grupos
        if profile.seedsGroups {
            updateStep("Grupos de prueba", progress: 0.97)
            switch profile {
            case .gruposInvitado: DevSeedGroups.createAsInvitee(in: context)
            case .gruposSinFlag:  DevSeedGroups.createAsBackendJoiner(in: context)
            case .gruposPendiente: DevSeedGroups.createAsPendingMember(in: context)
            case .gruposConHeredero: DevSeedGroups.create(in: context, identifiedCoMembers: true)
            case .gruposRechazado: DevSeedGroups.createAsRejectedMember(in: context)
            case .gruposSaldado:  DevSeedGroups.createSettled(in: context)
            case .fichaMX, .fichaMXVida: DevSeedGroups.createFichaMX(in: context)
            case .ficha:          DevSeedGroups.createFicha(in: context, mainCurrency: CurrencyDefaults.currentPreferred)
            default:              DevSeedGroups.create(in: context)
            }
        }

        // Step 10-bis: lo que el aviso tardío se lleva. Sin las categorías propias el Welcome solo ve grupos, que es lo
        // que tiene que distinguir con la marca y sin ella.
        if profile == .soloGruposTrasAviso {
            do {
                for category in try context.fetch(FetchDescriptor<Category>(predicate: #Predicate { !$0.isSystem })) {
                    context.delete(category)
                }
            } catch {
                print("DevSeedService: Error removing user categories for solo-grupos-tras-aviso: \(error)")
            }
        }

        // Step 10-quater: «Cuenta Principal» no cierra hoy en negativo en los perfiles que salen en capturas. El generador
        // gasta más de lo que entra en esa cuenta y cerraba en −36 mil (`realista`) y −54 mil (`ficha`) el 4-dic-2026: la
        // nota de salud decía «Cuenta Principal en negativo» en las capturas de la web. Lo fija `SemillaDeCapturasTests`.
        if profile == .realista || profile == .ficha {
            Self.liftMainAccountBalance(now: endDate, in: context)
        }

        // Step 10-ter: el plan de flujo de caja del perfil de medida (sin plan, Flujo de caja no proyecta nada).
        if profile == .rendimiento {
            do { try context.save() } catch {
                print("DevSeedService: rendimiento pre-cashflow save error: \(error)")
            }
            DevSeedCashFlow.create(in: context, currencyCode: CurrencyDefaults.currentPreferred)
        }

        // Los préstamos de Diego en el flujo de caja, con el plan creado (YAL-126).
        if UITestHooks.seedPersonLoansFlujo {
            DevSeedPrestamosFlujo.create(in: context)
        }

        // Final save
        updateStep(L10n.DevSeed.stepSaving, progress: 0.98)
        do { try context.save() } catch {
            print("DevSeedService: Final save error: \(error)")
        }

        // Mark as executed
        UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
        hasSeeded = true

        // La semilla escribe tipos de cambio (y la ficha los reescribe en su divisa): como todo escritor de tasas, avisa
        // al conversor (`currency-fx.md`). Sin el aviso, el «saldo de hoy» seguía con lo que el conversor resolvió antes
        // de sembrar —la tabla estática—, y la curva de la ficha caía de golpe el último día (ticket
        // `ficha-mx-vida-rates-jump-on-the-last-day`, medido: 14.835 USD × 17,2 de la tabla en vez de × 18,30 sembrado).
        if profile.seedsPersonalData {
            NotificationCenter.default.post(name: .yalaExchangeRatesUpdated, object: nil)
        }

        // Notify UI to refresh all data-dependent views
        SessionState.shared.incrementDataVersion()

        updateStep(L10n.DevSeed.stepDone, progress: 1.0)
        try? await Task.sleep(for: .milliseconds(500))
        isSeeding = false
    }

    // MARK: - Ficha es-MX (vida personal en MXN)

    /// Pesos por sol para `.fichaMXVida`: con el dólar a 3.70 soles y a 18.50 pesos, 5 pesos por sol.
    static let mxnPerPEN = 5.0

    /// Pasa a MXN lo que el generador personal escribe en PEN: cuentas, registros, presupuestos, pagos
    /// planificados, borradores y la fila de tipos de cambio. Multiplica por `mxnPerPEN` en vez de reescribir el
    /// generador, así que las proporciones de `.realista` se conservan y solo cambia la divisa.
    private func relabelPersonalDataToMXN(in context: ModelContext) {
        let factor = Self.mxnPerPEN
        do {
            try context.save()
            for account in try context.fetch(FetchDescriptor<Account>()) where account.currencyCode == "PEN" {
                account.currencyCode = "MXN"
            }
            for tx in try context.fetch(FetchDescriptor<TransactionItem>()) {
                if tx.currencyCode == "PEN" {
                    tx.amount *= factor
                    tx.currencyCode = "MXN"
                } else if tx.preferredCurrencyCode == "PEN" {
                    // Registro en USD: su tipo era soles por dólar y pasa a pesos por dólar.
                    tx.exchangeRate *= factor
                }
                if tx.preferredCurrencyCode == "PEN" {
                    tx.amountInPreferredCurrency *= factor
                    tx.preferredCurrencyCode = "MXN"
                }
            }
            for budget in try context.fetch(FetchDescriptor<Budget>()) where budget.currencyCode == "PEN" {
                budget.limitAmount *= factor
                budget.currencyCode = "MXN"
            }
            for payment in try context.fetch(FetchDescriptor<ScheduledPayment>()) where payment.currencyCode == "PEN" {
                payment.amount *= factor
                payment.currencyCode = "MXN"
            }
            for draft in try context.fetch(FetchDescriptor<InboxDraft>()) {
                if let amount = draft.amount { draft.amount = amount * factor }
                if draft.cachedCurrencyCode == "PEN" { draft.cachedCurrencyCode = "MXN" }
            }
            for entry in try context.fetch(FetchDescriptor<ExchangeRate>()) {
                var rates = entry.decodedRates()
                guard let pen = rates["PEN"] else { continue }
                rates["MXN"] = (pen * factor * 100).rounded() / 100
                entry.rates = try DevSeedExchangeRates.encodeScale8StringFaceBlob(rates)
            }
            try context.save()
        } catch {
            print("DevSeedService: ficha-mx-vida relabel error: \(error)")
        }
    }

    // MARK: - Desync Fixtures (XCUI clasificación income/expense)

    /// Seed AISLADO para `IncomeExpenseClassificationUITests` (`-uitest-seed-desync`):
    /// NO arranca el seed aleatorio de `seed(...)` (contaminaría los totales), solo crea
    /// categorías + una cuenta + las 4 TX "desincronizadas" de `createDesyncFixtures`.
    /// `currencyCode` = moneda de display (para que income/expense usen el valor crudo).
    func seedDesyncFixtures(in context: ModelContext, currencyCode: String) async {
        guard !isSeeding else { return }
        isSeeding = true
        defer { isSeeding = false }

        seedCategoriesIfNeeded(in: context)
        let subcategoryLookup = buildSubcategoryLookup(in: context)
        guard !subcategoryLookup.isEmpty else {
            print("DevSeedService: No subcategories — cannot seed desync fixtures")
            return
        }

        let accounts = DevSeedAccounts.create(in: context)
        DevSeedTransactions.createDesyncFixtures(
            account: accounts.cuentaPrincipal,
            subcategoryLookup: subcategoryLookup,
            currencyCode: currencyCode,
            in: context
        )

        do { try context.save() } catch {
            print("DevSeedService: Desync fixtures save error: \(error)")
        }
        UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
        hasSeeded = true
        SessionState.shared.incrementDataVersion()
    }

    // MARK: - Cuenta en divisa ausente de la fila (familia FX)

    /// Siembra la cuenta de `-uitest-seed-foreign-account <ISO>`.
    ///
    /// **Aditivo, no excluyente**, al revés que los otros dos fixtures de este servicio: los suyos
    /// se aíslan porque el seed aleatorio contaminaría sus totales, y aquí es al contrario — el
    /// corpus del perfil ES el denominador contra el que la parte aproximada tiene que pesar el 5 %
    /// de `ApproximateMarkThreshold`. A solas también funciona (siembra las categorías que falten),
    /// pero entonces no hay fila de tasas y la conversión degrada por otro escalón.
    ///
    /// No toca `devSeedDataExecuted` ni `hasSeeded`: no es un seed completo, y marcarlo haría creer
    /// al arranque siguiente que ya hay corpus.
    func seedForeignCurrencyAccount(currencyCode: String, in context: ModelContext) {
        seedCategoriesIfNeeded(in: context)
        let subcategoryLookup = buildSubcategoryLookup(in: context)
        DevSeedForeignCurrencyAccount.create(
            currencyCode: currencyCode,
            subcategoryLookup: subcategoryLookup,
            in: context
        )
        SessionState.shared.incrementDataVersion()
    }

    // MARK: - Fila envenenada por el chat viejo (barrido fxOneToOneRepairSweep)

    /// Siembra la fila de `-uitest-seed-chat-sealed-rate <ISO>`.
    ///
    /// Aditivo y con las mismas reglas que `seedForeignCurrencyAccount`: no toca
    /// `devSeedDataExecuted` ni `hasSeeded`. El propio fixture es idempotente, porque el veredicto
    /// del ticket necesita un segundo arranque y ése vuelve a pasar por aquí.
    func seedChatSealedRateRow(currencyCode: String, in context: ModelContext) {
        seedCategoriesIfNeeded(in: context)
        let subcategoryLookup = buildSubcategoryLookup(in: context)
        DevSeedChatSealedRate.create(
            currencyCode: currencyCode,
            subcategoryLookup: subcategoryLookup,
            in: context
        )
        SessionState.shared.incrementDataVersion()
    }

    // MARK: - Patas de bridge con coberturas de tasa distintas (familia FX)

    /// Siembra el gasto de grupo de `-uitest-seed-group-bridge-fx <ISO>`.
    func seedGroupBridgeFXLegs(currencyCode: String, in context: ModelContext) {
        seedCategoriesIfNeeded(in: context)
        let subcategoryLookup = buildSubcategoryLookup(in: context)
        DevSeedGroupBridgeFXLegs.create(
            currencyCode: currencyCode,
            subcategoryLookup: subcategoryLookup,
            in: context
        )
        SessionState.shared.incrementDataVersion()
    }

    // MARK: - Dead-pointer fixture (AC-c fantasma)

    /// Seed AISLADO para `-uitest-seed dead-pointer`: categorías + una cuenta + UNA TX
    /// personal cuyo puntero de grupo no resuelve. Mini abre esa fila y afirma
    /// `new_transaction_delete_action` / `new_transaction_duplicate_action` habilitados.
    private func seedDeadPointerFixtures(in context: ModelContext) {
        defer { isSeeding = false }

        seedCategoriesIfNeeded(in: context)
        let accounts = DevSeedAccounts.create(in: context)
        DevSeedTransactions.createDeadPointerFixture(
            account: accounts.cuentaPrincipal,
            currencyCode: accounts.cuentaPrincipal.currencyCode,
            in: context
        )

        do { try context.save() } catch {
            print("DevSeedService: Dead pointer fixture save error: \(error)")
        }
        UserDefaults.standard.set(true, forKey: "devSeedDataExecuted")
        hasSeeded = true
        SessionState.shared.incrementDataVersion()
        updateStep(L10n.DevSeed.stepDone, progress: 1.0)
    }

    // MARK: - Reset

    func reset(in context: ModelContext) async {
        guard !isSeeding else { return }
        isSeeding = true
        updateStep(L10n.DevSeed.stepDeleting, progress: 0.05)

        // Delete in dependency order (transactions first, then entities)
        deleteAll(TransactionItem.self, in: context)
        deleteAll(Budget.self, in: context)
        deleteAll(ScheduledPayment.self, in: context)
        deleteAll(ExchangeRate.self, in: context)
        deleteAll(Tag.self, in: context)
        deleteAll(Account.self, in: context)
        deleteAll(FavoritePayment.self, in: context)
        deleteAll(InboxDraft.self, in: context)
        deleteAll(CashFlowOverride.self, in: context)
        deleteAll(CashFlowLine.self, in: context)
        deleteAll(CashFlowPlan.self, in: context)
        deleteAll(SavingsGoal.self, in: context)
        deleteAll(Subcategory.self, in: context)
        deleteAll(Category.self, in: context)

        do { try context.save() } catch {
            print("DevSeedService: Reset save error: \(error)")
        }
        SessionState.shared.incrementDataVersion()

        // Clear flags
        UserDefaults.standard.removeObject(forKey: "devSeedDataExecuted")
        // El centinela del store de ESTE proceso (`CategorySeedSentinel` lo namespacea: bajo
        // `-uitest` el store es otro y la key también). Borrar el literal de producción aquí
        // dejaría el centinela uitest puesto y el re-seed de abajo no crearía categorías.
        UserDefaults.standard.removeObject(forKey: CategorySeedSentinel.currentKey)
        hasSeeded = false

        updateStep(L10n.DevSeed.stepReloading, progress: 0.10)
        isSeeding = false

        // Re-seed
        await seed(in: context)
    }

    // MARK: - Helpers

    private func updateStep(_ label: String, progress: Double) {
        self.stepLabel = label
        self.progress = progress
    }

    /// Subcategorías por nombre, para que la semilla las pida por su texto. Hay nombres repetidos («Otros» de Compras y de
    /// Hogar, «Transferencia entre cuentas» de Ingresos y de Otros), y la lectura del almacén no promete orden: el último
    /// leído ganaba, y las compras «Otros» caían unas veces en Hogar y otras en Compras. Con eso «Crear mi plan»
    /// proponía distinto con la misma semilla (lote L29). Gana siempre la de la categoría que va antes, y dentro de ella
    /// la subcategoría que va antes.
    static func subcategoryLookup(from subcategories: [Subcategory]) -> [String: Subcategory] {
        let ordered = subcategories.sorted { a, b in
            let ca = a.category?.sortOrder ?? Int.max
            let cb = b.category?.sortOrder ?? Int.max
            if ca != cb { return ca < cb }
            if a.sortOrder != b.sortOrder { return a.sortOrder < b.sortOrder }
            return (a.category?.name ?? "") < (b.category?.name ?? "")
        }
        var lookup: [String: Subcategory] = [:]
        for sub in ordered where lookup[sub.name] == nil {
            lookup[sub.name] = sub
        }
        return lookup
    }

    private func buildSubcategoryLookup(in context: ModelContext) -> [String: Subcategory] {
        let descriptor = FetchDescriptor<Subcategory>()
        do {
            return Self.subcategoryLookup(from: try context.fetch(descriptor))
        } catch {
            print("DevSeedService: Error fetching subcategories: \(error)")
            return [:]
        }
    }

    /// Lo que le falta a un saldo para cerrar en `floor`, redondeado a la centena de arriba; 0 si ya llega.
    nonisolated static func balanceLift(currentBalance: Double, floor: Double = 1_500) -> Double {
        guard currentBalance < floor else { return 0 }
        return ((floor - currentBalance) / 100).rounded(.up) * 100
    }

    /// Sube el saldo inicial de «Cuenta Principal» lo justo para que su saldo de hoy no sea negativo. Va en el saldo
    /// inicial (la fecha más vieja), así que la curva del Saldo se desplaza entera y no salta ningún día. La cuenta está
    /// en la divisa principal, así que el importe y el convertido son el mismo.
    @MainActor
    static func liftMainAccountBalance(now: Date, in context: ModelContext) {
        do {
            let accounts = try context.fetch(FetchDescriptor<Account>())
            guard let main = accounts.first(where: { $0.name == L10n.DevSeed.accountMain }) else { return }
            let transactions = main.transactions ?? []
            guard let initial = transactions.first(where: {
                $0.balanceAdjustmentType == InitialBalanceService.typeInitialBalance
            }) else { return }
            // El saldo de HOY con la regla del Panel: corte por día (`TodayCutoff`) y solo filas de una cuenta que suma.
            let cutoff = LiveBalanceCalculator.TodayCutoff(asOf: now)
            let balance = transactions
                .filter { cutoff.counts($0.date) && LiveBalanceCalculator.entersBalance($0) }
                .reduce(0) { $0 + $1.amount }
            let lift = balanceLift(currentBalance: balance)
            guard lift > 0 else { return }
            initial.amount += lift
            initial.amountInPreferredCurrency = initial.amount
            // Misma divisa: el convertido es el importe, una tasa definitiva por construcción. Se dice en voz alta,
            // como cada escritura del convertido (`ManualWriteRateQualityTests`).
            initial.isExchangeRateProvisional = false
        } catch {
            print("DevSeedService: Error lifting the main account balance: \(error)")
        }
    }

    private func deleteAll<T: PersistentModel>(_ type: T.Type, in context: ModelContext) {
        do {
            try context.delete(model: T.self)
        } catch {
            print("DevSeedService: Error deleting \(T.self): \(error)")
        }
    }
}
#endif
