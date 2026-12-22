#!/bin/sh
# errnocheck.sh DIR: print the ELF files under DIR that use the global
# errno where IRIX may keep a second one.
# A program linked with libpthread (by itself or through one of its
# libraries) has two errno on IRIX: the global one (symbol errno), used
# by the files compiled without _SGI_MP_SOURCE, and the errno of the
# thread, (*__oserror()), selected by <pthread.h> (which defines
# _SGI_MP_SOURCE) and by -D_SGI_MP_SOURCE. A failed call sets both, but an
# "errno = X" of a program or library sets only its own, and strtoll(),
# strtoull() and strtoumax() give back the errno of the thread to the
# global one after a success. Seen in brimbelle: git with half of its
# files in each (brim_git 2.56.1), then git built with _SGI_MP_SOURCE
# against a libiconv that set E2BIG in the global errno.
# Without libpthread, __oserror() returns &errno: one errno.
# The rule of brimbelle: build with -D_SGI_MP_SOURCE
#   - every shared library (any program may load it with libpthread);
#   - every program that has libpthread.
# Printed: a library that imports errno; a program with libpthread that
# imports errno, or that needs a library of DIR or /usr/brimbelle/lib32
# which does. Libraries are looked for in DIR/usr/brimbelle/lib32,
# /usr/brimbelle/lib32 and /usr/lib32. Prints nothing when all is well;
# exit status 0 always.
S=$1
[ -d "$S" ] || { echo "usage: errnocheck.sh DIR" >&2; exit 2; }

# needs FILE: the libraries FILE needs (its liblist)
needs() {
	elfdump -Dl "$1" 2>/dev/null | awk '/^\[[0-9]+\]/ {
		for (i = 1; i <= NF; i++) if ($i ~ /\.so/) { print $i; break } }'
}

# global FILE: true if FILE imports the global errno
global() {
	elfdump -Dt "$1" 2>/dev/null | egrep " errno$" > /dev/null
}

# closure FILE: sets TH (yes if libpthread is needed at any depth) and GL
# (the libraries of brimbelle in the closure that import errno)
closure() {
	TH=no; GL=; SEEN=
	walk "$1"
}
walk() {
	for l in `needs "$1"`; do
		case "$l" in libpthread.so*) TH=yes; continue ;; esac
		case " $SEEN " in *" $l "*) continue ;; esac
		SEEN="$SEEN $l"
		for d in "$S/usr/brimbelle/lib32" /usr/brimbelle/lib32 /usr/lib32; do
			[ -f "$d/$l" ] || continue
			case "$d" in /usr/lib32) ;; *) global "$d/$l" && GL="$GL $l" ;; esac
			walk "$d/$l"
			break
		done
	done
}

# only the ELF files (one perl reads the magic numbers): "file" for each
# file of the stage took minutes for brim_python3
for f in `find "$S" -type f -print | perl -ne 'chomp; open(F, $_) || next; print "$_\n" if read(F, $m, 4) == 4 && $m eq "\177ELF"; close(F)'`; do
	t=`file "$f"`
	case "$t" in *ELF*) ;; *) continue ;; esac
	case "$t" in
	*"dynamic lib"*)
		global "$f" && echo "$f (library: global errno)" ;;
	*executable*)
		closure "$f"
		[ $TH = yes ] || continue
		m=
		global "$f" && m="global errno"
		[ -n "$GL" ] && m="${m:+$m; }libraries with the global errno:$GL"
		[ -n "$m" ] && echo "$f (libpthread: $m)" ;;
	esac
done
exit 0
