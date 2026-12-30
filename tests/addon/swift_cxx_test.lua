function failures(opt)
    return import("swift_cxx", {anonymous = true}).failures(opt, "std", {"libswiftCxx.dylib", "libswiftCxxStdlib.dylib"})
end
