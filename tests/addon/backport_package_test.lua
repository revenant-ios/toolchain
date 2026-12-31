local function fake_target(dependencies)
    return {
        name = function () return "app" end,
        orderdeps = function () return dependencies or {} end
    }
end

function failures(opt)
    local platform = import("apple.platform", {rootdir = opt.modules, anonymous = true})
    local found = {}
    local package
    try {
        function () package = platform.backport_package(fake_target(), {}) end,
        catch {
            function (raised)
                table.insert(found, "a target that links no Backports library must be left without a Backports package, not refused: " .. tostring(raised))
            end
        }
    }
    if #found == 0 and package ~= nil then
        table.insert(found, "a target that links no Backports library must get no Backports package")
    end
    local folder = "/private/var/revenant/lib/org.revenant.backports/"
    local built = {name = "org.revenant.backports", version = "2", libraries = {"libA.dylib", "libB.dylib"}}
    local ready = {name = "org.revenant.backports", version = "1", held = {[folder .. "libA.dylib"] = true}}
    local other = {name = "org.revenant.libcxx", version = "1", held = {}}
    local function versions(...)
        local listed = {}
        for _, package in ipairs(platform.package_dependencies("app", ...)) do
            table.insert(listed, package.name .. " " .. package.version)
        end
        return table.concat(listed, ", ")
    end
    for _, case in ipairs({
        {versions(built, {ready, other}), "org.revenant.backports 2, org.revenant.libcxx 1", "the package the build writes stands in for the ready one of its name"},
        {versions(nil, {ready, other}), "org.revenant.backports 1, org.revenant.libcxx 1", "a program that builds no Backports library depends on the ready package"}
    }) do
        if case[1] ~= case[2] then
            table.insert(found, string.format("%s: got %s, want %s", case[3], case[1], case[2]))
        end
    end
    ready.held[folder .. "libC.dylib"] = true
    local refused
    try {
        function () versions(built, {ready}) end,
        catch {function (raised) refused = tostring(raised) end}
    }
    if not refused or not refused:find("libC.dylib", 1, true) then
        table.insert(found, "a library only the ready package has must stop the packaging by name: " .. tostring(refused))
    end
    return found
end
