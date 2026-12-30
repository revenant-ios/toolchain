import("fixtures")

local ORIGIN = "https://github.com/revenant-ios/toolchain.git"

local PREAMBLE = [[
function main(modules)
    local wrapper = import("revenant.apple.wrapper", {rootdir = modules, anonymous = true})
    local toolchain = {config = function (_, key) return key == "deployment" and "6.0" or nil end}
    local package = {name = function () return "fixture" end, toolchains = function () return {toolchain} end, config = function () end}
    for _, line in ipairs(wrapper.preamble(package)) do
        print(line)
    end
end
]]

local function configure(folder, globaldir)
    local log = path.join(folder, "configure.log")
    local status = os.execv(os.programfile(), {"f", "-P", folder, "-y"},
                            {try = true, stdout = log, stderr = log, curdir = folder, envs = {XMAKE_GLOBALDIR = globaldir}})
    return status, log
end

local function toolchain_entries(lockfile)
    local found = {}
    for platform, packages in pairs(io.load(lockfile)) do
        if platform ~= "__meta__" then
            for key, package in pairs(packages) do
                if key:startswith("toolchain@") then
                    table.insert(found, {key = key, repo = package.repo})
                end
            end
        end
    end
    return found
end

function failures(opt)
    local found = {}
    local checkout = path.absolute(path.join(os.scriptdir(), "../.."))
    local root = fixtures.scratch()
    local consumer = path.join(root, "consumer")
    local reproduced = path.join(root, "reproduced")
    os.mkdir(consumer)
    os.mkdir(reproduced)
    io.writefile(path.join(consumer, "xmake.lua"), table.concat({
        "set_project(\"repository-lock\")",
        "set_xmakever(\"3.1.3\")",
        "set_policy(\"package.requires_lock\", true)",
        "includes(\"" .. path.join(checkout, "includes", "toolchain", "xmake.lua") .. "\")",
        "add_requires(\"toolchain@apple-support 2026.08.21\")",
        "target(\"app\")",
        "    set_kind(\"phony\")",
        ""}, "\n"))

    local status, log = configure(consumer, path.join(root, "global"))
    if status ~= 0 then
        table.insert(found, "the consumer must configure from the toolchain entry, but xmake f exited with " .. tostring(status) .. ": " .. io.readfile(log))
        return found
    end

    local lockfile = path.join(consumer, "xmake-requires.lock")
    local text = io.readfile(lockfile)
    for _, folder in ipairs({root, checkout}) do
        if text:find(folder, 1, true) then
            table.insert(found, "the requires lock must hold no path of this machine, but it holds " .. folder)
        end
    end
    local entries = toolchain_entries(lockfile)
    if #entries == 0 then
        table.insert(found, "the requires lock must record the toolchain@ packages, and it records none")
    end
    for _, entry in ipairs(entries) do
        if entry.repo.url ~= ORIGIN then
            table.insert(found, entry.key .. " must be locked by the url " .. ORIGIN .. ", and it is locked by " .. tostring(entry.repo.url))
        end
        if entry.repo.branch ~= "main" then
            table.insert(found, entry.key .. " must be locked on branch main, and it is locked on " .. tostring(entry.repo.branch))
        end
        local commit = entry.repo.commit or ""
        if #commit ~= 40 or not commit:match("^%x+$") then
            table.insert(found, entry.key .. " must be locked by a full commit, and it is locked by " .. tostring(entry.repo.commit))
        end
    end

    local probe = path.join(consumer, "preamble.lua")
    io.writefile(probe, PREAMBLE)
    local preamble = os.iorunv(os.programfile(), {"l", "-P", consumer, probe, path.join(checkout, "modules")},
                               {curdir = consumer, envs = {XMAKE_GLOBALDIR = path.join(root, "global")}})
    local nested = preamble:match('add_repositories%("toolchain %.", {rootdir = "([^"]+)"}%)')
    if not nested or not os.isfile(path.join(nested, "packages", "c", "cctools-strip", "xmake.lua")) then
        table.insert(found, "a nested project must get the toolchain repository its parent registers by url, as the folder it is cloned into: " .. preamble)
    end

    os.cp(lockfile, path.join(reproduced, "xmake-requires.lock"))
    io.writefile(path.join(reproduced, "xmake.lua"), io.readfile(path.join(consumer, "xmake.lua")))
    local again, relog = configure(reproduced, path.join(root, "global-fresh"))
    if again ~= 0 then
        table.insert(found, "a second fresh global dir must configure from the copied lock, but xmake f exited with " .. tostring(again) .. ": " .. io.readfile(relog))
    elseif io.readfile(path.join(reproduced, "xmake-requires.lock")) ~= text then
        table.insert(found, "a second fresh global dir must reproduce the lock, but it rewrote it")
    end
    return found
end
