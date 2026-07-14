-- Minimal init for local development and testing.
-- Usage:
--   nvim -u minimal_init.lua path/to/your/vault
--
-- Adjust the paths below to match your local plugin locations.

local plugin_dir = vim.fn.expand("<sfile>:p:h")
vim.opt.rtp:prepend(plugin_dir)

-- Required: obsidian.nvim (workspace/vault, daily notes, bookmarks)
local obsidian_path = vim.fn.expand("~/.local/share/ObsidianNvim/lazy/obsidian.nvim")
if vim.fn.isdirectory(obsidian_path) == 1 then
  vim.opt.rtp:prepend(obsidian_path)
end

-- Required: plenary.nvim
local plenary_path = vim.fn.expand("~/.local/share/ObsidianNvim/lazy/plenary.nvim")
if vim.fn.isdirectory(plenary_path) == 1 then
  vim.opt.rtp:prepend(plenary_path)
end

-- Optional: telescope.nvim (search picker)
local telescope_path = vim.fn.expand("~/.local/share/ObsidianNvim/lazy/telescope.nvim")
if vim.fn.isdirectory(telescope_path) == 1 then
  vim.opt.rtp:prepend(telescope_path)
end

-- Optional: obsidian-tasks.nvim (Tasks card)
local tasks_path = vim.fn.expand("~/Dev/src/github.com/TheTuxis/obsidian-tasks.nvim")
if vim.fn.isdirectory(tasks_path) == 1 then
  vim.opt.rtp:prepend(tasks_path)
end

-- Optional: obsidian-dataview.nvim (Dataview card)
local dataview_path = vim.fn.expand("~/Dev/src/github.com/TheTuxis/obsidian-dataview.nvim")
if vim.fn.isdirectory(dataview_path) == 1 then
  vim.opt.rtp:prepend(dataview_path)
end

local vault_path = vim.fn.argv(0) ~= "" and vim.fn.expand(vim.fn.argv(0)) or vim.fn.getcwd()
if vim.fn.isdirectory(vault_path) == 1 then
  vim.cmd("cd " .. vim.fn.fnameescape(vault_path))
end

require("obsidian").setup({
  legacy_commands = false,
  workspaces = {
    { name = "dev", path = vault_path },
  },
})

if vim.fn.isdirectory(tasks_path) == 1 then
  require("obsidian-tasks").setup({
    vault_path = vault_path,
  })
end

require("obsidian-hearth").setup({
  vault_path = vault_path,
})
