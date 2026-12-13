# Plan: an XS wrapper around the MultiMarkdown-7 C library

Status: exploration only, nothing built yet (2026-12-12).

## Goal

A CPAN distribution whose Perl is a thin layer over Fletcher Penney's C
library ([fletcher/MultiMarkdown-7](https://github.com/fletcher/MultiMarkdown-7)),
built with XS from C sources bundled in the distribution. It must build
and pass tests on Linux (glibc and musl), macOS, and Windows (Strawberry
Perl first, then MSVC-built perls).

## Why XS, and why CMake is not needed

* MMD-6 is deprecated upstream; MMD-7 (`7.0.0-beta.2`, branch `develop`)
  is the target.
* Upstream's CMake build makes only a STATIC library and installs neither
  the library nor `libMultiMarkdown7.h`, so there is nothing for FFI to
  load. FFI would have to compile the same sources anyway.
* The re2c scanners (`src/mmd_line_scanner.c`, `src/mmd_token_scanner.c`)
  are committed; the build runs no generators. The main parser,
  `src/mmd_parser_hand_2.c`, is written by hand.
* `Package.swift` already builds the library without CMake: an explicit
  list of `.c` files, include paths `src`, `src/export`, `src/import`,
  a hand-written `src/swiftpm/private/version.h`, and `gnu11`. Makefile.PL
  can do the same thing.
* Upstream CI builds with CMake on `ubuntu-latest`, `macos-15`, and
  `windows-latest` (gcc and `cl`), so the C code already compiles on all
  three platforms.

## Blockers and risks

| #  | Issue                                  | Platforms    | Severity |
| -- | -------------------------------------- | ------------ | -------- |
| 1  | MMD-7 is still beta                    | all          | High     |
| 2  | CPAN namespace owned by another author | all          | High     |
| 3  | malloc/free mismatch with perl.h       | Windows      | High     |
| 4  | kpsewhich popen in LaTeX export        | all          | High     |
| 5  | Library reads local files              | all          | Medium   |
| 6  | glibc-only pthread initializers        | Linux (musl) | Medium   |
| 7  | Inconsistent WIN32 guards              | Windows      | Medium   |
| 8  | clock_gettime without _GNU_SOURCE      | Linux        | Low      |
| 9  | Metadata needs private read_ctx.h      | all          | Low      |
| 10 | Process-global state                   | all          | Low      |
| 11 | Subdirectory objects and make variants | all          | Medium   |
| 12 | Output differs from pure-Perl module   | all          | Design   |
| 13 | Objects need -fPIC                     | Linux        | Low      |
| 14 | No FILE pointers across C runtimes     | Windows      | Medium   |
| 15 | Windows realpath replacement           | Windows      | Low      |

1. The API may still change. Copy in one exact upstream commit and record
   it, or wait for 7.0.0.
2. ANDREWF owns `Text::MultiMarkdown::XS` (a 0.001_03 alpha for MMD 4).
   Ask for co-maintainer rights on PAUSE, or pick another name.
3. On Windows, `perl.h` remaps `malloc`, `free`, and the stdio functions.
   Put every library call, and the `free` of its results, in a C file that
   does not include `perl.h`; XS calls only that shim.
4. `latex.c` has `embed_input_file()`, which runs `popen("kpsewhich %s")`
   with a file name from the document. That looks like shell injection.
   Found in a partial read; its callers are unchecked. Patch it out or do
   not offer LaTeX output until checked.
5. Transclusion (`MMD_OPTION_TRANSCLUDE`) and the asset options read local
   files; epub and textbundle force `MMD_OPTION_STORE_ASSETS` on;
   `zip_extract_to_path()` calls `chdir`. Default these off, start with
   HTML and MMD output only, and never call the zip extractor.
6. `PTHREAD_RECURSIVE_MUTEX_INITIALIZER_NP` (in `stack.c`,
   `mmd_node_pool.c`, `vector_line_node.c`) is glibc-only and will likely
   break Alpine. Patch the copy to use `pthread_mutexattr_settype`.
7. Some files test a bare `#if WIN32`. MinGW gcc defines `WIN32`; MSVC
   does not. Pass `-DWIN32` on MSWin32.
8. `mmd_core.c` and `toc_node.c` call `clock_gettime` without `<time.h>`
   or `_GNU_SOURCE`. Compile with `-std=gnu11 -D_GNU_SOURCE`.
9. `read_ctx` is opaque in the public header. Reading metadata needs the
   private `read_ctx.h`. Accept that, or leave metadata out of version 1.
10. `mmd_initialize()` calls `srand()`; the docx export rewrites static
    tables on every call; messages go to `stderr`. Call `mmd_initialize()`
    once in `BOOT:` and document that ithreads are unsupported. Perl's
    own `rand` does not use libc's, so it is unaffected.
11. `make` programs differ (GNU make, BSD make, nmake). Generate one
    explicit compile rule per source file in `postamble` (`-o` for gcc and
    clang, `/Fo` for MSVC) and link the objects through `OBJECT`, so there
    is no `ar` versus `lib.exe` logic.
12. The output differs from this module (MMD 2.x versus MMD 7). Ship it as
    a separate distribution, not a replacement.
13. The objects end up in the XS shared object, so compile them with
    `$(CCCDLFLAGS)` (`-fPIC`), or the link fails on x86_64.
14. Use only the `mmd_*_str_len_to_str` functions, never the `FILE *`
    ones, because Perl and the library may use different C runtimes.
15. `transclude.c` defines its own `realpath` under WIN32, which may clash
    with MinGW headers. Check on the first build.

## Steps

1. **Decide.** The distribution name (blocker 2), the upstream commit to
   copy, the minimum Perl version (5.008 is fine for XS), and whether
   Text::MultiMarkdown should ever use the new module as a backend.
2. **Copy the C sources.** Write `tools/vendor-mmd7` to copy the library
   `.c` and `.h` files into `mmd7/`, taking the list from `Package.swift`
   and leaving out `main.c` and `getopt.c`. Add a hand-written
   `version.h`, record the commit in `mmd7/UPSTREAM`, and keep local fixes
   (blockers 4 and 6) as separate patch files.
3. **Collect licenses.** MIT (MMD, miniz, yxml, aho-corasick), BSD-3
   (uthash), public domain (base64).
4. **Makefile.PL.** Include paths `-Immd7 -Immd7/export -Immd7/import`;
   `-std=gnu11 -D_GNU_SOURCE` with gcc and clang; `-DWIN32` on MSWin32;
   `/utf-8` with MSVC; `$(CCCDLFLAGS)` everywhere; `-lpthread` where
   needed; leave `USE_CURL` undefined so there is no network code.
5. **XS layer.**
   * `BOOT: mmd_initialize();`
   * `_convert(SV *text, U32 options)` through the shim (blocker 3),
     calling `mmd_process_str_len_to_str` with transclusion and asset
     options off.
   * `version()` wrapping `mmd_version()`.
   * Constants for `FORMAT_*`, `QUOTES_*`, `LANGUAGE_*`, and
     `MMD_OPTION_*`. Format, quote style, and language share bits 0-12
     of the options word, so the Perl side packs them.
6. **Perl API.** `multimarkdown($text, %opts)` and
   `new(%opts)->convert($text)`. Encode input to UTF-8 and decode output.
   Formats start with HTML (snippet or complete) and MMD; LaTeX after
   blocker 4. Unsafe options need an explicit `allow_files` switch.
7. **Tests.** Port upstream's `tests/MMD7Tests` fixtures; loop
   conversions under valgrind or `Test::LeakTrace`; test Unicode round
   trips and that unsafe options are refused by default.
8. **CI.** See the matrix below.
9. **Optional.** Let Text::MultiMarkdown use the new module as a backend
   when it is installed, behind a flag.

## CI matrix

| OS      | Perl / compiler       | Reason                   |
| ------- | --------------------- | ------------------------ |
| Ubuntu  | system perl, gcc      | glibc baseline           |
| Alpine  | perl, gcc, musl       | musl pthread (issue 6)   |
| macOS   | system perl, clang    | upstream's home platform |
| Windows | Strawberry, MinGW gcc | main Windows target      |
| Windows | MSVC-built perl       | MSVC flags, nmake        |

## Not verified yet

* The ends of `src/export/latex.c` and `src/export/html.c`, including
  whatever calls `embed_input_file()`.
* The `.h` files: whether `il8n.h` defines variables that break linking,
  and which header pulls in `pthread.h`.
* The source count: `Package.swift` was read as 42 `.c` files and CMake's
  `src_files` as 35. The copy script should settle it.
* Whether MinGW accepts `__thread` in `html.c` and `latex.c` (it usually
  does) and whether MSVC gets `__declspec(thread)`.
* Nothing has been compiled.

## Other CPAN modules for MultiMarkdown

* Text::MultiMarkdown::XS (ANDREWF): XS over MMD 4, alpha.
* Template::Plugin::MultiMarkdown: prefers the XS module, falls back to
  pure Perl.
* Text::Markup::Multimarkdown: Text::Markup parser that uses this module.
* Pandoc: wraps the `pandoc` binary, whose `markdown_mmd` reader handles
  MultiMarkdown.
* Patterns for wrapping C Markdown libraries: CommonMark (libcmark) with
  Alien::cmark, Text::Markdown::Discount, Text::Markdown::Hoedown.

## Sources

* [fletcher/MultiMarkdown-7](https://github.com/fletcher/MultiMarkdown-7)
* [MMD-7 Developer's Guide](https://fletcher.github.io/MultiMarkdown-7/docs/dev.html)
* [fletcher/MultiMarkdown-6](https://github.com/fletcher/MultiMarkdown-6)
* [Text::MultiMarkdown::XS](https://web.do.metacpan.org/release/ANDREWF/Text-MultiMarkdown-XS-0.001_03/view/README.md)
