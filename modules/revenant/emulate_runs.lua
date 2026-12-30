local emulator = import("emulator", {rootdir = os.scriptdir(), anonymous = true})
local workspace = import("workspace", {rootdir = os.scriptdir(), anonymous = true})

function folder(name)
    local given = os.getenv("OUT_DIR")
    if given and given ~= "" then
        return given
    end
    return workspace.run(name)
end

function prepare(case, repository, files, firmware)
    local out = folder("emulate-" .. case)
    os.tryrm(out)
    os.mkdir(out)
    os.setenv("REVENANT_EMULATOR_ROOT", workspace.run("emulate", "emulator"))
    os.setenv("REVENANT_REPO", path.absolute(repository))
    for _, file in ipairs(files) do
        os.cp(file, path.join(out, path.filename(file)))
    end
    local function xmake(arguments, log, opt)
        return os.execv(os.programfile(), table.join({arguments[1], "-P", "."}, table.slice(arguments, 2)), table.join({curdir = out, stdout = log, stderr = log}, opt or {}))
    end
    xmake(table.join({"f", "-c", "-p", "iphoneos", "-a", "armv7", "-y"}, firmware and "--emulate_firmware=" .. firmware or {}), path.join(out, "configure.log"))
    xmake({"build", "-y"}, path.join(out, "build.log"))
    xmake({"emulate", "clean"}, path.join(out, "clean.log"))
    return out, xmake
end

function install(case, repository, files, firmware)
    local out, xmake = prepare(case, repository, files, firmware)
    xmake({"emulate", "install"}, path.join(out, "install.log"))
    return out, xmake
end

function images()
    return path.join(emulator.root(), "images.noindex")
end

function split(text)
    local found = {}
    for line in text:gmatch("[^\n]+") do
        table.insert(found, line)
    end
    return found
end

function lines(file)
    return split(os.isfile(file) and io.readfile(file) or "")
end

function contains(file, text)
    local content = os.isfile(file) and io.readfile(file) or ""
    return content:find(text, 1, true) ~= nil
end

function images_of(project)
    local found = {}
    for _, file in ipairs(os.files(path.join(images(), "*", "*", "image.json"))) do
        if contains(file, project) then
            table.insert(found, path.directory(file))
        end
    end
    table.sort(found)
    return found
end

function uuid(file)
    local output = try {
        function ()
            return os.iorunv("/usr/bin/otool", {"-l", file})
        end,
        catch {
            function ()
                return ""
            end
        }
    }
    local listed = split(output)
    for index, line in ipairs(listed) do
        if line:find("LC_UUID", 1, true) and listed[index + 2] then
            return listed[index + 2]:match("^%s*%S+%s+(%S+)")
        end
    end
end
