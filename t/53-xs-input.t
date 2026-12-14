use strict;
use warnings;

use File::Spec::Functions qw(catfile);
use File::Temp qw(tempdir);
use Test::More;

use Text::MultiMarkdown::XS qw(multimarkdown);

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
	my $mmd = Text::MultiMarkdown::XS->new( quotes => 'french' );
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

	my $mmd = Text::MultiMarkdown::XS->new;
	dies_like( sub { $mmd->convert( 'x', { quotes => 'french' } ) },
		qr/convert takes no options; give them to new/,
		'convert with options' );
	};

done_testing();
