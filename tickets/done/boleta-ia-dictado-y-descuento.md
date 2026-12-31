---
id: boleta-ia-dictado-y-descuento
status: done
area: groups
created: 2026-12-31
updated: 2026-12-31
source: Jürgen dividiendo una boleta de 9 personas (30-dic-2026), «No encontré a Raquel y Llano en el grupo»; card YAL-908
---

# Boleta: la IA entiende los nombres y productos del dictado, y descuento a toda la cuenta

## Qué cambia para quien usa la app

- Al dividir una boleta dictando o escribiendo quién pidió qué, la IA recibe también los nombres de la boleta y dice a
  quién corresponde cada línea: «Llano» queda en Gianno y «Raquel» en Raqs. Vale en la boleta libre y en Grupos «Desde un
  recibo».
- Quien no está en la boleta, o si hay duda, queda para elegir a mano, como hasta ahora.
- También interpreta los productos por cómo suenan y un descuento dicho en la frase.
- En «Revisa el reparto», debajo de «Añadir propina o servicio», está «Añadir descuento»: en % o en monto, según lo que
  consumió cada uno. Resta con «−» y, si es mayor que lo consumido, no deja seguir.
- El permiso de IA y la política de privacidad dicen que viajan los nombres. A quien ya aceptó el texto anterior y tiene
  sus datos en iCloud se le pide una vez más; si cancela, la boleta se lee sin mandar nombres.

## Decisiones menores (tomadas en la sesión)

1. La IA contesta en un campo nuevo por línea, `assigned`, en la misma llamada. La app solo acepta un nombre igual a uno de
   la lista; sin el campo (gateway anterior, sin permiso) vale el casado de antes.
2. Los nombres solo viajan si hay frase o dictado. Una foto sola no los manda.
3. El permiso con la frase nueva es `AIConsentRevision.receiptNames` (2). `processing` sigue en 1: subirlo apagaría voz,
   foto y Bandeja con IA.
4. El descuento usa la hoja de la propina con su título, sin el selector Propina/Servicio, y nace en 10 % según lo
   consumido. La sección pasa a llamarse «Propina, cargos y descuentos».
5. Un descuento añadido o dicho en la frase no enciende el aviso de «el recibo dice X y las líneas suman Y», igual que la
   propina.
6. No se guarda ninguna elección de nombres entre boletas (Jürgen: «Nada de recordar»).

## Quedó fuera

- En Grupos no hay botón de descuento: esa revisión no tiene la hoja de propina. El descuento dicho en la frase sí entra.
- El acierto con el modelo real no está medido: el gateway con el campo nuevo se despliega tras el merge.
