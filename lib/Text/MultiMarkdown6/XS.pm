package Text::MultiMarkdown6::XS;
use strict;
use warnings;

use Carp qw(carp croak);
use Exporter qw(import);
use Text::MultiMarkdown::Input ();

our $VERSION   = '1.005';
our @EXPORT_OK = qw(multimarkdown);

# Report errors from the code that called Text::MultiMarkdown, when
# that's how the call got here.
our @CARP_NOT = qw(Text::MultiMarkdown Text::MultiMarkdown::Input);

# Text::MultiMarkdown7::XS is in the same shared object, and might
# have loaded it already.
require XSLoader;
XSLoader::load( 'Text::MultiMarkdown', $VERSION ) unless defined &_convert;

=encoding utf8

=head1 NAME

Text::MultiMarkdown6::XS - Convert MultiMarkdown with the MultiMarkdown-6 C library

=head1 SYNOPSIS

	use Text::MultiMarkdown6::XS qw(multimarkdown);

	my $html = multimarkdown( $text );
	my $page = multimarkdown( $text, { document => 'complete' } );

	my $html = multimarkdown( file       => 'doc.md' );
	my $html = multimarkdown( filehandle => $fh, { quotes => 'french' } );
	my $html = multimarkdown( string     => $text );

	my $mmd  = Text::MultiMarkdown6::XS->new( quotes => 'french' );
	my $html = $mmd->convert( $text );
	my $html = $mmd->convert( file => 'doc.md' );

	my $version = Text::MultiMarkdown6::XS->mmd_version;

=head1 DESCRIPTION

This module is a thin wrapper around Fletcher T. Penney's
MultiMarkdown-6 C library (L<https://github.com/fletcher/MultiMarkdown-6>).
The library's sources come with this distribution and are compiled
when you build it, so you need a C compiler but no other library.

It has the same interface as L<Text::MultiMarkdown7::XS>, and nearly
the same options. This is not a drop-in replacement for
L<Text::MultiMarkdown>, which is a pure Perl port of MultiMarkdown 2.

Input is a Perl character string. If you have UTF-8 bytes, decode them
first. The result is also a character string.

=head2 Functions

=over 4

=item multimarkdown( TEXT [, OPTIONS ] )

=item multimarkdown( SOURCE => VALUE [, OPTIONS ] )

Convert the text and return the result. OPTIONS is an optional hash
reference of the settings described in L</Options>. You can import
this function.

With one argument before OPTIONS, that argument is the text. With
two, they say where the text comes from:

=over 4

=item file => PATH

Read the file at PATH and decode it with the C<encoding> option,
which is UTF-8 unless you say otherwise.

=item filehandle => FH

Read FH to the end. If FH has its own C<:encoding> or C<:utf8>
layer, this uses the characters it returns. Otherwise, it decodes
what it reads with the C<encoding> option.

=item string => TEXT

Use TEXT, just as with the one-argument form.

=back

=item mmd_version

Return the version of the bundled MultiMarkdown library, such as
C<6.8.0>. This works as a function or as a class method.

=back

=head2 Methods

=over 4

=item new( OPTIONS )

Create an object that remembers OPTIONS (see L</Options>). This
checks the options right away and croaks for any it does not
recognize.

=item convert( TEXT )

=item convert( SOURCE => VALUE )

Convert the text with the object's options and return the result.
The arguments work as they do for C<multimarkdown>, but without
OPTIONS, since the object already has them.

=back

=head2 Options

By default, this uses smart quotes, footnotes, and CriticMarkup, as
the C<multimarkdown> program does.

=over 4

=item format

The output format: C<html> (the default) or C<mmd>. With C<mmd>, the
result is the MultiMarkdown source itself, after any CriticMarkup
changes from C<critic>.

=item document

C<auto> (the default) lets the library decide: it makes a complete
document when the text has metadata, and a snippet otherwise.
C<complete> always makes a complete document, and C<snippet> always
makes a snippet.

=item quotes

The smart quote style: C<english> (the default), C<dutch>, C<french>,
C<german>, C<german_guillemets>, C<spanish>, or C<swedish>.

=item language

MultiMarkdown 6 has no such setting, so this module warns that it
ignores C<language> and converts the text without it. It's accepted
so that options for L<Text::MultiMarkdown7::XS> work here too.

=item encoding

The encoding of text read with C<file>, or from a C<filehandle> that
has no decoding layer of its own. The default is C<UTF-8>, and any
name L<Encode> recognizes works. It does not apply to text you pass
directly or with C<string>, which is already characters.

A UTF-8, UTF-16LE, or UTF-16BE byte order mark at the start of a
file or filehandle overrides this, and it is not part of the text.

=item critic

What to do with CriticMarkup: C<accept> or C<reject> all the proposed
changes. By default, the library marks them up.

=item compatibility

If true, only handle the original Markdown syntax, as the
C<multimarkdown> program's C<--compatibility> does: no smart quotes,
footnotes, metadata, header labels, or CriticMarkup, and email
addresses are obfuscated.

=item random_note_ids

If true, use random footnote IDs, which avoids collisions when you
put several converted documents on the same page.

=item random_header_ids

If true, use random IDs for headers, for the same reason.

=back

=head2 What this module leaves out

The C library can read other files while it converts: it can
transclude files with C<{{file}}>, and it can embed or store assets
such as images. This module never turns those features on, so the
only file it reads is one you give it with C<file>. The library's other output
formats, such as LaTeX, EPUB, and ODT, are not available yet.

=cut

my $C = _constants();

my %Formats = (
	html => $C->{FORMAT_HTML},
	mmd  => $C->{FORMAT_MMD},
	);

my %Quotes = (
	english           => $C->{ENGLISH},
	dutch             => $C->{DUTCH},
	french            => $C->{FRENCH},
	german            => $C->{GERMAN},
	german_guillemets => $C->{GERMANGUILL},
	spanish           => $C->{SPANISH},
	swedish           => $C->{SWEDISH},
	);

my %Documents = (
	auto     => 0,
	complete => $C->{EXT_COMPLETE},
	snippet  => $C->{EXT_SNIPPET},
	);

# The value tells the shim which block-level CriticMarkup pass to run.
my %Critic = (
	accept => [ $C->{EXT_CRITIC} | $C->{EXT_CRITIC_ACCEPT},  1 ],
	reject => [ $C->{EXT_CRITIC} | $C->{EXT_CRITIC_REJECT}, -1 ],
	);

my %Flags = (
	random_note_ids   => $C->{EXT_RANDOM_FOOT},
	random_header_ids => $C->{EXT_RANDOM_LABELS},
	);

# These are the multimarkdown program's defaults, and what its
# --compatibility uses in their place.
my $Default_extensions = $C->{EXT_SMART} | $C->{EXT_NOTES} | $C->{EXT_CRITIC};
my $Compatibility_extensions = $C->{EXT_COMPATIBILITY} | $C->{EXT_NO_LABELS}
	| $C->{EXT_OBFUSCATE} | $C->{EXT_NO_METADATA};

my %Defaults = (
	format        => 'html',
	document      => 'auto',
	quotes        => 'english',
	critic        => undef,
	encoding      => 'UTF-8',
	compatibility => 0,
	map {; $_ => 0 } keys %Flags,
	);

sub new {
	my( $class, %args ) = @_;
	bless { _options( %args ) }, $class;
	}

sub convert {
	my $self = shift;
	croak "convert takes no options; give them to new"
		if ref $_[-1] eq 'HASH';
	_run( _input( $self->{encoding}, @_ ), $self );
	}

sub multimarkdown {
	my $args = ( @_ and ref $_[-1] eq 'HASH' ) ? pop : {};
	my %options = _options( %$args );
	_run( _input( $options{encoding}, @_ ), \%options );
	}

sub _input { Text::MultiMarkdown::Input::read_text( @_ ) }

sub mmd_version { _mmd_version() }

sub _choice {
	my( $name, $value, $table ) = @_;
	croak "No value for option <$name>" unless defined $value;
	return $table->{$value} if exists $table->{$value};
	croak "Invalid value <$value> for option <$name>; use one of: "
		. join ', ', sort keys %$table;
	}

# Returns the settings for _run as a list of pairs.
sub _options {
	my %given = @_;

	# MultiMarkdown 6 has no setting for the language of the text it
	# adds, but Text::MultiMarkdown7::XS does, so accept it here too.
	carp "Text::MultiMarkdown6::XS ignores the language option"
		if exists $given{language};
	delete $given{language};

	my %args = ( %Defaults, %given );

	my @unknown = sort grep { ! exists $Defaults{$_} } keys %args;
	croak "Unknown option(s): @unknown" if @unknown;

	Text::MultiMarkdown::Input::check_encoding( $args{encoding} );

	my $extensions = $args{compatibility}
		? $Compatibility_extensions : $Default_extensions;

	$extensions |= _choice( 'document', $args{document}, \%Documents );

	my $critic = 0;
	if( defined $args{critic} ) {
		( my $flags, $critic ) = @{ _choice( 'critic', $args{critic}, \%Critic ) };
		$extensions |= $flags;
		}

	foreach my $flag ( keys %Flags ) {
		$extensions |= $Flags{$flag} if $args{$flag};
		}

	return (
		extensions => $extensions,
		format     => _choice( 'format', $args{format}, \%Formats ),
		quotes     => _choice( 'quotes', $args{quotes}, \%Quotes ),
		language   => $C->{LC_EN},
		critic     => $critic,
		encoding   => $args{encoding},
		);
	}

sub _run {
	my( $text, $options ) = @_;
	croak "No text to convert" unless defined $text;

	my $bytes = $text;
	utf8::encode( $bytes );

	my $result = _convert( $bytes, @{$options}{qw(extensions format quotes language critic)} );
	croak "MultiMarkdown conversion failed" unless defined $result;

	utf8::decode( $result );
	return $result;
	}

=head1 SOURCE AVAILABILITY

This module is in Github:

	https://github.com/briandfoy/text-multimarkdown

=head1 AUTHOR

brian d foy

=head1 COPYRIGHT AND LICENSE

The Perl and XS code is available under the Artistic License 2.0.

The bundled MultiMarkdown-6 library in F<mmd6/> is Copyright (c)
2016-2026 Fletcher T. Penney and is available under the MIT license;
see F<mmd6/LICENSE>. It includes code from other projects under their
own licenses, which the headers of those files describe.

=cut

1;
