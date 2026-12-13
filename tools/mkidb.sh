#!/bin/sh
# mkidb.sh STAGEDIR MAPFILE: print the idb of every file and symlink under
# STAGEDIR/usr (and STAGEDIR/etc: init scripts, chkconfig flags), sorted as
# gendist wants (on the 5th and 6th fields).
# MAPFILE lines: "egrep-regex subsystem [attributes...]", first match wins;
# '#' starts a comment. A file that matches no line is an error.
# Owner root, group sys; mode 0755 if executable in the stage, else 0644,
# unless the map line has the attribute mode(NNNN) (setuid programs).
# Other attributes are copied as they are, words joined by one space:
# config(noupdate), exitop("..."), removeop("...")... (no '#' in them).
S=$1; M=$2
[ -d "$S/usr" ] && [ -f "$M" ] || { echo "usage: mkidb.sh STAGEDIR MAPFILE" >&2; exit 1; }
cd "$S" || exit 1
T=usr
[ -d etc ] && T="usr etc"
{
	find $T -type f -print | while read p; do
		if [ -x "$p" ]; then echo "f 0755 $p -"; else echo "f 0644 $p -"; fi
	done
	find $T -type l -print | while read p; do
		echo "l 0755 $p `ls -l $p | awk '{ print $NF }'`"
	done
} | awk -v map="$M" '
BEGIN {
	n = 0
	while ( ( getline line < map ) > 0 ) {
		sub( /#.*/, "", line )
		if ( split( line, w, " " ) < 2 ) continue
		n++; re[n] = w[1]; sub_[n] = w[2]; attr[n] = ""
		for ( i = 3; w[i] != ""; i++ ) attr[n] = attr[n] " " w[i]
	}
	bad = 0
}
{
	for ( i = 1; i <= n; i++ ) if ( $3 ~ re[i] ) break
	if ( i > n ) { print "mkidb: no subsystem for " $3 | "cat 1>&2"; bad = 1; next }
	a = attr[i]; m = $2
	if ( match( a, / mode\([0-7]+\)/ ) ) {
		m = substr( a, RSTART + 6, RLENGTH - 7 )
		a = substr( a, 1, RSTART - 1 ) substr( a, RSTART + RLENGTH )
	}
	if ( $1 == "l" ) a = a " symval(" $4 ")"
	print $1, m, "root", "sys", $3, $3, sub_[i] a
}
END { exit bad }' | sort -k5,5 -k6,6
