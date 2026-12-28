package("toolchain")
    set_kind("addon")
    set_homepage("https://github.com/revenant-ios/toolchain")
    set_description("The revenant toolchain as an xmake addon: the apple-ios toolchain, the rules, checks and verbs, and the package repository of the SDK, linker, runtimes and tools")
    set_license("MIT")

    add_urls("https://github.com/revenant-ios/toolchain.git")
    add_versions("d5807edd44be56b1f9a91d5d881b80d27db15b48", "d5807edd44be56b1f9a91d5d881b80d27db15b48")
    add_versions("5bcf3a8f429e8502ea6bf6219387bbcae91d60f9", "5bcf3a8f429e8502ea6bf6219387bbcae91d60f9")
    add_versions("58a38f9032bc0732cdd5dbff5d3ca57ded362f8e", "58a38f9032bc0732cdd5dbff5d3ca57ded362f8e")
    add_versions("cee8755d92004c267c09e038d822d028135c04b4", "cee8755d92004c267c09e038d822d028135c04b4")
    add_versions("8ef4b86cf96f3c28d225c84c2b5f08cf45b5162d", "8ef4b86cf96f3c28d225c84c2b5f08cf45b5162d")
    add_versions("c817dc0170208913417ad1ad50be944aea80fd35", "c817dc0170208913417ad1ad50be944aea80fd35")
    add_versions("49d19e5f7584f15f4ca5a5ae86a35b9f77306635", "49d19e5f7584f15f4ca5a5ae86a35b9f77306635")
    add_versions("41f2d775e7d2591f9178bbcdaa9632e97d719062", "41f2d775e7d2591f9178bbcdaa9632e97d719062")
    add_versions("99dbdfc5041a76ab6b78b475d6335908e2df8c55", "99dbdfc5041a76ab6b78b475d6335908e2df8c55")
    add_versions("4ee993cdc392fc35e4a15a3893b0670e4f0bf881", "4ee993cdc392fc35e4a15a3893b0670e4f0bf881")
    add_versions("9dd21e24d9a393520cdd0ea7171a6ae4b0709492", "9dd21e24d9a393520cdd0ea7171a6ae4b0709492")
    add_versions("6a93546a635b69ad6ad43da1d7293214765edb7b", "6a93546a635b69ad6ad43da1d7293214765edb7b")
    add_versions("d0c3f6ca389398e5a1338d9335b93df8bcdfc299", "d0c3f6ca389398e5a1338d9335b93df8bcdfc299")

    on_install(function (package)
        for _, entry in ipairs(os.filedirs("*")) do
            if path.filename(entry) ~= "addons" then
                os.cp(entry, package:installdir())
            end
        end
    end)
