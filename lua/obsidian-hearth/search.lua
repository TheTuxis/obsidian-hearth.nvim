-- Prefix-aware search: fuzzy (plain), #tag, key:value (frontmatter), and
-- >command — all through a single Telescope picker whose finder re-parses
-- the prompt on every keystroke (finders.new_dynamic), the same idiom
-- obsidian-tasks.nvim uses for :TasksPicker. Plain-mode matching reuses
-- Neovim's built-in vim.fn.matchfuzzy rather than a bespoke fuzzy algorithm.

local vault_index = require("obsidian-hearth.vault_index")
local ui = require("obsidian-hearth.ui")

local M = {}

local function has_telescope()
  return pcall(require, "telescope")
end

--- @return "command"|"tag"|"frontmatter"|"fuzzy", string, string?
local function parse_prompt(prompt)
  if prompt:sub(1, 1) == ">" then
    return "command", vim.trim(prompt:sub(2))
  elseif prompt:sub(1, 1) == "#" then
    return "tag", vim.trim(prompt:sub(2))
  end

  local key, val = prompt:match("^([%w_%-]+):(.*)$")
  if key then
    return "frontmatter", key, vim.trim(val)
  end

  return "fuzzy", prompt
end

local function base_files(file_type_filter)
  local files = vault_index.all_files()
  if not file_type_filter then return files end
  return vim.tbl_filter(function(f) return not f.is_dir and f.type == file_type_filter end, files)
end

local function command_candidates(query)
  local names = vim.fn.getcompletion(query, "command")
  local out = {}
  for _, name in ipairs(names) do
    table.insert(out, { kind = "command", name = name })
  end
  return out
end

local function tag_candidates(files, query)
  local out = {}
  local q = query:lower()
  for _, f in ipairs(files) do
    for _, tag in ipairs(f.tags or {}) do
      if q == "" or tag:lower():find(q, 1, true) then
        table.insert(out, { kind = "file", path = f.path, name = f.name, tag = tag })
        break
      end
    end
  end
  return out
end

local function frontmatter_candidates(files, key, value)
  local out = {}
  local v = (value or ""):lower()
  for _, f in ipairs(files) do
    local fm_val = f.frontmatter and f.frontmatter[key]
    if fm_val and (v == "" or tostring(fm_val):lower():find(v, 1, true)) then
      table.insert(out, { kind = "file", path = f.path, name = f.name, value = tostring(fm_val) })
    end
  end
  return out
end

local function ripgrep_body_matches(vault_path, query)
  if vim.fn.executable("rg") ~= 1 or #query < 2 then return {} end
  local ok, out = pcall(vim.fn.systemlist, {
    "rg", "--files-with-matches", "--smart-case", "--type", "md", "--", query, vault_path,
  })
  if not ok or vim.v.shell_error ~= 0 then return {} end
  local results = {}
  for _, path in ipairs(out) do
    table.insert(results, { kind = "file", path = path, name = vim.fn.fnamemodify(path, ":t"), body_match = true })
  end
  return results
end

local function fuzzy_candidates(files, query, cfg)
  if query == "" then
    local recent = vault_index.recent_files(10)
    local out = {}
    for _, f in ipairs(recent) do
      table.insert(out, { kind = "file", path = f.path, name = f.name, recent = true })
    end
    return out
  end

  local names = {}
  local by_name = {}
  for _, f in ipairs(files) do
    table.insert(names, f.name)
    by_name[f.name] = f
  end

  local matched = vim.fn.matchfuzzy(names, query)
  local out = {}
  local seen = {}
  for _, name in ipairs(matched) do
    local f = by_name[name]
    if f and not seen[f.path] then
      seen[f.path] = true
      table.insert(out, { kind = "file", path = f.path, name = f.name })
    end
  end

  if cfg.search.full_text then
    for _, r in ipairs(ripgrep_body_matches(cfg.vault_path, query)) do
      if not seen[r.path] then
        seen[r.path] = true
        table.insert(out, r)
      end
    end
  end

  return out
end

local function format_entry(item)
  if item.kind == "command" then
    return "> " .. item.name
  end
  local prefix = ""
  if item.tag then prefix = "#" .. item.tag .. "  "
  elseif item.value then prefix = item.value .. "  "
  elseif item.body_match then prefix = "≈ "
  elseif item.recent then prefix = "· " end
  return prefix .. item.name
end

function M.open(cfg, opts)
  if not has_telescope() then
    vim.notify("Hearth: telescope.nvim is required for search", vim.log.levels.ERROR)
    return
  end

  opts = opts or {}
  local file_type_filter = opts.file_type

  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local sorters = require("telescope.sorters")
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")

  local title = "Hearth search   (# tag · key: frontmatter · > command)"
  if file_type_filter then
    title = "Hearth search — " .. file_type_filter
  end

  pickers.new({}, {
    prompt_title = title,
    finder = finders.new_dynamic({
      fn = function(prompt)
        prompt = prompt or ""
        local mode, a, b = parse_prompt(prompt)
        local files = base_files(file_type_filter)

        if mode == "command" then
          return command_candidates(a)
        elseif mode == "tag" then
          return tag_candidates(files, a)
        elseif mode == "frontmatter" then
          return frontmatter_candidates(files, a, b)
        else
          return fuzzy_candidates(files, a, cfg)
        end
      end,
      entry_maker = function(item)
        local text = format_entry(item)
        local icon, icon_hl = "", nil
        if item.kind == "file" then
          icon, icon_hl = ui.file_icon(item.name, cfg.appearance and cfg.appearance.devicons)
        end

        return {
          value = item,
          ordinal = item.name,
          display = function()
            if icon == "" then return text end
            local highlights = icon_hl and { { { 0, #icon }, icon_hl } } or {}
            return icon .. text, highlights
          end,
        }
      end,
    }),
    -- The finder above already does mode-aware filtering/ranking (tag,
    -- frontmatter, command, or matchfuzzy for plain queries); a real fuzzy
    -- sorter would re-filter entries against the *raw* prompt (including its
    -- "#"/"key:"/">" prefix), which wouldn't match plain filenames and would
    -- wipe out results. A passthrough sorter keeps the finder's own order.
    sorter = sorters.new({
      scoring_function = function() return 1 end,
      highlighter = function() return {} end,
    }),
    attach_mappings = function(prompt_bufnr)
      actions.select_default:replace(function()
        local entry = action_state.get_selected_entry()
        actions.close(prompt_bufnr)
        if not entry then return end
        local item = entry.value

        if item.kind == "command" then
          vim.cmd(item.name)
        else
          vim.cmd("edit " .. vim.fn.fnameescape(item.path))
          vault_index.touch_recent(item.path)
        end
      end)
      return true
    end,
  }):find()
end

return M
