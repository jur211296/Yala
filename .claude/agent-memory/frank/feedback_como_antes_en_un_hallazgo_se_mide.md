---
name: como-antes-en-un-hallazgo-se-mide
description: «(como antes)» en el texto de un hallazgo puede querer decir «ya pasaba», no «antes funcionaba»; el encargo lo reescribió como regresión. Se mide con git log -S antes de arreglarlo como tal.
metadata:
  type: feedback
  indice: lecciones-de-codigo
  titulo: "«Como antes» en un hallazgo se mide"
---

«La hoja de voz con varios registros no pasa a pantalla grande sola (como antes)» lo dejé yo en un cierre del 22-nov
queriendo decir «sigue igual que antes»; el encargo del 3-dic lo copió como «ya no pasa, como antes» (regresión).
`git log -S growsSheetToLarge` dijo que la voz nunca creció sola: la decisión 80 era solo de la foto.

**Why:** tratarlo como regresión empuja a «restaurar» algo que nunca existió y a buscar el commit que lo rompió.

**How to apply:** en un hallazgo con «como antes», mide la historia del símbolo antes de decidir. Si nunca existió y
Jürgen aprobó el hallazgo, se completa el objeto con la decisión hermana y va a «Decidido sin consultar»
([[alcance-minimo-salvo-incoherencia]]). Y al escribir un «Encontrado», no uses «(como antes)»: di «ya pasaba antes de
este cambio».
