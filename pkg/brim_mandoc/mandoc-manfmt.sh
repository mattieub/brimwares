#!/bin/sh
# mandoc-manfmt: the formatter of the IRIX man, set as MANFMTCMD
# (brim_mandoc). The IRIX man runs it with the full path of a page that
# is not preformatted and leaves it in the directory of the user; a page
# that includes another (".so man1/bzip2.1") names it from the root of
# the man pages, where man runs nroff. So mandoc runs from that root.
f=$1
case "$f" in
/*)	;;
*)	f=`pwd`/$f ;;
esac
case "$f" in
*/man*/*)
	cd "`dirname "$f"`/.." || exit 1 ;;
esac
exec /usr/brimbelle/bin/mandoc "$f"
