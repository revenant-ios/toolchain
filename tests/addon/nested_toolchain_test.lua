function failures(opt)
    local wrapper = import("apple.wrapper", {rootdir = opt.modules, anonymous = true})
    local found = {}
    local environment = wrapper.nested_environment()
    local expected = path.absolute(opt.toolchain)
    if environment.REVENANT_TOOLCHAIN ~= expected then
        table.insert(found, "a nested configure must see the parent's toolchain root " .. expected .. ", not " .. tostring(environment.REVENANT_TOOLCHAIN))
    end
    return found
end
