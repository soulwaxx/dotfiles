-- Keep the session layout, not automatically restarted programs.
rex.set("resume.defaults", false)

rex.bind("cmd+t", "client.tab.new")
rex.bind("cmd+n", "client.window.new")
rex.bind("cmd+shift+r", "client.config.reload")
