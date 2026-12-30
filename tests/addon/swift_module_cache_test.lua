import("fixtures")

function failures(opt)
    local swift = import("apple.swift", {rootdir = opt.modules, anonymous = true})
    local folder = fixtures.scratch()
    local cache = path.join(folder, "modules")
    io.writefile(path.join(folder, "one.h"), "int one(void);\n")
    io.writefile(path.join(folder, "module.modulemap"), "module One { header \"one.h\" }\n")
    local source = path.join(folder, "main.swift")
    io.writefile(source, "import One\n")
    local found = {}
    local function compile(define)
        local flags = {"-parse-stdlib", "-parse-as-library", "-target", "armv7-apple-ios6.0", "-sdk", opt.sdk, "-module-name", "Main",
                       "-module-cache-path", cache, "-I", folder, "-Xcc", "-D" .. define}
        swift.renew_module_cache(cache, flags)
        fixtures.run(folder, path.join(opt.swift, "bin", "swiftc"), table.join(flags, {"-typecheck", source}))
        local modules = os.files(path.join(cache, "*", "One-*.pcm"))
        if #modules ~= 1 or #os.dirs(path.join(cache, "*")) ~= 1 then
            table.insert(found, "after a compile with " .. define .. " the cache must hold one folder of modules with One in it, not " .. table.concat(os.dirs(path.join(cache, "*")), " "))
        end
        return modules[1] and os.mtime(modules[1]) .. modules[1]
    end
    local first = compile("FIRST")
    os.sleep(1100)
    if compile("FIRST") ~= first then
        table.insert(found, "a compile with the same flags must use the modules it has")
    end
    if compile("SECOND") == first then
        table.insert(found, "a compile with other flags must build its own modules")
    end
    compile("SECOND")
    return found
end
