import("fixtures")
import("core.base.process")
import("revenant.generations")

local WAITER = [[
import("revenant.generations")

function main(lockpath, ready, finish)
    io.writefile(ready .. ".started", "")
    local lock = generations.take(lockpath)
    io.writefile(ready, "")
    while not os.isfile(finish) do
        os.sleep(10)
    end
    generations.release(lock)
end
]]

local function appears(file)
    local deadline = os.mclock() + 20000
    while not os.isfile(file) and os.mclock() < deadline do
        os.sleep(10)
    end
    return os.isfile(file)
end

function failures(opt)
    local found = {}
    local root = fixtures.scratch()
    local lockpath = path.join(root, "generation.lock")
    local lock = generations.take(lockpath)
    if generations.try_take(lockpath) then
        table.insert(found, "a lock that is held cannot be taken again")
    end

    local ready, finish = path.join(root, "ready"), path.join(root, "finish")
    local script = path.join(root, "waiter.lua")
    io.writefile(script, WAITER)
    local waiter = process.openv(os.programfile(), {"l", "-P", os.projectdir(), script, lockpath, ready, finish})
    if not appears(ready .. ".started") then
        table.insert(found, "the waiting process did not start")
    end
    os.sleep(200)
    if os.isfile(ready) then
        table.insert(found, "a second process took a lock that is held")
    end
    generations.drop(lockpath, lock)
    if not appears(ready) then
        table.insert(found, "a process that waits for a lock whose file is removed must take the lock of the new file")
    end
    if generations.try_take(lockpath) then
        table.insert(found, "a process that waited through the removal of the lock's file must hold the file that now has its name")
    end
    io.writefile(finish, "")
    local _, status = waiter:wait(-1)
    waiter:close()
    if status ~= 0 then
        table.insert(found, "the waiting process failed with " .. tostring(status))
    end
    local again = generations.try_take(lockpath)
    if not again then
        table.insert(found, "a released lock can be taken")
    else
        generations.drop(lockpath, again)
    end
    os.tryrm(root)
    return found
end
