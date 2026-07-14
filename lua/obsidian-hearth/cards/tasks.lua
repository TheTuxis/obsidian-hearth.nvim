-- Wraps obsidian-tasks.nvim (optional sibling plugin): reuses its vault-wide
-- task index and query engine instead of re-parsing task syntax here.

local M = { id = "tasks" }

function M.title(_)
  return "Tasks"
end

local function open_task(t)
  vim.cmd("edit " .. vim.fn.fnameescape(t.file_path))
  vim.api.nvim_win_set_cursor(0, { t.line_number, 0 })
end

local function toggle_task(t, commands)
  commands.toggle_task_in_file(t)
  -- toggle_task_in_file writes the file directly (not via :w), so no
  -- BufWritePost fires to refresh the board on its own — do it explicitly.
  local ok, board = pcall(require, "obsidian-hearth.board")
  if ok then board.refresh() end
end

function M.render(cfg, width)
  local ok, tasks_plugin = pcall(require, "obsidian-tasks")
  if not ok then
    return {
      lines = {
        "obsidian-tasks.nvim not installed.",
        "Install it for a live task list here.",
      },
      actions = {},
      highlights = { [1] = { { 0, -1, "HearthDim" } }, [2] = { { 0, -1, "HearthDim" } } },
    }
  end

  local task_mod = require("obsidian-tasks.task")
  local query = require("obsidian-tasks.query")
  local commands = require("obsidian-tasks.commands")

  local activate_mode = (cfg.tasks and cfg.tasks.activate) or "open"

  local all_tasks = tasks_plugin.index.all_tasks()
  local groups, errors = query.run("not done\nsort by priority\nsort by due\nlimit 8", all_tasks)

  if errors and #errors > 0 then
    return { lines = { "Tasks query error: " .. errors[1] }, actions = {} }
  end

  local lines, actions, highlights = {}, {}, {}
  for _, group in ipairs(groups) do
    for _, t in ipairs(group.tasks) do
      local status_glyph = task_mod.display_status(t.status)
      local desc = t.description
      local due = t.due_date and (" 📅 " .. t.due_date.raw) or ""
      local label = string.format("%s %s%s", status_glyph, desc, due)
      if vim.fn.strdisplaywidth(label) > width then
        while vim.fn.strdisplaywidth(label) > width - 1 and #label > 1 do
          label = label:sub(1, #label - 1)
        end
        label = label .. "…"
      end
      table.insert(lines, label)
      actions[#lines] = function()
        if activate_mode == "toggle" then
          toggle_task(t, commands)
        else
          open_task(t)
        end
      end
      highlights[#lines] = {
        { 0, #status_glyph, t.status == task_mod.STATUS.DONE and "HearthDone" or "HearthTodo" },
      }
    end
  end

  if #lines == 0 then
    table.insert(lines, "(no open tasks)")
    highlights[1] = { { 0, -1, "HearthDim" } }
  end

  return { lines = lines, actions = actions, highlights = highlights }
end

return M
