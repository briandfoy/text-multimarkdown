package Text::MultiMarkdown;
use strict;
use warnings;

=encoding utf8

=head1 The build file for Text::MultiMarkdown

This build file is a modulino; it works as both a build script and
a module.

To build the distribution, run this file normally:

	% perl Makefile.PL

But, it's more interesting than that. You can load it with C<require>
and call C<arguments> to get the data structure it passes to
C<WriteMakefile>:

	my $package = require '/path/to/Makefile.PL';
	my $arguments = $package->arguments;

Note that C<require>-ing a file makes an entry in C<%INC> for exactly
that name. If you try to C<require> another file with the same name,
even from a different path, C<require> thinks it has already loaded
the file. As such, I recommend you always require the full path to the
file.

The return value of the C<require> is a package name, which in this case
is the name of the main module. Use that to call the C<arguments> method.

Even if this distribution needs a higher version of Perl, this bit
only needs v5.8. You can play with the data structure with a primitive
Perl.

=cut

BEGIN {
use ExtUtils::MM_Any;
no warnings qw(redefine);

# get rid of the warning about README.pod, because I'm using it.
# It's also in INSTALL.SKIP
sub ExtUtils::MM_Any::libscan {
    my($self,$path) = @_;

    my($dirs,$file) = ($self->splitpath($path))[1,2];
    return '' if grep /^(?:RCS|CVS|SCCS|\.svn|_darcs)$/,
                     $self->splitdir($dirs), $file;

    return $path;
	}
}

use Config;
use File::Spec::Functions qw(catfile);

my $module    = __PACKAGE__;
( my $dist = $module ) =~ s/::/-/g;

my $github    = 'https://github.com/briandfoy/text-multimarkdown';
my $main_file = catfile( 'lib', split /::/, "$module.pm" );

# Text::MultiMarkdown7::XS compiles the MultiMarkdown-7 C sources in
# mmd7/ directly, without CMake. Refresh them with tools/vendor-mmd7.
my @mmd_sources = sort map { glob "mmd7/${_}*.c" } '', 'export/', 'import/';
my @mmd_objects = map { ( my $o = $_ ) =~ s/\.c\z/\$(OBJ_EXT)/; $o } @mmd_sources;

my $is_windows = $^O eq 'MSWin32';
my $is_msvc    = $Config{cc} =~ /\bcl(?:\.exe)?\z/i;

# Some upstream files test a bare WIN32, which MSVC does not define.
# _GNU_SOURCE exposes clock_gettime and the recursive mutex initializers.
my @defines = $is_windows ? ( '-DWIN32' ) : ( '-D_GNU_SOURCE' );

# Upstream builds with gnu11. MSVC needs /utf-8 for the library's
# non-ASCII string literals.
my $ccflags = $Config{ccflags} . ( $is_msvc ? ' /utf-8' : ' -std=gnu11' );

# macOS has pthreads in libSystem, and Windows builds don't use them.
my $libs = ( $is_windows or $^O eq 'darwin' ) ? '' : '-lpthread';

my %WriteMakefile = (
	'MIN_PERL_VERSION' => '5.008',

	'NAME'		    => $module,
	'ABSTRACT_FROM' => $main_file,
	'VERSION_FROM'	=> $main_file,
	'LICENSE'       => 'bsd',
	'AUTHOR'        => 'Tomas Doran <bobtfish@bobtfish.net>',

	'EXE_FILES'     => [ 'script/MultiMarkdown.pl' ],

	'CONFIGURE_REQUIRES' => {
		'ExtUtils::MakeMaker'   => '6.64',
		'File::Spec::Functions' => '0',
		},

	'BUILD_REQUIRES' => {
		},

	'TEST_REQUIRES' => {
		'FindBin'         => '0',
		'List::Util'      => '1.45',
		'Test::Exception' => '0',
		'Test::More'      => '0.42',
		'version'         => '0.86',
		},

	'PREREQ_PM'     => {
		'Carp'            => '0',
		'Digest::MD5'     => '0',
		'Encode'          => '0',
		'Exporter'        => '5.57',
		'HTML::Entities'  => '0',
		'Text::Markdown'  => '1.0.26',
		'Text::Unidecode' => '0',
		'Scalar::Util'    => '0',
		'XSLoader'        => '0',
		},

	'INC'     => '-Immd7 -Immd7/export -Immd7/import',
	'DEFINE'  => join( ' ', @defines ),
	'CCFLAGS' => $ccflags,
	'LIBS'    => [ $libs ],
	'OBJECT'  => join( ' ', '$(BASEEXT)$(OBJ_EXT)', 'mmd_shim$(OBJ_EXT)', @mmd_objects ),

	'META_MERGE' => {
		'meta-spec' => { version => 2 },
		# Text::MultiMarkdown is BSD (LICENSE above, which MakeMaker
		# adds to this list), Text::MultiMarkdown7::XS is Artistic 2.0,
		# and the bundled MultiMarkdown-7 in mmd7/ is MIT.
		license => [ qw(artistic_2 mit) ],
		resources => {
			repository => {
				type => 'git',
				url  => $github,
				web  => $github,
				},
			bugtracker => {
				web    => "$github/issues",
				},
			homepage => $github,
			},
		},

	'clean' => { FILES => join ' ', "$dist-*", @mmd_objects },
	);

sub arguments { \%WriteMakefile }

# MakeMaker's suffix rule compiles mmd7/foo.c into ./foo.o with some
# make programs, so each library file gets an explicit rule that names
# its object file.
sub MY::postamble {
	my $out = $is_msvc ? '-Fo' : '-o ';
	join '', map {
		"$mmd_objects[$_] : $mmd_sources[$_]\n"
		. "\t\$(CCCMD) \$(CCCDLFLAGS) \$(PASTHRU_DEFINE) \$(DEFINE) $out$mmd_objects[$_] $mmd_sources[$_]\n\n"
		} 0 .. $#mmd_sources;
	}

do_it() unless caller;
sub do_it {
	die "No MultiMarkdown sources in mmd7/; run tools/vendor-mmd7\n"
		unless @mmd_sources;

	require File::Spec;
	my $MM ='ExtUtils::MakeMaker';
	my $MM_version =
		eval{ "$MM " . $WriteMakefile{'CONFIGURE_REQUIRES'}{'ExtUtils::MakeMaker'} }
			||
		"$MM 6.64";
	eval "use $MM_version; 1" or die "Could not load $MM_version: $@";
	eval "use Test::Manifest 1.21"
		if -e File::Spec->catfile( qw(t test_manifest) );

	my $arguments = arguments();
	my $minimum_perl = $arguments->{MIN_PERL_VERSION} || '5.008';
	eval "require $minimum_perl;" or die $@;

	WriteMakefile( %$arguments );
	}

no warnings;
__PACKAGE__;
