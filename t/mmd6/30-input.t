use strict;
use warnings;

use Encode qw(encode);
use File::Spec::Functions qw(catfile);
use File::Temp qw(tempdir);
use Test::More;

use Text::MultiMarkdown6::XS qw(multimarkdown);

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

my $file     = write_file( 'doc.md', $utf8 );
my $expected = multimarkdown( $text );
my $french   = multimarkdown( $text, { quotes => 'french' } );

sub utf8_handle {
	open my $fh, '<:encoding(UTF-8)', \$utf8 or die "Could not open handle: $!";
	return $fh;
	}

subtest 'string' => sub {
	is( multimarkdown( string => $text ), $expected,
		'string matches the one-argument form' );
	};

subtest 'file' => sub {
	my $html = multimarkdown( file => $file );
	is( $html, $expected, 'a UTF-8 file matches the string' );
	ok( utf8::is_utf8( $html ), 'the result is a character string' );
	};

subtest 'filehandle' => sub {
	is( multimarkdown( filehandle => utf8_handle() ), $expected,
		'a UTF-8 filehandle matches the string' );
	};

subtest 'options' => sub {
	isnt( $french, $expected, 'the option changes the result' );
	is( multimarkdown( string => $text, { quotes => 'french' } ), $french,
		'string with options' );
	is( multimarkdown( file => $file, { quotes => 'french' } ), $french,
		'file with options' );
	is( multimarkdown( filehandle => utf8_handle(), { quotes => 'french' } ), $french,
		'filehandle with options' );
	};

subtest 'convert' => sub {
	my $mmd = Text::MultiMarkdown6::XS->new( quotes => 'french' );
	is( $mmd->convert( $text ), $french, 'convert with the text' );
	is( $mmd->convert( string => $text ), $french, 'convert with string' );
	is( $mmd->convert( file => $file ), $french, 'convert with file' );
	is( $mmd->convert( filehandle => utf8_handle() ), $french,
		'convert with filehandle' );
	};

subtest 'errors' => sub {
	dies_like( sub { multimarkdown( file => catfile( $dir, 'missing.md' ) ) },
		qr/Could not open </, 'a missing file' );

	my $latin1 = write_file( 'latin1.md', "caf\xe9\n" );
	dies_like( sub { multimarkdown( file => $latin1 ) },
		qr/is not UTF-8/, 'a file that is not UTF-8' );

	dies_like( sub { multimarkdown( filehandle => 'not a handle' ) },
		qr/not an open filehandle/, 'a filehandle that is not one' );

	dies_like( sub { multimarkdown( path => $file ) },
		qr/The source must be one of: file, filehandle, string/,
		'an unknown source' );

	dies_like( sub { multimarkdown( file => undef ) },
		qr/No value for <file>/, 'an undefined source value' );

	dies_like( sub { multimarkdown() },
		qr/Give the text, or one of/, 'no arguments' );

	dies_like( sub { multimarkdown( 'x', document => 'complete' ) },
		qr/options in a hash reference at the end/,
		'options as a plain list' );

	my $mmd = Text::MultiMarkdown6::XS->new;
	dies_like( sub { $mmd->convert( 'x', { quotes => 'french' } ) },
		qr/convert takes no options; give them to new/,
		'convert with options' );
	};

my %Samples = (
	'iso-8859-1' => qq{# Caf\x{e9}\n\nNa\x{ef}ve \x{bd} r\x{e9}sum\x{e9}.\n},
	'cp1252'     => qq{# Price\n\n\x{20ac}5 and \x{201c}curly\x{201d} quotes.\n},
	'koi8-r'     => qq{# \x{41f}\x{440}\x{438}\x{432}\x{435}\x{442}\n\n\x{41c}\x{438}\x{440}.\n},
	'shiftjis'   => qq{# \x{65e5}\x{672c}\n\n\x{3053}\x{3093}\x{306b}\x{3061}\x{306f}.\n},
	);

subtest 'encodings' => sub {
	foreach my $encoding ( sort keys %Samples ) {
		my $sample   = $Samples{$encoding};
		my $bytes    = encode( $encoding, $sample );
		my $path     = write_file( "$encoding.md", $bytes );
		my $expected = multimarkdown( $sample );

		is( multimarkdown( file => $path, { encoding => $encoding } ), $expected,
			"$encoding file" );

		open my $fh, '<', \$bytes or die;
		is( multimarkdown( filehandle => $fh, { encoding => $encoding } ), $expected,
			"$encoding filehandle with no layer" );

		my $mmd = Text::MultiMarkdown6::XS->new( encoding => $encoding );
		is( $mmd->convert( file => $path ), $expected, "$encoding through convert" );
		}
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

		# The library drops a BOM from HTML itself, but keeps it in mmd
		# output, so this shows that the module removed it.
		is( multimarkdown( file => $path, { format => 'mmd' } ), $text,
			"$name file: the BOM is not part of the text" );

		is( multimarkdown( file => $path ), $expected, "$name file with a BOM" );
		is( multimarkdown( file => $path, { encoding => 'iso-8859-1' } ), $expected,
			"$name file: the BOM overrides the encoding option" );

		open my $fh, '<', \$bytes or die;
		is( multimarkdown( filehandle => $fh ), $expected,
			"$name filehandle with a BOM" );
		}

	my $bytes = "\xEF\xBB\xBF$utf8";
	open my $fh, '<:encoding(UTF-8)', \$bytes or die;
	is( multimarkdown( filehandle => $fh, { format => 'mmd' } ), $text,
		'a BOM through an :encoding layer is dropped' );
	};

subtest 'UTF-16 without a BOM' => sub {
	foreach my $name ( qw(UTF-16LE UTF-16BE) ) {
		my $path = write_file( "nobom-$name.md", encode( $name, $text ) );
		is( multimarkdown( file => $path, { encoding => $name } ), $expected,
			"$name file named by the encoding option" );
		}
	};

subtest 'encoding option' => sub {
	open my $raw, '<', \$utf8 or die;
	is( multimarkdown( filehandle => $raw ), $expected,
		'a filehandle with no layer is UTF-8 by default' );

	is( multimarkdown( filehandle => utf8_handle(), { encoding => 'iso-8859-1' } ),
		$expected, "a filehandle's own layer wins over the option" );

	is( multimarkdown( string => $text, { encoding => 'iso-8859-1' } ), $expected,
		'string ignores the option' );

	dies_like( sub { multimarkdown( 'x', { encoding => 'bogus' } ) },
		qr/Unknown encoding <bogus>/, 'an unknown encoding' );
	dies_like( sub { Text::MultiMarkdown6::XS->new( encoding => 'bogus' ) },
		qr/Unknown encoding <bogus>/, 'new with an unknown encoding' );
	dies_like( sub { multimarkdown( 'x', { encoding => undef } ) },
		qr/No value for option <encoding>/, 'an undefined encoding' );
	};

done_testing();
