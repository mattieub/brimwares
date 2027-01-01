#!/usr/bin/perl
# transform.pl: mechanical rewriting of the OpenBSD PF sources for IRIX,
# applied at build time to copies (upstream/ stays pristine).
#
# IRIX structures lack members that PF reaches directly:
#   struct mbuf   m_pkthdr (IRIX mbufs have no packet header at all)
#   struct ifnet  if_xname, if_pf_kif, if_groups, if_addrlist
#   struct inpcb  inp_pf_sk
# A macro cannot replace a member name, so "EXPR->member" is rewritten
# into a macro call on EXPR, where EXPR is the whole postfix expression
# before "->": identifiers joined by -> or ., with (...) and [...] groups.
# The macros (pf_compat.h) reach side storage kept by the IRIX layer.
#
# Usage: transform.pl < upstream-file > build-file
use strict;
use warnings;

my %macro = (
	m_pkthdr	=> 'PF_PKTHDR',
	if_xname	=> 'PF_IF_XNAME',
	if_pf_kif	=> 'PF_IF_KIF',
	if_groups	=> 'PF_IF_GROUPS',
	inp_pf_sk	=> 'PF_INP_SK',
	rt_ifidx	=> 'PF_RT_IFIDX',
	rt_labelid	=> 'PF_RT_LABELID',
	so_euid		=> 'PF_SO_EUID',
	so_egid		=> 'PF_SO_EGID',
	so_cpid		=> 'PF_SO_CPID',
);
my $members = join '|', keys %macro;

my $paren;   $paren   = qr/\((?:[^()]++|(??{$paren}))*\)/;
my $bracket; $bracket = qr/\[(?:[^\[\]]++|(??{$bracket}))*\]/;
# a primary expression followed by member accesses and subscripts
my $postfix = qr/(?:[A-Za-z_]\w*|$paren)(?:$bracket|(?:->|\.)[A-Za-z_]\w*(?!\w))*/;

local $/;
my $s = <STDIN>;
my $n = 0;
# pfvar.h includes the IRIX network glue first (pf_irix_net.h).
$n += $s =~ s/^(#define\s+_NET_PFVAR_H_\s*\n)/$1#include <pf_irix_net.h>\n/m;

# Sockaddrs handed to IRIX have no length byte (PF tables use the *_new
# layouts through union sockaddr_union: "x.sin_len" is kept).
$n += $s =~ s/^[ \t]*\w+->sin6?_len = sizeof\(\*\w+\);[ \t]*\n//mg;

# IRIX mbufs: data at m_off from the mbuf, no m_data pointer.
$n += $s =~ s/\b(\w+)->m_data \+= /$1->m_off += /g;
$n += $s =~ s/\b(\w+)->m_data\b/mtod($1, caddr_t)/g;

# PF radix keys start with a length byte: the *_new sockaddr layouts of
# IRIX (pfvar.h union, pf_table.c locals).
$n += $s =~ s{(union pfsockaddr_union \{\n)\tstruct sockaddr\t\tsa;\n\tstruct sockaddr_in\tsin;\n\tstruct sockaddr_in6\tsin6;\n}{$1\tstruct sockaddr_new\tsa;\n\tstruct sockaddr_in_new\tsin;\n\tstruct sockaddr_in6_new\tsin6;\n};
$n += $s =~ s/\bstruct sockaddr_in(6?)(\s+\**tmp)/struct sockaddr_in$1_new$2/g;

# IRIX ifnets have no address list.
$n += $s =~ s/TAILQ_FOREACH\((\w+), &(\w+)->if_addrlist, ifa_list\)/PF_IF_ADDR_FOREACH($1, $2)/g;

# Credentials of the ioctl caller, scheduler hint.
$n += $s =~ s/\bp->p_ucred->cr_ruid\b/pf_irix_cur_ruid()/g;
$n += $s =~ s/\bp->p_p->ps_pid\b/pf_irix_cur_pid()/g;
$n += $s =~ s/ISSET\(READ_ONCE\(curcpu\(\)->ci_schedstate\.spc_schedflags\),\s*SPCF_SHOULDYIELD\)/pf_irix_should_yield()/g;

# GNU named variadic macros (DPFPRINTF in pfvar.h): MIPSpro knows C99 ones.
$n += $s =~ s/\bformat, x\.\.\.\)/...)/g;
$n += $s =~ s/\bformat, ##x\)/__VA_ARGS__)/g;

# Repeat until stable: an EXPR may itself contain a rewritten member.
1 while $s =~ s{($postfix)->($members)\b}{
	my ($e, $m) = ($1, $2);
	$n++;
	"$macro{$m}($e)";
}ge;
print $s;
print STDERR "transform.pl: $n rewrites\n" if $ENV{PF_TRANSFORM_VERBOSE};
