// RLX: checks lib/rlx.js (the JavaScript library) with a fake lsmp, server side.
//   node tools/rlx_js_test.js resources/rlx/lib/rlx.js
const handlers = {};
const calls = [];
global.lsmp = {
  getResourceName: () => 'myres',
  onClient: () => {},
  on: (name, fn) => { handlers[name] = fn; },
  onCall: () => {},
  log: () => {}, warn: (m) => console.log('warn', m),
  emitClient: () => {},
  registerCommand: () => () => {},
  async call(name, res, fn, args) {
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
  console.log(fails.length ? 'FAIL ' + fails.join(', ') : 'js lib OK (' + calls.length + ' calls)');
  process.exit(fails.length ? 1 : 0);
})();
