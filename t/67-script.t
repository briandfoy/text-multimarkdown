use strict;
use warnings;

use File::Spec::Functions qw(catfile);
use File::Temp qw(tempdir);
use Test::More;

# Run the script in this process with do, so exit has to be caught
BEGIN {
	*CORE::GLOBAL::exit = sub { die "exit @_\n" };
	}

my $script = catfile( 'script', 'MultiMarkdown.pl' );

sub run_script {
	my( @args ) = @_;
	local @ARGV = @args;
	my $output = '';
	open my $fh, '>', \$output or die "Could not open a string: $!";
	my $old = select $fh;
	no warnings 'redefine';
	my $ok = do "./$script";
	my $error = $@;
	select $old;
	close $fh;
	return ( $output, $error );
	}

subtest '--version' => sub {
	my( $output, $error ) = run_script( '--version' );
	is $error, "exit 0\n", 'the script exits with 0';
	like $output, qr/This is MultiMarkdown, version \Q$Text::MultiMarkdown::VERSION\E\./,
		'the output has the version';
	};

subtest '--shortversion' => sub {
	my( $output, $error ) = run_script( '--shortversion' );
	is $error, "exit 0\n", 'the script exits with 0';
	is $output, $Text::MultiMarkdown::VERSION, 'the output is just the version';
	};

subtest '--help without perldoc' => sub {
	local $ENV{PATH} = '';
	my( $output, $error ) = run_script( '--help' );
	like $error, qr/perldoc could not be found/, 'the script dies without perldoc';
	};

subtest 'files' => sub {
	my $dir  = tempdir( CLEANUP => 1 );
	my $file = catfile( $dir, 'input.md' );
	open my $fh, '>', $file or die "Could not write $file: $!";
	print {$fh} "# Title\n\nSome text.\n";
	close $fh;

	run_script();
	like &main( $file ), qr/<h1 id="title">Title<\/h1>\s+<p>Some text\.<\/p>/,
		'main converts a file';

	run_script( '--html4tags' );
	like &main( $file ), qr/<h1 id="title">Title<\/h1>/,
		'main converts a file with --html4tags';

	my $ok = eval { &main( catfile( $dir, 'missing.md' ) ); 1 };
	ok ! $ok, 'main dies for a missing file';
	like $@, qr/Cannot find file/, 'the error says it cannot find the file';

	# A directory is readable, but reading it as a file fails
	$ok = eval { &main( $dir ); 1 };
	ok ! $ok, 'main dies for a directory';
	};

done_testing();
