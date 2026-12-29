#!/bin/sh
# build.sh: build File::ShareDir 1.118 (finds the shared files of Perl
# distributions and modules) for brim_perl_file_sharedir; XML::Parser
# (brim_perl_xml_parser) finds its encoding maps with it. Its
# Makefile.PL takes File::ShareDir::Install from its inc/ directory.
# See tools/perlmod.sh.
P=brim_perl_file_sharedir
N=File-ShareDir
V=1.118
# (File::ShareDir::Install: its test of the prerequisites requires it)
PERLSTAGE="brim_perl_file_sharedir_install:File::ShareDir::Install
	brim_perl_class_inspector:Class::Inspector"
D=${BRIM:-$HOME/brimbelle}
. $D/tools/perlmod.sh
# its own shared files (share/sample.txt), found in the stage
perl -MFile::ShareDir=dist_dir,dist_file -e 'print "dir: ", dist_dir("File-ShareDir"), "\n";
	print "file: ", dist_file("File-ShareDir", "sample.txt"), "\n"' > t.out 2>&1 ||
	{ cat t.out >&2; exit 1; }
cat t.out
egrep "^dir: $S$SL/auto/share/dist/File-ShareDir\$" t.out > /dev/null &&
	egrep "^file: $S$SL/auto/share/dist/File-ShareDir/sample.txt\$" t.out > /dev/null ||
	{ echo "build.sh: File::ShareDir gave a wrong answer" >&2; exit 1; }
cd $S
find . \( -type f -o -type l \) -print | sort
