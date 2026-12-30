import("fixtures")

local LISTING = [[
import("core.project.config")
import("revenant.apple.firmware")

function main()
    config.load()
    for _, release in ipairs({"6.0", "6.1", "6.1.3"}) do
        print("REQUIRED " .. release .. " " .. (firmware.required("armv7", release):requirestr():match("%s(%S+)$")))
    end
    local package, version = firmware.emulated()
    print("EMULATED " .. version .. " " .. package:name())
end
]]

local CASES = {
    {chosen = "6.1.3+iPhone4.1", emulated = "6.1.3+iPhone4.1 iphoneos-firmware-armv7-6.1.3"},
    {chosen = "6.0+iPhone5.1", emulated = "6.0+iPhone5.1 iphoneos-firmware-armv7s-6.0"},
    {emulated = "6.0+iPod4.1 iphoneos-firmware-armv7-6.0"}
}

function failures(opt)
    local found = {}
    local repository = path.absolute(path.join(os.scriptdir(), "../.."))
    local root = fixtures.scratch()
    for index, case in ipairs(CASES) do
        local folder = path.join(root, tostring(index))
        os.mkdir(folder)
        io.writefile(path.join(folder, "xmake.lua"), table.concat({
            "add_repositories(\"toolchain " .. repository .. "\")",
            "includes(\"" .. repository .. "\")",
            "set_config(\"apple_minimum\", \"6.0\")",
            "includes(\"" .. path.join(repository, "includes", "apple-ios") .. "\")",
            "includes(\"" .. path.join(repository, "includes", "emulate") .. "\")",
            "require_firmware(\"armv7\", \"6.0\")",
            "require_firmware(\"armv7\", \"6.1\")",
            "require_firmware(\"armv7\", \"6.1.3\")",
            ""}, "\n"))
        local listing = path.join(folder, "listing.lua")
        io.writefile(listing, LISTING)
        local log = path.join(folder, "configure.log")
        local envs = {XMAKE_CONFIGDIR = path.join(folder, "configdir")}
        local argv = {"f", "-P", folder, "-p", "iphoneos", "-a", "armv7", "-m", "release", "-y", "--require=n"}
        if case.chosen then
            table.insert(argv, "--emulate_firmware=" .. case.chosen)
        end
        local status = os.execv(os.programfile(), argv,
                                {try = true, stdout = log, stderr = log, curdir = folder, envs = envs})
        if status ~= 0 then
            table.insert(found, "a project that emulates must configure without installing, but xmake f exited with " .. tostring(status) .. ": " .. io.readfile(log))
        else
            local output = os.iorunv(os.programfile(), {"l", "-P", folder, listing}, {curdir = folder, envs = envs})
            local versions = {}
            for release, version in output:gmatch("REQUIRED (%S+) (%S+)") do
                versions[release] = version
            end
            for release, version in pairs({["6.0"] = "6.0+iPod4.1", ["6.1"] = "6.1.3+iPhone4.1", ["6.1.3"] = "6.1.3+iPhone4.1"}) do
                if versions[release] ~= version then
                    table.insert(found, string.format("the firmware required for armv7 and iOS %s must be %s whichever one is emulated, and it is %s", release, version, tostring(versions[release])))
                end
            end
            local emulated = output:match("EMULATED ([^\n]+)")
            if emulated ~= case.emulated then
                table.insert(found, string.format("the emulated firmware must be %s, and it is %s", case.emulated, tostring(emulated)))
            end
        end
    end
    os.tryrm(root)
    return found
end
