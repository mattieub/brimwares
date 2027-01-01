#!/bin/sh
# nat-route-check.sh : côté octane (compte sans privilèges) de l essai
# tests/nat-route.conf. Les ports traduits se lisent ensuite dans
# « pfctl -s states » (root). Le côté entrant (rdr-to, reply-to) se teste
# depuis une autre machine du réseau.
echo "== NAT TCP (443, ports 61000-61099)"
curl -4 -s -o /dev/null -m 15 -w "https openbsd.org : %{http_code}\n" https://www.openbsd.org/
echo "== NAT UDP (DNS vers 198.51.100.1, ports 61100-61199)"
/usr/sbin/dig +short +tries=1 +time=5 www.openbsd.org @198.51.100.1
echo "== NAT ICMP (identifiant traduit)"
/usr/etc/ping -c 3 198.51.100.1 | tail -2
echo "== route-to par le routeur (http openbsd.org, doit marcher)"
curl -4 -s -o /dev/null -m 15 -w "http openbsd.org : %{http_code}\n" http://199.185.178.80/
echo "== route-to par un saut absent (8080, doit échouer ; .250 dans arp -a)"
curl -4 -s -o /dev/null -m 8 http://199.185.178.80:8080/; echo "curl : code $?"
/usr/etc/arp -a | /usr/bin/grep -e "\.250)" -e "\.251)"
echo "== journal"
/usr/bin/grep "pf:" /var/adm/SYSLOG | tail -5
