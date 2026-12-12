use strict;
use warnings;
use Test::More;
use FindBin qw($Bin);
use File::Spec;

# Each t/corpus/NAME.mmd is converted and compared to t/corpus/NAME.out.
# To add a case, add both files. Two more files are optional:
#
#   NAME.opts  options for new(), one "key = value" per line;
#              lines that start with # are comments
#   NAME.warn  the exact warnings expected; with no .warn file, the
#              case must not warn at all

my $class = 'Text::MultiMarkdown';
use_ok $class or BAIL_OUT("$class did not compile. Stopping");

my $dir = File::Spec->catdir( $Bin, 'corpus' );
opendir my $dh, $dir or BAIL_OUT("Could not open $dir: $!");
my @files = sort grep { /\.(?:mmd|out|opts|warn)\z/ } readdir $dh;
closedir $dh;

my %inputs = map { /\A(.+)\.mmd\z/ ? ( $1 => 1 ) : () } @files;

ok scalar keys %inputs, 'corpus has input files';

foreach my $file ( grep { ! /\.mmd\z/ } @files ) {
	( my $name = $file ) =~ s/\.[^.]+\z//;
	ok exists $inputs{$name}, "$file has a matching $name.mmd";
	}

foreach my $name ( sort keys %inputs ) {
	subtest $name => sub {
		my $path = sub { File::Spec->catfile( $dir, "$name.$_[0]" ) };

		ok -e $path->('out'), "$name.mmd has a matching $name.out"
			or return;

		my %options  = -e $path->('opts') ? read_options( $path->('opts') ) : ();
		my $markdown = slurp( $path->('mmd') );
		my $expected = slurp( $path->('out') );
		my $expected_warnings = -e $path->('warn') ? slurp( $path->('warn') ) : '';

		my $warnings = '';
		local $SIG{__WARN__} = sub { $warnings .= $_[0] };
		my $got = $class->new(%options)->markdown($markdown);

		is $got,      $expected,          'output matches';
		is $warnings, $expected_warnings, 'warnings match';
		};
	}

sub read_options {
	my( $file ) = @_;
	my %options;
	foreach my $line ( split /\n/, slurp($file) ) {
		next if $line =~ /\A\s*(?:#|\z)/;
		my( $key, $value ) = $line =~ /\A\s*(\w+)\s*=\s*(.*?)\s*\z/
			or die "Bad line in $file: $line\n";
		$options{$key} = $value;
		}
	return %options;
	}

sub slurp {
	my( $file ) = @_;
	open my $fh, '<:encoding(UTF-8)', $file or die "Could not open $file: $!\n";
	local $/;
	return scalar <$fh>;
	}

done_testing();
