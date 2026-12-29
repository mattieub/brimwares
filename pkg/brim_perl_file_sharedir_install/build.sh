#!/bin/sh
# build.sh: build File::ShareDir::Install 0.14 (installs the shared files
# of a Perl distribution, for File::ShareDir) for
# brim_perl_file_sharedir_install; the Makefile.PL of XML::Parser
# (brim_perl_xml_parser) needs it. See tools/perlmod.sh.
P=brim_perl_file_sharedir_install
N=File-ShareDir-Install
V=0.14
PERLSTAGE=
D=${BRIM:-$HOME/brimbelle}
. $D/tools/perlmod.sh
# the staged module: a Makefile.PL that installs a share directory
mkdir -p d/share/sub
echo data > d/share/sub/x.txt
cat > d/Makefile.PL <<'EOP'
use ExtUtils::MakeMaker;
use File::ShareDir::Install;
install_share dist => 'share';
WriteMakefile(NAME => 'Brim::Test', VERSION => '1', DISTNAME => 'Brim-Test');
package MY;
use File::ShareDir::Install qw(postamble);
EOP
cd d
perl Makefile.PL > ../t.out 2>&1 && gmake > ../make.out 2>&1 || { cat ../t.out ../make.out >&2; exit 1; }
find blib -name x.txt -print | tee ../found.txt
cd ..
egrep '^blib/lib/auto/share/dist/Brim-Test/sub/x\.txt$' found.txt > /dev/null ||
	{ echo "build.sh: File::ShareDir::Install did not install the share directory" >&2; exit 1; }
cd $S
find . \( -type f -o -type l \) -print | sort
