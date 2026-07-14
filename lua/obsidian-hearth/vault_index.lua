-- Lightweight vault-wide file index: powers search, file-type filters, recent
-- files, and vault stats. Deliberately its own fast line-based scan (mirrors
-- obsidian-tasks.nvim's approach) rather than obsidian.nvim's heavier
-- Note.from_file, since this index is rebuilt over the whole vault.

local M = {}

local EXT_TYPE = {
  md = "note",
  markdown = "note",
  png = "image", jpg = "image", jpeg = "image", gif = "image",
  svg = "image", webp = "image", bmp = "image",
  mp4 = "video", mov = "video", webm = "video", mkv = "video",
  mp3 = "audio", wav = "audio", ogg = "audio", m4a = "audio", flac = "audio",
  pdf = "document", docx = "document", doc = "document", odt = "document",
  xlsx = "sheet", xls = "sheet", csv = "sheet",
  pptx = "slides", ppt = "slides",
  canvas = "canvas",
  base = "base",
}

local IGNORED_DIRS = {
  [".git"] = true,
  [".obsidian"] = true,
  ["node_modules"] = true,
}

local _vault_path = nil
local _files_by_path = {} -- [path] = entry
local _all_files = {}     -- flat list
local _recent = {}        -- ordered MRU list of paths (most recent first)
local _initialized = false

local MAX_RECENT = 50

local function classify(name)
  if name:match("%.excalidraw%.md$") or name:match("%.excalidraw$") then
    return "excalidraw"
  end
  local ext = name:match("%.([^.]+)$")
  if not ext then return "other" end
  ext = ext:lower()
  return EXT_TYPE[ext] or "other"
end

-- Extract frontmatter `tags:` (single line list or YAML block list) and any
-- inline #tag occurring in the body, skipping fenced code blocks.
local function extract_tags_and_frontmatter(lines)
  local frontmatter = {}
  local tags = {}
  local seen_tags = {}

  local function add_tag(t)
    t = t:gsub("^#", "")
    if t ~= "" and not seen_tags[t] then
      seen_tags[t] = true
      table.insert(tags, t)
    end
  end

  local i = 1
  if lines[1] == "---" then
    i = 2
    local key
    while i <= #lines and lines[i] ~= "---" do
      local line = lines[i]
      local k, v = line:match("^([%w_%-]+):%s*(.-)%s*$")
      if k then
        key = k
        if v ~= "" then
          frontmatter[k] = v
          if k == "tags" then
            -- inline list: tags: [a, b, c]  or  tags: a, b, c
            local inline = v:match("^%[(.*)%]$") or v
            for t in inline:gmatch("[^,%s]+") do
              add_tag((t:gsub("^['\"]", ""):gsub("['\"]$", "")))
            end
          end
        end
      elseif key == "tags" then
        local item = line:match("^%s*-%s*(.+)%s*$")
        if item then add_tag(item) end
      end
      i = i + 1
    end
    i = i + 1
  end

  local in_code = false
  for j = i, #lines do
    local line = lines[j]
    if line:match("^```") then
      in_code = not in_code
    elseif not in_code then
      for t in line:gmatch("#([%w_/%-]+)") do
        add_tag(t)
      end
    end
  end

  return frontmatter, tags
end

local function scan_dir(dir, result)
  local handle = vim.uv.fs_scandir(dir)
  if not handle then return end

  while true do
    local name, typ = vim.uv.fs_scandir_next(handle)
    if not name then break end

    local full_path = dir .. "/" .. name
    if typ == "directory" then
      if not IGNORED_DIRS[name] and not name:match("^%.") then
        table.insert(result, { path = full_path, name = name, type = "folder", is_dir = true })
        scan_dir(full_path, result)
      end
    elseif typ == "file" then
      table.insert(result, { path = full_path, name = name, type = classify(name), is_dir = false })
    end
  end
end

local function build_entry(raw)
  local entry = {
    path = raw.path,
    name = raw.name,
    type = raw.type,
    is_dir = raw.is_dir,
    tags = {},
    frontmatter = {},
  }

  local stat = vim.uv.fs_stat(raw.path)
  if stat then
    entry.mtime = stat.mtime.sec
    entry.ctime = stat.birthtime and stat.birthtime.sec or stat.ctime.sec
    entry.size = stat.size
  end

  if entry.type == "note" and not entry.is_dir then
    local f = io.open(raw.path, "r")
    if f then
      local lines = {}
      for line in f:lines() do table.insert(lines, line) end
      f:close()
      entry.frontmatter, entry.tags = extract_tags_and_frontmatter(lines)
    end
  end

  return entry
end

function M.init(vault_path)
  _vault_path = vault_path
  _initialized = false
end

function M.rebuild()
  if not _vault_path then return end

  _files_by_path = {}
  local raw = {}
  scan_dir(_vault_path, raw)

  for _, r in ipairs(raw) do
    local entry = build_entry(r)
    _files_by_path[entry.path] = entry
  end

  _all_files = {}
  for _, entry in pairs(_files_by_path) do
    table.insert(_all_files, entry)
  end
  table.sort(_all_files, function(a, b) return a.path < b.path end)

  _initialized = true
end

function M.update_file(path)
  if not _initialized then
    M.rebuild()
    return
  end

  local stat = vim.uv.fs_stat(path)
  if not stat then
    _files_by_path[path] = nil
  else
    local name = vim.fn.fnamemodify(path, ":t")
    _files_by_path[path] = build_entry({ path = path, name = name, type = classify(name), is_dir = false })
  end

  _all_files = {}
  for _, entry in pairs(_files_by_path) do
    table.insert(_all_files, entry)
  end
  table.sort(_all_files, function(a, b) return a.path < b.path end)
end

function M.all_files()
  if not _initialized then M.rebuild() end
  return _all_files
end

function M.files_by_type(ftype)
  local out = {}
  for _, entry in ipairs(M.all_files()) do
    if entry.type == ftype then table.insert(out, entry) end
  end
  return out
end

function M.get(path)
  if not _initialized then M.rebuild() end
  return _files_by_path[path]
end

--- Record a file as recently opened (most-recent-first, capped, deduped).
function M.touch_recent(path)
  for i, p in ipairs(_recent) do
    if p == path then
      table.remove(_recent, i)
      break
    end
  end
  table.insert(_recent, 1, path)
  if #_recent > MAX_RECENT then
    table.remove(_recent, #_recent)
  end
end

--- @param n integer|? max entries to return (default 10)
function M.recent_files(n)
  n = n or 10
  local out = {}
  for _, path in ipairs(_recent) do
    local entry = M.get(path)
    if entry then
      table.insert(out, entry)
      if #out >= n then break end
    end
  end
  return out
end

function M.stats()
  local notes, attachments, folders = 0, 0, 0
  local tags = {}

  for _, entry in ipairs(M.all_files()) do
    if entry.is_dir then
      folders = folders + 1
    elseif entry.type == "note" then
      notes = notes + 1
      for _, t in ipairs(entry.tags) do tags[t] = true end
    else
      attachments = attachments + 1
    end
  end

  local tag_count = 0
  for _ in pairs(tags) do tag_count = tag_count + 1 end

  return {
    notes = notes,
    attachments = attachments,
    folders = folders,
    tags = tag_count,
    streak = M.daily_streak(),
  }
end

--- Consecutive-day daily-note streak, walking backward from today.
--- Uses obsidian.nvim's daily-note path resolution when available.
function M.daily_streak()
  local ok, daily = pcall(require, "obsidian.daily")
  if not ok then return 0 end

  local streak = 0
  local day = os.time()
  while true do
    local ok2, path = pcall(daily.daily_note_path, day)
    if not ok2 or not path then break end
    if vim.uv.fs_stat(tostring(path)) then
      streak = streak + 1
      day = day - 86400
    else
      break
    end
  end
  return streak
end

function M.is_initialized()
  return _initialized
end

return M
