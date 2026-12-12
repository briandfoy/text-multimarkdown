use strict;
use warnings;
use Test::More;

my $class = 'Text::MultiMarkdown';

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

sub heading_ids {
	my( $markdown ) = @_;
	my $html = $class->new->markdown($markdown);
	return $html =~ m/<h\d id="([^"]*)"/g;
	}

done_testing;
