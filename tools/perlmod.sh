# perlmod.sh: sourced by the build script of a Perl module from CPAN
# (brim_perl_*), built with ExtUtils::MakeMaker and the compiler and
# flags of brim_perl (MIPSpro, for an XS module). The script sets:
#   P       the package (brim_perl_x)
#   N, V    the distribution and its version (dl/N-V.tar.gz)
#   PERLSTAGE  the brimbelle Perl modules it needs (tools/perlstage.sh)
#   MPL     more arguments of Makefile.PL (optional; shell words, as
#           LDDLFLAGS="-n32 -shared ...": the line is run by eval)
#   MPLENV  an environment for Makefile.PL alone (optional, as
#           LD_LIBRARYN32_PATH=/usr/brimbelle/lib32)
# then sources it ("again" in $1: go on in the tree of the last run).
# It builds, runs "gmake test", installs in stage/P (INSTALLDIRS=site:
# brim_perl has no vendor directory), removes .packlist, perllocal.pod
# and empty .bs files, checks the files (paths of the build or of
# /usr/local; for an XS module the run path, the global errno and the
# dynamic symbols, those of Perl coming from the perl program), and
# copies the source into src/P. It leaves the shell in $W (the tree is
# $W/N-V) with S, B, W, K, SL (site directory) and SA (site arch).
set -e
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/$P
S=$D/stage/$P
B=/usr/brimbelle
W=$D/build/$P
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
SL=`perl -MConfig -e 'print $Config{installsitelib}'`
SA=`perl -MConfig -e 'print $Config{installsitearch}'`
. $D/tools/perlstage.sh

if [ "$1" = again ] && [ -f $W/$N-$V/Makefile ]; then
	cd $W/$N-$V
else
	rm -rf $W
	mkdir -p $W
	cd $W
	gzip -dc $D/dl/$N-$V.tar.gz | tar xf -
	cd $N-$V
	if [ -f $K/$N-$V-irix.patch ]; then /usr/sbin/patch -p1 -s < $K/$N-$V-irix.patch; fi
	eval $MPLENV perl Makefile.PL INSTALLDIRS=site $MPL > $W/configure.out 2>&1 ||
		{ tail -20 $W/configure.out >&2; exit 1; }
	egrep -i 'warning|missing|not found' $W/configure.out | sed 10q || true
fi

gmake > $W/make.log 2>&1 || { egrep 'ERROR' $W/make.log | sort | uniq -c >&2; tail -20 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c(c|99): WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c(c|99): WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true
if gmake test > $W/check.log 2>&1; then echo "gmake test: PASS"; else echo "gmake test: FAIL"; fi
egrep '^Files=|^Result:|not ok|Failed|Wstat|skipped' $W/check.log | sed 20q || true

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
find . \( -name .packlist -o -name perllocal.pod \) -print | xargs rm -f
find . -name "*.bs" -size 0 -print | xargs rm -f
find . -type d -print | sort -r | while read d; do rmdir $d 2> /dev/null || true; done
# no path of /usr/local, Nekoware or the build in the files; MIPSpro
# writes DWARF (the directory of each compilation) even without -g: the
# ELF files are checked as gendist ships them, stripped (strip -f)
for f in `find . -type f -print`; do
	g=$f
	case "`file $f`" in
	*ELF*) rm -f $W/strip.tmp; cp $f $W/strip.tmp; chmod u+w $W/strip.tmp
		/usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	esac
	if /usr/bin/strings -a $g | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
# (into a file, not a pipe: an exit in a pipe would only leave the pipe)
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done > $W/elf.list
cut -c1-300 $W/elf.list
if [ -n "`find . -name '*.so' -print`" ]; then
	# an XS module is built with the flags of perl, without
	# _SGI_MP_SOURCE (as perl itself and every XS module): it is loaded
	# only by perl
	sh $D/tools/errnocheck.sh $S > $W/errno.list
	if [ -s $W/errno.list ]; then echo "errno (the flags of perl):"; cat $W/errno.list; fi
	sh $D/tools/symcheck.sh $S > $W/sym.list || true
	/usr/brimbelle/gcc-4.7/bin/nm -D --defined-only $B/bin/perl | awk 'NF >= 3 { print $NF }' > $W/perl.syms
	perl -e 'open my $s, "<", shift or die; my %s = map { chomp; ($_, 1) } <$s>;
		while (<>) { my ($f, $y) = /^(\S+): (\S+)/; print unless $y && $s{$y} }' \
		$W/perl.syms $W/sym.list > $W/sym2.list
	if [ -s $W/sym2.list ]; then
		echo "build.sh: symbols that no library defines:" >&2; cat $W/sym2.list >&2; exit 1
	fi
	echo "symbols: `wc -l < $W/sym.list | tr -d ' '` of the XS modules defined by perl"
fi
mkdir -p src/$P
cp $D/dl/$N-$V.tar.gz src/$P/
if [ -f $K/$N-$V-irix.patch ]; then cp $K/$N-$V-irix.patch src/$P/; fi
# the staged module first in PERL5LIB, for the test of the script
PERL5LIB=$S$SA:$S$SL${PERL5LIB:+:$PERL5LIB}
export PERL5LIB
mkdir -p $W/t
cd $W/t
