use strict;
use warnings;

use Encode qw(encode);
use File::Spec::Functions qw(catfile);
use File::Temp qw(tempdir);
use Test::More;

use Text::MultiMarkdown qw(markdown multimarkdown multimarkdown_to_html);

sub dies_like {
	my( $code, $pattern, $label ) = @_;
	my $ok = eval { $code->(); 1 };
	ok( ! $ok, "$label dies" );
	like( $@, $pattern, "$label has the right message" );
	}

# The XS modules are separate distributions, so test with the ones
# that are installed.
my %XS;
foreach my $version ( 6, 7 ) {
	my $module = "Text::MultiMarkdown${version}::XS";
	next unless eval "require $module; 1";
	$XS{$version} = $module->can( "multimarkdown$version" );
	diag( "Testing with $module " . $module->VERSION );
	}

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

my $file   = write_file( 'doc.md', $utf8 );
my $latin1 = write_file( 'latin1.md', encode( 'iso-8859-1', $text ) );

subtest 'markdown without an XS version' => sub {
	foreach my $version ( 2, 5, '5.1' ) {
		is( markdown( $text, { multimarkdown_version => $version } ), $perl,
			"version $version stays in this module" );
		}
	is( Text::MultiMarkdown->new( multimarkdown_version => 2 )->markdown( $text ), $perl,
		'version 2 in new stays in this module' );
	};

subtest 'multimarkdown without an XS version' => sub {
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

	is( multimarkdown( file => $latin1, { encoding => 'iso-8859-1' } ), $perl,
		'encoding, in this module' );
	};

foreach my $version ( 6, 7 ) {
	subtest "MultiMarkdown $version" => sub {
		plan skip_all => "Text::MultiMarkdown${version}::XS is not installed"
			unless $XS{$version};
		my $xs = $XS{$version};

		isnt( $xs->( $text ), $perl, 'the XS module makes different HTML' );

		foreach my $v ( $version, "$version.0" ) {
			is( markdown( $text, { multimarkdown_version => $v } ), $xs->( $text ),
				"function with version $v" );
			is( Text::MultiMarkdown->markdown( $text, { multimarkdown_version => $v } ),
				$xs->( $text ), "class method with version $v" );
			}

		is( markdown( q{"hi"}, { multimarkdown_version => $version, quotes => 'french' } ),
			$xs->( q{"hi"}, { quotes => 'french' } ), 'XS options go to the XS module' );

		is( multimarkdown_to_html( $text, { multimarkdown_version => $version } ),
			$xs->( $text ), 'multimarkdown_to_html too' );

		my $m = Text::MultiMarkdown->new( multimarkdown_version => $version, quotes => 'french' );
		my $expected = $xs->( q{"hi"}, { quotes => 'french' } );
		is( $m->markdown( q{"hi"} ), $expected, 'the version and options from new' );
		is( $m->markdown( q{"hi"} ), $expected, 'the same the second time' );
		is( $m->markdown( q{"hi"}, { quotes => 'german' } ),
			$xs->( q{"hi"}, { quotes => 'german' } ),
			'options in the call override the ones from new' );

		my $perl_object = Text::MultiMarkdown->new;
		is( $perl_object->markdown( $text, { multimarkdown_version => $version } ),
			$xs->( $text ), 'a version in the call switches an object' );
		is( $perl_object->markdown( $text ), $perl,
			'the object still uses this module without it' );

		is( multimarkdown( file => $file, { multimarkdown_version => $version } ),
			$xs->( $text ), 'multimarkdown with a file' );
		is( multimarkdown( file => $latin1,
				{ multimarkdown_version => $version, encoding => 'iso-8859-1' } ),
			$xs->( $text ), 'multimarkdown with an encoding' );
		open my $fh, '<', \$utf8 or die;
		is( multimarkdown( filehandle => $fh, { multimarkdown_version => $version } ),
			$xs->( $text ), 'multimarkdown with a filehandle' );

		dies_like( sub { markdown( 'x', { multimarkdown_version => $version, tab_width => 2 } ) },
			qr/Unknown option\(s\): tab_width/, "this module's options with an XS version" );
		};
	}

subtest 'language with MultiMarkdown 6' => sub {
	plan skip_all => 'Text::MultiMarkdown6::XS is not installed' unless $XS{6};
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, @_ };
	multimarkdown( 'x', { multimarkdown_version => 6, language => 'fr' } );
	is( scalar @warnings, 1, 'one warning' );
	like( $warnings[0], qr/ignores the language option/, 'it is about language' );
	};

subtest 'a version whose module is not installed' => sub {
	my( $missing ) = grep { ! $XS{$_} } 6, 7;
	plan skip_all => 'both XS modules are installed' unless defined $missing;
	my @warnings;
	local $SIG{__WARN__} = sub { push @warnings, @_ };

	is( markdown( $text, { multimarkdown_version => $missing } ), $perl,
		"markdown with version $missing falls back to this module" );
	is( scalar @warnings, 1, 'one warning' );
	like( $warnings[0],
		qr/multimarkdown_version <$missing> needs Text::MultiMarkdown${missing}::XS, which is not installed/,
		'the warning says the module is not installed' );
	like( $warnings[0], qr/Install it from CPAN/, 'the warning says what to do' );
	like( $warnings[0], qr/ignores the options meant for/, 'the warning says what is lost' );
	like( $warnings[0], qr/at \Q$0\E line/, 'the warning is from the caller' );

	@warnings = ();
	is( multimarkdown( file => $file, { multimarkdown_version => $missing } ), $perl,
		"multimarkdown with version $missing falls back too" );
	is( scalar @warnings, 0, 'no second warning for the same version' );
	};

subtest 'errors' => sub {
	dies_like( sub { markdown( 'x', { multimarkdown_version => 'seven' } ) },
		qr/Invalid multimarkdown_version <seven>/, 'a version that is not a number' );
	dies_like( sub { multimarkdown( 'x', { multimarkdown_version => 8 } ) },
		qr/Unsupported multimarkdown_version <8>; use 6, 7, or below 6/,
		'a version with no module' );
	dies_like( sub { multimarkdown( undef ) },
		qr/No text to convert/, 'undefined text' );
	dies_like( sub { multimarkdown( 'x', { encoding => 'bogus' } ) },
		qr/Unknown encoding <bogus>/, 'an unknown encoding in this module' );
	dies_like( sub { multimarkdown( path => $file ) },
		qr/The source must be one of: file, filehandle, string/, 'an unknown source' );
	};

done_testing();
