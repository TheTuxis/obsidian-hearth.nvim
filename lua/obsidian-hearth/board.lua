-- The dashboard buffer/window: renders the card grid — each card as a
-- bordered, accent-colored box with an icon+title header — into a scratch
-- buffer that replaces the current window's buffer (like alpha.nvim). Maps
-- cursor position back to per-card click targets and keeps itself live via a
-- periodic refresh timer plus vault-change autocmds.

local ui = require("obsidian-hearth.ui")

local M = {}

local ROW_GUTTER = "  "
local NS = vim.api.nvim_create_namespace("obsidian-hearth")

local _bufnr = nil
local _cfg = nil
local _timer = nil

local _line_actions = {}    -- [abs_line] = { {col_from, col_to, fn}, ... }  (byte columns)
local _pending_highlights = {} -- list of { line, col_from, col_to, hl_group } (byte columns; col_to=-1 = eol)
local _line_owner = {}      -- [abs_line] = card_id
local _card_order = {}      -- card ids in reading order
local _card_first_line = {} -- [card_id] = abs_line

local function pad(s, width)
  local w = vim.fn.strdisplaywidth(s)
  if w >= width then return s end
  return s .. string.rep(" ", width - w)
end

local function win_width()
  local winid = _bufnr and vim.fn.bufwinid(_bufnr) or -1
  if winid ~= -1 then
    return vim.api.nvim_win_get_width(winid)
  end
  return vim.o.columns
end

local function add_action(abs_line, col_from, col_to, fn)
  _line_actions[abs_line] = _line_actions[abs_line] or {}
  table.insert(_line_actions[abs_line], { col_from, col_to, fn })
end

local function add_highlight(abs_line, col_from, col_to, hl_group)
  table.insert(_pending_highlights, { line = abs_line, col_from = col_from, col_to = col_to, hl_group = hl_group })
end

--- Build one card's bordered box as an array of raw line strings, plus
--- per-content-line actions/highlights already shifted to be relative to the
--- start of the box's own line (byte offsets).
local function build_card_box(cfg, id, width, max_content_lines)
  local box = ui.BOX[cfg.appearance.rounded and "rounded" or "square"]
  local content_width = math.max(4, width - 4)

  local cards = require("obsidian-hearth.cards")
  local card = cards.get(id)

  local body_lines, actions, highlights = {}, {}, {}
  if not card then
    body_lines = { "(unknown card: " .. id .. ")" }
  else
    local ok, result = pcall(card.render, cfg, content_width)
    if ok and type(result) == "table" then
      body_lines = result.lines or {}
      actions = result.actions or {}
      highlights = result.highlights or {}
    else
      body_lines = { "Error rendering card: " .. tostring(result) }
    end
  end

  local icon = (cfg.appearance.icons and ui.icon(id) .. " ") or ""
  local title_ok, title = pcall(card.title, cfg)
  if not card or not title_ok or not title then title = id end
  local label = " " .. icon .. title .. " "

  local remaining = math.max(0, width - 2 - vim.fn.strdisplaywidth(label))
  local header = box.tl .. label .. string.rep(box.h, remaining) .. box.tr
  local footer = box.bl .. string.rep(box.h, math.max(0, width - 2)) .. box.br

  max_content_lines = max_content_lines or #body_lines
  local prefix = box.v .. " "
  local prefix_bytes = #prefix

  local lines = { header }
  local rel_actions = {}   -- [output_line_index] = ranges (bytes, relative to this card's own line)
  local rel_highlights = {}

  for li = 1, max_content_lines do
    local text = body_lines[li] or ""
    local row = prefix .. pad(text, content_width) .. " " .. box.v
    table.insert(lines, row)

    local out_idx = li + 1 -- +1 for the header row above

    local act = actions[li]
    if act then
      local ranges = type(act) == "function" and { { 0, #text, act } } or act
      local shifted = {}
      for _, r in ipairs(ranges) do
        table.insert(shifted, { prefix_bytes + r[1], prefix_bytes + r[2], r[3] })
      end
      rel_actions[out_idx] = shifted
    end

    local hl = highlights[li]
    if hl then
      local shifted = {}
      for _, r in ipairs(hl) do
        local col_to = r[2] == -1 and -1 or (prefix_bytes + r[2])
        table.insert(shifted, { prefix_bytes + r[1], col_to, r[3] })
      end
      rel_highlights[out_idx] = shifted
    end
  end

  table.insert(lines, footer)

  -- Whole-line accent tint on the header and footer borders.
  local accent = ui.accent(id)
  rel_highlights[1] = { { 0, -1, accent } }
  rel_highlights[#lines] = { { 0, -1, accent } }

  return {
    id = id,
    width = width,
    lines = lines,
    actions = rel_actions,
    highlights = rel_highlights,
  }
end

local function build_banner(cfg, width)
  if not cfg.appearance.show_banner then return {} end

  local title = cfg.appearance.title or vim.fn.fnamemodify(cfg.vault_path, ":t")
  local logo = cfg.appearance.logo or ""
  local text = vim.trim(logo .. "  " .. title)
  local pad_left = math.max(0, math.floor((width - vim.fn.strdisplaywidth(text)) / 2))

  return { string.rep(" ", pad_left) .. text, "" }
end

function M.render()
  if not _bufnr or not vim.api.nvim_buf_is_valid(_bufnr) then return end

  local cfg = _cfg
  local layout = require("obsidian-hearth.layout").get()
  local gutter_bytes = #ROW_GUTTER
  local total_width = win_width()

  local out_lines = {}
  _line_actions = {}
  _pending_highlights = {}
  _line_owner = {}
  _card_order = {}
  _card_first_line = {}

  for _, banner_line in ipairs(build_banner(cfg, total_width)) do
    table.insert(out_lines, banner_line)
  end

  for _, row in ipairs(layout) do
    local row_cols_total = 0
    for _, c in ipairs(row) do row_cols_total = row_cols_total + c.cols end

    local gutters_total = gutter_bytes * math.max(0, #row - 1)
    local avail = math.max(1, total_width - gutters_total)

    -- First pass: render each card's body to know the row's max content height.
    local prelim = {}
    local max_content_lines = 0
    for _, c in ipairs(row) do
      local w = math.max(12, math.floor(avail * (c.cols / row_cols_total)))
      local box = build_card_box(cfg, c.id, w, nil)
      table.insert(prelim, { id = c.id, width = w })
      max_content_lines = math.max(max_content_lines, #box.lines - 2)
    end

    -- Second pass: rebuild with a shared content height so boxes in the row align.
    local card_renders = {}
    for _, p in ipairs(prelim) do
      table.insert(card_renders, build_card_box(cfg, p.id, p.width, max_content_lines))
    end

    for _, cr in ipairs(card_renders) do
      table.insert(_card_order, cr.id)
      _card_first_line[cr.id] = #out_lines + 1
    end

    local box_height = max_content_lines + 2
    for li = 1, box_height do
      local segments = {}
      local col_cursor = 0
      local col_starts = {}
      for _, cr in ipairs(card_renders) do
        col_starts[cr.id] = col_cursor
        local text = cr.lines[li] or ""
        table.insert(segments, text)
        col_cursor = col_cursor + #text + gutter_bytes
      end
      table.insert(out_lines, table.concat(segments, ROW_GUTTER))

      local abs_line = #out_lines
      for _, cr in ipairs(card_renders) do
        _line_owner[abs_line] = _line_owner[abs_line] or cr.id
        local base = col_starts[cr.id]

        local act = cr.actions[li]
        if act then
          for _, r in ipairs(act) do
            add_action(abs_line, base + r[1], base + r[2], r[3])
          end
        end

        local hl = cr.highlights[li]
        if hl then
          for _, r in ipairs(hl) do
            local col_to = r[2] == -1 and -1 or (base + r[2])
            add_highlight(abs_line, base + r[1], col_to, r[3])
          end
        end
      end
    end

    table.insert(out_lines, "")
  end

  vim.bo[_bufnr].modifiable = true
  vim.api.nvim_buf_set_lines(_bufnr, 0, -1, false, out_lines)
  vim.bo[_bufnr].modifiable = false

  vim.api.nvim_buf_clear_namespace(_bufnr, NS, 0, -1)
  for _, h in ipairs(_pending_highlights) do
    local line_text = out_lines[h.line] or ""
    local col_to = h.col_to == -1 and #line_text or h.col_to
    if col_to > h.col_from then
      pcall(vim.api.nvim_buf_set_extmark, _bufnr, NS, h.line - 1, h.col_from, {
        end_col = col_to,
        hl_group = h.hl_group,
      })
    end
  end
end

function M.refresh()
  M.render()
end

local function activate_at_cursor()
  if not _bufnr then return end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local line_nr, byte_col = cursor[1], cursor[2]

  local ranges = _line_actions[line_nr]
  if not ranges then return end

  for _, range in ipairs(ranges) do
    if byte_col >= range[1] and byte_col < range[2] then
      range[3]()
      return
    end
  end
end

local function jump_card(direction)
  local cursor = vim.api.nvim_win_get_cursor(0)
  local line_nr = cursor[1]

  local target = nil
  if direction == "next" then
    for _, id in ipairs(_card_order) do
      local fl = _card_first_line[id]
      if fl > line_nr and (not target or fl < target) then target = fl end
    end
    if not target and #_card_order > 0 then
      target = _card_first_line[_card_order[1]]
    end
  else
    for _, id in ipairs(_card_order) do
      local fl = _card_first_line[id]
      if fl < line_nr and (not target or fl > target) then target = fl end
    end
    if not target and #_card_order > 0 then
      target = _card_first_line[_card_order[#_card_order]]
    end
  end

  if target then
    vim.api.nvim_win_set_cursor(0, { target, 0 })
  end
end

local function move_card_under_cursor(direction)
  local cursor = vim.api.nvim_win_get_cursor(0)
  local id = _line_owner[cursor[1]]
  if not id then return end
  require("obsidian-hearth.layout").move(id, direction)
  M.refresh()
end

function M.card_under_cursor()
  local cursor = vim.api.nvim_win_get_cursor(0)
  return _line_owner[cursor[1]]
end

local function setup_keymaps(cfg)
  local km = cfg.board_keymaps or {}

  local function map(lhs, fn)
    if lhs and lhs ~= "" then
      vim.keymap.set("n", lhs, fn, { buffer = _bufnr, silent = true, nowait = true })
    end
  end

  map(km.activate, activate_at_cursor)
  map(km.next_card, function() jump_card("next") end)
  map(km.prev_card, function() jump_card("prev") end)
  map(km.move_left, function() move_card_under_cursor("left") end)
  map(km.move_right, function() move_card_under_cursor("right") end)
  map(km.move_up, function() move_card_under_cursor("up") end)
  map(km.move_down, function() move_card_under_cursor("down") end)
end

local function stop_timer()
  if _timer then
    _timer:stop()
    _timer:close()
    _timer = nil
  end
end

local function start_timer()
  stop_timer()
  _timer = vim.uv.new_timer()
  _timer:start(30000, 30000, vim.schedule_wrap(function()
    if _bufnr and vim.api.nvim_buf_is_valid(_bufnr) and vim.api.nvim_get_current_buf() == _bufnr then
      pcall(M.render)
    end
  end))
end

function M.is_open()
  return _bufnr ~= nil and vim.api.nvim_buf_is_valid(_bufnr)
end

local function setup_window_cosmetics()
  vim.wo.wrap = false
  vim.wo.cursorline = true
  vim.wo.number = false
  vim.wo.relativenumber = false
  vim.wo.signcolumn = "no"
  vim.wo.foldenable = false
  vim.wo.spell = false
  vim.wo.list = false
  vim.wo.colorcolumn = ""
end

function M.open(cfg)
  _cfg = cfg
  ui.setup_highlights()

  if not _bufnr or not vim.api.nvim_buf_is_valid(_bufnr) then
    _bufnr = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_name(_bufnr, "Hearth")
    vim.bo[_bufnr].buftype = "nofile"
    vim.bo[_bufnr].bufhidden = "hide"
    vim.bo[_bufnr].swapfile = false
    vim.bo[_bufnr].filetype = "hearth"

    setup_keymaps(cfg)

    vim.api.nvim_create_autocmd("BufWipeout", {
      buffer = _bufnr,
      callback = function()
        stop_timer()
        _bufnr = nil
      end,
    })

    start_timer()
  end

  vim.api.nvim_set_current_buf(_bufnr)
  setup_window_cosmetics()

  M.render()
end

return M
