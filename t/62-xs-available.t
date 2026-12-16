use strict;
use warnings;

use File::Path qw(make_path);
use File::Spec::Functions qw(catdir catfile);
use File::Temp qw(tempdir);
use Test::More;

# Fake XS modules go first in @INC, so these tests work whether or not
# the real ones are installed: a 6 that works and records what it was
# given, and a 7 with no version and none of the function
# Text::MultiMarkdown calls.
my $dir;
BEGIN {
	$dir = tempdir( CLEANUP => 1 );

	my %fakes = (
		6 => <<'HERE',
package Text::MultiMarkdown6::XS;
our $VERSION = '6.001';
our @calls;
sub multimarkdown6 { push @calls, [ @_ ]; "xs6: $_[0]" }
1;
HERE
		7 => <<'HERE',
package Text::MultiMarkdown7::XS;
1;
HERE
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

sub warnings_from {
	my( $code ) = @_;
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, $_[0] };
	my $result = $code->();
	return ( $result, @warnings );
	}

subtest 'markdown function with version 6' => sub {
	@Text::MultiMarkdown6::XS::calls = ();
	my( $html, @warnings ) = warnings_from( sub {
		markdown( "# Title\n", { multimarkdown_version => 6, smart => 1 } )
		} );
	is $html, "xs6: # Title\n", 'the XS function converts the text';
	is scalar @warnings, 0, 'there are no warnings';
	is_deeply $Text::MultiMarkdown6::XS::calls[0][1], { smart => 1 },
		'the XS function gets the options without multimarkdown_version';
	};

subtest 'markdown method with version 6' => sub {
	@Text::MultiMarkdown6::XS::calls = ();
	my $m = Text::MultiMarkdown->new( multimarkdown_version => 6, notes => 0 );
	is $m->markdown( "text\n" ), "xs6: text\n", 'the XS function converts the text';
	is_deeply $Text::MultiMarkdown6::XS::calls[0][1], { notes => 0 },
		'the XS function gets the constructor options';
	};

subtest 'multimarkdown function with version 6' => sub {
	@Text::MultiMarkdown6::XS::calls = ();
	my $html = multimarkdown( "text\n", { multimarkdown_version => 6, notes => 0 } );
	is $html, "xs6: text\n", 'the XS function converts the text';
	is_deeply $Text::MultiMarkdown6::XS::calls[0][1], { notes => 0 },
		'the XS function gets the options without multimarkdown_version or encoding';
	};

subtest 'version 7 module with no version or function' => sub {
	my( $html, @warnings ) = warnings_from( sub {
		markdown( "# Title\n", { multimarkdown_version => 7 } )
		} );
	like $html, qr/<h1 id="title">Title<\/h1>/, 'this module converts the text';
	is scalar @warnings, 1, 'there is one warning';
	like $warnings[0], qr/Text::MultiMarkdown7::XS 7\.001 or later, but with no version is installed/,
		'the warning says the module has no version';
	};

done_testing();
