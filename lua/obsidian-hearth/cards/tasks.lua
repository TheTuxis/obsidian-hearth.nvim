-- Wraps obsidian-tasks.nvim (optional sibling plugin): reuses its vault-wide
-- task index and query engine instead of re-parsing task syntax here.

local M = { id = "tasks" }

function M.title(_)
  return "Tasks"
end

function M.render(_, width)
  local ok, tasks_plugin = pcall(require, "obsidian-tasks")
  if not ok then
    return {
      lines = {
        "obsidian-tasks.nvim not installed.",
        "Install it for a live task list here.",
      },
      actions = {},
    }
  end

  local task_mod = require("obsidian-tasks.task")
  local query = require("obsidian-tasks.query")
  local commands = require("obsidian-tasks.commands")

  local all_tasks = tasks_plugin.index.all_tasks()
  local groups, errors = query.run("not done\nsort by priority\nsort by due\nlimit 8", all_tasks)

  if errors and #errors > 0 then
    return { lines = { "Tasks query error: " .. errors[1] }, actions = {} }
  end

  local lines, actions = {}, {}
  for _, group in ipairs(groups) do
    for _, t in ipairs(group.tasks) do
      local status_glyph = task_mod.display_status(t.status)
      local desc = t.description
      local due = t.due_date and (" 📅 " .. t.due_date.raw) or ""
      local label = string.format("%s %s%s", status_glyph, desc, due)
      if #label > width then
        label = label:sub(1, math.max(1, width - 3)) .. "..."
      end
      table.insert(lines, label)
      actions[#lines] = function()
        commands.toggle_task_in_file(t)
      end
    end
  end

  if #lines == 0 then
    table.insert(lines, "(no open tasks)")
  end

  return { lines = lines, actions = actions }
end

return M
