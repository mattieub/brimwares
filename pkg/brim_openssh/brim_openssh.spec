# tardist 10.6p2-1
product brim_openssh
    id "OpenSSH 10.6p2 Secure Shell"
    image sw
        id "software"
        version 1
        order 9999
        subsys client default
            id "ssh, scp, sftp, ssh-agent, ssh-keygen and helpers"
            replaces self
            prereq (
                brim_libressl.sw.lib 1 maxint
                brim_zlib.sw.lib 1 maxint
            )
            exp brim_openssh.sw.client
        endsubsys
        subsys server default
            id "sshd (not started: see the release notes)"
            replaces self
            prereq (
                brim_libressl.sw.lib 1 maxint
                brim_zlib.sw.lib 1 maxint
            )
            exp brim_openssh.sw.server
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_openssh.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_openssh.opt.relnotes
        endsubsys
        subsys patches
            id "patch"
            replaces self
            exp brim_openssh.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_openssh.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_openssh.opt.dist
        endsubsys
    endimage
endproduct
