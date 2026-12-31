import("device")
import("byteorder")
import("apple.bundle")

local LIBRARY = "/private/var/mobile/Library"
local CRASHES = LIBRARY .. "/Logs/CrashReporter"

local function lines(text)
    local found = {}
    for line in (text or ""):gmatch("[^\n]+") do
        table.insert(found, line)
    end
    return found
end

function unpacked(ipa, folder)
    if not os.isfile(ipa) or not ipa:lower():endswith(".ipa") then
        raise("%s is not an .ipa file", ipa)
    end
    os.runv("/usr/bin/ditto", {"-x", "-k", ipa, folder})
    local apps = os.dirs(path.join(folder, "Payload", "*.app"))
    if #apps ~= 1 then
        raise("%s holds %d applications in Payload, and an .ipa holds one", ipa, #apps)
    end
    local app = {path = apps[1], name = path.filename(apps[1])}
    local info = bundle.read_plist(path.join(app.path, "Info.plist"))
    app.identifier, app.executable = info.CFBundleIdentifier, info.CFBundleExecutable
    if not app.name:match("^[%w%._%-]+%.app$") or not tostring(app.identifier):match("^[%w%.%-]+$") or not tostring(app.executable):match("^[%w%._%-]+$") then
        raise("%s: the application's folder, CFBundleIdentifier and CFBundleExecutable must be plain names, and they are %s, %s and %s",
              ipa, app.name, tostring(app.identifier), tostring(app.executable))
    end
    return app
end

function running_pid(listing, identifier)
    for _, line in ipairs(lines(listing)) do
        local pid, label = line:match("^(%S+)%s+%S+%s+UIKitApplication:([^%[]+)%[")
        if label == identifier then
            return tonumber(pid)
        end
    end
end

function crash_reports(listing, executable)
    local found = {}
    for _, line in ipairs(lines(listing)) do
        local name = path.filename(line)
        if name:sub(1, #executable + 1) == executable .. "_" or name:sub(1, #executable + 1) == executable .. "-"
           or name:find("LatestCrash-" .. executable .. ".plist", 1, true) == 1 then
            table.insert(found, name)
        end
    end
    byteorder.sort(found)
    return found
end

function added(before, after)
    local known = {}
    for _, line in ipairs(lines(before)) do
        known[line] = true
    end
    local found = {}
    for _, line in ipairs(lines(after)) do
        if not known[line] then
            table.insert(found, line)
        end
    end
    return found
end

local function answer(settings, command)
    return (device.run(settings, command .. "; true", {capture = true}))
end

local function data_of(settings, identifier)
    return answer(settings, string.format("find %s -name '*%s*' 2>/dev/null", LIBRARY, identifier))
end

local function crashes(settings)
    return answer(settings, "ls " .. CRASHES)
end

local function pid_of(settings, identifier)
    return running_pid(answer(settings, "launchctl list"), identifier)
end

local function stop(settings, identifier)
    for _ = 1, 20 do
        local pid = pid_of(settings, identifier)
        if not pid then
            return
        end
        answer(settings, "kill -9 " .. pid)
        os.sleep(500)
    end
    raise("%s still runs on the phone after it was killed", identifier)
end

local function refuse_installed(settings, app)
    local held = answer(settings, string.format("[ -e /Applications/%s ] && echo /Applications/%s; grep -lF %s /Applications/*.app/Info.plist /private/var/mobile/Applications/*/*.app/Info.plist 2>/dev/null",
                                                app.name, app.name, app.identifier))
    if held:trim() ~= "" then
        raise("the phone already has %s or an application that names %s, and the check removes what it installs: %s", app.name, app.identifier, held:trim():gsub("\n", ", "))
    end
end

local function launch(settings, app, launcher, folder, seconds)
    local command = string.format("%s --wait 30 --stdout %s/stdout --stderr %s/stderr %s 2>&1", launcher, folder, folder, app.identifier)
    local said = answer(settings, command .. "; echo status=$?")
    if tonumber(said:match("status=(%d+)%s*$")) ~= 0 then
        return "it was not launched: " .. said:trim()
    end
    local pid = pid_of(settings, app.identifier)
    if not pid then
        return "it ended right after the launch"
    end
    os.sleep(seconds * 1000)
    local now = pid_of(settings, app.identifier)
    if now ~= pid then
        return string.format("it did not live for %d seconds", seconds)
    end
end

local function remove(settings, app, before)
    stop(settings, app.identifier)
    device.run(settings, "rm -rf /Applications/" .. app.name)
    device.run(settings, "su mobile -c uicache")
    for _, file in ipairs(added(before.data, data_of(settings, app.identifier))) do
        if file:startswith(LIBRARY .. "/") and not file:find("'", 1, true) then
            device.run(settings, "rm -rf '" .. file .. "'")
        end
    end
    for _, name in ipairs(crash_reports(table.concat(added(before.crashes, crashes(settings)), "\n"), app.executable)) do
        device.run(settings, "rm -f " .. CRASHES .. "/" .. name)
    end
    local left = added(before.data, data_of(settings, app.identifier))
    if #left > 0 then
        raise("the check left these files on the phone: %s", table.concat(left, ", "))
    end
end

function main(settings, ipa, opt)
    local work = os.tmpfile() .. ".ipa.d"
    os.mkdir(work)
    local app = unpacked(ipa, work)
    refuse_installed(settings, app)
    local before = {data = data_of(settings, app.identifier), crashes = crashes(settings)}
    local problems = {}
    device.with_scratch(settings, "check", function (folder)
        local launcher = folder .. "/launcher"
        device.copy(settings, opt.launcher, launcher)
        device.run(settings, "chmod 755 " .. launcher .. " && chmod 777 " .. folder)
        local failure
        try {
            function ()
                device.install_app(settings, app.path)
                device.run(settings, "su mobile -c uicache")
                for number = 1, opt.launches do
                    local problem = launch(settings, app, launcher, folder, opt.seconds)
                    if problem then
                        table.insert(problems, string.format("launch %d of %d: %s", number, opt.launches, problem))
                    end
                    stop(settings, app.identifier)
                end
                os.sleep(2000)
                for _, name in ipairs(crash_reports(table.concat(added(before.crashes, crashes(settings)), "\n"), app.executable)) do
                    local kept = path.join(opt.reports, name)
                    os.mkdir(opt.reports)
                    device.fetch(settings, CRASHES .. "/" .. name, kept)
                    table.insert(problems, "the phone recorded a crash report: " .. kept)
                end
            end,
            catch {function (errors) failure = errors end}
        }
        remove(settings, app, before)
        if failure then
            raise("%s", tostring(failure))
        end
    end)
    os.rm(work)
    return problems, app
end
