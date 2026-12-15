local dotfiles = require("dotfiles")

-- Keep the session layout, not automatically restarted programs.
rex.set("resume.defaults", false)

rex.bind("cmd+t", "client.tab.new")
rex.bind("cmd+n", "client.window.new")
rex.bind("cmd+shift+r", "client.config.reload")

-- Client preferences aren't Lua settings. Apply these only on request,
-- so local changes are not reset when Rex loads the config.
rex.action {
  name = "apply_dotfiles_appearance",
  title = "Apply dotfiles appearance",
  run = function()
    rex.client.queue("client.theme.import", { path = dotfiles.theme_path })
    rex.client.queue("client.setting.terminal.typography.font", { value = dotfiles.font })
    rex.client.queue("client.setting.terminal.typography.size", { value = 13.5 })
    rex.client.queue("client.setting.terminal.cursor.style", { value = "block" })
    rex.client.queue("client.setting.terminal.cursor.blink", { value = "off" })
    rex.client.queue("client.setting.interface.pane_padding.horizontal", { value = 12 })
    rex.client.queue("client.setting.interface.pane_padding.vertical", { value = 12 })
    rex.client.queue("client.setting.terminal.colors.display_p3", { value = true })
    rex.client.queue("client.setting.terminal.keyboard.option", { value = "left_sends_alt" })
  end,
}
