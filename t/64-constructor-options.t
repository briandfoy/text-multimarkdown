use strict;
use warnings;

use Test::More;

use Text::MultiMarkdown;

subtest 'tab_width that is not a number' => sub {
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, $_[0] };
	my $m = Text::MultiMarkdown->new( tab_width => 'wide' );
	is scalar @warnings, 1, 'there is one warning';
	like $warnings[0], qr/tab_width did not look like a decimal number/,
		'the warning is about tab_width';
	is $m->{params}{tab_width}, 4, 'tab_width falls back to 4';
	};

subtest 'unicode_ids is false' => sub {
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, $_[0] };
	my $m = Text::MultiMarkdown->new( unicode_ids => 0, transliterated_ids => 0 );
	is scalar @warnings, 0, 'there are no warnings';
	like $m->markdown( "# Some Heading\n" ), qr/<h1 id="someheading">Some Heading<\/h1>/,
		'the heading gets the default id';
	};

subtest 'disable_definition_lists' => sub {
	my $text = "Apple\n:   A fruit\n";
	my $with    = Text::MultiMarkdown->new->markdown( $text );
	my $without = Text::MultiMarkdown->new( disable_definition_lists => 1 )->markdown( $text );
	like   $with,    qr/<dl>/, 'a definition list converts by default';
	unlike $without, qr/<dl>/, 'a definition list stays text when disabled';
	};

subtest 'images' => sub {
	my $m = Text::MultiMarkdown->new( img_ids => 0 );
	my $html = $m->markdown( "![A picture](pic.png)\n" );
	like   $html, qr/<img src="pic.png" alt="A picture"/, 'the image converts';
	unlike $html, qr/ id="/, 'the image has no id with img_ids off';

	$html = Text::MultiMarkdown->new->markdown( "![](pic.png)\n" );
	like $html, qr/<img src="pic.png" alt=""/, 'an image with no alt text converts';
	};

done_testing();
