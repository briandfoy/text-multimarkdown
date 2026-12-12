use strict;
use warnings;
use Test::More;

my $class = 'Text::MultiMarkdown';

# t/corpus checks these warnings; keep this file quiet
$SIG{__WARN__} = sub { warn @_ unless $_[0] =~ /\ADuplicate id / };

subtest 'sanity' => sub {
	use_ok $class or BAIL_OUT("$class did not compile. Stopping");
	};

subtest 'same label from different text' => sub {
	# From bobtfish/text-multimarkdown#19
	my $markdown = <<'MARKDOWN';
Foo
---

8.2 Foo
-------
MARKDOWN

	is_deeply [ heading_ids($markdown) ], [ qw(foo foo-1) ], 'ids are unique';
	};

subtest 'same text three times' => sub {
	my $markdown = <<'MARKDOWN';
# Foo

# Foo

# Foo
MARKDOWN

	is_deeply [ heading_ids($markdown) ], [ qw(foo foo-1 foo-2) ], 'ids are unique';
	};

subtest 'suffixed label already taken' => sub {
	my $markdown = <<'MARKDOWN';
# Foo-1

# Foo

# Foo
MARKDOWN

	is_deeply [ heading_ids($markdown) ], [ qw(foo-1 foo foo-2) ], 'ids are unique';
	};

subtest 'cross-references' => sub {
	my $markdown = <<'MARKDOWN';
# Foo

# Foo

See [Foo][] and [second][foo-1].
MARKDOWN

	my $html = $class->new->markdown($markdown);
	like $html, qr/<a href="#foo"[^>]*>Foo<\/a>/,      'heading text goes to the first heading';
	like $html, qr/<a href="#foo-1"[^>]*>second<\/a>/, 'suffixed id goes to the second heading';
	};

subtest 'ids reset between documents' => sub {
	my $m = $class->new;
	my $markdown = "# Foo\n";

	my @first  = $m->markdown($markdown) =~ m/<h\d id="([^"]*)"/g;
	my @second = $m->markdown($markdown) =~ m/<h\d id="([^"]*)"/g;

	is_deeply \@first,  [ 'foo' ], 'first document';
	is_deeply \@second, [ 'foo' ], 'second document starts over';
	};

subtest 'images with the same alt text' => sub {
	my $markdown = <<'MARKDOWN';
![Foo](a.png)

![Foo](b.png)
MARKDOWN

	my $html = $class->new->markdown($markdown);
	is_deeply [ tag_ids($html, 'img') ], [ qw(foo foo-1) ], 'image ids are unique';
	};

subtest 'heading and image with the same text' => sub {
	my $markdown = <<'MARKDOWN';
# Foo

![Foo](a.png)
MARKDOWN

	my $html = $class->new->markdown($markdown);
	is_deeply [ tag_ids($html, 'h1')  ], [ 'foo' ],   'heading keeps the label';
	is_deeply [ tag_ids($html, 'img') ], [ 'foo-1' ], 'image gets a suffix';
	};

subtest 'tables with the same caption label' => sub {
	my $markdown = <<'MARKDOWN';
[Prices][prices]
| Item | Cost |
| ---- | ---- |
| Tea  | 1    |

[More prices][prices]
| Item | Cost |
| ---- | ---- |
| Milk | 2    |
MARKDOWN

	my $html = $class->new->markdown($markdown);
	is_deeply [ tag_ids($html, 'caption') ], [ qw(prices prices-1) ], 'caption ids are unique';
	};

subtest 'images without ids do not use up labels' => sub {
	my $markdown = <<'MARKDOWN';
# Foo

![Foo](a.png)

# Foo
MARKDOWN

	my $html = $class->new( img_ids => 0 )->markdown($markdown);
	is_deeply [ tag_ids($html, 'h1')  ], [ qw(foo foo-1) ], 'heading ids';
	is_deeply [ tag_ids($html, 'img') ], [ ],               'no image ids';
	};

sub tag_ids {
	my( $html, $tag ) = @_;
	return $html =~ m/<$tag\b[^>]*?\bid="([^"]*)"/g;
	}

sub heading_ids {
	my( $markdown ) = @_;
	my $html = $class->new->markdown($markdown);
	return $html =~ m/<h\d id="([^"]*)"/g;
	}

done_testing;
