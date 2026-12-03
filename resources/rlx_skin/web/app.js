// RLX Skin: the appearance editor. Each change goes to the script
// ("set" path, value), which applies it to the character and returns the updated
// appearance and limits.
'use strict';

(() => {
  const $ = (id) => document.getElementById(id);
  const api = window.lsmp;
  if (!api) return;

  let texts = {};
  let skin = null;
  let limits = null;
  let opts = {};
  let tab = 'heritage';
  let cam = 'body';
  const T = (k) => texts[k] || k;
  const el = (tag, cls, text) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  };
  const log = (t) => { try { api.emit('log', String(t)); } catch (e) { /* nothing */ } };
  window.addEventListener('error', (e) => log('JS : ' + e.message + ' @' + e.lineno));
  document.addEventListener('contextmenu', (e) => e.preventDefault());

  const CATS = ['heritage', 'face', 'hair', 'overlays', 'eyes', 'clothes', 'props'];
  const COMPONENTS = [11, 8, 3, 4, 6, 1, 5, 7, 9, 10];
  const PROPS = [0, 1, 2, 6, 7];
  const OVERLAYS = [1, 2, 10, 4, 5, 8, 3, 0, 6, 7, 9, 11, 12];
  const COLORED = { 1: 'hair', 2: 'hair', 10: 'hair', 4: 'makeup', 5: 'makeup', 8: 'makeup' };

  api.on('init', (cfg) => {
    texts = (cfg && cfg.texts) || {};
    $('title').textContent = T('title');
    $('save').textContent = T('save');
    $('cancel').textContent = T('cancel');
    renderCams();
    if (skin) render();
  });

  api.on('open', (s, l, o) => {
    skin = s;
    limits = l;
    opts = o || {};
    const allowed = Array.isArray(opts.categories) && opts.categories.length ? opts.categories : CATS;
    if (!allowed.includes(tab)) tab = allowed[0];
    $('cancel').classList.toggle('hidden', opts.canCancel === false);
    $('editor').classList.remove('hidden');
    cam = 'body';
    renderCams();
    render();
  });
  api.on('close', () => { $('editor').classList.add('hidden'); skin = null; });

  // Sends a change; `redraw`: show the tab again with the answer.
  async function set(path, value, redraw) {
    try {
      const res = await api.call('set', path, value);
      if (res && res.skin) {
        skin = res.skin;
        limits = res.limits;
        if (redraw) render();
      }
    } catch (e) { log('set ' + path + ' ' + (e.code || e.message)); }
  }

  // ---- controls
  function stepper(label, path, value, min, max, fmt, after) {
    const row = el('div', 'ctl');
    row.appendChild(el('span', 'lbl', label));
    const box = el('div', 'step');
    const minus = el('button', null, '‹');
    const plus = el('button', null, '›');
    minus.type = plus.type = 'button';
    const val = el('span', 'val');
    const show = (v) => {
      val.textContent = '';
      val.appendChild(document.createTextNode(fmt ? fmt(v) : String(v)));
      if (!fmt || fmt(v) === String(v)) val.appendChild(el('small', null, ' / ' + max));
    };
    show(value);
    const go = async (dir) => {
      let v = value + dir;
      if (v > max) v = min;
      if (v < min) v = max;
      value = v;
      show(v);
      await set(path, v, false);
      if (after) await after(v);
      render();
    };
    minus.addEventListener('click', () => go(-1));
    plus.addEventListener('click', () => go(1));
    box.appendChild(minus);
    box.appendChild(val);
    box.appendChild(plus);
    row.appendChild(box);
    return row;
  }

  function slider(label, path, value, min, max, step) {
    const row = el('div', 'ctl');
    row.appendChild(el('span', 'lbl', label));
    const r = el('input');
    r.type = 'range';
    r.min = String(min);
    r.max = String(max);
    r.step = String(step);
    r.value = String(value);
    r.addEventListener('input', () => set(path, Number(r.value), false));
    row.appendChild(r);
    return row;
  }

  const group = (text) => el('div', 'group', text);
  const none = (v) => (v < 0 || v === 255 ? T('none') : String(v));

  function render() {
    if (!skin || !limits) return;
    const allowed = Array.isArray(opts.categories) && opts.categories.length ? opts.categories : CATS;
    const tabs = $('tabs');
    tabs.textContent = '';
    allowed.forEach((c) => {
      const b = el('button', c === tab ? 'on' : '', T('cat_' + c));
      b.type = 'button';
      b.addEventListener('click', () => { tab = c; render(); });
      tabs.appendChild(b);
    });

    const box = $('controls');
    const scroll = box.scrollTop;
    box.textContent = '';
    const add = (n) => box.appendChild(n);

    if (tab === 'heritage') {
      const h = skin.headBlend;
      add(stepper(T('parent1'), 'headBlend.shapeFirst', h.shapeFirst, 0, limits.parents, null, (v) => set('headBlend.skinFirst', v, false)));
      add(stepper(T('parent2'), 'headBlend.shapeSecond', h.shapeSecond, 0, limits.parents, null, (v) => set('headBlend.skinSecond', v, false)));
      add(slider(T('shapeMix'), 'headBlend.shapeMix', h.shapeMix, 0, 1, 0.01));
      add(slider(T('skinMix'), 'headBlend.skinMix', h.skinMix, 0, 1, 0.01));
    } else if (tab === 'face') {
      for (let i = 0; i < 20; i++) add(slider(T('f' + i), 'face.f' + i, skin.face['f' + i], -1, 1, 0.05));
    } else if (tab === 'hair') {
      add(stepper(T('style'), 'hair.style', skin.hair.style, 0, limits.hair.styles));
      add(stepper(T('texture'), 'hair.texture', skin.hair.texture, 0, limits.hair.textures));
      add(stepper(T('color'), 'hair.color', skin.hair.color, 0, limits.hair.colors));
      add(stepper(T('highlight'), 'hair.highlight', skin.hair.highlight, 0, limits.hair.colors));
    } else if (tab === 'overlays') {
      OVERLAYS.forEach((o) => {
        const x = skin.overlays['o' + o];
        const max = limits.overlays['o' + o];
        add(group(T('o' + o)));
        // -1 shown as "None" = 255 for the game.
        const idx = x.index === 255 ? -1 : x.index;
        add(stepper(T('model'), 'overlays.o' + o + '.index', idx, -1, max, none));
        if (x.index !== 255) {
          add(slider(T('opacity'), 'overlays.o' + o + '.opacity', x.opacity, 0, 1, 0.05));
          if (COLORED[o]) add(stepper(T('color'), 'overlays.o' + o + '.color', x.color, 0, COLORED[o] === 'makeup' ? limits.makeupColors : limits.hair.colors));
        }
      });
    } else if (tab === 'eyes') {
      add(stepper(T('eyeColor'), 'eyeColor', skin.eyeColor, 0, limits.eyes));
    } else if (tab === 'clothes') {
      COMPONENTS.forEach((c) => {
        const x = skin.components['c' + c];
        const l = limits.components['c' + c];
        add(group(T('c' + c)));
        add(stepper(T('model'), 'components.c' + c + '.d', x.d, 0, l.d));
        if (l.t > 0) add(stepper(T('texture'), 'components.c' + c + '.t', x.t, 0, l.t));
      });
    } else if (tab === 'props') {
      PROPS.forEach((p) => {
        const x = skin.props['p' + p];
        const l = limits.props['p' + p];
        add(group(T('p' + p)));
        add(stepper(T('model'), 'props.p' + p + '.d', x.d, -1, l.d, none));
        if (x.d >= 0 && l.t > 0) add(stepper(T('texture'), 'props.p' + p + '.t', x.t, 0, l.t));
      });
    }
    box.scrollTop = scroll;
  }

  function renderCams() {
    const box = $('cams');
    box.textContent = '';
    ['face', 'body', 'legs'].forEach((c) => {
      const b = el('button', c === cam ? 'on' : '', T('cam_' + c));
      b.type = 'button';
      b.addEventListener('click', () => { cam = c; api.emit('camera', c); renderCams(); });
      box.appendChild(b);
    });
  }

  $('rot-left').addEventListener('click', () => api.emit('rotate', -30));
  $('rot-right').addEventListener('click', () => api.emit('rotate', 30));
  $('save').addEventListener('click', () => api.emit('save'));
  $('cancel').addEventListener('click', () => { if (opts.canCancel !== false) api.emit('cancel'); });
  document.addEventListener('keydown', (e) => {
    if ($('editor').classList.contains('hidden')) return;
    if (e.key === 'a' || e.key === 'q' || e.key === 'ArrowLeft') api.emit('rotate', -15);
    if (e.key === 'd' || e.key === 'ArrowRight') api.emit('rotate', 15);
  });
})();
