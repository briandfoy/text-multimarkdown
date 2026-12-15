use strict;
use warnings;

use Encode qw(encode);
use File::Spec::Functions qw(catfile);
use File::Temp qw(tempdir);
use Test::More;

use Text::MultiMarkdown::Input ();

sub read_text      { Text::MultiMarkdown::Input::read_text( @_ ) }
sub check_encoding { Text::MultiMarkdown::Input::check_encoding( @_ ) }

sub dies_like {
	my( $code, $pattern, $label ) = @_;
	my $ok = eval { $code->(); 1 };
	ok( ! $ok, "$label dies" );
	like( $@, $pattern, "$label has the right message" );
	}

my $dir = tempdir( CLEANUP => 1 );

sub write_file {
	my( $name, $bytes ) = @_;
	my $path = catfile( $dir, $name );
	open my $fh, '>:raw', $path or die "Could not write $path: $!";
	print {$fh} $bytes;
	close $fh;
	return $path;
	}

my $text = qq{# Caf\x{e9}\n\nA \x{2603} and "quotes".\n};
my $utf8 = $text;
utf8::encode( $utf8 );

my $file = write_file( 'doc.md', $utf8 );

sub utf8_handle {
	open my $fh, '<:encoding(UTF-8)', \$utf8 or die "Could not open handle: $!";
	return $fh;
	}

subtest 'sources' => sub {
	is( read_text( 'UTF-8', $text ), $text, 'the text itself' );
	is( read_text( 'UTF-8', string => $text ), $text, 'string' );

	my $from_file = read_text( 'UTF-8', file => $file );
	is( $from_file, $text, 'a UTF-8 file' );
	ok( utf8::is_utf8( $from_file ), 'the text from a file is characters' );

	is( read_text( 'UTF-8', filehandle => utf8_handle() ), $text,
		'a filehandle with an :encoding layer' );

	open my $raw, '<', \$utf8 or die;
	is( read_text( 'UTF-8', filehandle => $raw ), $text,
		'a filehandle with no layer' );
	};

my %Samples = (
	'iso-8859-1' => qq{# Caf\x{e9}\n\nNa\x{ef}ve \x{bd} r\x{e9}sum\x{e9}.\n},
	'cp1252'     => qq{# Price\n\n\x{20ac}5 and \x{201c}curly\x{201d} quotes.\n},
	'koi8-r'     => qq{# \x{41f}\x{440}\x{438}\x{432}\x{435}\x{442}\n\n\x{41c}\x{438}\x{440}.\n},
	'shiftjis'   => qq{# \x{65e5}\x{672c}\n\n\x{3053}\x{3093}\x{306b}\x{3061}\x{306f}.\n},
	);

subtest 'encodings' => sub {
	foreach my $encoding ( sort keys %Samples ) {
		my $sample = $Samples{$encoding};
		my $bytes  = encode( $encoding, $sample );
		my $path   = write_file( "$encoding.md", $bytes );

		is( read_text( $encoding, file => $path ), $sample, "$encoding file" );

		open my $fh, '<', \$bytes or die;
		is( read_text( $encoding, filehandle => $fh ), $sample,
			"$encoding filehandle with no layer" );
		}

	is( read_text( 'iso-8859-1', filehandle => utf8_handle() ), $text,
		"a filehandle's own layer wins over the encoding" );
	is( read_text( 'iso-8859-1', string => $text ), $text,
		'string ignores the encoding' );
	};

my %Boms = (
	'UTF-8'    => [ "\xEF\xBB\xBF", $utf8 ],
	'UTF-16LE' => [ "\xFF\xFE",     encode( 'UTF-16LE', $text ) ],
	'UTF-16BE' => [ "\xFE\xFF",     encode( 'UTF-16BE', $text ) ],
	);

subtest 'byte order marks' => sub {
	foreach my $name ( sort keys %Boms ) {
		my $bytes = join '', @{ $Boms{$name} };
		my $path  = write_file( "bom-$name.md", $bytes );

		is( read_text( 'UTF-8', file => $path ), $text,
			"$name file: the BOM is not part of the text" );
		is( read_text( 'iso-8859-1', file => $path ), $text,
			"$name file: the BOM overrides the encoding" );

		open my $fh, '<', \$bytes or die;
		is( read_text( 'UTF-8', filehandle => $fh ), $text,
			"$name filehandle with a BOM" );
		}

	my $bytes = "\xEF\xBB\xBF$utf8";
	open my $fh, '<:encoding(UTF-8)', \$bytes or die;
	is( read_text( 'UTF-8', filehandle => $fh ), $text,
		'a BOM through an :encoding layer is dropped' );
	};

subtest 'UTF-16 without a BOM' => sub {
	foreach my $name ( qw(UTF-16LE UTF-16BE) ) {
		my $path = write_file( "nobom-$name.md", encode( $name, $text ) );
		is( read_text( $name, file => $path ), $text, "$name file named by the encoding" );
		}
	};

subtest 'errors' => sub {
	dies_like( sub { read_text( 'UTF-8', file => catfile( $dir, 'missing.md' ) ) },
		qr/Could not open </, 'a missing file' );

	my $latin1 = write_file( 'latin1.md', "caf\xe9\n" );
	dies_like( sub { read_text( 'UTF-8', file => $latin1 ) },
		qr/is not UTF-8/, 'a file that is not UTF-8' );

	dies_like( sub { read_text( 'UTF-8', filehandle => 'not a handle' ) },
		qr/not an open filehandle/, 'a filehandle that is not one' );

	dies_like( sub { read_text( 'UTF-8', path => $file ) },
		qr/The source must be one of: file, filehandle, string/,
		'an unknown source' );

	dies_like( sub { read_text( 'UTF-8', file => undef ) },
		qr/No value for <file>/, 'an undefined source value' );

	dies_like( sub { read_text( 'UTF-8' ) },
		qr/Give the text, or one of/, 'no arguments' );

	dies_like( sub { read_text( 'UTF-8', 'x', document => 'complete' ) },
		qr/options in a hash reference at the end/,
		'too many arguments' );

	dies_like( sub { check_encoding( 'bogus' ) },
		qr/Unknown encoding <bogus>/, 'an unknown encoding' );
	dies_like( sub { check_encoding( undef ) },
		qr/No value for option <encoding>/, 'an undefined encoding' );
	};

done_testing();
