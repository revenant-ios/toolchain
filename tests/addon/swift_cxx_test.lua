function failures(opt)
    return import("swift_cxx", {anonymous = true}).failures(opt, "std", {"libc++.1.dylib", "libswiftCxx.dylib"})
end
