// RLX Identity: character choice, creation and deletion.
'use strict';

(() => {
  const $ = (id) => document.getElementById(id);
  const api = window.lsmp;
  if (!api) return;

  let texts = {};
  let session = null;
  const T = (key, ...args) => {
    const s = texts[key] || key;
    return s.replace(/\{(\d+)\}/g, (_, i) => (args[i - 1] === undefined ? '' : String(args[i - 1])));
  };
  // Thousands separator of the server's language (init: lang).
  const SEPS = { en: ',', fr: ' ', es: '.', pt: '.', de: '.' };
  let lang = 'en';
  const money = (n) => String(Math.trunc(n || 0)).replace(/\B(?=(\d{3})+(?!\d))/g, SEPS[lang] || ' ');
  const el = (tag, cls, text) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  };
  const log = (t) => { try { api.emit('log', String(t)); } catch (e) { /* nothing */ } };
  window.addEventListener('error', (e) => log('JS : ' + e.message + ' @' + e.lineno));
  document.addEventListener('contextmenu', (e) => e.preventDefault());

  function applyTexts() {
    document.querySelectorAll('[data-t]').forEach((n) => { n.textContent = T(n.dataset.t); });
    $('chars-title').textContent = T('char_title');
    $('create-title').textContent = T('char_new');
  }

  api.on('init', (cfg) => {
    texts = (cfg && cfg.texts) || {};
    if (cfg && cfg.lang) lang = cfg.lang;
    if (cfg && cfg.brand) $('brand').textContent = String(cfg.brand);
    applyTexts();
    if (session && !$('chars').classList.contains('hidden')) render();
  });

  api.on('show', (s) => {
    session = s;
    $('chars').classList.remove('hidden');
    $('chars-error').textContent = '';
    render();
  });
  api.on('hide', () => {
    $('chars').classList.add('hidden');
    $('create').classList.add('hidden');
    $('confirm').classList.add('hidden');
  });

  const buttons = (on) => document.querySelectorAll('.char-card .btn').forEach((b) => { b.disabled = !on; });

  function render() {
    const list = $('chars-list');
    list.textContent = '';
    if (!session) return;
    const chars = session.chars || [];
    chars.forEach((c) => {
      const card = el('div', 'char-card');
      const avatar = el('div', 'avatar', ((c.firstname || '?')[0] + (c.lastname || '?')[0]).toUpperCase());
      // Portrait rendered by the game (LS:MP scene), if there is one.
      if (typeof c.photo === 'string' && /^data:image\/[a-z]+;base64,/.test(c.photo)) {
        avatar.textContent = '';
        avatar.classList.add('photo');
        avatar.style.backgroundImage = 'url("' + c.photo + '")';
      }
      card.appendChild(avatar);
      card.appendChild(el('div', 'name', c.firstname + ' ' + c.lastname));
      const meta = el('div', 'meta');
      const line = (label, value) => {
        const d = el('div');
        d.appendChild(document.createTextNode(label + ' '));
        d.appendChild(el('b', null, value));
        meta.appendChild(d);
      };
      line(c.job || '', c.grade || '');
      line(T('char_cash'), money(c.money) + ' $');
      line(T('char_bank'), money(c.bank) + ' $');
      line(T('char_dob'), c.dob || '');
      card.appendChild(meta);
      card.appendChild(el('div', 'grow'));
      const btns = el('div', 'btns');
      const play = el('button', 'btn primary', T('char_play'));
      play.type = 'button';
      play.addEventListener('click', () => select(c.id));
      btns.appendChild(play);
      if (session.canDelete) {
        const del = el('button', 'btn danger', T('char_delete'));
        del.type = 'button';
        del.addEventListener('click', () => askDelete(c));
        btns.appendChild(del);
      }
      card.appendChild(btns);
      list.appendChild(card);
    });
    if (chars.length < (session.maxChars || 1)) {
      const empty = el('div', 'char-card empty');
      empty.appendChild(el('div', 'plus', '+'));
      empty.appendChild(el('div', null, T('char_new')));
      empty.addEventListener('click', openCreate);
      list.appendChild(empty);
    }
  }

  async function select(id) {
    buttons(false);
    $('chars-error').textContent = T('char_busy');
    try {
      const res = await api.call({ name: 'select', timeoutMs: 40000 }, id);
      if (!res || !res.ok) {
        $('chars-error').textContent = (res && res.err) || T('char_not_found');
        buttons(true);
        return;
      }
      $('chars-error').textContent = '';
    } catch (e) {
      $('chars-error').textContent = String(e.code || e.message);
      buttons(true);
    }
  }

  let toDelete = null;
  function askDelete(c) {
    toDelete = c;
    $('confirm-text').textContent = T('char_delete_confirm', c.firstname + ' ' + c.lastname);
    $('confirm').classList.remove('hidden');
  }
  $('confirm-no').addEventListener('click', () => { toDelete = null; $('confirm').classList.add('hidden'); });
  $('confirm-yes').addEventListener('click', async () => {
    const c = toDelete;
    $('confirm').classList.add('hidden');
    if (!c) return;
    toDelete = null;
    try {
      const res = await api.call('delete', c.id);
      if (res && res.ok) {
        session.chars = session.chars.filter((x) => x.id !== c.id);
        render();
      } else {
        $('chars-error').textContent = (res && res.err) || '?';
      }
    } catch (e) {
      $('chars-error').textContent = String(e.code || e.message);
    }
  });

  // ---- creation
  let sex = 'm';
  document.querySelectorAll('#f-sex button').forEach((b) => {
    b.addEventListener('click', () => {
      sex = b.dataset.v;
      document.querySelectorAll('#f-sex button').forEach((x) => x.classList.toggle('on', x === b));
    });
  });
  function openCreate() {
    $('create-error').textContent = '';
    $('create-form').reset();
    $('f-height').value = '175';
    sex = 'm';
    document.querySelectorAll('#f-sex button').forEach((x) => x.classList.toggle('on', x.dataset.v === 'm'));
    $('create').classList.remove('hidden');
    setTimeout(() => $('f-first').focus(), 30);
  }
  $('create-cancel').addEventListener('click', () => $('create').classList.add('hidden'));
  ['f-day', 'f-month', 'f-year', 'f-height'].forEach((id) => {
    $(id).addEventListener('input', (e) => { e.target.value = e.target.value.replace(/\D/g, ''); });
  });
  $('create-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const pad = (v, n) => String(v || '').padStart(n, '0');
    const input = {
      firstname: $('f-first').value.trim(),
      lastname: $('f-last').value.trim(),
      dob: pad($('f-year').value, 4) + '-' + pad($('f-month').value, 2) + '-' + pad($('f-day').value, 2),
      sex,
      height: parseInt($('f-height').value, 10) || 0,
    };
    const ok = $('create-ok');
    ok.disabled = true;
    $('create-error').textContent = T('char_busy');
    try {
      const res = await api.call({ name: 'create', timeoutMs: 30000 }, input);
      if (res && res.ok) {
        $('create').classList.add('hidden');
        if (session && res.data && !session.chars.some((x) => x.id === res.data.id)) session.chars.push(res.data);
        render();
        if (res.data) select(res.data.id);
      } else {
        $('create-error').textContent = (res && res.err) || '?';
      }
    } catch (err) {
      $('create-error').textContent = String(err.code || err.message);
    }
    ok.disabled = false;
  });

  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape') return;
    if (!$('confirm').classList.contains('hidden')) { $('confirm').classList.add('hidden'); return; }
    if (!$('create').classList.contains('hidden')) $('create').classList.add('hidden');
  });
})();
