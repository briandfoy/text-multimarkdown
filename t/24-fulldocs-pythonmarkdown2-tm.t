use strict;
use warnings;
use Test::More;
use FindBin qw($Bin);

use lib qq($Bin/lib);
use TestUtils;


my $class = 'Text::MultiMarkdown';
my @methods = qw(markdown to_html);

subtest 'sanity' => sub {
	use_ok($class) or BAIL_OUT( "Could not compile $class: Stopping" );
	can_ok $class, @methods;
	};

# These use python-markdown2 extras, or its footnote markup, that this
# module doesn't have, or they show bugs that aren't fixed yet.
# Anything here that starts passing shows up as a passing TODO test.
my %different = map { $_ => 1 } qw(
	basic_safe_mode basic_safe_mode_escape code_safe_emphasis
	emacs_head_vars emacs_tail_vars footnotes footnotes_letters
	footnotes_markup footnotes_safe_mode_escape
	issue2_safe_mode_borks_markup link_patterns link_patterns_double_hit
	link_patterns_edge_cases mismatched_footnotes syntax_color
	tricky_anchors
	);

subtest 'files' => sub {
	tidy();

	my $m = Text::MultiMarkdown->new(
		use_metadata => 0,
		heading_ids  => 0, # Remove MultiMarkdown behavior change in <hX> tags.
		img_ids      => 0, # Remove MultiMarkdown behavior change in <img> tags.
		);

	my $docsdir = "$Bin/docs-pythonmarkdown2-tm-cases-pass";
	my @files = get_files($docsdir);

	foreach my $file ( @files ) {
		subtest $file => sub {
			local $TODO = 'python-markdown2 does this differently' if $different{$file};
			run_tests( $m, $docsdir, $file );
			};
		}
	};

done_testing();
