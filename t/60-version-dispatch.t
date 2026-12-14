use strict;
use warnings;

use Encode qw(encode);
use File::Spec::Functions qw(catfile);
use File::Temp qw(tempdir);
use Test::More;

use Text::MultiMarkdown qw(markdown multimarkdown multimarkdown_to_html);
use Text::MultiMarkdown6::XS ();
use Text::MultiMarkdown7::XS ();

sub dies_like {
	my( $code, $pattern, $label ) = @_;
	my $ok = eval { $code->(); 1 };
	ok( ! $ok, "$label dies" );
	like( $@, $pattern, "$label has the right message" );
	}

my %XS = (
	6 => \&Text::MultiMarkdown6::XS::multimarkdown,
	7 => \&Text::MultiMarkdown7::XS::multimarkdown,
	);

my $text = qq{# Caf\x{e9}\n\nA "quote".[^1]\n\n[^1]: A note.\n};
my $perl = markdown( $text );

my $dir  = tempdir( CLEANUP => 1 );
my $utf8 = $text;
utf8::encode( $utf8 );

sub write_file {
	my( $name, $bytes ) = @_;
	my $path = catfile( $dir, $name );
	open my $fh, '>:raw', $path or die "Could not write $path: $!";
	print {$fh} $bytes;
	close $fh;
	return $path;
	}

my $file = write_file( 'doc.md', $utf8 );

subtest 'the XS modules differ from this one' => sub {
	isnt( $XS{6}->( $text ), $perl, 'MultiMarkdown 6 makes different HTML' );
	isnt( $XS{7}->( $text ), $perl, 'MultiMarkdown 7 makes different HTML' );
	};

subtest 'markdown without an XS version' => sub {
	foreach my $version ( 2, 5, '5.1' ) {
		is( markdown( $text, { multimarkdown_version => $version } ), $perl,
			"version $version stays in this module" );
		}
	is( Text::MultiMarkdown->new( multimarkdown_version => 2 )->markdown( $text ), $perl,
		'version 2 in new stays in this module' );
	};

subtest 'markdown with an XS version' => sub {
	foreach my $version ( 6, 7, '6.8', '7.0' ) {
		my $major = int $version;
		is( markdown( $text, { multimarkdown_version => $version } ), $XS{$major}->( $text ),
			"function with version $version" );
		is( Text::MultiMarkdown->markdown( $text, { multimarkdown_version => $version } ),
			$XS{$major}->( $text ), "class method with version $version" );
		}

	is( markdown( q{"hi"}, { multimarkdown_version => 7, quotes => 'french' } ),
		$XS{7}->( q{"hi"}, { quotes => 'french' } ), 'XS options go to the XS module' );

	is( multimarkdown_to_html( $text, { multimarkdown_version => 7 } ), $XS{7}->( $text ),
		'multimarkdown_to_html too' );
	};

subtest 'objects' => sub {
	my $m = Text::MultiMarkdown->new( multimarkdown_version => 7, quotes => 'french' );
	my $expected = $XS{7}->( q{"hi"}, { quotes => 'french' } );
	is( $m->markdown( q{"hi"} ), $expected, 'the version and options from new' );
	is( $m->markdown( q{"hi"} ), $expected, 'the same the second time' );

	is( $m->markdown( q{"hi"}, { quotes => 'german' } ),
		$XS{7}->( q{"hi"}, { quotes => 'german' } ),
		'options in the call override the ones from new' );

	my $perl_object = Text::MultiMarkdown->new;
	is( $perl_object->markdown( $text, { multimarkdown_version => 6 } ), $XS{6}->( $text ),
		'a version in the call switches an object' );
	is( $perl_object->markdown( $text ), $perl,
		'the object still uses this module without it' );
	};

subtest 'multimarkdown' => sub {
	is( multimarkdown( $text ), $perl, 'the text, in this module' );
	is( multimarkdown( string => $text ), $perl, 'string' );
	is( multimarkdown( file => $file ), $perl, 'file' );

	open my $fh, '<', \$utf8 or die;
	is( multimarkdown( filehandle => $fh ), $perl, 'filehandle' );

	is( multimarkdown( $text, { tab_width => 2 } ), markdown( $text, { tab_width => 2 } ),
		'options for this module' );

	{
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, @_ };
	is( multimarkdown( 'Foo::Bar' ), Text::MultiMarkdown->new->markdown( 'Foo::Bar' ),
		'text that looks like a package name is still text' );
	is( scalar @warnings, 0, 'no warning about the arguments' );
	}

	my $latin1 = write_file( 'latin1.md', encode( 'iso-8859-1', $text ) );
	is( multimarkdown( file => $latin1, { encoding => 'iso-8859-1' } ), $perl,
		'encoding, in this module' );

	foreach my $version ( 6, 7 ) {
		is( multimarkdown( file => $file, { multimarkdown_version => $version } ),
			$XS{$version}->( $text ), "file with version $version" );
		is( multimarkdown( file => $latin1,
				{ multimarkdown_version => $version, encoding => 'iso-8859-1' } ),
			$XS{$version}->( $text ), "encoding with version $version" );
		}
	};

subtest 'language with MultiMarkdown 6' => sub {
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, @_ };
	multimarkdown( 'x', { multimarkdown_version => 6, language => 'fr' } );
	is( scalar @warnings, 1, 'one warning' );
	like( $warnings[0], qr/ignores the language option/, 'it is about language' );
	};

subtest 'errors' => sub {
	dies_like( sub { markdown( 'x', { multimarkdown_version => 'seven' } ) },
		qr/Invalid multimarkdown_version <seven>/, 'a version that is not a number' );
	dies_like( sub { multimarkdown( 'x', { multimarkdown_version => 8 } ) },
		qr/Unsupported multimarkdown_version <8>; use 6, 7, or below 6/,
		'a version with no module' );
	dies_like( sub { markdown( 'x', { multimarkdown_version => 7, tab_width => 2 } ) },
		qr/Unknown option\(s\): tab_width/, "this module's options with an XS version" );
	dies_like( sub { multimarkdown( undef ) },
		qr/No text to convert/, 'undefined text' );
	dies_like( sub { multimarkdown( 'x', { encoding => 'bogus' } ) },
		qr/Unknown encoding <bogus>/, 'an unknown encoding in this module' );
	dies_like( sub { multimarkdown( path => $file ) },
		qr/The source must be one of: file, filehandle, string/, 'an unknown source' );
	};

done_testing();
