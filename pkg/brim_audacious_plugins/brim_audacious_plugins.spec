# tardist 4.6.2-2
product brim_audacious_plugins
    id "Audacious 4.6.2 plugins (GTK 3 interfaces, codecs, SDL output)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "plugins, Winamp skins and translations"
            replaces self
            prereq (
                brim_audacious.sw.lib 2026122907 maxint
                brim_audacious.sw.eoe 2026122907 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_gtk3.sw.lib 2026122418 maxint
                brim_pango.sw.lib 2026122820 maxint
                brim_harfbuzz.sw.lib 2026122820 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
                brim_sdl2.sw.lib 2026121820 maxint
                brim_flac.sw.lib 2026122902 maxint
                brim_libsndfile.sw.lib 2026122902 maxint
                brim_libogg.sw.lib 2026122817 maxint
                brim_libvorbis.sw.lib 2026122821 maxint
                brim_opusfile.sw.lib 2026122823 maxint
                brim_mpg123.sw.lib 2026122823 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_curl.sw.lib 2026121614 maxint
                brim_neon.sw.lib 2026122910 maxint
            )
            exp brim_audacious_plugins.sw.eoe
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_audacious_plugins.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_audacious_plugins.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_audacious_plugins.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_audacious_plugins.opt.dist
        endsubsys
    endimage
endproduct
