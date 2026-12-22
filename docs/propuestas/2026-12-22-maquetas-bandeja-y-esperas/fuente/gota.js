// La Gota de Yala: copia de MascotaDibujo.swift, MascotaPose.swift y MascotaEstado.swift (rama 2.4, 22-dic-2026).
// Mismo lienzo de 200 × 200, mismas coordenadas y mismos fotogramas clave. Lo único nuevo es «dormido» (la cara ya
// existe en MascotaCara y ningún estado la usa) con sus «z», y el ritmo «recibe» (el saltito al caer cada ficha).
class Component extends DCLogic {
  constructor(props) { super(props); this.el = null; this.lienzo = (e) => { if (e) this.el = e; }; }
  componentDidMount() {
    this.t0 = performance.now(); this.vivo = true;
    this.quieto = window.matchMedia ? window.matchMedia('(prefers-reduced-motion: reduce)') : { matches: false };
    const paso = () => { if (!this.vivo) return; const n = performance.now(); if (!this.ult || n - this.ult > 32) { this.ult = n; this.pinta(n); } this.raf = requestAnimationFrame(paso); };
    paso();
  }
  componentDidUpdate(antes) { if (antes && antes.clave !== this.props.clave) this.t0 = performance.now(); if (antes && antes.estado !== this.props.estado) this.cambio = performance.now(); }
  componentWillUnmount() { this.vivo = false; cancelAnimationFrame(this.raf); }

  // MARK: Pose
  frac(t, p) { const r = (t % p) / p; return r < 0 ? r + 1 : r; }
  suave(f) { return (1 - Math.cos(f * 2 * Math.PI)) / 2; }
  vaiven(t, p, g) { return -g + 2 * g * this.suave(this.frac(t, p)); }
  ip(f, k) { if (f <= k[0][0]) return k[0][1]; for (let i = 1; i < k.length; i++) { const [a, v] = k[i - 1], [b, w] = k[i]; if (f <= b) { const u = b > a ? (f - a) / (b - a) : 1, s = u * u * (3 - 2 * u); return v + (w - v) * s; } } return k[k.length - 1][1]; }
  base() { return { y: 0, sx: 1, sy: 1, g: 0, cx: 1, cy: 1, ojos: 1, cara: 1, oe: 1, oo: 1, og: 0, pY: [0, 0, 0], pO: [1, 1, 1], de: 1, dg: 0, dO: 1, zz: 0.35 }; }
  saltito(p, u, alto) {
    p.y = this.ip(u, [[0, 0], [.15, 0], [.35, -alto], [.55, 0], [1, 0]]);
    p.sx = this.ip(u, [[0, 1], [.15, 1.08], [.35, .95], [.55, 1.06], [.7, 1], [1, 1]]);
    p.sy = this.ip(u, [[0, 1], [.15, .9], [.35, 1.06], [.55, .93], [.7, 1], [1, 1]]);
  }
  respira(p, t, per) { const r = this.suave(this.frac(t, per)); p.cx = 1 + .025 * r; p.cy = 1 - .035 * r; }
  pose(e, t, ritmo) {
    const p = this.base();
    if (ritmo === 'quieta') return p;
    if (ritmo === 'saludo') { if (t < 1.4) this.saltito(p, t / 1.4, 18); return p; }
    if (ritmo === 'viva') { this.respira(p, t, 3.6); p.ojos = this.ip(this.frac(t, 4), [[0, 1], [.93, 1], [.96, .1], [1, 1]]); const s = t % 12; if (s < 1.4) this.saltito(p, s / 1.4, 16); return p; }
    if (ritmo === 'recibe') { // una ficha cada 0,55 s a partir de 0,9 s, en ciclos de 8 s
      this.respira(p, t, 3.6); const s = t % 8;
      for (let i = 0; i < 6; i++) { const u = (s - (.82 + i * .55)) / .42; if (u >= 0 && u < 1) { p.sx = 1 + .05 * Math.sin(u * Math.PI); p.sy = 1 - .06 * Math.sin(u * Math.PI); } }
      const f = (s - 4.35) / 1.4; if (f >= 0 && f < 1) this.saltito(p, f, 20);
      p.ojos = this.ip(this.frac(t, 4.4), [[0, 1], [.93, 1], [.96, .1], [1, 1]]); p.contenta = s > .8 && s < 6.2; return p;
    }
    const f = this.frac(t, 4.8);
    p.ojos = this.ip(this.frac(t, 4.4), [[0, 1], [.93, 1], [.96, .1], [1, 1]]);
    const alterna = !['reposo', 'cuentaSinTomarPartido', 'pensando', 'dormido'].includes(e);
    if (alterna) p.cara = this.ip(f, [[0, 0], [.13, 0], [.15, 1], [.84, 1], [.86, 0], [1, 0]]);
    const aparece = () => { p.oo = this.ip(f, [[0, 0], [.16, 0], [.26, 1], [.74, 1], [.84, 0], [1, 0]]); p.oe = this.ip(f, [[0, .3], [.16, .3], [.26, 1.12], [.32, 1], [.74, 1], [.84, .6], [1, .6]]); };
    const inclina = (g) => { p.g = g * this.ip(f, [[0, 0], [.14, 0], [.24, 1], [.78, 1], [.88, 0], [1, 0]]); };
    const destella = () => { const r = this.suave(this.frac(t, 2.4)); p.de = .7 + .4 * r; p.dg = 20 * r; p.dO = .6 + .4 * r; };
    if (e === 'reposo') this.respira(p, t, 3.6);
    else if (e === 'dormido') { this.respira(p, t, 4.8); p.zz = this.frac(t, 3.2); }
    else if (e === 'bienvenida' || e === 'loHizo') {
      p.y = this.ip(f, [[0, 0], [.17, 0], [.26, -24], [.34, 0], [1, 0]]);
      p.sx = this.ip(f, [[0, 1], [.12, 1], [.17, 1.08], [.26, .95], [.34, 1.06], [.4, 1], [1, 1]]);
      p.sy = this.ip(f, [[0, 1], [.12, 1], [.17, .9], [.26, 1.06], [.34, .93], [.4, 1], [1, 1]]);
      p.g = this.ip(f, [[0, 0], [.4, 0], [.48, -7], [.57, 6], [.65, -3], [.72, 0], [1, 0]]); aparece();
    } else if (e === 'ayuda' || e === 'invita') { inclina(7); aparece(); }
    else if (e === 'propone') { inclina(7); aparece(); destella(); }
    else if (e === 'sincronizando') { p.g = this.vaiven(t, 2.6, 3); p.og = this.frac(t, 1.6) * 360; }
    else if (e === 'pensando') {
      p.g = this.vaiven(t, 2.6, 3);
      for (let i = 0; i < 3; i++) { const q = this.frac(t - i * .15, 1.2); p.pY[i] = this.ip(q, [[0, 0], [.3, -5], [.6, 0], [1, 0]]); p.pO[i] = this.ip(q, [[0, .45], [.3, 1], [.6, .45], [1, .45]]); }
      destella();
    } else if (e === 'cuentaSinTomarPartido') p.og = this.vaiven(t, 3.6, 4);
    return p;
  }

  // MARK: Dibujo
  pinta(ahora) {
    const el = this.el; if (!el) return;
    const lado = +(this.props.lado ?? 96), estado = this.props.estado ?? 'reposo';
    const px = Math.min(720, Math.round(lado * 4)); if (el.width !== px) { el.width = px; el.height = px; }
    const c = el.getContext('2d'); c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, px, px); c.scale(px / 200, px / 200);
    const rit = this.quieto.matches ? 'quieta' : (this.props.ritmo ?? 'estado');
    // Los estados con objeto (la balanza, el papel) arrancan con el objeto a la vista: en la espera cada paso dura poco.
    const desde = rit === 'estado' && this.props.directo ? (this.cambio ?? this.t0) - 700 : this.t0;
    const p = this.pose(estado, (ahora - desde) / 1000, rit);
    const elip = (x, y, a, b) => { c.beginPath(); c.ellipse(x, y, a, b, 0, 0, 7); };
    if (this.props.sombra !== false) { c.fillStyle = 'rgba(0,0,0,.16)'; elip(100, 190, 44, 5.5); c.fill(); }
    c.save(); c.translate(100, 200 + p.y); c.scale(p.sx, p.sy); c.rotate(p.g * Math.PI / 180); c.translate(-100, -200);
    c.save(); c.translate(100, 200); c.scale(p.cx, p.cy); c.translate(-100, -200); this.cuerpo(c); c.restore();
    const CARA = { reposo: 'reposo', bienvenida: 'feliz', loHizo: 'feliz', ayuda: 'curioso', propone: 'curioso', invita: 'curioso', sincronizando: 'pensando', pensando: 'pensando', cuentaSinTomarPartido: 'reposo', dormido: 'dormido' };
    let cara = this.props.cara ?? CARA[estado] ?? 'reposo'; if (p.contenta) cara = 'feliz';
    if (p.cara < 1) { c.save(); c.globalAlpha = 1 - p.cara; this.cara(c, 'reposo', p.ojos); c.restore(); }
    c.save(); c.globalAlpha = p.cara; this.cara(c, cara, p.ojos); c.restore();
    c.restore(); this.objeto(c, estado, p);
  }
  cuerpo(c) {
    const sil = () => { c.beginPath(); c.moveTo(100, 28); c.bezierCurveTo(115, 52, 158, 84, 158, 124); c.bezierCurveTo(158, 158, 132, 182, 100, 182); c.bezierCurveTo(68, 182, 42, 158, 42, 124); c.bezierCurveTo(42, 84, 85, 52, 100, 28); c.closePath(); };
    const g = c.createLinearGradient(100, 28, 100, 182); g.addColorStop(0, '#7679F3'); g.addColorStop(1, '#6063F1'); sil(); c.fillStyle = g; c.fill();
    c.save(); sil(); c.clip(); c.fillStyle = 'rgba(73,75,183,.32)'; c.beginPath(); c.ellipse(130, 178, 70, 34, 0, 0, 7); c.fill(); c.restore();
    c.lineCap = 'round'; c.strokeStyle = 'rgba(255,255,255,.5)'; c.lineWidth = 6.5; c.beginPath(); c.moveTo(60, 134); c.quadraticCurveTo(60, 112, 71, 97); c.stroke();
    c.fillStyle = '#2B2D6C'; c.beginPath(); c.roundRect(84, 78, 32, 7, 3.5); c.fill();
    c.lineWidth = 2.2; c.beginPath(); c.moveTo(86, 88.5); c.quadraticCurveTo(100, 91.5, 114, 88.5); c.stroke();
  }
  cara(c, cual, ojosY) {
    const T = { reposo: ['abierto', 'chica'], feliz: ['feliz', 'sonrisa'], curioso: ['grande', 'o', 'curioso'], pensando: ['arriba', 'lado', 'pensando'], mira: ['derecha', 'chica'], dormido: ['cerrado', 'chica'] };
    const [ojo, boca, ceja] = T[cual] || T.reposo, tinta = '#17151F', y = 134, w = 14, h = 20;
    c.strokeStyle = tinta; c.fillStyle = tinta; c.lineCap = 'round'; c.lineJoin = 'round';
    c.save(); c.translate(0, y); c.scale(1, ojosY); c.translate(0, -y);
    for (const x of [82, 118]) {
      if (ojo === 'feliz' || ojo === 'cerrado') { c.lineWidth = 4.2; c.beginPath(); if (ojo === 'feliz') { c.moveTo(x - w * .62, y + 3); c.quadraticCurveTo(x, y - h * .62, x + w * .62, y + 3); } else { c.moveTo(x - w * .6, y); c.quadraticCurveTo(x, y + h * .38, x + w * .6, y); } c.stroke(); continue; }
      let dx = 0, dy = 0; if (ojo === 'arriba') { dx = -2.5; dy = -3; } if (ojo === 'derecha') { dx = 3.5; dy = 1.5; }
      const hh = h * (ojo === 'grande' ? 1.14 : 1); c.fillStyle = tinta; c.beginPath(); c.ellipse(x + dx, y + dy, w / 2, hh / 2, 0, 0, 7); c.fill();
      c.fillStyle = 'rgba(255,255,255,.9)'; c.beginPath(); c.arc(x + dx - w * .14, y + dy - hh * .2, Math.max(1.6, w * .17), 0, 7); c.fill();
    }
    c.restore();
    if (ceja) { const q = y - 21, l = 82, r = 118; const L = ceja === 'curioso' ? [[l - 6, q + 1, l + 5, q], [r - 5, q - 5, r + 6, q - 8]] : [[l - 6, q - 4, l + 5, q - 2], [r - 5, q + 1, r + 6, q + 1]]; c.lineWidth = 3.4; c.beginPath(); for (const a of L) { c.moveTo(a[0], a[1]); c.lineTo(a[2], a[3]); } c.stroke(); }
    c.save(); c.translate(100, 156); c.lineWidth = 3.6; c.beginPath();
    if (boca === 'o') { c.fillStyle = tinta; c.ellipse(0, 2, 3.4, 4.2, 0, 0, 7); c.fill(); }
    else { if (boca === 'chica') { c.moveTo(-6, 0); c.quadraticCurveTo(0, 5, 6, 0); } if (boca === 'sonrisa') { c.moveTo(-10, -1); c.quadraticCurveTo(0, 10, 10, -1); } if (boca === 'lado') { c.moveTo(-3, 2); c.quadraticCurveTo(3, 4, 8, -1); } c.stroke(); }
    c.restore();
  }
  chispa(c, x, y, s, col) { c.save(); c.translate(x, y); c.scale(s, s); c.fillStyle = col; c.beginPath(); c.moveTo(0, -14); c.bezierCurveTo(2, -4, 4, -2, 14, 0); c.bezierCurveTo(4, 2, 2, 4, 0, 14); c.bezierCurveTo(-2, 4, -4, 2, -14, 0); c.bezierCurveTo(-4, -2, -2, -4, 0, -14); c.closePath(); c.fill(); c.restore(); }
  objeto(c, e, p) {
    const trazo = '#8A87A8', osc = this.props.fondoOscuro ? '#A9A6C4' : '#56536A';
    const papel = (x, y, w, h, r) => { c.beginPath(); c.roundRect(x, y, w, h, r); c.fillStyle = '#fff'; c.fill(); c.strokeStyle = '#D9D5EA'; c.lineWidth = 2; c.stroke(); };
    const rebota = (x, y, f) => { if (p.oo < .001) return; c.save(); c.globalAlpha = p.oo; c.translate(x, y); c.scale(p.oe, p.oe); c.translate(-x, -y); f(); c.restore(); };
    const destello = (x, y, s) => { c.save(); c.globalAlpha = p.dO; c.translate(x, y); c.rotate(p.dg * Math.PI / 180); this.chispa(c, 0, 0, s * p.de, '#F5A524'); c.restore(); };
    c.lineCap = 'round'; c.lineJoin = 'round';
    if (e === 'pensando') { for (let i = 0; i < 3; i++) { c.save(); c.globalAlpha = p.pO[i]; c.fillStyle = trazo; c.beginPath(); c.arc(152 + i * 13, 34 + p.pY[i], 5, 0, 7); c.fill(); c.restore(); } destello(40, 44, .8); }
    if (e === 'propone') { rebota(165, 34, () => { papel(140, 14, 50, 40, 8); c.strokeStyle = trazo; c.lineWidth = 3; c.beginPath(); for (const [x, y, l] of [[148, 26, 26], [148, 34, 20], [148, 42, 24]]) { c.moveTo(x, y); c.lineTo(x + l, y); } c.stroke(); }); destello(188, 14, .7); }
    if (e === 'loHizo') rebota(158, 30, () => { this.chispa(c, 166, 40, 1.3, '#F5A524'); this.chispa(c, 144, 16, .55, '#00C2CB'); });
    if (e === 'ayuda') rebota(166, 39, () => { papel(146, 20, 40, 38, 13); c.fillStyle = '#4338CA'; c.font = '700 24px ui-rounded, -apple-system, system-ui'; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillText('?', 166, 40.5); });
    if (e === 'sincronizando') { c.save(); c.translate(166, 39.5); c.rotate(p.og * Math.PI / 180); c.translate(-166, -39.5); c.strokeStyle = trazo; c.lineWidth = 4; c.beginPath(); c.arc(166, 39.5, 16, 178.2 * Math.PI / 180, 488.7 * Math.PI / 180); c.stroke(); c.beginPath(); c.moveTo(149, 51); c.lineTo(156, 52); c.lineTo(155, 45); c.stroke(); c.restore(); }
    if (e === 'cuentaSinTomarPartido') { c.save(); c.translate(166, 35); c.rotate(p.og * Math.PI / 180); c.translate(-166, -35); c.strokeStyle = osc; c.lineWidth = 3.4; c.beginPath(); c.moveTo(166, 16); c.lineTo(166, 52); c.moveTo(144, 24); c.lineTo(188, 24); c.moveTo(154, 54); c.lineTo(178, 54); c.stroke(); c.lineWidth = 2.6; c.beginPath(); for (const x of [144, 188]) { c.moveTo(x, 24); c.lineTo(x - 8, 40); c.lineTo(x + 8, 40); c.closePath(); } c.stroke(); c.restore(); }
    if (e === 'invita') rebota(165, 39, () => { papel(144, 24, 42, 30, 5); c.strokeStyle = '#6063F1'; c.lineWidth = 2.6; c.beginPath(); c.moveTo(146, 27); c.lineTo(165, 42); c.lineTo(184, 27); c.stroke(); });
    if (e === 'dormido') { c.fillStyle = this.props.fondoOscuro ? '#A5A8F8' : '#6063F1'; c.textAlign = 'center'; c.textBaseline = 'middle'; for (let i = 0; i < 2; i++) { const u = (p.zz + i * .5) % 1; c.save(); c.globalAlpha = Math.min(1, Math.sin(u * Math.PI) * 1.2); c.font = `700 ${14 + 10 * u}px ui-rounded, -apple-system, system-ui`; c.fillText('z', 148 + 22 * u + 4 * Math.sin(u * 6), 62 - 44 * u); c.restore(); } }
  }
  renderVals() { const l = +(this.props.lado ?? 96); return { lienzo: this.lienzo, caja: { width: l + 'px', height: l + 'px', display: 'block', flex: 'none' } }; }
}
