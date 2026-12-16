use strict;
use warnings;
use Test::More;
use FindBin qw($Bin);
use File::Spec::Functions qw(catfile);

use lib qq($Bin/lib);
use TestUtils;

# The maruku (Ruby) test cases. The output is compared after both
# sides are parsed and written back out the same way, so quoting,
# entities, and whitespace don't matter and HTML::Tidy isn't needed.
my $docsdir = "$Bin/docs-maruku-unittest";
my @files = sort( get_files($docsdir) );

# These use maruku features, or maruku output, that this module
# doesn't match: header ids, cell styles, abbreviations, and others.
# Anything here that starts passing shows up as a passing TODO test.
my %different = map { $_ => 1 } qw(
	abbreviations bug_def bug_table code entities escaping extra_dl
	extra_header_id extra_table1 footnotes headers hrule html2 ie images
	images2 inline_html links list2 list4 lists lists11 lists7 lists7b
	lists8 lists9 lists_after_paragraph lists_ol loss misc_sw smartypants
	syntax_hl table_attributes test xml
	);

subtest sanity => sub {
	use_ok('Text::MultiMarkdown');
	};

subtest files => sub {
	foreach my $file ( @files ) {
		subtest $file => sub {
			my( $expected_file ) =
				grep { -f }
				map { catfile $docsdir, "$file.$_" }
				qw(html xhtml);
			ok defined $expected_file, "there is an expected output file for <$file>"
				or return;

			my $m = Text::MultiMarkdown->new(
				use_metadata => 0,
				heading_ids  => 0, # Remove MultiMarkdown behavior change in <hX> tags.
				img_ids      => 0, # Remove MultiMarkdown behavior change in <img> tags.
				);
			my $html     = $m->markdown( slurp( catfile $docsdir, "$file.text" ) );
			my $expected = slurp( $expected_file );

			local $TODO = 'maruku does this differently' if $different{$file};
			difftest( canonical_html($html), canonical_html($expected), "Docs test: $file" );
			};
		}
	};

done_testing();
