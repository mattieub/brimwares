# tardist 4.4.1-1
product brim_libressl
    id "LibreSSL 4.4.1 TLS and cryptography libraries"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries, configuration and CA certificates"
            replaces self
            exp brim_libressl.sw.lib
        endsubsys
        subsys eoe default
            id "openssl and ocspcheck tools"
            replaces self
            prereq ( brim_libressl.sw.lib 1 maxint )
            exp brim_libressl.sw.eoe
        endsubsys
        subsys hdr default
            id "header files"
            replaces self
            prereq ( brim_libressl.sw.lib 1 maxint )
            exp brim_libressl.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libressl.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libressl.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX and MIPSpro patches"
            replaces self
            exp brim_libressl.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libressl.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libressl.opt.dist
        endsubsys
    endimage
endproduct
