use strict;
use warnings;

use Test::More;

my $class = 'Text::MultiMarkdown6::XS';

use_ok( $class ) or BAIL_OUT( "$class did not compile" );

my $version = $class->mmd_version;
like( $version, qr/\A6\./, 'the bundled library is MultiMarkdown 6' );
diag( "MultiMarkdown $version" );

# Both libraries are in one shared object, so loading the second
# module must not load it again or mix up the libraries.
use_ok( 'Text::MultiMarkdown7::XS' );
like( Text::MultiMarkdown7::XS->mmd_version, qr/\A7\./,
	'Text::MultiMarkdown7::XS still has MultiMarkdown 7' );
like( Text::MultiMarkdown6::XS->mmd_version, qr/\A6\./,
	'Text::MultiMarkdown6::XS still has MultiMarkdown 6' );

done_testing();
