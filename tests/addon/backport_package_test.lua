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
    return found
end
