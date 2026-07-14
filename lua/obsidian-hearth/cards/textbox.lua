-- Quick scratch jot-down card. Content is persisted per-vault; <CR> opens a
-- small floating editor (same border/style convention as the sibling
-- obsidian-tasks.nvim floating windows), saving back on close.

local M = { id = "textbox" }

local _vault_path = nil
local _content = nil

local function state_dir()
  return vim.fn.stdpath("data") .. "/obsidian-hearth"
end

local function state_file()
  local safe = (_vault_path or ""):gsub("[^%w]", "_")
  return state_dir() .. "/" .. safe .. "_textbox.json"
end

local function load(default)
  local path = state_file()
  if vim.fn.filereadable(path) ~= 1 then return default end
  local f = io.open(path, "r")
  if not f then return default end
  local raw = f:read("*a")
  f:close()
  local ok, decoded = pcall(vim.json.decode, raw)
  if ok and type(decoded) == "table" and decoded.lines then
    return decoded.lines
  end
  return default
end

local function save(lines)
  vim.fn.mkdir(state_dir(), "p")
  local ok, encoded = pcall(vim.json.encode, { lines = lines })
  if not ok then return end
  local f = io.open(state_file(), "w")
  if not f then return end
  f:write(encoded)
  f:close()
end

local function ensure_loaded(cfg)
  if _content == nil or _vault_path ~= cfg.vault_path then
    _vault_path = cfg.vault_path
    local default = cfg.textbox and cfg.textbox.default or ""
    _content = load(vim.split(default, "\n", { plain = true }))
  end
end

local function open_editor(cfg, on_close)
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, _content)
  vim.bo[bufnr].buftype = "nofile"
  vim.bo[bufnr].filetype = "markdown"

  local width = 60
  local height = 12
  local ui = vim.api.nvim_list_uis()[1]
  local col = math.floor((ui.width - width) / 2)
  local row = math.floor((ui.height - height) / 2)

  local winnr = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    border = "rounded",
    title = " Jot down ",
    title_pos = "center",
    style = "minimal",
  })

  local function close_and_save()
    if vim.api.nvim_win_is_valid(winnr) then
      _content = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      save(_content)
      vim.api.nvim_win_close(winnr, true)
      if on_close then on_close() end
    end
  end

  vim.keymap.set("n", "q", close_and_save, { buffer = bufnr, nowait = true, silent = true })
  vim.keymap.set("n", "<Esc>", close_and_save, { buffer = bufnr, nowait = true, silent = true })
  vim.api.nvim_create_autocmd("BufLeave", {
    buffer = bufnr,
    once = true,
    callback = close_and_save,
  })
end

function M.title(_)
  return "Jot down"
end

function M.render(cfg, width)
  ensure_loaded(cfg)

  local lines = {}
  for _, l in ipairs(_content) do
    if l ~= "" then table.insert(lines, l) end
  end

  local is_empty = #lines == 0
  local highlights = {}
  if is_empty then
    lines = { "(empty — press <CR> to write something)" }
    highlights[1] = { { 0, -1, "HearthDim" } }
  end

  for i, l in ipairs(lines) do
    if #l > width then
      lines[i] = l:sub(1, math.max(1, width - 3)) .. "..."
    end
  end

  local actions = {
    [1] = function()
      open_editor(cfg, function()
        local ok, board = pcall(require, "obsidian-hearth.board")
        if ok then board.refresh() end
      end)
    end,
  }

  return { lines = lines, actions = actions, highlights = highlights }
end

return M
