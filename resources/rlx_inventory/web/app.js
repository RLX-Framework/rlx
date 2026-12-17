// RLX Inventory: the inventory window, in three columns. The player
// on the left (boxes 1-5 = hotbar), the quantity and actions in the middle,
// a stash or the ground on the right. Drag and drop moves, stacks, splits
// (with a quantity), deposits, takes, drops (on the ground), uses and gives
// (on the buttons). Hover: the details. Right click: the actions.
'use strict';

(() => {
  const $ = (id) => document.getElementById(id);
  const api = window.lsmp;
  if (!api) return;

  let texts = {};
  let inv = { items: [], weight: 0, max: 1, accounts: [], slots: 40 };
  let stash = null; // { id, label, items, weight, maxWeight }
  let sel = null;   // { from: 'inv' | 'st', slot }
  const GROUND_SLOTS = 25;
  const T = (key, ...args) => {
    const s = texts[key] || key;
    return s.replace(/\{(\d+)\}/g, (_, i) => (args[i - 1] === undefined ? '' : String(args[i - 1])));
  };
  // Thousands separator of the server's language (init: lang).
  const SEPS = { en: ',', fr: ' ', es: '.', pt: '.', de: '.' };
  let lang = 'en';
  const money = (n) => String(Math.trunc(n || 0)).replace(/\B(?=(\d{3})+(?!\d))/g, SEPS[lang] || ' ');
  const kg = (g, digits) => (g / 1000).toFixed(digits === undefined ? 1 : digits).replace('.', ',');
  const el = (tag, cls, text) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  };
  const log = (t) => { try { api.emit('log', String(t)); } catch (e) { /* nothing */ } };
  window.addEventListener('error', (e) => log('JS : ' + e.message + ' @' + e.lineno));
  document.addEventListener('contextmenu', (e) => e.preventDefault());
  const visible = () => !$('inv').classList.contains('hidden');
  const call = async (name, ...args) => { try { return await api.call(name, ...args); } catch (e) { log(name + ' ' + (e.code || e.message)); return false; } };

  api.on('init', (cfg) => {
    texts = (cfg && cfg.texts) || {};
    if (cfg && cfg.lang) lang = cfg.lang;
    if (cfg && cfg.slots) inv.slots = cfg.slots;
    document.querySelectorAll('[data-t]').forEach((n) => { n.textContent = T(n.dataset.t); });
    $('inv-count').placeholder = T('inv_count');
    if (visible()) render();
  });

  const setStash = (s) => {
    stash = s ? { id: s.id, label: s.label, items: s.items || [], weight: s.weight || 0, maxWeight: s.maxWeight || 1 } : null;
    if (sel && sel.from === 'st' && (!stash || !stash.items.some((it) => it.slot === sel.slot))) sel = null;
  };

  api.on('open', (items, weight, max, accounts, s, slots) => {
    inv.items = items || [];
    inv.weight = weight || 0;
    inv.max = max || 1;
    inv.accounts = accounts || [];
    if (slots) inv.slots = slots;
    sel = null;
    setStash(s);
    $('inv-count').value = '';
    $('hotbar').classList.add('hidden');
    $('inv').classList.remove('hidden');
    render();
  });
  api.on('close', () => { $('inv').classList.add('hidden'); stash = null; hideCtx(); hideTip(); });
  api.on('inventory', (items, weight, max) => {
    inv.items = items || [];
    inv.weight = weight || 0;
    inv.max = max || 1;
    if (sel && sel.from === 'inv' && !inv.items.some((it) => it.slot === sel.slot)) sel = null;
    if (visible()) render();
    if (!$('hotbar').classList.contains('hidden')) fillHotbar();
  });
  api.on('accounts', (accounts) => { inv.accounts = accounts || []; if (visible()) render(); });
  api.on('stash', (s) => { setStash(s); if (visible()) render(); });

  // ------------------------------------------------------------------ pictures
  // The item's own image (image in its definition), otherwise img/<item> of
  // this resource: .png, .webp, .jpg, then .svg. Otherwise a line icon
  // (icons.js). What is found (or not) is remembered for the page's life.
  const PIC_EXTS = ['png', 'webp', 'jpg', 'svg'];
  const found = {};
  // Pictures drawn by the game in an earlier version, kept by this page: gone.
  try {
    for (let k = localStorage.length - 1; k >= 0; k--) {
      const key = localStorage.key(k);
      if (key && key.indexOf('rlx.icon.') === 0) localStorage.removeItem(key);
    }
  } catch (e) { /* storage blocked */ }

  function picture(it) {
    const box = el('div', 'pic');
    const fallback = () => {
      box.textContent = '';
      box.classList.add('icon');
      box.style.setProperty('--ic', window.RLXIcons.color(it));
      box.appendChild(window.RLXIcons.svg(it));
    };
    const key = it.image || it.name;
    if (found[key] === null) { fallback(); return box; }
    const sources = found[key] ? [found[key]] : (it.image ? [it.image] : PIC_EXTS.map((x) => 'img/' + it.name + '.' + x));
    const img = new Image();
    img.alt = '';
    img.draggable = false;
    let i = 0;
    img.onload = () => { found[key] = sources[i - 1]; };
    img.onerror = () => {
      if (i < sources.length) { img.src = sources[i++]; return; }
      found[key] = null;
      fallback();
    };
    img.src = sources[i++];
    box.appendChild(img);
    return box;
  }

  // ------------------------------------------------------------------ boxes
  const listOf = (from) => (from === 'inv' ? inv.items : (stash ? stash.items : []));
  const itemAt = (from, slot) => listOf(from).find((x) => x.slot === slot);
  const selected = () => (sel ? itemAt(sel.from, sel.slot) : null);
  // Spare rounds of a gun: its ammo items in the player's inventory.
  const spareOf = (it) => (it.ammoType ? inv.items.filter((x) => x.name === it.ammoType).reduce((n, x) => n + (x.count || 0), 0) : null);

  function slotNode(it, from, pos, hot) {
    const s = el('div', 'slot');
    s.dataset.from = from;
    if (pos) s.dataset.pos = String(pos);
    const top = el('div', 'top');
    if (hot) top.appendChild(el('span', 'hot', String(pos)));
    s.appendChild(top);
    if (!it) { s.classList.add('empty'); return s; }
    s.dataset.slot = String(it.slot);
    if (sel && sel.from === from && sel.slot === it.slot) s.classList.add('sel');
    if (it.equipped) s.classList.add('equipped');
    const m = it.weapon && it.metadata ? it.metadata : null;
    if (m && typeof m.ammo === 'number' && it.count <= 1) {
      // A gun: rounds in the magazine / spare rounds in the inventory.
      const a = el('span', 'ammo' + (m.ammo <= 0 ? ' empty' : ''), String(m.ammo));
      const spare = from === 'inv' || from === 'hot' ? spareOf(it) : null;
      if (spare !== null) { a.appendChild(el('span', null, '/')); a.appendChild(document.createTextNode(String(spare))); }
      top.appendChild(a);
    } else {
      const meta = el('span', 'meta');
      meta.appendChild(el('b', null, it.count + 'x'));
      meta.appendChild(el('br'));
      meta.appendChild(document.createTextNode(kg((it.weight || 0) * it.count, 2) + ' kg'));
      top.appendChild(meta);
    }
    s.appendChild(picture(it));
    if (m && typeof m.durability === 'number') {
      const d = Math.max(0, Math.min(100, m.durability));
      const bar = el('span', 'cond' + (d < 25 ? ' low' : (d < 50 ? ' mid' : '')));
      const fill = el('i');
      fill.style.width = d + '%';
      bar.appendChild(fill);
      s.appendChild(bar);
    }
    s.appendChild(el('span', 'label', it.label));
    return s;
  }

  function fillInventory() {
    const grid = $('inv-grid');
    grid.textContent = '';
    const byPos = {};
    inv.items.forEach((it) => { if (it.pos) byPos[it.pos] = it; });
    // Items without a box (an old server): in order.
    const loose = inv.items.filter((it) => !it.pos);
    const positioned = inv.items.some((x) => x.pos);
    for (let p = 1; p <= inv.slots; p++) {
      let it = byPos[p];
      if (!it && loose.length && !positioned) it = loose.shift();
      grid.appendChild(slotNode(it, 'inv', p, p <= 5));
    }
  }

  function fillSide() {
    const grid = $('st-grid');
    grid.textContent = '';
    if (!stash) {
      for (let i = 0; i < GROUND_SLOTS; i++) grid.appendChild(slotNode(null, 'ground', null, false));
      return;
    }
    const n = Math.max(GROUND_SLOTS, Math.ceil((stash.items.length + 1) / 5) * 5);
    for (let i = 0; i < n; i++) grid.appendChild(slotNode(stash.items[i], 'st', null, false));
  }

  function weightBar(textId, barId, w, max) {
    $(textId).textContent = T('inv_weight', kg(w), kg(max));
    const pct = Math.min(100, (w / Math.max(1, max)) * 100);
    $(barId).style.width = pct + '%';
    $(barId).classList.toggle('full', pct >= 95);
  }

  function render() {
    weightBar('inv-weight', 'inv-bar', inv.weight, inv.max);
    const m = $('inv-money');
    m.textContent = '';
    inv.accounts.forEach((a) => {
      const chip = el('div', 'money-chip' + (a.name === 'money' ? ' clickable' : ''));
      chip.appendChild(document.createTextNode(a.label));
      chip.appendChild(el('b', null, money(a.money) + ' $'));
      if (a.name === 'money') { chip.title = T('inv_give_money'); chip.addEventListener('click', () => { const n = typedQty(); if (n > 0) call('giveMoney', n); else $('inv-count').focus(); }); }
      m.appendChild(chip);
    });
    fillInventory();
    $('stash').classList.toggle('ground', !stash);
    $('inv').classList.toggle('with-stash', !!stash);
    if (stash) {
      $('st-title').textContent = stash.label;
      weightBar('st-weight', 'st-bar', stash.weight, stash.maxWeight);
    } else {
      $('st-title').textContent = T('inv_ground');
      $('st-weight').textContent = '';
      $('st-bar').style.width = '0%';
    }
    fillSide();
    buttons();
  }

  function buttons() {
    const it = selected();
    const fromInv = !!it && sel.from === 'inv';
    $('inv-use').disabled = !(fromInv && it.usable);
    $('inv-give').disabled = !fromInv;
  }

  // ------------------------------------------------------------------ actions
  // The quantity typed (0 or empty: the whole stack).
  const typedQty = () => Math.max(0, parseInt($('inv-count').value, 10) || 0);
  const qty = (it) => { const n = typedQty(); return n > 0 ? Math.min(n, it.count) : it.count; };
  async function use(it) { if (it && it.usable) await call('use', it.slot); }
  async function give(it) { if (it) await call('give', it.slot, qty(it)); }
  async function deposit(it, n) { if (it && stash) await call('deposit', it.slot, n || qty(it)); }
  // toPos: the box of the player's grid it was dropped on (otherwise the first free one).
  async function take(it, n, toPos) { if (it && stash) await call('take', it.slot, n || qty(it), toPos || false); }
  async function split(it, toPos) {
    if (!it || it.count < 2) return;
    const n = typedQty();
    const count = n > 0 && n < it.count ? n : Math.floor(it.count / 2);
    await call('split', it.slot, count, toPos || false);
  }
  async function drop(it, n) { if (it) await call('drop', it.slot, n || qty(it)); }

  $('inv-use').addEventListener('click', () => { const it = selected(); if (it && sel.from === 'inv') use(it); });
  $('inv-give').addEventListener('click', () => { const it = selected(); if (it && sel.from === 'inv') give(it); });
  $('inv-close').addEventListener('click', () => api.emit('close'));
  $('inv-count').addEventListener('input', (e) => { e.target.value = e.target.value.replace(/\D/g, ''); });

  function pick(from, slot) {
    sel = sel && sel.from === from && sel.slot === slot ? null : { from, slot };
    render();
  }

  // ------------------------------------------------------------------ tooltip
  function hideTip() { $('tip').classList.add('hidden'); }
  function showTip(it, from, x, y) {
    const tip = $('tip');
    tip.textContent = '';
    const h = el('h4', null, it.label);
    if (it.count > 1) h.appendChild(el('small', null, it.count + 'x'));
    tip.appendChild(h);
    if (it.description) tip.appendChild(el('p', null, it.description));
    const dl = el('dl');
    const row = (k, v) => { dl.appendChild(el('dt', null, k)); dl.appendChild(el('dd', null, v)); };
    if (it.weapon && it.metadata) {
      const m = it.metadata;
      if (typeof m.ammo === 'number') row(T('inv_magazine'), T('inv_rounds', m.ammo));
      const spare = from === 'inv' ? spareOf(it) : null;
      if (spare !== null) row(T('inv_spare'), T('inv_rounds', spare));
      if (typeof m.durability === 'number') row(T('inv_state'), Math.round(m.durability) + ' %');
      if (m.serial) row(T('inv_serial_k'), m.serial);
      if (Array.isArray(m.components) && m.components.length) row(T('inv_attach_k'), String(m.components.length));
    } else if (it.metadata && Array.isArray(it.metadata.info)) {
      // An item that describes itself: metadata.info = [ [label, value], ... ].
      it.metadata.info.forEach((r) => { if (Array.isArray(r) && r.length === 2) row(String(r[0]), String(r[1])); });
    } else if (it.metadata && !it.metadata.label && !it.metadata.description) {
      Object.entries(it.metadata).filter(([k, v]) => typeof v !== 'object' && k[0] !== '_').forEach(([k, v]) => row(k, String(v)));
    }
    row(T('inv_weight_k'), kg((it.weight || 0) * it.count, 2) + ' kg');
    tip.appendChild(dl);
    tip.classList.remove('hidden');
    const w = tip.offsetWidth || 220, hgt = tip.offsetHeight || 120;
    tip.style.left = Math.max(8, Math.min(x + 18, window.innerWidth - w - 8)) + 'px';
    tip.style.top = Math.max(8, Math.min(y + 18, window.innerHeight - hgt - 8)) + 'px';
  }

  // ------------------------------------------------------------------ right-click menu
  function hideCtx() { $('ctx').classList.add('hidden'); }
  function showCtx(x, y, it, from) {
    const menu = $('ctx');
    menu.textContent = '';
    const add = (label, fn, cls) => {
      const b = el('button', 'ctx-item' + (cls ? ' ' + cls : ''), label);
      b.type = 'button';
      b.addEventListener('click', () => { hideCtx(); fn(); });
      menu.appendChild(b);
    };
    if (from === 'inv') {
      if (it.usable) add(T('inv_use'), () => use(it));
      if (stash) add(T('inv_deposit'), () => deposit(it));
      add(T('inv_give'), () => give(it));
      if (it.count > 1) add(T('inv_split'), () => split(it));
      add(T('inv_drop'), () => drop(it), 'danger');
    } else {
      add(T('inv_take'), () => take(it));
      if (it.count > 1) add(T('inv_take_all'), () => take(it, it.count));
    }
    menu.style.left = Math.min(x, window.innerWidth - 190) + 'px';
    menu.style.top = Math.min(y, window.innerHeight - 230) + 'px';
    menu.classList.remove('hidden');
  }

  // ------------------------------------------------------------------ mouse: pick, drag, drop
  // (Pointer events of our own: drag and drop of the browser is not used.)
  let drag = null; // { from, slot, item, x, y, moved }
  const pointAt = (x, y) => (document.elementFromPoint ? document.elementFromPoint(x, y) : null);
  const clearOver = () => document.querySelectorAll('.over').forEach((n) => n.classList.remove('over'));
  document.addEventListener('mousedown', (e) => {
    if (!visible()) return;
    if (!e.target.closest('#ctx')) hideCtx();
    const s = e.target.closest('.slot');
    if (!s || s.classList.contains('empty') || !s.dataset.slot) return;
    const from = s.dataset.from;
    const slot = parseInt(s.dataset.slot, 10);
    const it = itemAt(from, slot);
    if (!it) return;
    hideTip();
    if (e.button === 2) { sel = { from, slot }; render(); showCtx(e.clientX, e.clientY, it, from); return; }
    if (e.button !== 0) return;
    drag = { from, slot, item: it, x: e.clientX, y: e.clientY, moved: false };
  });
  document.addEventListener('mousemove', (e) => {
    if (!drag) {
      // Hover: the details of the item under the mouse.
      const s = visible() && e.target && e.target.closest ? e.target.closest('.slot') : null;
      const it = s && s.dataset.slot && $('ctx').classList.contains('hidden') ? itemAt(s.dataset.from, parseInt(s.dataset.slot, 10)) : null;
      if (it) showTip(it, s.dataset.from, e.clientX, e.clientY); else hideTip();
      return;
    }
    if (!drag.moved && Math.abs(e.clientX - drag.x) + Math.abs(e.clientY - drag.y) < 6) return;
    if (!drag.moved) {
      drag.moved = true;
      const g = $('ghost');
      g.textContent = '';
      g.appendChild(picture(drag.item));
      g.classList.remove('hidden');
    }
    const g = $('ghost');
    g.style.left = e.clientX + 'px';
    g.style.top = e.clientY + 'px';
    clearOver();
    const over = pointAt(e.clientX, e.clientY);
    const target = over && (over.closest('.slot') || over.closest('.ctl'));
    if (target) target.classList.add('over');
  });
  document.addEventListener('mouseup', async (e) => {
    const d = drag;
    drag = null;
    $('ghost').classList.add('hidden');
    clearOver();
    if (!d) return;
    if (!d.moved) {
      // Our own double click: the window is drawn again after the first click,
      // so the browser's dblclick (same element twice) never comes.
      const now = Date.now();
      if (lastClick && lastClick.from === d.from && lastClick.slot === d.slot && now - lastClick.at < 400) {
        lastClick = null;
        return doubleClick(d.from, d.item);
      }
      lastClick = { from: d.from, slot: d.slot, at: now };
      pick(d.from, d.slot);
      return;
    }
    const over = pointAt(e.clientX, e.clientY);
    if (!over) return;
    const target = over.closest('.slot');
    const onSide = over.closest('#stash');
    const onInv = over.closest('#inv-panel');
    const it = d.item;
    if (d.from === 'inv') {
      if (over.closest('#inv-use')) return use(it);
      if (over.closest('#inv-give')) return give(it);
      if (target && target.dataset.from === 'inv' && target.dataset.pos) {
        const toPos = parseInt(target.dataset.pos, 10);
        const n = typedQty();
        // A quantity typed and an empty box: split that many there.
        if (n > 0 && n < it.count && target.classList.contains('empty')) return call('split', d.slot, n, toPos);
        if (it.pos !== toPos) return call('move', d.slot, toPos);
        return;
      }
      if (onSide) return stash ? deposit(it) : drop(it);
    } else if (d.from === 'st' && onInv) {
      // Dropped on a box of the grid: it goes there, not in the first free box.
      const toPos = target && target.dataset.from === 'inv' && target.dataset.pos ? parseInt(target.dataset.pos, 10) : null;
      return take(it, null, toPos);
    }
  });
  // Double click: from the stash or the ground, take it all; from the inventory,
  // deposit it all in the open stash, otherwise use it.
  let lastClick = null;
  function doubleClick(from, it) {
    sel = null;
    if (!it) return;
    if (from === 'st') return take(it, it.count);
    if (stash) return deposit(it, it.count);
    return use(it);
  }
  document.addEventListener('dblclick', (e) => {
    const s = e.target.closest('.slot');
    if (!s || !s.dataset.slot || lastClick === null) return;
    const it = itemAt(s.dataset.from, parseInt(s.dataset.slot, 10));
    if (!it) return;
    lastClick = null;
    if (s.dataset.from === 'st') take(it, it.count);
    else if (stash) deposit(it, it.count);
    else use(it);
  });

  document.addEventListener('keydown', (e) => {
    if (!visible()) return;
    const typing = e.target && e.target.tagName === 'INPUT';
    if (e.key === 'Escape' || e.key === 'F5' || e.key === 'F2' || e.key === 'Tab') { e.preventDefault(); api.emit('close'); return; }
    if (typing) return;
    // Keys that would scroll the window by themselves (Space jumped to the bottom): never.
    if (e.key === ' ' || e.code === 'Space' || e.key === 'PageDown' || e.key === 'PageUp' || e.key === 'Home' || e.key === 'End') { e.preventDefault(); return; }
    const it = selected();
    if (e.key === 'Enter' && it && sel.from === 'inv') use(it);
    if (e.key === 'Delete' && it && sel.from === 'inv') drop(it);
  });

  // The mouse wheel scrolls the grid under the pointer (the window itself never moves).
  document.addEventListener('wheel', (e) => {
    if (!visible()) return;
    e.preventDefault();
    const grid = e.target && e.target.closest ? e.target.closest('.inv-grid') : null;
    if (!grid) return;
    const step = e.deltaMode === 1 ? e.deltaY * 40 : e.deltaMode === 2 ? e.deltaY * grid.clientHeight : e.deltaY;
    grid.scrollTop = Math.max(0, grid.scrollTop + step);
  }, { passive: false });

  // ------------------------------------------------------------------ hotbar
  // Keys 1-5 (window closed): the five first boxes, for a moment.
  let hotbarTimer = null;
  function fillHotbar() {
    const bar = $('hotbar');
    bar.textContent = '';
    const byPos = {};
    inv.items.forEach((it) => { if (it.pos) byPos[it.pos] = it; });
    for (let p = 1; p <= 5; p++) bar.appendChild(slotNode(byPos[p], 'hot', p, true));
  }
  api.on('hotbar', (items) => {
    if (visible()) return;
    if (Array.isArray(items)) inv.items = items;
    fillHotbar();
    $('hotbar').classList.remove('hidden');
    clearTimeout(hotbarTimer);
    hotbarTimer = setTimeout(() => $('hotbar').classList.add('hidden'), 2500);
  });
})();
