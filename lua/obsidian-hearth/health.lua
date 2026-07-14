local M = {}

local ok_fn = vim.health.ok
local warn_fn = vim.health.warn
local error_fn = vim.health.error

local function has_module(name)
  return pcall(require, name)
end

function M.check()
  vim.health.start("[obsidian-hearth] core")

  if has_module("obsidian") and _G.Obsidian and _G.Obsidian.dir then
    ok_fn("obsidian.nvim found and initialized (required)")
  elseif has_module("obsidian") then
    warn_fn("obsidian.nvim found but not set up yet — call its setup() before obsidian-hearth's")
  else
    error_fn("obsidian.nvim not found — it is required (vault workspace, daily notes, bookmarks)")
  end

  local ok, hearth = pcall(require, "obsidian-hearth")
  local cfg = ok and hearth.config()
  if cfg then
    if vim.fn.isdirectory(cfg.vault_path) == 1 then
      ok_fn("vault_path resolved: " .. cfg.vault_path)
    else
      error_fn("vault_path does not exist: " .. cfg.vault_path)
    end
  else
    warn_fn("obsidian-hearth.setup() has not run yet")
  end

  vim.health.start("[obsidian-hearth] optional integrations")

  if has_module("telescope") then
    ok_fn("telescope.nvim found — :HearthSearch enabled")
  else
    warn_fn("telescope.nvim not found — :HearthSearch and the file-type filter chips are disabled")
  end

  if has_module("obsidian-tasks") then
    ok_fn("obsidian-tasks.nvim found — Tasks card enabled")
  else
    warn_fn("obsidian-tasks.nvim not found — the Tasks card shows a placeholder")
  end

  local dv_ok, dv = pcall(require, "obsidian-dataview")
  if dv_ok and type(dv.query) == "function" and type(dv.render) == "function" then
    ok_fn("obsidian-dataview.nvim found with a query/render API — Dataview card enabled")
  elseif dv_ok then
    warn_fn("obsidian-dataview.nvim found but has no query/render API yet — Dataview card shows a placeholder")
  else
    warn_fn("obsidian-dataview.nvim not found — the Dataview card shows a placeholder")
  end
end

return M
