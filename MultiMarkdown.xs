#define PERL_NO_GET_CONTEXT
#include "EXTERN.h"
#include "perl.h"
#include "XSUB.h"

/* Only the shim: see mmd_shim.h for why this file never includes the
   library's headers or frees its memory itself. */
#include "mmd_shim.h"
#include "mmd6_shim.h"

MODULE = Text::MultiMarkdown		PACKAGE = Text::MultiMarkdown7::XS

PROTOTYPES: DISABLE

BOOT:
	tmx_initialize();

SV *
_mmd_version()
	PREINIT:
		char * version;
	CODE:
		version = tmx_version();
		if ( version == NULL ) {
			RETVAL = newSV(0);
		}
		else {
			RETVAL = newSVpv(version, 0);
			tmx_free(version);
		}
	OUTPUT:
		RETVAL

SV *
_convert(text, options)
		SV * text
		unsigned long options
	PREINIT:
		const char * in;
		STRLEN in_len;
		char * out;
		size_t out_len = 0;
	CODE:
		in  = SvPVbyte(text, in_len);
		out = tmx_convert(in, (size_t) in_len, options, &out_len);
		if ( out == NULL ) {
			RETVAL = newSV(0);
		}
		else {
			RETVAL = newSVpvn(out, out_len);
			tmx_free(out);
		}
	OUTPUT:
		RETVAL

HV *
_constants()
	PREINIT:
		const tmx_constant * c;
	CODE:
		RETVAL = newHV();
		sv_2mortal((SV *) RETVAL);
		for ( c = tmx_constants; c->name != NULL; c++ ) {
			(void) hv_store(RETVAL, c->name, strlen(c->name), newSVuv(c->value), 0);
		}
	OUTPUT:
		RETVAL

MODULE = Text::MultiMarkdown		PACKAGE = Text::MultiMarkdown6::XS

PROTOTYPES: DISABLE

SV *
_mmd_version()
	PREINIT:
		char * version;
	CODE:
		version = tmx6_version();
		if ( version == NULL ) {
			RETVAL = newSV(0);
		}
		else {
			RETVAL = newSVpv(version, 0);
			tmx6_free(version);
		}
	OUTPUT:
		RETVAL

SV *
_convert(text, extensions, format, quotes, language, critic)
		SV * text
		unsigned long extensions
		short format
		short quotes
		short language
		int critic
	PREINIT:
		const char * in;
		STRLEN in_len;
		char * out;
		size_t out_len = 0;
	CODE:
		in  = SvPVbyte(text, in_len);
		out = tmx6_convert(in, (size_t) in_len, extensions, format, quotes, language, critic, &out_len);
		if ( out == NULL ) {
			RETVAL = newSV(0);
		}
		else {
			RETVAL = newSVpvn(out, out_len);
			tmx6_free(out);
		}
	OUTPUT:
		RETVAL

HV *
_constants()
	PREINIT:
		const tmx_constant * c;
	CODE:
		RETVAL = newHV();
		sv_2mortal((SV *) RETVAL);
		for ( c = tmx6_constants; c->name != NULL; c++ ) {
			(void) hv_store(RETVAL, c->name, strlen(c->name), newSVuv(c->value), 0);
		}
	OUTPUT:
		RETVAL
