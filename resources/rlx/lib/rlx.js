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

  // The whole answer of a call: { ok, value, second, error, code }.
  async function call(fn, ...args) {
    lastError = null;
    let reply;
    try {
      reply = await lsmp.call('rlx:api', RES, fn, pack(args));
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
    LIB_VERSION: '0.33.0',
    Request: request,
    Call: call,
    GetLastError: () => lastError,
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
          const r = await lsmp.call({ name: 'rlx:db', timeoutMs: 30000 }, sql, params || []);
          if (!r || !r.ok) { lastError = { code: 'db_error', message: r ? String(r.err) : 'no answer' }; return null; }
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
    const declare = () => request('declareResource', { name: RES, lib: base.LIB_VERSION });
    declare();
    lsmp.on('resourceStart', (name) => {
      if (name !== 'rlx') return;
      if (typeof setTimeout === 'function') setTimeout(declare, 2000); else declare();
    });
  }

  globalThis.RLX = RLX;
  if (typeof module !== 'undefined' && module.exports) module.exports = RLX;
})();
