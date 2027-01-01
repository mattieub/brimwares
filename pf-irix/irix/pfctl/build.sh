#!/bin/sh
# IRIX port of PF: build pfctl (64-bit, MIPSpro c99) in build/pfctl.
#   sh irix/pfctl/build.sh [file...]	(from ~/pf-irix)
# Needs irix/build.sh run first (transformed pfvar.h, pf_ruleset.c).
TOP=`pwd`
UP=$TOP/upstream/openbsd-8.0
SRC=$TOP/build/src
OUT=$TOP/build/pfctl
LOG=$OUT/log
mkdir -p $OUT/obj $LOG
[ -f $SRC/net/pfvar.h ] || { echo "run sh irix/build.sh first"; exit 1; }

CC="c99 -64 -mips4"
CFLAGS="-O2 -DPF_IRIX -D_SGI_SOURCE -D_BSD_TYPES -woff 1174,1209"
INC="-I$TOP/irix/pfctl/include -I$SRC -I$UP/sys -I$UP/include -I$OUT/src"

# pfctl sources, transformed (irix/pfctl/transform.pl); libc files through
# a wrapper that includes <sys/types.h> first (MIPSpro ignores -include)
mkdir -p $OUT/src
for f in $UP/sbin/pfctl/*.c $UP/sbin/pfctl/*.h $UP/sbin/pfctl/parse.y; do
	b=`basename $f`
	perl $TOP/irix/pfctl/transform.pl < $f > $OUT/src/$b.new || exit 1
	cmp -s $OUT/src/$b.new $OUT/src/$b 2>/dev/null &&
	    rm $OUT/src/$b.new || mv $OUT/src/$b.new $OUT/src/$b
done

# parse.y: bison (yacc compatible output), build time only
if [ ! -f $OUT/parse.c -o $OUT/src/parse.y -nt $OUT/parse.c ]; then
	bison -y -o $OUT/parse.c $OUT/src/parse.y > $LOG/bison.log 2>&1 ||
	    { cat $LOG/bison.log; exit 1; }
fi

PFCTL="pfctl pfctl_parser pf_print_state pfctl_osfp pfctl_radix pfctl_table
 pfctl_optimize pfctl_queue"
LIBC="gen/err gen/errx gen/verr gen/verrx gen/vwarn gen/vwarnx gen/warn gen/warnx
 hash/md5 net/inet_net_pton stdlib/reallocarray stdlib/strtonum string/strndup
 string/strsep tree strnlen"
FILES=${*:-"$PFCTL parse pf_ruleset $LIBC compat"}
ok=0; bad=0; objs=
for f in $FILES; do
	case $f in
	parse) src=$OUT/parse.c ;;
	pf_ruleset) src=$SRC/net/pf_ruleset.c ;;
	compat) src=$TOP/irix/pfctl/compat.c ;;
	tree|strnlen)
	    case $f in tree) o=$UP/sys/kern/subr_tree.c ;;
	    *) o=$UP/sys/lib/libkern/strnlen.c ;; esac
	    src=$OUT/src/libc_$f.c
	    printf '#include <sys/types.h>\n#include "%s"\n' $o > $src ;;
	*/*) src=$OUT/src/libc_`basename $f`.c
	    printf '#include <sys/types.h>\n#include "%s"\n' $UP/lib/libc/$f.c > $src ;;
	*) src=$OUT/src/$f.c ;;
	esac
	b=`basename $f`
	if nice -19 $CC $CFLAGS $INC -c $src -o $OUT/obj/$b.o \
	    > $LOG/$b.log 2>&1; then
		ok=`expr $ok + 1`
		w=`/usr/bin/grep -c WARNING $LOG/$b.log`
		echo "$b: ok ($w warnings)"
	else
		bad=`expr $bad + 1`
		e=`/usr/bin/grep -c ERROR $LOG/$b.log`
		echo "$b: FAILED ($e errors), first:"
		awk '/ERROR/ { p = $6; sub(".*/", "", p); sub(",", "", p); h = p ":" $NF; getline; print "   " h $0 }' \
		    $LOG/$b.log | sort -u | head -${PF_NERR:-8}
	fi
done
echo "== $ok compiled, $bad failed"
[ $bad = 0 ] || exit 1
[ $# = 0 ] || exit 0
nice -19 $CC -o $OUT/pfctl $OUT/obj/*.o -lgen -lm > $LOG/link.log 2>&1 ||
    { cat $LOG/link.log; exit 1; }
echo "== linked $OUT/pfctl"
