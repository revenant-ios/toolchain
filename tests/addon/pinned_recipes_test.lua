import("fixtures")

local RECIPE = [[
package("only-in-this-commit")
    set_kind("library", {headeronly = true})
    add_versions("1.0", "")
    set_sourcedir(os.scriptdir())
    on_install(function () end)
]]

function failures(opt)
    local checkout = path.absolute(path.join(os.scriptdir(), "../.."))
    local root = fixtures.scratch()
    local addon = path.join(root, "addon")
    for _, name in ipairs({"includes", "modules", "packages", "plugins", "rules", "toolchains", "xmake.lua"}) do
        os.cp(path.join(checkout, name), path.join(addon, name))
    end
    io.writefile(path.join(addon, "packages", "o", "only-in-this-commit", "xmake.lua"), RECIPE)
    local consumer = path.join(root, "consumer")
    io.writefile(path.join(consumer, "xmake.lua"), table.concat({
        "set_project(\"pinned-recipes\")",
        "function revenant_toolchain_recipes() return \"installed\" end",
        "includes(\"" .. path.join(addon, "includes", "toolchain", "xmake.lua") .. "\")",
        "add_requires(\"toolchain@only-in-this-commit 1.0\")",
        "target(\"app\")",
        "    set_kind(\"phony\")",
        ""}, "\n"))
    local log = path.join(root, "configure.log")
    local status = os.execv(os.programfile(), {"f", "-P", consumer, "-y"},
                            {try = true, stdout = log, stderr = log, curdir = consumer, envs = {XMAKE_GLOBALDIR = path.join(root, "global")}})
    if status ~= 0 then
        return {"a project that asks for the installed recipes must get those of the toolchain's own folder: " .. io.readfile(log)}
    end
    return {}
end
