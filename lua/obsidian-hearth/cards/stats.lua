local vault_index = require("obsidian-hearth.vault_index")

local M = { id = "stats" }

function M.title(_)
  return "Vault stats"
end

function M.render(_, _width)
  local s = vault_index.stats()
  local rows = {
    { "Notes:       ", tostring(s.notes) },
    { "Attachments: ", tostring(s.attachments) },
    { "Folders:     ", tostring(s.folders) },
    { "Tags:        ", tostring(s.tags) },
    { "Streak:      ", string.format("%d day%s", s.streak, s.streak == 1 and "" or "s") },
  }

  local lines, highlights = {}, {}
  for _, row in ipairs(rows) do
    local label, value = row[1], row[2]
    table.insert(lines, label .. value)
    highlights[#lines] = { { #label, #label + #value, "HearthAccentStats" } }
  end

  return { lines = lines, actions = {}, highlights = highlights }
end

return M
