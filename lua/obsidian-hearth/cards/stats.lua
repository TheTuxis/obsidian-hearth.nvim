local vault_index = require("obsidian-hearth.vault_index")

local M = { id = "stats" }

function M.title(_)
  return "Vault stats"
end

function M.render(_, _width)
  local s = vault_index.stats()
  local lines = {
    string.format("Notes:       %d", s.notes),
    string.format("Attachments: %d", s.attachments),
    string.format("Folders:     %d", s.folders),
    string.format("Tags:        %d", s.tags),
    string.format("Streak:      %d day%s", s.streak, s.streak == 1 and "" or "s"),
  }
  return { lines = lines, actions = {} }
end

return M
