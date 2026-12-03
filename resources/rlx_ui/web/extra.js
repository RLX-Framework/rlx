// RLX UI: timers, skill check, radial menu, notification icons.
// Loaded after app.js; uses the same page `lsmp` object.
'use strict';

(() => {
  const api = window.lsmp;
  if (!api) return;
  const $ = (id) => document.getElementById(id);
  const T = (key, ...args) => (window.RLX_T ? window.RLX_T(key, ...args) : key);
  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = String(text); return e; };

  // Small icons, by name (notifications, radial items).
  const ICONS = {
    info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    alert: '<path d="M12 3l9.5 17h-19z"/><path d="M12 10v4.5M12 17.5v.5"/>',
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    police: '<path d="M12 3l7 3v5c0 4.5-3 8.2-7 10-4-1.8-7-5.5-7-10V6z"/>',
    ems: '<rect x="3" y="3" width="18" height="18" rx="5"/><path d="M12 7v10M7 12h10"/>',
    money: '<rect x="2.5" y="6" width="19" height="12" rx="2"/><circle cx="12" cy="12" r="2.8"/>',
    car: '<path d="M4 15l1.6-5.2A2 2 0 017.5 8.4h9a2 2 0 011.9 1.4L20 15v3h-3v-2H7v2H4z"/>',
    phone: '<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/>',
    user: '<circle cx="12" cy="8" r="4"/><path d="M4 21c1.5-4 4.5-6 8-6s6.5 2 8 6"/>',
    star: '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>',
    hand: '<path d="M8 12V5.5a1.5 1.5 0 013 0V11m0-6.5v-1a1.5 1.5 0 013 0V11m0-5a1.5 1.5 0 013 0v7c0 4-2.5 8-7 8-3.5 0-5-2-6.5-4.5L4 13a1.5 1.5 0 012.5-1.5L8 13"/>',
    box: '<path d="M3.5 7.5L12 3l8.5 4.5v9L12 21l-8.5-4.5z"/><path d="M3.5 7.5L12 12l8.5-4.5M12 12v9"/>',
    key: '<circle cx="8" cy="15" r="4"/><path d="M11 12l9-9M17 6l3 3"/>',
    map: '<path d="M9 4l-6 2.5v13.5l6-2.5 6 2.5 6-2.5V4l-6 2.5z"/><path d="M9 4v13.5M15 6.5V20"/>',
    gear: '<circle cx="12" cy="12" r="3"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1"/>',
  };
  const icon = (name) => {
    const s = ICONS[name];
    if (!s) return null;
    const box = el('span', 'ico');
    box.innerHTML = '<svg viewBox="0 0 24 24">' + s + '</svg>';
    return box;
  };
  window.RLX_ICON = icon;

  // ------------------------------------------------------------------ timers
  const timers = new Map();
  setInterval(() => {
    const now = Date.now();
    timers.forEach((t, id) => {
      const left = Math.max(0, Math.ceil((t.end - now) / 1000));
      const m = Math.floor(left / 60), s = left % 60;
      t.time.textContent = (m >= 60 ? Math.floor(m / 60) + ':' + String(m % 60).padStart(2, '0') : String(m).padStart(2, '0')) + ':' + String(s).padStart(2, '0');
      t.node.classList.toggle('low', left <= 10);
      if (left <= 0 && now - t.end > 1500) { t.node.remove(); timers.delete(id); }
    });
  }, 250);
  api.on('timer', (t) => {
    if (!t || t.id == null) return;
    const old = timers.get(t.id);
    if (old) { old.node.remove(); timers.delete(t.id); }
    if (t.hide) return;
    const node = el('div', 'timer');
    if (t.color) node.style.setProperty('--tc', String(t.color));
    node.appendChild(el('span', 'tlabel', t.label || ''));
    const time = el('b', 'ttime', '');
    node.appendChild(time);
    $('timers').appendChild(node);
    timers.set(t.id, { node, time, end: Date.now() + Math.max(1, Number(t.seconds) || 0) * 1000 });
  });

  // ------------------------------------------------------------------ skill check
  // A ring with a zone; a needle turns; press the key while it is in the zone.
  const LEVELS = { easy: { zone: 55, ms: 1700 }, medium: { zone: 38, ms: 1300 }, hard: { zone: 24, ms: 950 } };
  let skill = null;
  function arcPath(r, a0, a1) {
    const p = (a) => [50 + r * Math.sin(a * Math.PI / 180), 50 - r * Math.cos(a * Math.PI / 180)];
    const [x0, y0] = p(a0), [x1, y1] = p(a1);
    return `M${x0.toFixed(2)} ${y0.toFixed(2)} A${r} ${r} 0 ${a1 - a0 > 180 ? 1 : 0} 1 ${x1.toFixed(2)} ${y1.toFixed(2)}`;
  }
  function skillRound() {
    const s = skill;
    const level = LEVELS[s.rounds[s.index]] || LEVELS[s.rounds[s.index] && s.rounds[s.index].level] || LEVELS.medium;
    const start = 110 + Math.random() * 190;
    s.zone = [start, start + level.zone];
    s.ms = level.ms;
    s.t0 = performance.now();
    s.key = s.keys[Math.floor(Math.random() * s.keys.length)] || 'E';
    $('skill-zone').setAttribute('d', arcPath(40, s.zone[0], s.zone[1]));
    $('skill-key').textContent = s.key;
    $('skill-round').textContent = (s.index + 1) + ' / ' + s.rounds.length;
    $('skill').classList.remove('ok', 'fail');
  }
  function skillEnd(ok) {
    const s = skill;
    if (!s) return;
    skill = null;
    $('skill').classList.add(ok ? 'ok' : 'fail');
    setTimeout(() => $('skill').classList.add('hidden'), 260);
    s.resolve(ok);
  }
  // The page reaches the screen a frame or two after it is drawn, and a key
  // reaches the page a frame after it is pressed: the needle the player sees
  // is a little behind. So a press is judged where the needle was LAG ms
  // earlier, with a margin on each side.
  const LAG = 70, EARLY = 6, LATE = 10;
  const angleAt = (s, t) => ((t - s.t0) / s.ms) * 360;
  function skillFrame(now) {
    const s = skill;
    if (!s) return;
    // Between two rounds (the flash of a success) the needle waits.
    if (!s.pause) {
      const angle = angleAt(s, now);
      $('skill-needle').setAttribute('transform', `rotate(${angle % 360} 50 50)`);
      // Past the zone without the key: missed.
      if (angleAt(s, now - LAG) > s.zone[1] + LATE + 2) return skillEnd(false);
    }
    requestAnimationFrame(skillFrame);
  }
  api.on('modal:skillcheck', (opts) => new Promise((resolve) => {
    if (skill) skillEnd(false);
    const o = opts || {};
    let rounds = o.difficulty == null ? ['medium'] : (Array.isArray(o.difficulty) ? o.difficulty : [o.difficulty]);
    if (!rounds.length) rounds = ['medium'];
    const keys = (Array.isArray(o.keys) && o.keys.length ? o.keys : ['E']).map((k) => String(k).toUpperCase().slice(0, 1));
    skill = { rounds, keys, index: 0, resolve };
    $('skill').classList.remove('hidden');
    skillRound();
    requestAnimationFrame(skillFrame);
  }));
  document.addEventListener('keydown', (e) => {
    if (!skill) return;
    e.preventDefault();
    // A key held down repeats: only the first press counts.
    if (e.repeat) return;
    if (e.key === 'Escape') return skillEnd(false);
    const k = String(e.key || '').toUpperCase();
    if (k.length !== 1) return;
    const s = skill;
    if (s.pause) return;
    const angle = angleAt(s, performance.now() - LAG);
    if (k === s.key && angle >= s.zone[0] - EARLY && angle <= s.zone[1] + LATE) {
      s.index += 1;
      if (s.index >= s.rounds.length) return skillEnd(true);
      s.pause = true;
      $('skill').classList.add('ok');
      setTimeout(() => { if (skill === s) { s.pause = false; skillRound(); } }, 220);
    } else {
      skillEnd(false);
    }
  });

  // ------------------------------------------------------------------ radial menu
  let radial = null;
  function radialRender(items, title) {
    const box = $('radial-items');
    box.textContent = '';
    const n = Math.max(1, items.length);
    $('radial-center').textContent = title || '';
    items.forEach((it, i) => {
      const a = (i / n) * Math.PI * 2 - Math.PI / 2;
      const b = el('button', 'radial-item' + (it.disabled ? ' off' : ''));
      b.type = 'button';
      b.style.left = (50 + Math.cos(a) * 36) + '%';
      b.style.top = (50 + Math.sin(a) * 36) + '%';
      const ic = icon(it.icon);
      if (ic) b.appendChild(ic);
      b.appendChild(el('span', null, it.label == null ? '' : it.label));
      if (it.items) b.appendChild(el('small', null, '›'));
      b.addEventListener('mouseenter', () => { $('radial-center').textContent = it.label || ''; });
      b.addEventListener('mouseleave', () => { $('radial-center').textContent = (radial && radial.titles[radial.titles.length - 1]) || ''; });
      b.addEventListener('click', () => {
        if (!radial || it.disabled) return;
        if (Array.isArray(it.items)) {
          radial.stack.push(it.items);
          radial.titles.push(it.label || '');
          radialRender(it.items, it.label);
          return;
        }
        radialEnd(it.value !== undefined ? it.value : (it.label || null));
      });
      box.appendChild(b);
    });
  }
  function radialEnd(value) {
    const r = radial;
    if (!r) return;
    radial = null;
    $('radial').classList.add('hidden');
    r.resolve(value === undefined ? null : value);
  }
  function radialBack() {
    if (!radial) return;
    if (radial.stack.length > 1) {
      radial.stack.pop();
      radial.titles.pop();
      radialRender(radial.stack[radial.stack.length - 1], radial.titles[radial.titles.length - 1]);
    } else radialEnd(null);
  }
  api.on('modal:radial', (opts) => new Promise((resolve) => {
    if (radial) radialEnd(null);
    const items = (opts && Array.isArray(opts.items)) ? opts.items : [];
    radial = { resolve, stack: [items], titles: [(opts && opts.title) || ''] };
    $('radial').classList.remove('hidden');
    radialRender(items, opts && opts.title);
  }));
  $('radial').addEventListener('contextmenu', (e) => { e.preventDefault(); radialBack(); });
  $('radial').addEventListener('click', (e) => { if (e.target === $('radial')) radialEnd(null); });
  document.addEventListener('keydown', (e) => {
    if (!radial) return;
    if (e.key === 'Escape' || e.key === 'Backspace') { e.preventDefault(); radialBack(); }
  });

  // ------------------------------------------------------------------ dialog
  // A character's name, what it says (typed out), numbered answers: click,
  // keys 1-9, arrows + Enter; Escape closes (null).
  let dialog = null;
  function dialogEnd(value) {
    const d = dialog;
    if (!d) return;
    dialog = null;
    clearInterval(d.typing);
    $('talk').classList.add('hidden');
    d.resolve(value === undefined ? null : value);
  }
  function dialogSelect(i) {
    if (!dialog) return;
    const n = dialog.options.length;
    if (!n) return;
    dialog.sel = (i + n) % n;
    [...$('talk-options').children].forEach((b, k) => b.classList.toggle('sel', k === dialog.sel));
  }
  api.on('modal:dialog', (opts) => new Promise((resolve) => {
    if (dialog) dialogEnd(null);
    const o = opts || {};
    const options = (Array.isArray(o.options) && o.options.length ? o.options : [{ label: 'OK', value: true }]).slice(0, 9);
    dialog = { resolve, options, sel: 0, typing: null };
    $('talk-name').textContent = o.title || '';
    $('talk-name').classList.toggle('hidden', !o.title);
    // The text is typed out; a key or a click shows it at once.
    const full = o.text == null ? '' : String(o.text);
    const textEl = $('talk-text');
    textEl.textContent = '';
    let shown = 0;
    dialog.full = full;
    dialog.typing = setInterval(() => {
      shown = Math.min(full.length, shown + 2);
      textEl.textContent = full.slice(0, shown);
      if (shown >= full.length && dialog) clearInterval(dialog.typing);
    }, 16);
    const box = $('talk-options');
    box.textContent = '';
    options.forEach((op, i) => {
      const b = el('button', 'talk-option');
      b.type = 'button';
      b.appendChild(el('span', 'talk-num', String(i + 1)));
      const ic = icon(op.icon);
      if (ic) b.appendChild(ic);
      b.appendChild(el('span', 'talk-label', op.label == null ? '' : String(op.label)));
      b.addEventListener('mouseenter', () => dialogSelect(i));
      b.addEventListener('click', () => dialogEnd(op.value !== undefined ? op.value : i + 1));
      box.appendChild(b);
    });
    dialogSelect(0);
    $('talk').classList.remove('hidden');
  }));
  document.addEventListener('keydown', (e) => {
    const d = dialog;
    if (!d) return;
    if (e.key === 'Escape' || e.key === 'Backspace') { e.preventDefault(); return dialogEnd(null); }
    if ($('talk-text').textContent.length < d.full.length) {
      clearInterval(d.typing);
      $('talk-text').textContent = d.full;
      if (e.key === 'Enter' || e.key === ' ') return;
    }
    if (e.key === 'ArrowDown' || e.key === 'ArrowRight') { e.preventDefault(); return dialogSelect(d.sel + 1); }
    if (e.key === 'ArrowUp' || e.key === 'ArrowLeft') { e.preventDefault(); return dialogSelect(d.sel - 1); }
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault();
      const op = d.options[d.sel];
      return dialogEnd(op && op.value !== undefined ? op.value : d.sel + 1);
    }
    // The key itself, not the character: on AZERTY the top row types & é " ' (.
    // keyCode 49-57: top row, 97-105: numpad (the LS:MP page gives no e.code).
    const kc = e.keyCode || 0;
    const n = kc >= 49 && kc <= 57 ? kc - 48 : (kc >= 97 && kc <= 105 ? kc - 96 : Number(e.key));
    if (n >= 1 && n <= d.options.length) {
      const op = d.options[n - 1];
      dialogEnd(op.value !== undefined ? op.value : n);
    }
  });

  // ------------------------------------------------------------------ requests
  // A card at the top: title, text, the two keys, a bar for the time left.
  // The keys are read by the game (key actions), not by this page.
  api.on('request', (r) => {
    if (!r || r.id == null) return;
    const old = document.querySelector('.request[data-id="' + r.id + '"]');
    if (r.close) { if (old) { old.classList.add('out'); setTimeout(() => old.remove(), 200); } return; }
    // (the number goes through T: it fills {1}, and a text without it is cleaned)
    const waitingText = (n) => (n > 0 ? T('request_waiting', n) : '');
    if (r.update) {
      const w = old && old.querySelector('.request-waiting');
      if (w) w.textContent = waitingText(r.waiting || 0);
      return;
    }
    if (old) old.remove();
    const card = el('div', 'request');
    card.dataset.id = String(r.id);
    const head = el('div', 'request-head');
    const ic = icon(r.icon || 'user');
    if (ic) head.appendChild(ic);
    head.appendChild(el('b', null, r.title || ''));
    head.appendChild(el('span', 'request-waiting', waitingText(r.waiting || 0)));
    card.appendChild(head);
    card.appendChild(el('div', 'request-text', r.text || ''));
    const keys = el('div', 'request-keys');
    const k1 = el('span', 'request-key yes'); k1.appendChild(el('kbd', null, r.accept || 'Y')); k1.appendChild(el('span', null, T('request_accept')));
    const k2 = el('span', 'request-key no'); k2.appendChild(el('kbd', null, r.deny || 'N')); k2.appendChild(el('span', null, T('request_deny')));
    keys.appendChild(k1); keys.appendChild(k2);
    card.appendChild(keys);
    const bar = el('div', 'request-bar');
    const fill = el('i');
    fill.style.animationDuration = Math.max(1, Number(r.timeout) || 15) + 's';
    bar.appendChild(fill);
    card.appendChild(bar);
    $('requests').appendChild(card);
  });

  // ------------------------------------------------------------------ audio
  // RLX.PlayAudio: a file of this resource (sounds/...) or an https:// URL.
  const audios = new Map();
  api.on('audio', (a) => {
    if (!a || a.id == null) return;
    const id = String(a.id);
    let au = audios.get(id);
    if (a.stop) { if (au) { au.pause(); au.src = ''; audios.delete(id); } return; }
    const vol = Math.max(0, Math.min(1, Number(a.volume) || 0));
    if (a.update) { if (au) au.volume = vol; return; }
    if (au) { au.pause(); audios.delete(id); }
    if (typeof a.src !== 'string' || !a.src) return;
    au = new Audio(a.src);
    au.loop = a.loop === true;
    au.volume = vol;
    audios.set(id, au);
    au.addEventListener('ended', () => { if (audios.get(id) === au) { audios.delete(id); api.emit('audio:ended', id); } });
    au.addEventListener('error', () => { if (audios.get(id) === au) { audios.delete(id); api.emit('log', 'audio: cannot play ' + a.src); api.emit('audio:ended', id); } });
    const p = au.play();
    if (p && p.catch) p.catch((e) => api.emit('log', 'audio: ' + (e && e.message ? e.message : e)));
  });

  // Another screen took over: what is open here gives up.
  api.on('modal:cancel', () => { if (skill) skillEnd(false); if (radial) radialEnd(null); if (dialog) dialogEnd(null); });
})();
