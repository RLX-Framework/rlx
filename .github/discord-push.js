// Builds the Discord message of a push (used by .github/workflows/discord.yml):
// one short line per commit. Posts it when DISCORD_WEBHOOK is set, prints it otherwise.
//   node .github/discord-push.js <event.json>
'use strict';
const fs = require('fs');

const MAX_LINES = 15;
const MAX_TITLE = 72;

const event = JSON.parse(fs.readFileSync(process.argv[2] || process.env.GITHUB_EVENT_PATH, 'utf8'));
const commits = event.commits || [];

const cut = (s, n) => (s.length > n ? s.slice(0, n - 3).trimEnd() + '...' : s);
// Names like rlx_* stay as they are written.
const plain = (s) => s.replace(/[\\*_~`|[\]<>]/g, '\\$&');

function line(c) {
  const author = (c.author && c.author.name) || 'RLX';
  return '[`' + c.id.slice(0, 7) + '`](' + c.url + ') ' + plain(cut(c.message.split('\n')[0], MAX_TITLE)) + ' - ' + plain(author);
}

function build() {
  if (commits.length === 0) return null;
  const repo = (event.repository && event.repository.name) || 'rlx';
  const branch = String(event.ref || 'refs/heads/main').replace('refs/heads/', '');
  const one = commits.length === 1;
  const lines = commits.slice(0, MAX_LINES).map(line);
  if (commits.length > MAX_LINES) lines.push('and ' + (commits.length - MAX_LINES) + ' more');
  const sender = event.sender || {};
  return {
    username: 'RLX',
    embeds: [{
      author: { name: sender.login || 'RLX', url: sender.html_url, icon_url: sender.avatar_url },
      title: '[' + repo + ':' + branch + '] ' + commits.length + ' new commit' + (one ? '' : 's'),
      url: one ? commits[0].url : event.compare,
      description: lines.join('\n'),
      color: 0x3b6fe8,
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
