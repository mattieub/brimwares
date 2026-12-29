#!/bin/sh
# build.sh: build Class::Inspector 1.36 (information about the loaded
# Perl classes) for brim_perl_class_inspector; File::ShareDir
# (brim_perl_file_sharedir) needs it. See tools/perlmod.sh.
P=brim_perl_class_inspector
N=Class-Inspector
V=1.36
PERLSTAGE=
D=${BRIM:-$HOME/brimbelle}
. $D/tools/perlmod.sh
perl -MClass::Inspector -e 'print "version $Class::Inspector::VERSION\n";
	print "loaded: ", (Class::Inspector->loaded("Class::Inspector") ? 1 : 0), "\n";
	print "file: ", Class::Inspector->resolved_filename("Class::Inspector"), "\n";
	print "functions: ", join(" ", grep { /^(loaded|functions|installed)$/ } @{Class::Inspector->functions("Class::Inspector")}), "\n"' > t.out 2>&1 ||
	{ cat t.out >&2; exit 1; }
cat t.out
egrep '^loaded: 1$' t.out > /dev/null && egrep "^file: $S" t.out > /dev/null &&
	egrep '^functions: functions installed loaded$' t.out > /dev/null ||
	{ echo "build.sh: Class::Inspector gave a wrong answer" >&2; exit 1; }
cd $S
find . \( -type f -o -type l \) -print | sort
