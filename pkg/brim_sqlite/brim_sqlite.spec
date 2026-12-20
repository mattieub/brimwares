# tardist 3.55.0-1
product brim_sqlite
    id "SQLite 3.55.0 SQL Database Engine"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq ( brim_zlib.sw.lib 2026121610 maxint )
            exp brim_sqlite.sw.lib
        endsubsys
        subsys eoe default
            id "sqlite3 shell"
            replaces self
            prereq (
                brim_sqlite.sw.lib 1 maxint
                brim_readline.sw.lib 2026121922 maxint
            )
            exp brim_sqlite.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and pkg-config"
            replaces self
            prereq ( brim_sqlite.sw.lib 1 maxint )
            exp brim_sqlite.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_sqlite.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_sqlite.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_sqlite.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_sqlite.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_sqlite.opt.dist
        endsubsys
    endimage
endproduct
