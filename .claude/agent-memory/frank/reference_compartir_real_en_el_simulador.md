---
name: reference-compartir-real-en-el-simulador
description: La hoja de Compartir y el selector de Archivos sí se prueban en el simulador — copiar el archivo a «En mi iPhone» desde la Mac y conducir con axe (pulsación larga y Compartir)
metadata:
  type: reference
  titulo: "Compartir real en el simulador"
  indice: simulador-y-capturas
---

XCUITest no conduce la extensión, pero a mano cuesta 2 minutos y prueba la regla de activación de verdad (YAL-941, 31-dic-2026).

1. El contenedor es el AppGroup del simulador cuyo `MCMMetadataIdentifier` contiene `FileProvider.LocalStorage`; el archivo va a su `File Provider Storage/`.
2. Abrir `com.apple.DocumentsApp` → Explorar → En mi iPhone.
3. `axe touch -x … -y … --down --up --delay 1.3` abre el menú; `axe tap --label Compartir` abre la hoja.
4. Probar también un archivo que NO deba activar Yala. Al acabar, borrar las muestras.

**Why:** la prueba automática usa un atajo que se salta la extensión y el `Info.plist`.
**How to apply:** en todo cambio de `YalaShare/` o de un `fileImporter`. Con la app lanzada con `-uitest-voice-result one`, la lectura de la IA es fija y el resto, real. Ver [[reference_adjuntos_de_xctest_en_el_simulador]].
