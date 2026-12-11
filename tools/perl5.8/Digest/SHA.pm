# Digest::SHA stand-in for the Nekoware perl 5.8.9, which lacks it (core
# module only since perl 5.10). Build time only (curl test suite): sha256()
# by the openssl command found in PATH.
package Digest::SHA;
use strict;
use Exporter;
use vars qw(@ISA @EXPORT_OK);
@ISA = qw(Exporter);
@EXPORT_OK = qw(sha256 sha256_hex);

sub sha256 {
    my ($data) = @_;
    my $tmp = "sha256-$$.tmp";
    open(my $fh, '>:raw', $tmp) or die "Digest::SHA: $tmp: $!";
    print $fh $data;
    close($fh);
    my $out = `openssl dgst -sha256 -binary $tmp`;
    unlink($tmp);
    die "Digest::SHA: openssl dgst failed" if length($out) != 32;
    return $out;
}

sub sha256_hex {
    return unpack('H*', sha256(@_));
}

1;
