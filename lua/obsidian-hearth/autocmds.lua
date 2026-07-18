local M = {}

local function is_empty_buffer(bufnr)
  local ok, api = pcall(require, "obsidian.api")
  if ok then
    local is_empty_ok, result = pcall(api.buffer_is_empty, bufnr)
    if is_empty_ok then return result end
  end

  if vim.bo[bufnr].buftype ~= "" then return false end
  if vim.api.nvim_buf_get_name(bufnr) ~= "" then return false end
  if vim.bo[bufnr].modified then return false end
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  return #lines == 0 or (#lines == 1 and lines[1] == "")
end

local function under_vault(path, vault_path)
  return path ~= "" and vim.startswith(vim.fn.fnamemodify(path, ":p"), vim.fn.fnamemodify(vault_path, ":p"))
end

-- Plugin UI filetypes that briefly own an "empty" buffer while their window
-- is being set up; replace_empty_buffer must never hijack these.
local IGNORED_FILETYPES = {
  hearth = true,
  lazy = true,
  mason = true,
  ["mason-lock"] = true,
  lspinfo = true,
  checkhealth = true,
  help = true,
  qf = true,
  TelescopePrompt = true,
}

function M.register(cfg)
  local group = vim.api.nvim_create_augroup("ObsidianHearth", { clear = true })

  if cfg.behaviour.open_on_startup then
    vim.api.nvim_create_autocmd("VimEnter", {
      group = group,
      callback = function()
        if vim.fn.argc() == 0 and is_empty_buffer(vim.api.nvim_get_current_buf()) then
          require("obsidian-hearth.board").open(cfg)
        end
      end,
    })
  end

  if cfg.behaviour.replace_empty_buffer then
    vim.api.nvim_create_autocmd("BufWinEnter", {
      group = group,
      callback = function(ev)
        if vim.bo[ev.buf].buftype ~= "" then return end
        if IGNORED_FILETYPES[vim.bo[ev.buf].filetype] then return end
        if vim.fn.argc() == 0 and is_empty_buffer(ev.buf) and vim.v.vim_did_enter == 1 then
          require("obsidian-hearth.board").open(cfg)
        end
      end,
    })
  end

  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    pattern = "*.md",
    callback = function(ev)
      require("obsidian-hearth.vault_index").update_file(ev.file)
      if require("obsidian-hearth.board").is_open() then
        require("obsidian-hearth.board").refresh()
      end
    end,
  })

  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    callback = function(ev)
      local name = vim.api.nvim_buf_get_name(ev.buf)
      if name ~= ""
        and vim.bo[ev.buf].buftype == ""
        and vim.fn.isdirectory(name) == 0
        and under_vault(name, cfg.vault_path)
      then
        require("obsidian-hearth.vault_index").touch_recent(name)
      end
    end,
  })

  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      if require("obsidian-hearth.board").is_open() then
        require("obsidian-hearth.board").refresh()
      end
    end,
  })

  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    once = true,
    pattern = "*.md",
    callback = function()
      vim.schedule(function()
        require("obsidian-hearth.vault_index").rebuild()
      end)
    end,
  })
end

return M
