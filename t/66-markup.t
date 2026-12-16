use strict;
use warnings;

use Test::More;

use Text::MultiMarkdown;

sub convert {
	my( $text, %options ) = @_;
	Text::MultiMarkdown->new( %options )->markdown( $text );
	}

subtest 'footnotes' => sub {
	my $html = convert( "Text[^missing].\n" );
	like $html, qr/Text\./, 'a reference to a missing footnote is dropped';
	unlike $html, qr/class="footnote/, 'there is no footnote link';

	$html = convert( <<'HERE' );
Quoted[^quote].

[^quote]: A note.

    > A quotation.
HERE
	like $html, qr/<blockquote>/, 'a footnote can end with a block quote';

	$html = convert( "Some text\n\n</footnote> after\n" );
	like $html, qr{<p></footnote> after</p>},
		'a paragraph that starts with a closing footnote tag keeps its <p>';
	};

subtest 'metadata' => sub {
	my $html = convert( "Bibliography Title: Sources\n\nText.\n", use_metadata => 1 );
	like $html, qr/Text\./, 'the text converts';

	my $m = Text::MultiMarkdown->new( use_metadata => 1 );
	$m->markdown( "Bibliography Title: Sources   \n\nText.\n" );
	is $m->{bibliography_title}, 'Sources', 'the bibliography title comes from the metadata';

	$html = convert( "Use WikiLinks: 0\n\nA WikiWord here.\n", use_metadata => 1 );
	unlike $html, qr/<a href=/, 'Use WikiLinks: 0 leaves wiki words alone';
	};

subtest 'tables' => sub {
	my $html = convert( <<'HERE' );
[A caption]
| Left | Middle | Decimal |
| :--- | :----: | .------ |
| a    | b      | 1.5     |
HERE
	like $html, qr/<caption>A caption<\/caption>/, 'a caption without an id converts';
	like $html, qr/<col align="left"/,   'a column aligns left';
	like $html, qr/<col align="center"/, 'a column aligns center';
	like $html, qr/<col align="char"/,   'a column aligns on a character';

	$html = convert( <<'HERE' );
|   | A | B |
| - | - | - |
| Row | 1 | 2 |
HERE
	like $html, qr/<th>Row<\/th>/, 'an empty first header cell makes row headers';

	$html = convert( <<'HERE' );
| Amount |
| -----. |
| 2.50   |
HERE
	like $html, qr/<col align="char"/, 'a column that ends with a period aligns on a character';
	};

subtest 'citations' => sub {
	my $html = convert( "See [][#nowhere].\n" );
	like $html, qr/<span class="externalcitation"> \(<a id="nowhere">nowhere<\/a>\)<\/span>/,
		'a citation with no reference is external';

	$html = convert( "See [p. 5][#nowhere].\n" );
	like $html, qr/<span class="locator">p\. 5<\/span>/,
		'an external citation keeps its locator';
	};

done_testing();
