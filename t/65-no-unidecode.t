use strict;
use warnings;

use Test::More;

# Pretend Text::Unidecode isn't installed, before Text::MultiMarkdown
# looks for it.
BEGIN {
	unshift @INC, sub {
		die "Can't locate Text/Unidecode.pm (hidden by this test)\n"
			if $_[1] eq 'Text/Unidecode.pm';
		return;
		};
	}

use Text::MultiMarkdown;

subtest 'transliterated_ids without Text::Unidecode' => sub {
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, $_[0] };
	my $m = Text::MultiMarkdown->new( transliterated_ids => 1 );
	is scalar @warnings, 1, 'there is one warning';
	like $warnings[0], qr/Need Text::Unidecode to transliterate labels/,
		'the warning says Text::Unidecode is needed';

	my $html = $m->markdown( "# My Heading\n" );
	like $html, qr/<h1 id="myheading">My Heading<\/h1>/,
		'the heading gets the default id';
	};

done_testing();
