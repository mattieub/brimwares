# tardist 1.28.7-2
product brim_mupdf
    id "MuPDF 1.28.7 viewer and tools for PDF, XPS, EPUB and CBZ"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "mupdf (X11 viewer), mutool, muraster"
            replaces self
            prereq (
                brim_freetype.sw.lib 2026121920 maxint
                brim_harfbuzz.sw.lib 2026122820 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_mupdf.sw.eoe
        endsubsys
        subsys hdr default
            id "static libraries, headers and examples"
            replaces self
            prereq (
                brim_freetype.sw.hdr 2026121920 maxint
                brim_harfbuzz.sw.hdr 2026122820 maxint
                brim_libjpeg.sw.hdr 2026121702 maxint
                brim_zlib.sw.hdr 2026121610 maxint
            )
            exp brim_mupdf.sw.hdr
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog link"
            replaces self
            prereq ( brim_mupdf.sw.eoe 1 maxint )
            exp brim_mupdf.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_mupdf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_mupdf.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_mupdf.opt.patches
        endsubsys
        subsys src
            id "original source code, mutest.sh, mkfti.pl and mupdf.ftr"
            replaces self
            exp brim_mupdf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_mupdf.opt.dist
        endsubsys
    endimage
endproduct
