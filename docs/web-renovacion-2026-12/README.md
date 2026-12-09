# Renovar yala-app.pe: propuestas por sección (4-dic-2026)

Propuestas para que Jürgen elija, sección por sección. Cuando se escribieron, nada estaba construido.

> **Desde el 4-dic por la tarde hay un rediseño construido sobre las elecciones de Jürgen**, en la rama
> `encargo/2026-12-04-web-rediseno-con-preview` y en un preview. No está en producción. Lo que se decidió al
> construir está en estos documentos de esta misma carpeta:
>
> - [`direccion-de-diseno.md`](direccion-de-diseno.md): referencias, reglas contra el «look de IA» y lo que no se hizo.
> - [`idiomas.md`](idiomas.md): por qué español e inglés, y el interruptor a seis.
> - [`tutoriales.md`](tutoriales.md): qué guías de la app van a la web, las guías nuevas y sus guiones.
> - [`video-fuente/`](video-fuente/): guiones de captura y fuente de las guías.
>
> Lo que sigue es el documento original de propuestas.

- **La página:** [`index.html`](index.html) (ábrela en un navegador) y su copia pública en
  <https://claude.ai/artifact/Pvow3QERtqhX4W27JqSCiV>, donde Jürgen marca su elección por sección.
- **Capturas de hoy:** [`capturas/`](capturas/), de la web levantada en local sobre `origin/2.3.1` (igual a `1.0` y `2.4` en `Web/`),
  en escritorio y teléfono, oscuro y claro.
- **Maquetas en PNG:** [`maquetas-png/`](maquetas-png/), una por alternativa, a 1040 px y en tema oscuro. El claro se ve en la página.
- **Fuente:** [`fuente/`](fuente/). `python3 generar.py` reescribe `index.html`. Las maquetas viven en `contenido_a.py` y `contenido_b.py`.

## Qué dice hoy la web (medido)

| Cuenta bien | Sobra | Falta | Promete de más o está roto |
|---|---|---|---|
| «Ya la hiciste.» y la demo del hero | Tres cifras de una captura de ejemplo | La Bandeja, el correo del banco y Apple Pay | «Reportes avanzados» en Pro: `v3ProDesc`, `faq7A` y `supportTopic4Text` |
| «A fin de mes, un número» | «Por qué existe Yala» como bloque entero | Tu IA (Claude, ChatGPT o Grok), gratis | «Funciones nuevas antes que nadie» (`v3ProDesc`) |
| El ejemplo de deudas simplificadas | Dos listas de dudas distintas | Compartido con una persona y dividir una boleta | «Respuesta rápida» y «Soporte personalizado» en la ayuda |
| Privacidad en frases cortas | Textos viejos que ya no se pintan | «Solo gastos», importar sin duplicar | La demo del hero enseña Yala IA, que es Pro |
| La invitación distingue persona y grupo | | Decir que Compartido es gratis | La ayuda no se lee en tema claro |

Corrige al ticket `2026-11-20-web-promete-beneficios-pro-que-la-app-no-tiene`: las claves `pricingPro4`, `pricingPro5` y `pricingPro6`
no se pintan en ninguna página. Lo que sí se ve son las tres claves de arriba.

## Las 13 secciones y la alternativa recomendada

| Sección | Recomendada | Alternativas |
|---|---|---|
| El hilo de la portada | A · Llega solo, comparte, entiende | B · Tres verbos · C · Elige tu camino |
| Hero y primera pantalla | A · Se anota solo | B · La demo, pero del plan gratis · C · Con quien sea |
| Funciones | A · Tablero de funciones | B · Gratis y Pro, lado a lado · C · Un día con Yala |
| Yala IA y Conecta tu IA | A · Dos puertas | B · Tu IA primero · C · El panel de hoy más una franja |
| Compartido (hoy «Grupos») | A · Tres maneras de compartir | B · Divide esta boleta · C · La sección de hoy, con la puerta de entrada |
| La Bandeja y el correo del banco | A · Todo llega a un solo lugar | B · Reenvía y listo · C · La misma compra, una sola vez |
| Precios | A · Las ocho puertas | B · Tabla línea por línea · C · Como hoy, corregido |
| Privacidad y confianza | A · Tú eliges dónde viven | B · Qué sale del teléfono, y cuándo · C · Las frases de hoy, al día |
| Dudas y ayuda | A · Ayuda por temas (tras los arreglos de C) | B · Ayuda con los clips de la app · C · Solo los arreglos |
| Navegación y pie | A · Las palabras de la app | B · Menú mínimo, pie grande · C · Menú de funciones desplegable |
| Página de invitación | A · Qué te espera (con el QR de B) | B · Un solo botón · C · Con tu saldo real |
| Páginas por función | A · Once páginas con imagen | B · Cuatro guías largas · C · Seis más dos |
| Yala en el navegador y el cierre | A · Franja de Yala web y cierre firmado | B · Como hoy |

## Orden sugerido

1. **Arreglos que pueden salir ya** (pequeño): quitar las promesas de Pro de más, arreglar la ayuda en claro, «Compartido» por «Grupos», frases de privacidad al día.
2. **Portada, primera mitad** (mediano a grande): hilo, hero, Bandeja, Compartido y menú. Piden capturas nuevas del simulador.
3. **Portada, segunda mitad** (mediano): funciones, IA, precios, privacidad y cierre.
4. **Ayuda e invitación** (mediano).
5. **Páginas por función** (mediano a grande): plantilla con imagen y cinco páginas nuevas, en español e inglés.
6. **Para después** (grande): la boleta viva, los clips de la app en la web y encender la franja de Yala web con la 2.4.

## Qué se comprobó en el código antes de afirmarlo

Medido en `2.3.1` el 4-dic: la pestaña «Compartido» con Grupos y Personas, invitar a una persona y dividir una boleta sin crear
grupo, saldar todo o una parte, traer un grupo de Splitwise o Tricount; el correo del banco gratis y sin cupo
(`auto+…@yalainbox.com`, con la cuenta en la nube); los atajos de Apple Pay y de avisos del banco; las fuentes de la Bandeja;
«Tu IA» gratis con Claude, ChatGPT o Grok; «Solo gastos»; duplicados al reimportar; 12 guías con 38 clips; 16 idiomas en la app;
las ocho puertas de `FeatureGateService.ProFeature`; 4 cuentas y 3 presupuestos en el plan gratis; 5 notas de voz y 5 fotos de prueba.

Sin medir desde el repo: que S/ 12.90 al mes y S/ 99.90 al año sigan siendo los precios de la App Store en Perú (el `.storekit`
de pruebas está en dólares). Emparejar y sugerir en la Bandeja figura en el plan de la 2.3.1: la web lo anuncia cuando esa versión esté publicada.
Yala en el navegador llega con la 2.4.

## Lo que decide Jürgen

Su elección por sección queda en la página del artifact. Además, estas preguntas no las toma ninguna propuesta:

- Si «funciones nuevas antes que nadie» y «soporte prioritario» son promesas reales o se quitan.
- Si los arreglos del lote 1 salen como arreglo urgente sobre la rama publicada.
- Si el menú dice «Compartido» y si la web nombra a Splitwise, Tricount, Claude, ChatGPT y Grok.
- Si la tabla «qué sale del teléfono» debe vivir dentro de la Política de Privacidad (cambio legal).
- Si la invitación puede enseñar importes reales (la recomendación es que no).
- Si las páginas por función se abren a más idiomas que español e inglés.
- Cuándo se anuncia Yala en el navegador y cuándo que la Bandeja une la misma compra.
