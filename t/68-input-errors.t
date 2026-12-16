use strict;
use warnings;

use File::Temp qw(tempdir);
use Test::More;

use Text::MultiMarkdown::Input;

sub error_from {
	my( @args ) = @_;
	my $ok = eval { Text::MultiMarkdown::Input::read_text( @args ); 1 };
	return $ok ? undef : $@;
	}

subtest 'undefined source' => sub {
	like error_from( 'UTF-8', undef, 'text' ), qr/The source must be one of/,
		'an undefined source is an error';
	};

subtest 'directories' => sub {
	my $dir = tempdir( CLEANUP => 1 );

	like error_from( 'UTF-8', file => $dir ), qr/Could not (?:open|read) </,
		'reading a directory as a file is an error';

	SKIP: {
		opendir my $check, $dir or skip "Could not open $dir: $!", 1;
		closedir $check;
		open my $fh, '<', $dir or skip "This system can't open a directory as a file", 1;
		like error_from( 'UTF-8', filehandle => $fh ), qr/Could not read from the filehandle/,
			'reading a directory handle is an error';
		}
	};

subtest 'invalid bytes from a filehandle' => sub {
	my $bytes = "caf\xE9\n";
	# Perl 5.8 can't open a string with a layer, and a string's
	# handle reads bytes without one
	open my $fh, '<', \$bytes or die "Could not open a string: $!";
	like error_from( 'UTF-8', filehandle => $fh ), qr/The text from the filehandle is not UTF-8/,
		'bytes that are not UTF-8 are an error';
	};

done_testing();
