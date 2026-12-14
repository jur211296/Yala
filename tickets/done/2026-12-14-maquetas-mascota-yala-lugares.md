---
id: 2026-12-14-maquetas-mascota-yala-lugares
status: done
priority: medium
area: design-system
created: 2026-12-14
updated: 2026-12-14
source: Encargo «Maquetas: mascota de Yala en más lugares, con IA, PRO y Grupos, y Gota o Moneda (segunda vuelta, sin código)», card YAL-441 (https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas).
---
# Maquetas de Yala IA, segunda vuelta: más lugares, IA, PRO, Grupos, Gota o Moneda y el nombre

Card: [YAL-441](https://linear.app/yala-pe/issue/YAL-441/mascota-mas-lugares-con-ia-pro-y-grupos-y-gota-o-moneda-maquetas).
Sigue en [YAL-439](https://linear.app/yala-pe/issue/YAL-439), que espera la elección de Jürgen.

## Qué se entregó

Un artifact, https://claude.ai/artifact/WaX3NizqgHxriw1PBkF2CL, con copia en `docs/propuestas/2026-12-14-mascota-yala-lugares/index.html` (fuente en
`fuente/`, capturas en `img/`, referencias en `referencias/`). Seis decisiones con selector que se guarda en el artifact
y la recomendada marcada, más una elección por cada uno de los 28 lugares:

1. **Lugares:** mapa de 28 (7 del 14-nov y 21 nuevos), cada uno con la captura de hoy y la propuesta en Gota y en
   Moneda, lado a lado.
2. **IA:** seis momentos (chat, pensar, proponer, crear, resultado, error), la chispa de «lo hizo Yala IA» y tres
   niveles. Recomendado: «Cara de Yala IA».
3. **PRO:** oferta, función Pro, insignia, suscribirse, cosmética y cancelar (sin mascota). Recomendado: «Presenta».
4. **Grupos:** crear, invitar, dividir, saldos sin tomar partido, saldar y recordar. Recomendado: «Presente».
5. **Gota frente a Moneda:** 20 estados en las dos, tamaños de 16 a 120 pt en claro y oscuro, comparación y tabla por
   lugar. Recomendado: la Gota en toda la app.
6. **Nombre:** «Yala IA». Recomendado: no se puede cambiar.

Dieciocho referencias nuevas de Inspicado con enlace y copia local.

## Saltado o asumido sin preguntar

- 24 de los 28 lugares llevan captura real de Yala Dev (17 de los 21 nuevos). Cuatro van dibujados y lo dice su línea
  «Hoy»: el widget (no se captura sin arnés), los avisos push (el simulador no acepta un aviso de prueba sin el permiso
  del sistema), el permiso de avisos y la guía de avisos del banco (se llega por Ajustes › Integraciones y el tope de
  30 min de pruebas de interfaz no daba para recorrerlo).
- «Una función Pro» se capturó con la hoja que sale al dictar sin Pro, la única función Pro con argumento de prueba.
- Device MCP estaba enlazado al iPhone personal de Jürgen: no se usó; los toques en el simulador fueron con XcodeBuildMCP.

## Decidido sin consultar

Las recomendaciones de cada decisión (el Paso 0 del encargo las lista con su porqué). Jürgen elige en el artifact.

## Lección

Para capturar Yala Dev hay que compilar con `-configuration Debug-Dev`. Con `-configuration Debug` el esquema «Yala Dev»
compila la app de producción (`com.jurgenschmidt.yala`), que no responde a los argumentos de prueba de Yala Dev: costó
un build completo de más de 20 min. Se comprueba antes de instalar con `PlistBuddy -c "Print CFBundleIdentifier"`.
