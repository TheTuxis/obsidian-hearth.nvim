local vault_index = require("obsidian-hearth.vault_index")
local ui = require("obsidian-hearth.ui")

local M = { id = "recent_files" }

function M.title(_)
  return "Recent files"
end

function M.render(cfg, width)
  local files = vault_index.recent_files(8)
  local lines, actions, highlights = {}, {}, {}

  if #files == 0 then
    return { lines = { "(no recent files yet)" }, actions = {}, highlights = { [1] = { { 0, -1, "HearthDim" } } } }
  end

  local devicons_enabled = cfg.appearance and cfg.appearance.devicons
  for _, entry in ipairs(files) do
    local icon, icon_hl = ui.file_icon(entry.name, devicons_enabled)
    local label = icon .. entry.name
    if #label > width then
      label = label:sub(1, math.max(1, width - 3)) .. "..."
    end
    table.insert(lines, label)
    actions[#lines] = function()
      vim.cmd("edit " .. vim.fn.fnameescape(entry.path))
    end
    if icon ~= "" and icon_hl then
      highlights[#lines] = { { 0, #icon, icon_hl } }
    end
  end

  return { lines = lines, actions = actions, highlights = highlights }
end

return M
