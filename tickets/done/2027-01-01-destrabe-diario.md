---
id: 2027-01-01-destrabe-diario
status: done
priority: medium
area: "ci, tests, web"
created: 2027-01-01
updated: 2027-01-01
source: encargo 2027-01-01-destrabe-diario-2027-01-01 (rutina del destrabe diario de noche, YAL-971)
---

# Destrabe diario del 1-ene: dos pruebas tenían frenados cuatro PR, y el quinto ya estaba dentro

## Qué cambia para quien usa la app

Nada: solo cambian dos pruebas. Lo que lleguen a traer los PR lo cuenta cada uno.

## Por PR

| PR | Qué es | Rojo | Qué se hizo |
|---|---|---|---|
| [#1861](https://github.com/jur211296/Yala/pull/1861) | Sumar y restar en el monto y favorito deslizando, en el iPhone | Causa 1 | Rama al día con 2.4 y los dos arreglos |
| [#1856](https://github.com/jur211296/Yala/pull/1856) | Dividir una boleta sin foto, en el iPhone | Causa 1 | Rama al día con 2.4 y los dos arreglos |
| [#1844](https://github.com/jur211296/Yala/pull/1844) | Grupos en la web: configurar, administrar e invitar | Causas 1 y 2 | Rama al día con 2.4 y los dos arreglos |
| [#1865](https://github.com/jur211296/Yala/pull/1865) | Devoluciones y «Mi parte» por chat | Causa 1. No fue un runner caído | Rama al día con 2.4 y los dos arreglos |
| [#1828](https://github.com/jur211296/Yala/pull/1828) | Perfil, temas, letra y nombres de Ajustes en la web | Conflicto en diez ficheros | Rebasado: solo le queda su encargo |

En los cuatro primeros no se tocó su código. Cómo terminó su CI se mira en cada PR: este cierre no lo esperó.

## Causa 1: los montos previstos de Presupuestos (YAL-957)

`PresupuestosPorTramosTests.prediccion_igualQueDeUnaVez` comparaba con igualdad exacta dos sumas hechas en distinto orden. Era la única prueba
unitaria en rojo de los cuatro PR, y cayó en las tres vueltas que da el CI. Ahora los importes se comparan con 0,005 de tolerancia y lo demás
con igualdad. Pasa 10 de 10.

## Causa 2: la fecha en el detalle de la Bandeja web (YAL-963)

No había una espera colgada ni tenía que ver el `57014` del log, que es un error simulado por otra prueba. La prueba cargaba la pantalla del detalle,
con todo lo que importa, dentro de sus 5 segundos: 3,4 s en la Mini y más de 5 s en el CI. La carga pasa a `beforeAll`, con tope propio de 60 s, y la
prueba comprueba lo mismo. Pasa 10 de 10.

## #1828 ya estaba en 2.4

[#1832](https://github.com/jur211296/Yala/pull/1832) se montó encima de #1828 y lo incluía entero; al entrar, el 1-ene a las 13:02 (Lima), entró también
su código. Por eso chocaban las mismas líneas. En los 29 bloques, el lado de 2.4 contenía todo lo de #1828 salvo los conteos viejos. El merge y el
rebase dan el mismo árbol: 2.4 más un fichero. La punta anterior de la rama era `1423c1bd54`.

Su SQL (`web9_31_paridad_apariencia.sql`) ya está en 2.4 y hay que aplicarlo antes de desplegar la web.

## No se tocó

#1695, que espera un inicio de sesión a mano.
