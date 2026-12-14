package("toolchain")
    set_kind("addon")
    set_homepage("https://github.com/revenant-ios/toolchain")
    set_description("The revenant toolchain as an xmake addon: the apple-ios toolchain, the rules, checks and verbs, and the package repository of the SDK, linker, runtimes and tools")
    set_license("MIT")

    add_urls("https://github.com/revenant-ios/toolchain.git")
    add_versions("d5807edd44be56b1f9a91d5d881b80d27db15b48", "d5807edd44be56b1f9a91d5d881b80d27db15b48")

    on_install(function (package)
        os.cp(path.join(package:sourcedir(), "*"), package:installdir())
    end)
