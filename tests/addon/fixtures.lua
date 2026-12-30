SYSTEM_STUB = [[--- !tapi-tbd
tbd-version: 4
targets: [ armv7-ios, arm64-ios ]
install-name: '/usr/lib/libSystem.B.dylib'
exports:
  - targets: [ armv7-ios, arm64-ios ]
    symbols: [ %s ]
...
]]

function installed_packages()
    return path.join(import("core.base.global").directory(), "packages")
end

function system_stub(symbols, installed)
    local text = SYSTEM_STUB:format(symbols or "dyld_stub_binder")
    if installed then
        text = text:gsub("/usr/lib/libSystem.B.dylib", installed)
    end
    return text
end

function run(folder, program, argv)
    return os.iorunv(program, argv, {curdir = folder})
end

function object(folder, name, source)
    io.writefile(path.join(folder, name .. ".c"), source)
    run(folder, "xcrun", {"clang", "-target", "armv7-apple-ios6.0", "-fvisibility=hidden", "-c", name .. ".c", "-o", name .. ".o"})
    return path.join(folder, name .. ".o")
end

function linker_version(ld64)
    local out, errors = os.iorunv(ld64, {"-v"})
    return ((out or "") .. (errors or "")):match("PROJECT:ld64%-(%S+)")
end

function link(folder, ld64, output, triple, source, extra)
    local linker = triple:startswith("armv7") and ld64 or "ld"
    run(folder, "xcrun", table.join({"clang", "-target", triple, "-fuse-ld=" .. linker,
                                     "-nostdlib", "-L.", "-lSystem"}, extra or {}, {"-o", output, source}))
    return path.join(folder, output)
end

function section_offset(folder, binary, segment, section)
    local listing = run(folder, "xcrun", {"otool", "-l", binary})
    for block in (listing .. "Section"):gmatch("(.-)Section") do
        if block:match("sectname%s+" .. section:gsub("_", "%%_") .. "%s") and block:match("segname%s+" .. segment:gsub("_", "%%_") .. "%s") then
            return tonumber(block:match("offset%s+(%d+)"))
        end
    end
    raise("%s has no %s,%s", binary, segment, section)
end

function slot(file, position)
    return string.unpack("<I4", io.readfile(file, {encoding = "binary"}), position + 1)
end

function edited(source, destination, position, value)
    local data = io.readfile(source, {encoding = "binary"})
    io.writefile(destination, data:sub(1, position) .. string.pack("<I4", value) .. data:sub(position + 5), {encoding = "binary"})
    return destination
end

function scratch()
    return import("revenant.workspace", {anonymous = true}).fresh("tests")
end

function published(folder, checkout)
    local origin = path.join(folder, "published")
    os.mkdir(origin)
    for _, file in ipairs(os.iorunv("git", {"-C", checkout, "ls-files", "--cached", "--others", "--exclude-standard"}):split("\n", {plain = true})) do
        if os.isfile(path.join(checkout, file)) then
            os.cp(path.join(checkout, file), path.join(origin, file))
        end
    end
    os.runv("git", {"init", "--quiet", "--initial-branch=main"}, {curdir = origin})
    os.runv("git", {"add", "--all"}, {curdir = origin})
    os.runv("git", {"-c", "user.name=tests", "-c", "user.email=tests@localhost", "-c", "commit.gpgsign=false", "commit", "--quiet", "--message", "checkout"}, {curdir = origin})
    return {GIT_CONFIG_COUNT = "1", GIT_CONFIG_KEY_0 = "url.file://" .. origin .. ".insteadOf",
            GIT_CONFIG_VALUE_0 = "https://github.com/revenant-ios/toolchain.git"}
end

function owner_loop(pidfile, name)
    os.execv("/bin/sh", {"-c", "echo $$ > \"$1\"; while kill -0 \"$2\" 2>/dev/null; do sleep 1; done", name, pidfile, tostring(os.getpid())}, {detach = true})
    for _ = 1, 100 do
        if os.isfile(pidfile) and #io.readfile(pidfile):trim() > 0 then
            break
        end
        os.sleep(100)
    end
    assert(os.isfile(pidfile), "the owner loop did not start")
    return tonumber(io.readfile(pidfile):trim())
end

function with_owner(pidfile, name, body)
    local owner = owner_loop(pidfile, name)
    local function stop()
        os.execv("/bin/kill", {tostring(owner)}, {try = true})
    end
    try
    {
        function ()
            body(owner)
        end,
        catch
        {
            function (errors)
                stop()
                raise(errors)
            end
        }
    }
    stop()
end

function filenames()
    local folder = scratch()
    local count = 0
    return function ()
        count = count + 1
        return path.join(folder, string.format("%d.tmp", count))
    end
end

function runtime_resources()
    local packages = installed_packages()
    local newest
    for _, folder in ipairs(os.dirs(path.join(packages, "s", "swift-runtime", "6.4.0", "*", "lib", "swift", "iphoneos", "Foundation.swiftmodule"))) do
        if not newest or os.mtime(folder) > os.mtime(newest) then
            newest = folder
        end
    end
    return newest and path.directory(path.directory(newest))
end

function swift_runtime()
    local newest
    for _, module in ipairs(os.dirs(path.join(installed_packages(), "s", "swift-runtime", "*", "*",
                                              "lib", "swift", "iphoneos", "Dispatch.swiftmodule"))) do
        if not newest or os.mtime(module) > os.mtime(newest) then
            newest = module
        end
    end
    return newest and path.directory(path.directory(newest))
end

function empty_repository(folder)
    local main = path.join(folder, "main")
    if not os.isdir(main) then
        os.mkdir(main)
        os.vrunv("git", {"init", "-q", main})
        os.vrunv("git", {"-C", main, "symbolic-ref", "HEAD", "refs/heads/master"})
        os.vrunv("git", {"-C", main, "-c", "user.name=revenant", "-c", "user.email=revenant@example.invalid", "commit", "-q", "--allow-empty", "-m", "empty"})
    end
    return main
end

function refusal(action)
    local errors
    try {
        action,
        catch {
            function (raised)
                errors = tostring(raised)
            end
        }
    }
    return errors
end

function build(at, envs, mode)
    os.vrunv(os.programfile(), table.join({"f", "-P", at, "-p", "iphoneos", "-a", "armv7", "-y"}, mode and {"-m", mode} or {}), {curdir = at, envs = envs})
    os.vrunv(os.programfile(), {"build", "-P", at, "-y"}, {curdir = at, envs = envs})
end
