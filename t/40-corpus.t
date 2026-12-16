use strict;
use warnings;
use Test::More;
use FindBin qw($Bin);
use File::Spec;

# Each t/corpus/NAME.mmd is converted with the default options and
# compared to t/corpus/NAME.out. To add a case, add both files.

my $class = 'Text::MultiMarkdown';
use_ok $class or BAIL_OUT("$class did not compile. Stopping");

my $dir = File::Spec->catdir( $Bin, 'corpus' );
opendir my $dh, $dir or BAIL_OUT("Could not open $dir: $!");
my @files = sort grep { /\.(?:mmd|out)\z/ } readdir $dh;
closedir $dh;

my %inputs  = map { /\A(.+)\.mmd\z/ ? ( $1 => 1 ) : () } @files;
my %outputs = map { /\A(.+)\.out\z/ ? ( $1 => 1 ) : () } @files;

ok scalar keys %inputs, 'corpus has input files';

foreach my $name ( sort keys %outputs ) {
	ok exists $inputs{$name}, "$name.out has a matching $name.mmd";
	}

foreach my $name ( sort keys %inputs ) {
	subtest $name => sub {
		ok exists $outputs{$name}, "$name.mmd has a matching $name.out"
			or return;

		my $markdown = slurp( File::Spec->catfile( $dir, "$name.mmd" ) );
		my $expected = slurp( File::Spec->catfile( $dir, "$name.out" ) );

		my $got = $class->new->markdown($markdown);
		is $got, $expected, 'output matches';
		};
	}

sub slurp {
	my( $file ) = @_;
	open my $fh, '<:encoding(UTF-8)', $file or die "Could not open $file: $!\n";
	local $/;
	return scalar <$fh>;
	}

done_testing();
