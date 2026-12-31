local function plugin_flags(folder)
    local flags = {}
    if #os.files(path.join(folder, "lib*.dylib")) > 0 then
        table.join2(flags, {"-plugin-path", folder})
    end
    local files = os.files(path.join(folder, "*"))
    table.sort(files)
    for _, file in ipairs(files) do
        if path.extension(file) == "" then
            table.join2(flags, {"-load-plugin-executable", file .. "#" .. path.filename(file)})
        end
    end
    if #flags == 0 then
        raise("%s is named in REVENANT_SWIFT_PLUGINS and holds neither a plugin library nor a plugin executable", folder)
    end
    return flags
end

function search_flags(target)
    local modules, plugins = {}, {}
    for _, dependency in ipairs(target:orderpkgs()) do
        local environment = dependency:envs() or {}
        for _, folder in ipairs(table.wrap(environment.REVENANT_SWIFT_MODULES)) do
            table.join2(modules, {"-I", folder})
        end
        for _, folder in ipairs(table.wrap(environment.REVENANT_SWIFT_PLUGINS)) do
            table.join2(plugins, plugin_flags(folder))
        end
    end
    return modules, plugins
end
