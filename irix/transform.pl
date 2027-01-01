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

my $radix = @ARGV && $ARGV[0] eq '--radix';
my $cksum = @ARGV && $ARGV[0] eq '--cksum';

local $/;
my $s = <STDIN>;
my $n = 0;

# OpenBSD's radix tree (PF tables) next to IRIX's: IRIX net/route.h needs
# its own net/radix.h (struct rtentry embeds struct radix_node) and the
# IRIX kernel has rn_*, mask_rnhead... of its own.  OpenBSD's becomes
# net/pf_radix.h + pf_radix.c, every name prefixed (--radix: radix.[ch]).
$n += $s =~ s{<net/radix.h>}{<net/pf_radix.h>}g;
$n += $s =~ s/\b(rn_\w+|rnh_\w+|radix_node_head|radix_node|radix_mask)\b/pf_$1/g;
$n += $s =~ s/\bRNF_(\w+)/PF_RNF_$1/g;
if ($radix) {
	$n += $s =~ s/\b(rm_\w+|rmm_\w+|MKGet|MKFree|mask_rnhead|rtmask_pool)\b/pf_$1/g;
	$n += $s =~ s/\b_NET_RADIX_H_\b/_PF_NET_RADIX_H_/g;
}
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

# in4_cksum.c/in6_cksum.c (--cksum): OpenBSD's struct ipovly (20 bytes)
# instead of IRIX's (4.3BSD, with pointers); the chain length directly,
# not through the side header (they also run outside the hooks).
if ($cksum) {
	$n += $s =~ s/\bstruct ipovly\b/struct pf_ipovly/g;
	$n += $s =~ s{^(#include <netinet/ip.h>\n)}{$1\nstruct pf_ipovly {\t\t/* OpenBSD netinet/ip_var.h */\n\tu_int8_t\tih_x1[9];\n\tu_int8_t\tih_pr;\n\tu_int16_t\tih_len;\n\tstruct in_addr\tih_src;\n\tstruct in_addr\tih_dst;\n};\n}m;
	$n += $s =~ s/\bm->m_pkthdr\.len\b/m_length(m)/g;
}

# pf_cksum_fixup() is "__inline" but called from pf_norm.c: C99 would
# emit no external definition.
$n += $s =~ s/^__inline (void\s+pf_cksum_fixup)/$1/mg;

# IRIX mbufs have no packet header flag: M_PKTHDR is 0 (pf_compat.h), the
# header lives beside the mbuf (pf_irix_pkthdr).  pf_test()'s sanity check
# "m_flags & M_PKTHDR" would panic on every packet (1/1/2027, first
# activation).  build.sh refuses any other such test left after this.
$n += $s =~ s/\(\(\*m0\)->m_flags & M_PKTHDR\) == 0\)/0)\t\/* IRIX: see transform.pl *\//g;

# No reassembly on output.  OpenBSD runs PF before ip_output()/ip6_output()
# fragment; on IRIX the if_output hook sees the fragments already cut, and
# a reassembled packet would reach the driver larger than the MTU.  Local
# outgoing fragments pass as fragments; input (and forwarded traffic) is
# reassembled as on OpenBSD.  Both gates of pf_norm.c, or nothing builds.
if ($s =~ /^pf_normalize_ip6?\(/m) {
	my $g = $s =~ s/if \(!pf_status\.reass\)\n(\t\treturn \(PF_PASS\);\t\/\* no reassembly \*\/)/if (!pf_status.reass || pd->dir == PF_OUT)\t\/* IRIX: transform.pl *\/\n$1/g;
	die "transform.pl: $g reassembly gates in pf_norm.c, 2 expected\n"
	    unless $g == 2;
	$n += $g;
}

# struct pf_addr is 8-aligned on IRIX (its struct in6_addr has a 64-bit
# member, u6_addr64), 4-aligned on OpenBSD: MIPSpro copies it with ld/sd.
# SUNION2PF(su, AF_INET) points at sin_addr, offset 4 of the sockaddr: a
# struct copy from there is an unaligned ld, a kernel panic ("Read Address
# Error" in pfr_walktree for a dynamic address "(ef0)", 1/1/2027).  Copy
# these with bcopy.  build.sh refuses any "= *SUNION2PF" left.
if ($s =~ /^#define SUNION2PF\(/m) {
	my $g = $s =~ s/([\w>.-]+) = \*SUNION2PF\(\s*([^;]*?)\);/bcopy(SUNION2PF($2), &$1,\n\t\t\t    sizeof(struct pf_addr));\t\/* IRIX: transform.pl *\//g;
	die "transform.pl: $g pf_addr copies from SUNION2PF in pf_table.c, 4 expected\n"
	    unless $g == 4;
	$n += $g;
}

# Where a packet was refused: REASON_SET (pfvar.h) also notes the reason,
# file and line (the first one that is not "match"), for pfdev_filter to
# report with "pfctl -x notice", dropped or not (a failed state lookup is
# followed by the rules) (pf_irix.c).  A diagnostic: per module, not per CPU.
if ($s =~ /^#define REASON_SET\(a, x\) \\\n/m) {
	my $g = $s =~ s/^(#define REASON_SET\(a, x\) \\\n\tdo \{ \\\n\t\tif \(\(void \*\)\(a\) != NULL\) \{ \\\n\t\t\t\*\(a\) = \(x\); \\\n)/extern int pf_irix_rs_code, pf_irix_rs_line;\nextern const char *pf_irix_rs_file;\n$1\t\t\tif ((x) != PFRES_MATCH && pf_irix_rs_line == 0) { \\\n\t\t\t\tpf_irix_rs_code = (x); \\\n\t\t\t\tpf_irix_rs_file = __FILE__; \\\n\t\t\t\tpf_irix_rs_line = __LINE__; \\\n\t\t\t} \\\n/m;
	die "transform.pl: REASON_SET not as expected in pfvar.h\n" unless $g == 1;
	$n += $g;
}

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
