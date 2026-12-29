# overlay.sh: sourced by a build script that needs brimbelle packages
# which may be built but not installed yet (a chain of packages built in
# a row, the GTK one: pixman, cairo, pango...).
#   OVERLAY="brim_pixman brim_fribidi ..."; . $D/tools/overlay.sh
# For each package named: when its inst version (pkg/P/P.instver, from
# mkdist) or a later one is installed, nothing; else its stage
# (stage/P/usr/brimbelle) is copied into build/overlay/usr/brimbelle,
# where the paths of its pkg-config files become those of the overlay.
# Then PKG_CONFIG_PATH, LD_LIBRARYN32_PATH and PATH put the overlay
# first. The packages are built against the very files they will be
# installed with; their run path stays /usr/brimbelle/lib32 (the build
# scripts check that no path of the overlay is left in them).
# OVERLAY_FORCE=1: every package named is taken from its stage, installed
# or not (to build again in the tree of a first run made on the overlay:
# the same files, with the same times, under the same paths).
# Sets OV (the prefix in the overlay) and OVUSED (the packages taken
# from their stage); exports OVROOT, the overlay (for _RLDN32_ROOT).
# OVROOT, if set, is the overlay to make instead of build/overlay: each
# run makes its overlay anew, so two builds at the same time (the chain
# and build/tmp/urgent.sh, which sets build/overlay-q) need one each.
OVROOT=${OVROOT:-$D/build/overlay}
export OVROOT
OV=$OVROOT/usr/brimbelle
OVUSED=
rm -rf $OVROOT
mkdir -p $OV/lib32/pkgconfig $OV/share/pkgconfig $OV/bin
for _p in $OVERLAY; do
	# no inst version yet (not packaged): taken from its stage
	_want=
	[ -f $D/pkg/$_p/$_p.instver ] && _want=`cat $D/pkg/$_p/$_p.instver`
	_have=`versions -n $_p 2>/dev/null | awk '$1 == "I" && $2 == "'$_p'" { print $3 }'`
	if [ -z "$OVERLAY_FORCE" ] && [ -n "$_want" ] && [ -n "$_have" ] &&
	    [ "$_have" -ge "$_want" ]; then
		continue
	fi
	if [ ! -d $D/stage/$_p/usr/brimbelle ]; then
		echo "overlay.sh: $_p $_want is neither installed nor staged" >&2
		exit 1
	fi
	for _d in bin include lib32 libexec share etc; do
		if [ -d $D/stage/$_p/usr/brimbelle/$_d ]; then
			mkdir -p $OV/$_d
			(cd $D/stage/$_p/usr/brimbelle/$_d && tar cf - .) |
				(cd $OV/$_d && tar xf -)
		fi
	done
	OVUSED="$OVUSED $_p"
done
# (no `ls` here: under set -e, the ksh of IRIX stops the script when a
# command substitution fails)
for _f in $OV/lib32/pkgconfig/*.pc $OV/share/pkgconfig/*.pc; do
	[ -f "$_f" ] || continue
	perl -pi -e "s~^((prefix|exec_prefix|libdir|includedir|datadir|datarootdir|sharedlibdir)=)/usr/brimbelle~\${1}$OV~" $_f
done
PKG_CONFIG_PATH=$OV/lib32/pkgconfig:$OV/share/pkgconfig
LD_LIBRARYN32_PATH=$OV/lib32
PATH=$OV/bin:$PATH
export PKG_CONFIG_PATH LD_LIBRARYN32_PATH PATH
echo "overlay:${OVUSED:- none} (staged, not installed)"
