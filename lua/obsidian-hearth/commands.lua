local M = {}

local function open_dashboard(cfg)
  require("obsidian-hearth.board").open(cfg)
end

function M.register(cfg)
  vim.api.nvim_create_user_command("Hearth", function()
    open_dashboard(cfg)
  end, { desc = "Open the Hearth home dashboard" })

  vim.api.nvim_create_user_command("HearthSearch", function()
    require("obsidian-hearth.search").open(cfg)
  end, { desc = "Open Hearth's prefix-aware search picker" })

  vim.api.nvim_create_user_command("HearthNewNote", function()
    local ok = pcall(vim.cmd, "ObsidianNew")
    if not ok then
      vim.notify("Hearth: obsidian.nvim's :ObsidianNew is not available", vim.log.levels.ERROR)
    end
  end, { desc = "Create a new note (delegates to obsidian.nvim)" })

  vim.api.nvim_create_user_command("HearthRebuildIndex", function()
    require("obsidian-hearth.vault_index").rebuild()
    if require("obsidian-hearth.board").is_open() then
      require("obsidian-hearth.board").refresh()
    end
    vim.notify("Hearth: vault index rebuilt", vim.log.levels.INFO)
  end, { desc = "Rebuild the Hearth vault index" })

  vim.api.nvim_create_user_command("HearthMoveCard", function(a)
    local id, direction = a.fargs[1], a.fargs[2]
    if not id or not direction then
      vim.notify("Usage: HearthMoveCard <id> <up|down|left|right>", vim.log.levels.ERROR)
      return
    end
    if require("obsidian-hearth.layout").move(id, direction) and require("obsidian-hearth.board").is_open() then
      require("obsidian-hearth.board").refresh()
    end
  end, { nargs = "+", desc = "Move a dashboard card up/down/left/right" })

  vim.api.nvim_create_user_command("HearthResizeCard", function(a)
    local id, delta_str = a.fargs[1], a.fargs[2]
    local delta = delta_str and tonumber(delta_str)
    if not id or not delta then
      vim.notify("Usage: HearthResizeCard <id> <+n|-n>", vim.log.levels.ERROR)
      return
    end
    if require("obsidian-hearth.layout").resize(id, delta) and require("obsidian-hearth.board").is_open() then
      require("obsidian-hearth.board").refresh()
    end
  end, { nargs = "+", desc = "Resize a dashboard card's column span" })

  vim.api.nvim_create_user_command("HearthResetLayout", function()
    require("obsidian-hearth.layout").reset()
    if require("obsidian-hearth.board").is_open() then
      require("obsidian-hearth.board").refresh()
    end
    vim.notify("Hearth: layout reset to defaults", vim.log.levels.INFO)
  end, { desc = "Reset the dashboard layout to its configured default" })

  vim.api.nvim_create_user_command("HearthExportLayout", function(a)
    local path = a.args ~= "" and a.args or vim.fn.input("Export layout to: ", vim.fn.getcwd() .. "/hearth-layout.json")
    if path ~= "" then require("obsidian-hearth.layout").export(path) end
  end, { nargs = "?", complete = "file", desc = "Export the current dashboard layout as JSON" })

  vim.api.nvim_create_user_command("HearthImportLayout", function(a)
    local path = a.args ~= "" and a.args or vim.fn.input("Import layout from: ", vim.fn.getcwd() .. "/hearth-layout.json")
    if path ~= "" and require("obsidian-hearth.layout").import(path) and require("obsidian-hearth.board").is_open() then
      require("obsidian-hearth.board").refresh()
    end
  end, { nargs = "?", complete = "file", desc = "Import a dashboard layout from JSON" })

  local km = cfg.keymaps or {}
  local function map(lhs, fn, desc)
    if lhs and lhs ~= "" then
      vim.keymap.set("n", lhs, fn, { silent = true, desc = desc })
    end
  end

  map(km.open, function() open_dashboard(cfg) end, "Hearth: open dashboard")
  map(km.search, function() require("obsidian-hearth.search").open(cfg) end, "Hearth: search")
  map(km.new_note, function() vim.cmd("HearthNewNote") end, "Hearth: new note")
end

return M
