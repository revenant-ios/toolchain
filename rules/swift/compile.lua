-- The flags of a target's swift.flags values, then the pairs a rule sets as data (grouped_flags). xmake keeps one copy of
-- each value, so a second "-Xcc" among the values is dropped and the option it carries reaches swiftc without its flag.
local function swift_flags(target)
    return table.join(table.wrap(target:values("swift.flags")), table.wrap(target:data("swift.grouped_flags")))
end

rule("revenant.swift.compile")
    set_extensions(".swift")

    on_build_files(function (target, jobgraph, sourcebatch, opt)
        jobgraph:add(target:fullname() .. "/swift/module", function (index, total, jobopt)
            import("core.project.depend")
            import("utils.progress")
            local swift = import("revenant.apple.swift")
            local objectfile = target:data("swift.objectfile")
            local toolchain = target:toolchain("apple-ios")
            toolchain:load()
            local package = target:pkg("swift-runtime") or target:pkg("swift-embedded")
            if not package then
                raise("%s is Swift and needs swift-runtime or swift-embedded installed for %s iOS %s, and neither is: install one of them",
                      target:name(), toolchain:arch(), toolchain:config("deployment"))
            end
            local swiftc = table.wrap((package:envs() or {}).SWIFT_EXEC)[1]
            if not swiftc or not os.isfile(swiftc) then
                raise("%s at %s names no compiler its Swift was built with; reinstall it", package:name(), package:installdir())
            end
            local has_main = false
            for _, file in ipairs(sourcebatch.sourcefiles) do
                if path.filename(file) == "main.swift" then
                    has_main = true
                end
            end

            if target:pkg("swift-runtime") then
                local modules, plugins = import("revenant.apple.swift_search").search_flags(target)
                local imported = {}
                for _, dependency in ipairs(target:orderdeps()) do
                    local moduledir = dependency:data("swift.moduledir")
                    if moduledir then
                        table.join2(modules, {"-I", moduledir})
                        table.insert(imported, path.join(moduledir, (dependency:values("swift.module") or dependency:name()) .. ".swiftmodule",
                                                         dependency:arch() .. "-apple-ios.swiftmodule"))
                    end
                    for _, folder in ipairs(table.wrap(dependency:get("includedirs", {interface = true}))) do
                        table.join2(modules, {"-I", folder})
                    end
                end
                local emitted = {}
                local moduledir = target:data("swift.moduledir")
                if moduledir then
                    emitted = {"-emit-module", "-emit-module-path", path.join(moduledir, (target:values("swift.module") or target:name()) .. ".swiftmodule",
                                                                              target:arch() .. "-apple-ios.swiftmodule")}
                end
                local searched = {}
                for index = 2, #modules, 2 do
                    table.insert(searched, modules[index])
                end
                local cxx_headers
                if table.wrap(target:values("swift.cxx_interop"))[1] ~= "off" then
                    cxx_headers = table.wrap(target:pkg("libcxx"):get("sysincludedirs"))[1]
                    if not cxx_headers then
                        raise("target(%s) compiles Swift against libcxx, which declares no include directory", target:name())
                    end
                end
                local flags = table.join(swift.runtime_flags({
                    architecture = target:arch(),
                    deployment = toolchain:config("deployment"),
                    availability = swift.availability_version(target, toolchain),
                    sdk = toolchain:config("sdkdir"),
                    resources = path.join(package:installdir(), "lib", "swift"),
                    cxx_headers = cxx_headers,
                    emulated_tls = toolchain:config("emulated_tls"),
                    plugins = table.wrap((package:envs() or {}).SWIFT_PLUGIN_PATH)[1],
                    module = target:values("swift.module") or target:name(),
                    underlying = swift.underlying_module(target:values("swift.module") or target:name(), searched),
                    optimize = target:get("optimize"),
                    symbols = table.contains(table.wrap(target:get("symbols")), "debug"),
                    prefix_map = os.projectdir() .. "=/port",
                    has_main = has_main
                }), modules, plugins, swift_flags(target))
                local argv = table.join(flags, emitted, {"-c"}, sourcebatch.sourcefiles, {"-o", objectfile})
                depend.on_changed(function ()
                    progress.show(jobopt.progress, "${color.build.object}compiling.swift %s", target:name())
                    os.mkdir(path.directory(objectfile))
                    if target:data("swift.modulecache") then
                        swift.renew_module_cache(target:data("swift.modulecache"), flags)
                    end
                    if #emitted > 0 then
                        os.mkdir(path.directory(emitted[3]))
                    end
                    if os.execv(swiftc, argv, {try = true}) ~= 0 then
                        print("swiftc failed for %s with: %s %s", target:name(), swiftc, table.concat(argv, " "))
                        raise("swiftc failed for %s", target:name())
                    end
                end, {files = table.join(sourcebatch.sourcefiles, imported, table.wrap(target:values("swift.inputs"))),
                      dependfile = objectfile .. ".d", values = argv, changed = target:is_rebuilt()})
                return
            end
            local bitcode = objectfile .. ".bc"
            local flags = table.join(swift.compile_flags({
                architecture = target:arch(),
                deployment = toolchain:config("deployment"),
                sdk = toolchain:config("sdkdir"),
                availability = swift.availability_version(target, toolchain),
                modules = path.join(package:installdir(), "lib", "swift", "embedded"),
                module = target:values("swift.module") or target:name(),
                optimize = target:get("optimize"),
                symbols = table.contains(table.wrap(target:get("symbols")), "debug"),
                prefix_map = os.projectdir() .. "=/port",
                has_main = has_main
            }), swift_flags(target))
            local argv = table.join(flags, {"-emit-bc"}, sourcebatch.sourcefiles, {"-o", bitcode})
            local codegen = table.join(table.wrap(toolchain:get("cxflags")), swift.codegen_flags({optimize = target:get("optimize")}),
                                       {"-c", bitcode, "-o", objectfile})
            depend.on_changed(function ()
                progress.show(jobopt.progress, "${color.build.object}compiling.swift %s", target:name())
                os.mkdir(path.directory(objectfile))
                if target:data("swift.modulecache") then
                    swift.renew_module_cache(target:data("swift.modulecache"), flags)
                end
                os.vrunv(swiftc, argv)
                os.vrunv(toolchain:tool("cc"), codegen, {envs = {IPHONEOS_DEPLOYMENT_TARGET = toolchain:config("deployment")}})
            end, {files = table.join(sourcebatch.sourcefiles, table.wrap(target:values("swift.inputs"))),
                  dependfile = objectfile .. ".d", values = table.join(argv, codegen), changed = target:is_rebuilt()})
        end)
    end, {jobgraph = true, batch = true})
rule_end()
