// RLX: checks lib/rlx.js (the JavaScript library) with a fake lsmp, server side.
//   node tools/rlx_js_test.js resources/rlx/lib/rlx.js
const handlers = {};
const calls = [];
// Who owns each call name, as LS:MP keeps it; rlx answers rlx:hello like server/rights.lua.
const owned = {};
const via = { channel: 0, old: 0 };
function own(res, name, fn) {
  if (owned[name]) throw new Error("lsmp.onCall: '" + name + "' is already handled by resource '" + owned[name].res + "'");
  owned[name] = { res, fn };
  return () => { delete owned[name]; };
}
const SECRET = 'ab'.repeat(24);
function hello(name) {
  if (!owned[name] || owned[name].res !== 'myres') return;
  // Somebody else calls the name first, with a channel that is not rlx's.
  if (!owned['rlx:ch:' + 'cd'.repeat(24)]) own('thief', 'rlx:ch:' + 'cd'.repeat(24), () => {});
  owned[name].fn(null, 'cd'.repeat(24));
  if (!owned['rlx:ch:' + SECRET]) own('rlx', 'rlx:ch:' + SECRET, () => {});
  setTimeout(() => owned[name].fn(null, SECRET), 5);
}
global.lsmp = {
  getResourceName: () => 'myres',
  onClient: () => {},
  on: (name, fn) => {
    const list = (handlers[name] && handlers[name].list) || [];
    list.push(fn);
    handlers[name] = (...a) => { for (const f of list) f(...a); };
    handlers[name].list = list;
  },
  onCall: (name, fn) => own('myres', name, fn),
  randomBytes: (n) => new Uint8Array(require('crypto').randomBytes(n)),
  emit: (name, ...a) => { if (name === 'rlx:hello') hello(a[0]); },
  log: () => {}, warn: (m) => console.log('warn', m),
  emitClient: () => {},
  registerCommand: () => () => {},
  async call(name, res, fn, args) {
    if (name === 'rlx:ch:' + SECRET && res === 'call') via.channel++; else via.old++;
    calls.push([fn, args]);
    if (fn === 'getConfig') return { ok: true, r1: 'fr' };
    if (fn === 'getPlayer') return { ok: true, r1: { source: 3, charId: 7, citizenid: 'ABC12345' } };
    if (fn === 'player' && args.a2 === 'removeMoney') return { ok: true, r1: false, r2: "Vous n'avez pas assez d'argent.", code: 'not_enough_money' };
    if (fn === 'player' && args.a2 === 'addItem') return { ok: true, r1: true };
    if (fn === 'getPlayerCount') return { ok: true, r1: 4 };
    if (fn === 'addPoint') return { ok: true, r1: args.a1.id };
    if (fn === 'nope') return { ok: false, err: 'unknown RLX function: nope', code: 'unknown_function' };
    return { ok: true };
  },
};
const RLX = require(require('path').resolve(process.argv[2]));
(async () => {
  const fails = [];
  const check = (c, m) => { if (!c) fails.push(m); };
  const x = await RLX.GetPlayer(3);
  check(x && x.citizenid === 'ABC12345' && x.source === 3, 'GetPlayer');
  check((await x.removeMoney(5, 'shop')) === false, 'removeMoney false');
  const e = RLX.GetLastError();
  check(e && e.code === 'not_enough_money', 'last error code');
  check((await x.addItem('bread', 1)) === true && RLX.GetLastError() === null, 'addItem resets error');
  check((await RLX.GetPlayerCount()) === 4, 'proxy function');
  const id = await RLX.AddPoint({ coords: { x: 1, y: 2, z: 3 } }, () => {});
  check(typeof id === 'string' && handlers['rlx:point:myres:' + id], 'AddPoint handler ' + id);
  const r = await RLX.Call('nope');
  check(r.ok === false && r.code === 'unknown_function', 'Call failure');
  check(RLX.Localize({ en: 'Bread', fr: 'Pain' }) === 'Pain', 'Localize fr');
  check(typeof globalThis.RLX === 'object' || typeof globalThis.RLX === 'function', 'global');
  let threw = false; try { RLX.AddHook('x', () => {}); } catch (_) { threw = true; }
  check(threw, 'AddHook refused');

  // RLX.UseConfig: settings from LSAdmin laid over the resource's objects.
  const store = {
    'Shops.superette.label': 'Corner shop', 'ShopsConfig.max': '20', 'Shops.mine': '{"label":"Mine","items":[]}',
    'Shops.ltd.items': '[{"name":"water","price":1}]', 'Items.bread.label': 'Baguette', 'Other.key': 5, 'Items.bad': '{"label":',
  };
  const emitted = [];
  lsmp.emit = (name, ...a) => emitted.push([name, a]);
  lsmp.config = { keys: () => Object.keys(store), get: (k) => (k in store ? store[k] : null) };
  const shared = [{ name: 'bread', price: 5 }];
  const tables = {
    Shops: [{ id: 'superette', label: '24/7', items: shared }, { id: 'ltd', label: 'LTD', items: [{ name: 'bread', price: 5 }] }],
    ShopsConfig: { max: 50 }, Items: { bread: { label: { en: 'Bread', fr: 'Pain' }, weight: 250 } },
  };
  const changes = [];
  const n = RLX.UseConfig(tables, (k, v) => changes.push([k, v]));
  check(n === 5, 'UseConfig count ' + n);
  check(tables.Shops[0].label === 'Corner shop' && tables.ShopsConfig.max === 20, 'UseConfig values');
  check(tables.Shops[2] && tables.Shops[2].id === 'mine' && tables.Shops[2].label === 'Mine', 'UseConfig new entry named by its id');
  check(tables.Shops[1].items.length === 1 && tables.Shops[1].items[0].price === 1, 'UseConfig list replaced');
  check(tables.Items.bread.label === 'Baguette', 'UseConfig text over a text in several languages');
  const report = emitted.filter((e) => e[0] === 'rlx:configReport').pop();
  check(report && report[1][0] === 'myres' && report[1][1].refused.some((l) => l.startsWith('Items.bad (invalid JSON')), 'UseConfig report');
  store['ShopsConfig.max'] = 'lots';
  handlers.configChange('ShopsConfig.max', 'lots');
  check(tables.ShopsConfig.max === 20, 'UseConfig live refusal keeps the value');
  delete store['Shops.superette.label'];
  handlers.configChange('Shops.superette.label', null);
  check(tables.Shops[0].label === '24/7' && changes.some((c) => c[0] === 'Shops.superette.label' && c[1] === null), 'UseConfig removal: files value back, onChange told');
  handlers.configChange('Shops.mine', null);
  check(tables.Shops.length === 2, 'UseConfig removed entry taken away');
  // Who is calling: everything goes through the private channel rlx opened, never the thief's.
  check(via.channel > 0 && via.old === 0, 'calls through the certified channel ' + JSON.stringify(via));
  check(!Object.keys(owned).some((n) => n.startsWith('rlx:cb:')), 'the proof name is given back');
  await RLX.DeclareRights({ money: 'Sells things' });
  lsmp.emit = (name, ...a) => { if (name === 'rlx:hello') hello(a[0]); };
  const before = calls.length;
  handlers.resourceStop('rlx');
  handlers.resourceStart('rlx');
  await new Promise((ok) => setTimeout(ok, 2200));
  const again = calls.slice(before).map((c) => c[0]);
  check(again[0] === 'declareRights' && again.includes('declareResource'), 'rights declared again when rlx restarts: ' + again.join(','));
  check(via.old === 0, 'a new channel after the restart');
  console.log(fails.length ? 'FAIL ' + fails.join(', ') : 'js lib OK (' + calls.length + ' calls)');
  process.exit(fails.length ? 1 : 0);
})();
