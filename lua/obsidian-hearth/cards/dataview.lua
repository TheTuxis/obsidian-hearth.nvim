-- Wraps obsidian-dataview.nvim (optional sibling plugin). That plugin is
-- still early (no query/render engine yet as of this writing), so this card
-- soft-depends on it: it lights up automatically once obsidian-dataview.nvim
-- exposes a `query`/`render` API, and shows a friendly placeholder until then
-- — mirroring how Hearth itself only offers the Dataview card when the
-- Dataview plugin is actually installed and enabled.

local M = { id = "dataview" }

function M.title(cfg)
  return cfg.dataview and cfg.dataview.title or "Dataview query"
end

function M.render(cfg, width)
  local function dim(lines)
    local hl = {}
    for i in ipairs(lines) do hl[i] = { { 0, -1, "HearthDim" } } end
    return { lines = lines, actions = {}, highlights = hl }
  end

  local ok, dv = pcall(require, "obsidian-dataview")
  if not ok then
    return dim({ "obsidian-dataview.nvim not installed." })
  end

  if type(dv.query) ~= "function" or type(dv.render) ~= "function" then
    return dim({
      "obsidian-dataview.nvim is installed but doesn't",
      "expose a query/render API yet.",
    })
  end

  local dql = (cfg.dataview and cfg.dataview.query) or ""
  if dql == "" then
    return dim({ "(no query configured — set cfg.dataview.query)" })
  end

  local run_ok, result = pcall(dv.query, dql)
  if not run_ok then
    return dim({ "Dataview query error: " .. tostring(result) })
  end

  local render_ok, lines = pcall(dv.render, result, { width = width })
  if not render_ok or type(lines) ~= "table" then
    return dim({ "Dataview render error" })
  end

  return { lines = lines, actions = {} }
end

return M
