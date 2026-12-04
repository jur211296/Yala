// Comportamiento del sitio (rediseño de diciembre de 2026). Vanilla, sin librerías.
// Todo es mejora progresiva: sin JavaScript la página se lee entera, en tema oscuro y con las variantes oscuras.

const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
const isLight = () => document.body.classList.contains('light');
const themeName = () => (isLight() ? 'light' : 'dark');

/* ---------- Tema: lo elige la persona en el pie; los medios lo siguen ---------- */
function paintTheme() {
  document.querySelectorAll<HTMLButtonElement>('[data-theme-set]').forEach((b) => {
    b.setAttribute('aria-pressed', String(b.dataset.themeSet === themeName()));
  });
  document.querySelectorAll<HTMLImageElement>('img[data-media]').forEach((img) => {
    const src = `${img.dataset.media}${themeName()}.${img.dataset.ext ?? 'webp'}`;
    if (img.getAttribute('src') !== src) img.src = src;
  });
  document.querySelectorAll<HTMLVideoElement>('video[data-media]').forEach((v) => {
    v.poster = `${v.dataset.media}${themeName()}-poster.webp`;
    if (v.dataset.loaded) loadVideo(v, true);
  });
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', isLight() ? '#F6F6F8' : '#0F172A');
}

document.querySelectorAll<HTMLButtonElement>('[data-theme-set]').forEach((b) => {
  b.addEventListener('click', () => {
    const light = b.dataset.themeSet === 'light';
    document.body.classList.toggle('light', light);
    try { localStorage.setItem('theme', light ? 'light' : 'dark'); } catch { /* sin almacenamiento: vale para esta visita */ }
    paintTheme();
  });
});

/* ---------- Idioma: elegirlo a mano gana al idioma del navegador ---------- */
document.querySelectorAll<HTMLAnchorElement>('a[data-lang]').forEach((a) => {
  a.addEventListener('click', () => {
    document.cookie = `lang=${a.dataset.lang}; path=/; max-age=31536000; SameSite=Lax`;
  });
});

/* ---------- Cabecera y menú de móvil ---------- */
const header = document.querySelector<HTMLElement>('[data-header]');
const onScroll = () => header?.classList.toggle('is-stuck', window.scrollY > 8);
window.addEventListener('scroll', onScroll, { passive: true });
onScroll();

const menuBtn = document.querySelector<HTMLButtonElement>('[data-menu-btn]');
const menu = document.querySelector<HTMLElement>('[data-menu]');
function setMenu(open: boolean) {
  if (!menu || !menuBtn) return;
  menu.hidden = !open;
  menuBtn.setAttribute('aria-expanded', String(open));
  document.documentElement.style.overflow = open ? 'hidden' : '';
}
menuBtn?.addEventListener('click', () => setMenu(menu?.hidden ?? false));
document.querySelectorAll('[data-menu-link]').forEach((a) => a.addEventListener('click', () => setMenu(false)));
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape' && menu && !menu.hidden) { setMenu(false); menuBtn?.focus(); }
});

/* ---------- Video: mudo. Solo corre cuando se ve, y se puede pausar siempre ---------- */
function loadVideo(v: HTMLVideoElement, force = false) {
  if (v.dataset.loaded === themeName() && !force) return;
  const wasPlaying = !v.paused;
  const base = `${v.dataset.media}${themeName()}`;
  v.innerHTML = `<source src="${base}.webm" type="video/webm"><source src="${base}.mp4" type="video/mp4">`;
  v.dataset.loaded = themeName();
  v.load();
  if (wasPlaying) void v.play().catch(() => {});
}

function setVideoBtn(wrap: Element, paused: boolean) {
  const btn = wrap.querySelector<HTMLButtonElement>('.y-video-btn');
  if (!btn) return;
  btn.setAttribute('aria-pressed', String(paused));
  btn.setAttribute('aria-label', (paused ? btn.dataset.play : btn.dataset.pause) ?? '');
}

document.querySelectorAll<HTMLElement>('[data-video]').forEach((wrap) => {
  const v = wrap.querySelector<HTMLVideoElement>('video[data-media]');
  if (!v) return;
  // La persona manda: si pausó, no vuelve a arrancar solo. Con reducción de movimiento empieza pausado.
  let userPaused = reduceMotion.matches;
  setVideoBtn(wrap, true);

  wrap.querySelector('.y-video-btn')?.addEventListener('click', () => {
    if (v.paused) { userPaused = false; loadVideo(v); void v.play().catch(() => {}); }
    else { userPaused = true; v.pause(); }
  });
  v.addEventListener('play', () => setVideoBtn(wrap, false));
  v.addEventListener('pause', () => setVideoBtn(wrap, true));

  if (!('IntersectionObserver' in window)) return;
  new IntersectionObserver((entries) => {
    for (const e of entries) {
      if (e.isIntersecting && e.intersectionRatio >= 0.5) {
        if (!userPaused) { loadVideo(v); void v.play().catch(() => {}); }
      } else if (!v.paused) {
        v.pause();
      }
    }
  }, { threshold: [0, 0.5] }).observe(wrap);
});

/* ---------- CTA fijo en móvil: aparece cuando el botón del hero ya no se ve ---------- */
const sticky = document.querySelector<HTMLElement>('[data-sticky]');
if (sticky) {
  const after = sticky.dataset.after ? document.querySelector(sticky.dataset.after) : null;
  if (after && 'IntersectionObserver' in window) {
    new IntersectionObserver((entries) => {
      sticky.hidden = entries.some((e) => e.isIntersecting) || window.scrollY < 200;
    }).observe(after);
  } else {
    sticky.hidden = false;
  }
}

/* ---------- Bandeja: seis caminos, un borrador de ejemplo por camino ---------- */
const origins = document.querySelector<HTMLElement>('[data-origins]');
if (origins) {
  const buttons = Array.from(origins.querySelectorAll<HTMLButtonElement>('[data-origin]'));
  const rec = document.querySelector<HTMLElement>('[data-arrive-rec]');
  const set = (name: string, text: string) => { const el = document.querySelector(`[data-arrive="${name}"]`); if (el) el.textContent = text; };
  const show = (btn: HTMLButtonElement) => {
    buttons.forEach((b) => b.setAttribute('aria-pressed', String(b === btn)));
    set('title', btn.dataset.title ?? '');
    set('meta', btn.dataset.meta ?? '');
    set('amount', btn.dataset.amount ?? '');
    set('note', btn.dataset.note ?? '');
    set('plan', btn.dataset.plan ?? '');
    set('name', `: ${btn.dataset.name ?? ''}`);
    document.querySelector<HTMLAnchorElement>('[data-arrive-guide]')?.setAttribute('href', btn.dataset.guide ?? '#');
    const src = document.querySelector('[data-arrive="sources"]');
    if (src) {
      src.replaceChildren(...(btn.dataset.sources ?? '').split('|').filter(Boolean).map((s) => {
        const span = document.createElement('span'); span.className = 'y-rec-src'; span.textContent = s; return span;
      }));
    }
    if (rec) { rec.classList.remove('is-in'); void rec.offsetWidth; rec.classList.add('is-in'); }
  };
  buttons.forEach((b) => b.addEventListener('click', () => show(b)));
}

/* ---------- Compartido: tres maneras en un escenario. Avanza sola, con pausa ---------- */
document.querySelectorAll<HTMLElement>('[data-tabs]').forEach((root) => {
  const tabs = Array.from(root.querySelectorAll<HTMLButtonElement>('[role="tab"]'));
  const panels = tabs.map((t) => document.getElementById(t.getAttribute('aria-controls') ?? ''));
  const pauseBtn = root.querySelector<HTMLButtonElement>('[data-tabs-pause]');
  let index = 0;
  let timer: number | undefined;
  let stopped = reduceMotion.matches;

  const select = (i: number, focus = false) => {
    index = (i + tabs.length) % tabs.length;
    tabs.forEach((t, k) => {
      t.setAttribute('aria-selected', String(k === index));
      t.tabIndex = k === index ? 0 : -1;
      const p = panels[k];
      if (p) p.hidden = k !== index;
    });
    if (focus) tabs[index].focus();
  };
  const paintPause = () => {
    if (!pauseBtn) return;
    pauseBtn.setAttribute('aria-pressed', String(stopped));
    pauseBtn.setAttribute('aria-label', (stopped ? pauseBtn.dataset.play : pauseBtn.dataset.pause) ?? '');
  };
  const stop = () => { stopped = true; window.clearInterval(timer); timer = undefined; paintPause(); };
  const start = () => {
    if (reduceMotion.matches) return;
    stopped = false; window.clearInterval(timer);
    timer = window.setInterval(() => { if (!document.hidden) select(index + 1); }, 9000);
    paintPause();
  };

  tabs.forEach((t, k) => {
    t.addEventListener('click', () => { stop(); select(k); });
    t.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight') { e.preventDefault(); stop(); select(index + 1, true); }
      if (e.key === 'ArrowLeft') { e.preventDefault(); stop(); select(index - 1, true); }
      if (e.key === 'Home') { e.preventDefault(); stop(); select(0, true); }
      if (e.key === 'End') { e.preventDefault(); stop(); select(tabs.length - 1, true); }
    });
  });
  pauseBtn?.addEventListener('click', () => (stopped ? start() : stop()));
  // Tocar o enfocar el escenario detiene el cambio: nadie pierde lo que estaba mirando.
  panels.forEach((p) => {
    p?.addEventListener('pointerdown', stop);
    p?.addEventListener('focusin', stop);
  });

  select(0);
  paintPause();
  // Solo rota mientras se ve.
  if (!reduceMotion.matches && 'IntersectionObserver' in window) {
    let auto = true;
    new IntersectionObserver((entries) => {
      const visible = entries.some((e) => e.isIntersecting);
      if (visible && auto && !timer) start();
      if (!visible && timer) { window.clearInterval(timer); timer = undefined; }
    }, { threshold: 0.35 }).observe(root);
    pauseBtn?.addEventListener('click', () => { auto = !stopped; });
    tabs.forEach((t) => t.addEventListener('click', () => { auto = false; }));
    panels.forEach((p) => p?.addEventListener('pointerdown', () => { auto = false; }));
  }
});

/* ---------- La boleta: quién consumió qué, y cuánto pone cada uno ---------- */
const bill = document.querySelector<HTMLElement>('[data-bill]');
if (bill) {
  const people: string[] = JSON.parse(bill.dataset.people ?? '[]');
  const cur = bill.dataset.currency ?? '';
  const money = (n: number) => `${cur}${cur.length > 1 ? ' ' : ''}${n.toFixed(2)}`;
  const lines = Array.from(bill.querySelectorAll<HTMLElement>('[data-line]'));
  const recalc = () => {
    const share = people.map(() => 0);
    lines.forEach((line) => {
      const amount = Number(line.dataset.amount);
      const on = Array.from(line.querySelectorAll<HTMLButtonElement>('[data-person][aria-pressed="true"]')).map((b) => Number(b.dataset.person));
      on.forEach((i) => { share[i] += amount / on.length; });
    });
    share.forEach((s, i) => {
      const el = bill.querySelector(`[data-share="${i}"]`);
      if (el) el.textContent = money(Math.round(s * 100) / 100);
    });
  };
  bill.querySelectorAll<HTMLButtonElement>('[data-person]').forEach((chip) => {
    chip.addEventListener('click', () => {
      const line = chip.closest('[data-line]');
      const on = line?.querySelectorAll('[data-person][aria-pressed="true"]').length ?? 0;
      const pressed = chip.getAttribute('aria-pressed') === 'true';
      if (pressed && on <= 1) return; // una línea siempre es de alguien
      chip.setAttribute('aria-pressed', String(!pressed));
      recalc();
    });
  });
  recalc();
}

/* ---------- Ayuda: el buscador filtra las dudas ---------- */
const search = document.querySelector<HTMLInputElement>('[data-faq-search]');
if (search) {
  const items = Array.from(document.querySelectorAll<HTMLElement>('[data-faq-item]'));
  const empty = document.querySelector<HTMLElement>('[data-faq-empty]');
  const count = document.querySelector<HTMLElement>('[data-faq-count]');
  const norm = (s: string) => s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
  search.addEventListener('input', () => {
    const q = norm(search.value.trim());
    let shown = 0;
    items.forEach((it) => {
      const hit = !q || norm(it.textContent ?? '').includes(q);
      it.hidden = !hit;
      if (hit) shown += 1;
    });
    document.querySelectorAll<HTMLElement>('[data-faq-group]').forEach((g) => {
      g.hidden = !g.querySelector('[data-faq-item]:not([hidden])');
    });
    if (empty) empty.hidden = shown > 0;
    if (count) count.textContent = q ? String(shown) : '';
  });
}

paintTheme();
