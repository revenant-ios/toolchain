local addon = path.join(os.scriptdir(), "addon")
local toolchain = path.directory(os.scriptdir())
add_requires("toolchain@ld64 956.6.2", {alias = "ld64"})
add_requires("toolchain@ldid 2.1.5-procursus7+23.gaf86971", {alias = "ldid"})
add_requires("toolchain@iphoneos-sdk 26.2", {alias = "iphoneos-sdk"})
add_requires("toolchain@llvm 21.1.6", {alias = "llvm"})
add_requires("toolchain@cctools-lipo 1030.6.3", {alias = "lipo", system = false})
add_requires("toolchain@cctools-strip 1030.6.3", {alias = "strip", system = false})

local light = {"assets_extract_test", "availability_minimum_test", "backport_package_test", "build_tools_test", "cache_test", "nested_toolchain_test", "ccache_identity_test", "check_imports_test", "compile_metal_test", "consumer_test", "device_check_test", "device_tunnel_test", "extension_rules_test", "firmware_names_test", "install_failure_test", "isolation_test", "lowered_modules_test", "module_constants_test", "link_declarations_test", "nested_project_test", "package_load_test", "package_sourcedir_test", "pinned_recipes_test", "platform_library_test", "release_version_test", "repository_lock_test", "sdk_identity_test", "sdk_owners_test", "swift_plugins_test", "task_scratch_test", "wrapper_test", "universal_runtime_test"}

local packaged = {"atomics_test", "availability_slices_test", "blocks_test", "debian_test", "headerpad_test", "lowered_link_test", "macho_test", "objc_bool_test", "objc_flags_test", "objc_test",
                  "order_file_test", "overlay_stubs_test", "platform_libraries_test", "rebind_test", "thumb_sectdiff_test", "tls_test", "weak_test"}

local device = {"emulator_test", "overlay_enums_test", "port_test", "swift_cxx_test", "swift_cxx_thread_local_test", "swift_explicit_modules_test", "swift_module_cache_test", "swift_module_loading_test", "swift_test", "swift_underlying_module_test", "tweak_test"}

if get_config("tests") == "device" then
    includes(path.join(toolchain, "modules", "revenant", "apple", "firmware_pins.lua"))
    for _, pin in ipairs({{"armv7", "6.0"}, {"armv7", "6.1.3"}, {"armv7s", "6.0"}, {"arm64", "7.0"}}) do
        require_firmware(pin[1], pin[2])
    end
    local compiler = "6.4.0"
    add_requires("toolchain@swift " .. compiler, {alias = "swift", system = false})
    add_requires("toolchain@emulator", {alias = "emulator"})
end

local packages = {"ld64", "ldid", "iphoneos-sdk", "llvm", "strip"}

suites("toolchain_light", light, {})
suites("toolchain_packages", packaged, packages)
if get_config("tests") == "device" then
    suites("toolchain_device", device, table.join(packages, {"swift"}), "device")
    suites("toolchain_device", {"launchd_home_test"}, table.join(packages, {"swift"}), "device", {launchd_home_test = {"emulator"}})

    local bench = path.join(os.scriptdir(), "bench")
    local workloads = {"msgsend", "alloc", "collections", "strings", "compute"}
    target("bench")
        set_kind("phony")
        set_default(false)
        set_group("device")
        add_packages(table.unpack(table.join(packages, {"emulator"})))
        for _, name in ipairs(workloads) do
            add_tests(name)
        end
        on_test(function (target, opt)
            local name = path.filename(opt.name)
            local sdk = os.dirs(path.join(target:pkg("iphoneos-sdk"):installdir(), "Developer.app", "Contents", "Developer",
                                          "Platforms", "iPhoneOS.platform", "Developer", "SDKs", "iPhoneOS*.sdk"))[1]
            local failures = import("run", {rootdir = bench, anonymous = true}).check(name, {
                emulator = path.join(target:pkg("emulator"):installdir(), "bin", "emulator"),
                clang = path.join(target:pkg("llvm"):installdir(), "bin", "clang"),
                ld64 = path.join(target:pkg("ld64"):installdir(), "bin", "ld"),
                ld64_version = import("core.project.project").required_package("ld64"):requirestr():match("%s(%S+)$"),
                ldid = path.join(target:pkg("ldid"):installdir(), "bin", "ldid"),
                sdk = sdk
            })
            for _, failure in ipairs(failures) do
                cprint("${red}bench/%s: %s", name, failure)
            end
            return #failures == 0
        end)
    target_end()
end
