#!/usr/bin/perl
# IRIX port of PF: pfctl sources -> IRIX (stdin -> stdout).
#  - IRIX sockaddrs have no length byte (4.3BSD layout);
#  - GNU named variadic macros -> C99 (MIPSpro).
use strict;
local $/;
my $s = <STDIN>;
$s =~ s/^[ \t]*\w+->sin6?_len = sizeof\(\*\w+\);\n//mg;
$s =~ s/\b(\w+)\.ss_len\b/($1.ss_family == AF_INET6 ? sizeof(struct sockaddr_in6) : sizeof(struct sockaddr_in))/g;
$s =~ s/->sa_len != 0/->sa_family != 0/g;
# the module's device: /hw/pf (hwgraph), no /dev/pf link needed
$s =~ s{"/dev/pf"}{"/hw/pf"}g;
# OS fingerprints: installed by the brim_pf package
$s =~ s{"/etc/pf.os"}{"/usr/brimbelle/etc/pf.os"}g;
# IRIX sa_family_t is 16 bits: prototypes OpenBSD writes with u_int8_t for
# an address family must match their sa_family_t definitions
$s =~ s/(geticmp(?:type|code)by(?:number|name)\([^;]*?)u_int8_t\);/${1}sa_family_t);/g;
$s =~ s/(expand_label(?:_addr)?\((?:const )?char \*, (?:char \*, )?size_t, (?:const char \*, )?)u_int8_t,/${1}sa_family_t,/g;
$s =~ s/(struct pf_rule_addr \*, )u_int8_t(, u_int8_t, int\);)/${1}sa_family_t$2/g;
# protocol names: IRIX /etc/protocols lacks some of OpenBSD's (icmp6...)
$s =~ s/\bgetprotobyname\(/pf_irix_getprotobyname(/g;
# no interface groups on IRIX sockets (compat.c answers ENOTTY)
$s =~ s/\bioctl\((\w+), SIOCGIFGMEMB,/pf_irix_ifgmemb($1, SIOCGIFGMEMB,/g;
$s =~ s/,\s*v\.\.\.\)/, ...)/g;
$s =~ s/,\s*##\s*v\)/, __VA_ARGS__)/g;
print $s;
