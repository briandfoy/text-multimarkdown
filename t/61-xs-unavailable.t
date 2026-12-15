use strict;
use warnings;

use File::Path qw(make_path);
use File::Spec::Functions qw(catdir catfile);
use File::Temp qw(tempdir);
use Test::More;

# Fake XS modules go first in @INC, so these tests work whether or not
# the real ones are installed: one that dies when it loads, and one
# that is too old to have the function Text::MultiMarkdown calls.
my $dir;
BEGIN {
	$dir = tempdir( CLEANUP => 1 );

	my %fakes = (
		6 => qq{package Text::MultiMarkdown6::XS;\ndie "Can't load the shared object\\n";\n},
		7 => qq{package Text::MultiMarkdown7::XS;\nour \$VERSION = '7.000';\n}
			. qq{sub multimarkdown { 'old' }\n1;\n},
		);

	foreach my $version ( keys %fakes ) {
		my $lib = catdir( $dir, 'Text', "MultiMarkdown$version" );
		make_path( $lib );
		my $path = catfile( $lib, 'XS.pm' );
		open my $fh, '>', $path or die "Could not write $path: $!";
		print {$fh} $fakes{$version};
		close $fh;
		}

	unshift @INC, $dir;
	}

use Text::MultiMarkdown qw(markdown multimarkdown);

my $text = qq{# Title\n\nA "quote".\n};
my $perl = markdown( $text );

sub warnings_from {
	my( $code ) = @_;
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, @_ };
	my $result = $code->();
	return( $result, @warnings );
	}

subtest 'a module that does not load' => sub {
	my( $html, @warnings ) = warnings_from(
		sub { markdown( $text, { multimarkdown_version => 6 } ) } );
	is( $html, $perl, 'falls back to this module' );
	is( scalar @warnings, 1, 'one warning' );
	like( $warnings[0],
		qr/multimarkdown_version <6> needs Text::MultiMarkdown6::XS, which did not load/,
		'the warning says the module did not load' );
	like( $warnings[0], qr/\(Can't load the shared object\)/, 'the warning has the error' );
	like( $warnings[0], qr/Reinstalling it might fix that/, 'the warning says what to do' );
	like( $warnings[0], qr/at \Q$0\E line/, 'the warning is from the caller' );

	( $html, @warnings ) = warnings_from(
		sub { multimarkdown( $text, { multimarkdown_version => 6 } ) } );
	is( $html, $perl, 'multimarkdown falls back too' );
	is( scalar @warnings, 0, 'no second warning for the same version' );
	};

subtest 'a module that is too old' => sub {
	my( $html, @warnings ) = warnings_from(
		sub { markdown( $text, { multimarkdown_version => 7 } ) } );
	is( $html, $perl, 'falls back to this module' );
	is( scalar @warnings, 1, 'one warning' );
	like( $warnings[0],
		qr/multimarkdown_version <7> needs Text::MultiMarkdown7::XS 7\.001 or later, but 7\.000 is installed/,
		'the warning says the module is too old' );
	like( $warnings[0], qr/Upgrade it from CPAN/, 'the warning says what to do' );
	like( $warnings[0], qr/ignores the options meant for Text::MultiMarkdown7::XS/,
		'the warning says what is lost' );
	};

done_testing();
