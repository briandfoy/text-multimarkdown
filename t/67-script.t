use strict;
use warnings;

use Config;
use File::Spec::Functions qw(catfile);
use File::Temp qw(tempdir);
use Test::More;

# The script is a modulino: loading it defines main without running it
my $script = catfile( 'script', 'MultiMarkdown.pl' );
require "./$script";

# Call main with these arguments, and return what it printed, what it
# returned, and the error if it died
sub run_main {
	my( @args ) = @_;
	my $output = '';
	open my $fh, '>', \$output or die "Could not open a string: $!";
	my $old = select $fh;
	my $exit = eval { main( @args ) };
	my $error = $@;
	select $old;
	close $fh;
	return ( $output, $exit, $error );
	}

subtest '--version' => sub {
	my( $output, $exit ) = run_main( '--version' );
	is $exit, 0, 'main returns 0';
	like $output, qr/This is MultiMarkdown, version \Q$Text::MultiMarkdown::VERSION\E\./,
		'the output has the version';
	};

subtest '--shortversion' => sub {
	my( $output, $exit ) = run_main( '--shortversion' );
	is $exit, 0, 'main returns 0';
	is $output, $Text::MultiMarkdown::VERSION, 'the output is just the version';
	};

subtest '--help without perldoc' => sub {
	# A PATH with two folders, neither of which has perldoc in it
	local $ENV{PATH} = join $Config{path_sep},
		tempdir( CLEANUP => 1 ), tempdir( CLEANUP => 1 );
	my( $output, $exit, $error ) = run_main( '--help' );
	like $error, qr/perldoc could not be found/, 'main dies without perldoc';
	};

subtest 'files' => sub {
	my $dir  = tempdir( CLEANUP => 1 );
	my $file = catfile( $dir, 'input.md' );
	open my $fh, '>', $file or die "Could not write $file: $!";
	print {$fh} "# Title\n\nSome text.\n\n---\n";
	close $fh;

	my( $output, $exit ) = run_main( $file );
	is $exit, 0, 'main returns 0';
	like $output, qr/<h1 id="title">Title<\/h1>\s+<p>Some text\.<\/p>/,
		'main converts a file';
	like $output, qr/<hr \/>/, 'the rule is an XHTML tag';

	( $output, $exit ) = run_main( '--html4tags', $file );
	is $exit, 0, 'main returns 0 with --html4tags';
	like $output, qr/<h1 id="title">Title<\/h1>/,
		'main converts a file with --html4tags';
	like $output, qr/<hr>/, 'the rule is an HTML 4 tag with --html4tags';

	my $error;
	( $output, $exit, $error ) = run_main( catfile( $dir, 'missing.md' ) );
	like $error, qr/Cannot find file/, 'main dies for a missing file';

	# A directory is readable, but reading it as a file fails
	( $output, $exit, $error ) = run_main( $dir );
	ok length $error, 'main dies for a directory';
	};

subtest 'standard input' => sub {
	open my $in, '<', \"A **simple** test\n" or die "Could not open a string: $!";
	local *STDIN = $in;
	my( $output, $exit ) = run_main();
	is $exit, 0, 'main returns 0';
	like $output, qr/<p>A <strong>simple<\/strong> test<\/p>/,
		'main converts standard input';
	};

done_testing();
