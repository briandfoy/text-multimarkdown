package Text::MultiMarkdown7::XS;
use strict;
use warnings;

use Carp qw(croak);
use Encode ();
use Exporter qw(import);
use Scalar::Util qw(openhandle);

our $VERSION   = '1.005';
our @EXPORT_OK = qw(multimarkdown);

require XSLoader;
XSLoader::load( 'Text::MultiMarkdown', $VERSION );

=encoding utf8

=head1 NAME

Text::MultiMarkdown7::XS - Convert MultiMarkdown with the MultiMarkdown-7 C library

=head1 SYNOPSIS

	use Text::MultiMarkdown7::XS qw(multimarkdown);

	my $html = multimarkdown( $text );
	my $page = multimarkdown( $text, { document => 'complete' } );

	my $html = multimarkdown( file       => 'doc.md' );
	my $html = multimarkdown( filehandle => $fh, { quotes => 'french' } );
	my $html = multimarkdown( string     => $text );

	my $mmd  = Text::MultiMarkdown7::XS->new( quotes => 'french' );
	my $html = $mmd->convert( $text );
	my $html = $mmd->convert( file => 'doc.md' );

	my $version = Text::MultiMarkdown7::XS->mmd_version;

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
	encoding => 'UTF-8',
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
	my( $options, $encoding ) = _options( %args );
	bless { options => $options, encoding => $encoding }, $class;
	}

sub convert {
	my $self = shift;
	croak "convert takes no options; give them to new"
		if ref $_[-1] eq 'HASH';
	_run( _input( $self->{encoding}, @_ ), $self->{options} );
	}

sub multimarkdown {
	my $args = ( @_ and ref $_[-1] eq 'HASH' ) ? pop : {};
	my( $options, $encoding ) = _options( %$args );
	_run( _input( $encoding, @_ ), $options );
	}

my %Sources = (
	file       => \&_read_file,
	filehandle => \&_read_filehandle,
	string     => sub { $_[0] },
	);

# After the encoding, one argument is the text. Two are a source and
# its value.
sub _input {
	my $encoding = shift;
	return $_[0] if @_ == 1;

	my $sources = join ', ', sort keys %Sources;
	croak "Give the text, or one of $sources and its value, "
		. "with any options in a hash reference at the end"
		unless @_ == 2;

	my( $source, $value ) = @_;
	croak "The source must be one of: $sources"
		unless defined $source and exists $Sources{$source};
	croak "No value for <$source>" unless defined $value;

	return $Sources{$source}->( $value, $encoding );
	}

# A byte order mark says what the encoding is, whatever the option
# says, and is not part of the text.
my @Boms = (
	[ "\xEF\xBB\xBF" => 'UTF-8'    ],
	[ "\xFF\xFE"     => 'UTF-16LE' ],
	[ "\xFE\xFF"     => 'UTF-16BE' ],
	);

# Returns the text, or undef if the bytes are not valid, and the
# encoding it used.
sub _decode {
	my( $encoding, $bytes ) = @_;
	foreach my $bom ( @Boms ) {
		my( $mark, $name ) = @$bom;
		next unless substr( $bytes, 0, length $mark ) eq $mark;
		substr( $bytes, 0, length $mark, '' );
		$encoding = $name;
		last;
		}
	my $text = eval { Encode::decode( $encoding, $bytes, Encode::FB_CROAK ) };
	return ( $text, $encoding );
	}

sub _read_file {
	my( $file, $encoding ) = @_;
	open my $fh, '<:raw', $file or croak "Could not open <$file>: $!";
	my $bytes = do { local $/; <$fh> };
	croak "Could not read <$file>: $!" unless defined $bytes;
	my( $text, $used ) = _decode( $encoding, $bytes );
	croak "<$file> is not $used" unless defined $text;
	return $text;
	}

sub _read_filehandle {
	my( $fh, $encoding ) = @_;
	croak "The value for <filehandle> is not an open filehandle"
		unless defined openhandle( $fh );
	my $text = do { local $/; <$fh> };
	croak "Could not read from the filehandle: $!" unless defined $text;

	# A handle with its own decoding layer already returns characters,
	# but it leaves a byte order mark in them.
	if( grep { /\A(?:encoding|utf8)\b/ } PerlIO::get_layers( $fh ) ) {
		$text =~ s/\A\x{FEFF}//;
		return $text;
		}

	my( $decoded, $used ) = _decode( $encoding, $text );
	croak "The text from the filehandle is not $used"
		unless defined $decoded;
	return $decoded;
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

	croak "No value for option <encoding>" unless defined $args{encoding};
	croak "Unknown encoding <$args{encoding}>"
		unless Encode::find_encoding( $args{encoding} );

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

	return ( $options, $args{encoding} );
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
