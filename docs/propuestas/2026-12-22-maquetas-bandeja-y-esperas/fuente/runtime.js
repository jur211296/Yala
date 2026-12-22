// Sustituto mínimo del motor de Design para abrir la copia local (index.html) sin conexión. Solo cubre lo que usan
// estas maquetas: {{huecos}}, sc-if, sc-for, dc-import, eventos y ref. En claude.ai manda el motor del propio Design.
(() => {
  const FUENTES = window.__FUENTES || {};
  const val = (s, r) => r.trim().split('.').reduce((o, k) => (o == null ? o : o[k]), s);
  const hueco = (t, s) => { const m = t.match(/^\s*\{\{([^}]+)\}\}\s*$/); if (m) { const k = m[1].trim(); return k === 'true' ? true : k === 'false' ? false : /^-?[\d.]+$/.test(k) ? +k : val(s, k); } return t.replace(/\{\{([^}]+)\}\}/g, (_, k) => { const v = val(s, k); return v == null ? '' : v; }); };
  const cam = (n) => n.replace(/-([a-z])/g, (_, c) => c.toUpperCase());
  class DCLogic { constructor(p) { this.props = p || {}; this.state = {}; } setState(x) { const n = typeof x === 'function' ? x(this.state, this.props) : x; this.state = { ...this.state, ...n }; this.__pinta && this.__pinta(); } forceUpdate() { this.__pinta && this.__pinta(); } }
  window.DCLogic = DCLogic;
  const lee = (txt) => { const d = new DOMParser().parseFromString(txt, 'text/html'); const x = d.querySelector('x-dc'); const h = x.querySelector('helmet'); if (h) h.remove(); return { x, h, js: d.querySelector('[data-dc-script]').textContent }; };
  const cache = {};
  const clase = (n) => cache[n] || (cache[n] = (() => { const f = lee(FUENTES[n]); return { x: f.x, C: new Function('DCLogic', f.js + '\nreturn Component;')(DCLogic) }; })());
  function hijos(nodos, s, out) { for (const n of nodos) uno(n, s, out); return out; }
  function uno(n, s, out) {
    if (n.nodeType === 3) { out.push(document.createTextNode(String(hueco(n.data, s) ?? ''))); return; }
    if (n.nodeType !== 1) return; const tag = n.localName;
    if (tag === 'sc-if') { if (hueco(n.getAttribute('value'), s)) hijos(n.childNodes, s, out); return; }
    if (tag === 'sc-for') { const a = n.getAttribute('as'); (hueco(n.getAttribute('list'), s) || []).forEach((v, i) => hijos(n.childNodes, { ...s, [a]: v, $index: i }, out)); return; }
    if (tag === 'dc-import') { const e = document.createElement('span'); e.style.display = 'contents'; const p = {}; for (const a of n.attributes) if (a.name !== 'name' && !a.name.startsWith('hint')) p[cam(a.name)] = hueco(a.value, s); e.__dc = { n: n.getAttribute('name'), p }; out.push(e); return; }
    const e = document.createElementNS(n.namespaceURI, tag);
    for (const a of n.attributes) { if (a.name.startsWith('hint')) continue; const v = a.value.includes('{{') ? hueco(a.value, s) : a.value; if (/^on[a-z]/i.test(a.name)) { (e.__ev = e.__ev || {})[a.name.slice(2).toLowerCase()] = v; continue; } if (a.name === 'ref') { e.__ref = v; continue; } if (a.name === 'style' && v && typeof v === 'object') { Object.assign(e.style, v); continue; } if (v === false || v == null) continue; e.setAttribute(a.name, v === true ? '' : v); }
    for (const c of hijos(n.childNodes, s, [])) e.appendChild(c); out.push(e);
  }
  function monta(e) { if (e.__ev) for (const k in e.__ev) e.addEventListener(k, (x) => e.__ev[k] && e.__ev[k](x)); if (e.__ref) e.__ref(e); if (e.__dc) { const { x, C } = clase(e.__dc.n); arranca(e, x, C, e.__dc.p); } else for (const c of [...e.childNodes]) if (c.nodeType === 1) monta(c); }
  function cose(p, nuevos) {
    const v = [...p.childNodes];
    nuevos.forEach((n, i) => { const a = v[i]; if (!a) { p.appendChild(n); if (n.nodeType === 1) monta(n); return; } if (a.nodeType !== n.nodeType || a.nodeName !== n.nodeName || !!a.__dc !== !!n.__dc || (a.__dc && a.__dc.n !== n.__dc.n)) { suelta(a); p.replaceChild(n, a); if (n.nodeType === 1) monta(n); return; } if (n.nodeType === 3) { if (a.data !== n.data) a.data = n.data; return; } if (n.__dc) { a.__dc = n.__dc; a.__c.__nuevas(n.__dc.p); return; } for (const t of [...a.attributes]) if (!n.hasAttribute(t.name)) a.removeAttribute(t.name); for (const t of n.attributes) if (a.getAttribute(t.name) !== t.value) a.setAttribute(t.name, t.value); if (n.__ev) a.__ev = n.__ev; cose(a, [...n.childNodes]); });
    for (let i = nuevos.length; i < v.length; i++) { suelta(v[i]); v[i].remove(); }
  }
  function suelta(e) { if (e.nodeType !== 1) return; if (e.__c && e.__c.componentWillUnmount) e.__c.componentWillUnmount(); [...e.childNodes].forEach(suelta); }
  function arranca(e, x, C, p) {
    const c = new C(p); c.props = p; e.__c = c; const saca = () => hijos(x.childNodes, c.renderVals(), []); cose(e, saca());
    c.__pinta = () => { const ps = c.props; cose(e, saca()); c.componentDidUpdate && c.componentDidUpdate(ps, c.state); };
    c.__nuevas = (n) => { const a = c.props; c.props = n; cose(e, saca()); c.componentDidUpdate && c.componentDidUpdate(a, c.state); };
    c.componentDidMount && c.componentDidMount();
  }
  window.__abre = (n) => { const f = lee(FUENTES[n]); if (f.h) document.head.insertAdjacentHTML('beforeend', f.h.innerHTML); const r = document.createElement('div'); document.body.appendChild(r); const { x, C } = clase(n); arranca(r, x, C, {}); };
})();
