import("fixtures")

function failures(opt)
    local found = {}
    local folder = fixtures.scratch()
    local script = path.join(folder, "load.lua")
    io.writefile(script, table.concat({
        'import("revenant.apple.lowered", {anonymous = true})',
        'import("revenant.apple.runtime_reads", {anonymous = true})',
        'print("LOADED")',
        ""}, "\n"))
    local log = path.join(folder, "load.log")
    local ran = os.execv(os.programfile(), {"l", "-P", opt.toolchain, script},
                         {try = true, stdout = log, stderr = log, curdir = folder})
    local text = io.readfile(log) or ""
    if ran ~= 0 or not text:find("LOADED", 1, true) then
        table.insert(found, "the lowering modules must load from the toolchain for a package's install: " .. text)
    end
    os.tryrm(folder)
    return found
end
