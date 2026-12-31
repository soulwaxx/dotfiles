-- Integration regression test; requires the installed Neovim config and plugins.
-- XDG_STATE_HOME=$(mktemp -d) nvim --headless -i NONE -c 'luafile tests/nvim-grep.lua'
vim.schedule(function()
  local dir = vim.fn.tempname()
  local ok, err = xpcall(function()
    vim.api.nvim_exec_autocmds("User", { pattern = "VeryLazy" })
    vim.fn.mkdir(dir, "p")
    dir = assert(vim.uv.fs_realpath(dir))
    vim.fn.mkdir(dir .. "/unrelated", "p")
    local path = dir .. "/sample.txt"
    local lines = {}
    for i = 1, 120 do
      lines[i] = "line " .. i
    end
    lines[80] = "target needle here"
    vim.fn.writefile(lines, path)
    local workspace = require("workspace")
    workspace.start(dir)
    local function pick(key, source, query, cwd, scope)
      vim.fn.maparg(key, "n", false, true).callback()
      assert(
        vim.wait(1000, function()
          return #Snacks.picker.get({ source = source }) > 0
        end),
        key .. " did not open " .. source
      )
      local p = Snacks.picker.get({ source = source })[1]
      assert(p:cwd() == cwd, key .. ": wrong root: " .. p:cwd())
      assert(p.title:find(scope, 1, true) and p.title:find(vim.fn.fnamemodify(cwd, ":~"), 1, true), p.title)
      if source == "grep" then
        p.input:set("", query)
      else
        p.input:set(query, "")
      end
      p:find()
      assert(
        vim.wait(2000, function()
          return not p:is_active() and p.list:count() > 0
        end),
        "no results: " .. query
      )
      return p
    end
    for _, case in ipairs({
      { name = "dashboard and explorer", dashboard = true, explorer = true, key = "<leader>/" },
      { name = "editor and explorer", explorer = true, key = "<leader>sg" },
      { name = "editor only", key = "<leader>/" },
      { name = "split from explorer", dashboard = true, explorer = true, key = "<leader>/", action = "split" },
      {
        name = "vertical split from explorer",
        dashboard = true,
        explorer = true,
        key = "<leader>/",
        action = "vsplit",
      },
      { name = "tab from explorer", dashboard = true, explorer = true, key = "<leader>/", action = "tab" },
      { name = "cancel from explorer", dashboard = true, explorer = true, key = "<leader>/", cancel = true },
    }) do
      vim.cmd("tabonly!")
      vim.cmd("only!")
      vim.cmd("enew!")
      vim.cmd.cd(dir .. "/unrelated")
      local main = vim.api.nvim_get_current_win()
      if case.dashboard then
        Snacks.dashboard.open({ buf = 0, win = main })
      end
      local explorer
      if case.explorer then
        explorer = require("sidebar")
        explorer.show(dir)
        assert(
          vim.wait(2000, function()
            local tree = explorer.tree()
            return tree and tree.tree and require("edgy").get_win(tree.winid) ~= nil
          end),
          "explorer did not open"
        )
        explorer.focus()
      end

      local origin = vim.api.nvim_get_current_win()
      local origin_buf = vim.api.nvim_get_current_buf()
      local p = pick(case.key, "grep", "needle", dir, "Workspace")
      assert(p:items()[1].pos[1] == 80, "wrong search result")
      p:action(case.cancel and "cancel" or case.action or "confirm")
      -- Allow deferred picker teardown, file opening and Snacks focus callbacks.
      vim.wait(500, function()
        return false
      end)
      if case.cancel then
        assert(vim.api.nvim_get_current_win() == origin, "cancel changed focus")
        assert(vim.api.nvim_get_current_buf() == origin_buf, "cancel changed buffer")
      else
        if not case.action then
          assert(vim.api.nvim_get_current_win() == main, case.name .. ": focus stayed in the sidebar")
        end
        assert(vim.api.nvim_buf_get_name(0) == path, case.name .. ": wrong buffer")
        assert(vim.deep_equal(vim.api.nvim_win_get_cursor(0), { 80, 7 }), case.name .. ": wrong cursor")
      end
      io.stdout:write("PASS: " .. case.name .. "\n")
      if explorer then
        vim.api.nvim_set_current_tabpage(vim.api.nvim_win_get_tabpage(main))
        explorer.close()
      end
    end

    local repo = dir .. "/repo-a"
    for _, root in ipairs({ repo, dir .. "/repo-b" }) do
      vim.fn.system({ "git", "init", "-q", root })
      assert(vim.v.shell_error == 0)
      vim.fn.writefile({ "ignored/" }, root .. "/.gitignore")
      vim.fn.writefile({ "local/" }, root .. "/.ignore")
      for _, folder in ipairs({ ".github", "ignored", "local", "node_modules", ".terraform", "src" }) do
        vim.fn.mkdir(root .. "/" .. folder, "p")
        vim.fn.writefile({ "UniqueBeacon" }, root .. "/" .. folder .. "/sampleScope.txt")
      end
    end
    vim.cmd.edit(repo .. "/src/sampleScope.txt")
    local function cancel(p)
      p:action("cancel")
      assert(vim.wait(1000, function()
        return p.closed
      end))
      vim.wait(80, function()
        return false
      end)
    end
    for _, source in ipairs({ "files", "grep" }) do
      local query = source == "files" and "sampleScope" or "UniqueBeacon"
      local p = pick(source == "files" and "<leader><space>" or "<leader>/", source, query, dir, "Workspace")
      assert(#p:items() == 4, source .. ": expected hidden and normal files from both repos: " .. #p:items())
      p:action("toggle_ignored")
      assert(
        vim.wait(2000, function()
          return not p:is_active() and #p:items() == 8
        end),
        source .. ": ignored toggle"
      )
      p:action("toggle_hidden")
      assert(
        vim.wait(2000, function()
          return not p:is_active() and #p:items() == 6
        end),
        source .. ": hidden toggle"
      )
      cancel(p)
      p = pick(source == "files" and "<leader>ff" or "<leader>sg", source, query, repo, "Repository")
      assert(#p:items() == 2, source .. ": repository scope or toggles leaked")
      p:action("toggle_cwd")
      assert(
        vim.wait(2000, function()
          return p:cwd() == dir and p.title:find("Workspace") and #p:items() == 4
        end),
        "switch to workspace"
      )
      p:action("toggle_cwd")
      assert(
        vim.wait(2000, function()
          return p:cwd() == repo and p.title:find("Repository") and #p:items() == 2
        end),
        "switch to repository"
      )
      cancel(p)
      io.stdout:write("PASS: " .. source .. " workspace, repository, hidden and ignored files\n")
    end
    local sidebar = require("sidebar")
    sidebar.show(dir .. "/repo-b")
    assert(
      vim.wait(2000, function()
        local s = sidebar.tree()
        return s and s.tree and s.tree:get_node(dir .. "/repo-b/src") and require("edgy").get_win(s.winid)
      end),
      "repo-b was not rendered"
    )
    sidebar.focus()
    require("neo-tree.ui.renderer").focus_node(sidebar.tree(), dir .. "/repo-b/src")
    assert(sidebar.tree().tree:get_node().path == dir .. "/repo-b/src", "wrong Explorer selection")
    cancel(pick("<leader>ff", "files", "sampleScope", dir .. "/repo-b", "Repository"))
    cancel(pick("g/", "grep", "UniqueBeacon", dir .. "/repo-b/src", "Folder"))
    cancel(pick("<leader>/", "grep", "UniqueBeacon", dir, "Workspace"))
    vim.api.nvim_set_current_win(require("sidebar.editors").win())
    vim.cmd("normal! G")
    assert(vim.api.nvim_buf_get_name(require("sidebar.editors").selected()) == repo .. "/src/sampleScope.txt")
    cancel(pick("<leader>sg", "grep", "UniqueBeacon", repo, "Repository"))
    assert(sidebar.tree().path == dir .. "/repo-b" and vim.fn.getcwd() == dir .. "/unrelated")
    sidebar.close()
    io.stdout:write("PASS: Explorer selection, folder grep and independent workspace root\n")
  end, debug.traceback)
  vim.cmd.cd(vim.fn.expand("~"))
  vim.fn.delete(dir, "rf")
  if not ok then
    io.stderr:write(err .. "\n")
    vim.cmd("cquit 1")
  else
    vim.cmd("qa!")
  end
end)
