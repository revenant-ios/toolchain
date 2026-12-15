function variable()
    return "CCACHE_COMPILERCHECK"
end

function compilercheck(clang)
    return "string:" .. os.iorunv(clang, {"--version"}):match("[^\n]+")
end
