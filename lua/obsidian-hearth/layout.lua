-- Dashboard grid model: rows of { id, cols } cards (12-column grid per row).
-- Runtime moves/resizes mutate an in-memory copy and persist to a small JSON
-- file keyed by vault path, so rearrangements survive restarts without
-- requiring true free-form drag & drop (not viable in a terminal UI).

local M = {}

local _default_layout = nil
local _layout = nil
local _state_path = nil

local function state_dir()
  return vim.fn.stdpath("data") .. "/obsidian-hearth"
end

local function state_file(vault_path)
  local safe = vault_path:gsub("[^%w]", "_")
  return state_dir() .. "/" .. safe .. ".json"
end

local function deep_copy(t)
  return vim.deepcopy(t)
end

local function save()
  if not _state_path then return end
  vim.fn.mkdir(state_dir(), "p")
  local ok, encoded = pcall(vim.json.encode, _layout)
  if not ok then return end
  local f = io.open(_state_path, "w")
  if not f then return end
  f:write(encoded)
  f:close()
end

local function load()
  if not _state_path or vim.fn.filereadable(_state_path) ~= 1 then return nil end
  local f = io.open(_state_path, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  local ok, decoded = pcall(vim.json.decode, content)
  if ok and type(decoded) == "table" then
    return decoded
  end
  return nil
end

function M.init(vault_path, default_layout)
  _default_layout = deep_copy(default_layout)
  _state_path = state_file(vault_path)
  _layout = load() or deep_copy(_default_layout)
end

function M.get()
  return _layout
end

--- @return table?, integer?, integer? row, row_idx, col_idx
function M.find(id)
  for ri, row in ipairs(_layout) do
    for ci, card in ipairs(row) do
      if card.id == id then
        return row, ri, ci
      end
    end
  end
  return nil
end

local function row_total_cols(row)
  local total = 0
  for _, card in ipairs(row) do total = total + card.cols end
  return total
end

--- Shrink other cards in the row (from the end) until total <= 12.
local function rebalance_row(row)
  local total = row_total_cols(row)
  local i = #row
  while total > 12 and i >= 1 do
    local card = row[i]
    if card then
      local reducible = card.cols - 1
      local overflow = total - 12
      local reduce_by = math.min(reducible, overflow)
      card.cols = card.cols - reduce_by
      total = total - reduce_by
    end
    i = i - 1
  end
end

function M.resize(id, delta)
  local row, _, ci = M.find(id)
  if not row then
    vim.notify("Hearth: no card named '" .. id .. "'", vim.log.levels.WARN)
    return false
  end

  local card = row[ci]
  card.cols = math.max(1, math.min(12, card.cols + delta))
  rebalance_row(row)

  save()
  return true
end

--- direction: "left" | "right" | "up" | "down"
function M.move(id, direction)
  local row, ri, ci = M.find(id)
  if not row then
    vim.notify("Hearth: no card named '" .. id .. "'", vim.log.levels.WARN)
    return false
  end

  if direction == "left" then
    if ci > 1 then
      row[ci], row[ci - 1] = row[ci - 1], row[ci]
    end
  elseif direction == "right" then
    if ci < #row then
      row[ci], row[ci + 1] = row[ci + 1], row[ci]
    end
  elseif direction == "up" or direction == "down" then
    local card = table.remove(row, ci)
    if #row == 0 then
      table.remove(_layout, ri)
      if direction == "up" then ri = ri - 1 end
    end

    local target_ri = direction == "up" and (ri - 1) or (ri + 1)
    if target_ri < 1 then
      table.insert(_layout, 1, { card })
    elseif target_ri > #_layout then
      table.insert(_layout, { card })
    else
      table.insert(_layout[target_ri], card)
    end
  else
    vim.notify("Hearth: unknown direction '" .. direction .. "'", vim.log.levels.WARN)
    return false
  end

  save()
  return true
end

function M.reset()
  _layout = deep_copy(_default_layout)
  if _state_path and vim.fn.filereadable(_state_path) == 1 then
    os.remove(_state_path)
  end
end

function M.export(path)
  path = vim.fn.expand(path)
  local ok, encoded = pcall(vim.json.encode, _layout)
  if not ok then
    vim.notify("Hearth: failed to encode layout", vim.log.levels.ERROR)
    return false
  end
  local f = io.open(path, "w")
  if not f then
    vim.notify("Hearth: cannot write " .. path, vim.log.levels.ERROR)
    return false
  end
  f:write(encoded)
  f:close()
  vim.notify("Hearth: layout exported to " .. path, vim.log.levels.INFO)
  return true
end

function M.import(path)
  path = vim.fn.expand(path)
  if vim.fn.filereadable(path) ~= 1 then
    vim.notify("Hearth: cannot read " .. path, vim.log.levels.ERROR)
    return false
  end
  local f = io.open(path, "r")
  local content = f:read("*a")
  f:close()
  local ok, decoded = pcall(vim.json.decode, content)
  if not ok or type(decoded) ~= "table" then
    vim.notify("Hearth: invalid layout JSON in " .. path, vim.log.levels.ERROR)
    return false
  end
  _layout = decoded
  save()
  vim.notify("Hearth: layout imported from " .. path, vim.log.levels.INFO)
  return true
end

return M
