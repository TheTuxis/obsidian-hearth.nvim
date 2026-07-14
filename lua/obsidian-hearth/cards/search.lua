-- Slim entry point for the search & filters feature. Hearth's own search box
-- lives inline in the dashboard and updates live as you type; reimplementing
-- that inside a plain Neovim buffer is fragile, so this card is a hint that
-- launches obsidian-hearth.search's prefix-aware Telescope picker instead.

local M = { id = "search" }

function M.title(_)
  return "Search"
end

function M.render(cfg, width)
  local hint = "Press <CR> to search   (# tag · key: frontmatter · > command)"
  if #hint > width then
    hint = "Press <CR> to search"
  end

  local lines = { hint }
  local actions = {}
  local highlights = { [1] = { { 0, -1, "HearthSubtle" } } }

  actions[1] = function()
    require("obsidian-hearth.search").open(cfg)
  end

  if cfg.search.file_type_filters then
    local vault_index = require("obsidian-hearth.vault_index")
    local counts = {}
    local order = {}
    for _, entry in ipairs(vault_index.all_files()) do
      if not entry.is_dir then
        if not counts[entry.type] then
          counts[entry.type] = 0
          table.insert(order, entry.type)
        end
        counts[entry.type] = counts[entry.type] + 1
      end
    end
    table.sort(order)

    if #order > 0 then
      table.insert(lines, "")
      for _, t in ipairs(order) do
        local label = string.format("  %s (%d)", t, counts[t])
        table.insert(lines, label)
        actions[#lines] = function()
          require("obsidian-hearth.search").open(cfg, { file_type = t })
        end
        highlights[#lines] = { { 0, #label, "HearthTag" } }
      end
    end
  end

  return { lines = lines, actions = actions, highlights = highlights }
end

return M
