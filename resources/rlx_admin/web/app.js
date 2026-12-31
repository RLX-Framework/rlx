// RLX Admin: the staff panel (F9). Every button asks the game (rpc below),
// and the server checks every permission again.
'use strict';

(() => {
  const api = window.lsmp;
  if (!api) return;
  const $ = (id) => document.getElementById(id);
  const el = (tag, cls, text) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = String(text);
    return e;
  };
  const clear = (n) => { while (n.firstChild) n.removeChild(n.firstChild); return n; };

  let texts = {};
  // "{1}": value 1; "{1|one|other}": the form for the number given as value 1
  // (French and Portuguese: 0 and 1 take the singular, like rlx/shared/i18n.lua).
  const isOne = (n) => ((lang === 'fr' || lang === 'pt') ? Math.abs(n) < 2 : n === 1);
  const T = (key, ...args) => (texts[key] || key)
    .replace(/\{(\d+)\|([^|{}]*)\|([^|{}]*)\}/g, (_, i, one, other) => (isOne(Number(args[i - 1]) || 0) ? one : other))
    .replace(/\{(\d+)\}/g, (_, i) => (args[i - 1] === undefined ? '' : String(args[i - 1])));
  const log = (t) => { try { api.emit('log', String(t)); } catch (e) { /* nothing */ } };
  window.addEventListener('error', (e) => log('JS: ' + e.message + ' @' + e.lineno));
  document.addEventListener('contextmenu', (e) => e.preventDefault());

  // Thousands separator of the server's language (init: lang).
  const SEPS = { en: ',', fr: ' ', es: '.', pt: '.', de: '.' };
  let lang = 'en';
  const money = (n) => String(Math.trunc(n || 0)).replace(/\B(?=(\d{3})+(?!\d))/g, SEPS[lang] || ' ');
  const ago = (at) => {
    const s = Math.max(0, Math.floor(Date.now() / 1000 - at));
    if (s < 60) return T('ago_s', s);
    if (s < 3600) return T('ago_m', Math.floor(s / 60));
    if (s < 86400) return T('ago_h', Math.floor(s / 3600));
    return T('ago_d', Math.floor(s / 86400));
  };
  const clock = (at) => { const d = new Date(at * 1000); return d.toLocaleDateString() + ' ' + d.toLocaleTimeString().slice(0, 5); };
  const duration = (s) => {
    s = Math.max(0, Math.floor(s || 0));
    const d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600), m = Math.floor((s % 3600) / 60);
    return (d ? d + T('unit_d') + ' ' : '') + (d || h ? h + T('unit_h') + ' ' : '') + m + T('unit_m');
  };

  // ------------------------------------------------------------------ calls
  async function rpc(name, args) {
    try { return (await api.call('rpc', name, args || {})) || { ok: false }; } catch (e) { log('rpc ' + name + ' ' + (e.code || e.message)); return { ok: false }; }
  }

  // ------------------------------------------------------------------ state
  let S = { me: null, perms: {}, players: [], lists: {}, reports: [], bans: [], stats: {}, names: false, blips: false, devinfo: false, god: false, dev: null };
  let tab = 'players';
  let selected = null;   // id of the selected player
  let detail = null;     // their details
  let sub = 'overview';  // sub-tab of the player
  let filter = 'all';
  let journal = [];
  const can = (a) => S.perms[a] === true;

  // Streamer mode: account numbers, positions, codes and addresses blurred
  // until the mouse is over them. Kept by the game's page.
  let streamer = false;
  try { streamer = window.localStorage.getItem('rlx_admin_streamer') === '1'; } catch (e) { streamer = false; }
  function setStreamer(on) {
    streamer = on === true;
    document.body.classList.toggle('streamer', streamer);
    try { window.localStorage.setItem('rlx_admin_streamer', streamer ? '1' : '0'); } catch (e) { /* private mode */ }
  }
  document.body.classList.toggle('streamer', streamer);
  const visible = () => !$('panel').classList.contains('hidden');

  async function act(action, args, after) {
    const r = await rpc('action', { action, args: args || {} });
    if (r && typeof r.names === 'boolean') S.names = r.names;
    if (r && typeof r.blips === 'boolean') S.blips = r.blips;
    if (r && typeof r.devinfo === 'boolean') S.devinfo = r.devinfo;
    if (r && r.extra && typeof r.extra.god === 'boolean') S.god = r.extra.god;
    if (r && r.ok && after) after(r);
    if (selected !== null && visible()) setTimeout(() => loadDetail(selected), 500);
    if (tab === 'self') renderSelf();
    if (tab === 'dev') renderDev();
    return r;
  }

  // ------------------------------------------------------------------ widgets
  // A button for an action; `danger`: a second click within 3 s confirms.
  function button(label, action, args, opts) {
    const o = opts || {};
    const b = el('button', 'btn' + (o.danger ? ' danger' : '') + (o.on ? ' on' : '') + (o.primary ? ' primary' : '') + (o.cls ? ' ' + o.cls : ''));
    b.type = 'button';
    const span = el('span', null, label);
    b.appendChild(span);
    if (action && !can(action)) { b.disabled = true; b.title = T('no_perm'); }
    let armed = false;
    b.addEventListener('click', () => {
      if (o.danger && !armed) {
        armed = true;
        b.classList.add('armed');
        span.textContent = T('confirm');
        setTimeout(() => { armed = false; b.classList.remove('armed'); span.textContent = label; }, 3000);
        return;
      }
      armed = false;
      b.classList.remove('armed');
      span.textContent = label;
      if (o.onClick) return o.onClick();
      const a = typeof args === 'function' ? args() : args;
      if (typeof args === 'function' && a === null) return;
      act(action, a, o.after);
    });
    return b;
  }

  function input(placeholder, value, opts) {
    const o = opts || {};
    const i = el('input', 'inp');
    i.type = o.password ? 'password' : 'text';
    i.placeholder = placeholder || '';
    i.spellcheck = false;
    i.autocomplete = 'off';
    if (o.number) {
      i.inputMode = 'numeric';
      i.addEventListener('input', () => { i.value = i.value.replace(o.decimal ? /[^\d.,-]/g : /[^\d]/g, ''); });
    }
    if (o.max) i.maxLength = o.max;
    if (value !== undefined && value !== null) i.value = String(value);
    return i;
  }
  const numOf = (i) => { const n = Number(String(i.value).replace(',', '.')); return i.value.trim() === '' || Number.isNaN(n) ? null : n; };

  // A list to choose from (the LS:MP pages have no native <select>): a button,
  // a list under it, a search field for long lists.
  let openPick = null;
  document.addEventListener('mousedown', (e) => {
    if (openPick && !openPick.contains(e.target)) { openPick.classList.remove('open'); openPick = null; }
  });
  function pick(options, value, opts) {
    const o = opts || {};
    const box = el('div', 'pick');
    const head = el('button', 'pick-head');
    head.type = 'button';
    const label = el('span', 'pick-label');
    head.appendChild(label);
    head.appendChild(el('span', 'pick-arrow', '▾'));
    box.appendChild(head);
    const drop = el('div', 'pick-drop');
    let search = null;
    if (options.length > 8 || o.search) {
      search = input(T('search_short'));
      search.classList.add('pick-search');
      drop.appendChild(search);
    }
    const list = el('div', 'pick-list');
    drop.appendChild(list);
    box.appendChild(drop);
    let current = value !== undefined ? value : (options[0] ? options[0].value : null);
    const paint = () => {
      const sel = options.find((x) => String(x.value) === String(current));
      label.textContent = sel ? sel.label : (o.placeholder || '—');
      label.classList.toggle('muted', !sel);
    };
    const fill = () => {
      clear(list);
      const q = search ? search.value.trim().toLowerCase() : '';
      const shown = options.filter((x) => !q || String(x.label).toLowerCase().includes(q) || String(x.value).toLowerCase().includes(q));
      if (!shown.length) list.appendChild(el('div', 'pick-empty', T('nothing')));
      shown.slice(0, 200).forEach((x) => {
        const it = el('button', 'pick-item' + (String(x.value) === String(current) ? ' on' : ''), x.label);
        it.type = 'button';
        if (x.hint) it.appendChild(el('small', null, x.hint));
        it.addEventListener('click', () => {
          current = x.value;
          paint();
          box.classList.remove('open');
          openPick = null;
          if (o.onChange) o.onChange(current);
        });
        list.appendChild(it);
      });
    };
    if (search) search.addEventListener('input', fill);
    head.addEventListener('click', () => {
      const wasOpen = box.classList.contains('open');
      if (openPick && openPick !== box) openPick.classList.remove('open');
      box.classList.toggle('open', !wasOpen);
      openPick = wasOpen ? null : box;
      if (!wasOpen) {
        fill();
        // Opens upwards near the bottom of the window.
        const r = box.getBoundingClientRect();
        box.classList.toggle('up', window.innerHeight - r.bottom < 260);
        if (search) { search.value = ''; fill(); setTimeout(() => search.focus(), 10); }
      }
    });
    paint();
    box.get = () => current;
    box.set = (v) => { current = v; paint(); };
    box.setOptions = (opts2, v) => { options = opts2; current = v !== undefined ? v : (options[0] ? options[0].value : null); paint(); };
    return box;
  }

  // Choices side by side (durations, weathers).
  function chips(options, value, onChange) {
    const box = el('div', 'chips');
    let current = value;
    const paint = () => box.querySelectorAll('button').forEach((b) => b.classList.toggle('on', b.dataset.v === String(current)));
    options.forEach((o) => {
      const b = el('button', 'chip-btn', o.label);
      b.type = 'button';
      b.dataset.v = String(o.value);
      b.addEventListener('click', () => { current = o.value; paint(); if (onChange) onChange(current); });
      box.appendChild(b);
    });
    paint();
    box.get = () => current;
    return box;
  }

  // A block with a title and content.
  function block(title, cls) {
    const b = el('div', 'block' + (cls ? ' ' + cls : ''));
    if (title) b.appendChild(el('h4', null, title));
    return b;
  }
  function row(...nodes) { const r = el('div', 'frow'); nodes.forEach((n) => n && r.appendChild(n)); return r; }
  function field(label, node) { const f = el('label', 'field'); f.appendChild(el('span', null, label)); f.appendChild(node); return f; }
  function kv(label, value, sensitive) {
    const d = el('div', 'kv' + (sensitive ? ' sensitive' : ''));
    d.appendChild(el('span', 'k', label));
    d.appendChild(el('span', 'v', value === undefined || value === null || value === '' ? '—' : value));
    return d;
  }
  function empty(text) { return el('div', 'empty', text); }

  const hoursLabel = (h) => (h === 0 ? T('permanent') : (h >= 48 && h % 24 === 0 ? T('days', h / 24) : T('hours', h)));

  // ------------------------------------------------------------------ open / close
  function applyTexts() {
    document.querySelectorAll('[data-t]').forEach((n) => { n.textContent = T(n.dataset.t); });
    document.querySelectorAll('[data-tp]').forEach((n) => { n.placeholder = T(n.dataset.tp); });
  }

  function opened(data) {
    S.me = data.me;
    S.perms = data.perms || {};
    S.players = data.players || [];
    S.lists = Object.assign({ jobs: [], gangs: [], items: [], accounts: [], licenses: [], weathers: [], banHours: [], jailMinutes: [], vehicles: [], pedModels: [], scenarios: [], effects: [] }, data.lists || {});
    S.reports = data.reports || [];
    S.bans = data.bans || [];
    S.stats = data.stats || {};
    S.god = data.god === true;
    if (typeof data.names === 'boolean') S.names = data.names;
    if (typeof data.blips === 'boolean') S.blips = data.blips;
    if (typeof data.devinfo === 'boolean') S.devinfo = data.devinfo;
    $('panel').classList.remove('hidden');
    document.querySelector('[data-tab="dev"]').classList.toggle('hidden', !can('devinfo'));
    document.querySelector('[data-tab="reports"]').classList.toggle('hidden', !can('reports'));
    document.querySelector('[data-tab="sanctions"]').classList.toggle('hidden', !can('unban') && !can('ban'));
    document.querySelector('[data-tab="journal"]').classList.toggle('hidden', !can('journal'));
    if (tab === 'dev' && !can('devinfo')) tab = 'players';
    showTab(tab);
    if (selected !== null) loadDetail(selected);
    if (tab === 'players') setTimeout(() => $('search').focus(), 30);
  }

  api.on('init', (cfg) => { texts = (cfg && cfg.texts) || {}; if (cfg && cfg.lang) lang = cfg.lang; applyTexts(); });
  api.on('open', opened);
  api.on('close', () => { $('panel').classList.add('hidden'); if (openPick) { openPick.classList.remove('open'); openPick = null; } });
  api.on('reports', (list) => { S.reports = list || []; renderBadges(); if (tab === 'reports') renderReports(); });
  $('close').addEventListener('click', () => api.emit('close'));
  document.addEventListener('keydown', (e) => {
    if (!visible()) return;
    if (e.key === 'F9') { e.preventDefault(); api.emit('close'); }
    if (e.key === 'Escape') {
      e.preventDefault();
      if (openPick) { openPick.classList.remove('open'); openPick = null; return; }
      api.emit('close');
    }
  });

  // Fresh data while the panel is open.
  setInterval(async () => {
    if (!visible()) return;
    const r = await rpc('players');
    if (!r || !r.ok) return;
    S.players = r.players || S.players;
    S.stats = r.stats || S.stats;
    if (r.reports) S.reports = r.reports;
    renderBadges();
    if (tab === 'players') renderPlayers();
    if (tab === 'server') renderStats();
    if (tab === 'reports') renderReports();
  }, 3000);

  // ------------------------------------------------------------------ tabs
  document.querySelectorAll('#tabs button').forEach((b) => b.addEventListener('click', () => showTab(b.dataset.tab)));

  function showTab(name) {
    tab = name;
    document.querySelectorAll('#tabs button').forEach((x) => x.classList.toggle('on', x.dataset.tab === name));
    ['players', 'reports', 'sanctions', 'self', 'server', 'dev', 'journal'].forEach((t) => $('tab-' + t).classList.toggle('hidden', t !== name));
    renderBadges();
    if (name === 'players') { renderPlayers(); renderDetail(); }
    if (name === 'reports') renderReports();
    if (name === 'sanctions') loadBans();
    if (name === 'self') renderSelf();
    if (name === 'server') renderServer();
    if (name === 'journal') loadJournal();
    if (name === 'dev') loadDev();
  }

  function renderBadges() {
    const n = S.reports.filter((r) => !r.takenBy).length;
    $('rep-count').textContent = String(n);
    $('rep-count').classList.toggle('hidden', n === 0);
    $('pl-count').textContent = String(S.players.length);
  }

  // ------------------------------------------------------------------ players
  $('search').addEventListener('input', renderPlayers);
  document.querySelectorAll('#filters button').forEach((b) => b.addEventListener('click', () => {
    filter = b.dataset.f;
    document.querySelectorAll('#filters button').forEach((x) => x.classList.toggle('on', x === b));
    renderPlayers();
  }));

  function renderPlayers() {
    const ul = clear($('players'));
    const q = $('search').value.trim().toLowerCase();
    const list = S.players.filter((p) => {
      if (filter === 'dead' && !p.dead) return false;
      if (filter === 'duty' && !p.onDuty) return false;
      if (filter === 'afk' && !p.afk) return false;
      return !q || String(p.id) === q || (p.name || '').toLowerCase().includes(q) || (p.account || '').toLowerCase().includes(q) || (p.citizenid || '').toLowerCase().includes(q);
    });
    if (!list.length) { ul.appendChild(empty(T('nobody'))); return; }
    list.forEach((p) => {
      const li = el('button', 'pitem' + (p.id === selected ? ' on' : ''));
      li.type = 'button';
      li.appendChild(el('span', 'pid', String(p.id)));
      const col = el('span', 'pcol');
      col.appendChild(el('span', 'pname', p.name || p.account));
      col.appendChild(el('span', 'psub', p.name ? p.account + (p.job ? ' · ' + p.job : '') : T('not_loaded')));
      li.appendChild(col);
      if (p.staff) li.appendChild(el('span', 'mini-tag', T('tag_staff')));
      if (p.afk) li.appendChild(el('span', 'mini-tag warn', 'AFK'));
      if (p.dead) li.appendChild(el('span', 'dot bad', ''));
      else if (p.onDuty) li.appendChild(el('span', 'dot good', ''));
      li.addEventListener('click', () => { selected = p.id; detail = null; renderPlayers(); renderDetail(); loadDetail(p.id); });
      ul.appendChild(li);
    });
  }

  async function loadDetail(id) {
    const r = await rpc('player', { id });
    if (selected !== id) return;
    if (!r || !r.ok) { detail = null; selected = null; renderDetail(); renderPlayers(); return; }
    const first = !detail || detail.id !== id;
    detail = r.player;
    // Keeps what is being typed: only the overview is drawn again by the refresh.
    if (first || sub === 'overview' || sub === 'inventory' || sub === 'history') renderDetail();
    else renderHead();
  }

  const SUBS = [['overview', 'sub_overview'], ['inventory', 'sub_inventory'], ['job', 'sub_job'], ['give', 'sub_give'], ['sanction', 'sub_sanction'], ['history', 'sub_history']];

  function renderHead() {
    const head = $('phead');
    if (!head || !detail) return;
    clear(head);
    const p = detail;
    const title = el('div', 'ptitle');
    title.appendChild(el('h3', null, p.name || p.account));
    title.appendChild(el('span', 'tag', '#' + p.id));
    if (p.dead) title.appendChild(el('span', 'tag bad', T('dead')));
    if (p.afk) title.appendChild(el('span', 'tag warn', 'AFK'));
    if (p.jail) title.appendChild(el('span', 'tag warn', T('in_jail', Math.ceil(p.jail / 60))));
    if (p.job) title.appendChild(el('span', 'tag' + (p.job.onDuty ? ' good' : ''), p.job.onDuty ? T('on_duty') : T('off_duty')));
    head.appendChild(title);
    head.appendChild(el('div', 'psubline', p.account + (p.citizenid ? ' · ' + p.citizenid : '') + (p.job ? ' · ' + p.job.label + ' — ' + p.job.gradeLabel : '')));
  }

  function renderDetail() {
    const box = clear($('detail'));
    if (selected === null) { box.appendChild(empty(T('pick_player'))); return; }
    if (!detail) { box.appendChild(empty(T('loading'))); return; }
    const head = el('div', 'phead');
    head.id = 'phead';
    box.appendChild(head);
    renderHead();
    const nav = el('div', 'subtabs');
    SUBS.forEach(([key, label]) => {
      if (!detail.citizenid && (key === 'inventory' || key === 'job' || key === 'give')) return;
      const b = el('button', key === sub ? 'on' : '', T(label));
      b.type = 'button';
      b.addEventListener('click', () => { sub = key; renderDetail(); });
      nav.appendChild(b);
    });
    box.appendChild(nav);
    const body = el('div', 'subbody');
    box.appendChild(body);
    if (!detail.citizenid && (sub === 'inventory' || sub === 'job' || sub === 'give')) sub = 'overview';
    ({ overview, inventory, job: jobTab, give, sanction, history })[sub](body, detail);
  }

  function overview(body, p) {
    const id = p.id;
    const grid = el('div', 'kvgrid');
    grid.appendChild(kv(T('account'), p.account));
    grid.appendChild(kv(T('lsmp_id'), p.lsmpId, true));
    grid.appendChild(kv(T('citizenid'), p.citizenid));
    grid.appendChild(kv(T('dob'), p.dob));
    grid.appendChild(kv(T('job'), p.job ? p.job.label + ' — ' + p.job.gradeLabel : null));
    grid.appendChild(kv(T('gang'), p.gang && p.gang.name !== 'none' ? p.gang.label + ' — ' + p.gang.gradeLabel : null));
    (p.accounts || []).forEach((a) => grid.appendChild(kv(a.label, money(a.money) + ' $')));
    grid.appendChild(kv(T('position'), p.coords ? p.coords.x + ', ' + p.coords.y + ', ' + p.coords.z : null, true));
    grid.appendChild(kv(T('dimension'), p.dimension));
    if (p.ping !== undefined) grid.appendChild(kv(T('ping'), p.ping + ' ms'));
    if (p.playtime !== undefined) grid.appendChild(kv(T('playtime'), duration(p.playtime)));
    if (p.session !== undefined) grid.appendChild(kv(T('session'), duration(p.session)));
    if (p.holding) grid.appendChild(kv(T('holding'), String(p.holding)));
    body.appendChild(grid);

    const quick = block(T('quick'));
    const g = el('div', 'actions');
    g.appendChild(button(T('a_goto'), 'goto', { id }));
    g.appendChild(button(T('a_bring'), 'bring', { id }));
    g.appendChild(button(T('a_revive'), 'revive', { id }));
    g.appendChild(button(T('a_heal'), 'heal', { id }));
    g.appendChild(button(T('a_feed'), 'feed', { id }));
    g.appendChild(button(T('a_freeze'), 'freeze', { id }));
    if (p.jail) g.appendChild(button(T('a_unjail'), 'unjail', { id }));
    // Watch live: a spectator camera that follows them.
    g.appendChild(button(T('a_spectate'), 'spectate', { id }, { primary: true }));
    g.appendChild(button(T('a_kill'), 'kill', { id }, { danger: true }));
    quick.appendChild(g);
    body.appendChild(quick);
  }

  function itemLabel(name) { const it = S.lists.items.find((x) => x.name === name); return it ? it.label : name; }

  function inventory(body, p) {
    const id = p.id;
    const cols = el('div', 'cols2');
    const inv = block(T('inventory'));
    if (!(p.inventory || []).length) inv.appendChild(empty(T('empty')));
    (p.inventory || []).forEach((it) => {
      const r = el('div', 'line');
      r.appendChild(el('span', 'grow', it.label));
      r.appendChild(el('b', null, 'x' + it.count));
      r.appendChild(button(T('remove'), 'removeitem', () => ({ id, item: it.name, count: it.count }), { cls: 'small', danger: true }));
      inv.appendChild(r);
    });
    if ((p.inventory || []).length) inv.appendChild(row(button(T('a_clearinv'), 'clearinventory', { id }, { danger: true })));
    cols.appendChild(inv);
    const right = el('div', 'stack');
    const w = block(T('weapons'));
    if (!(p.weapons || []).length) w.appendChild(empty(T('empty')));
    (p.weapons || []).forEach((x) => {
      const r = el('div', 'line');
      r.appendChild(el('span', 'grow', String(x.name).replace(/^WEAPON_/, '')));
      r.appendChild(el('b', null, String(x.ammo || 0)));
      w.appendChild(r);
    });
    if ((p.weapons || []).length) w.appendChild(row(button(T('a_clearweapons'), 'clearweapons', { id }, { danger: true })));
    right.appendChild(w);
    const lic = block(T('licenses'));
    if (!(p.licenses || []).length) lic.appendChild(empty(T('none')));
    (p.licenses || []).forEach((l) => {
      const r = el('div', 'line');
      r.appendChild(el('span', 'grow', l.label || l.name));
      r.appendChild(button(T('remove'), 'removelicense', { id, license: l.name }, { cls: 'small', danger: true }));
      lic.appendChild(r);
    });
    const licPick = pick(S.lists.licenses.map((l) => ({ label: l.label, value: l.name })));
    lic.appendChild(row(licPick, button(T('add'), 'givelicense', () => ({ id, license: licPick.get() }))));
    right.appendChild(lic);
    cols.appendChild(right);
    body.appendChild(cols);
  }

  // A job (or gang) and its grades: the grades follow the chosen job.
  function gradePicker(groups, name, grade) {
    const gradesOf = (n) => { const j = groups.find((x) => x.name === n); return (j ? j.grades : []).map((g) => ({ label: g.grade + ' — ' + g.label, value: g.grade })); };
    const gradePick = pick(gradesOf(name), grade);
    const groupPick = pick(groups.map((j) => ({ label: j.label, value: j.name, hint: j.name })), name, {
      search: true,
      onChange: (n) => { const opts = gradesOf(n); gradePick.setOptions(opts, opts.length ? opts[0].value : null); },
    });
    return [groupPick, gradePick];
  }

  function jobTab(body, p) {
    const id = p.id;
    const jb = block(T('f_setjob'));
    const [jp, gp] = gradePicker(S.lists.jobs, p.job && p.job.name, p.job && p.job.grade);
    jb.appendChild(row(field(T('job'), jp), field(T('grade'), gp)));
    jb.appendChild(row(button(T('apply'), 'setjob', () => ({ id, job: jp.get(), grade: gp.get() }), { primary: true })));
    body.appendChild(jb);
    if ((S.lists.gangs || []).length) {
      const gb = block(T('f_setgang'));
      const [gangPick, gangGrade] = gradePicker(S.lists.gangs, p.gang && p.gang.name, p.gang && p.gang.grade);
      gb.appendChild(row(field(T('gang'), gangPick), field(T('grade'), gangGrade)));
      gb.appendChild(row(button(T('apply'), 'setgang', () => ({ id, gang: gangPick.get(), grade: gangGrade.get() }), { primary: true })));
      body.appendChild(gb);
    }
  }

  function give(body, p) {
    const id = p.id;
    const cols = el('div', 'cols2');
    const ib = block(T('f_giveitem'));
    const itemPick = pick(S.lists.items.map((i) => ({ label: i.label, value: i.name, hint: i.name })), undefined, { search: true });
    const count = input(T('count'), 1, { number: true });
    ib.appendChild(row(field(T('item'), itemPick), field(T('count'), count)));
    ib.appendChild(row(button(T('give'), 'giveitem', () => ({ id, item: itemPick.get(), count: numOf(count) }), { primary: true })));
    cols.appendChild(ib);
    const mb = block(T('f_money'));
    const accPick = pick(S.lists.accounts.map((a) => ({ label: a.label, value: a.name })), 'bank');
    const amount = input(T('amount'), 1000, { number: true });
    mb.appendChild(row(field(T('account_kind'), accPick), field(T('amount'), amount)));
    mb.appendChild(row(
      button(T('give'), 'givemoney', () => ({ id, account: accPick.get(), amount: numOf(amount) }), { primary: true }),
      button(T('set_to'), 'setmoney', () => ({ id, account: accPick.get(), amount: numOf(amount) }), { danger: true }),
    ));
    cols.appendChild(mb);
    const wb = block(T('f_weapon'));
    const weapon = input('pistol, carbinerifle...', '', { max: 40 });
    const ammo = input(T('ammo'), 120, { number: true });
    wb.appendChild(row(field(T('weapon'), weapon), field(T('ammo'), ammo)));
    wb.appendChild(row(button(T('give'), 'giveweapon', () => ({ id, weapon: weapon.value.trim().toLowerCase().replace(/^weapon_/, ''), ammo: numOf(ammo) }), { primary: true })));
    cols.appendChild(wb);
    const vb = block(T('f_givecar'));
    const car = pick((S.lists.vehicles || []).map((v) => ({ label: v, value: v })), (S.lists.vehicles || [])[0]);
    const carFree = input(T('model_other'), '', { max: 32 });
    vb.appendChild(row(field(T('model'), car), field(T('model_other'), carFree)));
    vb.appendChild(row(button(T('give'), 'givecar', () => ({ id, model: carFree.value.trim() || car.get() }), { primary: true })));
    cols.appendChild(vb);
    body.appendChild(cols);
  }

  function sanction(body, p) {
    const id = p.id;
    const cols = el('div', 'cols2');
    const mb = block(T('f_message'));
    const msg = input(T('message'), '', { max: 200 });
    mb.appendChild(msg);
    mb.appendChild(row(
      button(T('send_private'), 'message', () => ({ id, message: msg.value })),
      button(T('send_warn'), 'warn', () => ({ id, message: msg.value }), { cls: 'warnbtn' }),
    ));
    cols.appendChild(mb);
    const jb = block(T('f_jail'));
    const minutes = chips((S.lists.jailMinutes || [10]).map((m) => ({ label: m + ' min', value: m })), (S.lists.jailMinutes || [10])[1] || 10);
    const jailWhy = input(T('reason'), '', { max: 80 });
    jb.appendChild(minutes);
    jb.appendChild(jailWhy);
    jb.appendChild(row(button(T('send_jail'), 'jail', () => ({ id, minutes: minutes.get(), reason: jailWhy.value }))));
    cols.appendChild(jb);
    const kb = block(T('f_kick'));
    const kickWhy = input(T('reason'), '', { max: 120 });
    kb.appendChild(kickWhy);
    kb.appendChild(row(button(T('f_kick'), 'kick', () => ({ id, reason: kickWhy.value }), { danger: true })));
    cols.appendChild(kb);
    const bb = block(T('f_ban'));
    const hours = chips((S.lists.banHours || []).map((h) => ({ label: hoursLabel(h), value: h })), (S.lists.banHours || [24])[1]);
    const banWhy = input(T('reason'), '', { max: 120 });
    bb.appendChild(hours);
    bb.appendChild(banWhy);
    bb.appendChild(row(button(T('f_ban'), 'ban', () => ({ id, hours: hours.get(), reason: banWhy.value }), { danger: true })));
    cols.appendChild(bb);
    body.appendChild(cols);
    const nb = block(T('f_note'));
    const note = input(T('note_hint'), '', { max: 300 });
    nb.appendChild(row(note, button(T('save'), 'note', () => ({ id, text: note.value }))));
    body.appendChild(nb);
  }

  const KINDS = { warn: 'warn', kick: 'bad', ban: 'bad', unban: 'good', jail: 'warn', note: '' };
  function historyList(list) {
    const box = el('div', 'hlist');
    if (!list.length) { box.appendChild(empty(T('no_history'))); return box; }
    list.forEach((h) => {
      const r = el('div', 'hitem');
      r.appendChild(el('span', 'tag ' + (KINDS[h.kind] || ''), T('h_' + h.kind)));
      const c = el('div', 'grow');
      c.appendChild(el('div', 'htext', h.text || '-'));
      c.appendChild(el('div', 'hmeta', T('h_by', h.by || '?', clock(h.at)) + (h.until ? ' · ' + T('until', clock(h.until)) : '')));
      r.appendChild(c);
      box.appendChild(r);
    });
    return box;
  }

  function history(body, p) { body.appendChild(historyList(p.history || [])); }

  // ------------------------------------------------------------------ reports
  // Tickets of the core: the answer being typed survives a refresh of the list.
  const drafts = {};
  function renderReports() {
    const active = document.activeElement;
    const focused = active && active.dataset ? active.dataset.rid : null;
    const ul = clear($('reports'));
    if (!S.reports.length) { ul.appendChild(empty(T('no_reports'))); return; }
    S.reports.forEach((r) => {
      const li = el('div', 'report' + (r.takenBy ? ' taken' : ''));
      const head = el('div', 'rhead');
      head.appendChild(el('b', null, '#' + r.id));
      head.appendChild(el('span', 'grow', r.name));
      head.appendChild(el('span', 'muted', ago(r.at)));
      li.appendChild(head);
      li.appendChild(el('div', 'rmsg', r.message));
      const tags = el('div', 'rtags');
      if (r.category && r.category !== 'general') tags.appendChild(el('span', 'tag', r.categoryLabel || r.category));
      if (r.target) tags.appendChild(el('span', 'tag', T('r_target', r.target)));
      if (r.takenBy) tags.appendChild(el('span', 'tag good', T('r_taken', r.takenBy)));
      if (r.left) tags.appendChild(el('span', 'tag bad', T('r_left')));
      if (tags.childElementCount) li.appendChild(tags);
      if (r.messages && r.messages.length) {
        const thread = el('div', 'rthread');
        r.messages.forEach((m) => {
          const line = el('div', 'rline' + (m.from === 'staff' ? ' staff' : ''));
          line.appendChild(el('b', null, m.name));
          line.appendChild(el('span', null, m.text));
          thread.appendChild(line);
        });
        li.appendChild(thread);
      }
      const field = input(T('r_reply_ph'), drafts[r.id] || '', { max: 500 });
      field.dataset.rid = String(r.id);
      field.addEventListener('input', () => { drafts[r.id] = field.value; });
      const send = () => {
        const t = field.value.trim();
        if (!t) return;
        delete drafts[r.id];
        act('reports', { report: r.id, op: 'reply', text: t });
      };
      field.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); send(); } });
      const reply = el('div', 'rreply');
      reply.appendChild(field);
      reply.appendChild(button(T('r_send'), 'reports', null, { onClick: send }));
      li.appendChild(reply);
      const actions = el('div', 'actions');
      if (!r.takenBy) actions.appendChild(button(T('r_take'), 'reports', { report: r.id, op: 'take' }, { primary: true }));
      if (!r.left && r.source !== undefined && r.source !== null) {
        actions.appendChild(button(T('a_goto'), 'goto', { id: r.source }));
        actions.appendChild(button(T('a_bring'), 'bring', { id: r.source }));
        actions.appendChild(button(T('r_open'), null, null, { onClick: () => { selected = r.source; detail = null; sub = 'overview'; showTab('players'); loadDetail(r.source); } }));
      }
      // The text of the field goes with the closing, as a note to the player.
      const close = button(T('r_close'), 'reports', () => { const note = field.value.trim(); delete drafts[r.id]; return { report: r.id, op: 'close', note }; });
      close.title = T('r_close_hint');
      actions.appendChild(close);
      li.appendChild(actions);
      ul.appendChild(li);
      if (focused === String(r.id)) { field.focus(); field.setSelectionRange(field.value.length, field.value.length); }
    });
  }

  // ------------------------------------------------------------------ sanctions
  async function loadBans() {
    const r = await rpc('bans');
    if (r && r.ok) S.bans = r.bans || [];
    renderSanctions();
  }

  function renderSanctions() {
    const box = clear($('sanctions'));
    const list = block(T('bans_title'));
    if (!S.bans.length) list.appendChild(empty(T('no_bans')));
    S.bans.slice().reverse().forEach((b) => {
      const r = el('div', 'hitem');
      r.appendChild(el('span', 'tag bad', b.until ? T('until', clock(b.until)) : T('permanent')));
      const c = el('div', 'grow');
      const who = el('div', 'htext', (b.name || b.account || '?') + ' · ');
      who.appendChild(el('span', 'sensitive', T('lsmp_id') + ' ' + b.lsmpId));
      c.appendChild(who);
      c.appendChild(el('div', 'hmeta', (b.reason || '-') + ' · ' + T('h_by', b.by || '?', clock(b.at))));
      r.appendChild(c);
      r.appendChild(button(T('unban'), 'unban', { account: b.lsmpId }, { cls: 'small', after: loadBans }));
      list.appendChild(r);
    });
    box.appendChild(list);
    const ub = block(T('sv_unban'));
    const account = input(T('lsmp_account'), '', { number: true, max: 20 });
    ub.appendChild(row(account, button(T('unban'), 'unban', () => ({ account: numOf(account) }), { after: loadBans })));
    ub.appendChild(el('p', 'hint', T('unban_hint')));
    box.appendChild(ub);
  }

  // ------------------------------------------------------------------ me (game)
  async function refreshCoords() {
    try {
      const c = await api.call('coords');
      const line = $('coords-line');
      if (c && line) line.textContent = c.x + ', ' + c.y + ', ' + c.z + '   ·   ' + c.heading + '°';
    } catch (e) { /* nothing */ }
  }

  function copyText(t) {
    const area = el('textarea');
    area.value = t;
    area.style.position = 'fixed';
    area.style.opacity = '0';
    document.body.appendChild(area);
    area.select();
    let ok = false;
    try { ok = document.execCommand('copy'); } catch (e) { ok = false; }
    area.remove();
    return ok;
  }

  function renderSelf() {
    const box = clear($('self'));
    const sm = block(T('streamer_title'));
    sm.appendChild(el('p', 'hint', T('streamer_hint')));
    sm.appendChild(row(button(T('streamer_mode'), null, null, { on: streamer, onClick: () => { setStreamer(!streamer); renderSelf(); } })));
    box.appendChild(sm);
    const modes = block(T('self_modes'));
    const g = el('div', 'actions');
    g.appendChild(button(T('s_noclip'), 'noclip'));
    g.appendChild(button(T('s_god'), 'god', null, { on: S.god }));
    g.appendChild(button(T('s_names'), 'names', null, { on: S.names }));
    g.appendChild(button(T('s_blips'), 'blips', null, { on: S.blips }));
    modes.appendChild(g);
    box.appendChild(modes);
    const tools = block(T('self_tools'));
    const t = el('div', 'actions');
    t.appendChild(button(T('s_tpm'), 'tpm'));
    t.appendChild(button(T('s_heal'), 'heal', () => ({ id: S.me })));
    t.appendChild(button(T('s_revive'), 'revive', () => ({ id: S.me })));
    t.appendChild(button(T('s_fix'), 'fix'));
    t.appendChild(button(T('s_dv'), 'dv'));
    tools.appendChild(t);
    box.appendChild(tools);
    const cols = el('div', 'cols2');
    const vb = block(T('s_car'));
    const car = pick((S.lists.vehicles || []).map((v) => ({ label: v, value: v })), (S.lists.vehicles || [])[0]);
    const free = input(T('model_other'), '', { max: 32 });
    vb.appendChild(row(field(T('model'), car), field(T('model_other'), free)));
    vb.appendChild(row(button(T('spawn'), 'car', () => ({ model: free.value.trim() || car.get() }), { primary: true })));
    cols.appendChild(vb);
    const tp = block(T('s_tp'));
    const x = input('X', '', { number: true, decimal: true }), y = input('Y', '', { number: true, decimal: true }), z = input('Z', '', { number: true, decimal: true });
    tp.appendChild(row(x, y, z));
    tp.appendChild(row(button(T('go'), 'tp', () => ({ x: numOf(x), y: numOf(y), z: numOf(z) }), { primary: true })));
    cols.appendChild(tp);
    box.appendChild(cols);
    const pos = block(T('s_coords'));
    const line = el('div', 'coords');
    line.id = 'coords-line';
    pos.appendChild(line);
    const copies = el('div', 'actions');
    const copy = (fmt) => async () => {
      const c = await api.call('coords');
      if (!c) return;
      const s = fmt === 'vec4' ? `vector4(${c.x}, ${c.y}, ${c.z}, ${c.heading})` : fmt === 'lua' ? `{ x = ${c.x}, y = ${c.y}, z = ${c.z}, heading = ${c.heading} }` : `${c.x}, ${c.y}, ${c.z}`;
      line.textContent = copyText(s) ? T('copied', s) : s;
    };
    copies.appendChild(button(T('copy_xyz'), null, null, { onClick: copy('xyz') }));
    copies.appendChild(button(T('copy_lua'), null, null, { onClick: copy('lua') }));
    copies.appendChild(button(T('copy_vec4'), null, null, { onClick: copy('vec4') }));
    pos.appendChild(copies);
    box.appendChild(pos);
    refreshCoords();
  }

  // ------------------------------------------------------------------ server
  function renderStats() {
    const box = $('stats');
    if (!box) return;
    clear(box);
    const s = S.stats || {};
    const card = (label, value, cls) => { const c = el('div', 'stat ' + (cls || '')); c.appendChild(el('b', null, value)); c.appendChild(el('span', null, label)); return c; };
    box.appendChild(card(T('st_players'), String(s.players || 0)));
    box.appendChild(card(T('st_loaded'), String(s.loaded || 0)));
    box.appendChild(card(T('st_duty'), String(s.onDuty || 0), 'good'));
    box.appendChild(card(T('st_dead'), String(s.dead || 0), s.dead ? 'bad' : ''));
    box.appendChild(card(T('st_reports'), String(s.reports || 0), s.reports ? 'warn' : ''));
    box.appendChild(card(T('st_afk'), String(s.afk || 0), s.afk ? 'warn' : ''));
    box.appendChild(card(T('st_uptime'), duration(s.uptime)));
    box.appendChild(card(T('st_version'), 'RLX ' + (s.version || '?')));
  }

  function renderServer() {
    const box = clear($('server'));
    const stats = el('div', 'stats');
    stats.id = 'stats';
    box.appendChild(stats);
    renderStats();
    const cols = el('div', 'cols2');
    const an = block(T('sv_announce'));
    const text = input(T('message'), '', { max: 200 });
    an.appendChild(text);
    an.appendChild(row(button(T('send'), 'announce', () => ({ text: text.value }), { primary: true, after: () => { text.value = ''; } })));
    cols.appendChild(an);
    const wb = block(T('sv_weather'));
    const weather = chips((S.lists.weathers || []).map((w) => ({ label: w === 'auto' ? T('auto') : w, value: w })), 'auto');
    wb.appendChild(weather);
    wb.appendChild(row(button(T('apply'), 'weather', () => ({ weather: weather.get() }), { primary: true })));
    cols.appendChild(wb);
    if ((S.lists.seasons || []).length) {
      const sn = block(T("sv_season"));
      sn.appendChild(el("p", "hint", T("season_hint")));
      const seasons = chips(S.lists.seasons.concat(["auto"]).map((s) => ({ label: s === "auto" ? T("auto") : (T("s_" + s) === "s_" + s ? s : T("s_" + s)), value: s })), "winter");
      sn.appendChild(seasons);
      sn.appendChild(row(button(T("apply"), "season", () => ({ season: seasons.get() }), { primary: true })));
      const depth = input(T("snow_depth"), 22, { number: true, max: 2 });
      sn.appendChild(row(
        button(T("snow_on"), "snow", { op: "on" }),
        button(T("snow_off"), "snow", { op: "off" }),
        button(T("snow_clear"), "snow", { op: "clear" }),
      ));
      sn.appendChild(row(field(T("snow_depth"), depth), button(T("apply"), "snow", () => ({ op: "depth", depth: numOf(depth) }))));
      cols.appendChild(sn);
    }
    const tb = block(T('sv_time'));
    const hour = input(T('hour'), 12, { number: true, max: 2 });
    const minute = input(T('minute'), 0, { number: true, max: 2 });
    tb.appendChild(row(field(T('hour'), hour), field(T('minute'), minute)));
    tb.appendChild(row(
      button(T('apply'), 'time', () => ({ hour: numOf(hour), minute: numOf(minute) || 0 }), { primary: true }),
      button(T('t_freeze'), 'time', { op: 'freeze' }),
      button(T('t_play'), 'time', { op: 'play' }),
      button(T('auto'), 'time', { op: 'auto' }),
    ));
    cols.appendChild(tb);
    const sb = block(T('sv_save'));
    sb.appendChild(el('p', 'hint', T('save_hint')));
    sb.appendChild(row(button(T('sv_save'), 'save')));
    cols.appendChild(sb);
    box.appendChild(cols);
    const all = block(T('sv_all'));
    all.appendChild(el('p', 'hint', T('sv_all_hint')));
    const ag = el('div', 'actions');
    ag.appendChild(button(T('all_revive'), 'reviveall', {}));
    ag.appendChild(button(T('all_heal'), 'healall', {}));
    ag.appendChild(button(T('all_feed'), 'feedall', {}));
    const kickWhy = input(T('reason'), '', { max: 120 });
    ag.appendChild(button(T('all_kick'), 'kickall', () => ({ reason: kickWhy.value }), { danger: true }));
    all.appendChild(ag);
    all.appendChild(kickWhy);
    box.appendChild(all);
    const staff = block(T('sv_staff'));
    const list = (S.stats && S.stats.staff) || [];
    if (!list.length) staff.appendChild(empty(T('nobody')));
    list.forEach((n) => staff.appendChild(el('div', 'line', n)));
    box.appendChild(staff);
  }

  // ------------------------------------------------------------------ journal
  async function loadJournal() {
    const r = await rpc('action', { action: 'journal', args: {} });
    journal = (r && r.ok && r.extra && r.extra.journal) || [];
    const box = clear($('journal'));
    if (!journal.length) { box.appendChild(empty(T('no_journal'))); return; }
    journal.forEach((j) => {
      const r2 = el('div', 'jitem');
      r2.appendChild(el('span', 'jtime', clock(j.at)));
      r2.appendChild(el('span', 'jwho', j.by));
      r2.appendChild(el('span', 'tag', T('act_' + j.action) !== 'act_' + j.action ? T('act_' + j.action) : j.action));
      r2.appendChild(el('span', 'jdetail', j.detail || ''));
      box.appendChild(r2);
    });
  }

  // ------------------------------------------------------------------ dev
  async function loadDev() {
    const r = await rpc('dev');
    if (r && r.ok) S.dev = r.dev;
    renderDev();
  }

  function renderDev() {
    const box = clear($('dev'));
    const d = S.dev || {};
    const view = block(T('dev_view'));
    view.appendChild(el('p', 'hint', T('dev_view_hint')));
    view.appendChild(row(button(T('dev_info'), 'devinfo', null, { on: S.devinfo })));
    box.appendChild(view);
    const cols = el('div', 'cols2');
    // Clear an area.
    const cz = block(T('dev_clear'));
    const radius = chips([25, 50, 100, 250].map((r) => ({ label: r + ' m', value: r })), 50);
    cz.appendChild(el('p', 'hint', T('dev_clear_hint')));
    cz.appendChild(radius);
    cz.appendChild(row(button(T('dev_clear_go'), 'clearzone', () => ({ radius: radius.get() }), { danger: true })));
    cols.appendChild(cz);
    // NPC.
    const pb = block(T('dev_ped'));
    const model = pick((S.lists.pedModels || []).map((m) => ({ label: m, value: m })), (S.lists.pedModels || [])[0], { search: true });
    const scen = pick([{ label: T('dev_none'), value: '' }].concat((S.lists.scenarios || []).map((s) => ({ label: s.replace(/^WORLD_HUMAN_/, '').toLowerCase(), value: s }))), '');
    const behave = chips([['idle', T('dev_idle')], ['wander', T('dev_wander')], ['guard', T('dev_guard')]].map(([v, l]) => ({ label: l, value: v })), 'idle');
    pb.appendChild(row(field(T('model'), model), field(T('dev_scenario'), scen)));
    pb.appendChild(behave);
    pb.appendChild(row(
      button(T('dev_ped_go'), 'spawnped', () => ({ model: model.get(), scenario: scen.get() || undefined, behavior: behave.get() }), { primary: true }),
      button(T('dev_ped_remove'), 'removeped', {}),
    ));
    cols.appendChild(pb);
    // Object.
    const ob = block(T('dev_prop'));
    const prop = input('prop_barrier_work05', 'prop_barrier_work05', { max: 48 });
    ob.appendChild(el('p', 'hint', T('dev_prop_hint')));
    ob.appendChild(row(prop, button(T('dev_prop_go'), 'spawnprop', () => ({ model: prop.value.trim() }), { primary: true })));
    ob.appendChild(row(button(T('dev_prop_remove'), 'removeprop', {})));
    cols.appendChild(ob);
    // Living objects (RLX.DefineObject): each kind, its resource, how many.
    const lo = block(T('dev_objects_block'));
    const kinds = d.objectTypes || [];
    if (!kinds.length) lo.appendChild(el('p', 'hint', T('dev_objects_none')));
    kinds.forEach((k) => {
      const r = el('div', 'kindrow');
      r.appendChild(el('b', null, k.label || k.name));
      r.appendChild(el('span', 'muted', k.name + ' · ' + k.resource + ' · ' + T('dev_objects_count', k.count || 0)));
      r.appendChild(button(T('dev_object_goto'), 'gotoobject', { type: k.name }));
      lo.appendChild(r);
    });
    lo.appendChild(row(button(T('dev_object_remove'), 'removeobject', {}, { danger: true })));
    cols.appendChild(lo);
    // Effects and big message.
    const fx = block(T('dev_fx'));
    const fxPick = chips((S.lists.effects || []).map((f, k) => ({ label: f.label, value: k + 1 })), 1);
    fx.appendChild(fxPick);
    fx.appendChild(row(button(T('dev_fx_go'), 'effect', () => ({ index: fxPick.get() }))));
    const bt = input(T('dev_big_title'), '', { max: 60 });
    const bx = input(T('dev_big_text'), '', { max: 120 });
    fx.appendChild(row(bt, bx));
    fx.appendChild(row(button(T('dev_big_go'), 'bigmessage', () => ({ title: bt.value, text: bx.value }))));
    cols.appendChild(fx);
    box.appendChild(cols);
    // The server.
    const sv = block(T('dev_server'));
    const grid = el('div', 'kvgrid');
    const e = d.entities || {};
    grid.appendChild(kv(T('dev_vehicles'), String(e.vehicle || 0)));
    grid.appendChild(kv(T('dev_peds'), String(e.ped || 0)));
    grid.appendChild(kv(T('dev_objects'), String(e.object || 0)));
    const x = d.rlx || {};
    grid.appendChild(kv(T('dev_rlx_props'), String(x.props || 0)));
    grid.appendChild(kv(T('dev_rlx_objects'), String(x.objects || 0)));
    grid.appendChild(kv(T('dev_rlx_peds'), String(x.peds || 0)));
    grid.appendChild(kv(T('dev_rlx_screens'), String(x.screens || 0)));
    grid.appendChild(kv(T('dev_rlx_decals'), String(x.decals || 0)));
    grid.appendChild(kv(T('dev_rlx_routes'), String(x.routes || 0)));
    grid.appendChild(kv(T('dev_rlx_held'), String(x.held || 0)));
    grid.appendChild(kv(T('dev_jobs_items'), (x.jobs || 0) + ' / ' + (x.items || 0)));
    if (d.memory) grid.appendChild(kv(T('dev_memory'), Math.round(d.memory / 1024) + ' MB'));
    sv.appendChild(grid);
    sv.appendChild(el('p', 'hint', T('dev_profiler')));
    box.appendChild(sv);
    // Where RLX's time goes (rlx profile): the heaviest calls, hooks and queries.
    const p = d.profile || {};
    const pf = block(T('dev_perf'));
    pf.appendChild(el('p', 'hint', T('dev_perf_hint', duration(p.seconds || 0))));
    const perfRow = (who, what, e) => {
      const r = el('div', 'kindrow');
      r.appendChild(el('b', null, who));
      if (what) r.appendChild(el('span', null, what));
      r.appendChild(el('span', 'muted', e.waits ? T('dev_perf_waits', e.count) : T('dev_perf_row', e.count, e.ms, e.max)));
      return r;
    };
    const perfPart = (title, list, fn) => {
      if (!list || !list.length) return;
      pf.appendChild(el('h4', 'perfhead', title));
      list.forEach((e) => pf.appendChild(fn(e)));
    };
    if (p.on === false) pf.appendChild(el('p', 'hint', T('dev_perf_off')));
    perfPart(T('dev_perf_calls'), p.calls, (e) => perfRow(e.resource, e.name, e));
    perfPart(T('dev_perf_hooks'), p.hooks, (e) => perfRow(e.resource, e.name, e));
    perfPart(T('dev_perf_db'), p.database, (e) => perfRow(e.resource, null, e));
    if (p.slowest) pf.appendChild(el('p', 'hint', T('dev_perf_slowest', p.slowest.ms, p.slowest.resource, p.slowest.sql)));
    if (p.on !== false && !(p.calls || []).length && !(p.hooks || []).length && !(p.database || []).length) pf.appendChild(el('p', 'hint', T('dev_perf_none')));
    pf.appendChild(row(
      button(T('dev_refresh'), null, null, { onClick: loadDev }),
      button(T('dev_perf_reset'), 'profilereset', {}, { after: loadDev }),
    ));
    box.appendChild(pf);
    // What each resource may change (rlx rights). A click answers: refuse, or accept again.
    const rt = d.rights || {};
    const rg = block(T('dev_rights'));
    rg.appendChild(el('p', 'hint', T(rt.mode === 'strict' ? 'dev_rights_strict' : 'dev_rights_hint')));
    (rt.resources || []).forEach((r) => {
      const line = el('div', 'kindrow rightsrow');
      line.appendChild(el('b', null, r.name));
      const tags = el('div', 'reslist');
      r.rights.forEach((x) => {
        const op = x.allowed ? 'refuse' : 'accept';
        const b = button(T('right_' + x.name), 'rights', { op, resource: r.name, right: x.name }, { cls: 'tag ' + (x.allowed ? 'good' : (x.why === 'waiting' ? 'warn' : 'bad')), danger: x.allowed, after: loadDev });
        if (!b.title) b.title = [x.reason, T('dev_rights_uses', x.calls)].filter(Boolean).join(' · ');
        tags.appendChild(b);
      });
      line.appendChild(tags);
      if (!r.declared) line.appendChild(el('span', 'muted', T('dev_rights_silent')));
      rg.appendChild(line);
    });
    if (!(rt.resources || []).length) rg.appendChild(el('p', 'hint', T('dev_perf_none')));
    box.appendChild(rg);
    const rb = block(T('dev_resources'));
    const res = el('div', 'reslist');
    (d.resources || []).forEach((r) => {
      const it = el('span', 'tag ' + (r.state === 'started' ? 'good' : (r.state === 'failed' ? 'bad' : 'warn')), r.name);
      it.title = r.state;
      res.appendChild(it);
    });
    rb.appendChild(res);
    rb.appendChild(row(button(T('dev_refresh'), null, null, { onClick: loadDev })));
    box.appendChild(rb);
  }
})();
