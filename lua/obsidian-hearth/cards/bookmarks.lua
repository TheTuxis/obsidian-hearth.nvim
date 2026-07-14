-- Wraps obsidian.nvim's core Bookmarks integration: reads the same
-- `.obsidian/bookmarks.json` via obsidian.bookmarks.parse, and delegates
-- opening to obsidian.bookmarks.pick so type-aware behavior (file / folder /
-- search / url / group) is free instead of reimplemented here.

local ui = require("obsidian-hearth.ui")

local M = { id = "bookmarks" }

local ICONS = {
  folder = "📁",
  group = "▸",
  url = "🔗",
  search = "🔎",
  file = nil, -- resolved via devicons when possible
}

local function icon_for(bm, cfg)
  if bm.type == "file" and bm.path then
    local icon = ui.file_icon(vim.fn.fnamemodify(bm.path, ":t"), cfg.appearance and cfg.appearance.devicons)
    if icon ~= "" then return icon end
  end
  return (ICONS[bm.type] or "•") .. " "
end

local function label_for(bm)
  if bm.type == "folder" then
    return bm.path .. "/"
  elseif bm.type == "group" then
    return bm.title or "group"
  elseif bm.title then
    return bm.title
  elseif bm.query then
    return "query: " .. bm.query
  elseif bm.path then
    return bm.path
  end
  return "(bookmark)"
end

function M.title(_)
  return "Bookmarks"
end

function M.render(cfg, width)
  local ok, bookmarks_mod = pcall(require, "obsidian.bookmarks")
  if not ok then
    return { lines = { "obsidian.nvim bookmarks not available." }, actions = {}, highlights = { [1] = { { 0, -1, "HearthDim" } } } }
  end

  local file = bookmarks_mod.resolve_bookmark_file()
  if not file then
    return { lines = { "(no bookmarks.json in this vault)" }, actions = {}, highlights = { [1] = { { 0, -1, "HearthDim" } } } }
  end

  local f = io.open(file, "r")
  if not f then
    return { lines = { "Could not read bookmarks.json" }, actions = {}, highlights = { [1] = { { 0, -1, "HearthDim" } } } }
  end
  local content = f:read("*a")
  f:close()

  local parse_ok, items = pcall(bookmarks_mod.parse, content)
  if not parse_ok or not items or #items == 0 then
    return { lines = { "(no bookmarks yet)" }, actions = {}, highlights = { [1] = { { 0, -1, "HearthDim" } } } }
  end

  local lines, actions = {}, {}
  local max = 8
  for i, bm in ipairs(items) do
    if i > max then break end
    local icon = icon_for(bm, cfg)
    local label = icon .. label_for(bm)
    if #label > width then
      label = label:sub(1, math.max(1, width - 3)) .. "..."
    end
    table.insert(lines, label)
    actions[#lines] = function()
      bookmarks_mod.pick(items)
    end
  end

  return { lines = lines, actions = actions }
end

return M
