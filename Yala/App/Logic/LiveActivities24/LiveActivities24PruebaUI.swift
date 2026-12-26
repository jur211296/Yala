//
//  LiveActivities24PruebaUI.swift
//  Yala
//
//  Ganchos de XCUITest de Live Activities 2.4 (solo DEBUG). Un XCUITest no puede tocar la pantalla bloqueada, así que
//  estos ganchos hacen lo que haría el botón de la tarjeta, por el MISMO camino (`LiveActivities24Puente` y el enlace
//  `live`), y el test mira el resultado en la app:
//
//  - `-uitest-live-applepay guardar|guardar-deshacer`: encola un pago de Apple Pay de prueba («PRUEBA-Tambo»), lo
//    convierte en borrador como lo hace Yala, pulsa «Guardar» de la tarjeta y, con `guardar-deshacer`, «Deshacer». Luego
//    abre la Bandeja.
//  - `-uitest-live-applepay tarjeta`: encola ese pago, lo convierte en borrador y abre su tarjeta de verdad, con su
//    retiro (`abrirConRetiro`), para pulsar «Guardar» y «Deshacer» en la pantalla bloqueada del simulador. Con
//    `-uitest-live-vida <segundos>` se retira antes de los 5 minutos (medida del ticket
//    `2026-12-12-live-activity-cuenta-categoria-y-cierre`).
//  - `-uitest-live-edit-tap <nombre>`: «Editar» de la tarjeta del pago planificado con ese nombre.
//  - `-uitest-live-demo <estado>`: abre una tarjeta en ese estado, con datos `PRUEBA-…`, para las capturas
//    (`capturas/2026-12-08-live-activities-2-4/`). Los estados, en `demo(_:)`. `applepay-antes` y `applepay-sin-app`
//    enseñan el mismo pago con la app cerrada, con la búsqueda exacta de antes y con la de ahora; `applepay-al-dia` abre
//    una tarjeta sin cuenta ni categoría y a los 3 segundos la pone al día como lo hace la app al crear el borrador.
//    `applepay-monto-grande` abre el pago con un monto de cinco cifras (S/ 12,480.00) para medir la isla.
//    `presupuesto-anterior` abre la tarjeta que dejaba la versión anterior, para ver que se cierra al volver a Yala.
//    `applepay-unida` abre la tarjeta de Apple Pay como la deja el servidor cuando la completa el correo, con la marca
//    de tarjeta unida, y `correo-cuenta-regresiva` la del correo con su hora de fin, como la mandará el servidor (card
//    YAL-650; el servidor de hoy no manda ninguna de las dos).
//

#if DEBUG
import ActivityKit
import Foundation
import SwiftData

@MainActor
enum LiveActivities24PruebaUI {
    static let comercio = "PRUEBA-Tambo"

    static var modoApplePay: String? {
        UITestHooks.parseValue(after: "-uitest-live-applepay", from: ProcessInfo.processInfo.arguments)
    }

    static var pagoAEditar: String? {
        UITestHooks.parseValue(after: "-uitest-live-edit-tap", from: ProcessInfo.processInfo.arguments)
    }

    static var estadoDemo: String? {
        UITestHooks.parseValue(after: "-uitest-live-demo", from: ProcessInfo.processInfo.arguments)
    }

    /// Lo llama el arranque, con el seed ya puesto. `abrir` recibe el enlace como si lo hubiera tocado la persona.
    static func correr(context: ModelContext, abrir: (URL) -> Void) async {
        // Los botones de la tarjeta trabajan con la app ya arrancada (`LiveActivities24Contexto.actual`): se espera a
        // que lo esté, como cuando la persona toca la tarjeta con Yala abierta.
        for _ in 0..<200 where !AppBootstrapper.shared.isInitialized {
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
        }
        if let modo = modoApplePay { await applePay(modo, context: context) }
        if let nombre = pagoAEditar { editarPago(nombre, context: context, abrir: abrir) }
        if let estado = estadoDemo { await demo(estado) }
    }

    private static func applePay(_ modo: String, context: ModelContext) async {
        do {
            let cuentas = try context.fetch(FetchDescriptor<Account>())
            let subcategorias = try context.fetch(FetchDescriptor<Subcategory>())
            guard let cuenta = cuentas.first(where: { !$0.isSystemAccount && !$0.isArchived }),
                  // Sin las de sistema: «Transferencia entre cuentas» no se guarda de un toque y la prueba caía a ratos.
                  let sub = subcategorias.first(where: { $0.category?.isIncome == false && !$0.isAnySystem })
            else { return }
            let pendiente = ApplePayPendingExpense(rawAmount: "S/ 12.50", merchant: comercio,
                                                   savedAt: Date.now.timeIntervalSince1970)
            guard ApplePayPendingStore.append(pendiente) else { return }
            if modo == "tarjeta" {
                await tarjetaDeVerdad(pendiente, cuenta: cuenta, sub: sub, context: context)
                return
            }
            // Por la puerta de siempre: nadie fuera de `InboundCaptureDrain` drena la cola (`PrivateExitInboundCaptureTests`).
            _ = InboundCaptureDrain.drain(context: context)
            let referencia = NotificacionesQueSeLimpian.referenciaApplePay(pendiente.id)
            ApplePayPedidosTarjeta.guardarDatos(ApplePayTarjetaDatos(
                referencia: referencia, monto: "S/ 12.50", comercio: comercio, tarjeta: nil,
                cuentaID: cuenta.shortcutID.uuidString, cuentaNombre: cuenta.name,
                subcategoriaID: sub.shortcutID.uuidString, subcategoriaNombre: sub.name, clave: nil,
                creadaEn: Date.now.timeIntervalSince1970), defaults: LiveActivities24ApplePay.defaults)
            await LiveActivities24Puente.atender(.guardarApplePay, referencia: referencia)
            if modo == "guardar-deshacer" {
                await LiveActivities24Puente.atender(.deshacerApplePay, referencia: referencia)
            }
            NotificationService.routeTap(deepLink: "inbox", targetSessionID: nil)
        } catch {
            print("LiveActivities24PruebaUI: Error: \(error)")
        }
    }

    /// La tarjeta del pago con sus botones de verdad: lo que la tarjeta enseña es la cuenta y la categoría del seed, que
    /// es lo que «Guardar» aprueba.
    private static func tarjetaDeVerdad(_ pendiente: ApplePayPendingExpense, cuenta: Account, sub: Subcategory,
                                        context: ModelContext) async {
        for a in Activity<TarjetaApplePayAtributos>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        _ = InboundCaptureDrain.drain(context: context)
        let referencia = NotificacionesQueSeLimpian.referenciaApplePay(pendiente.id)
        let datos = ApplePayTarjetaDatos(
            referencia: referencia, monto: "S/ 12.50", comercio: comercio, tarjeta: "PRUEBA-Visa",
            cuentaID: cuenta.shortcutID.uuidString, cuentaNombre: cuenta.name,
            subcategoriaID: sub.shortcutID.uuidString, subcategoriaNombre: sub.name,
            clave: LiveActivities24ApplePay.borrador(referencia: referencia, context: context).map { ClaveBorrador.de($0.createdAt) },
            creadaEn: Date.now.timeIntervalSince1970)
        guard await LiveActivities24Gestor.abrirConRetiro(
            TarjetaApplePayAtributos(referencia: referencia),
            estado: LiveActivities24ApplePay.estado(datos, fase: .propuesta)) != nil else { return }
        ApplePayPedidosTarjeta.guardarDatos(datos, defaults: LiveActivities24ApplePay.defaults)
    }

    /// El pago de Jürgen del 12-dic con la app cerrada: la tarjeta de Wallet ya decidió una cuenta y el comercio se
    /// sugirió antes con otro código de terminal.
    static func sinApp(exacta: Bool) -> ApplePaySinApp.Resuelto {
        let cuentaID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1") ?? UUID()
        let sugerencias = [
            ApplePaySugerenciasTarjeta.clave(comercio: "PRUEBA-El Pv Miraflores M011 1", tarjeta: nil): ApplePaySugerencia(
                cuentaID: cuentaID.uuidString, cuentaNombre: "PRUEBA-Interbank", subcategoriaID: UUID().uuidString,
                subcategoriaNombre: "Restaurantes", comercio: "PRUEBA-El Pv Miraflores M011 1", tarjeta: nil, apuntadaEn: 1),
        ]
        let comercio = "PRUEBA-El Pv Miraflores M095 3"
        guard !exacta else {
            // Lo de antes: la clave exacta del comercio con ruido de terminal no está, y la cuenta no se deducía.
            let s = sugerencias[ApplePaySugerenciasTarjeta.clave(comercio: comercio, tarjeta: "PRUEBA-Visa")]
            return ApplePaySinApp.Resuelto(cuentaID: s?.cuentaID, cuentaNombre: s?.cuentaNombre,
                                           subcategoriaID: s?.subcategoriaID, subcategoriaNombre: s?.subcategoriaNombre)
        }
        return ApplePaySinApp.resolver(comercio: comercio, tarjeta: "PRUEBA-Visa", cuentaDeTarjeta: cuentaID,
                                       sugerencias: sugerencias, nombres: [cuentaID.uuidString: "PRUEBA-Interbank"])
    }

    private static func editarPago(_ nombre: String, context: ModelContext, abrir: (URL) -> Void) {
        do {
            let pagos = try context.fetch(FetchDescriptor<ScheduledPayment>(predicate: #Predicate { $0.name == nombre }))
            guard let pago = pagos.first,
                  let url = URL(string: LiveActivities24Pago.enlaceEditor(pago.id)) else { return }
            abrir(url)
        } catch {
            print("LiveActivities24PruebaUI: Error: \(error)")
        }
    }

    // MARK: Capturas

    /// La tarjeta del correo del banco (card YAL-561) la abre el servidor; aquí se abre en local con el mismo estado que él
    /// manda (`servidor.md`, «Push de inicio»), en el idioma de la app.
    private static func abrirCorreo(_ estado: String) {
        let id = "5b1e7a6c-0000-4000-8000-000000000001"
        let referencia = TarjetaBancoCorreoReferencia.de(mailDraftID: id)
        let p = LiveActivities24CorreoTextos.plantilla()
        func texto(_ clave: String) -> String { p[clave] ?? clave }
        let monto = "S/ 25.90"
        let comercio = "PRUEBA-Tienda"
        let enlace = "yala://inbox/mail/\(id)"
        var pildoras = [TarjetaVivaPildora(texto: "PRUEBA-Cuenta")]
        pildoras.append(estado == "correo-sin-categoria"
            ? TarjetaVivaPildora(texto: texto("elegirEnYala"), tono: .saber) : TarjetaVivaPildora(texto: "Comida"))
        var tarjeta = TarjetaVivaEstado(
            cabecera: texto("cabecera"), icono: "creditcard.fill", tono: .accion, titulo: texto("titulo"), cifra: monto,
            detalle: comercio, pildoras: pildoras,
            botones: [
                TarjetaVivaBoton(titulo: texto("editar"), accion: .abrir, principal: false, enlace: enlace,
                                 etiquetaAccesible: texto("editarAccesible")),
                TarjetaVivaBoton(titulo: texto("guardar"), accion: .guardarCorreo, principal: true, enlace: referencia,
                                 etiquetaAccesible: texto("guardarAccesible")),
            ],
            compacto: "25.90", terminado: false, enlace: enlace,
            resumenAccesible: FichaCorreoBanco.llenar(texto("resumenAccesible"),
                                                      [FichaCorreoBanco.huecoMonto: monto, FichaCorreoBanco.huecoComercio: comercio]))
        if estado == "correo-guardado" {
            tarjeta = LiveActivities24Correo.estado(tarjeta, tras: .guardado, referencia: referencia)
        }
        let seVaEn = estado == "correo-cuenta-regresiva" ? TarjetaVivaCuentaRegresiva.finDesde(.now) : nil
        _ = LiveActivities24Gestor.abrir(TarjetaBancoCorreoAtributos(referencia: referencia, mascota: true, seVaEn: seVaEn),
                                         estado: tarjeta)
    }

    private static func demo(_ estado: String) async {
        // Una captura, una tarjeta: las de la corrida anterior se cierran antes.
        for a in Activity<TarjetaApplePayAtributos>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        for a in Activity<TarjetaPagoAtributos>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        for a in Activity<TarjetaPresupuestoAtributos>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        for a in Activity<TarjetaVozAtributos>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        for a in Activity<TarjetaBancoCorreoAtributos>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        if estado.hasPrefix("correo") {
            abrirCorreo(estado)
            return
        }
        let ref = "applepay:prueba-\(estado)"
        var pago = ApplePayTarjetaDatos(
            referencia: ref, monto: "S/ 42.90", comercio: "PRUEBA-Tambo", tarjeta: "Interbank Visa",
            cuentaID: nil, cuentaNombre: "PRUEBA-Cuenta", subcategoriaID: nil, subcategoriaNombre: "Supermercado",
            clave: nil, creadaEn: Date.now.timeIntervalSince1970)
        pago.importe = 42.90
        pago.moneda = "PEN"
        let plan = LiveActivities24Pago.Datos(pagoID: UUID(), vencimiento: Date.now, nombre: "PRUEBA-Netflix",
                                              monto: "S/ 44.90", cuenta: "PRUEBA-Cuenta", importe: 44.90, moneda: "PEN")
        switch estado {
        case "applepay": abrirApplePay(pago, .propuesta)
        case "applepay-sin-cuenta": pago.cuentaNombre = nil; abrirApplePay(pago, .propuesta)
        case "applepay-sin-monto": pago.monto = nil; pago.importe = nil; abrirApplePay(pago, .propuesta)
        case "applepay-monto-grande":
            // Cinco cifras, para medir la isla y la tarjeta con un monto largo (decisión 3 de la identidad).
            pago.monto = YalaFormatterStatic.currency(value: 12_480, currencyCode: "PEN", forceFullPrecision: true)
            pago.importe = 12_480
            abrirApplePay(pago, .propuesta)
        case "applepay-guardado": abrirApplePay(pago, .guardado)
        case "applepay-unida":
            // Lo que manda el servidor al completarla (`estadoApplePayCompletado`): un solo «Aprobar en Yala» que abre
            // el borrador del correo, y la marca.
            var unida = LiveActivities24ApplePay.estado(pago, fase: .propuesta)
            let enlace = "yala://inbox/mail/5b1e7a6c-0000-4000-8000-000000000001"
            unida.botones = [TarjetaVivaBoton(titulo: LiveActivities24Texto.Boton.completar, accion: .abrir,
                                              principal: true, enlace: enlace,
                                              etiquetaAccesible: LiveActivities24Texto.Boton.completar)]
            unida.enlace = enlace
            unida.unida = true
            _ = LiveActivities24Gestor.abrir(TarjetaApplePayAtributos(referencia: pago.referencia), estado: unida)
        case "applepay-antes", "applepay-sin-app":
            let r = sinApp(exacta: estado == "applepay-antes")
            pago.monto = "S/ 954.00"
            pago.importe = 954
            pago.comercio = "PRUEBA-El Pv Miraflores M095 3"
            pago.tarjeta = "PRUEBA-Visa"
            pago.cuentaID = r.cuentaID
            pago.cuentaNombre = r.cuentaNombre
            pago.subcategoriaID = r.subcategoriaID
            pago.subcategoriaNombre = r.subcategoriaNombre
            _ = await LiveActivities24Gestor.abrirConRetiro(
                TarjetaApplePayAtributos(referencia: pago.referencia),
                estado: LiveActivities24ApplePay.estado(pago, fase: .propuesta))
        case "applepay-al-dia":
            pago.cuentaNombre = nil
            pago.subcategoriaNombre = nil
            guard let actividad = await LiveActivities24Gestor.abrirConRetiro(
                TarjetaApplePayAtributos(referencia: pago.referencia),
                estado: LiveActivities24ApplePay.estado(pago, fase: .propuesta)) else { break }
            do { try await Task.sleep(for: .seconds(3)) } catch { break }
            let alDia = pago.reconocido(clave: "prueba", cuentaID: UUID().uuidString, cuentaNombre: "PRUEBA-Cuenta",
                                        subcategoriaID: UUID().uuidString, subcategoriaNombre: "Supermercado",
                                        pideFormulario: false)
            await LiveActivities24Gestor.actualizar(
                actividad, estado: LiveActivities24ApplePay.estado(alDia, fase: .propuesta), abierta: pago.abierta)
        case "pago": abrirPago(plan, .vence)
        case "pago-sin-cuenta": var p = plan; p.cuenta = nil; abrirPago(p, .vence)
        case "pago-pagado": abrirPago(plan, .pagado)
        case "presupuesto-anterior": abrirPresupuestoAnterior()
        case "voz": abrirVoz(.escuchando, texto: "almuerzo en el centro veinticinco soles")
        case "voz-pausa": abrirVoz(.pausa, texto: "")
        case "voz-bandeja": abrirVoz(.bandeja, texto: "S/ 25.00 · PRUEBA-Almuerzo")
        case "voz-error": abrirVoz(.error, texto: "")
        default: break
        }
    }

    private static func abrirApplePay(_ datos: ApplePayTarjetaDatos, _ fase: LiveActivities24Logica.FaseApplePay) {
        _ = LiveActivities24Gestor.abrir(TarjetaApplePayAtributos(referencia: datos.referencia),
                                         estado: LiveActivities24ApplePay.estado(datos, fase: fase))
    }

    private static func abrirPago(_ datos: LiveActivities24Pago.Datos, _ fase: LiveActivities24Logica.FasePago) {
        let ref = LiveActivities24Pago.referencia(pagoID: datos.pagoID, vencimiento: datos.vencimiento)
        _ = LiveActivities24Gestor.abrir(
            TarjetaPagoAtributos(pagoID: ref, vencimiento: datos.vencimiento.timeIntervalSince1970),
            estado: LiveActivities24Pago.estado(datos, fase: fase))
    }

    /// Una tarjeta de presupuesto como la dejaba la versión anterior: Yala ya no la abre, y al volver delante la cierra.
    private static func abrirPresupuestoAnterior() {
        _ = LiveActivities24Gestor.abrir(
            TarjetaPresupuestoAtributos(presupuestoID: UUID().uuidString, umbral: 90),
            estado: TarjetaVivaEstado(
                cabecera: "Yala", icono: "chart.pie.fill", tono: .saber, titulo: "PRUEBA-Comida", cifra: "91 %",
                detalle: "", pildoras: [], botones: [], compacto: "91 %", terminado: false, progreso: 0.91,
                tramo: .cerca, relojDesde: nil, relojPausado: nil, enlace: nil, resumenAccesible: "PRUEBA-Comida"))
    }

    private static func abrirVoz(_ fase: LiveActivities24Logica.FaseVoz, texto: String) {
        _ = LiveActivities24Gestor.abrir(TarjetaVozAtributos(sesion: UUID().uuidString),
                                         estado: LiveActivities24Voz.estado(fase, duracion: 14, texto: texto))
    }
}
#endif
