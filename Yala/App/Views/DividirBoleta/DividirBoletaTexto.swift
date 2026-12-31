//
//  DividirBoletaTexto.swift
//  Yala
//
//  Los textos de «Dividir una boleta» (`dividirBoleta.*` en `DividirBoleta.strings`, los 16 idiomas), leídos con el
//  idioma de la app (variante → padre → main → la clave), como `L10n.ImportarLote1`.
//

import Foundation

extension L10n {
    enum DividirBoleta {
        static let tabla = "DividirBoleta"

        static func string(_ key: String, resolution: LocaleResolution = LanguageManager.resolved) -> String {
            let sentinel = "__YALA_MISSING__"
            var value = resolution.bundle.localizedString(forKey: key, value: sentinel, table: tabla)
            if value == sentinel, let parent = resolution.parentBundle {
                value = parent.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            if value == sentinel {
                value = Bundle.main.localizedString(forKey: key, value: sentinel, table: tabla)
            }
            return value == sentinel ? key : value
        }

        private static func s(_ key: String) -> String { string("dividirBoleta.\(key)") }

        private static func f(_ key: String, _ args: CVarArg...) -> String {
            String(format: s(key), locale: LanguageManager.resolved.locale, arguments: args)
        }

        /// «Dividir una boleta»
        static var entryTitle: String { s("entry.title") }
        /// «Reparte con quien sea, aunque no use Yala. Registras solo tu parte.»
        static var entryHint: String { s("entry.hint") }
        /// «Sin crear un grupo, con quien sea.»
        static var entryHintGroups: String { s("entry.hintGroups") }
        /// «Toma una foto de la boleta o elígela de tus fotos o archivos.»
        static var sourceSubtitle: String { s("source.subtitle") }
        /// «Foto de la boleta»
        static var whoPhoto: String { s("who.photo") }
        /// «Yala la lee al tocar Repartir»
        static var whoPhotoPending: String { s("who.photoPending") }
        /// «Esto leí ✓»
        static var whoPhotoRead: String { s("who.photoRead") }
        /// «Total %@»
        static func whoPhotoReadDetail(_ a0: String) -> String { f("who.photoReadDetail", a0) }
        /// «Otra foto»
        static var whoOtherPhoto: String { s("who.otherPhoto") }
        /// «¿Entre quiénes?»
        static var whoPeopleSection: String { s("who.peopleSection") }
        /// «Yo»
        static var whoMe: String { s("who.me") }
        /// «Escribe un nombre…»
        static var whoNamePlaceholder: String { s("who.namePlaceholder") }
        /// «Añadir»
        static var whoAdd: String { s("who.add") }
        /// «Quitar a %@»
        static func whoRemove(_ a0: String) -> String { f("who.remove", a0) }
        /// «Tú ya estás. Suma a todos, tengan Yala o no.»
        static var whoPeopleFooter: String { s("who.peopleFooter") }
        /// «Ya hay alguien con ese nombre.»
        static var whoDuplicateName: String { s("who.duplicateName") }
        /// «¿Cómo lo dividimos?»
        static var whoModeSection: String { s("who.modeSection") }
        /// «Por igual»
        static var modeEqual: String { s("mode.equal") }
        /// «Personalizado» (hasta el 29-nov-2026, «Por líneas»; la clave se queda)
        static var modeByLines: String { s("mode.byLines") }
        /// «Escribe cómo lo dividimos y lo hacemos por ti»
        static var whoPhraseSection: String { s("who.phraseSection") }
        /// «Ej.: Carla paga lo suyo, el resto entre todos y suma 10 % de propina»
        static var whoPhrasePlaceholder: String { s("who.phrasePlaceholder") }
        /// «Es opcional: en la siguiente pantalla ves cada gasto y lo divides como quieras.»
        static var whoPhraseFooter: String { s("who.phraseFooter") }
        /// «O dinos cómo lo dividimos»
        static var whoVoiceButton: String { s("who.voiceButton") }
        /// «Di quién paga qué, qué va entre todos o cuánto de propina.»
        static var voiceHint: String { s("voice.hint") }
        /// «No te entendimos. Inténtalo otra vez o escríbelo.»
        static var voiceFailed: String { s("voice.failed") }
        /// «Repartir»
        static var whoSplit: String { s("who.split") }
        /// «Añade al menos a una persona más.»
        static var whoNeedsPeople: String { s("who.needsPeople") }
        /// «Escribe el total de la boleta»
        static var manualTitle: String { s("manual.title") }
        /// «Lo repartimos por igual entre todos.»
        static var manualFooter: String { s("manual.footer") }
        /// «Total de la boleta»
        static var manualLineName: String { s("manual.lineName") }
        /// «Revisa el reparto»
        static var reviewTitle: String { s("review.title") }
        /// «Lo que se pidió»
        static var reviewLinesSection: String { s("review.linesSection") }
        /// «Toca quién paga cada gasto para cambiarlo.»
        static var reviewLinesFooterByLines: String { s("review.linesFooterByLines") }
        /// «Por igual: todo se reparte entre todos.»
        static var reviewLinesFooterEqual: String { s("review.linesFooterEqual") }
        /// «Quién lo paga» (el menú de cada gasto; el de Grupos dice «Quién comió esto»)
        static var reviewWhoPaysMenu: String { s("review.whoPaysMenu") }
        /// «Toca uno para editarlo. Lo impreso en la boleta no se suma hasta que elijas cómo se reparte.»
        static var reviewExtrasFooter: String { s("review.extrasFooter") }
        /// «Quién paga: %@»
        static func reviewWhoPays(_ a0: String) -> String { f("review.whoPays", a0) }
        /// «Nombre»
        static var extraName: String { s("extra.name") }
        /// «Porcentaje»
        static var extraPercent: String { s("extra.percent") }
        /// «Monto fijo»
        static var extraAmount: String { s("extra.amount") }
        /// «Equivale a %@ del subtotal.»
        static func extraEquivalent(_ a0: String) -> String { f("extra.equivalent", a0) }
        /// «Cómo se reparte»
        static var extraShare: String { s("extra.share") }
        /// «Valor»
        static var extraValue: String { s("extra.value") }
        /// «Toca para cambiar el nombre, el monto o el reparto.»
        static var extraEditHint: String { s("extra.editHint") }
        static var addDiscount: String { s("discount.add") }
        static func discountPercentName(_ percent: Int) -> String { f("discount.percentName", percent) }
        static var discountTooBig: String { s("discount.tooBig") }
        static var reviewExtrasSection: String { s("review.extrasSection") }
        /// «Ver cuánto le toca a cada uno»
        static var reviewContinue: String { s("review.continue") }
        /// «Reparto»
        static var resultTitle: String { s("result.title") }
        /// «Listo»
        static var resultDone: String { s("result.done") }
        /// «Te deben»
        static var resultOwedToYou: String { s("result.owedToYou") }
        /// «%@ te debe»
        static func resultOneOwesYou(_ a0: String) -> String { f("result.oneOwesYou", a0) }
        /// «Le debes a %@»
        static func resultYouOwe(_ a0: String) -> String { f("result.youOwe", a0) }
        /// «Nadie le debe nada a quien pagó»
        static var resultNobodyOwes: String { s("result.nobodyOwes") }
        /// «%1$@ · total %2$@»
        static func resultSubtitle(_ a0: String, _ a1: String) -> String { f("result.subtitle", a0, a1) }
        /// «Boleta»
        static var resultMerchantFallback: String { s("result.merchantFallback") }
        /// «¿Quién pagó?»
        static var resultPaidBy: String { s("result.paidBy") }
        /// «Tu parte»
        static var resultYourPart: String { s("result.yourPart") }
        /// «Pagó»
        static var resultPaidLabel: String { s("result.paidLabel") }
        /// «Tu parte se registra como un gasto tuyo. Lo de los demás no entra en tus registros.»
        static var resultFooterPaidByMe: String { s("result.footerPaidByMe") }
        /// «Lo que le debes a %@ es tu gasto. Si lo registras ahora, no lo registres otra vez cuando le pagues.»
        static func resultFooterPaidByOther(_ a0: String) -> String { f("result.footerPaidByOther", a0) }
        /// «Aquí no se registra nada: ves el reparto y lo compartes.»
        static var resultFooterGroupsOnly: String { s("result.footerGroupsOnly") }
        /// «Imagen para compartir»
        static var imageSection: String { s("image.section") }
        /// «Qué incluye»
        static var imageKindLabel: String { s("image.kindLabel") }
        /// «Solo resumen»
        static var imageSummary: String { s("image.summary") }
        /// «Con detalle»
        static var imageDetailed: String { s("image.detailed") }
        /// «Diseño»
        static var imageStyleLabel: String { s("image.styleLabel") }
        /// «Clara»
        static var imageStyleLight: String { s("image.styleLight") }
        /// «Yala»
        static var imageStyleBrand: String { s("image.styleBrand") }
        /// «Boleta»
        static var imageStyleReceipt: String { s("image.styleReceipt") }
        /// «Compartir imagen»
        static var imageShare: String { s("image.share") }
        /// «Vista previa de la imagen»
        static var imagePreview: String { s("image.preview") }
        /// «No se pudo armar la imagen.»
        static var imageRenderFailed: String { s("image.renderFailed") }
        /// «A %@ le deben»
        static func imageOwedToOther(_ a0: String) -> String { f("image.owedToOther", a0) }
        /// «%1$@ le debe a %2$@»
        static func imageOneOwesOther(_ a0: String, _ a1: String) -> String { f("image.oneOwesOther", a0, a1) }
        /// «Pagó %1$@ · total %2$@»
        static func imagePaidByTotal(_ a0: String, _ a1: String) -> String { f("image.paidByTotal", a0, a1) }
        // Los textos de dentro de la imagen («Detalle de la boleta», «pagó · su parte», «1/12 de…») se leen en
        // `DividirBoletaFlowTexts.image(meName:)`.
        /// «Dividido con Yala»
        static var imageFooterTitle: String { s("image.footerTitle") }
        /// «Reparte tu cuenta gratis»
        static var imageFooterSubtitle: String { s("image.footerSubtitle") }
        /// «Tu nombre en la imagen»
        static var imageNameLabel: String { s("image.nameLabel") }
        /// «Escribe tu nombre»
        static var imageNamePlaceholder: String { s("image.namePlaceholder") }
        /// «La imagen va a otras personas: ahí sales con tu nombre. Se guarda en tu perfil.»
        static var imageNameFooter: String { s("image.nameFooter") }
        /// «Nombre de la salida»
        static var imageTitleLabel: String { s("image.titleLabel") }
        /// «Ej.: Cena del domingo»
        static var imageTitlePlaceholder: String { s("image.titlePlaceholder") }
        /// «Registrar mi parte · %@»
        static func registerButton(_ a0: String) -> String { f("register.button", a0) }
        /// «o mándala a la Bandeja»
        static var registerInbox: String { s("register.inbox") }
        /// «Tu parte quedó registrada»
        static var registerDone: String { s("register.done") }
        /// «Tu parte quedó en la Bandeja»
        static var registerInInbox: String { s("register.inInbox") }
        /// «No se pudo guardar tu parte. Inténtalo otra vez.»
        static var registerFailed: String { s("register.failed") }
        // MARK: Hoja de la línea (selector B y reparto B, 21-dic-2026)

        /// «%1$d de %2$d · %3$@» («12 de 13 · Iguales»)
        static func lineChipCount(_ count: Int, _ total: Int, _ mode: String) -> String { f("line.chipCount", count, total, mode) }
        /// «Toca para elegir quién la paga y cómo se parte.»
        static var lineChipHint: String { s("line.chipHint") }
        /// «Cómo se parte»
        static var lineModeLabel: String { s("line.modeLabel") }
        /// «Iguales»
        static var lineModeEqual: String { s("line.modeEqual") }
        /// «Porciones»
        static var lineModePortions: String { s("line.modePortions") }
        /// «%»
        static var lineModePercent: String { s("line.modePercent") }
        /// «Monto»
        static var lineModeAmount: String { s("line.modeAmount") }
        /// «%1$@ · %2$d de %3$d» (el total de la línea y cuántos van)
        static func lineSubtitle(_ amount: String, _ count: Int, _ total: Int) -> String {
            f("line.subtitle", amount, count, total)
        }
        /// «Todos»
        static var lineAll: String { s("line.all") }
        /// «Ninguno»
        static var lineNone: String { s("line.none") }
        /// «Invertir»
        static var lineInvert: String { s("line.invert") }
        /// «No paga esta línea»
        static var lineNotPaying: String { s("line.notPaying") }
        /// «Falta asignar %@»
        static func lineMissing(_ a0: String) -> String { f("line.missing", a0) }
        /// «Sobran %@»
        static func lineOver(_ a0: String) -> String { f("line.over", a0) }
        /// «Cuadra con %@»
        static func lineFits(_ a0: String) -> String { f("line.fits", a0) }
        /// «Repartir lo que falta entre los vacíos»
        static var lineFillEmpty: String { s("line.fillEmpty") }
        /// «Sin nadie marcado, la línea va entre todos en partes iguales.»
        static var lineEveryoneHint: String { s("line.everyoneHint") }
        /// «%1$@ por porción · %2$d en total»
        static func linePortionsSummary(_ each: String, _ total: Int) -> String { f("line.portionsSummary", each, total) }
        /// «Pon al menos una porción para poder confirmar.»
        static var lineNoPortions: String { s("line.noPortions") }
        /// «Una porción más para %@»
        static func lineMorePortions(_ a0: String) -> String { f("line.morePortions", a0) }
        /// «Una porción menos para %@»
        static func lineLessPortions(_ a0: String) -> String { f("line.lessPortions", a0) }
        /// «Porcentaje de %@»
        static func linePercentOf(_ a0: String) -> String { f("line.percentOf", a0) }
        /// «Monto de %@»
        static func lineAmountOf(_ a0: String) -> String { f("line.amountOf", a0) }

        /// «Cerrar»
        static var close: String { s("close") }
        /// «Volver»
        static var back: String { s("back") }
    }
}
