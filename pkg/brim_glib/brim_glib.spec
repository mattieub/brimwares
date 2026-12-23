# tardist 2.90.3-1
product brim_glib
    id "GLib 2.90.3 Core Libraries (GLib, GObject, GIO)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (libglib, libgobject, libgio, libgmodule...)"
            replaces self
            prereq (
                brim_libffi.sw.lib 2026122005 maxint
                brim_pcre2.sw.lib 2026121300 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libiconv.sw.lib 2026121423 maxint
            )
            exp brim_glib.sw.lib
        endsubsys
        subsys eoe default
            id "gio, gsettings, gdbus, gresource, glib-compile-schemas..."
            replaces self
            prereq ( brim_glib.sw.lib 1 maxint )
            exp brim_glib.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static libraries, glib-mkenums, gdbus-codegen..."
            replaces self
            prereq (
                brim_glib.sw.lib 1 maxint
                brim_python3.sw.base 2026122220 maxint
            )
            exp brim_glib.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_glib.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_glib.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_glib.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_glib.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_glib.opt.dist
        endsubsys
    endimage
endproduct
