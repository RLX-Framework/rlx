// RLX: what each resource needs to declare (RLX.DeclareRights), read in its server scripts.
//   node tools/rlx_rights.mjs resources            the rights each one uses
//   node tools/rlx_rights.mjs resources --check    fails if a bundled declaration misses one, or asks too much
import fs from 'node:fs'
import path from 'node:path'
const root = process.argv[2] || 'resources'
const src = fs.readFileSync(path.join(root, 'rlx/server/rights.lua'), 'utf8')
const table = (name) => {
  const block = src.slice(src.indexOf('local ' + name + ' = {'))
  const out = {}
  for (const m of block.slice(0, block.indexOf('\n}')).matchAll(/^  (\w+) = \{([\s\S]*?)\},?$/gm)) for (const f of m[2].matchAll(/"(\w+)"/g)) out[f[1]] = m[1]
  return out
}
const FN = table('FUNCTIONS'), METHOD = table('METHODS')
const TX = {}
for (const m of fs.readFileSync(path.join(root, 'rlx/server/transact.lua'), 'utf8').matchAll(/^S\.(\w+) = (.*(?:\n  .*)?)/gm)) {
  const r = /right = "(\w+)"/.exec(m[2]); TX[m[1]] = r ? r[1] : /society/.test(m[2]) ? 'societies' : 'money'
}
let bad = 0
for (const res of fs.readdirSync(root).filter((r) => r.startsWith('rlx_')).sort()) {
  const mf = path.join(root, res, 'manifest.json')
  if (!fs.existsSync(mf)) continue
  const files = [].concat(JSON.parse(fs.readFileSync(mf, 'utf8')).server_scripts || []).filter((f) => !f.startsWith('@') && !f.includes('*'))
  const need = {}
  const add = (r, what) => { if (r) (need[r] ||= new Set()).add(what) }
  let declared = null
  for (const f of files) {
    const text = fs.readFileSync(path.join(root, res, f), 'utf8').replace(/--.*$/gm, '')
    for (const m of text.matchAll(/RLX\.(\w+)/g)) {
      const n = m[1]
      add(FN[n[0].toLowerCase() + n.slice(1)], n)
      if (n === 'DB') add('database', 'DB')
      if (['AddHook', 'AddPlayerMethod', 'OverridePlayerMethod'].includes(n)) add('hooks', n)
    }
    for (const m of text.matchAll(/\btx\.(\w+)/g)) add(TX[m[1]], 'tx.' + m[1])
    for (const m of text.matchAll(/[\w)\]][.:](\w+)\(/g)) if (METHOD[m[1]] && !/\btx$/.test(text.slice(0, m.index + 1))) add(METHOD[m[1]], m[1])
    const d = /RLX\.DeclareRights\(\{([\s\S]*?)\}\)/.exec(text)
    if (d) declared = [...d[1].matchAll(/^\s*(\w+) = "/gm)].map((x) => x[1])
  }
  const names = Object.keys(need).sort()
  if (process.argv.includes('--check')) {
    const miss = names.filter((n) => !(declared || []).includes(n)), extra = (declared || []).filter((n) => !names.includes(n))
    if (files.length && (!declared && names.length || miss.length || extra.length)) { bad++; console.log(`${res}: missing ${miss.join(', ') || '-'} | not used ${extra.join(', ') || '-'}`) }
  } else console.log(res + ': ' + (names.map((n) => `${n} (${[...need[n]].slice(0, 6).join(', ')})`).join('; ') || 'nothing'))
}
if (process.argv.includes('--check')) { console.log(bad ? `rights: ${bad} resource(s) to fix` : 'rights: every declaration matches'); process.exit(bad ? 1 : 0) }
