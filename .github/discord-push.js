// Builds the Discord message of a push (used by .github/workflows/discord.yml):
// what was pushed and what it contains. Posts it when DISCORD_WEBHOOK is set,
// prints it otherwise.
//   node .github/discord-push.js <event.json>
'use strict';
const fs = require('fs');

const event = JSON.parse(fs.readFileSync(process.argv[2] || process.env.GITHUB_EVENT_PATH, 'utf8'));
const commits = event.commits || [];

const cut = (s, n) => (s.length > n ? s.slice(0, n - 1) + '…' : s);
const title = (m) => m.split('\n')[0];
const body = (m) => m.split('\n').slice(1).join('\n').trim();

function build() {
  if (commits.length === 0) return null;
  const unique = (key) => [...new Set(commits.flatMap((c) => c[key] || []))];
  const added = unique('added');
  const modified = unique('modified');
  const removed = unique('removed');
  const files = [...new Set([...added, ...modified, ...removed])];
  // The parts of RLX touched: a resource (resources/<name>/...) or a top-level file.
  const parts = {};
  for (const f of files) {
    const p = f.startsWith('resources/') ? f.split('/')[1] : f.split('/')[0];
    parts[p] = (parts[p] || 0) + 1;
  }
  const partsText = Object.keys(parts).sort().map((p) => '`' + p + '` (' + parts[p] + ')').join(' · ');
  const one = commits.length === 1;
  const description = one
    ? body(commits[0].message)
    : commits.map((c) => '**' + title(c.message) + '**' + (body(c.message) ? '\n' + body(c.message) : '')).join('\n\n');
  const fields = [{
    name: 'Files',
    value: files.length + ' changed: ' + added.length + ' added, ' + modified.length + ' modified, ' + removed.length + ' removed',
    inline: false,
  }];
  if (partsText) fields.push({ name: 'Parts of RLX', value: cut(partsText, 1000), inline: false });
  return {
    username: 'RLX',
    embeds: [{
      title: cut(one ? title(commits[0].message) : commits.length + ' commits on main', 250),
      url: one ? commits[0].url : event.compare,
      description: cut(description, 3900),
      color: 15105570,
      fields,
      footer: { text: ((event.repository && event.repository.full_name) || 'rlx') + ' · main' },
      timestamp: event.head_commit && event.head_commit.timestamp,
    }],
  };
}

async function main() {
  const payload = build();
  if (!payload) { console.log('No commit in this push: nothing posted.'); return; }
  const url = process.env.DISCORD_WEBHOOK;
  if (!url) { console.log(JSON.stringify(payload, null, 2)); console.log('The secret DISCORD_WEBHOOK is not set: nothing posted.'); return; }
  const res = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(payload) });
  if (!res.ok) { console.error('Discord answered ' + res.status + ': ' + (await res.text())); process.exit(1); }
  console.log('Posted to Discord.');
}
main();
