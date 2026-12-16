use strict;
use warnings;

use Test::More;

use Text::MultiMarkdown;

# new is "ref $class || $class", so it works on the class and on an
# object of the class
subtest 'new with the package name' => sub {
	my $m = Text::MultiMarkdown->new;
	isa_ok $m, 'Text::MultiMarkdown';
	};

subtest 'new with a blessed hash reference' => sub {
	my $object = bless {}, 'Text::MultiMarkdown';
	my $m = $object->new;
	isa_ok $m, 'Text::MultiMarkdown';
	isnt $m, $object, 'new makes a different object';
	};

# A reference-style link reaches _GenerateAnchor without a URL, title,
# or attributes, so call it directly to see that ones it gets win over
# the heading's cross-reference.
subtest '_GenerateAnchor with a URL, title, and attributes' => sub {
	my $m = Text::MultiMarkdown->new;
	$m->{_crossrefs}{intro} = '#intro';
	$m->{_titles}{intro}    = 'Intro';

	my $html = $m->_GenerateAnchor(
		'[the intro][intro]', 'the intro', 'intro',
		'http://example.com/', 'A title', ' class="special"',
		);
	like $html, qr/href="http:\/\/example\.com\/"/, 'the given URL wins';
	like $html, qr/title="A title"/, 'the given title wins';
	like $html, qr/class="special"/, 'the given attributes stay';
	};

done_testing();
