import("fixtures")

local function dependency(environment)
    return {envs = function () return environment end}
end

function failures(opt)
    local found = {}
    local search = import("apple.swift_search", {rootdir = opt.modules, anonymous = true})
    local folder = path.join(fixtures.scratch(), "swift_plugins")
    local programs, libraries, empty = path.join(folder, "programs"), path.join(folder, "libraries"), path.join(folder, "empty")
    for _, file in ipairs({path.join(programs, "SecondMacros"), path.join(programs, "FirstMacros"), path.join(libraries, "libThirdMacros.dylib")}) do
        io.writefile(file, "")
    end
    os.mkdir(empty)
    local function flags(environment)
        local target = {orderpkgs = function () return {dependency(environment), dependency(nil)} end}
        local modules, plugins = search.search_flags(target)
        return table.concat(modules, " "), table.concat(plugins, " ")
    end
    local modules, plugins = flags({REVENANT_SWIFT_MODULES = folder, REVENANT_SWIFT_PLUGINS = {programs, libraries}})
    if modules ~= "-I " .. folder then
        table.insert(found, "the module folder became: " .. modules)
    end
    local expected = string.format("-load-plugin-executable %s#FirstMacros -load-plugin-executable %s#SecondMacros -plugin-path %s",
                                   path.join(programs, "FirstMacros"), path.join(programs, "SecondMacros"), libraries)
    if plugins ~= expected then
        table.insert(found, "the plugin folders became: " .. plugins .. "\nexpected: " .. expected)
    end
    if not fixtures.refusal(function () flags({REVENANT_SWIFT_PLUGINS = empty}) end) then
        table.insert(found, "a plugin folder without a plugin was accepted")
    end
    return found
end
