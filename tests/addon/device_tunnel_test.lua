import("fixtures")
import("core.base.process")
import("revenant.device")

local UDID = "00000000-0000000000000000"

local function free_port()
    return os.iorunv("/usr/bin/python3", {"-I", "-c", "import socket; s = socket.socket(); s.bind(('127.0.0.1', 0)); print(s.getsockname()[1])"}):trim()
end

local function tool(folder, name, body)
    local file = path.join(folder, name)
    io.writefile(file, "#!/bin/sh\n" .. body)
    os.runv("chmod", {"755", file})
    return file
end

local function reachable(port)
    return (os.execv("nc", {"-z", "-G", "2", "127.0.0.1", port}, {try = true, stdout = os.nuldev(), stderr = os.nuldev()})) == 0
end

local function alive(pid)
    return (os.execv("/bin/kill", {"-0", pid}, {try = true, stdout = os.nuldev(), stderr = os.nuldev()})) == 0
end

local function started(program, argv, pidfile)
    local running = process.openv(program, argv, {})
    while not os.isfile(pidfile) or io.readfile(pidfile):trim() == "" do
        assert(running:wait(50) == 0, "%s ended before it wrote its pid", program)
    end
    return running, io.readfile(pidfile):trim()
end

local function check(found, folder)
    local pidfile = path.join(folder, "pid")
    local slow = tool(folder, "iproxy", "echo $$ > " .. pidfile .. "\nsleep 4\nexec nc -lk 127.0.0.1 \"$1\"\n")
    local port = free_port()
    device.tunnel({host = "127.0.0.1", port = port, udid = UDID}, slow)
    if not reachable(port) then
        table.insert(found, "a tunnel is ready when its port answers, not after a fixed time")
    end
    os.execv("/bin/kill", {io.readfile(pidfile):trim()}, {try = true})

    local broken = tool(folder, "iproxy", "echo no such phone >&2\nexit 3\n")
    local errors = fixtures.refusal(function () device.tunnel({host = "127.0.0.1", port = free_port(), udid = UDID}, broken) end)
    if not errors or not tostring(errors):find("no such phone", 1, true) then
        table.insert(found, "a tunnel that does not start is an error with the program's own words: " .. tostring(errors))
    end

    port = free_port()
    os.rm(pidfile)
    local idle = tool(folder, "iproxy", "echo $$ > " .. pidfile .. "\nwhile :; do sleep 1; done\n")
    local stranger, pid = started(idle, {port, "22", "-u", UDID}, pidfile)
    local serving = tool(folder, "iproxy", "echo $$ > " .. pidfile .. "\nexec nc -lk 127.0.0.1 \"$1\"\n")
    device.tunnel({host = "127.0.0.1", port = port, udid = UDID}, serving)
    if not alive(pid) then
        table.insert(found, "a tunnel another run started is not this run's to stop")
    end
    stranger:kill()
    stranger:wait(-1)
    stranger:close()
    os.execv("/bin/kill", {io.readfile(pidfile):trim()}, {try = true})

    os.rm(pidfile)
    local reader = tool(folder, "idevicesyslog", "echo $$ > " .. pidfile .. "\nexec sleep 30\n")
    local before = os.mclock()
    device.log({udid = UDID}, 1, "", reader)
    if os.mclock() - before > 10000 or alive(io.readfile(pidfile):trim()) then
        table.insert(found, "reading the log ends with its time and leaves no reader")
    end

    local unplugged = tool(folder, "idevicesyslog", "exit 1\n")
    if not fixtures.refusal(function () device.log({udid = UDID}, 60, "", unplugged) end) then
        table.insert(found, "a log reader that fails is an error")
    end
end

function failures()
    local found = {}
    local folder = fixtures.scratch()
    check(found, folder)
    os.tryrm(folder)
    return found
end
