package("ld64")
    set_kind("toolchain")
    set_homepage("https://github.com/tpoechtrager/cctools-port")
    set_description("Apple's ld64 from cctools-port, the linker that still inserts branch islands for armv7")
    set_license("APSL-2.0")

    add_urls("https://github.com/revenant-ios/cctools-port/archive/$(version).tar.gz", {version = function (version)
        return ({["956.6.2"] = "169a6206cc27723c3b453e88785c50a1201b082b"})[tostring(version)]
    end})
    add_versions("956.6.2", "0425b5f57d9c4ebd820e3952da6433eb8e6b80efd69d467922bac06dc8fe4e23")
    add_resources("956.6.2", "libtapi",
                  "https://github.com/revenant-ios/apple-libtapi/archive/ce18db71fff24180f7baad669d4f78b7b29d360b.tar.gz",
                  "906b4f2eb845436b3ad966d53432d5f5456eb7104f07225e897a87bcc5274b5a")
    add_deps("cmake", "ninja", {kind = "binary"})
    add_deps("toolchain@llvm 21.1.6", {alias = "llvm", host = true, private = true})

    on_fetch(function (package, opt)
        if opt.system then
            return false
        end
    end)

    on_install("@macosx", function (package)
        local llvm = package:dep("llvm"):installdir()
        local recipes = import("revenant.package_recipes", {anonymous = true})
        local tapi = assert(os.dirs(path.join(recipes.take_resource(package, "libtapi"), "apple-libtapi-*"))[1])

        local tapi_version = "1600.0.11.8"
        local tapi_build = path.absolute("tapi-build")
        local tapi_install = path.absolute("tapi-install")
        os.mkdir(tapi_build)
        os.vrunv("cmake", {"-G", "Ninja", path.join(tapi, "src", "llvm"), "-DCMAKE_BUILD_TYPE=Release",
                           "-DCMAKE_INSTALL_PREFIX=" .. tapi_install, "-DLLVM_ENABLE_PROJECTS=tapi;clang",
                           "-DLLVM_TARGETS_TO_BUILD=host", "-DLLVM_INCLUDE_TESTS=OFF", "-DLLVM_INCLUDE_EXAMPLES=OFF",
                           "-DLLVM_INCLUDE_BENCHMARKS=OFF", "-DLLVM_INCLUDE_DOCS=OFF", "-DLLVM_BUILD_TOOLS=OFF",
                           "-DCLANG_BUILD_TOOLS=OFF", "-DTAPI_REPOSITORY_STRING=" .. tapi_version,
                           "-DTAPI_FULL_VERSION=" .. tapi_version}, {curdir = tapi_build})
        os.vrunv("cmake", {"--build", ".", "--target", "clangBasic", "vt_gen"}, {curdir = tapi_build})
        os.vrunv("cmake", {"--build", ".", "--target", "libtapi"}, {curdir = tapi_build})
        os.vrunv("cmake", {"--build", ".", "--target", "install-libtapi", "install-tapi-headers"}, {curdir = tapi_build})

        local cctools = path.absolute("cctools")
        local install = path.absolute("cctools-install")
        os.vrunv("./configure", {"--prefix=" .. install, "--target=arm-apple-darwin11", "--with-libtapi=" .. tapi_install,
                                 "--with-llvm-config=" .. path.join(llvm, "bin", "llvm-config"),
                                 "CC=cc", "CXX=c++"},
                 {curdir = cctools, envs = {CPPFLAGS = "-I" .. path.join(llvm, "include")}})
        local parallel = import("revenant.parallel", {anonymous = true})
        for _, part in ipairs({"ld64/src/3rd", "ld64/src/mach_o", "ld64/src/ld"}) do
            parallel.hold(nil, function (width)
                os.vrunv("make", {"-C", part, "-j" .. width}, {curdir = cctools})
            end)
        end
        os.vrunv("make", {"-C", "ld64/src/ld", "install-binPROGRAMS"}, {curdir = cctools})

        local ld = path.join(package:installdir("bin"), "arm-apple-darwin11-ld")
        os.vcp(path.join(install, "bin", "arm-apple-darwin11-ld"), ld)
        os.vcp(path.join(tapi_install, "lib", "libtapi.dylib"), package:installdir("lib"))
        for _, library in ipairs({"libLTO.dylib", "libLLVM.dylib"}) do
            os.vcp(path.join(llvm, "lib", library), package:installdir("lib"))
        end
        os.vcp(path.join(llvm, "licenses", "llvm"), path.join(package:installdir("licenses"), "llvm"))
        os.vcp(path.join(cctools, "ld64", "APPLE_LICENSE"), package:installdir("licenses", "ld64"))
        os.vcp(path.join(tapi, "src", "LICENSE.txt"), package:installdir("licenses", "libtapi"))
        os.ln("arm-apple-darwin11-ld", path.join(package:installdir("bin"), "ld"), {force = true})
        os.vrunv("install_name_tool", {"-rpath", path.join(tapi_install, "lib"), "@executable_path/../lib", ld})
        os.vrunv("install_name_tool", {"-delete_rpath", path.join(llvm, "lib"), ld})
    end)

    on_test(function (package)
        local ld = path.join(package:installdir("bin"), "ld")
        local _, version = os.iorunv(ld, {"-v"})
        local wanted = package:dep("llvm"):version_str()
        assert(version:find("LTO support using: LLVM version " .. wanted, 1, true), "ld64 does not load the libLTO of LLVM " .. wanted .. ":\n" .. version)
        for folder in os.iorunv("xcrun", {"otool", "-l", ld}):gmatch("LC_RPATH.-path (%S+)") do
            assert(folder:startswith("@"), "ld64 loads libraries from " .. folder .. ", outside its own install")
        end
    end)
