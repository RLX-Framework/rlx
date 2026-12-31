-- This resource changes nothing in the game through RLX (rlx rights in the console).
RLX.DeclareRights({})
local SkinT = RLX.Translator(Locales)

-- RLX Skin (server): /skin [player] opens the appearance editor.
-- Other resources: RLX.OpenSkinMenu(source, { categories = { "clothes", "props" } })
-- (clothing store, cosmetic surgeon...) returns the saved appearance.

RLX.RegisterCommand("skin", {
  help = SkinT("cmd_help"),
  permission = "rlx.command.skin",
  params = { { name = "player", type = "player", optional = true } },
}, function(ctx, args)
  local target = args.player or ctx.source
  if not target then return ctx.reply(SkinT("cmd_need_player"), "error") end
  ctx.reply(SkinT("cmd_opened"), "info")
  local skin = RLX.OpenSkinMenu(target)
  if skin then ctx.reply(SkinT("cmd_saved"), "success") end
end)
