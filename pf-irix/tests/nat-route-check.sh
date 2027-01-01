#!/bin/sh
# nat-route-check.sh: the Octane side (unprivileged account) of the
# tests/nat-route.conf test.  The translated ports are then read in
# "pfctl -s states" (root).  The inbound side (rdr-to, reply-to) is tested
# from another machine of the network.
R=${ROUTER:-198.51.100.1}
echo "== TCP NAT (443, ports 61000-61099)"
curl -4 -s -o /dev/null -m 15 -w "https openbsd.org: %{http_code}\n" https://www.openbsd.org/
echo "== UDP NAT (DNS to $R, ports 61100-61199)"
/usr/sbin/dig +short +tries=1 +time=5 www.openbsd.org @$R
echo "== ICMP NAT (identifier translated)"
/usr/etc/ping -c 3 $R | tail -2
echo "== route-to through the router (http openbsd.org, must work)"
curl -4 -s -o /dev/null -m 15 -w "http openbsd.org: %{http_code}\n" http://199.185.178.80/
echo "== route-to through a missing hop (8080, must fail; .250 in arp -a)"
curl -4 -s -o /dev/null -m 8 http://199.185.178.80:8080/; echo "curl: code $?"
/usr/etc/arp -a | /usr/bin/grep -e "\.250)" -e "\.251)"
echo "== log"
/usr/bin/grep "pf:" /var/adm/SYSLOG | tail -5
