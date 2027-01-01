#!/bin/sh
# Generate known traffic and snapshot /hw/pfproto around each kind,
# to see what ipf_process is shown.  Runs as claude (no root needed).
# Usage: sh observe.sh [peer-ipv4]   (default: the default gateway)
S=/hw/pfproto
[ -r $S ] || { echo "$S missing: module not loaded?"; exit 1; }
PEER=${1:-`/usr/etc/netstat -rn | awk '$1 == "default" {print $2; exit}'`}
snap() { echo "---- $1"; cat $S; }

snap "baseline"
/usr/etc/ping -c 3 127.0.0.1 >/dev/null 2>&1
snap "after 3 pings on lo0 (127.0.0.1)"
/usr/etc/ping -c 3 198.51.100.22 >/dev/null 2>&1
snap "after 3 pings to our own ef0 address"
/usr/etc/ping -c 3 $PEER >/dev/null 2>&1
snap "after 3 pings to $PEER"
/usr/etc/ping -c 2 -s 4000 $PEER >/dev/null 2>&1
snap "after 2 pings of 4000 bytes to $PEER (fragments both ways)"
curl -s -o /dev/null --max-time 20 http://$PEER/ 2>/dev/null
snap "after one HTTP request to $PEER (TCP)"
