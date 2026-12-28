function failures(opt)
    local swift = import("apple.swift", {rootdir = opt.modules, anonymous = true})
    local found = {}
    local toolchain = {config = function (_, name) return ({sdk = "26.2", availability = "6.0"})[name] end}
    local function target_with(value)
        return {values = function (_, name) return name == "apple.platform_library" and value or nil end}
    end
    for _, case in ipairs({{value = nil, wanted = "6.0", what = "code outside the platform is checked against its project's minimum"},
                           {value = true, wanted = "26.2", what = "a library of the platform is checked against the release it ships in, the SDK's"}}) do
        local version = swift.availability_version(target_with(case.value), toolchain)
        if version ~= case.wanted then
            table.insert(found, string.format("%s: got %s, not %s", case.what, tostring(version), case.wanted))
        end
    end
    return found
end
