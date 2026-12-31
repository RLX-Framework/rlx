// RLX: library for JavaScript and TypeScript resources (server and client).
//
// 1. In your manifest.json:
//      "dependencies": "rlx",
//      "server_scripts": ["@rlx/lib/rlx.js", "server/main.js"]     (a global RLX)
//    or, in a script: const RLX = require("@rlx/lib/rlx.js");
// 2. Every RLX function returns a Promise:
//      const xPlayer = await RLX.GetPlayer(source);
//      if (xPlayer && await xPlayer.removeMoney(5, "shop")) await xPlayer.addItem("bread", 1);
//
// Same names as the Lua library (RLX.Notify, RLX.AddPoint, RLX.RegisterUsableItem...).
// A function that fails resolves to null (or false): RLX.GetLastError() gives
// { code, message }, or use RLX.Call("addMoney", ...) for the whole answer.
// Hooks (RLX.AddHook) and player methods (RLX.AddPlayerMethod) must answer
// during the action: they are for Lua resources.
// Types: rlx/types/rlx.d.ts.

'use strict';

(function () {
  const RES = lsmp.getResourceName();
  const SERVER = typeof lsmp.onClient === 'function';
  let lastError = null;

  function pack(args) {
    const t = { n: args.length };
    args.forEach((v, i) => { if (v !== undefined && v !== null) t['a' + (i + 1)] = v; });
    return t;
  }
  const lowerFirst = (s) => s.charAt(0).toLowerCase() + s.slice(1);
  const isNull = (v) => v === undefined || v === null || (lsmp.null !== undefined && v === lsmp.null);

  // Server: proving to rlx which resource this is (server/rights.lua of rlx). LS:MP says
  // which resource owns a call name: registering a name nobody can guess is a
  // proof. rlx answers, to us alone, with a private channel.
  let channel = null;
  let opening = null;
  function hex(n) {
    const b = lsmp.randomBytes(n);
    const bytes = b instanceof ArrayBuffer ? new Uint8Array(b) : b;
    return Array.from(bytes, (c) => (typeof c === 'string' ? c.charCodeAt(0) & 255 : c).toString(16).padStart(2, '0')).join('');
  }
  function ownerOf(name) {
    try {
      const off = lsmp.onCall(name, () => {});
      if (typeof off === 'function') off();
      return null;
    } catch (e) {
      const text = String((e && e.message) || e);
      const head = "'" + name + "' is already handled by resource '";
      const at = text.indexOf(head);
      return at < 0 ? null : text.slice(at + head.length).split("'")[0];
    }
  }
  function openChannel() {
    if (channel || !SERVER || RES === 'rlx') return Promise.resolve(channel);
    if (!opening) {
      opening = new Promise((resolve) => {
        const name = 'rlx:cb:' + hex(16);
        let off = null;
        const end = (v) => { opening = null; channel = v; if (typeof off === 'function') { off(); off = null; } resolve(v); };
        // No answer (rlx stopped, or an older one): the calls go the old way.
        const timer = setTimeout(() => end(null), 3000);
        off = lsmp.onCall(name, (source, secret) => {
          if (!isNull(source) || typeof secret !== 'string' || !/^[0-9a-f]+$/.test(secret)) return;
          // Anybody could call this name: a channel that is not rlx's is refused.
          if (ownerOf('rlx:ch:' + secret) !== 'rlx') return;
          clearTimeout(timer);
          end(secret);
        });
        lsmp.emit('rlx:hello', name);
      });
    }
    return opening;
  }
  if (SERVER && RES !== 'rlx') {
    lsmp.on('resourceStop', (name) => { if (name === 'rlx') channel = null; });
    openChannel();
  }

  // The whole answer of a call: { ok, value, second, error, code }.
  async function call(fn, ...args) {
    lastError = null;
    let reply;
    try {
      const ch = await openChannel();
      reply = ch ? await lsmp.call('rlx:ch:' + ch, 'call', fn, pack(args)) : await lsmp.call('rlx:api', RES, fn, pack(args));
    } catch (e) {
      lastError = { code: 'rlx_unavailable', message: String((e && e.message) || e) };
      return { ok: false, value: null, second: null, error: lastError.message, code: lastError.code };
    }
    if (!reply || reply.ok === false) {
      const message = reply ? String(reply.err) : 'no answer';
      lastError = { code: (reply && !isNull(reply.code) && reply.code) || 'exception', message };
      return { ok: false, value: null, second: null, error: message, code: lastError.code };
    }
    const value = isNull(reply.r1) ? null : reply.r1;
    const second = isNull(reply.r2) ? null : reply.r2;
    if ((value === null || value === false) && second !== null) {
      lastError = { code: (!isNull(reply.code) && reply.code) || 'error', message: String(second) };
      return { ok: false, value, second: null, error: lastError.message, code: lastError.code };
    }
    return { ok: true, value, second, error: null, code: null };
  }
  async function request(fn, ...args) { return (await call(fn, ...args)).value; }

  // Fields read live (await xPlayer.get('job')) and methods (await xPlayer.addMoney(100)).
  function makePlayer(s) {
    const src = s.source;
    const base = {
      source: src, playerId: src, charId: s.charId, citizenid: s.citizenid, identifier: s.citizenid,
      get: (field) => request('playerField', src, field),
      toString: () => 'xPlayer(' + src + ', ' + s.citizenid + ')',
    };
    return new Proxy(base, {
      get(t, k) {
        if (k in t) return t[k];
        if (typeof k !== 'string' || k === 'then') return undefined;
        const method = (...a) => request('player', src, k, ...a);
        t[k] = method;
        return method;
      },
    });
  }

  // Functions that take a callback: the callback is a local event, like in the Lua library.
  const autoIds = {};
  function withHandler(fnName, prefix, def, fn, idPrefix) {
    def = def || {};
    if (def.id === undefined || def.id === null) {
      autoIds[fnName] = (autoIds[fnName] || 0) + 1;
      def.id = idPrefix + autoIds[fnName];
    }
    if (typeof fn === 'function') lsmp.on(prefix + RES + ':' + def.id, fn);
    return request(fnName, def);
  }

  // Living objects: one handler per event (replaced when a kind is defined again),
  // and objects whose state writes go to rlx: obj.state.growth = 10.
  const objectHandlers = {};
  function onObject(event, fn) {
    if (!objectHandlers[event]) {
      lsmp.on(event, (...a) => {
        const f = objectHandlers[event];
        if (f) Promise.resolve().then(() => f(...a)).catch((e) => lsmp.warn('[RLX] ' + RES + ': ' + event + ': ' + e));
      });
    }
    objectHandlers[event] = fn;
  }
  function objectOf(snap) {
    if (!snap || isNull(snap) || snap.id === undefined) return null;
    const st = (snap.state && typeof snap.state === 'object') ? snap.state : {};
    const o = {
      id: snap.id, type: snap.type, owner: snap.owner, coords: snap.coords, heading: snap.heading, rotation: snap.rotation,
      dimension: snap.dimension, data: snap.data, netId: snap.netId, created: snap.created, updated: snap.updated,
    };
    o.state = new Proxy(st, {
      set(t, k, v) { t[k] = v; request('setObjectState', o.id, k, v); return true; },
    });
    o.set = (k, v) => {
      if (k && typeof k === 'object') Object.assign(st, k); else st[k] = v;
      return request('setObjectState', o.id, k, v);
    };
    o.remove = (by) => request('removeObject', o.id, by);
    o.move = (coords, heading, dimension) => request('moveObject', o.id, coords, heading, dimension);
    o.refresh = async () => {
      const s = await request('getObject', o.id);
      if (!s) return false;
      for (const k of Object.keys(st)) delete st[k];
      Object.assign(st, s.state || {});
      o.netId = s.netId; o.coords = s.coords; o.heading = s.heading; o.dimension = s.dimension; o.owner = s.owner;
      return true;
    };
    return o;
  }

  const base = {
    LIB_VERSION: '0.34.0',
    Request: request,
    Call: call,
    GetLastError: () => lastError,
    // Several changes, all or nothing:
    //   const { ok, value, error } = await RLX.Transaction((tx) => {
    //     tx.removeMoney(source, 500, 'shop');
    //     tx.addItem(source, 'bread', 2);
    //   });
    // fn only lists the steps; rlx then does them all in one go, or none of them.
    // value: { plate, queries... }.
    async Transaction(fn) {
      const steps = [];
      const tx = new Proxy({}, {
        get: (t, name) => (typeof name !== 'string' || name === 'then' ? undefined
          : (...args) => { steps.push({ fn: name, a: pack(args) }); }),
      });
      if ((await fn(tx)) === false) return { ok: false, value: null, second: null, error: 'cancelled', code: 'cancelled' };
      if (!steps.length) return { ok: true, value: {}, second: null, error: null, code: null };
      const r = await call('transaction', steps);
      return r.ok ? { ok: true, value: r.second || {}, second: null, error: null, code: null } : r;
    },
    On: (name, fn) => lsmp.on('rlx:' + name, fn),
    // { en = "Bread", fr = "Pain" } labels become the server's language (rlx's Config.Locale).
    Localize(t, lang) {
      const L = lang || cachedLang || 'en';
      if (t && typeof t === 'object' && typeof t.en === 'string') return t[L] || t.en;
      const walk = (x, depth) => {
        if (depth > 12 || !x || typeof x !== 'object') return x;
        for (const k of Object.keys(x)) {
          const v = x[k];
          if (v && typeof v === 'object' && typeof v.en === 'string' && Object.keys(v).every((c) => /^[a-z]{2}$/.test(c))) x[k] = v[L] || v.en;
          else if (v && typeof v === 'object') walk(v, depth + 1);
        }
        return x;
      };
      return walk(t, 0);
    },
    AddHook() { throw new Error('RLX.AddHook: hooks are for Lua resources (they must answer during the action)'); },
    AddPlayerMethod() { throw new Error('RLX.AddPlayerMethod: player methods are for Lua resources'); },
    OverridePlayerMethod() { throw new Error('RLX.OverridePlayerMethod: player methods are for Lua resources'); },
  };

  // ------------------------------------------------------------ settings from LSAdmin
  // The same rules as RLX.UseConfig of lib/rlx.lua (shared/opconfig.lua of rlx).
  const ConfigLayer = (() => {
    const isObj = (v) => v !== null && typeof v === 'object';
    const copy = (v) => {
      if (!isObj(v)) return v;
      if (Array.isArray(v)) return v.filter((x) => !isNull(x)).map(copy);
      const t = {};
      for (const k of Object.keys(v)) if (!isNull(v[k])) t[k] = copy(v[k]);
      return t;
    };
    // dst becomes like src, keeping the objects it already has.
    const fill = (dst, src) => {
      if (Array.isArray(dst)) {
        dst.length = 0;
        for (const v of src) dst.push(copy(v));
        return;
      }
      for (const k of Object.keys(dst)) if (!(k in src)) delete dst[k];
      for (const k of Object.keys(src)) {
        const v = src[k];
        if (isObj(v) && isObj(dst[k]) && Array.isArray(v) === Array.isArray(dst[k])) fill(dst[k], v); else dst[k] = copy(v);
      }
    };
    const convert = (value, like) => {
      const want = typeof like;
      if (typeof value === want) return value;
      if (isObj(value)) return undefined;
      if (want === 'number') { const n = Number(value); return value !== '' && Number.isFinite(n) ? n : undefined; }
      if (want === 'boolean') {
        const s = String(value).toLowerCase();
        if (['true', '1', 'yes', 'on'].includes(s)) return true;
        if (['false', '0', 'no', 'off'].includes(s)) return false;
        return undefined;
      }
      if (want === 'string') return String(value);
      return undefined;
    };
    const asObject = (value) => {
      if (isObj(value)) return [value];
      if (typeof value !== 'string') return [null, 'a JSON object or list expected'];
      const s = value.trim();
      if (s[0] !== '{' && s[0] !== '[') return [null, 'a JSON object or list expected'];
      try { const t = JSON.parse(s); return isObj(t) ? [t] : [null, 'invalid JSON']; } catch (e) { return [null, 'invalid JSON']; }
    };
    const join = (path, k) => (path === '' ? String(k) : path + '.' + k);
    // A text in several languages ({ en: 'Bread', fr: 'Pain' }): a plain text can replace it.
    const isLabel = (t) => isObj(t) && !Array.isArray(t) && typeof t.en === 'string'
      && Object.keys(t).every((k) => /^[a-z]{2}$/.test(k) && typeof t[k] === 'string');
    // The key for one segment: the key itself, an index, or the entry of a list whose id (or name) it is.
    const step = (t, seg) => {
      if (!isObj(t)) return undefined;
      if (Array.isArray(t)) {
        const n = Number(seg);
        if (Number.isInteger(n) && n >= 1 && n <= t.length) return n - 1;
        const i = t.findIndex((e) => isObj(e) && (e.id === seg || e.name === seg));
        return i >= 0 ? i : undefined;
      }
      return Object.prototype.hasOwnProperty.call(t, seg) ? seg : undefined;
    };
    const idField = (list) => (isObj(list[0]) && list[0].name !== undefined && list[0].id === undefined ? 'name' : 'id');
    const merge = (dst, src, path, hide) => {
      if (Array.isArray(src)) return [copy(src)];
      const out = copy(dst);
      for (const k of Object.keys(src)) {
        const v = src[k];
        const key = step(out, k);
        const here = join(path, k);
        const cur = key === undefined ? undefined : out[key];
        if (isNull(v)) {
          if (key !== undefined) { if (Array.isArray(out)) out.splice(key, 1); else delete out[key]; }
        } else if (isObj(v)) {
          if (isObj(cur)) {
            const [m, why] = merge(cur, v, here, hide);
            if (m === undefined) return [undefined, why];
            out[key] = m;
          } else if (cur === undefined && Array.isArray(out)) {
            const e = copy(v);
            const f = idField(out);
            if (e[f] === undefined) e[f] = k;
            out.push(e);
          } else if (cur === undefined) {
            out[k] = copy(v);
          } else {
            return [undefined, here + ': expects a ' + typeof cur];
          }
        } else if (isLabel(cur) && typeof v === 'string') {
          out[key] = v;
        } else if (isObj(cur)) {
          return [undefined, here + ': expects a JSON object or list'];
        } else if (cur !== undefined) {
          const c = convert(v, cur);
          if (c === undefined) return [undefined, here + ': expects a ' + typeof cur + (hide ? '' : ', got ' + v)];
          out[key] = c;
        } else {
          out[k] = v;
        }
      }
      return [out];
    };
    const oneKind = (t, v) => {
      const list = Array.isArray(t) ? t : Object.values(t);
      if (list.length === 0) return false;
      return list.every((e) => (isObj(e) === isObj(v) && (isObj(v) || typeof e === typeof v)) || (typeof v === 'string' && isLabel(e)));
    };
    function create() {
      const L = { undo: [], applied: {}, refused: {} };
      const restore = (u) => {
        if (u.appended) { const i = u.t.indexOf(u.appended); if (i >= 0) u.t.splice(i, 1); }
        else if (u.added) delete u.t[u.k];
        else if (isObj(u.old) && isObj(u.t[u.k])) fill(u.t[u.k], u.old);
        else u.t[u.k] = u.old;
      };
      // true: done; [false, why]: refused; null: not a setting here.
      L.set = (root, path, value, hide) => {
        const parts = String(path).split('.').filter((p) => p !== '');
        if (parts.length === 0 || isNull(value)) return [null];
        let t = root;
        for (let i = 0; i < parts.length - 1; i++) {
          const k = step(t, parts[i]);
          t = k === undefined ? undefined : t[k];
          if (!isObj(t)) return [null];
        }
        const seg = parts[parts.length - 1];
        const k = step(t, seg);
        const cur = k === undefined ? undefined : t[k];
        if (k === undefined) {
          if (parts.length < 2) return [null];
          const sample = Array.isArray(t) ? t[0] : t[Object.keys(t)[0]];
          let v = value;
          if (isObj(sample)) {
            const [o, why] = asObject(value);
            if (!o) return [false, why];
            v = copy(o);
          } else if (sample !== undefined) {
            v = convert(value, sample);
          }
          if (v === undefined || !oneKind(t, v)) return [false, 'a new entry must be like the others of ' + parts.slice(0, -1).join('.')];
          if (Array.isArray(t)) {
            if (!isObj(v) || Array.isArray(v)) return [false, 'a JSON object expected'];
            const f = idField(t);
            if (v[f] === undefined) v[f] = seg;
            t.push(v);
            L.undo.push({ t, appended: v });
          } else {
            t[seg] = v;
            L.undo.push({ t, k: seg, added: true });
          }
          return [true];
        }
        if (isLabel(cur) && typeof value === 'string' && !/^\s*[{[]/.test(value)) {
          L.undo.push({ t, k, old: copy(cur) });
          t[k] = value;
          return [true];
        }
        if (isObj(cur)) {
          const [o, why] = asObject(value);
          if (!o) return [false, why];
          const [m, bad] = merge(cur, o, '', hide);
          if (m === undefined) return [false, bad];
          L.undo.push({ t, k, old: copy(cur) });
          fill(cur, m);
          return [true];
        }
        const c = convert(value, cur);
        if (c === undefined) return [false, 'expects a ' + typeof cur + (hide ? '' : ', got ' + value)];
        L.undo.push({ t, k, old: cur });
        t[k] = c;
        return [true];
      };
      L.rebuild = (entries) => {
        for (let i = L.undo.length - 1; i >= 0; i--) restore(L.undo[i]);
        L.undo = []; L.applied = {}; L.refused = {};
        const depth = (e) => String(e.path).split('.').length;
        entries.sort((a, b) => (depth(a) - depth(b)) || (a.key < b.key ? -1 : a.key > b.key ? 1 : 0));
        for (const e of entries) {
          const [ok, why] = L.set(e.root, e.path, e.value, e.hide);
          if (ok === true) L.applied[e.key] = true; else if (ok === false) L.refused[e.key] = why;
        }
      };
      return L;
    }
    const show = (value) => {
      let s;
      if (isObj(value)) { try { s = JSON.stringify(value); } catch (e) { s = '{...}'; } } else s = String(value);
      return s.length > 60 ? s.slice(0, 57) + '...' : s;
    };
    return { create, show };
  })();

  const configUses = [];
  const reportConfig = () => {
    if (!SERVER) return;
    const applied = [], refused = [];
    for (const u of configUses) {
      for (const k of Object.keys(u.layer.applied)) applied.push(k + ' = ' + ConfigLayer.show(u.values[k]));
      for (const k of Object.keys(u.layer.refused)) refused.push(k + ' (' + u.layer.refused[k] + ')');
      for (const k of Object.keys(u.rejected)) if (!u.layer.refused[k]) refused.push(k + ' (' + u.rejected[k] + ')');
    }
    applied.sort(); refused.sort();
    lsmp.emit('rlx:configReport', RES, { applied, refused });
  };
  const rebuildUse = (u) => u.layer.rebuild(Object.keys(u.values).map((key) => ({ key, root: u.tables, path: key, value: u.values[key] })));

  // The settings of this resource given through LS:MP laid over your objects
  // (see RLX.UseConfig in lib/rlx.lua). Returns the number of settings laid.
  base.UseConfig = (tables, onChange) => {
    if (tables === null || typeof tables !== 'object') return null;
    const c = lsmp.config;
    if (!c || typeof c.keys !== 'function' || typeof c.get !== 'function') return 0;
    const u = { tables, onChange, layer: ConfigLayer.create(), values: {}, rejected: {} };
    configUses.push(u);
    let keys = [];
    try { keys = c.keys() || []; } catch (e) { keys = []; }
    for (const key of keys) {
      let value;
      try { value = c.get(key); } catch (e) { value = null; }
      if (typeof key === 'string' && !isNull(value)) u.values[key] = value;
    }
    rebuildUse(u);
    let n = 0;
    for (const key of Object.keys(u.values)) {
      if (u.layer.applied[key]) n++; else if (!u.layer.refused[key]) delete u.values[key];
    }
    for (const key of Object.keys(u.layer.refused)) lsmp.warn('[RLX] setting ' + key + ' refused: ' + u.layer.refused[key]);
    if (configUses.length === 1) {
      lsmp.on('configChange', (key, value) => {
        if (typeof key !== 'string') return;
        if (isNull(value)) value = undefined;
        for (const w of configUses) {
          const previous = w.values[key];
          if (value === undefined) delete w.values[key]; else w.values[key] = value;
          delete w.rejected[key];
          rebuildUse(w);
          if (value !== undefined && !w.layer.applied[key]) {
            const why = w.layer.refused[key];
            if (previous === undefined) delete w.values[key]; else w.values[key] = previous;
            rebuildUse(w);
            if (why) { w.rejected[key] = why; lsmp.log('[RLX] setting ' + key + ' refused: ' + why + ' (the current value stays)'); }
          } else if ((value !== undefined || previous !== undefined) && typeof w.onChange === 'function') {
            try { w.onChange(key, value === undefined ? null : value); } catch (e) { lsmp.warn('[' + RES + '] RLX.UseConfig: ' + e); }
          }
        }
        reportConfig();
      });
    }
    reportConfig();
    return n;
  };

  if (SERVER) {
    Object.assign(base, {
      async GetPlayer(source) { const s = await request('getPlayer', source); return s ? makePlayer(s) : null; },
      async GetPlayerFromCitizenId(cid) { const src = await request('getPlayerFromCitizenId', cid); return isNull(src) ? null : base.GetPlayer(src); },
      async GetPlayerFromCharId(id) { const src = await request('getPlayerFromCharId', id); return isNull(src) ? null : base.GetPlayer(src); },
      async GetPlayers() { return (await request('getPlayers')) || []; },
      async GetExtendedPlayers(key, value) {
        const list = (await request('getPlayers')) || [];
        return list.filter((s) => key === undefined || (key === 'job' && s.job === value) || (key === 'gang' && s.gang === value)).map(makePlayer);
      },
      RegisterUsableItem(name, fn) {
        lsmp.on('rlx:useItem:' + name, (source, item) => fn(source, item));
        return request('registerUsableItem', name);
      },
      AddPoint: (def, fn) => withHandler('addPoint', 'rlx:point:', def, fn, RES + '_js'),
      AddZoneTrigger: (def, fn) => withHandler('addZoneTrigger', 'rlx:zone:', def, fn, 'jz'),
      AddCron: (def, fn) => withHandler('addCron', 'rlx:cron:', def, fn, 'jc'),
      RegisterJobAction: (def, fn) => withHandler('registerJobAction', 'rlx:jobAction:', def, fn, 'ja'),
      AddTarget: (def, fn) => withHandler('addTarget', 'rlx:target:', def, fn, 'jt'),
      StartRoute(source, def, fn) {
        def = def || {};
        if (def.id === undefined) { autoIds.route = (autoIds.route || 0) + 1; def.id = 'jr' + autoIds.route; }
        if (typeof fn === 'function') lsmp.on('rlx:route:' + RES + ':' + def.id, fn);
        return request('startRoute', source, def);
      },
      RegisterServerCallback: (name, fn) => lsmp.onCall(name, (source, ...a) => fn(source, ...a)),
      // ctx = { source, raw, args (the words typed), reply(text, kind) }.
      RegisterCommand(name, opts, handler) {
        opts = opts || {};
        const params = (opts.params || []).map((p) => ({ name: p.name, help: p.help, type: (p.type === 'number' || p.type === 'int') ? 'number' : 'string', optional: p.optional === true }));
        const permission = opts.permission;
        const usage = (opts.params || []).map((p) => (p.optional ? '[' + p.name + ']' : '<' + p.name + '>')).join(' ');
        const off = lsmp.registerCommand(name, { help: opts.help, params, permission }, (argv, raw, source) => {
          const reply = (text, kind) => {
            if (isNull(source)) lsmp.log(String(text));
            else { request('notify', source, String(text), kind || 'info'); lsmp.emitClient(source, 'rlx:chatSystem', String(text)); }
          };
          Promise.resolve().then(() => handler({ source: isNull(source) ? null : source, raw, args: argv || [], reply }, argv || []))
            .catch((e) => { lsmp.warn('[' + RES + '] command ' + name + ': ' + e); reply(String(e), 'error'); });
        });
        request('registerCommand', name, { help: opts.help, usage, permission: typeof permission === 'string' ? permission : undefined });
        return off;
      },
      // Living objects (rlx/server/objects.lua): the functions stay here, rlx sends events.
      DefineObject(name, def) {
        def = def || {};
        const plainDef = {};
        for (const k of Object.keys(def)) if (typeof def[k] !== 'function' && k !== 'interactions' && k !== 'every') plainDef[k] = def[k];
        plainDef.interactions = (def.interactions || []).map((it, i) => {
          const a = {};
          for (const k of Object.keys(it || {})) if (typeof it[k] !== 'function') a[k] = it[k];
          a.id = a.id !== undefined && a.id !== null ? String(a.id) : 'a' + (i + 1);
          if (it && typeof it.run === 'function') {
            onObject('rlx:objAction:' + RES + ':' + name + ':' + a.id, async (source, snap) => it.run(objectOf(snap), await base.GetPlayer(source), source));
          }
          return a;
        });
        if (def.every) {
          plainDef.every = { seconds: def.every.seconds, minutes: def.every.minutes };
          if (typeof def.every.run === 'function') {
            onObject('rlx:objTick:' + RES + ':' + name, async (list) => {
              for (const snap of list || []) {
                try { await def.every.run(objectOf(snap)); } catch (e) { lsmp.warn('[RLX] ' + RES + ': object ' + name + ' every: ' + e); }
              }
            });
          }
        }
        if (typeof def.onRemove === 'function') onObject('rlx:objRemove:' + RES + ':' + name, (snap) => def.onRemove(snap));
        return request('defineObject', name, plainDef);
      },
      async GetObject(id) { return objectOf(await request('getObject', id)); },
      async GetObjectFromEntity(netId) { return objectOf(await request('getObjectFromEntity', netId)); },
      async GetObjects(filter) { return ((await request('getObjects', filter)) || []).map(objectOf); },
      DB: {
        async query(sql, params) {
          const ch = await openChannel();
          const r = ch ? await lsmp.call({ name: 'rlx:ch:' + ch, timeoutMs: 30000 }, 'sql', sql, params || [])
            : await lsmp.call({ name: 'rlx:db', timeoutMs: 30000 }, sql, params || [], RES);
          if (!r || !r.ok) { lastError = { code: (r && r.code) || 'db_error', message: r ? String(r.err) : 'no answer' }; return null; }
          return r.result;
        },
        async single(sql, params) { const rows = await base.DB.query(sql, params); return rows ? (rows[0] || null) : null; },
        async scalar(sql, params) { const row = await base.DB.single(sql, params); if (!row) return null; const k = Object.keys(row)[0]; return k === undefined ? null : row[k]; },
        async insert(sql, params) { const r = await base.DB.query(sql, params); return r ? r.insertId : null; },
        async update(sql, params) { const r = await base.DB.query(sql, params); return r ? r.affectedRows : null; },
      },
    });
    base.GetPlayerFromId = base.GetPlayer;
    base.GetPlayerFromIdentifier = base.GetPlayerFromCitizenId;
  } else {
    Object.assign(base, {
      AddPoint(def, fn) {
        def = def || {};
        if (def.id === undefined) { autoIds.cpoint = (autoIds.cpoint || 0) + 1; def.id = RES + '_jsc' + autoIds.cpoint; }
        if (typeof fn === 'function') lsmp.on('rlx:point:' + RES + ':' + def.id, fn);
        return request('addPoint', def);
      },
      OnKey(name, onPress, onRelease) {
        return lsmp.on('rlx:key', (n, down) => {
          if (n !== name) return;
          const f = down ? onPress : onRelease;
          if (f) f();
        });
      },
      TriggerServerCallback(name, cb, ...args) { lsmp.callServer(name, ...args).then((r) => cb && cb(r)); },
      Callback: (name, ...args) => lsmp.callServer(name, ...args),
    });
  }

  // Every other RLX.Xxx(...) is asked from the framework: RLX.GetPlayerCount() -> "getPlayerCount".
  const RLX = new Proxy(base, {
    get(t, k) {
      if (k in t) return t[k];
      if (typeof k !== 'string' || k === '' || k === 'then') return undefined;
      const fn = (...a) => request(lowerFirst(k), ...a);
      t[k] = fn;
      return fn;
    },
  });

  // The server's language, for RLX.Localize.
  let cachedLang = null;
  (SERVER ? request('getConfig', 'Locale') : request('getLocale')).then((l) => { if (typeof l === 'string') cachedLang = l; }, () => {});

  // The version of this library, told to rlx (`rlx compat`); again when rlx restarts.
  // The RLX a resource needs: await RLX.Require('0.32.0').
  if (SERVER && RES !== 'rlx') {
    let rights = null;
    base.DeclareRights = (list) => { rights = list; return request('declareRights', list); };
    const declare = () => {
      if (rights) request('declareRights', rights);
      return request('declareResource', { name: RES, lib: base.LIB_VERSION });
    };
    declare();
    lsmp.on('resourceStart', (name) => {
      if (name !== 'rlx') return;
      if (typeof setTimeout === 'function') setTimeout(declare, 2000); else declare();
    });
  }

  globalThis.RLX = RLX;
  if (typeof module !== 'undefined' && module.exports) module.exports = RLX;
})();
