import("fixtures")

local OWN, ACTIVE = "aaaaaaaa", "bbbbbbbb"

local function installed(home, version, modules)
    local folder = path.join(home, ".xmake", "addons", "toolchain", version)
    local target = path.join(folder, "modules", "revenant")
    os.mkdir(target)
    for _, name in ipairs({"nested_project.lua", "data.lua"}) do
        os.cp(path.join(modules, name), target)
    end
    io.writefile(path.join(target, "which.lua"), "function version() return \"" .. version .. "\" end\n")
    return {version = version, payloads = {"modules"}, plugins = {}, templates = {}}, target
end

function failures(opt)
    local found = {}
    local folder = path.absolute(fixtures.scratch())
    local own, writer = installed(folder, OWN, opt.modules)
    local active = installed(folder, ACTIVE, opt.modules)
    io.save(path.join(folder, ".xmake", "addons", "addons.conf"),
            {toolchain = {active = ACTIVE, versions = {[OWN] = own, [ACTIVE] = active}}})
    local project, log = path.join(folder, "nested"), path.join(folder, "log")
    local script = path.join(folder, "write.lua")
    io.writefile(script, string.format([[
function main()
    import("nested_project", {rootdir = %q, anonymous = true}).write(%q, {
        'target("which")',
        '    set_kind("phony")',
        '    on_load(function ()',
        '        print("the nested project uses " .. import("@addon.toolchain.revenant.which", {anonymous = true}).version())',
        '    end)'})
end
]], writer, project))
    local envs = {XMAKE_GLOBALDIR = folder}
    for _, arguments in ipairs({{"l", script}, {"f", "-P", project, "-y"}}) do
        local ran = os.execv(os.programfile(), arguments, {try = true, stdout = log, stderr = log, curdir = folder, envs = envs})
        if ran ~= 0 then
            table.insert(found, "the nested project of an installed toolchain does not configure: " .. (io.readfile(log) or ""))
            os.tryrm(folder)
            return found
        end
    end
    local text = io.readfile(log)
    if not text:find("the nested project uses " .. OWN, 1, true) then
        table.insert(found, "a nested project must use the toolchain that wrote it, " .. OWN .. ", and not the one another project activated last: " .. text)
    end
    os.tryrm(folder)
    return found
end
