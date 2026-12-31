// RLX UI: notifications, menus, inputs, confirmations, progress, help.
// Linked to the resource's client script through the page's `lsmp` object.
'use strict';

(() => {
  const $ = (id) => document.getElementById(id);
  const api = window.lsmp;
  if (!api) return;

  let texts = {};
  const T = (key, ...args) => {
    const s = texts[key] || key;
    return s.replace(/\{(\d+)\}/g, (_, i) => (args[i - 1] === undefined ? '' : String(args[i - 1])));
  };
  window.RLX_T = T;
  const el = (tag, cls, text) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  };
  const log = (t) => { try { api.emit('log', String(t)); } catch (e) { /* nothing */ } };
  window.addEventListener('error', (e) => log('JS : ' + e.message + ' @' + e.lineno));
  // The LS:MP web engine has no context menu.
  document.addEventListener('contextmenu', (e) => e.preventDefault());

  api.on('init', (cfg) => {
    texts = (cfg && cfg.texts) || {};
    document.body.classList.toggle('notify-left', !!(cfg && cfg.notifyPosition === 'left'));
  });

  // ---------------------------------------------------------------- notifications
  // extra = { title, icon } (RLX.Notify with a table).
  api.on('notify', (text, kind, ms, extra) => {
    let n;
    if (extra && (extra.title || extra.icon)) {
      n = el('div', 'notif ' + (kind || 'info'));
      const head = el('div', 'n-head');
      const ic = window.RLX_ICON && window.RLX_ICON(extra.icon);
      if (ic) head.appendChild(ic);
      head.appendChild(el('span', null, String(extra.title || '')));
      n.appendChild(head);
      n.appendChild(el('div', 'n-text', String(text || '')));
    } else {
      n = el('div', 'notif ' + (kind || 'info'), String(text || ''));
    }
    const box = $('notifications');
    box.appendChild(n);
    while (box.children.length > 6) box.removeChild(box.firstChild);
    const life = Math.min(Math.max(Number(ms) || 4500, 1500), 30000);
    setTimeout(() => {
      n.classList.add('out');
      setTimeout(() => n.remove(), 260);
    }, life);
  });

  // ---------------------------------------------------------------- modal screens
  // One at a time: `pending` resolves the promise the script is waiting for.
  let pending = null;
  const settle = (value) => {
    const p = pending;
    pending = null;
    $('menu').classList.add('hidden');
    document.body.classList.remove('menu-open');
    $('dialog').classList.add('hidden');
    $('settings').classList.add('hidden');
    listening = null;
    if (p) p(value === undefined ? null : value);
  };
  const open = () => new Promise((resolve) => { if (pending) settle(null); pending = resolve; });
  api.on('modal:cancel', () => settle(null));

  // ---- menu
  let menuStack = [];
  let menuSel = 0;
  const menuNow = () => menuStack[menuStack.length - 1];
  const menuNodes = () => document.querySelectorAll('#menu-items .menu-item');
  function paintSel() {
    const m = menuNow();
    const items = (m && Array.isArray(m.items)) ? m.items : [];
    menuNodes().forEach((b, i) => b.classList.toggle('on', i === menuSel));
    const it = items[menuSel];
    const d = $('menu-desc');
    d.textContent = it && it.description ? String(it.description) : '';
    d.classList.toggle('on', !!(it && it.description));
    const node = menuNodes()[menuSel];
    if (node && node.scrollIntoView) node.scrollIntoView({ block: 'nearest' });
    // Long list: "12 / 66" in the header (like GTA's menus) and the fades.
    const box = $('menu-items');
    const long = box.scrollHeight > box.clientHeight + 2;
    const count = $('menu-count');
    count.textContent = long ? (menuSel + 1) + ' / ' + items.length : '';
    count.classList.toggle('hidden', !long);
    paintFades();
  }
  function paintFades() {
    const box = $('menu-items');
    box.classList.toggle('more-up', box.scrollTop > 2);
    box.classList.toggle('more-down', box.scrollTop + box.clientHeight < box.scrollHeight - 2);
  }
  $('menu-items').addEventListener('scroll', paintFades);
  function renderMenu() {
    const m = menuNow();
    if (!m) return;
    $('menu-title').textContent = m.title || '';
    $('menu-sub').textContent = m.subtitle || '';
    $('menu-back').classList.toggle('hidden', menuStack.length < 2);
    const box = $('menu-items');
    box.textContent = '';
    (Array.isArray(m.items) ? m.items : []).forEach((it, i) => {
      const b = el('button', 'menu-item' + (it.disabled ? ' off' : ''));
      b.type = 'button';
      b.appendChild(el('span', 'lbl', String(it.label == null ? '' : it.label)));
      if (it.rightLabel != null) b.appendChild(el('span', 'right', String(it.rightLabel)));
      if (it.submenu) b.appendChild(el('span', 'chev', '›'));
      b.addEventListener('mouseenter', () => { menuSel = i; paintSel(); });
      b.addEventListener('click', () => { menuSel = i; pick(); });
      box.appendChild(b);
    });
    paintSel();
  }
  function firstEnabled(items) {
    let i = 0;
    while (items[i] && items[i].disabled && i < items.length - 1) i++;
    return i;
  }
  function pick() {
    const m = menuNow();
    const it = m && m.items && m.items[menuSel];
    if (!it || it.disabled) return;
    if (it.submenu) {
      menuStack.push(it.submenu);
      menuSel = firstEnabled(it.submenu.items || []);
      renderMenu();
      return;
    }
    settle(it.value !== undefined ? it.value : it);
  }
  function menuBack() {
    if (menuStack.length > 1) {
      menuStack.pop();
      menuSel = firstEnabled(menuNow().items || []);
      renderMenu();
    } else settle(null);
  }
  function menuMove(dir) {
    const items = (menuNow() && menuNow().items) || [];
    if (!items.length) return;
    for (let n = 0; n < items.length; n++) {
      menuSel = (menuSel + dir + items.length) % items.length;
      if (!items[menuSel].disabled) break;
    }
    paintSel();
  }
  $('menu-back').addEventListener('click', menuBack);
  // "keepInput" menu: the page does not have the keyboard, the script sends the keys.
  api.on('menu:key', (key) => {
    if ($('menu').classList.contains('hidden')) return;
    if (key === 'up') menuMove(-1);
    else if (key === 'down') menuMove(1);
    else if (key === 'enter') pick();
    else if (key === 'back') menuBack();
  });
  api.on('modal:menu', (opts) => {
    const p = open();
    menuStack = [opts || {}];
    menuSel = firstEnabled((opts && opts.items) || []);
    $('menu').classList.toggle('keys', !!(opts && opts.keepInput));
    $('menu').dataset.keys = texts.ui_menu_keys || '';
    $('menu').classList.remove('hidden');
    document.body.classList.add('menu-open'); // the notifications make room
    renderMenu();
    return p;
  });

  // ---- input and confirmation
  let dialogKind = null;
  let dialogFields = [];
  function field(f) {
    const type = f.type || 'text';
    const wrap = el('label');
    wrap.appendChild(el('span', null, String(f.label || f.name || '')));
    let get;
    if (type === 'textarea') {
      const t = el('textarea');
      t.value = f.default == null ? '' : String(f.default);
      if (f.placeholder) t.placeholder = String(f.placeholder);
      wrap.appendChild(t);
      get = () => t.value;
    } else if (type === 'checkbox') {
      wrap.className = 'check' + (f.default ? ' on' : '');
      wrap.textContent = '';
      const box = el('span', 'box', f.default ? '✓' : '');
      wrap.appendChild(box);
      wrap.appendChild(el('span', null, String(f.label || f.name || '')));
      let on = !!f.default;
      wrap.addEventListener('click', (e) => { e.preventDefault(); on = !on; wrap.classList.toggle('on', on); box.textContent = on ? '✓' : ''; });
      get = () => on;
    } else if (type === 'select') {
      // No native <select> in LS:MP: buttons.
      const box = el('div', 'choices');
      const options = Array.isArray(f.options) ? f.options : [];
      let value = f.default !== undefined ? f.default : (options[0] ? options[0].value : null);
      options.forEach((o) => {
        const b = el('button', o.value === value ? 'on' : '', String(o.label == null ? o.value : o.label));
        b.type = 'button';
        b.addEventListener('click', (e) => { e.preventDefault(); value = o.value; box.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === b)); });
        box.appendChild(b);
      });
      wrap.appendChild(box);
      get = () => value;
    } else {
      const i = el('input');
      i.type = type === 'password' ? 'password' : 'text';
      if (type === 'number') {
        i.inputMode = 'numeric';
        i.addEventListener('input', () => { i.value = i.value.replace(/[^\d.,-]/g, ''); });
      }
      i.value = f.default == null ? '' : String(f.default);
      if (f.placeholder) i.placeholder = String(f.placeholder);
      if (f.maxLength) i.maxLength = Number(f.maxLength);
      wrap.appendChild(i);
      get = () => {
        if (type !== 'number') return i.value;
        const n = Number(i.value.replace(',', '.'));
        return i.value.trim() === '' || Number.isNaN(n) ? null : n;
      };
    }
    return { def: f, node: wrap, get };
  }
  function openDialog(kind, opts) {
    const p = open();
    dialogKind = kind;
    opts = opts || {};
    $('dialog-title').textContent = String(opts.title || (kind === 'confirm' ? T('ui_confirm') : ''));
    $('dialog-text').textContent = String(opts.text || '');
    $('dialog-error').textContent = '';
    $('dialog-ok').textContent = String(opts.submit || opts.confirm || (kind === 'confirm' ? T('ui_yes') : T('ui_ok')));
    $('dialog-cancel').textContent = String(opts.cancel || (kind === 'confirm' ? T('ui_no') : T('ui_cancel')));
    const box = $('dialog-fields');
    box.textContent = '';
    dialogFields = kind === 'input' && Array.isArray(opts.fields) ? opts.fields.map(field) : [];
    dialogFields.forEach((f) => box.appendChild(f.node));
    $('dialog').classList.remove('hidden');
    // Without a text field, Enter validates.
    setTimeout(() => (box.querySelector('input, textarea') || $('dialog-ok')).focus(), 30);
    return p;
  }
  api.on('modal:input', (opts) => openDialog('input', opts));
  api.on('modal:confirm', (opts) => openDialog('confirm', opts));
  $('dialog-cancel').addEventListener('click', () => settle(dialogKind === 'confirm' ? false : null));
  // Enter still held from the menu before does not validate.
  $('dialog-form').addEventListener('keydown', (e) => { if (e.repeat && e.key === 'Enter') e.preventDefault(); });
  $('dialog-form').addEventListener('submit', (e) => {
    e.preventDefault();
    if (dialogKind === 'confirm') return settle(true);
    const out = {};
    for (const f of dialogFields) {
      const v = f.get();
      const d = f.def;
      const label = d.label || d.name;
      if (d.required && (v === null || v === '' || v === false)) { $('dialog-error').textContent = T('ui_required', label); return; }
      if (d.type === 'number' && v !== null) {
        if (d.min != null && v < d.min) { $('dialog-error').textContent = T('ui_min', label, d.min); return; }
        if (d.max != null && v > d.max) { $('dialog-error').textContent = T('ui_max', label, d.max); return; }
      }
      if (v !== null) out[d.name || label] = v;
    }
    settle(out);
  });

  // ---- settings: keys (an action, then press the wanted key)
  let listening = null;
  let settings = { actions: [] };
  function renderSettings() {
    const box = $('settings-list');
    box.textContent = '';
    let group = null;
    (settings.actions || []).forEach((a) => {
      if (a.group !== group) { group = a.group; box.appendChild(el('div', 'settings-group', String(group || ''))); }
      const row = el('div', 'settings-row' + (a.conflict ? ' conflict' : ''));
      row.appendChild(el('span', 'lbl', String(a.label || a.name)));
      const k = el('button', 'key' + (listening === a.name ? ' listening' : ''), listening === a.name ? T('ui_press_key') : String(a.keyLabel || '—'));
      k.type = 'button';
      k.addEventListener('click', () => { listening = a.name; $('settings-error').textContent = ''; renderSettings(); });
      row.appendChild(k);
      if (!a.isDefault) {
        const r = el('button', 'reset', T('ui_default'));
        r.type = 'button';
        r.addEventListener('click', async () => {
          try { const res = await api.call('keys:reset', a.name); if (res && res.actions) settings.actions = res.actions; } catch (e) { log('keys:reset ' + (e.code || e.message)); }
          renderSettings();
        });
        row.appendChild(r);
      }
      box.appendChild(row);
    });
  }
  api.on('modal:settings', (opts) => {
    const p = open();
    settings = opts || { actions: [] };
    listening = null;
    $('settings-title').textContent = T('ui_keys_title');
    $('settings-help').textContent = T('ui_keys_help');
    $('settings-close').textContent = T('ui_close');
    $('settings-error').textContent = '';
    $('settings').classList.remove('hidden');
    renderSettings();
    return p;
  });
  $('settings-close').addEventListener('click', () => settle(true));

  // ---------------------------------------------------------------- progression
  let progressTimer = null;
  api.on('progress:start', (o) => {
    const fill = $('progress-fill');
    $('progress').classList.remove('hidden', 'cancelled');
    $('progress-label').textContent = String((o && o.label) || '');
    fill.style.transition = 'none';
    fill.style.width = '0%';
    void fill.offsetWidth;
    fill.style.transition = 'width ' + Math.max(100, Number(o && o.duration) || 1000) + 'ms linear';
    fill.style.width = '100%';
    clearTimeout(progressTimer);
  });
  api.on('progress:stop', (completed) => {
    const fill = $('progress-fill');
    if (!completed) {
      $('progress').classList.add('cancelled');
      fill.style.width = getComputedStyle(fill).width;
    }
    clearTimeout(progressTimer);
    progressTimer = setTimeout(() => $('progress').classList.add('hidden'), completed ? 150 : 700);
  });

  // ---------------------------------------------------------------- help: "[E] Open"
  // Card: ID card, badge, license (no focus, a few seconds).
  let cardTimer = null;
  api.on('card', (c) => {
    if (!c || typeof c !== 'object') return;
    const box = $('idcard');
    const photo = $('idcard-photo');
    photo.textContent = '';
    photo.style.backgroundImage = '';
    if (typeof c.photo === 'string' && /^data:image\/[a-z]+;base64,/.test(c.photo)) {
      photo.style.backgroundImage = 'url("' + c.photo + '")';
      photo.appendChild(document.createTextNode(' '));
    }
    $('idcard-title').textContent = String(c.title || '');
    $('idcard-sub').textContent = String(c.subtitle || '');
    const dl = $('idcard-fields');
    dl.textContent = '';
    (Array.isArray(c.fields) ? c.fields : []).slice(0, 12).forEach((f) => {
      const dt = document.createElement('dt'); dt.textContent = String(f.label || '');
      const dd = document.createElement('dd'); dd.textContent = String(f.value === undefined ? '' : f.value);
      dl.appendChild(dt); dl.appendChild(dd);
    });
    box.classList.remove('hidden', 'out');
    clearTimeout(cardTimer);
    cardTimer = setTimeout(() => {
      box.classList.add('out');
      setTimeout(() => box.classList.add('hidden'), 260);
    }, Math.max(2000, Math.min(30000, Number(c.duration) || 8000)));
  });
  // Key bar: drawn keys (letters of the player's keyboard) and icons.
  const ICONS = {
    wheel: '<svg viewBox="0 0 24 24"><rect x="6" y="2.5" width="12" height="19" rx="6"/><path d="M12 6.5v4"/><path d="M9.5 15.5l2.5 2 2.5-2"/></svg>',
    mouse: '<svg viewBox="0 0 24 24"><rect x="6" y="2.5" width="12" height="19" rx="6"/><path d="M12 2.5v7"/></svg>',
    lmb: '<svg viewBox="0 0 24 24"><rect x="6" y="2.5" width="12" height="19" rx="6"/><path d="M12 2.5v7H6.3" /><path d="M7 4.5h4v4H7z" fill="currentColor"/></svg>',
    rmb: '<svg viewBox="0 0 24 24"><rect x="6" y="2.5" width="12" height="19" rx="6"/><path d="M12 2.5v7h5.7"/><path d="M13 4.5h4v4h-4z" fill="currentColor"/></svg>',
    shift: '<svg viewBox="0 0 24 24"><path d="M12 3l8 8h-4.5v9h-7v-9H4z"/></svg>',
    space: '<svg viewBox="0 0 24 24"><path d="M3 10v5h18v-5"/></svg>',
    enter: '<svg viewBox="0 0 24 24"><path d="M19 5v7H6"/><path d="M10 8l-4 4 4 4"/></svg>',
  };
  const WORDS = { ctrl: 'Ctrl', alt: 'Alt', esc: 'Esc', tab: 'Tab' };
  api.on('keyhints', (list) => {
    const box = $('keyhints');
    if (!Array.isArray(list) || !list.length) { box.classList.add('hidden'); return; }
    box.textContent = '';
    list.forEach((h) => {
      const row = el('div', 'hint');
      const keys = el('div', 'hint-keys');
      (h.keys || []).forEach((k) => {
        const cap = el('span', 'keycap');
        if (k && k.icon && ICONS[k.icon]) { cap.innerHTML = ICONS[k.icon]; if (k.icon === 'space') cap.classList.add('wide'); }
        else cap.textContent = String((k && (k.text || WORDS[k.icon] || k.icon)) || '?');
        keys.appendChild(cap);
      });
      row.appendChild(keys);
      row.appendChild(el('span', null, String(h.label || '')));
      box.appendChild(row);
    });
    box.classList.remove('hidden');
  });

  api.on('textui', (text) => {
    const box = $('textui');
    if (!text) { box.classList.add('hidden'); return; }
    box.textContent = '';
    String(text).split(/(\[[^\]]{1,10}\])/).forEach((part) => {
      const m = part.match(/^\[([^\]]{1,10})\]$/);
      if (m) box.appendChild(el('kbd', null, m[1])); else if (part) box.appendChild(document.createTextNode(part));
    });
    box.classList.remove('hidden');
  });

  // ---------------------------------------------------------------- clavier
  document.addEventListener('keydown', (e) => {
    if (!$('settings').classList.contains('hidden')) {
      if (listening) {
        e.preventDefault();
        const name = listening;
        if (e.key === 'Escape') { listening = null; renderSettings(); return; }
        listening = null;
        api.call('keys:setByCode', name, e.code || '', e.key || '', e.keyCode || 0).then((res) => {
          if (res && res.actions) settings.actions = res.actions;
          $('settings-error').textContent = res && !res.ok ? String(res.err || '') : '';
          renderSettings();
        }).catch((err) => log('keys:set ' + (err.code || err.message)));
        return;
      }
      if (e.key === 'Escape') { e.preventDefault(); settle(true); }
      return;
    }
    if (!$('menu').classList.contains('hidden')) {
      if (e.key === 'ArrowDown') { e.preventDefault(); menuMove(1); return; }
      if (e.key === 'ArrowUp') { e.preventDefault(); menuMove(-1); return; }
      if (e.key === 'Enter') { e.preventDefault(); pick(); return; }
      if (e.key === 'Backspace' || e.key === 'Escape') { e.preventDefault(); menuBack(); return; }
    }
    if (e.key === 'Escape' && !$('dialog').classList.contains('hidden')) settle(dialogKind === 'confirm' ? false : null);
  });
})();
