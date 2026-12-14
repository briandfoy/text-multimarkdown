package Text::MultiMarkdown::XS;
use strict;
use warnings;

use Carp qw(croak);
use Exporter qw(import);
use Scalar::Util qw(openhandle);

our $VERSION   = '1.005';
our @EXPORT_OK = qw(multimarkdown);

require XSLoader;
XSLoader::load( 'Text::MultiMarkdown', $VERSION );

=encoding utf8

=head1 NAME

Text::MultiMarkdown::XS - Convert MultiMarkdown with the MultiMarkdown-7 C library

=head1 SYNOPSIS

	use Text::MultiMarkdown::XS qw(multimarkdown);

	my $html = multimarkdown( $text );
	my $page = multimarkdown( $text, { document => 'complete' } );

	my $html = multimarkdown( file       => 'doc.md' );
	my $html = multimarkdown( filehandle => $fh, { quotes => 'french' } );
	my $html = multimarkdown( string     => $text );

	my $mmd  = Text::MultiMarkdown::XS->new( quotes => 'french' );
	my $html = $mmd->convert( $text );
	my $html = $mmd->convert( file => 'doc.md' );

	my $version = Text::MultiMarkdown::XS->mmd_version;

=head1 DESCRIPTION

This module is a thin wrapper around Fletcher T. Penney's
MultiMarkdown-7 C library (L<https://github.com/fletcher/MultiMarkdown-7>).
The library's sources come with this distribution and are compiled
when you build it, so you need a C compiler but no other library.

This is not a drop-in replacement for L<Text::MultiMarkdown>. That
module is a pure Perl port of MultiMarkdown 2. This one implements
MultiMarkdown 7, which supports the MultiMarkdown 6 syntax, so the
output differs, and it takes different options.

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

Read the file at PATH, which must be UTF-8.

=item filehandle => FH

Read FH to the end. This uses whatever FH returns, so give it an
C<:encoding(UTF-8)> layer if the text is not ASCII.

=item string => TEXT

Use TEXT, just as with the one-argument form.

=back

=item mmd_version

Return the version of the bundled MultiMarkdown library, such as
C<7.0.0-beta.2>. This works as a function or as a class method.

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

The language for the text the library adds itself, such as the
footnote links: C<en> (the default), C<es>, C<de>, C<fr>, C<nl>,
C<sv>, or C<he>.

=item critic

What to do with CriticMarkup: C<accept> or C<reject> all the proposed
changes. By default, the library marks them up.

=item compatibility

If true, only handle the original Markdown syntax.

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
formats, such as LaTeX, EPUB, and DOCX, are not available yet.

=cut

my $C = _constants();

my %Formats = (
	html => $C->{FORMAT_HTML},
	mmd  => $C->{FORMAT_MMD},
	);

my %Quotes = map {; $_ => $C->{"QUOTES_\U$_"} }
	qw(english dutch french german german_guillemets spanish swedish);

my %Languages = map {; $_ => $C->{"LANGUAGE_\U$_"} }
	qw(en es de fr nl sv he);

my %Documents = (
	auto     => 0,
	complete => $C->{MMD_OPTION_COMPLETE},
	snippet  => $C->{MMD_OPTION_SNIPPET},
	);

my %Critic = (
	accept => $C->{MMD_OPTION_CRITIC_ACCEPT},
	reject => $C->{MMD_OPTION_CRITIC_REJECT},
	);

my %Flags = (
	compatibility     => $C->{MMD_OPTION_COMPATIBILITY},
	random_note_ids   => $C->{MMD_OPTION_RANDOM_NOTE_ID},
	random_header_ids => $C->{MMD_OPTION_RANDOM_HEADER_ID},
	);

my %Defaults = (
	format   => 'html',
	document => 'auto',
	quotes   => 'english',
	language => 'en',
	critic   => undef,
	map {; $_ => 0 } keys %Flags,
	);

# The library packs the format, the smart quote style, and the language
# into the low bits of the options word. The masks say where.
my $Quote_shift    = _lowest_bit( $C->{MMD_SMART_QUOTE_MASK} );
my $Language_shift = _lowest_bit( $C->{MMD_LANGUAGE_MASK} );

sub _lowest_bit {
	my( $mask ) = @_;
	my $bit = 0;
	$bit++ until $mask & ( 1 << $bit );
	return $bit;
	}

sub new {
	my( $class, %args ) = @_;
	bless { options => _options( %args ) }, $class;
	}

sub convert {
	my $self = shift;
	croak "convert takes no options; give them to new"
		if ref $_[-1] eq 'HASH';
	_run( _input( @_ ), $self->{options} );
	}

sub multimarkdown {
	my $options = ( @_ and ref $_[-1] eq 'HASH' ) ? pop : {};
	_run( _input( @_ ), _options( %$options ) );
	}

my %Sources = (
	file       => \&_read_file,
	filehandle => \&_read_filehandle,
	string     => sub { $_[0] },
	);

# One argument is the text. Two are a source and its value.
sub _input {
	return $_[0] if @_ == 1;

	my $sources = join ', ', sort keys %Sources;
	croak "Give the text, or one of $sources and its value, "
		. "with any options in a hash reference at the end"
		unless @_ == 2;

	my( $source, $value ) = @_;
	croak "The source must be one of: $sources"
		unless defined $source and exists $Sources{$source};
	croak "No value for <$source>" unless defined $value;

	return $Sources{$source}->( $value );
	}

sub _read_file {
	my( $file ) = @_;
	open my $fh, '<:raw', $file or croak "Could not open <$file>: $!";
	my $text = do { local $/; <$fh> };
	croak "Could not read <$file>: $!" unless defined $text;
	utf8::decode( $text ) or croak "<$file> is not UTF-8";
	return $text;
	}

sub _read_filehandle {
	my( $fh ) = @_;
	croak "The value for <filehandle> is not an open filehandle"
		unless defined openhandle( $fh );
	my $text = do { local $/; <$fh> };
	croak "Could not read from the filehandle: $!" unless defined $text;
	return $text;
	}

sub mmd_version { _mmd_version() }

sub _choice {
	my( $name, $value, $table ) = @_;
	croak "No value for option <$name>" unless defined $value;
	return $table->{$value} if exists $table->{$value};
	croak "Invalid value <$value> for option <$name>; use one of: "
		. join ', ', sort keys %$table;
	}

sub _options {
	my %args = ( %Defaults, @_ );

	my @unknown = sort grep { ! exists $Defaults{$_} } keys %args;
	croak "Unknown option(s): @unknown" if @unknown;

	my $options =
		  _choice( 'format',   $args{format},   \%Formats )
		| _choice( 'quotes',   $args{quotes},   \%Quotes    ) << $Quote_shift
		| _choice( 'language', $args{language}, \%Languages ) << $Language_shift
		| _choice( 'document', $args{document}, \%Documents );

	$options |= _choice( 'critic', $args{critic}, \%Critic )
		if defined $args{critic};

	foreach my $flag ( keys %Flags ) {
		$options |= $Flags{$flag} if $args{$flag};
		}

	return $options;
	}

sub _run {
	my( $text, $options ) = @_;
	croak "No text to convert" unless defined $text;

	my $bytes = $text;
	utf8::encode( $bytes );

	my $result = _convert( $bytes, $options );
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

The bundled MultiMarkdown-7 library in F<mmd7/> is Copyright (c)
2024-2026 Fletcher T. Penney and is available under the MIT license;
see F<mmd7/LICENSE>. It includes code from other projects under their
own licenses, which the headers of those files describe.

=cut

1;
