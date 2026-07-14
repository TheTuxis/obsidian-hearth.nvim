-- Digital clock + time-of-day greeting. Liveness comes from board.lua's
-- periodic refresh timer while the dashboard is visible, not from a
-- per-card timer.

local M = { id = "clock" }

local PLAYFUL = {
  "Back at it, huh?",
  "The vault awaits.",
  "Let's write something.",
  "Fresh terminal, fresh ideas.",
  "Ready when you are.",
}

local function greeting(playful)
  local hour = tonumber(os.date("%H"))
  local base
  if hour < 5 then
    base = "Good night"
  elseif hour < 12 then
    base = "Good morning"
  elseif hour < 18 then
    base = "Good afternoon"
  else
    base = "Good evening"
  end

  if playful then
    return PLAYFUL[math.random(#PLAYFUL)]
  end
  return base
end

function M.title(_)
  return "Clock"
end

function M.render(cfg, _width)
  local clock_cfg = cfg.clock or {}
  local lines = { os.date(clock_cfg.format or "%H:%M") }

  if clock_cfg.greeting then
    table.insert(lines, greeting(clock_cfg.playful))
  end

  return { lines = lines, actions = {} }
end

return M
