<p align="center">
  <img src=".github/banner.jpg" alt="RLX, free RP framework for LS:MP" width="100%">
</p>

<p align="center">
  <a href="https://rlx-framework.pages.dev/download"><b>Download</b></a> ·
  <a href="https://rlx-framework.pages.dev/docs"><b>Documentation</b></a> ·
  <a href="https://lsmp.gg/mods/rlx-framework"><b>LS:MP page</b></a> ·
  <a href="https://discord.gg/MCSKwGTtVE"><b>Discord</b></a>
</p>

<p align="center">
  <a href="https://github.com/rlx-framework/rlx/releases/latest"><img src="https://img.shields.io/github/v/release/rlx-framework/rlx?label=release&color=2f7dff" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-2f7dff" alt="License: GPL-3.0"></a>
  <a href="https://lsmp.gg"><img src="https://img.shields.io/badge/made%20for-LS%3AMP-2f7dff" alt="Made for LS:MP"></a>
</p>

**RLX** is a free and open source roleplay framework for [LS:MP](https://lsmp.gg). It gives a server everything it needs to start: characters, money and banking, jobs and gangs, items and weapons, vehicles and their keys, homes, companies, shops, police and EMS, a staff panel, and the interface around them.

Everything is modular. Each part turns off with one line and can be replaced by your own resource, and every important action can be watched, changed or blocked by your scripts.

## Highlights

- **A complete server out of the box**: 30 resources, from the character screen to the police job, ready to play.
- **Modular**: every resource except the core can be turned off or replaced, and the core copes when one is missing.
- **Built for developers**: one public API in Lua or JavaScript, 73 hooks, stable error codes, and editor types for autocomplete.
- **Real-life objects**: cash, keys, bank cards, ID cards and licenses are items you carry, give and lose.
- **Console tools**: `rlx doctor` checks your whole setup, `rlx trace` shows what a resource asks RLX, live.
- **English, French, Spanish, Portuguese and German** built in, and every text can be changed.

## Getting started

1. **Download** the latest version from the [releases](https://github.com/rlx-framework/rlx/releases/latest) or the [website](https://rlx-framework.pages.dev/download).
2. **Database**: put your own password in `install.sql` instead of `CHANGE_ME`, then run it on MySQL or MariaDB.
3. **Resources**: copy every folder of `resources/` into the `resources/` folder of your LS:MP server.
4. **Settings**: the same password in `resources/rlx/server/config.lua`, and merge `resources.json.example` into your server's `resources.json`.
5. **Start** the server. The console says `[RLX] database ready`.

The full guide is in the [documentation](https://rlx-framework.pages.dev/docs).

## Your first resource

```lua
-- server/main.lua of your resource, with "@rlx/lib/rlx.lua" in its manifest
RLX.RegisterCommand("payday", { help = "Get your pay now" }, function(ctx)
  local xPlayer = ctx.player
  xPlayer.addAccountMoney("bank", 500, "payday")
  ctx.reply("You got $500.")
end)
```

Open this folder in Visual Studio Code with the Lua extension: every RLX function, hook and error code is suggested as you type.

## Repository

| Path | What it is |
| --- | --- |
| `resources/` | The framework: `rlx` (the core) and the `rlx_*` resources |
| `resources/rlx/README.md` | The complete documentation, also on the [website](https://rlx-framework.pages.dev/docs) |
| `resources/rlx/types/` | Editor types for Lua and TypeScript, generated from the code |
| `tools/` | The type generator and the checks run before each release |
| `install.sql` | The database and its user |
| `CHANGELOG.md` | What changed in each version |

## Support

Questions, help and bug reports happen on [Discord](https://discord.gg/MCSKwGTtVE), in `#help` and `#bug-reports`. Want to contribute? Read [CONTRIBUTING.md](CONTRIBUTING.md). Found a security issue? Read [SECURITY.md](SECURITY.md).

## License

RLX is free software under the [GNU General Public License v3.0](LICENSE): you can use it, study it, change it and share it. Any version you distribute, changed or not, must stay under the same license and come with its source.
