task("device")
    set_category("plugin")
    on_run("main")
    set_menu {
        usage = "xmake device [options] install|uninstall|check|runtimes|log|run|where|list [arguments]",
        description = "Reach the phone device.env (or device.NAME.env) names: install or remove the packages, check that an .ipa launches, check which Swift runtime the installed packages link, read its log or run a command.",
        options = {
            {"d", "device", "kv", nil, "Pick device.NAME.env; REVENANT_DEVICE=NAME does it for the whole shell."},
            {"s", "seconds", "kv", "15", "How long log reads, how long run may take, or how long check has the application live."},
            {"n", "launches", "kv", "1", "With check: how many times the application is launched."},
            {nil, "keep", "k", nil, "With uninstall: remove only the packages named, and leave the shared runtime packages no program needs any more."},
            {},
            {nil, "action", "v", nil, "install, uninstall, check, runtimes, log, run, where or list."},
            {nil, "arguments", "vs", nil, "The command run executes, the text log filters on, or the .ipa check installs."}
        }
    }
