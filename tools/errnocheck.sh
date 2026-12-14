#!/bin/sh
# errnocheck.sh DIR: print the ELF files under DIR that use both errno
# models, where libpthread is or may be loaded with them.
# On IRIX a program that has libpthread (needed by itself or by one of its
# libraries) keeps two errno: the global one, which a file compiled
# without _SGI_MP_SOURCE uses (symbol errno), and the errno of the thread,
# (*__oserror()), which <pthread.h> selects (it defines _SGI_MP_SOURCE).
# A failed call sets both, but "errno = X" in a file sets only its own,
# and strtoll()/strtoull()/strtoumax() give back the errno of the thread
# to the global one after a success (seen in brim_git 2.56.1):
# an object that imports both symbols mixes them. Fix: -D_SGI_MP_SOURCE.
# A program is printed if libpthread is among the libraries it needs, at
# any depth; a library is always printed, with "libpthread" if it needs it
# and "libpthread if the program has it" if not (a Tcl extension does not
# name libtcl, which needs libpthread). Without libpthread, __oserror()
# returns &errno: one errno, nothing to fear. Libraries are looked for in
# DIR/usr/brimbelle/lib32, /usr/brimbelle/lib32 and /usr/lib32. Prints
# nothing when all is well; exit status 0 always.
S=$1
[ -d "$S" ] || { echo "usage: errnocheck.sh DIR" >&2; exit 2; }

# needs FILE: the libraries FILE needs (its liblist)
needs() {
	elfdump -Dl "$1" 2>/dev/null | awk '/^\[[0-9]+\]/ {
		for (i = 1; i <= NF; i++) if ($i ~ /\.so/) { print $i; break } }'
}

# threaded FILE SEEN: true if FILE or a library it needs, at any depth,
# needs libpthread.so; SEEN lists the libraries already looked at
threaded() {
	for l in `needs "$1"`; do
		case "$l" in libpthread.so*) return 0 ;; esac
		case " $2 " in *" $l "*) continue ;; esac
		for d in "$S/usr/brimbelle/lib32" /usr/brimbelle/lib32 /usr/lib32; do
			if [ -f "$d/$l" ]; then
				threaded "$d/$l" "$2 $l" && return 0
				break
			fi
		done
	done
	return 1
}

for f in `find "$S" -type f -print`; do
	case `file "$f"` in *ELF*) ;; *) continue ;; esac
	s=`elfdump -Dt "$f" 2>/dev/null | egrep " (errno|__oserror)$" | sed 's/.* //' | sort -u`
	case "$s" in *errno*__oserror*|*__oserror*errno*) ;; *) continue ;; esac
	case `file "$f"` in
	*"dynamic lib"*)
		if threaded "$f" ""; then echo "$f (libpthread)"
		else echo "$f (libpthread if the program has it)"; fi ;;
	*)
		threaded "$f" "" && echo "$f (libpthread)" ;;
	esac
done
exit 0
