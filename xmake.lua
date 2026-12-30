add_moduledirs(path.join(os.scriptdir(), "modules"))
add_plugindirs(path.join(os.scriptdir(), "plugins"))
includes("rules/swift/compile.lua")
namespace("revenant", function ()
    includes(path.join(os.scriptdir(), "toolchains", "*", "xmake.lua"), path.join(os.scriptdir(), "rules", "*", "xmake.lua"))
end)

if os.projectdir() == os.scriptdir() then
    set_project("revenant-toolchain")
    set_xmakever("3.1.3")
    add_rules("mode.release", "mode.debug")
    set_defaultmode("release")
    option("tests", {type = "string", default = "host", values = {"host", "device"}, showmenu = true,
                     description = "Which tests are declared: host, the default, is what a host can run once the packages are installed; device adds the tests that need a device, an emulator image or firmware."})
    set_config("apple_minimum", "6.0")
    add_repositories("toolchain " .. os.scriptdir())
    includes("tests/suites.lua")
    includes("tests")
end
