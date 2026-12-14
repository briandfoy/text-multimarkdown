package Text::MultiMarkdown::Input;
use strict;
use warnings;

use Carp qw(croak);
use Encode ();
use Scalar::Util qw(openhandle);

our $VERSION = '1.005';

# Errors are about the caller's arguments, so Carp should report them
# from the caller of these modules, not from here.
our @CARP_NOT = qw(
	Text::MultiMarkdown
	Text::MultiMarkdown6::XS
	Text::MultiMarkdown7::XS
	);

=encoding utf8

=head1 NAME

Text::MultiMarkdown::Input - Read the text for the multimarkdown functions

=head1 SYNOPSIS

	use Text::MultiMarkdown::Input;

	Text::MultiMarkdown::Input::check_encoding( $encoding );
	my $text = Text::MultiMarkdown::Input::read_text( $encoding, @args );

=head1 DESCRIPTION

This is the shared code that turns the arguments of the
C<multimarkdown> functions in L<Text::MultiMarkdown>,
L<Text::MultiMarkdown6::XS>, and L<Text::MultiMarkdown7::XS> into a
character string. It's for those modules, not for you.

=over 4

=item check_encoding( ENCODING )

Croak unless ENCODING is defined and is a name L<Encode> recognizes.

=item read_text( ENCODING, ARGS )

Return the text from ARGS, which are the arguments before the options
hash reference. One argument is the text itself. Two are C<file>,
C<filehandle>, or C<string> and its value.

A file, or a filehandle without its own C<:encoding> or C<:utf8>
layer, is decoded with ENCODING, unless it starts with a UTF-8,
UTF-16LE, or UTF-16BE byte order mark, which decides the encoding
instead. A byte order mark is never part of the text.

=back

=head1 SOURCE AVAILABILITY

This module is in Github:

	https://github.com/briandfoy/text-multimarkdown

=head1 AUTHOR

brian d foy

=head1 COPYRIGHT AND LICENSE

This code is available under the Artistic License 2.0.

=cut

sub check_encoding {
	my( $encoding ) = @_;
	croak "No value for option <encoding>" unless defined $encoding;
	croak "Unknown encoding <$encoding>"
		unless Encode::find_encoding( $encoding );
	return 1;
	}

my %Sources = (
	file       => \&_read_file,
	filehandle => \&_read_filehandle,
	string     => sub { $_[0] },
	);

# After the encoding, one argument is the text. Two are a source and
# its value.
sub read_text {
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

1;
