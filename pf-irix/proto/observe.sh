#!/bin/sh
# Generate known traffic and snapshot /hw/pfproto around each kind,
# to see what each interception point is shown.  Runs as claude.
# Usage: sh observe.sh [peer-ipv4]   (default: the IPv4 default gateway)
# IPv6 traffic goes to the IPv6 default router (link-local, on ef0).
S=/hw/pfproto
[ -r $S ] || { echo "$S missing: module not loaded?"; exit 1; }
cd `dirname $0`
PEER=${1:-`/usr/etc/netstat -rn | awk '$1 == "default" {print $2; exit}'`}
PEER6=`/usr/etc/netstat -rn -f inet6 | awk '$1 == "default" {print $2"%25"$NF; exit}'`
snap() { echo "---- $1"; cat $S; }

snap "baseline"
/usr/etc/ping -c 3 127.0.0.1 >/dev/null 2>&1
snap "after 3 pings on lo0 (127.0.0.1)"
/usr/etc/ping -c 2 -s 4000 $PEER >/dev/null 2>&1
snap "after 2 pings of 4000 bytes to $PEER (fragments both ways)"
/usr/bin/perl inet4.pl $PEER
snap "after AF_INET TCP + UDP to $PEER (inet4.pl)"
curl -s -o /dev/null --max-time 20 http://$PEER/ 2>/dev/null
snap "after one HTTP request to $PEER (curl)"
curl -6 -s -o /dev/null --max-time 10 'http://[::1]/' 2>/dev/null
snap "after a TCP attempt to [::1]:80 (lo0, IPv6)"
[ -n "$PEER6" ] && curl -6 -s -o /dev/null --max-time 20 "http://[$PEER6]/" 2>/dev/null
snap "after one HTTP request to [$PEER6] (IPv6 on ef0)"
