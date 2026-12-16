use strict;
use warnings;

use Test::More;

use Text::MultiMarkdown qw(markdown multimarkdown);

# markdown() carps and returns nothing for arguments it doesn't know
my $m = Text::MultiMarkdown->new;

my @cases = (
	[ 'no arguments',                         [] ],
	[ 'a reference as the text',              [ \ 'text' ] ],
	[ 'a class and a reference',              [ 'Text::MultiMarkdown', [] ] ],
	[ 'text and a string',                    [ 'text', 'other' ] ],
	[ 'an object and a reference',            [ $m, [] ] ],
	[ 'a class, a reference, and a hash',     [ 'Text::MultiMarkdown', [], {} ] ],
	[ 'a class, text, and an array',          [ 'Text::MultiMarkdown', 'text', [] ] ],
	[ 'text, text, and a hash',               [ 'text', 'text', {} ] ],
	[ 'an object, a reference, and a hash',   [ $m, [], {} ] ],
	[ 'an object, text, and an array',        [ $m, 'text', [] ] ],
	[ 'four arguments',                       [ 'a', 'b', 'c', 'd' ] ],
	);

foreach my $case ( @cases ) {
	my( $label, $args ) = @$case;
	subtest $label => sub {
		my @warnings;
		local $SIG{__WARN__} = sub { push @warnings, $_[0] };
		my @result = Text::MultiMarkdown::markdown( @$args );
		is scalar @result, 0, 'markdown returns nothing';
		is scalar @warnings, 1, 'there is one warning';
		like $warnings[0], qr/Unrecognized arguments for markdown\(\)/,
			'the warning says the arguments are wrong';
		};
	}

subtest 'object with options for this call' => sub {
	my $html = $m->markdown( "Some text\n", { empty_element_suffix => '>' } );
	like $html, qr/<p>Some text<\/p>/, 'the text converts';
	};

subtest 'multimarkdown with no arguments' => sub {
	my $ok = eval { multimarkdown(); 1 };
	ok ! $ok, 'multimarkdown dies';
	like $@, qr/Give the text/, 'the error says what to give';
	};

done_testing();
