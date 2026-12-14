local root = path.directory(path.directory(os.scriptdir()))
add_repositories("toolchain " .. root)
includes(path.join(root, "xmake.lua"))
