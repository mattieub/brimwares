# tardist 2.15.4-1
product brim_libxml2
    id "libxml2 2.15.4 XML C parser and toolkit"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_zlib.sw.lib 2026121610 maxint
                brim_libiconv.sw.lib 2026121423 maxint
            )
            exp brim_libxml2.sw.lib
        endsubsys
        subsys eoe default
            id "xmllint and xmlcatalog"
            replaces self
            prereq (
                brim_libxml2.sw.lib 1 maxint
                brim_readline.sw.lib 2026121922 maxint
            )
            exp brim_libxml2.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library, xml2-config, pkg-config and CMake files"
            replaces self
            prereq ( brim_libxml2.sw.lib 1 maxint )
            exp brim_libxml2.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libxml2.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libxml2.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libxml2.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libxml2.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libxml2.opt.dist
        endsubsys
    endimage
endproduct
