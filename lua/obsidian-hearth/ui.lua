-- Visual system: icons, per-card accent colors, and highlight groups.
--
-- Every highlight is defined with `default = true` and linked to a
-- semantically-close *existing* group (Title, Comment, Function, ...) instead
-- of hardcoded colors, so the dashboard automatically follows whatever
-- colorscheme is active (kanagawa, etc.) and a user can override any
-- `Hearth*` group in their own config without us clobbering it on redraw.

local M = {}

M.BOX = {
  rounded = { tl = "╭", tr = "╮", bl = "╰", br = "╯", h = "─", v = "│" },
  square = { tl = "┌", tr = "┐", bl = "└", br = "┘", h = "─", v = "│" },
}

M.CARD_ICONS = {
  search = "🔍",
  recent_files = "🕘",
  tasks = "☑️ ",
  dataview = "🧮",
  calendar = "📅",
  stats = "📊",
  bookmarks = "⭐",
  launchpad = "🚀",
  clock = "🕐",
  textbox = "📝",
}

M.CARD_ACCENTS = {
  search = "HearthAccentSearch",
  recent_files = "HearthAccentRecent",
  tasks = "HearthAccentTasks",
  dataview = "HearthAccentDataview",
  calendar = "HearthAccentCalendar",
  stats = "HearthAccentStats",
  bookmarks = "HearthAccentBookmarks",
  launchpad = "HearthAccentLaunchpad",
  clock = "HearthAccentClock",
  textbox = "HearthAccentTextbox",
}

local ACCENT_LINKS = {
  HearthAccentSearch = "Function",
  HearthAccentRecent = "String",
  HearthAccentTasks = "Statement",
  HearthAccentDataview = "PreProc",
  HearthAccentCalendar = "Number",
  HearthAccentStats = "Type",
  HearthAccentBookmarks = "Constant",
  HearthAccentLaunchpad = "Special",
  HearthAccentClock = "Identifier",
  HearthAccentTextbox = "Comment",
}

local _done = false

function M.setup_highlights()
  if _done then return end
  _done = true

  vim.api.nvim_set_hl(0, "HearthTitle", { link = "Title", default = true })
  vim.api.nvim_set_hl(0, "HearthBanner", { link = "Title", default = true, bold = true })
  vim.api.nvim_set_hl(0, "HearthSubtle", { link = "Comment", default = true })
  vim.api.nvim_set_hl(0, "HearthDim", { link = "Comment", default = true })
  vim.api.nvim_set_hl(0, "HearthToday", { link = "IncSearch", default = true })
  vim.api.nvim_set_hl(0, "HearthDone", { link = "Comment", default = true })
  vim.api.nvim_set_hl(0, "HearthTodo", { link = "Normal", default = true })
  vim.api.nvim_set_hl(0, "HearthTag", { link = "Tag", default = true })

  for group, link in pairs(ACCENT_LINKS) do
    vim.api.nvim_set_hl(0, group, { link = link, default = true })
  end
end

function M.icon(id)
  return M.CARD_ICONS[id] or "▪"
end

function M.accent(id)
  return M.CARD_ACCENTS[id] or "HearthTitle"
end

local _devicons_ok = nil
local _devicons

--- @return string icon, string? hl_group
function M.file_icon(filename, enabled)
  if enabled == false then return "" end

  if _devicons_ok == nil then
    _devicons_ok, _devicons = pcall(require, "nvim-web-devicons")
  end
  if not _devicons_ok then return "" end

  local ext = filename:match("%.([^.]+)$")
  local icon, hl = _devicons.get_icon(filename, ext, { default = true })
  return icon and (icon .. " ") or "", hl
end

return M
