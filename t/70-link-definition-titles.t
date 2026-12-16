use strict;
use warnings;
use Test::More;

my $class = 'Text::MultiMarkdown';
use_ok $class or BAIL_OUT( "Could not load $class" );

# A link definition's title can be in double quotes, single quotes,
# or parentheses, as in Markdown 1.0.2.
my @cases = (
	[ 'double quotes',      q("link syntax"),  q(title="link syntax") ],
	[ 'single quotes',      q('link syntax'),  q(title="link syntax") ],
	[ 'parentheses',        q((link syntax)),  q(title="link syntax") ],
	[ 'apostrophe inside',  q("Bob's page"),   q(title="Bob's page") ],
	[ 'quote inside',       q('a "b" c'),      q(title="a &quot;b&quot; c") ],
	);

foreach my $case ( @cases ) {
	my( $label, $title, $expected ) = @$case;
	subtest $label => sub {
		my $html = $class->new->markdown( "A [link][id].\n\n[id]: http://example.com/ $title\n" );
		like   $html, qr/\Q$expected\E/, 'the title is in the link';
		unlike $html, qr/\[id\]/, 'the definition is not in the text';
		};
	}

done_testing();
