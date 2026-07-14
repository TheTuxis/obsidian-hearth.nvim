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
  local ok, dv = pcall(require, "obsidian-dataview")
  if not ok then
    return {
      lines = { "obsidian-dataview.nvim not installed." },
      actions = {},
    }
  end

  if type(dv.query) ~= "function" or type(dv.render) ~= "function" then
    return {
      lines = {
        "obsidian-dataview.nvim is installed but doesn't",
        "expose a query/render API yet.",
      },
      actions = {},
    }
  end

  local dql = (cfg.dataview and cfg.dataview.query) or ""
  if dql == "" then
    return { lines = { "(no query configured — set cfg.dataview.query)" }, actions = {} }
  end

  local run_ok, result = pcall(dv.query, dql)
  if not run_ok then
    return { lines = { "Dataview query error: " .. tostring(result) }, actions = {} }
  end

  local render_ok, lines = pcall(dv.render, result, { width = width })
  if not render_ok or type(lines) ~= "table" then
    return { lines = { "Dataview render error" }, actions = {} }
  end

  return { lines = lines, actions = {} }
end

return M
