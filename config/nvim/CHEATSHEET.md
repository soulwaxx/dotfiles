# Neovim (LazyVim) cheatsheet

Leader is `<Space>`. File finding, live grep and other pickers use **snacks.picker**. The sidebar stacks **Open Editors** above **Neo-tree** using Edgy. Project search-and-replace is **grug-far**.
Meta-tip: press `<Space>` and pause. which-key lists every binding under it. `<leader>sk` searches all keymaps. This sheet is the high-value subset, not the full set.

## The three you asked for

### Two files side by side (vertical split)

| Keys | Action |
| --- | --- |
| `<leader>\|` | Split window right (vertical split) |
| `<leader>-` | Split window below (horizontal split) |
| `<C-h>` / `<C-l>` | Move focus to the left / right window |
| `<C-j>` / `<C-k>` | Move focus to the lower / upper window |
| `<leader>wd` | Close the focused window |
| `<C-Up/Down/Left/Right>` | Resize the focused window |

Workflow: open file A, press `<leader>|`, then `<leader><space>` to find file B in the new split.

### Find and replace

| Keys | Scope |
| --- | --- |
| `:%s/old/new/g` | Current file (add `c` flag, `:%s/old/new/gc`, to confirm each) |
| `:s/old/new/g` (after visual select) | Selected lines only |
| `<leader>sr` | **Project-wide** via grug-far: live preview, restrict by Files path or glob |
| `<leader>cr` | Rename the symbol under the cursor (LSP, semantic, respects scope) |

Use `<leader>cr` over text replace when renaming a variable or function: it follows the language server, not raw text.

### Grep / find in a folder

| Keys | Action |
| --- | --- |
| `<leader><space>` / `<leader>/` | Find files / grep text in the workspace, even with Explorer closed or re-rooted |
| `<leader>ff` / `<leader>sg` | Find files / grep text in the current Git repository |
| `g/` in Explorer | Grep the selected directory or a file's parent |
| `<leader>,` | Pick an open buffer |
| `<leader>sG` | Snacks live grep in the current working directory |
| `<leader>sw` | Snacks grep for the word under the cursor (works in visual mode too) |

The picker title shows the scope and directory. Repository searches use the active file or selected sidebar item and fall back to the workspace outside Git. `<a-c>` switches between repository and workspace without changing Explorer or cwd.

Search includes hidden files (such as `.github`) but respects `.gitignore` and `.ignore`. `<a-h>` toggles hidden files and `<a-i>` includes ignored files for this search. `.git`, `.pytest_cache`, `.terraform`, `.venv`, `__pycache__`, `venv` and `node_modules` stay excluded. Explorer shows ignored files by default; `I` toggles its exclusions except `.git`.

To search one subfolder, select it in Explorer and press `g/` or right-click → Find in folder. This leaves the tree root unchanged. To restrict replacements, use grug-far (`<leader>sr`) and set its Files field to the folder path or a glob.

## Files and buffers

| Keys | Action |
| --- | --- |
| `<leader>e` / `<leader>fe` | Toggle Open Editors and Explorer together |
| `<leader>E` / `<leader>fE` | Return the sidebar to the workspace root |
| `<C-h>` / `<C-l>` | Move left into Explorer / return to the editor (navigate ordinary splits first) |
| `<leader>bs` / `<leader>ba` | Save all / close all editors |
| `<leader>bo` / `<leader>bc` | Close other editors / close saved editors |
| `<leader>fy` | Trial Yazi at the current file, or cwd for an unnamed or special buffer |
| `<S-l>` / `<S-h>` | Next / previous buffer |
| `<leader>,` | Switch buffer via picker |
| `<leader>bd` | Delete the current buffer |
| `<C-s>` | Save file |

### Yazi trial

In the shell, `y` opens Yazi and changes the shell directory to its final directory on native `q`; `Q` quits without returning a directory. In Neovim, `<leader>fy` opens the embedded Yazi picker. Yazi is optional; Neo-tree handles directories and Snacks handles find/grep.

### Sidebar

`nvim .` (or `v`) and file launches show the sidebar. Bare `nvim` keeps the dashboard. Click either section title or press `za` there to collapse it. Drag the right edge to resize. `q` closes both panes.

- Open Editors shows up to nine rows, then scrolls. Files are never closed automatically. `●` marks edits. Click a file or press `<CR>` / `l` to switch; click `×` or press `x` to close it. The header buttons save all and close all. Cancel stops the whole close operation.
- Explorer: click or press `<CR>` to open a file or toggle a folder. `h` / `H` collapses or moves to the parent; `l` / `L` expands, enters or opens. `<BS>` moves the tree root up; `.` sets the root.
- `<C-v>` / `<C-s>` open vertical / horizontal splits. `?` shows bindings. Right-click or press `<F2>` for actions.
- Explorer toolbar, left to right: new file (`a`), new folder (`A`), refresh (`R`), collapse folders (`z`), toggle exclusions (`I`).

### File operations

`r` renames, `m` moves and `c` duplicates. Use `x` / `y` to cut / copy and `p` to paste. `gy` / `gY` copy absolute / tree-relative paths. `T` moves to Trash; permanent deletion (`d`) is disabled. `gt` opens a terminal here and `gF` reveals the item in Finder on macOS.

`<leader>er` re-roots Files at the current file's Git repository. `<leader>gw` picks a workspace repository with uncommitted/unpushed work and opens Files there.

## Entering insert mode

| Keys | Action |
| --- | --- |
| `i` | Insert before the cursor |
| `a` | Append (insert) after the cursor |
| `I` | Insert at the first non-blank character of the line |
| `A` | Append at the end of the line |
| `o` | Open a new line below the current line and insert |
| `O` | Open a new line above the current line and insert |
| `gi` | Go to the last insert position and start inserting |

Return to Normal mode with `Esc` (or the custom `jk` in this config).

## Operators + motions (the grammar)

| Keys | Action |
| --- | --- |
| `d` | Delete operator (waits for a motion or text object) |
| `c` | Change operator: delete, then enter Insert mode |
| `y` | Yank (copy) operator |
| `>` / `<` | Indent / outdent operator |
| `gc` | Toggle comment operator (also `gcc` on one line) |
| `w` | Forward to start of next word |
| `e` | Forward to end of word |
| `b` | Back to start of previous word |
| `$` | To end of line |
| `0` | To start of line |
| `^` | To first non-blank character of line |
| `gg` / `G` | To first / last line of buffer |
| `{` / `}` | Backward / forward one paragraph |
| `daw` | Delete a word (including surrounding space) |
| `ciw` | Change inner word |
| `ci"` | Change inside double quotes |
| `ci(` / `ci{` | Change inside parentheses / braces |
| `dap` | Delete a paragraph |
| `yi(` | Yank inside parentheses |
| `dt,` | Delete until (but not including) the comma |
| `d/foo` | Delete until the next search match `foo` |
| `>ip` | Indent a paragraph |
| `.` | Repeat the last change |

Think `operator` + `motion` (or text object): `d$` deletes to end of line, `caw` changes a word, and a count like `d2w` doubles the motion.

## Text objects

| Keys | Action |
| --- | --- |
| `iw` / `aw` | Inner word / a word (includes trailing space) |
| `is` / `as` | Inner sentence / a sentence |
| `ip` / `ap` | Inner paragraph / a paragraph |
| `i"` / `a"` | Inside / around double quotes |
| `i'` / `a'` | Inside / around single quotes |
| `` i` `` / `` a` `` | Inside / around backticks |
| `i(` / `a(` | Inside / around parentheses (also `ib` / `ab`) |
| `i{` / `a{` | Inside / around braces (also `iB` / `aB`) |
| `i[` / `a[` | Inside / around brackets |
| `i<` / `a<` | Inside / around angle brackets |
| `it` / `at` | Inside / around HTML/XML tag |

`i` = inner (delimiters excluded), `a` = around (delimiters included). Use `ci"` to change the string contents, `da"` to remove the quotes too.

## Visual mode

| Keys | Action |
| --- | --- |
| `v` | Enter character-wise Visual mode |
| `V` | Enter line-wise Visual mode |
| `<C-v>` | Enter Visual Block mode (column selection) |
| `o` | In Visual mode, jump to the other end of the selection |
| `>` / `<` | Indent / outdent the selection |
| `y` / `d` / `c` | Yank, delete, or change the selection |
| `u` / `U` / `~` | Lowercase, uppercase, or toggle case of selection |
| `:` | Start an Ex command on the selected range |
| `gv` | Reselect the last Visual selection |
| `<C-v> ... I` | In Visual Block, insert at the start of every selected line |
| `<C-v> ... A` | In Visual Block, append at the end of every selected line |

In Visual Block, select a column with `<C-v>`, press `I` (insert before) or `A` (append after), type the text, then `<Esc>` — the edit appears on every selected line. In character-wise Visual, plain `a` and `i` are text-object prefixes, not insert commands; to insert around a selection use block `I`/`A` or `c` to replace.

## Editing shortcuts

| Keys | Action |
| --- | --- |
| `x` | Delete the character under the cursor |
| `r` | Replace the character under the cursor with the next typed character |
| `R` | Enter Replace mode: overwrite characters as you type |
| `s` | Substitute the character under the cursor (delete it and insert) |
| `S` / `cc` | Change the whole line |
| `C` | Change from cursor to end of line |
| `D` | Delete from cursor to end of line |
| `J` | Join the current line with the next (adds a space) |
| `gJ` | Join lines without adding a space |
| `u` | Undo last change |
| `<C-r>` | Redo |
| `~` | Toggle case of the character under the cursor |
| `p` | Paste after the cursor |
| `P` | Paste before the cursor |
| `xp` | Swap the current character with the next |
| `ddp` | Swap the current line with the next |

`D` deletes to end of line; `C` does the same and drops you into Insert mode.

## Marks & jumps

| Keys | Action |
| --- | --- |
| ``` `` ``` | Jump to the exact position before the last jump |
| `<C-o>` | Jump backward in the jump list |
| `<C-i>` | Jump forward in the jump list |
| `ma` | Set mark `a` at the cursor position |
| `` `a `` | Jump to mark `a` (line and column) |
| `'a` | Jump to the line of mark `a` |
| `%` | Jump to the matching bracket or tag |
| `gg` / `G` | Go to first / last line |
| `{count}G` | Go to line `{count}` (for example, `42G`) |
| `:{count}` | Go to line `{count}` (for example, `:42`) |

Use `<C-o>` and `<C-i>` to retrace `gd`, search, or other jumps.

## Code and LSP

| Keys | Action |
| --- | --- |
| `gd` / `gr` | Go to definition / references |
| `gI` / `gy` | Go to implementation / type definition |
| `K` | Hover docs |
| `<leader>ca` | Code action |
| `<leader>cr` | Rename symbol |
| `<leader>cf` | Format buffer (conform) |
| `]d` / `[d` | Next / previous diagnostic |
| `gcc` / `gc` | Toggle comment (line / selection) |

## Diffing two files (builtin)

No plugin involved. Use this for comparing any two files, including files from different projects or outside git.

| Command | Action |
| --- | --- |
| `nvim -d a.txt b.txt` | Open two files already in diff mode (shell) |
| `:vert diffsplit path/to/other` | Diff the current buffer against a file, side by side |
| `:windo diffthis` | Turn every window in the current tab into a diff |
| `:diffoff!` | Leave diff mode everywhere in the tab |
| `:diffupdate` | Recompute the diff after editing |

Moving and importing changes:

| Keys | Action |
| --- | --- |
| `]c` / `[c` | Next / previous change (diff mode) |
| `do` | **diff obtain** — pull the hunk under the cursor _from_ the other buffer |
| `dp` | **diff put** — push the hunk under the cursor _to_ the other buffer |
| `:diffget` / `:diffput` | Same, but works on a visual selection (`V`, then the command) |
| `zr` / `zm` | Unfold / refold the collapsed context |

Direction rule: `do` and `dp` always act on the window your cursor is in. Put the cursor in the **destination** file and use `do` to import.

Three-way merge (`:h diff-mode`): `:diffget //2` takes the left/ours side, `:diffget //3` the right/theirs side.

LazyVim already sets `diffopt` to `indent-heuristic,inline:char,linematch:40`, so lines that only changed slightly are aligned and highlighted character-by-character instead of showing as whole-block replacements. Nothing to configure.

## Git change previews (Gitsigns)

Left-click a Git marker in the gutter to preview that change inline, including old/deleted text. Moving the cursor or entering Insert mode closes the preview. Other gutter clicks keep their normal behavior.

| Keys | Action |
| --- | --- |
| `<leader>ghp` | Preview the change under the cursor inline |
| `]h` / `[h` | Next / previous change |

## Diffing with git (Diffview)

Use this when the other side is a git ref — a branch, a commit, the index — rather than a file on disk.

| Keys | Action |
| --- | --- |
| `<leader>gd` | Diffview: working tree vs `HEAD` |
| `<leader>gD` | Close Diffview |
| `<leader>gv` | File history of the current file |
| `<leader>gV` | File history of the whole repo |

Commands for anything more specific:

| Command | Action |
| --- | --- |
| `:DiffviewOpen main` | Working tree vs `main` |
| `:DiffviewOpen main..feature` | Compare two branches |
| `:DiffviewOpen HEAD~3` | Everything changed in the last 3 commits |
| `:DiffviewOpen --cached` | Staged changes only |
| `:DiffviewFileHistory %` | History of the current file, one commit per entry |
| `:DiffviewOpen` (during a merge) | Three-way conflict resolution view |

Inside the view:

| Keys | Action |
| --- | --- |
| `<Tab>` / `<S-Tab>` | Next / previous file in the changed-files panel |
| `<leader>e` / `<leader>b` | Focus / toggle the file panel |
| `g?` | Show all Diffview mappings for the current panel |
| `-` (in panel) | Stage / unstage the file under the cursor |
| `do` / `dp` | Same builtin hunk import — Diffview windows are normal diff windows |

Conflict resolution uses `diff3_mixed` layout: `<leader>co` takes ours, `<leader>ct` theirs, `<leader>cb` base, `<leader>ca` all, `dx` deletes the conflict region. `]x` / `[x` jump between conflicts.

Rule of thumb: **two files → builtin `:vert diffsplit`. Two git refs → `:DiffviewOpen`.**

## Navigation and motion

| Keys | Action |
| --- | --- |
| `s` | Flash jump (type 2 chars, then a label) |
| `S` | Flash treesitter (select by syntax node) |
| `<leader>tc` | Jump to the enclosing Treesitter context |
| `<leader>xx` | Diagnostics list (Trouble) |
| `<leader>xs` | Document symbols (Trouble) |

## Data and numbers (Dial)

| Keys | Action |
|---|---|
| `<C-a>` / `<C-x>` | Increment / decrement number, date, hex, ordinal under cursor |

Inside herdr, `ctrl+a` is the herdr prefix (`config/herdr/config.toml`), so it
never reaches Neovim or zsh directly. Press the prefix, then pick **send prefix**
from herdr's keybind menu to pass `<C-a>` through.

## Sessions and layouts

`v` / `nvim .` / `nvim path/to/project` restore a directory's layout independently of Git branch. Exiting or switching saves files' paths, splits, cursor positions and sidebar state, **not unsaved text**. A switch prompts to save, discard or cancel unsaved edits; close running terminals first. Missing files are skipped.

Bare `nvim` keeps the dashboard. Single-file launches and Start Fresh (dashboard `n`, or `nvim --cmd 'let g:workspace_fresh=1' .`) do not restore or overwrite a layout unless you explicitly restore one. New sessions live under `stdpath('state')/workspaces/sessions/`; old Persistence sessions in `stdpath('state')/sessions/` are not imported or changed.

| Keys | Action |
| --- | --- |
| `<leader>qS` | Pick a recent workspace (dashboard: `p`) |
| `<leader>ql` | Restore the last other workspace |
| `<leader>qs` | Restore this workspace's saved layout (dashboard: `s`) |
| `<leader>qd` | Stop saving this workspace until another restore |
| `<leader>uu` | Undo tree (builtin `nvim.undotree`) |
| `<leader>uz` | Toggle Zen mode |
| `<leader>uZ` / `<leader>wm` | Toggle window zoom |
| `<D-w>` | Close buffer (macOS `cmd-w` muscle memory) |

## Messages and cmdline

Handled by `noice.nvim` with LazyVim defaults: the `:` cmdline opens as a
popup at the top center, `/` and `?` search stay in the bottom line, and long
output opens in a split.

| Keys | Action |
| --- | --- |
| `<leader>snl` | Last message |
| `<leader>snh` | Message history |
| `<leader>sna` | All messages |
| `<leader>snd` | Dismiss all messages |
| `<leader>snt` | Message picker |
| `<S-Enter>` (cmdline) | Redirect cmdline output to a split |
| `<C-f>` / `<C-b>` | Scroll hover and signature docs |

## Markdown

Inline rendering is handled automatically by `render-markdown.nvim` (headings, code blocks, checkboxes, links).

There is no in-editor browser preview: `markdown-preview.nvim` was dropped (unmaintained since 2023, built a bundled Node server from a deep npm tree at install time). For browser-quality output, render the file outside Neovim.

## AI

| Keys | Action |
| --- | --- |
| Copilot | Native inline ghost text via copilot-native extra; `<Tab>` accepts |
| `:LspCopilotSignIn` | Authenticate Copilot once per host |

AI in Neovim is tab-completion only, deliberately. There is no in-editor agent
chat or diff-apply surface: `claudecode.nvim` was dropped, since agents are
driven from the shell where their own TUI is better than any embedded one.
