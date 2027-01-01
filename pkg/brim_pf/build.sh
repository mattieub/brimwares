#!/bin/sh
# build.sh: build PF, the packet filter of OpenBSD 8.0, for brim_pf: the
# kernel module (MIPSpro, IRIX 6.5.30 64-bit kernel of the IP30) and
# pfctl (MIPSpro, 64 bits), from the pf-irix port, and install them in
# stage/brim_pf. The checks run every time: the imports of the module
# against the running kernel (/unix), the layout of every structure the
# ioctls share between the module and pfctl (layout.sh), and pfctl -n on
# every rule set of the port (tests/, etc/) and on the pf.conf shipped.
#
# The source is the pf-irix repository (OpenBSD 8.0 sources, unchanged,
# in upstream/; the IRIX layer in irix/): dl/pf-irix-$PFI.tar.gz, made
# from the commit PFI of $PF_IRIX (default ~/pf-irix) when missing.
set -e
V=8.0
PFI=1d0e888
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_pf
S=$D/stage/brim_pf
B=/usr/brimbelle
W=$D/build/pf
A=$D/dl/pf-irix-$PFI.tar.gz
# bison of brim_bison for parse.y (pfctl), at build time only
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

if [ ! -f $A ]; then
	git --git-dir=${PF_IRIX:-$HOME/pf-irix}/.git archive \
		--prefix=pf-irix/ $PFI > $D/dl/pf-irix-$PFI.tar
	gzip -9 $D/dl/pf-irix-$PFI.tar
fi
rm -rf $W
mkdir -p $W
cd $W
gzip -dc $A | tar xf -
cd pf-irix

# the module: 25 objects, linked into one relocatable object for ml ld
sh irix/build.sh > $W/module.log 2>&1 || { tail -20 $W/module.log; exit 1; }
ld -64 -r -o build/pf.o build/obj/*.o > $W/ld.log 2>&1 || { cat $W/ld.log; exit 1; }
# the only ld warning: a never used definition kept by every object that
# includes the shadow netinet/tcp_seq.h
if grep -v pf_irix_unused_tcp_iss $W/ld.log | grep . ; then
	echo "build.sh: unexpected ld messages" >&2; exit 1
fi
# every symbol the module imports must be in the running kernel (ml ld
# would refuse it, or worse): a kernel of another IRIX or machine differs
nm -Bu build/pf.o | awk '{ print $NF }' | sort -u > $W/imports
nm -B /unix | awk '$2 != "U" { print $NF }' | sort -u > $W/kernel
comm -23 $W/imports $W/kernel > $W/missing
if [ -s $W/missing ]; then
	echo "build.sh: symbols the kernel does not have:" >&2
	cat $W/missing >&2; exit 1
fi
echo "module: `wc -l < $W/imports | tr -d ' '` imports, all in /unix"

# pfctl, and the layout check: module and pfctl see the same structures
sh irix/pfctl/build.sh > $W/pfctl.log 2>&1 || { tail -20 $W/pfctl.log; exit 1; }
sh irix/pfctl/layout.sh > $W/layout.log 2>&1 || { tail -20 $W/layout.log; exit 1; }
grep 'kernel and pfctl agree' $W/layout.log
# every rule set parses (pfctl -n needs neither root nor the module). pfctl
# reads /usr/brimbelle/etc/pf.os first and exits 1 while it is not
# installed, as OpenBSD's does; with -n it says "skipping duplicate table
# checks" for each table: any other message is an error of the rules
for f in tests/*.conf etc/*.conf* $K/pf.conf; do
	build/pfctl/pfctl -nf $f > $W/pfctl-n.log 2>&1 || true
	if grep -v -e "^pfctl: /usr/brimbelle/etc/pf.os: No such file or directory\$" \
	    -e ": skipping duplicate table checks for <[^>]*>\$" \
	    $W/pfctl-n.log | grep . > /dev/null; then
		echo "build.sh: pfctl -n $f failed:" >&2; cat $W/pfctl-n.log >&2; exit 1
	fi
done
echo "pfctl -n: `ls tests/*.conf etc/*.conf* $K/pf.conf | wc -l | tr -d ' '` rule sets parse"

rm -rf $S
mkdir -p $S$B/sbin $S$B/lib/pf $S$B/etc $S$B/share/man/man4 \
	$S$B/share/man/man5 $S$B/share/man/man8
cp build/pfctl/pfctl $S$B/sbin/pfctl
strip $S$B/sbin/pfctl
chmod 755 $S$B/sbin/pfctl
cp build/pf.o $S$B/lib/pf/pf.o
chmod 644 $S$B/lib/pf/pf.o
cp $K/pf.conf $S$B/etc/pf.conf
cp upstream/openbsd-8.0/etc/pf.os $S$B/etc/pf.os
# the man pages of OpenBSD 8.0, with the paths of this package
U=upstream/openbsd-8.0
for m in sbin/pfctl/pfctl.8:man8 share/man/man5/pf.conf.5:man5 \
    share/man/man4/pf.4:man4; do
	f=`echo $m | sed 's/:.*//'`
	d=`echo $m | sed 's/.*://'`
	sed -e 's|/etc/pf\.conf|/usr/brimbelle/etc/pf.conf|g' \
	    -e 's|/etc/pf\.os|/usr/brimbelle/etc/pf.os|g' \
	    -e 's|/dev/pf|/hw/pf|g' \
	    -e 's|/sbin/pfctl|/usr/brimbelle/sbin/pfctl|g' \
	    $U/$f > $S$B/share/man/$d/`basename $f`
done
# start script, its rc links (before the network, S30network, so that
# every connection, NFS mounts included, has its state from the start;
# stopped after it, K40network) and its chkconfig flag, off when installed
mkdir -p $S/etc/init.d $S/etc/rc0.d $S/etc/rc2.d $S/etc/config
cp $K/brim_pf.init $S/etc/init.d/brim_pf
chmod 755 $S/etc/init.d/brim_pf
ln -s ../init.d/brim_pf $S/etc/rc2.d/S29brim_pf
ln -s ../init.d/brim_pf $S/etc/rc0.d/K41brim_pf
echo off > $S/etc/config/brim_pf
# the source: the pf-irix archive (OpenBSD's files are in it, unchanged)
mkdir -p $S$B/src/brim_pf
cp $A $K/brim_pf.init $K/pf.conf $S$B/src/brim_pf/
echo "build.sh: stage/brim_pf ready"
