#!/bin/sh
# build.sh: build XML::Parser 2.61 (the Perl interface to the expat XML
# parser) for brim_perl_xml_parser, with the compiler and flags of
# brim_perl (MIPSpro), against brim_expat; intltool (brim_intltool)
# needs it. Its Makefile.PL needs File::ShareDir::Install, and the
# module File::ShareDir (its encoding maps are in a share directory).
# See tools/perlmod.sh.
P=brim_perl_xml_parser
N=XML-Parser
V=2.61
PERLSTAGE="brim_perl_file_sharedir_install:File::ShareDir::Install
	brim_perl_class_inspector:Class::Inspector
	brim_perl_file_sharedir:File::ShareDir"
# EXPATLIBPATH, EXPATINCPATH: the expat of brim_expat.
# LDDLFLAGS: those of perl (perl -V:lddlflags) and the run path of
#   /usr/brimbelle/lib32, where libexpat.so.2 is (rld does not look
#   there by itself, and MakeMaker gives no run path on IRIX).
MPL='EXPATLIBPATH=/usr/brimbelle/lib32 EXPATINCPATH=/usr/brimbelle/include
	LDDLFLAGS="-n32 -shared -L/usr/brimbelle/lib32 -rpath /usr/brimbelle/lib32"'
# Devel::CheckLib (in Makefile.PL) runs a program linked to libexpat.so.2
# without a run path: rld must find the library
MPLENV=LD_LIBRARYN32_PATH=/usr/brimbelle/lib32
D=${BRIM:-$HOME/brimbelle}
. $D/tools/perlmod.sh

# the staged module: a document in UTF-8 parsed with the handlers
# (elements, attributes, text), the Tree style, an error with its line,
# a document in ISO-8859-15 (its encoding map, iso-8859-15.enc, found in
# the share directory by File::ShareDir: 0xA4 is the euro sign), and the
# version of expat
printf '<?xml version="1.0" encoding="UTF-8"?>\n<doc lang="fr">\n <p n="1">Un \303\251t\303\251 \303\240 la fen\303\252tre</p>\n <p n="2">3 \303\227 7 = 21 \342\202\254</p>\n</doc>\n' > t.xml
printf '<doc>\n <p>open\n</doc>\n' > bad.xml
printf '<?xml version="1.0" encoding="ISO-8859-15"?>\n<p>21 \244, \351t\351</p>\n' > l9.xml
cat > t.pl <<'EOP'
use strict;
use warnings;
use XML::Parser;
binmode STDOUT, ':utf8';
my ($n, $text, %attr) = (0, '');
my $p = XML::Parser->new(Handlers => {
	Start => sub { my ($e, $el, %a) = @_; $n++; $attr{"$el.$_"} = $a{$_} for keys %a },
	Char => sub { $text .= $_[1] },
});
$p->parsefile('t.xml');
$text =~ s/\s+/ /g;
print "elements: $n\n";
print "attributes: ", join(' ', map { "$_=$attr{$_}" } sort keys %attr), "\n";
print "text:$text\n";
my $tree = XML::Parser->new(Style => 'Tree')->parsefile('t.xml');
print "tree: $tree->[0], ", scalar(grep { ref } @{$tree->[1]}), " children\n";
eval { XML::Parser->new->parsefile('bad.xml') };
(my $err = $@) =~ s/\s+/ /g;
print "error: $err\n";
my $l9 = '';
XML::Parser->new(Handlers => { Char => sub { $l9 .= $_[1] } })->parsefile('l9.xml');
print "latin-9: $l9\n";
print "encodings: ", join(' ', grep { -f "$_/iso-8859-15.enc" } @XML::Parser::Expat::Encoding_Path), "\n";
print "expat: ", XML::Parser::Expat::expat_version(), "\n";
EOP
perl t.pl > t.out 2>&1 || { cat t.out >&2; exit 1; }
cat t.out
egrep '^elements: 3$' t.out > /dev/null &&
	egrep '^attributes: doc.lang=fr p.n=2$' t.out > /dev/null &&
	egrep "^text: Un `printf '\303\251'`t`printf '\303\251'` `printf '\303\240'` la fen`printf '\303\252'`tre 3 `printf '\303\227'` 7 = 21 `printf '\342\202\254'` \$" t.out > /dev/null &&
	egrep '^tree: doc, ' t.out > /dev/null &&
	egrep '^error: .*mismatched tag at line 3' t.out > /dev/null &&
	egrep "^latin-9: 21 `printf '\342\202\254'`, `printf '\303\251'`t`printf '\303\251'`\$" t.out > /dev/null &&
	egrep "^encodings: $S$SA/auto/share/dist/XML-Parser\$" t.out > /dev/null &&
	egrep '^expat: expat_2\.11\.0$' t.out > /dev/null ||
	{ echo "build.sh: XML::Parser gave a wrong answer" >&2; exit 1; }
cd $S
find . \( -type f -o -type l \) -print | sort
