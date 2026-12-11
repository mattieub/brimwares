#!/bin/sh
# usage: findnotbool.sh DIR... : "!" applied to a (bool)/(_Bool) cast, directly or via a macro
for d in "$@"; do
  echo "== $d"
  find $d \( -name "*.c" -o -name "*.h" \) -print | xargs egrep -n "!\(* *\((bool|_Bool|BOOL)\)" 2>/dev/null | head -20
  echo "-- macros expanding to a (bool) cast:"
  find $d \( -name "*.c" -o -name "*.h" \) -print | xargs egrep -n "#define[^(]*\([^)]*\)[ 	]*\(\((bool|_Bool)\)" 2>/dev/null | head -20
done
