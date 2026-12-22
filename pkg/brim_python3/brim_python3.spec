# tardist 3.15.3-1
product brim_python3
    id "Python 3.15.3 Programming Language"
    image sw
        id "software"
        version 1
        order 9999
        subsys base default
            id "interpreter, standard library and pip"
            replaces self
            prereq (
                brim_libressl.sw.lib 2026121611 maxint
                brim_sqlite.sw.lib 2026122004 maxint
                brim_libffi.sw.lib 2026122005 maxint
                brim_readline.sw.lib 2026121922 maxint
                brim_ncurses.sw.lib 2026121921 maxint
                brim_xz.sw.lib 2026121303 maxint
                brim_bzip2.sw.lib 1 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_expat.sw.lib 2026122117 maxint
            )
            exp brim_python3.sw.base
        endsubsys
        subsys tk default
            id "tkinter, IDLE and turtle"
            replaces self
            prereq (
                brim_python3.sw.base 1 maxint
                brim_tk.sw.lib 2026121923 maxint
                brim_tcl.sw.lib 2026121923 maxint
            )
            exp brim_python3.sw.tk
        endsubsys
        subsys hdr default
            id "headers, python3-config and pkg-config"
            replaces self
            prereq ( brim_python3.sw.base 1 maxint )
            exp brim_python3.sw.hdr
        endsubsys
        subsys test
            id "test suite"
            replaces self
            prereq ( brim_python3.sw.base 1 maxint )
            exp brim_python3.sw.test
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_python3.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_python3.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_python3.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_python3.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_python3.opt.dist
        endsubsys
    endimage
endproduct
