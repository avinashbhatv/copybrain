// ---------- theme ----------
const root = document.documentElement;
document.getElementById('theme').onclick = () => {
  const next = root.dataset.theme === 'dark' ? 'light' : 'dark';
  root.dataset.theme = next;
  try { localStorage.setItem('cb-theme', next); } catch (e) {}
};

// ---------- neural background ----------
(function () {
  const c = document.getElementById('neurons'), ctx = c.getContext('2d');
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  let w, h, nodes = [];
  const resize = () => {
    w = c.width = innerWidth; h = c.height = innerHeight;
    nodes = Array.from({ length: Math.min(70, Math.round(w * h / 22000)) }, () => ({
      x: Math.random() * w, y: Math.random() * h, vx: (Math.random() - .5) * .25, vy: (Math.random() - .5) * .25
    }));
  };
  let mx = -999, my = -999;
  addEventListener('mousemove', e => { mx = e.clientX; my = e.clientY; });
  addEventListener('resize', resize); resize();
  (function tick() {
    ctx.clearRect(0, 0, w, h);
    const dark = root.dataset.theme !== 'light';
    ctx.strokeStyle = dark ? 'rgba(140,150,255,' : 'rgba(80,90,200,';
    ctx.fillStyle = dark ? 'rgba(25,211,197,.8)' : 'rgba(90,70,220,.7)';
    for (const n of nodes) {
      n.x += n.vx; n.y += n.vy;
      if (n.x < 0 || n.x > w) n.vx *= -1;
      if (n.y < 0 || n.y > h) n.vy *= -1;
    }
    for (let i = 0; i < nodes.length; i++) {
      for (let j = i + 1; j < nodes.length; j++) {
        const dx = nodes[i].x - nodes[j].x, dy = nodes[i].y - nodes[j].y, d = Math.hypot(dx, dy);
        if (d < 140) { ctx.beginPath();
          ctx.strokeStyle = (dark ? 'rgba(140,150,255,' : 'rgba(80,90,200,') + (0.35 * (1 - d / 140)) + ')';
          ctx.moveTo(nodes[i].x, nodes[i].y); ctx.lineTo(nodes[j].x, nodes[j].y); ctx.stroke(); }
      }
      const md = Math.hypot(nodes[i].x - mx, nodes[i].y - my);
      if (md < 170) { ctx.beginPath(); ctx.strokeStyle = (dark ? 'rgba(25,211,197,' : 'rgba(90,70,220,') + (0.6 * (1 - md / 170)) + ')'; ctx.moveTo(nodes[i].x, nodes[i].y); ctx.lineTo(mx, my); ctx.stroke(); }
      ctx.beginPath(); ctx.arc(nodes[i].x, nodes[i].y, md < 170 ? 3 : 1.8, 0, 7); ctx.fill();
    }
    requestAnimationFrame(tick);
  })();
})();

// ---------- hero popup animation ----------
(function () {
  const typed = document.getElementById('typed'), list = document.getElementById('results');
  const scenes = [
    { q: 'mail', rows: [
      { k: 'map', ic: '→', t: 'ada@example.com', s: 'mapping · mail', sel: 1 },
      { k: '', ic: 'T', t: 'Re: standup notes — can you send the…', s: 'Mail · 2 min ago' },
      { k: '', ic: 'T', t: 'mailto:team@example.com', s: 'Safari · 1 h ago' } ] },
    { q: 'kube', rows: [
      { k: '', ic: 'T', t: 'kubectl config use-context prod-east', s: 'Terminal · snippet', sel: 1 },
      { k: '', ic: 'T', t: 'kubectl get pods -n payments -w', s: 'Terminal · pinned' },
      { k: '', ic: 'T', t: 'export KUBECONFIG=~/.kube/staging', s: 'Terminal · 3 h ago' } ] },
    { q: 'invoice', rows: [
      { k: 'img', ic: 'Aa', t: 'Invoice #4821 — Total due $1,240.00', s: 'screenshot · text found by OCR', sel: 1 },
      { k: '', ic: 'T', t: 'invoice-template-2026.docx', s: 'Finder · yesterday' } ] },
    { q: '{"a":1', rows: [
      { k: '', ic: '{ }', t: '{"user":"ada","roles":["admin"]}', s: 'press ⌥↵ → pretty · minify · base64…', sel: 1 },
      { k: '', ic: 'T', t: '{"retry":3,"timeout":30}', s: 'VS Code · 10 min ago' } ] }
  ];
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const esc = s => s.replace(/[&<>]/g, m => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[m]));
  async function run() {
    for (let i = 0; ; i = (i + 1) % scenes.length) {
      const sc = scenes[i]; typed.textContent = ''; list.innerHTML = '';
      for (const ch of sc.q) { typed.textContent += ch; await sleep(120); }
      await sleep(250);
      list.innerHTML = sc.rows.map((r, n) =>
        `<li class="${r.sel ? 'sel' : ''}" style="animation-delay:${n * 90}ms"><span class="ic ${r.k}">${esc(r.ic)}</span><div class="t">${esc(r.t)}<small>${esc(r.s)}</small></div></li>`).join('');
      await sleep(2600);
    }
  }
  run();
})();

// ---------- playground transforms ----------
(function () {
  const lines = s => s.split(/\r?\n/);
  const words = s => s.replace(/([a-z0-9])([A-Z])/g, '$1 $2').split(/[^A-Za-z0-9]+/).filter(Boolean).map(w => w.toLowerCase());
  const T = {
    'JSON pretty': s => JSON.stringify(JSON.parse(s), null, 2),
    'JSON minify': s => JSON.stringify(JSON.parse(s)),
    'JSON escape': s => JSON.stringify(s).slice(1, -1),
    'Base64': s => btoa(String.fromCharCode(...new TextEncoder().encode(s))),
    'Base64 decode': s => new TextDecoder().decode(Uint8Array.from(atob(s.trim()), c => c.charCodeAt(0))),
    'URL encode': s => encodeURIComponent(s),
    'URL decode': s => decodeURIComponent(s),
    'snake_case': s => words(s).join('_'),
    'camelCase': s => words(s).map((w, i) => i ? w[0].toUpperCase() + w.slice(1) : w).join(''),
    'Sort + unique lines': s => [...new Set(lines(s))].sort().join('\n'),
    'UPPERCASE': s => s.toUpperCase()
  };
  const src = document.getElementById('src'), out = document.getElementById('out'), which = document.getElementById('which');
  const chips = document.getElementById('chips');
  let current = 'JSON pretty';
  function apply() {
    which.textContent = current;
    try { out.value = T[current](src.value); out.style.color = ''; }
    catch (e) { out.value = 'This clip can\u2019t be transformed that way (' + current + ').'; out.style.color = '#ff6b7a'; }
    [...chips.children].forEach(b => b.classList.toggle('on', b.textContent === current));
  }
  Object.keys(T).forEach(name => {
    const b = document.createElement('button'); b.className = 'chip'; b.textContent = name;
    b.onclick = () => { current = name; apply(); }; chips.appendChild(b);
  });
  src.addEventListener('input', apply); apply();
  const cp = document.getElementById('copyOut');
  cp.onclick = async () => { try { await navigator.clipboard.writeText(out.value); cp.textContent = 'Copied'; setTimeout(() => cp.textContent = 'Copy result', 1400); } catch (e) {} };
})();

// ---------- mapping demo (with variables) ----------
(function () {
  const M = { mail: 'ada@example.com', url: 'https://10.0.0.1/some/very/long/path?x=1', sig: 'Thanks,\nAda',
              standup: 'Standup {{date}} ({{weekday}})\nYesterday: ' };
  const pad = n => String(n).padStart(2, '0');
  function expand(t) {
    const d = new Date();
    const vars = { date: `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`,
                   time: `${pad(d.getHours())}:${pad(d.getMinutes())}`,
                   weekday: d.toLocaleDateString('en-US', { weekday: 'long' }),
                   uuid: (crypto.randomUUID ? crypto.randomUUID() : '00000000-0000-4000-8000-000000000000').toUpperCase() };
    return t.replace(/\{\{\s*(\w+)\s*\}\}/g, (m, k) => (k in vars ? vars[k] : m));
  }
  const inp = document.getElementById('mapKey'), hit = document.getElementById('mapHit');
  function show() {
    const q = inp.value.trim().toLowerCase();
    const key = M[q] !== undefined ? q : Object.keys(M).find(k => q && k.startsWith(q));
    if (key) { hit.className = 'hit'; hit.textContent = expand(M[key]) + '\n\n\u21b5 pastes this'; }
    else { hit.className = 'hit none'; hit.textContent = 'No mapping for \u201c' + inp.value + '\u201d \u2014 it would search your history instead.'; }
  }
  inp.addEventListener('input', show); show();
})();

// ---------- copy checksum ----------
(function () {
  const b = document.getElementById('copySha'), c = document.getElementById('sha');
  if (!b) return;
  b.onclick = async () => { try { await navigator.clipboard.writeText(c.textContent.trim()); b.textContent = 'Copied'; setTimeout(() => b.textContent = 'Copy', 1400); } catch (e) {} };
})();


// ---------- motion: headline words, reveal on scroll, counters, progress, tilt ----------
(function () {
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;

  // headline: reveal word by word
  const h1 = document.querySelector('h1.headline');
  if (h1 && !reduce) {
    let n = 0;
    (function walk(node) {
      [...node.childNodes].forEach(ch => {
        if (ch.nodeType === 3) {
          const frag = document.createDocumentFragment();
          ch.textContent.split(/(\s+)/).forEach(part => {
            if (!part.trim()) { frag.appendChild(document.createTextNode(part)); return; }
            const w = document.createElement('span'); w.className = 'word'; w.textContent = part;
            w.style.setProperty('--wd', (150 + n++ * 110) + 'ms'); frag.appendChild(w);
          });
          ch.replaceWith(frag);
        } else if (ch.nodeType === 1 && ch.classList.contains('grad')) {
          ch.classList.add('word'); ch.style.setProperty('--wd', (150 + n++ * 110) + 'ms');   // gradient word animates as one piece
        } else if (ch.nodeType === 1 && ch.tagName !== 'BR') walk(ch);
      });
    })(h1);
  }

  // reveal on scroll (with a little stagger inside grids)
  const targets = document.querySelectorAll('.block > h2, .block > .sub, .block > .mini, .play, .split > div, .card, .diff, .checks li, .steps li, details, .stat, .dl > *, .code');
  targets.forEach(el => {
    el.classList.add('reveal');
    const sibs = el.parentElement ? [...el.parentElement.children].filter(c => c.classList.contains('card') || c.classList.contains('stat')) : [];
    const i = sibs.indexOf(el); if (i > 0) el.style.setProperty('--d', (i % 3) * 110 + 'ms');
  });
  const io = new IntersectionObserver(es => es.forEach(e => {
    if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target);
      if (e.target.classList.contains('stat')) count(e.target.querySelector('b')); }
  }), { threshold: 0.15, rootMargin: '0px 0px -6% 0px' });
  targets.forEach(el => io.observe(el));
  if (reduce) targets.forEach(el => el.classList.add('in'));

  // count-up numbers
  function count(el) {
    const end = +el.dataset.count, suf = el.dataset.suffix || '';
    if (reduce || end === 0) { el.textContent = end + suf; return; }
    const t0 = performance.now(), dur = 1400;
    (function step(t) {
      const p = Math.min(1, (t - t0) / dur), e = 1 - Math.pow(1 - p, 3);
      el.textContent = Math.round(end * e) + suf;
      if (p < 1) requestAnimationFrame(step);
    })(t0);
  }

  // scroll progress bar
  const bar = document.getElementById('progress');
  const onScroll = () => { const h = document.documentElement; bar.style.width = (100 * h.scrollTop / Math.max(1, h.scrollHeight - h.clientHeight)) + '%'; };
  addEventListener('scroll', onScroll, { passive: true }); onScroll();

  if (reduce) return;

  // hero popup follows the pointer in 3D
  const hero = document.querySelector('.hero'), popup = document.querySelector('.popup');
  if (hero && popup) {
    hero.addEventListener('mousemove', e => {
      const r = hero.getBoundingClientRect();
      const x = (e.clientX - r.left) / r.width - 0.5, y = (e.clientY - r.top) / r.height - 0.5;
      popup.style.setProperty('--ry', (x * 10) + 'deg'); popup.style.setProperty('--rx', (-y * 8) + 'deg');
    });
    hero.addEventListener('mouseleave', () => { popup.style.setProperty('--ry', '0deg'); popup.style.setProperty('--rx', '0deg'); });
  }

  // feature cards: spotlight + tilt
  document.querySelectorAll('.card').forEach(c => {
    c.addEventListener('mousemove', e => {
      const r = c.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top;
      c.style.setProperty('--mx', x + 'px'); c.style.setProperty('--my', y + 'px');
      c.style.setProperty('--ty', ((x / r.width - 0.5) * 8) + 'deg'); c.style.setProperty('--tx', (-(y / r.height - 0.5) * 8) + 'deg');
    });
    c.addEventListener('mouseleave', () => { c.style.setProperty('--tx', '0deg'); c.style.setProperty('--ty', '0deg'); });
  });
})();
