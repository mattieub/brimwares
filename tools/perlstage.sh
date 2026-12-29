# perlstage.sh: sourced by a build script that needs Perl modules of
# brimbelle packages which may be built but not installed yet (a chain
# of Perl modules: File::ShareDir, XML::Parser, intltool...).
#   PERLSTAGE="brim_perl_file_sharedir:File::ShareDir ..."; . $D/tools/perlstage.sh
# For each PACKAGE:MODULE in turn: when perl loads MODULE, nothing; else
# the site directories of stage/PACKAGE come first in PERL5LIB (an error
# if the package is not staged either). Sets PERLUSED (the packages taken
# from their stage) and exports PERL5LIB.
PERLUSED=
_sl=`/usr/brimbelle/bin/perl -MConfig -e 'print $Config{installsitelib}'`
_sa=`/usr/brimbelle/bin/perl -MConfig -e 'print $Config{installsitearch}'`
for _pm in $PERLSTAGE; do
	_p=`echo $_pm | sed 's/:.*//'`
	_m=`echo $_pm | sed 's/^[^:]*://'`
	if /usr/brimbelle/bin/perl -e "require $_m" 2> /dev/null; then continue; fi
	if [ ! -d $D/stage/$_p$_sl ] && [ ! -d $D/stage/$_p$_sa ]; then
		echo "perlstage.sh: $_p ($_m) is neither installed nor staged" >&2
		exit 1
	fi
	PERL5LIB=$D/stage/$_p$_sa:$D/stage/$_p$_sl${PERL5LIB:+:$PERL5LIB}
	export PERL5LIB
	PERLUSED="$PERLUSED $_p"
done
if [ -n "$PERLUSED" ]; then echo "perlstage.sh: staged:$PERLUSED"; fi
