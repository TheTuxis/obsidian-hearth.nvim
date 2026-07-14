local M = {}

-- Default dashboard grid: rows of cards, each with a 12-column span (Bootstrap-style).
M.default_layout = {
  { { id = "search", cols = 12 } },
  { { id = "recent_files", cols = 6 }, { id = "tasks", cols = 6 } },
  { { id = "calendar", cols = 4 }, { id = "stats", cols = 4 }, { id = "bookmarks", cols = 4 } },
  { { id = "launchpad", cols = 8 }, { id = "clock", cols = 4 } },
  { { id = "dataview", cols = 12 } },
  { { id = "textbox", cols = 12 } },
}

M.defaults = {
  -- Path to the Obsidian vault. Defaults to obsidian.nvim's active workspace root, else cwd.
  vault_path = nil,

  layout = M.default_layout,

  appearance = {
    show_banner = true,
    title = nil, -- defaults to the vault directory's basename
    logo = "🔥",
    icons = true,      -- card header icons
    devicons = true,   -- file-type icons in recent files / bookmarks / search (needs nvim-web-devicons)
    rounded = true,    -- rounded vs square card corners
  },

  behaviour = {
    open_on_startup = true, -- only when nvim was launched with no file args
    replace_empty_buffer = true,
  },

  search = {
    full_text = true,
    file_type_filters = true,
  },

  launchpad = {
    tiles = {}, -- { { label, target = {note=...}|{url=...}|{command=...}, cols, rows }, ... }
  },

  tasks = {
    -- What <CR> does on a task in the Tasks card: "open" jumps to the task's
    -- line in its source file; "toggle" flips its status in place.
    activate = "open", -- "open" | "toggle"
  },

  textbox = {
    default = "",
  },

  clock = {
    format = "%H:%M",
    greeting = true,
    playful = false,
  },

  keymaps = {
    open = "<leader>hh",
    search = "<leader>hs",
    new_note = "<leader>hn",
  },

  -- Dashboard buffer-local keymaps
  board_keymaps = {
    next_card = "<Tab>",
    prev_card = "<S-Tab>",
    activate = "<CR>",
    move_left = "<S-h>",
    move_right = "<S-l>",
    move_up = "<S-k>",
    move_down = "<S-j>",
  },
}

--- Resolve the vault path: explicit opt > obsidian.nvim active workspace > cwd.
---@param vault_path string|?
---@return string
local function resolve_vault_path(vault_path)
  if vault_path then
    return vim.fn.expand(vault_path):gsub("[/\\]$", "")
  end

  local ok, dir = pcall(function()
    return tostring(Obsidian.dir)
  end)
  if ok and dir and dir ~= "" then
    return dir:gsub("[/\\]$", "")
  end

  return vim.fn.getcwd():gsub("[/\\]$", "")
end

function M.resolve(opts)
  local cfg = vim.tbl_deep_extend("force", {}, M.defaults, opts or {})
  cfg.vault_path = resolve_vault_path(cfg.vault_path)
  return cfg
end

return M
