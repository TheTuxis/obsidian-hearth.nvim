-- Card registry: id -> module with render(cfg, width) / optional on_event(cfg, event).
--
-- Card module contract:
--   M.id                       string, matches the layout's card id
--   M.title(cfg)               -> string shown in the card header
--   M.render(cfg, width)       -> { lines: string[], actions: table<integer, fun()> }
--                                  `actions` maps a 1-based line number (within `lines`)
--                                  to a callback run when the cursor is on that line and
--                                  the user presses the board's "activate" key.

local M = {}

M.registry = {}

function M.register(card)
  M.registry[card.id] = card
end

function M.get(id)
  return M.registry[id]
end

M.register(require("obsidian-hearth.cards.search"))
M.register(require("obsidian-hearth.cards.recent_files"))
M.register(require("obsidian-hearth.cards.tasks"))
M.register(require("obsidian-hearth.cards.dataview"))
M.register(require("obsidian-hearth.cards.calendar"))
M.register(require("obsidian-hearth.cards.stats"))
M.register(require("obsidian-hearth.cards.bookmarks"))
M.register(require("obsidian-hearth.cards.launchpad"))
M.register(require("obsidian-hearth.cards.clock"))
M.register(require("obsidian-hearth.cards.textbox"))

return M
