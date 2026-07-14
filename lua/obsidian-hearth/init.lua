local config_mod = require("obsidian-hearth.config")
local vault_index = require("obsidian-hearth.vault_index")
local layout = require("obsidian-hearth.layout")
local commands = require("obsidian-hearth.commands")
local autocmds = require("obsidian-hearth.autocmds")

local M = {}

local _setup_done = false
local _cfg = nil

function M.setup(opts)
  if _setup_done then return end
  _setup_done = true

  local cfg = config_mod.resolve(opts)
  _cfg = cfg

  vault_index.init(cfg.vault_path)
  layout.init(cfg.vault_path, cfg.layout)
  commands.register(cfg)
  autocmds.register(cfg)
end

--- @return table config the resolved config (available after setup())
function M.config()
  return _cfg
end

M.vault_index = vault_index
M.layout = layout

return M
