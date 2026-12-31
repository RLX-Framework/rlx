# Contributing to RLX

Thank you for helping. RLX is used by servers that update it in place, so every change must keep their resources working.

## Before you start

- **Talk first.** For anything bigger than a small fix, say what you plan on [Discord](https://discord.gg/MCSKwGTtVE) in `#dev-chat`. Someone may already be on it, or know a simpler way.
- **One topic per pull request**, with a short description of what changes for players, server owners or developers.

## The rules

- **Never break the API.** Functions, hooks, events and xPlayer methods are only added, never renamed or removed. A changed behaviour must keep the old calls working.
- **English** for code, comments and documentation. Texts players see go in the `locales/` folder of the resource, in English and French.
- **Document what you add.** A new function gets a one-line description comment above it and a row in `resources/rlx/README.md`.
- **Keep facade resources honest.** The `rlx_*` resources use only the public API, exactly like any other resource.

## Checks

The editor types are generated from the code: never edit `resources/rlx/types/` by hand.

```
node tools/rlx_types.js resources            # rebuild the types after a change
node tools/rlx_types.js resources --check    # fails if they are out of date
node tools/rlx_js_test.js resources/rlx/lib/rlx.js
node tools/rlx_rights.mjs resources --check   # each RLX.DeclareRights matches the code
```

Test your change in game on a real LS:MP server, with `rlx doctor` in the server console.

## License

By contributing, you agree that your work is shared under the [GNU General Public License v3.0](LICENSE), like the rest of RLX.
