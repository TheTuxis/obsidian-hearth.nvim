# obsidian-hearth.nvim

A Neovim port of the [Hearth](https://github.com/ondreu/Hearth) Obsidian plugin.

Turn your vault into a home-screen dashboard right inside Neovim: prefix-aware search
(fuzzy / `#tag` / `key:frontmatter` / `>command`), file-type filters, and a grid of live
cards — recent files, tasks, a Dataview query, a mini calendar, vault stats, bookmarks, a
launchpad, a clock, and a jot-down box — all without leaving the editor.

---

## Why this exists, and what it deliberately doesn't do

Hearth's dashboard is built for a GUI: cards drag and resize freely with the mouse, snap
to pixel guides, and can host iframes, blurred glass backgrounds, Kanban boards, a live
calculator, and arbitrary embedded web pages. None of that maps to a terminal.
`obsidian-hearth.nvim` keeps the parts that do translate — search, filters, and a grid of
data-driven cards — and trades the rest for idioms that are actually pleasant in Neovim:

- **Layout** is a config-defined grid (rows of cards, each spanning 1–12 columns) plus
  `:HearthMoveCard` / `:HearthResizeCard` to nudge cards at runtime — not pixel drag & drop.
- **Search** opens a [Telescope](https://github.com/nvim-telescope/telescope.nvim) picker
  instead of living inline in the buffer; the picker's finder re-parses your prompt's
  prefix on every keystroke, so the four search modes still work the same way.
- **Out of scope for v1** (no good terminal equivalent, or simply not needed here): Kanban
  board, calculator, web-page embed, Excalidraw/canvas cards, hosting another plugin's
  panel, and multiple dashboards. See [Roadmap](#roadmap).

This plugin is part of a family of Neovim ports of Obsidian plugins under
[TheTuxis](https://github.com/TheTuxis), and leans on its siblings rather than
reimplementing them:

- **[obsidian.nvim](https://github.com/obsidian-nvim/obsidian.nvim)** (required) — vault
  workspace, daily notes, bookmarks, and note creation.
- **[obsidian-tasks.nvim](https://github.com/TheTuxis/obsidian-tasks.nvim)** (optional) —
  powers the Tasks card.
- **[obsidian-dataview.nvim](https://github.com/TheTuxis/obsidian-dataview.nvim)** (optional) —
  powers the Dataview query card once it grows a query/render API.

---

## Features

- **Search & filters** — one picker, four modes: plain fuzzy (via Neovim's built-in
  `matchfuzzy`, with an optional ripgrep-powered full-text pass), `#tag`, `key:value`
  frontmatter, and `>command`. File-type filter chips are auto-detected from what's
  actually in your vault.
- **Recent files** — your most recently opened notes.
- **Tasks** *(needs obsidian-tasks.nvim)* — a short, sorted list of open tasks;
  activating one jumps to it in its source file by default, or toggles its
  status in place if you set `tasks.activate = "toggle"`.
- **Dataview query** *(needs obsidian-dataview.nvim)* — renders a configured query once
  that sibling plugin exposes an API; shows a placeholder until then.
- **Mini calendar** — current month, a dot on days with an existing daily note,
  click a day to open or create it (via obsidian.nvim's daily-note resolution).
- **Vault stats** — notes, attachments, folders, unique tags, daily-note streak.
- **Bookmarks** — reads obsidian.nvim's own `bookmarks.json` and delegates opening to it.
- **Launchpad** — config-defined tiles that open a note, a URL, or run a command.
- **Clock & greeting** — a live clock with a time-of-day (or playful) greeting.
- **Jot-down** — a small persisted scratch note, edited in a floating window.

---

## Requirements

- Neovim **0.10+**
- [obsidian.nvim](https://github.com/obsidian-nvim/obsidian.nvim) — required
- [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim) — optional, for search
- [obsidian-tasks.nvim](https://github.com/TheTuxis/obsidian-tasks.nvim) — optional, for the Tasks card
- [obsidian-dataview.nvim](https://github.com/TheTuxis/obsidian-dataview.nvim) — optional, for the Dataview card
- [ripgrep](https://github.com/BurntSushi/ripgrep) — optional, enables full-text search matches

---

## Installation

### lazy.nvim

```lua
{
  "TheTuxis/obsidian-hearth.nvim",
  dependencies = {
    "obsidian-nvim/obsidian.nvim",
    "nvim-telescope/telescope.nvim", -- optional
    "TheTuxis/obsidian-tasks.nvim",  -- optional
  },
  lazy = false,
  config = function()
    require("obsidian-hearth").setup({
      vault_path = "~/Notes", -- defaults to obsidian.nvim's active workspace
    })
  end,
}
```

---

## Configuration

```lua
require("obsidian-hearth").setup({
  -- Defaults to obsidian.nvim's active workspace root, then cwd.
  vault_path = nil,

  -- Dashboard grid: rows of { id, cols }, 12 columns per row.
  layout = {
    { { id = "search", cols = 12 } },
    { { id = "recent_files", cols = 6 }, { id = "tasks", cols = 6 } },
    { { id = "calendar", cols = 4 }, { id = "stats", cols = 4 }, { id = "bookmarks", cols = 4 } },
    { { id = "launchpad", cols = 8 }, { id = "clock", cols = 4 } },
    { { id = "dataview", cols = 12 } },
    { { id = "textbox", cols = 12 } },
  },

  behaviour = {
    open_on_startup = true,      -- open the dashboard when nvim starts with no file args
    replace_empty_buffer = true, -- also replace later empty/unnamed buffers (e.g. :enew)
  },

  search = {
    full_text = true,        -- also search note bodies via ripgrep, when available
    file_type_filters = true,
  },

  launchpad = {
    tiles = {
      -- { label = "Inbox", target = { note = "~/Notes/Inbox.md" } },
      -- { label = "Docs",  target = { url  = "https://example.com" } },
      -- { label = "Today", target = { command = "ObsidianToday" } },
    },
  },

  textbox = { default = "" },

  tasks = {
    activate = "open", -- "open" jumps to the task's line; "toggle" flips its status in place
  },

  clock = {
    format = "%H:%M",
    greeting = true,
    playful = false,
  },

  -- Global keymaps (set any to "" to disable)
  keymaps = {
    open = "<leader>hh",
    search = "<leader>hs",
    new_note = "<leader>hn",
  },

  -- Buffer-local keymaps, active only inside the dashboard
  board_keymaps = {
    next_card = "<Tab>",
    prev_card = "<S-Tab>",
    activate = "<CR>",
    move_left = "<S-h>",
    move_right = "<S-l>",
    move_up = "<S-k>",
    move_down = "<S-j>",
  },
})
```

---

## Commands

| Command                 | Description                                         |
|--------------------------|-----------------------------------------------------|
| `:Hearth`                | Open the home dashboard                              |
| `:HearthSearch`          | Open the prefix-aware search picker                  |
| `:HearthNewNote`         | Create a new note (delegates to `:ObsidianNew`)      |
| `:HearthMoveCard {id} {up\|down\|left\|right}` | Move a card in the grid            |
| `:HearthResizeCard {id} {+n\|-n}`              | Grow/shrink a card's column span   |
| `:HearthResetLayout`     | Revert to the configured default layout              |
| `:HearthExportLayout [path]` | Export the current layout as JSON               |
| `:HearthImportLayout [path]` | Import a layout from JSON                       |
| `:HearthRebuildIndex`    | Rebuild the vault-wide file index                    |

---

## Dashboard keys

Inside the dashboard buffer: `<Tab>` / `<S-Tab>` jump between cards, `<CR>` activates
whatever's under the cursor (open a file, toggle a task, open a day, run a tile), and
`<S-h/j/k/l>` move the card under the cursor left/down/up/right.

---

## Roadmap

- [ ] Multiple dashboards (switcher + pinned cards shared across boards)
- [ ] Kanban board card (once obsidian-tasks.nvim grows Kanban-source support)
- [ ] Calculator card
- [ ] Web-page embed card (via a terminal browser, best-effort)
- [ ] Excalidraw / canvas cards
- [ ] Hosting another plugin's floating/side panel inside a card

---

## Local Development

```bash
git clone git@github.com:TheTuxis/obsidian-hearth.nvim.git
cd obsidian-hearth.nvim
nvim -u minimal_init.lua path/to/your/vault
```

---

## Contributing

Contributions are welcome. Please open an issue to discuss significant changes before
submitting a pull request.

---

## License

[MIT](LICENSE) © TheTuxis

---

## Acknowledgements

This plugin is a Neovim port of [Hearth](https://github.com/ondreu/Hearth) by ondreu. All
credit for the dashboard's design and feature set goes to the original author.
