use warnings;
use strict;

use Encode;
use File::Spec::Functions qw(catfile);
use List::Util qw(uniq);
use Test::More;

our $TIDY = eval { require HTML::Tidy };

BEGIN {
	eval { require Text::Diff; };
	if (!$@) {
		*difftest = sub {
			my ($got, $expected, $testname) = @_;
			$got .= "\n";
			$expected .= "\n";
			if ($got eq $expected) {
				pass($testname);
				return 1;
			}
			print "=" x 80 . "\nTest <$testname> DIFFERENCES: + = processed version from .text, - = template from .html\n";
			print encode('utf8', Text::Diff::diff(\$expected => \$got, { STYLE => "Unified" }) . "\n");
			fail($testname);
			return 0;
		};
	}
	else {
		warn("Install Text::Diff for more helpful failure messages! ($@)");
		*difftest = \&Test::More::is;
	}
}

sub get_files {
    my ($docsdir) = @_;
    my $DH;
    opendir($DH, $docsdir) or die("Could not open $docsdir");
    my @files = uniq map { s/\.(xhtml|html|text)$// ? $_ : (); } readdir($DH);
    closedir($DH);
    return @files;
}

sub run_tests {
    my ($m, $docsdir, @files) = @_;

    FILE: foreach my $test (@files) {
    	subtest "file: $test" => sub {
			my( $expected_output_filename ) =
				grep { -f }
				map { catfile $docsdir, "$test.$_" }
				qw(html xhtml);
			unless (-e $expected_output_filename) {
				fail( "Expected output file <$expected_output_filename> does not exist" );
				return;
				}
			my $expected_output = slurp($expected_output_filename);
			$expected_output =~ s/[\x20\t]+$//gm;
			$expected_output =~ s/\s+\z//;

			my( $input_filename ) = catfile $docsdir, "$test.text";
			ok -e $input_filename, "input file <$input_filename> exists";
			my $input = slurp($input_filename);

			my $html = $m->markdown($input);
			$html =~ s/[\x20\t]+$//gm;
			$html =~ s/\s+\z//;

			if ($TIDY) {
				local $SIG{__WARN__} = sub {};
				my $t = HTML::Tidy->new;
				$expected_output = $t->clean($expected_output);
				$html = $t->clean($html);
			}

			difftest($html, $expected_output, "Docs test: $test");
			};
		}
	}

sub slurp {
    my ($filename) = @_;
    open my $file, '<:utf8', $filename or die "Couldn't open $filename: $!";
    local $/ = undef;
    return <$file>;
}

# Write HTML the same way every time, so HTML that means the same
# thing compares equal without HTML::Tidy: tags with sorted, double
# quoted attributes, text with entities decoded and runs of whitespace
# collapsed, and no whitespace next to tags. Text in pre keeps its
# whitespace, except at the end. Then <, >, &, and in attributes ",
# are encoded again, so text can't look like a tag.
sub canonical_html {
	my ($html) = @_;
	require HTML::Entities;
	require HTML::Parser;

	my @out;
	my $in_pre = 0;
	my $parser = HTML::Parser->new(
		api_version => 3,
		start_h => [ sub {
			my ($tag, $attr) = @_;
			$in_pre++ if $tag eq 'pre';
			push @out, "<$tag" . join( '',
				map { ' ' . $_ . '="' . HTML::Entities::encode_entities( $attr->{$_}, '<>&"' ) . '"' }
				sort keys %$attr ) . '>';
			}, 'tagname, attr' ],
		end_h => [ sub {
			my ($tag) = @_;
			$in_pre-- if $tag eq 'pre';
			push @out, "</$tag>";
			}, 'tagname' ],
		text_h => [ sub {
			my $text = HTML::Entities::decode_entities( $_[0] );
			if ($in_pre) {
				$text =~ s/\s+\z//;
				push @out, HTML::Entities::encode_entities( $text, '<>&' );
				}
			else {
				$text =~ s/\s+/ /g;
				push @out, HTML::Entities::encode_entities( $text, '<>&' ) if $text =~ /\S/;
				}
			}, 'text' ],
		);
	$parser->empty_element_tags(1);
	$parser->parse($html);
	$parser->eof;

	my $canonical = join '', @out;
	$canonical =~ s/ ?(<[^>]+>) ?/$1/g;
	return $canonical;
}

sub tidy {
    eval "use HTML::Tidy;";
    if ($@) {
        plan skip_all => 'This test needs HTML::Tidy installed to pass correctly, skipping';
    }
}

1;
