local addon = import("core.package.addon")
local repository = import("core.package.repository")
local data = import("data", {rootdir = os.scriptdir(), anonymous = true})

local ADDON = "toolchain"

function pinned(root, addons)
    local version = path.filename(root)
    if path.directory(root) == path.join(addons, ADDON) then
        return {__meta__ = {version = "1.0"}, [ADDON] = {version = version}}
    end
end

function repositories()
    local lines = {}
    for _, repo in ipairs(repository.repositories()) do
        local directory = path.normalize(path.absolute(repo:directory(), os.projectdir()))
        if os.isdir(directory) then
            table.insert(lines, string.format("add_repositories(\"%s .\", {rootdir = %q})", repo:name(), directory))
        end
    end
    return lines
end

-- xmake gives a project the addon versions of the xmake-addons.lock beside it, and without one the version any project
-- on the machine activated last.
function write(folder, lines)
    os.mkdir(folder)
    io.writefile(path.join(folder, "xmake.lua"), table.concat(lines, "\n") .. "\n")
    local lock = path.join(folder, "xmake-addons.lock")
    local versions = pinned(data.toolchain(), path.absolute(addon.installdir()))
    if versions then
        io.save(lock, versions)
    else
        os.tryrm(lock)
    end
end
