-- The dashboard buffer/window: renders the card grid into a scratch buffer
-- (replacing the current window's buffer, like alpha.nvim/dashboard-nvim),
-- maps cursor position back to per-card click targets, and keeps itself live
-- via a periodic refresh timer plus vault-change autocmds.

local M = {}

local GUTTER = "  │  "

local _bufnr = nil
local _cfg = nil
local _timer = nil

local _line_actions = {}   -- [abs_line] = { {col_from, col_to, fn}, ... }
local _line_owner = {}     -- [abs_line] = card_id
local _card_order = {}     -- card ids in reading order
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

local function render_card(cfg, id, width)
  local cards = require("obsidian-hearth.cards")
  local card = cards.get(id)
  if not card then
    return { "(unknown card: " .. id .. ")" }, {}
  end

  local ok, result = pcall(card.render, cfg, math.max(4, width - 2))
  local body_lines, actions
  if ok and type(result) == "table" then
    body_lines, actions = result.lines or {}, result.actions or {}
  else
    body_lines, actions = { "Error rendering card: " .. tostring(result) }, {}
  end

  local title_ok, title = pcall(card.title, cfg)
  if not title_ok or not title then title = id end

  local header = "── " .. title .. " " .. string.rep("─", math.max(0, width - vim.fn.strdisplaywidth(title) - 4))

  local lines = { header }
  for _, l in ipairs(body_lines) do table.insert(lines, l) end

  -- actions are keyed by body-relative line number; shift by 1 for the header
  local shifted_actions = {}
  for rel, act in pairs(actions) do
    shifted_actions[rel + 1] = act
  end

  return lines, shifted_actions
end

function M.render()
  if not _bufnr or not vim.api.nvim_buf_is_valid(_bufnr) then return end

  local cfg = _cfg
  local layout = require("obsidian-hearth.layout").get()
  local gutter_w = vim.fn.strdisplaywidth(GUTTER)
  local total_width = win_width()

  local out_lines = {}
  _line_actions = {}
  _line_owner = {}
  _card_order = {}
  _card_first_line = {}

  for _, row in ipairs(layout) do
    local row_cols_total = 0
    for _, c in ipairs(row) do row_cols_total = row_cols_total + c.cols end

    local gutters_total = gutter_w * math.max(0, #row - 1)
    local avail = math.max(1, total_width - gutters_total)

    local card_renders = {}
    local max_h = 0
    for _, c in ipairs(row) do
      local w = math.max(10, math.floor(avail * (c.cols / row_cols_total)))
      local lines, actions = render_card(cfg, c.id, w)
      table.insert(card_renders, { id = c.id, width = w, lines = lines, actions = actions })
      if #lines > max_h then max_h = #lines end
    end

    for _, cr in ipairs(card_renders) do
      table.insert(_card_order, cr.id)
      _card_first_line[cr.id] = #out_lines + 1
    end

    for li = 1, max_h do
      local segments = {}
      local col_cursor = 0
      for _, cr in ipairs(card_renders) do
        local text = cr.lines[li] or ""
        table.insert(segments, pad(text, cr.width))
        col_cursor = col_cursor + cr.width + gutter_w
      end
      table.insert(out_lines, table.concat(segments, GUTTER))

      local abs_line = #out_lines
      col_cursor = 0
      for _, cr in ipairs(card_renders) do
        _line_owner[abs_line] = _line_owner[abs_line] or cr.id
        local act = cr.actions[li]
        if act then
          if type(act) == "function" then
            add_action(abs_line, col_cursor, col_cursor + cr.width, act)
          else
            for _, range in ipairs(act) do
              add_action(abs_line, col_cursor + range[1], col_cursor + range[2], range[3])
            end
          end
        end
        col_cursor = col_cursor + cr.width + gutter_w
      end
    end

    table.insert(out_lines, "")
  end

  vim.bo[_bufnr].modifiable = true
  vim.api.nvim_buf_set_lines(_bufnr, 0, -1, false, out_lines)
  vim.bo[_bufnr].modifiable = false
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

  local line_text = vim.api.nvim_buf_get_lines(_bufnr, line_nr - 1, line_nr, false)[1] or ""
  local display_col = vim.fn.strdisplaywidth(line_text:sub(1, byte_col))

  for _, range in ipairs(ranges) do
    if display_col >= range[1] and display_col < range[2] then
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

function M.open(cfg)
  _cfg = cfg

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
  vim.wo.wrap = false
  vim.wo.cursorline = true

  M.render()
end

return M
