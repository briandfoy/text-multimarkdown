use strict;
use warnings;
use FindBin qw($Bin);
use Test::More;
use Test::Exception;

my $filename = "$Bin/Text-MultiMarkdown.mdtest/Markdown_Documentation_-_Syntax";
open my $file, '<', "$filename.xhtml" or die "Couldn't open $filename: $!";
my $expected = do {local $/ = undef; <$file>};

lives_ok {
    require "$Bin/../script/MultiMarkdown.pl";
} 'require MultiMarkdown.pl works';

my $out = '';
open my $fh, '>', \$out or die "Couldn't open a string: $!";
my $old = select $fh;
main("$filename.text");
select $old;
close $fh;
is($out, $expected, 'MultiMarkdown.pl does the right thing with the syntax guide');

done_testing();
