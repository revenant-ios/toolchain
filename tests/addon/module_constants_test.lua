import("fixtures")
import("revenant.emulator")

local ROOT = path.join(os.scriptdir(), "..", "..")

function uses(text)
    local imported = {}
    for name in text:gmatch('import%("([%w_%.]+)"') do
        if not name:startswith("core.") then
            imported[name:match("([%w_]+)$")] = true
        end
    end
    for name in text:gmatch("local ([%w_]+) = import%(") do
        imported[name] = true
    end
    local found, number = {}, 0
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        number = number + 1
        for name, constant in line:gmatch("%f[%w_]([%w_]+)%.(%u[%u%d_]+)%f[^%w_]") do
            if imported[name] then
                table.insert(found, {line = number, name = name .. "." .. constant})
            end
        end
    end
    return found
end

function failures(opt)
    local found = {}
    local sample = uses(string.format('import("core.base.socket")\nimport("revenant.emulator")\nlocal layout = import("x.device_layout", {anonymous = true})\nprint(%s.LAUNCHER, other.NAME, %s.EV_RECV)\nprint(%s.ROOT, emulator.launcher())\n',
                                      "emulator", "socket", "layout"))
    if #sample ~= 2 or sample[1].name ~= "emulator" .. ".LAUNCHER" or sample[1].line ~= 4 or sample[2].name ~= "layout" .. ".ROOT" then
        table.insert(found, "the scan does not find the constants of a sample: " .. string.serialize(sample, {strip = true, indent = false}))
    end
    for _, folder in ipairs({"includes", "modules", "packages", "plugins", "rules", "tests"}) do
        for _, file in ipairs(os.files(path.join(ROOT, folder, "**.lua"))) do
            for _, use in ipairs(uses(io.readfile(file))) do
                table.insert(found, string.format("%s:%d: %s is nil here: xmake's import gives a module's functions and not its constants",
                                                  path.relative(file, ROOT), use.line, use.name))
            end
        end
    end
    if type(emulator.launcher) ~= "function" or not emulator.launcher():endswith("/revenant-sblaunch") then
        table.insert(found, "emulator.launcher() does not name the program that launches an application")
    end
    if type(emulator.time_scale) ~= "function" or type(emulator.time_scale()) ~= "number" then
        table.insert(found, "emulator.time_scale() is not a number")
    end
    if type(emulator.registers) ~= "function" or #emulator.registers() ~= 17 then
        table.insert(found, "emulator.registers() does not name the 17 registers")
    end
    return found
end
