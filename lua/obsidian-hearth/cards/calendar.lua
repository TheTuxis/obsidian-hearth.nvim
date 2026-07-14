-- Mini calendar: current month, "today" tinted via a highlight (not an ASCII
-- bracket hack), a dot on days that already have a daily note, <CR> on a day
-- opens (or creates) that day's note. Reuses obsidian.nvim's own daily-note
-- resolution instead of reimplementing it.

local M = { id = "calendar" }

function M.title(_)
  return os.date("%B %Y")
end

function M.render(_, width)
  local ok, daily = pcall(require, "obsidian.daily")
  if not ok then
    return { lines = { "obsidian.nvim daily notes not available." }, actions = {} }
  end

  -- Adapt to whatever width the card was actually given, so the 7-day grid
  -- never overflows the card's border (a fixed cell width would either waste
  -- space on wide cards or overflow on narrow ones).
  local cell_width = math.max(3, math.floor(width / 7))

  local function pad_cell(s)
    local w = vim.fn.strdisplaywidth(s)
    if w >= cell_width then return s end
    return s .. string.rep(" ", cell_width - w)
  end

  local today = os.date("*t")
  local first_t = os.date("*t", os.time({ year = today.year, month = today.month, day = 1 }))
  local start_offset = (first_t.wday + 5) % 7 -- Monday-first
  local days_in_month = os.date("*t", os.time({ year = today.year, month = today.month + 1, day = 0 })).day

  local header_cells = {}
  for _, d in ipairs({ "Mo", "Tu", "We", "Th", "Fr", "Sa", "Su" }) do
    table.insert(header_cells, pad_cell(d))
  end

  local lines = { table.concat(header_cells) }
  local actions, highlights = {}, {}

  local day = 1
  while day <= days_in_month do
    local is_first_row = (#lines == 1)
    local row_cells, row_actions, row_highlights = {}, {}, {}
    local col_cursor = 0

    for col = 0, 6 do
      local is_blank = (is_first_row and col < start_offset) or day > days_in_month
      local cell_text

      if is_blank then
        cell_text = pad_cell("")
      else
        local ts = os.time({ year = today.year, month = today.month, day = day })
        local ok_note, note = pcall(daily.daily, { date = ts })
        local has_note = ok_note and note and note:exists()
        local is_today = day == today.day

        local num = string.format("%2d", day)
        local marker = has_note and "\xE2\x80\xA2" or " " -- •
        cell_text = pad_cell(num .. marker)

        local col_start = col_cursor
        table.insert(row_actions, { col_start, col_start + #cell_text, function()
          local ok2, n = pcall(daily.daily, { date = ts })
          if not ok2 or not n then return end
          if not n:exists() then n:write() end
          n:open()
        end })

        if is_today then
          table.insert(row_highlights, { col_start, col_start + #num, "HearthToday" })
        end

        day = day + 1
      end

      table.insert(row_cells, cell_text)
      col_cursor = col_cursor + #cell_text
    end

    table.insert(lines, table.concat(row_cells))
    if #row_actions > 0 then actions[#lines] = row_actions end
    if #row_highlights > 0 then highlights[#lines] = row_highlights end
  end

  return { lines = lines, actions = actions, highlights = highlights }
end

return M
