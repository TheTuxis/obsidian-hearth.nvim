-- Links / launchpad: config-defined tiles opening a note, a URL, or running a
-- command. Packed into a simple flow grid (as many tiles per line as fit),
-- with per-tile column ranges as click targets — a flat, terminal-appropriate
-- stand-in for Hearth's free-form 2D tile grid.

local M = { id = "launchpad" }

local TILE_WIDTH = 18

function M.title(_)
  return "Launchpad"
end

local function activate_tile(tile)
  local target = tile.target or {}
  if target.note then
    local ok, api = pcall(require, "obsidian.api")
    if ok then
      api.open_note({ filename = vim.fn.expand(target.note) })
    else
      vim.cmd("edit " .. vim.fn.fnameescape(vim.fn.expand(target.note)))
    end
  elseif target.url then
    vim.ui.open(target.url)
  elseif target.command then
    vim.cmd(target.command)
  end
end

function M.render(cfg, width)
  local tiles = (cfg.launchpad and cfg.launchpad.tiles) or {}
  if #tiles == 0 then
    return {
      lines = { "(no launchpad tiles configured)" },
      actions = {},
      highlights = { [1] = { { 0, -1, "HearthDim" } } },
    }
  end

  local per_row = math.max(1, math.floor(width / TILE_WIDTH))
  local lines, actions, highlights = {}, {}, {}

  local i = 1
  while i <= #tiles do
    local cells = {}
    local row_actions = {}
    local row_highlights = {}
    local col_cursor = 0

    for _ = 1, per_row do
      if i > #tiles then break end
      local tile = tiles[i]
      local label = tile.label or "?"
      if #label > TILE_WIDTH - 2 then
        label = label:sub(1, TILE_WIDTH - 5) .. "..."
      end
      local cell = "[" .. label .. "]"
      cell = cell .. string.rep(" ", math.max(0, TILE_WIDTH - #cell))

      local col_start = col_cursor
      local col_end = col_cursor + TILE_WIDTH
      table.insert(row_actions, { col_start, col_end, function()
        activate_tile(tile)
      end })
      table.insert(row_highlights, { col_start, col_start + #cell, "HearthAccentLaunchpad" })

      table.insert(cells, cell)
      col_cursor = col_cursor + TILE_WIDTH
      i = i + 1
    end

    table.insert(lines, table.concat(cells))
    actions[#lines] = row_actions
    highlights[#lines] = row_highlights
  end

  return { lines = lines, actions = actions, highlights = highlights }
end

return M
