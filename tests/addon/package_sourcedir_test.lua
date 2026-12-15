function failures(opt)
    local found = {}
    local root = opt.toolchain
    for _, recipe in ipairs(os.files(path.join(root, "packages", "*", "*", "xmake.lua"))) do
        local text = io.readfile(recipe) or ""
        if text:find(":sourcedir()", 1, true) and not text:find("set_sourcedir", 1, true) then
            table.insert(found, path.relative(recipe, root) .. " reads sourcedir() without set_sourcedir, which is nil for a package fetched by add_urls; read the unpacked source with os.curdir() in on_install")
        end
    end
    return found
end
