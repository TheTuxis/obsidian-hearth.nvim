-- Mini calendar: current month, a dot on days that already have a daily
-- note, <CR> on a day opens (or creates) that day's note. Reuses
-- obsidian.nvim's own daily-note resolution instead of reimplementing it.

local M = { id = "calendar" }

local CELL_WIDTH = 4 -- e.g. "13• "

function M.title(_)
  return os.date("%B %Y")
end

function M.render(_, width)
  local ok, daily = pcall(require, "obsidian.daily")
  if not ok then
    return { lines = { "obsidian.nvim daily notes not available." }, actions = {} }
  end

  local today = os.date("*t")
  local first = os.time({ year = today.year, month = today.month, day = 1 })
  local first_t = os.date("*t", first)

  -- Monday-first weekday index (0 = Monday ... 6 = Sunday)
  local start_offset = (first_t.wday + 5) % 7
  local days_in_month = os.date("*t", os.time({ year = today.year, month = today.month + 1, day = 0 })).day

  local lines = { "Mo Tu We Th Fr Sa Su" }
  local actions = {}

  local day = 1
  while day <= days_in_month do
    local cells = {}
    local row_actions = {}
    local col_cursor = 0

    for col = 0, 6 do
      local slot_index = (#lines) -- current week row we're building (1-based after header)
      local is_blank = (slot_index == 1 and col < start_offset) or day > days_in_month
      local text
      if is_blank then
        text = "  "
      else
        local ts = os.time({ year = today.year, month = today.month, day = day })
        local ok_note, note = pcall(daily.daily, { date = ts })
        local has_note = ok_note and note and note:exists()
        local is_today = day == today.day

        text = string.format("%2d", day)
        if has_note then text = text .. "\xE2\x80\xA2" else text = text .. " " end -- •
        if is_today then text = "[" .. text:sub(1, 2) .. "]" else text = text .. " " end

        local col_start = col_cursor
        local col_end = col_cursor + CELL_WIDTH
        table.insert(row_actions, { col_start, col_end, function()
          local ok2, n = pcall(daily.daily, { date = ts })
          if not ok2 or not n then return end
          if not n:exists() then n:write() end
          n:open()
        end })

        day = day + 1
      end

      table.insert(cells, text)
      col_cursor = col_cursor + CELL_WIDTH
    end

    table.insert(lines, table.concat(cells))
    if #row_actions > 0 then
      actions[#lines] = row_actions
    end
  end

  return { lines = lines, actions = actions }
end

return M
