# tardist 7.7-1
product brim_hunspell_fr
    id "Grammalecte 7.7 French dictionaries for Hunspell"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "the dictionaries fr_FR (and fr, fr_BE, fr_CA...)"
            replaces self
            exp brim_hunspell_fr.sw.eoe
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_hunspell_fr.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_hunspell_fr.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_hunspell_fr.opt.dist
        endsubsys
    endimage
endproduct
