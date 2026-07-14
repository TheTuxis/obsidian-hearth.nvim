local vault_index = require("obsidian-hearth.vault_index")

local M = { id = "recent_files" }

function M.title(_)
  return "Recent files"
end

function M.render(_, width)
  local files = vault_index.recent_files(8)
  local lines, actions = {}, {}

  if #files == 0 then
    return { lines = { "(no recent files yet)" }, actions = {} }
  end

  for _, entry in ipairs(files) do
    local label = entry.name
    if #label > width then
      label = label:sub(1, math.max(1, width - 3)) .. "..."
    end
    table.insert(lines, label)
    actions[#lines] = function()
      vim.cmd("edit " .. vim.fn.fnameescape(entry.path))
    end
  end

  return { lines = lines, actions = actions }
end

return M
