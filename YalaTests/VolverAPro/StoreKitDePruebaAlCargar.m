//
//  StoreKitDePruebaAlCargar.m
//  YalaTests
//
//  Guarda la configuración de StoreKit Testing al cargar el paquete de pruebas, antes de la primera suite.
//
//  `storekitd` decide con quién habla cada conexión cuando se abre: con `Yala/Configuration.storekit` si ya está guardada
//  para la app, o con el Sandbox de Apple si no. La conexión no cambia después. En la suite completa la abre la primera
//  prueba que toca `StoreKitManager.shared` (escucha `Transaction.updates`), minutos antes de `VolverAProSandboxTests`:
//  con la app recién instalada, su `SKTestSession` llegaba tarde y `Product.products` salía vacío hasta el final (medido
//  el 2026-12-26 en los registros de `storekitd`, con 30 s de espera agotados en los tres casos). Con una configuración
//  que quedó de una corrida anterior pasaba, y por eso sola siempre salía verde.
//
//  Es Objective-C porque Swift no tiene `+load`, y Swift Testing no ofrece un punto antes de todas las suites.
//

@import Foundation;
@import StoreKitTest;

@interface StoreKitDePruebaAlCargar : NSObject
@end

@implementation StoreKitDePruebaAlCargar

/// Viva todo el proceso: la configuración no se retira mientras corre alguna prueba.
static SKTestSession *sesion;

+ (void)load {
    // YalaTests/VolverAPro/<este fichero> → raíz del repo.
    NSString *raiz = @(__FILE__).stringByDeletingLastPathComponent.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;
    NSURL *configuracion = [NSURL fileURLWithPath:[raiz stringByAppendingPathComponent:@"Yala/Configuration.storekit"]];
    NSError *error = nil;
    sesion = [[SKTestSession alloc] initWithContentsOfURL:configuracion error:&error];
    if (sesion == nil) {
        NSLog(@"StoreKitDePruebaAlCargar: sin configuración de prueba: %@", error);
    }
}

@end
