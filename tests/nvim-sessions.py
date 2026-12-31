"""Run with python3 tests/nvim-sessions.py; uses installed Neovim, plugins and isolated state."""

import fcntl
import json
import os
from pathlib import Path
import pty
import select
import signal
import struct
import tempfile
import termios
import time


# A real UI matters: headless tools and `nvim file` must not own a session.
DRIVER = r'''
local a, f = vim.api, vim.fn
local base = vim.env.CASE_DIR
local sidebar = require('sidebar')
local sessions = require('workspace_sessions')
local function snapshot()
  local files = {}
  for _, b in ipairs(f.getbufinfo({buflisted=1})) do
    if b.name ~= '' and vim.bo[b.bufnr].buftype == '' then table.insert(files, b.name) end
  end
  local tree = sidebar.tree()
  local result = {
    root = require('workspace').root(), files = files, visible = tree ~= nil,
    windows = #a.nvim_tabpage_list_wins(0), ft = vim.bo.filetype,
    file = a.nvim_buf_get_name(0), cursor = a.nvim_win_get_cursor(0), dirty = vim.bo.modified,
    expanded = tree and tree.tree and require('neo-tree.ui.renderer').get_expanded_nodes(tree.tree) or {},
  }
  f.writefile({vim.json.encode(result)}, base..'/report')
  vim.cmd('qa!')
end
vim.defer_fn(function()
  local mode = vim.env.CASE_MODE
  if mode == 'seed' then
    vim.cmd.edit(base..'/first repo/src/a.txt')
    vim.cmd.vsplit(base..'/first repo/src/b.txt')
    vim.cmd.badd(base..'/first repo/src/c.txt')
    a.nvim_win_set_cursor(0, {5,2})
  elseif mode == 'hidden' then
    vim.cmd.edit(base..'/second/src/d.txt')
    sidebar.close()
  elseif mode == 'picker' then
    sessions.recent()
    vim.defer_fn(function() Snacks.picker.get()[1]:action('confirm') end, 150)
  elseif mode == 'last' then
    sessions.recent(true)
  elseif mode == 'explicit' then
    sessions.restore(base..'/first repo')
  elseif mode == 'cancel' or mode == 'failure' or mode == 'save' or mode == 'discard' then
    a.nvim_buf_set_lines(0,0,1,false,{mode})
    local confirm = f.confirm
    f.confirm = function() return ({cancel=3,discard=2})[mode] or 1 end
    if mode == 'failure' then
      a.nvim_create_autocmd('BufWritePre',{once=true,buffer=0,callback=function() error('blocked save') end})
    end
    sessions.restore(base..'/second')
    f.confirm = confirm
  end
  vim.defer_fn(snapshot, 550)
end, 650)
'''


def run(root, mode, *args, cwd=None):
    report = root / 'report'
    report.unlink(missing_ok=True)
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(cwd or root)
        os.environ.pop('NVIM', None)
        os.environ.update(TERM='xterm-256color', CASE_DIR=str(root), CASE_MODE=mode,
                          XDG_STATE_HOME=str(root / 'state'))
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack('HHHH', 32, 132, 0, 0))
        os.execvp('nvim', ['nvim', '-n', '-i', 'NONE', '-c', 'luafile ' + str(root / 'driver.lua'), *args])
    deadline = time.monotonic() + 10
    output = bytearray()
    try:
        while True:
            if not select.select([fd], [], [], max(0, deadline - time.monotonic()))[0]:
                os.kill(pid, signal.SIGKILL)
                raise AssertionError((mode, output[-500:]))
            try:
                chunk = os.read(fd, 65536)
            except OSError:
                break
            if not chunk:
                break
            output.extend(chunk)
    finally:
        os.close(fd)
        _, status = os.waitpid(pid, 0)
    assert status == 0 and report.exists(), (mode, output[-500:])
    return json.loads(report.read_text())


def test(root):
    (root / 'driver.lua').write_text(DRIVER)
    first, second = root / 'first repo', root / 'second'
    for folder, names in [(first, 'abc'), (second, 'd')]:
        (folder / 'src').mkdir(parents=True)
        for name in names:
            (folder / 'src' / (name + '.txt')).write_text('sample\n' * 12)
    b = first / 'src/b.txt'
    seed = run(root, 'seed', first.name)
    restored = run(root, 'restore', first.name)
    assert restored['visible'] and restored['windows'] == 4, restored
    assert restored['cursor'] == [5, 2] and restored['file'] == str(b), restored
    assert len(seed['files']) == 3 and set(seed['files']) == set(restored['files']), restored
    assert str(first / 'src') in restored['expanded'], restored
    print('PASS: directory with spaces, active file, cursor, splits and expanded tree')
    run(root, 'hidden', second.name)
    hidden = run(root, 'restore', second.name)
    assert not hidden['visible'] and hidden['file'] == str(second / 'src/d.txt'), hidden
    sessions = root / 'state/nvim/workspaces/sessions'
    def contents():
        return {p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in sessions.iterdir()}
    before = contents()
    assert len(before) == 4, before.keys()
    assert run(root, 'bare', cwd=first)['ft'] == 'snacks_dashboard'
    assert run(root, 'fresh', '--cmd', 'let g:workspace_fresh=1', '.', cwd=first)['files'] == []
    assert run(root, 'file', 'src/b.txt', cwd=first)['files'] == [str(b)]
    assert contents() == before
    assert run(root, 'restore', '.', cwd=first)['file'] == str(b)
    print('PASS: hidden sidebar, dashboard, start fresh and single-file isolation')
    for mode in ('cancel', 'failure'):
        result = run(root, mode, first.name)
        assert result['dirty'] and result['root'] == str(first) and result['file'] == str(b), result
    assert b.read_text().startswith('sample')
    assert run(root, 'discard', first.name)['root'] == str(second)
    assert b.read_text().startswith('sample')
    assert run(root, 'save', first.name)['root'] == str(second)
    assert b.read_text().startswith('save')
    print('PASS: cancel, failed save, discard and save before switching')
    (first / 'src/c.txt').unlink()
    result = run(root, 'picker', second.name)
    assert result['root'] == str(first) and len(result['files']) == 2, result
    assert run(root, 'last', first.name)['root'] == str(second)
    assert run(root, 'explicit', str(second / 'src/d.txt'))['root'] == str(first)
    print('PASS: recent picker, missing files, last and explicit restore')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as work:
        test(Path(work).resolve())
