// RLX: builds the editor types of the API from the code and the README.
//
//   node tools/rlx_types.js resources            writes rlx/types/rlx.lua and rlx/types/rlx.d.ts
//   node tools/rlx_types.js resources --check    fails if they are out of date, or if a
//                                               function of the API has no description
//
// Sources: lib/rlx.lua (functions of the library and their comments),
// server/api.lua and client/api.lua (every RLX.Xxx answered by rlx),
// the Player methods (server/*.lua), Hooks.NAMES (server/hooks.lua), the error
// codes (E("...") and the English developer messages), and the README tables
// (descriptions, events). Types come from the parameter names, and from the
// RETURNS table below for what a function gives back.

'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = process.argv[2] || 'resources';
const CHECK = process.argv.includes('--check');
const CORE = path.join(ROOT, 'rlx');
const read = (p) => fs.readFileSync(path.join(CORE, p), 'utf8').replace(/\r\n/g, '\n');

// ---------------------------------------------------------------------------
// Types by parameter name
// ---------------------------------------------------------------------------

const PARAM_TYPES = {
  integer: ['source', 'src', 'target', 'playerId', 'charId', 'slot', 'count', 'grade', 'netId', 'entity', 'vehicle', 'ped',
    'dimension', 'ms', 'durationMs', 'duration', 'limit', 'seconds', 'minutes', 'pos', 'toPos', 'index', 'amount', 'price',
    'money', 'n', 'max', 'min', 'weight', 'ammo', 'id_number', 'killer', 'instance', 'blip', 'handle'],
  number: ['radius', 'maxDistance', 'distance', 'heading', 'value', 'volume', 'speed', 'x', 'y', 'z', 'range', 'scale', 'alpha', 'ev'],
  string: ['name', 'item', 'account', 'job', 'gang', 'license', 'plate', 'citizenid', 'cid', 'key', 'kind', 'text', 'reason',
    'label', 'weapon', 'stash', 'society', 'iban', 'permission', 'command', 'resource', 'dict', 'clip', 'event', 'status',
    'title', 'message', 'sound', 'url', 'model', 'type', 'interior', 'garage', 'method', 'field', 'lang', 'locale', 'scope',
    'scenario', 'effect', 'asset', 'property', 'shop', 'recipe', 'bench', 'prefix', 'action', 'line', 'firstname', 'lastname',
    'icon', 'color', 'state'],
  'RLX.Vec3': ['coords', 'position', 'spot', 'center'],
  table: ['opts', 'options', 'def', 'data', 'info', 'filter', 'metadata', 'md', 'props', 'skin', 'outfit', 'changes', 'args',
    'list', 'items', 'points', 'params', 'config', 'set', 'values', 'settings', 'flags', 'clock'],
  function: ['fn', 'cb', 'handler', 'callback', 'onPress', 'onRelease', 'onEnter', 'onExit'],
  boolean: ['yes', 'enabled', 'onDuty', 'onDutyOnly', 'locked', 'temporary', 'force', 'frozen', 'invincible', 'withVehicle',
    'visible', 'loop', 'show', 'hidden', 'paused'],
};
const TYPE_OF = {};
for (const [t, names] of Object.entries(PARAM_TYPES)) for (const n of names) TYPE_OF[n] = t;
const typeOf = (name) => TYPE_OF[name] || (/Id$/.test(name) ? 'integer' : /^is|^has/.test(name) ? 'boolean' : 'any');

// What some functions give back (the others: any, or boolean for Is / Has).
const RETURNS = {
  GetPlayer: 'RLX.xPlayer|nil', GetPlayerFromId: 'RLX.xPlayer|nil', GetPlayerFromCitizenId: 'RLX.xPlayer|nil',
  GetPlayerFromIdentifier: 'RLX.xPlayer|nil', GetPlayerFromCharId: 'RLX.xPlayer|nil', GetExtendedPlayers: 'RLX.xPlayer[]',
  GetPlayers: 'RLX.PlayerSummary[]', GetPlayersByJob: 'integer[]', GetPlayersByGang: 'integer[]', GetPlayerCount: 'integer',
  GetDutyCounts: 'table<string, integer>', GetPlayerCoords: 'RLX.Vec3|nil', GetVersion: 'RLX.Version', GetLocale: 'string',
  GetLastError: 'RLX.ErrorCode|nil, string|nil', GetIban: 'string|nil', GetTransactions: 'RLX.Statement[]|nil',
  GetSocietyTransactions: 'RLX.Statement[]|nil', TransferMoney: 'boolean, RLX.TransferReceipt|string|nil',
  SetSeason: 'boolean, string|nil', GetSeason: 'string, string|nil', GetSeasons: 'string[]', SetSnow: 'boolean, string|nil', GetSnow: 'RLX.Snow, boolean|nil', ClearSnowTracks: 'boolean', GetSocietyMoney: 'integer|nil',
  AddPoint: 'string', AddBlip: 'string|integer', AddTarget: 'string', AddProp: 'string', AddPed: 'string',
  AddCron: 'string', AddRecipe: 'string', CreateInstance: 'integer|nil', GetClosestPlayer: 'integer|nil, number|nil',
  GetClosestVehicle: 'integer|nil', Cooldown: 'boolean, integer|nil', AddVehicle: 'string|nil, string|nil',
  GetVehicleKeys: 'string[]', GetProperty: 'RLX.Property|nil', GetProperties: 'RLX.Property[]',
  GetCurrentProperty: 'RLX.Property|nil', GetPlayerData: 'table|nil', GetDeathInfo: 'table',
  Transaction: 'boolean, table|string', DeclareRights: 'boolean', HasRight: 'boolean, string|nil', FindItem: 'table|nil', GetItemHistory: 'table[]|nil', GetRights: 'table',
};

// Functions the JavaScript library defines itself (the others are asked from rlx).
const JS_EXPLICIT = new Set(['GetPlayer', 'GetPlayerFromId', 'GetPlayerFromCitizenId', 'GetPlayerFromIdentifier', 'GetPlayerFromCharId',
  'GetPlayers', 'GetExtendedPlayers', 'RegisterUsableItem', 'AddPoint', 'AddZoneTrigger', 'AddCron', 'RegisterJobAction', 'AddTarget',
  'StartRoute', 'RegisterServerCallback', 'RegisterCommand', 'OnKey', 'TriggerServerCallback', 'Callback', 'On', 'Localize',
  'GetLastError', 'Call', 'Request']);
// Lua only (they must answer during the action, or run in the Lua library itself).
// The steps of RLX.Transaction (server/transact.lua): [name, parameters].
const TX_STEPS = [
  ['addMoney', 'who: integer|string, amount: integer, reason?: string'], ['removeMoney', 'who: integer|string, amount: integer, reason?: string'],
  ['addAccountMoney', 'who: integer|string, account: string, amount: integer, reason?: string'],
  ['removeAccountMoney', 'who: integer|string, account: string, amount: integer, reason?: string'],
  ['addSocietyMoney', 'name: string, amount: integer, reason?: string'], ['removeSocietyMoney', 'name: string, amount: integer, reason?: string'],
  ['addItem', 'who: integer|string, item: string, count?: integer, metadata?: table'], ['removeItem', 'who: integer|string, item: string, count?: integer, which?: table|string'],
  ['addStashItem', 'stash: string, item: string, count?: integer, metadata?: table'], ['removeStashItem', 'stash: string, item: string, count?: integer, which?: table|string'],
  ['moveItem', 'from: integer|string, to: integer|string, item: string, count?: integer, which?: table|string'],
  ['addVehicle', 'citizenid: string, model: string, opts?: table'], ['setVehicleOwner', 'plate: string, citizenid: string'], ['removeVehicle', 'plate: string'],
  ['setPropertyOwner', 'id: string, citizenid?: string'], ['query', 'sql: string, params?: table, opts?: table'],
];
const RIGHTS = ['money', 'items', 'vehicles', 'characters', 'players', 'societies', 'properties', 'stashes', 'world', 'registry', 'hooks', 'database', 'staff'];
const tsParams = (t) => t.replace(/integer\|string/g, 'number | string').replace(/integer/g, 'number').replace(/table\|string/g, 'Record<string, any> | string').replace(/\btable\b/g, 'any');
const LUA_ONLY = new Set(['AddHook', 'AddPlayerMethod', 'OverridePlayerMethod', 'Translator', 'RunHook']);

const PRIVATE_METHODS = new Set(['sync', 'markDirty', 'updatePublicMeta', 'clearPublicMeta', 'inventoryChanged', 'rawInventory',
  'new', 'save', 'flush', 'summary', 'toClient', 'slotAtPos', 'changeItemMoney']);
const INTERNAL_FNS = new Set(['player', 'playerField', 'registerHook', 'translate', 'request', 'registerCommand', 'registerClientCommand',
  'registerPlayerMethod', 'methodResult', 'probe', 'registerProvider_internal']);

const upper = (s) => s.charAt(0).toUpperCase() + s.slice(1);

// ---------------------------------------------------------------------------
// Reading the code
// ---------------------------------------------------------------------------

function commentAbove(lines, i) {
  const out = [];
  for (let j = i - 1; j >= 0; j--) {
    const t = lines[j].trim();
    if (!t.startsWith('--') || t.startsWith('---')) break;
    out.unshift(t.replace(/^--\s?/, ''));
  }
  return out.join(' ').replace(/\s+/g, ' ').trim();
}

// A parameter name both Lua and TypeScript accept (an example value like true or 3 is not one).
const RESERVED = new Set(['and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'goto', 'if', 'in', 'local', 'nil', 'not',
  'or', 'repeat', 'return', 'then', 'true', 'until', 'while', 'default', 'delete', 'new', 'class', 'var', 'const', 'let', 'this', 'null', 'undefined']);
const isParam = (p) => /^[A-Za-z_]\w*$/.test(p) && !RESERVED.has(p);

function splitParams(s) {
  return s.split(',').map((p) => p.trim()).filter((p) => p && p !== '...');
}

// lib/rlx.lua: { name: { side, params, doc, alias } }
function readLib() {
  const lines = read('lib/rlx.lua').split('\n');
  const out = {};
  let side = 'shared';
  lines.forEach((line, i) => {
    if (line === 'if SERVER then') side = 'server';
    else if (line === 'else' && side === 'server') side = 'client';
    else if (line === 'end' && side !== 'shared') side = 'shared';
    let m = /^\s*function RLX\.([\w.]+)\(([^)]*)\)/.exec(line);
    if (m) {
      const key = m[1] + '@' + side;
      out[key] = { name: m[1], side, params: splitParams(m[2]), doc: commentAbove(lines, i) };
      return;
    }
    m = /^\s*RLX\.(\w+) = RLX\.(\w+)\s*$/.exec(line);
    if (m) out[m[1] + '@' + side] = { name: m[1], side, alias: m[2], doc: '' };
  });
  return out;
}

// server/api.lua or client/api.lua: { name: { params, doc } } (name in RLX form: GetPlayer)
function readApi(file) {
  const lines = read(file).split('\n');
  const out = {};
  lines.forEach((line, i) => {
    const m = /^F\.(\w+) = (.*)$/.exec(line);
    if (!m) return;
    const fm = /^function\(([^)]*)\)/.exec(m[2]);
    let params = null;
    if (fm) {
      params = splitParams(fm[1]);
      if (params.length && ['_', 'from', 'res', 'resource'].includes(params[0])) params.shift();
    }
    out[m[1]] = { name: upper(m[1]), fn: m[1], params, doc: commentAbove(lines, i), alias: (/^F\.(\w+)\s*$/.exec(m[2]) || [])[1] };
  });
  return out;
}

function readMethods() {
  const out = {};
  for (const f of fs.readdirSync(path.join(CORE, 'server'))) {
    if (!f.endsWith('.lua')) continue;
    const lines = read('server/' + f).split('\n');
    lines.forEach((line, i) => {
      const m = /^function Player[:.](\w+)\(([^)]*)\)/.exec(line);
      if (!m || PRIVATE_METHODS.has(m[1]) || m[1].startsWith('_')) return;
      if (!out[m[1]]) out[m[1]] = { name: m[1], params: splitParams(m[2]).filter((p) => p !== 'self'), doc: commentAbove(lines, i) };
    });
  }
  return out;
}

function readHooks() {
  const lines = read('server/hooks.lua').split('\n');
  const out = [];
  let last = null;
  let inNames = false;
  for (const line of lines) {
    if (line.startsWith('Hooks.NAMES = {')) { inNames = true; continue; }
    if (inNames && line.startsWith('}')) break;
    if (!inNames) continue;
    const m = /^\s*(\w+) = true,\s*(?:--\s*(.*))?$/.exec(line);
    if (!m) continue;
    let fields = last ? last.fields : [], note = '';
    if (m[2]) {
      const fm = /\{([^}]*)\}(.*)$/.exec(m[2]);
      if (fm) { fields = splitParams(fm[1]); note = fm[2].trim(); }
    }
    last = { name: m[1], fields, note };
    out.push(last);
  }
  return out;
}

// Same rule as Errors.codeOf (shared/util.lua).
function slug(msg) {
  if (/^module_disabled:/.test(msg)) return 'module_disabled';
  const head = (/^([^:(]+)/.exec(msg) || [msg, msg])[1];
  const s = head.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');
  return (s || 'error').slice(0, 48);
}

function readErrorCodes() {
  const codes = new Set(['exception', 'unknown_function', 'module_disabled', 'error', 'rlx_unavailable', 'no_coroutine', 'timeout', 'send_failed']);
  for (const dir of ['server', 'client']) {
    for (const f of fs.readdirSync(path.join(CORE, dir))) {
      if (!f.endsWith('.lua')) continue;
      const src = read(dir + '/' + f);
      for (const m of src.matchAll(/\bE\("(\w+)"/g)) codes.add(m[1]);
      for (const m of src.matchAll(/return (?:nil|false), "([^"]+)"/g)) codes.add(slug(m[1]));
    }
  }
  return [...codes].sort();
}

// The comments of README examples: a description only when there is nothing else.
const exampleDocs = new Set();

// README: descriptions of functions and methods, and the events.
function readReadme() {
  const lines = read('README.md').split('\n');
  const fnDocs = {}, methodDocs = {}, events = { server: [], client: [] };
  let h2 = '', h3 = '', inCode = false;
  const clean = (s) => s.replace(/`/g, '').replace(/\[([^\]]+)\]\([^)]*\)/g, '$1').replace(/\*\*/g, '').trim();
  const note = (name, sig, doc, weak) => {
    const d = fnDocs[name] || (fnDocs[name] = { sigs: [], docs: [], weak: [], examples: [] });
    if (sig !== null) d.sigs.push(sig);
    const list = weak === 'example' ? d.examples : weak ? d.weak : d.docs;
    if (doc && !list.includes(doc)) list.push(doc);
  };
  for (const line of lines) {
    if (line.startsWith('```')) { inCode = !inCode; continue; }
    if (inCode) {
      // A call in an example, with its comment: RLX.TransferMoney(...)  -- what it does
      const m = /RLX\.(\w+)\(([^)]*)\).*?--\s*(.+)$/.exec(line);
      if (m) { note(m[1], null, m[3].trim(), 'example'); exampleDocs.add(m[3].trim()); }
      continue;
    }
    if (line.startsWith('## ')) { h2 = line.slice(3).trim(); h3 = ''; continue; }
    if (line.startsWith('### ')) { h3 = line.slice(4).trim(); continue; }
    if (!line.startsWith('|')) {
      // Prose that names functions: the sentence is a description to fall back on.
      const plain = clean(line.replace(/^[-*]\s+/, '').replace(/^\*\*[^*]+\.\*\*\s*/, ''));
      for (const m of line.matchAll(/`(?:RLX\.)?([A-Z]\w+)\(([^`]*)\)`/g)) note(m[1], m[2], plain.slice(0, 300), true);
      continue;
    }
    if (/^\|\s*-/.test(line)) continue;
    const cells = line.split('|').slice(1, -1).map((c) => c.trim());
    if (cells.length < 2) continue;
    const [first, desc] = cells;
    if (h2 === 'Events' && (h3 === 'Server' || h3 === 'Client')) {
      for (const m of first.matchAll(/`rlx:(\w+(?::\w+)?)`/g)) events[h3.toLowerCase()].push({ name: m[1], args: clean(desc) });
      continue;
    }
    if (h2 === 'The xPlayer object') {
      for (const m of first.matchAll(/`(\w+)\(([^`]*)\)`/g)) {
        if (!methodDocs[m[1]]) methodDocs[m[1]] = { params: m[2], doc: clean(desc) };
      }
      continue;
    }
    // A row of functions: `RLX.A(x)`  (the short form is a function of the same row).
    if (/`RLX\.\w/.test(first)) {
      for (const m of first.matchAll(/`(?:RLX\.)?([A-Z][\w.]*)\(([^`]*)\)`/g)) note(m[1], m[2], clean(desc), false);
    }
  }
  return { fnDocs, methodDocs, events };
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

const lib = readLib();
const serverApi = readApi('server/api.lua');
const clientApi = readApi('client/api.lua');
const methods = readMethods();
const hooks = readHooks();
const codes = readErrorCodes();
const readme = readReadme();

// One entry per public name: { name, sides: Set, params, doc, jsOk }
const fns = {};
function addFn(name, side, params, doc, viaApi) {
  if (name === 'LIB_VERSION' || name === 'Request' || name === 'CheckCapabilities') return;
  const e = fns[name] || (fns[name] = { name, sides: new Set(), params: null, docs: [], viaApi: false, sideParams: {} });
  e.sides.add(side);
  if (params && !e.sideParams[side]) e.sideParams[side] = params;
  if (params && (!e.params || params.length > e.params.length)) e.params = params;
  if (doc && !e.docs.includes(doc)) e.docs.push(doc);
  if (viaApi) e.viaApi = true;
}
for (const [, api, side] of [[0, serverApi, 'server'], [0, clientApi, 'client']]) {
  for (const f of Object.values(api)) {
    if (INTERNAL_FNS.has(f.fn)) continue;
    addFn(f.name, side, f.params, f.doc, true);
  }
}
for (const e of Object.values(lib)) {
  if (e.name.includes('.')) continue; // RLX.DB.*: written by hand below
  const side = e.side === 'shared' ? 'both' : e.side;
  for (const s of side === 'both' ? ['server', 'client'] : [side]) {
    if (e.alias) {
      const target = fns[e.alias];
      addFn(e.name, s, target ? target.params : null, 'Same as RLX.' + e.alias + '.', false);
    } else addFn(e.name, s, e.params, e.doc, false);
  }
}
// Splits "source, coords, { heading, keepVehicle }" at the top level.
function topLevel(sig) {
  const out = [];
  let depth = 0, cur = '';
  for (const ch of sig) {
    if (ch === '{' || ch === '(' || ch === '[') depth++;
    if (ch === '}' || ch === ')' || ch === ']') depth--;
    if (ch === ',' && depth === 0) { out.push(cur.trim()); cur = ''; } else cur += ch;
  }
  if (cur.trim()) out.push(cur.trim());
  return out;
}
for (const [name, d] of Object.entries(readme.fnDocs)) {
  const e = fns[name];
  if (!e) continue;
  // README descriptions of a table row first, then the code comment, the README prose, the examples.
  e.docs = [...new Set([...d.docs, ...e.docs, ...d.weak, ...d.examples])];
  // The README's parameter names (source rather than src), positions kept.
  const sig = d.sigs.slice().sort((a, b) => topLevel(b).length - topLevel(a).length)[0];
  if (sig !== undefined) {
    const parts = topLevel(sig);
    const code = e.params || [];
    const n = Math.max(parts.length, code.length);
    const merged = [];
    for (let i = 0; i < n; i++) {
      const p = parts[i];
      if (p && isParam(p)) merged.push(p);
      else if (code[i]) merged.push(code[i]);
      else if (p && /^\{/.test(p)) merged.push('opts');
      else if (p && /^\w+\s*=/.test(p)) break;
    }
    if (merged.length) e.params = merged.filter((p, i) => merged.indexOf(p) === i);
  }
}

const names = Object.keys(fns).sort();
const undocumented = names.filter((n) => fns[n].docs.length === 0);

// ---------------------------------------------------------------------------
// Lua (LuaLS) output
// ---------------------------------------------------------------------------

const REQUIRED_FIRST = new Set(['source', 'src', 'name', 'def', 'plate', 'citizenid', 'model', 'coords', 'key', 'id', 'job', 'netId', 'entity', 'text']);
const luaType = (t) => t;
const tsType = (t) => ({ integer: 'number', number: 'number', string: 'string', boolean: 'boolean', table: 'Record<string, any>',
  function: '(...args: any[]) => any', 'RLX.Vec3': 'RLX.Vec3', any: 'any' }[t] || 'any');
const tsReturn = (r) => {
  const first = r.split(',')[0].trim();
  return first.split('|').map((p) => {
    p = p.trim();
    if (p === 'nil') return 'null';
    if (p.endsWith('[]')) return tsType(p.slice(0, -2)) === 'any' && p.startsWith('RLX.') ? p : tsType(p.slice(0, -2)) + '[]';
    if (p.startsWith('RLX.')) return p;
    if (p.startsWith('table<')) return 'Record<string, number>';
    return tsType(p);
  }).join(' | ');
};
// The description: the best text, then a second one when it adds something (never an example).
const norm = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
function describe(e) {
  const best = e.docs.filter((d) => !exampleDocs.has(d));
  if (!best.length) return (e.docs[0] || '').trim();
  const [a, b] = best;
  if (!b || norm(a).includes(norm(b))) return a.trim();
  if (norm(b).includes(norm(a))) return b.trim();
  return (a.replace(/[.:;,]?\s*$/, '.') + ' ' + b).trim();
}
// What the xPlayer getters return, and descriptions where a README row is shared by several methods.
const METHOD_RETURNS = {
  getAccount: 'RLX.Account|nil', getAccountMoney: 'integer', getMoney: 'integer', getAccounts: 'RLX.Account[]', getAccountName: 'string',
  getCharId: 'integer', getCitizenId: 'string', getIdentifier: 'string', getLsmpId: 'integer|nil', getLicense: 'string', getSource: 'integer',
  getCoords: 'RLX.Vec3', getDob: 'string', getFirstName: 'string', getLastName: 'string', getName: 'string', getSex: 'string', getHeight: 'integer',
  getJob: 'RLX.JobInfo', getGang: 'RLX.JobInfo', getGroup: 'string', getIban: 'string|nil',
  getInventory: 'table[]', getInventoryItem: 'table|nil', getItem: 'table|nil', getItemBySlot: 'table|nil', getItemCount: 'integer',
  getWeight: 'integer', getMaxWeight: 'integer', getStatus: 'number|nil', getStatuses: 'table', getTransactions: 'RLX.Statement[]',
  getVehicles: 'table[]', getWeaponAmmo: 'integer', getPlaytime: 'table', getProperties: 'table[]', getLicenses: 'table[]', getLoadout: 'table[]',
};
const METHOD_DOCS = {
  getCharId: 'The character id in the database.',
  getCitizenId: 'The citizen ID of the character ("AB12CD34").',
  getIdentifier: 'Same as getCitizenId: the character, not the account.',
  getLsmpId: 'The LS:MP account id (nil for a guest).',
  getLicense: '"lsmp:<id>" (or "guest:<source>"): the account.',
  getMoney: 'The cash (money account).',
  getLoadout: 'The weapons the character carries.',
  getWeaponAmmo: 'The rounds of a weapon ("pistol" = "WEAPON_PISTOL"), 0 without it.',
  getMeta: 'A saved value of the character (metadata).',
};
const sideText = (e) => (e.sides.size === 2 ? 'server and client' : [...e.sides][0]);
function returnsOf(name) {
  if (RETURNS[name]) return RETURNS[name];
  if (/^(Is|Has|Can)[A-Z]/.test(name)) return 'boolean';
  return 'any';
}

// The client form of a function that takes other parameters on the server.
function clientVariant(e) {
  const s = e.sideParams.server, c = e.sideParams.client;
  if (!s || !c || e.sides.size < 2) return null;
  return s.join(',') === c.join(',') ? null : c;
}

function luaDoc(text) {
  return text.split(/(?<=\.) /).map((s) => '--- ' + s).join('\n');
}

function buildLua() {
  const o = [];
  o.push('---@meta');
  o.push('-- RLX: types of the API for the Lua language server (completion, documentation on hover, checks).');
  o.push('-- Generated by tools/rlx_types.js from the code and the README: do not edit by hand.');
  o.push('-- Visual Studio Code with the "Lua" extension: add this folder to "Lua.workspace.library"');
  o.push('-- in your .vscode/settings.json, for example "../rlx/types".');
  o.push('');
  o.push('---@alias RLX.Source integer A player\'s id on the server.');
  o.push('');
  o.push('---@class RLX.Vec3');
  o.push('---@field x number');
  o.push('---@field y number');
  o.push('---@field z number');
  o.push('---@field heading? number');
  o.push('');
  o.push('---@class RLX.Version');
  o.push('---@field framework string The version of RLX.');
  o.push('---@field lib string The version of the library.');
  o.push('');
  o.push('---@class RLX.Snow The snow of every player (RLX.SetSnow).');
  for (const f of ['enabled boolean', 'native boolean The game own snow too.', 'depth number In meters, 0.03 to 0.8.', 'coverage number 0 (bare ground) to 1 (full layer).', 'tracks boolean Feet and wheels mark it.']) o.push('---@field ' + f);
  o.push('');
  o.push('---@class RLX.TransferReceipt What RLX.TransferMoney really moved (a hook can change it).');
  o.push('---@field amount integer');
  o.push('---@field fee integer');
  o.push('');
  o.push('---@class RLX.PlayerSummary');
  for (const f of ['source integer', 'charId integer', 'citizenid string', 'name string', 'job string', 'jobGrade integer', 'onDuty boolean', 'gang string']) o.push('---@field ' + f);
  o.push('');
  o.push('---@class RLX.Statement A line of a statement (RLX.GetTransactions).');
  for (const f of ['id integer', 'account string', 'amount integer', 'balance integer', 'reason string', 'label string', 'other? string', 'otherName? string', 'otherIban? string', 'time integer']) o.push('---@field ' + f);
  o.push('');
  o.push('---@class RLX.Property');
  for (const f of ['id string', 'label string', 'interior string', 'price integer', 'owner? string', 'locked boolean']) o.push('---@field ' + f);
  o.push('');
  o.push('---@class RLX.Account');
  for (const f of ['name string', 'label string', 'money integer', 'item? string']) o.push('---@field ' + f);
  o.push('');
  o.push('---@class RLX.JobInfo');
  for (const f of ['name string', 'label string', 'grade integer', 'grade_name string', 'grade_label string', 'grade_salary integer', 'isBoss boolean', 'onDuty boolean']) o.push('---@field ' + f);
  o.push('');
  o.push('-- The stable code of a failure: RLX.GetLastError() after a call that returned nil or false.');
  o.push('---@alias RLX.ErrorCode ' + codes.map((c) => '"' + c + '"').join('|'));
  o.push('');
  o.push('-- Events: RLX.On("playerLoaded", fn) listens to "rlx:playerLoaded".');
  const evNames = [...new Set([...readme.events.server, ...readme.events.client].map((e) => e.name))].sort();
  o.push('---@alias RLX.EventName ' + evNames.map((n) => '"' + n + '"').join('|'));
  o.push('');

  // xPlayer
  o.push('-- The player in game (RLX.GetPlayer). Methods work with . and with :');
  o.push('---@class RLX.xPlayer');
  for (const f of ['source integer', 'playerId integer', 'charId integer', 'citizenid string', 'identifier string',
    'job RLX.JobInfo Read live.', 'gang RLX.JobInfo Read live.', 'accounts table Read live (a copy).', 'inventory table Read live (a copy).',
    'metadata table Read live (a copy).', 'name string', 'firstname string', 'lastname string', 'dob string', 'sex string',
    'height integer', 'coords RLX.Vec3', 'group string', 'maxWeight integer', 'loadout table', 'licenses table', 'statuses table', 'vars table']) {
    o.push('---@field ' + f);
  }
  const mnames = [...new Set([...Object.keys(methods), ...Object.keys(readme.methodDocs)])].sort();
  for (const m of mnames) {
    const code = methods[m];
    const rd = readme.methodDocs[m];
    if (!code && !rd) continue;
    const params = code ? code.params : rd.params.split(',').map((p) => p.trim()).filter(isParam);
    const sig = params.map((p, i) => p + (i === 0 ? '' : '?') + ': ' + luaType(typeOf(p))).join(', ');
    const ret = METHOD_RETURNS[m] || (/^(get|is|has|can)/.test(m) ? (/^(is|has|can)/.test(m) ? 'boolean' : 'any') : 'boolean, string?');
    const doc = METHOD_DOCS[m] || (rd && rd.doc) || (code && code.doc) || '';
    o.push('---@field ' + m + ' fun(' + sig + '): ' + ret + (doc ? ' ' + doc : ''));
  }
  o.push('');

  // Hook data
  for (const h of hooks) {
    o.push('---@class RLX.HookData.' + h.name);
    for (const f of h.fields) o.push('---@field ' + f + ' ' + (f === 'source' || f === 'target' ? 'any' : luaType(typeOf(f))));
  }
  o.push('');
  o.push('---@alias RLX.HookName ' + hooks.map((h) => '"' + h.name + '"').join('|') + '|string');
  o.push('');

  o.push('---@class RLXLib');
  o.push('---@field LIB_VERSION string The version of RLX.');
  o.push('---@field DB RLX.DB');
  o.push('RLX = {}');
  o.push('');
  o.push('---@class RLX.DB Database (server; also in the sandbox). Call from a handler or a thread.');
  o.push('---@field query fun(sql: string, params?: any[]): table|nil, string? Every row, or { affectedRows, insertId }.');
  o.push('---@field single fun(sql: string, params?: any[]): table|nil, string? The first row.');
  o.push('---@field scalar fun(sql: string, params?: any[]): any The first value of the first row.');
  o.push('---@field insert fun(sql: string, params?: any[]): integer|nil, string? The created id.');
  o.push('---@field update fun(sql: string, params?: any[]): integer|nil, string? The number of affected rows.');
  o.push('');

  o.push('---@class RLX.Tx The steps of RLX.Transaction, done all together or not at all.');
  for (const [k, sig] of TX_STEPS) o.push('---@field ' + k + ' fun(' + sig + ')');
  o.push('');
  o.push('---@alias RLX.Right ' + RIGHTS.map((r) => '"' + r + '"').join('|'));
  o.push('');
  for (const n of names) {
    const e = fns[n];
    const params = n === 'Transaction' ? ['fn'] : e.params || [];
    o.push('--- [' + sideText(e) + '] ' + describe(e));
    if (n === 'Transaction') {
      o.push('---@param fn fun(tx: RLX.Tx): (boolean|nil), string?', '---@return boolean ok, table|string info_or_reason', 'function RLX.Transaction(fn) end', '');
      continue;
    }
    if (n === 'DeclareRights') {
      o.push('---@param list table<RLX.Right, string>|RLX.Right[]', '---@return boolean ok, string? err', 'function RLX.DeclareRights(list) end', '');
      continue;
    }
    const alt = clientVariant(e);
    if (alt) o.push('---@overload fun(' + alt.map((p) => p + '?: ' + luaType(typeOf(p))).join(', ') + '): any, string? On the client.');
    params.forEach((p, i) => {
      const optional = !(i === 0 && REQUIRED_FIRST.has(p));
      o.push('---@param ' + p + (optional ? '?' : '') + ' ' + luaType(typeOf(p)));
    });
    if (n === 'AddHook') {
      for (const h of hooks) o.push('---@overload fun(name: "' + h.name + '", fn: fun(data: RLX.HookData.' + h.name + '): (boolean|table|nil), string?)');
    }
    if (n === 'On') o.push('---@param name RLX.EventName|string');
    const ret = returnsOf(n);
    o.push('---@return ' + (ret.includes(',') ? ret : ret + (ret === 'any' ? ' result' : '') + ', string? err'));
    o.push('function RLX.' + n + '(' + params.join(', ') + ') end');
    o.push('');
  }
  return o.join('\n');
}

// ---------------------------------------------------------------------------
// TypeScript output
// ---------------------------------------------------------------------------

const TS_RESERVED = new Set(['default', 'function', 'var', 'new', 'delete', 'class', 'in', 'for', 'if', 'return', 'this', 'switch',
  'case', 'typeof', 'void', 'with', 'enum', 'export', 'import', 'extends', 'super', 'const', 'let', 'do', 'while', 'try', 'catch']);
const tsName = (p) => (TS_RESERVED.has(p) ? p + 'Value' : p);

function tsDoc(text, indent) {
  return indent + '/** ' + text.replace(/\*\//g, '* /') + ' */';
}

function buildTs() {
  const o = [];
  o.push('// RLX: TypeScript declarations of the API for JavaScript and TypeScript resources.');
  o.push('// Generated by tools/rlx_types.js from the code and the README: do not edit by hand.');
  o.push('// Use with @rlx/lib/rlx.js. Every function returns a Promise.');
  o.push('');
  o.push('declare namespace RLX {');
  o.push('  type Source = number;');
  o.push('  interface Vec3 { x: number; y: number; z: number; heading?: number }');
  o.push('  interface Version { framework: string; lib: string }');
  o.push('  interface TransferReceipt { amount: number; fee: number }');
  o.push('  interface Snow { enabled: boolean; native: boolean; depth: number; coverage: number; tracks: boolean }');
  o.push('  interface PlayerSummary { source: number; charId: number; citizenid: string; name: string; job: string; jobGrade: number; onDuty: boolean; gang: string }');
  o.push('  type Right = ' + RIGHTS.map((r) => "'" + r + "'").join(' | ') + ';');
  o.push('  interface Tx { ' + TX_STEPS.map(([k, sig]) => k + '(' + tsParams(sig) + '): void').join('; ') + ' }');
  o.push('  interface Statement { id: number; account: string; amount: number; balance: number; reason: string; label: string; other?: string; otherName?: string; otherIban?: string; time: number }');
  o.push('  interface Property { id: string; label: string; interior: string; price: number; owner?: string; locked: boolean }');
  o.push('  interface Account { name: string; label: string; money: number; item?: string }');
  o.push('  interface JobInfo { name: string; label: string; grade: number; grade_name: string; grade_label: string; grade_salary: number; isBoss: boolean; onDuty: boolean }');
  o.push('  /** The stable code of a failure (RLX.GetLastError). */');
  o.push('  type ErrorCode = ' + codes.map((c) => "'" + c + "'").join(' | ') + ';');
  o.push('  interface LastError { code: ErrorCode | string; message: string }');
  o.push('  interface CallResult<T = any> { ok: boolean; value: T | null; second: any; error: string | null; code: ErrorCode | string | null }');
  const evNames = [...new Set([...readme.events.server, ...readme.events.client].map((e) => e.name))].sort();
  o.push('  type EventName = ' + evNames.map((n) => "'" + n + "'").join(' | ') + ';');
  o.push('  type PlayerField = \'job\' | \'gang\' | \'accounts\' | \'inventory\' | \'metadata\' | \'name\' | \'coords\' | \'group\' | \'maxWeight\' | \'loadout\' | \'licenses\' | \'statuses\' | \'vars\' | \'firstname\' | \'lastname\' | \'dob\' | \'sex\' | \'height\';');
  o.push('  /** The player in game (RLX.GetPlayer). Every method returns a Promise. */');
  o.push('  interface xPlayer {');
  o.push('    readonly source: number; readonly playerId: number; readonly charId: number; readonly citizenid: string; readonly identifier: string;');
  o.push('    /** A field read live: await xPlayer.get(\'job\'). */');
  o.push('    get(field: PlayerField): Promise<any>;');
  const mnames = [...new Set([...Object.keys(methods), ...Object.keys(readme.methodDocs)])].sort();
  for (const m of mnames) {
    if (m === 'get') continue;
    const code = methods[m];
    const rd = readme.methodDocs[m];
    if (!code && !rd) continue;
    const params = code ? code.params : rd.params.split(',').map((p) => p.trim()).filter(isParam);
    const sig = params.map((p, i) => tsName(p) + (i === 0 ? '' : '?') + ': ' + tsType(typeOf(p))).join(', ');
    const ret = METHOD_RETURNS[m] ? tsReturn(METHOD_RETURNS[m]) : /^(is|has|can)/.test(m) ? 'boolean' : /^get/.test(m) ? 'any' : 'boolean';
    const doc = METHOD_DOCS[m] || (rd && rd.doc) || (code && code.doc) || '';
    if (doc) o.push(tsDoc(doc, '    '));
    o.push('    ' + m + '(' + sig + '): Promise<' + ret + '>;');
  }
  o.push('    [method: string]: any;');
  o.push('  }');
  o.push('}');
  o.push('');
  o.push('interface RLXLib {');
  o.push('  readonly LIB_VERSION: string;');
  o.push('  /** The whole answer of a call: { ok, value, error, code }. */');
  o.push('  Call<T = any>(fn: string, ...args: any[]): Promise<RLX.CallResult<T>>;');
  o.push('  /** The failure of the last call (null after a success). */');
  o.push('  GetLastError(): RLX.LastError | null;');
  o.push('  /** Listens to a framework event ("playerLoaded" is "rlx:playerLoaded"). */');
  o.push('  On(name: RLX.EventName | string, fn: (...args: any[]) => void): any;');
  o.push('  /** { en, fr } labels in the server\'s language. */');
  o.push('  Localize<T>(t: T, lang?: string): T;');
  o.push('  /** The settings of this resource given in LSAdmin (Resources > Config) laid over your objects, in place: a value of the same type, a JSON object or list, a new entry of a list by its id. onChange(key, value) after each live change. Returns the number of settings laid. */');
  o.push('  UseConfig(tables: Record<string, any>, onChange?: (key: string, value: any) => void): number | null;');
  o.push('  /** Several changes, all or nothing. fn only lists the steps; RLX then does them all, or none. Return false to cancel. */');
  o.push('  Transaction(fn: (tx: RLX.Tx) => any): Promise<{ ok: boolean; value: any; error: string | null; code: string | null }>;');
  o.push('  /** What this resource needs to change, and why: it then gets exactly that. */');
  o.push('  DeclareRights(list: Partial<Record<RLX.Right, string>> | RLX.Right[]): Promise<boolean>;');
  o.push('  DB: {');
  o.push('    query(sql: string, params?: any[]): Promise<any>;');
  o.push('    single(sql: string, params?: any[]): Promise<Record<string, any> | null>;');
  o.push('    scalar(sql: string, params?: any[]): Promise<any>;');
  o.push('    insert(sql: string, params?: any[]): Promise<number | null>;');
  o.push('    update(sql: string, params?: any[]): Promise<number | null>;');
  o.push('  };');
  for (const n of names) {
    const e = fns[n];
    if (LUA_ONLY.has(n) || ['On', 'Localize', 'GetLastError', 'Call', 'Request', 'Transaction', 'DeclareRights'].includes(n)) continue;
    if (!e.viaApi && !JS_EXPLICIT.has(n)) continue; // runs inside the Lua library only
    const params = e.params || [];
    const sig = params.map((p, i) => tsName(p) + ((i === 0 && REQUIRED_FIRST.has(p)) ? '' : '?') + ': ' + tsType(typeOf(p))).join(', ');
    o.push(tsDoc(('[' + sideText(e) + '] ' + describe(e)).trim(), '  '));
    o.push('  ' + n + '(' + sig + '): Promise<' + tsReturn(returnsOf(n)) + '>;');
    const alt = clientVariant(e);
    if (alt) o.push('  ' + n + '(' + alt.map((p) => tsName(p) + '?: ' + tsType(typeOf(p))).join(', ') + '): Promise<any>;');
  }
  o.push('  [fn: string]: any;');
  o.push('}');
  o.push('');
  o.push('declare var RLX: RLXLib;');
  o.push('');
  o.push("declare module '@rlx/lib/rlx.js' {");
  o.push('  const RLX: RLXLib;');
  o.push('  export = RLX;');
  o.push('}');
  o.push('');
  return o.join('\n');
}

// ---------------------------------------------------------------------------

const outputs = { 'types/rlx.lua': buildLua(), 'types/rlx.d.ts': buildTs() };
let stale = 0;
for (const [rel, text] of Object.entries(outputs)) {
  const p = path.join(CORE, rel);
  const old = fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : null;
  if (CHECK) {
    if (old !== text) { stale++; console.log('out of date: rlx/' + rel + ' (run node tools/rlx_types.js ' + ROOT + ')'); }
  } else {
    fs.mkdirSync(path.dirname(p), { recursive: true });
    fs.writeFileSync(p, text);
  }
}
console.log(`RLX types: ${names.length} functions, ${Object.keys(methods).length} xPlayer methods, ${hooks.length} hooks, ${codes.length} error codes`);
if (undocumented.length) console.log('without description (' + undocumented.length + '): ' + undocumented.join(', '));
if (CHECK && (stale || undocumented.length)) process.exit(1);
