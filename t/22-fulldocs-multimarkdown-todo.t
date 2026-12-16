use strict;
use warnings;
use Test::More;
use FindBin qw($Bin);
use File::Spec::Functions qw(catfile);

use lib qq($Bin/lib);
use TestUtils;

my $class = 'Text::MultiMarkdown';
my @methods = qw(markdown to_html);

subtest 'sanity' => sub {
	use_ok($class) or BAIL_OUT( "Could not compile $class: Stopping" );
	can_ok $class, @methods;
	};

# The output is compared after both sides are parsed and written back
# out the same way, so the randomly encoded entities of an obfuscated
# email address don't matter and HTML::Tidy isn't needed.
my $docsdir = "$Bin/docs-multimarkdown-todo";
my @files = sort( get_files($docsdir) );

# These are known broken. Anything here that starts passing shows up
# as a passing TODO test.
my %broken = map { $_ => 1 } qw(
	Amps_and_angle_encoding
	);

subtest 'files' => sub {
	foreach my $file ( @files ) {
		subtest $file => sub {
			my $m = Text::MultiMarkdown->new;
			isa_ok $m, $class;

			my $html     = $m->markdown( slurp( catfile $docsdir, "$file.text" ) );
			my $expected = slurp( catfile $docsdir, "$file.html" );

			local $TODO = 'This is known broken' if $broken{$file};
			difftest( canonical_html($html), canonical_html($expected), "Docs test: $file" );
			};
		}
	};

done_testing();
