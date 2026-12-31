import("fixtures")

local RECIPE = [[
package("probe")
    set_kind("library")
    set_sourcedir(path.join(os.scriptdir(), "..", "..", "..", "..", "source"))
    add_deps("cmake 4.0.3", "ninja v1.12.1", {kind = "binary"})
    on_install(function (package)
        local cmake = import("apple.cmake", {rootdir = "%s", anonymous = true})
        for _, name in ipairs({"cmake", "ninja"}) do
            io.writefile(path.join("%s", name .. ".version"), os.iorunv(cmake.build_tool(package, name).program, {"--version"}))
        end
    end)
]]

function failures(opt)
    local found = {}
    local cmake = import("apple.cmake", {rootdir = opt.modules, anonymous = true})
    local message
    try {
        function ()
            cmake.build_tool({name = function () return "fixture" end, dep = function () end}, "cmake")
        end,
        catch {function (errors) message = tostring(errors) end}
    }
    if not (message and message:find("does not declare it", 1, true)) then
        table.insert(found, "the CMake bridge accepts a package that does not declare cmake: " .. tostring(message))
    end

    local gyb = import("apple.gyb", {rootdir = opt.modules, anonymous = true})
    local folder = fixtures.scratch()
    local recipe = path.join(folder, "repository", "packages", "p", "probe", "xmake.lua")
    local machine = path.join(folder, "machine")
    os.mkdir(path.directory(recipe))
    os.mkdir(path.join(folder, "source"))
    for name, version in pairs({cmake = "cmake version 4.0.3", ninja = "1.12.1"}) do
        io.writefile(path.join(machine, name), "#!/bin/sh\necho '" .. version .. "'\n")
        os.runv("chmod", {"755", path.join(machine, name)})
    end
    local python = path.join(folder, "interpreter")
    io.writefile(path.join(python, "python3"), "#!/bin/sh\necho 'Python 3.0.0'\n")
    os.runv("chmod", {"755", path.join(python, "python3")})
    local search = os.getenv("PATH")
    os.setenv("PATH", python .. path.envsep() .. search)
    local chosen = gyb.python()
    os.setenv("PATH", search)
    if chosen ~= "/usr/bin/python3" then
        table.insert(found, "gyb runs the python3 that PATH names first and not the one of Apple's developer tools: " .. chosen)
    end
    io.writefile(recipe, string.format(RECIPE, opt.modules, folder))
    io.writefile(path.join(folder, "xmake.lua"), table.concat({
        "set_project(\"build-tools\")",
        "set_xmakever(\"3.1.3\")",
        "add_repositories(\"toolchain " .. opt.toolchain .. "\")",
        "add_moduledirs(\"" .. path.join(opt.toolchain, "modules") .. "\")",
        "add_repositories(\"probe repository\")",
        "includes(\"" .. path.join(opt.toolchain, "includes", "apple-ios", "xmake.lua") .. "\")",
        "add_requires(\"probe\")"
    }, "\n") .. "\n")
    local log = path.join(folder, "install.log")
    local status = os.execv(os.programfile(), {"require", "-P", folder, "-y", "-v", "probe"},
                            {try = true, stdout = log, stderr = log, curdir = folder,
                             envs = {PATH = machine .. path.envsep() .. os.getenv("PATH")}})
    for name, version in pairs({cmake = "cmake version 4.5.1", ninja = "1.13.2"}) do
        local file = path.join(folder, name .. ".version")
        local built = os.isfile(file) and io.readfile(file):match("[^\n]+") or nil
        if built ~= version then
            table.insert(found, string.format("a package that asks for another %s, on a machine that has that one, builds with %s and not with %s (exit %s):\n%s",
                                              name, tostring(built), version, tostring(status), io.readfile(log) or ""))
        end
    end
    os.tryrm(folder)
    return found
end
