package("toolchain")
    set_kind("addon")
    set_homepage("https://github.com/revenant-ios/toolchain")
    set_description("The revenant toolchain as an xmake addon: the apple-ios toolchain, the rules, checks and verbs, and the package repository of the SDK, linker, runtimes and tools")
    set_license("MIT")

    add_urls("https://github.com/revenant-ios/toolchain.git")
    add_versions("fc4e20cf75a297ba6f85f9f501ad95d08ca73427", "fc4e20cf75a297ba6f85f9f501ad95d08ca73427")

    on_install(function (package)
        os.cp("*", package:installdir())
    end)
