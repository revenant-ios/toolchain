rule("swift")
    add_deps("apple-ios", "revenant.swift.compile")

    on_load(function (target)
        import("core.project.project")
        local runtime = project.required_package("swift-runtime")
        local embedded = project.required_package("swift-embedded")
        if runtime and embedded then
            raise("target(%s) compiles Swift, and its project requires both swift-runtime and swift-embedded: a program takes one standard library or the other", target:name())
        end
        if not runtime and not embedded then
            raise("target(%s) compiles Swift, and its project requires neither: add_requires(\"revenant@swift-runtime\", {alias = \"swift-runtime\"}) for the whole language, or add_requires(\"revenant@swift-embedded\", {alias = \"swift-embedded\"}) for the subset with no runtime library", target:name())
        end
        if embedded then
            target:add("packages", "swift-embedded")
            return
        end
        if not project.required_package("libcxx") then
            raise("target(%s) compiles Swift against the runtime, which links the C++ runtime: add_requires(\"revenant@libcxx\", {alias = \"libcxx\"})", target:name())
        end
        target:add("packages", "swift-runtime", "libcxx")
        target:extraconf_set("packages", "swift-runtime", "components", {"core", "ui"})
    end)

    on_config(function (target)
        target:add("scarflags", "-cr", {force = true})
        if not table.contains(table.wrap(target:values("swift.flags")), "-module-cache-path") then
            local modulecache = path.join(os.projectdir(), "build", "modulecache", target:name())
            target:data_set("swift.modulecache", modulecache)
            target:add("values", "swift.flags", "-module-cache-path", modulecache)
        end
        for _, flag in ipairs(table.wrap(target:values("swift.flags"))) do
            if flag == "-emit-objc-header" or flag == "-emit-objc-header-path" then
                target:set("policy", "build.fence", true)
            end
        end
        import("revenant.apple.platform").verify_one_runtime(target)
        local runtime = target:pkg("swift-runtime")
        -- The runtime exports symbols that a package with REVENANT_LINK_FIRST exports too, and the linker takes the first provider.
        -- xmake applies no linkorders to this link and names the libraries in the packages' order, so the runtime
        -- packages move behind every other one, whenever the target names swift-runtime
        if runtime then
            local others = table.remove_if(table.clone(table.wrap(target:get("packages"))), function (_, name)
                return name == "swift-runtime" or name == "libcxx"
            end)
            target:set("packages", table.unpack(table.join(others, {"swift-runtime", "libcxx"})))
        end
        local sourcebatch = target:sourcebatches()["revenant.swift.compile"]
        if sourcebatch and #sourcebatch.sourcefiles > 0 then
            local objectfile = path.join(target:objectdir(), "swift", target:name() .. ".o")
            target:data_set("swift.objectfile", objectfile)
            table.insert(target:objectfiles(), objectfile)
            if target:is_static() or target:is_shared() then
                target:data_set("swift.moduledir", path.join(target:autogendir(), "swift"))
                target:set("policy", "build.fence", true)
            end
        end
        local package = target:pkg("swift-runtime")
        if package then
            local mark = table.wrap((package:envs() or {}).REVENANT_SWIFT_RUNTIME_MARK)[1]
            if not mark then
                raise("swift-runtime at %s names no build of itself; reinstall it", package:installdir())
            end
            target:add("ldflags", "-Wl,-u,_" .. mark, {force = true})
        end
    end)

    after_install(function (target)
        local moduledir = (target:is_static() or target:is_shared()) and target:data("swift.moduledir")
        if moduledir and os.isdir(moduledir) then
            local swiftdir = path.join(target:installdir(), "lib", "swift", "iphoneos")
            os.mkdir(swiftdir)
            os.vcp(path.join(moduledir, "*"), swiftdir .. "/")
        end
    end)
