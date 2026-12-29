# stagecheck.sh: sourced by a build script once its package is installed
# in its stage, to check the files as mkdist will ship them:
#   S=stage W=work dir D=brimbelle [OV=overlay prefix]; . $D/tools/stagecheck.sh
# - relinks the programs that libtool installed as wrapper scripts;
# - removes the libtool archives (.la) and share/info;
# - errno: no object may use the global errno (tools/errnocheck.sh);
# - each ELF file: its SONAME, NEEDED and RPATH into $W/elf.list; a run
#   path of the build, a stage or the overlay is an error;
# - no path of /usr/local, Nekoware or the build in any file (the ELF
#   files stripped first, as gendist ships them: MIPSpro and gcc write
#   the build directory into the debugging sections);
# - every dynamic symbol needed is defined by a library (symcheck.sh).
# Exits on the first failure (the caller uses set -e or not: it exits
# itself). Leaves the shell in $S/usr/brimbelle.
cd $S/usr/brimbelle || exit 1
# libtool cannot relink programs against libraries in DESTDIR on IRIX
# (inherit_rpath): it installs its wrapper scripts. Each wrapper holds
# the relink command, with /usr/brimbelle/lib32 as the only run path: run
# it against the staged libraries first, then strip (as brim_gettext).
for _f in `find bin sbin libexec -type f -print 2>/dev/null || true`; do
	grep "temporary wrapper script for" $_f > /dev/null || continue
	relink_command=
	eval "`sed -n '/^relink_command=/p' $_f`"
	if [ -z "$relink_command" ]; then echo "stagecheck.sh: $_f: no relink command" >&2; exit 1; fi
	case "$relink_command" in
	*" -L/usr/brimbelle/lib32 "*) _e="s| -L/usr/brimbelle/lib32 | -L$S/usr/brimbelle/lib32 -L/usr/brimbelle/lib32 |" ;;
	*) _e="s|@OUTPUT@|@OUTPUT@ -L$S/usr/brimbelle/lib32|" ;;
	esac
	relink_command=`echo "$relink_command" | sed "$_e; s|@OUTPUT@|$S/usr/brimbelle/$_f.new|"`
	eval "$relink_command" || { echo "stagecheck.sh: $_f: relink failed" >&2; exit 1; }
	mv $_f.new $_f
	chmod 755 $_f
	/usr/bin/strip $_f
	echo "stagecheck.sh: $_f linked again"
done
find . -name "*.la" -print | xargs rm -f
rm -rf share/info
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "stagecheck.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
# (into a file: an exit in a pipe would only leave the pipe)
: > $W/elf.list
for _f in `find . -type f -print | sort`; do
	case "`file $_f`" in *ELF*) ;; *) continue ;; esac
	echo "$_f:" `elfdump -L $_f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'` >> $W/elf.list
	case "`elfdump -L $_f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "stagecheck.sh: $_f: bad run path" >&2; exit 1 ;;
	esac
done
cut -c1-300 $W/elf.list
# the files of pkg/PRODUCT/PRODUCT.stray (as mkdist.sh reads it) may name
# /usr/local or Nekoware, not the build
_p=`basename $S`
: > $W/stray.re
if [ -f $D/pkg/$_p/$_p.stray ]; then
	sed 's/[ 	]*#.*//; /^[ 	]*$/d' $D/pkg/$_p/$_p.stray > $W/stray.re
fi
for _f in `find . -type f -print`; do
	_g=$_f
	case "`file $_f`" in
	*ELF*) rm -f $W/strip.tmp; cp $_f $W/strip.tmp; chmod u+w $W/strip.tmp
		/usr/bin/strip -f $W/strip.tmp; _g=$W/strip.tmp ;;
	esac
	_r="/usr/(local|nekoware)|$D/"
	if [ -s $W/stray.re ] &&
	    echo $_f | sed 's|^\./|usr/brimbelle/|' | egrep -f $W/stray.re > /dev/null; then
		_r="$D/"
	fi
	if /usr/bin/strings -a $_g | egrep "$_r" > $W/paths.txt; then
		echo "stagecheck.sh: $_f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
rm -f $W/strip.tmp $W/paths.txt
# a /bin/sh script must not use $( ): the sh of IRIX runs it as text
# (it knows $( ) only with _XPG=1); such a script runs with brim_bash
for _f in `find . -type f -print`; do
	case "`sed 1q $_f 2>/dev/null`" in
	'#!/bin/sh'*|'#! /bin/sh'*) ;;
	*) continue ;;
	esac
	if egrep '\$\(' $_f > /dev/null; then
		echo "stagecheck.sh: $_f: a /bin/sh script with \$( )" >&2; exit 1
	fi
done
if sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list; then :; else
	echo "stagecheck.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1
fi
echo "stagecheck: errno, run paths, paths and symbols: ok"
cd $S/usr/brimbelle
