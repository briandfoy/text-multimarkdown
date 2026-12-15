# MultiMarkdown 6 and 7 support: where it stands and what's next

Written 2026-12-15 to start a new session. The older `XS-PLAN.md`
had the original analysis (XS vs FFI, the CMake question, the
blockers), written when the XS code was going to live in this
distribution. It was deleted; it is in commit `1cee80f` and before.

## Where things are

| Repository                          | Branch    | Commit    | Version | State                                        |
| ----------------------------------- | --------- | --------- | ------- | -------------------------------------------- |
| `~/Dev/text-multimarkdown`          | `xs-mmd7` | `2484c29` | 2.001   | pushed; not merged to `master`; not released |
| `~/Dev/text-multimarkdown6-xs`      | `master`  | `4e90109` | 6.001   | on CPAN                                      |
| `~/Dev/text-multimarkdown7-xs`      | `master`  | `b2ff758` | 7.001   | on CPAN                                      |

`xs-mmd7` is on `origin` (GitHub), Bitbucket, and Codeberg. There is
no pull request for it.

## Work done on `xs-mmd7`

| Commit    | What it did                                                                   |
| --------- | ----------------------------------------------------------------------------- |
| `8fcfd0c` | Added an XS wrapper for the MultiMarkdown-7 C library, built without CMake    |
| `d9625d1` | Input as TEXT, or `file`/`filehandle`/`string`; options in a trailing hashref |
| `1daf650` | `encoding` option (default UTF-8); BOMs for UTF-8 and UTF-16LE/BE             |
| `c996ed2` | Renamed the module to `Text::MultiMarkdown7::XS`                              |
| `1160577` | Added `Text::MultiMarkdown6::XS`, `multimarkdown_version`, `multimarkdown()`  |
| `2484c29` | Moved both XS modules to their own distributions; this one is pure Perl again |

## How it works now

* Text::MultiMarkdown 2.001 is pure Perl again. Its META recommends
  Text::MultiMarkdown6::XS 6.001 and Text::MultiMarkdown7::XS 7.001.
* `multimarkdown_version`, in `markdown`, `new`, or `multimarkdown`:
  * none, or below 6: the pure Perl conversion, as before
  * 6 or 7 (or 6.x, 7.x): hand the string to `multimarkdown6` or
    `multimarkdown7` from the XS distribution. The other options are
    that module's, so this module's options, such as `tab_width`, are
    an error there.
  * the XS module isn't installed: warn once for each version, and
    convert with the pure Perl code
  * 8 and up, or not a number: croak
* `multimarkdown( TEXT [, \%options ] )` or
  `multimarkdown( file|filehandle|string => VALUE [, \%options ] )`
  reads the text with `Text::MultiMarkdown::Input`, then converts it.
  `encoding` defaults to UTF-8, and a UTF-8, UTF-16LE, or UTF-16BE
  byte order mark overrides it.
* Tests: `t/40-input.t` covers the input code, and
  `t/60-version-dispatch.t` covers the version option. `t/60` skips
  its XS cases when the XS modules aren't installed.

On 2026-12-15, `make test` passed: 32 files, 91 tests. `t/02-pod.t`
and `t/03-podcoverage.t` passed with `TEST_POD=1`. Neither XS module
is installed on this Mac, so the XS cases in `t/60` were skipped and
only the fallback was tested.

## Decisions already made

* The module names are Text::MultiMarkdown6::XS and
  Text::MultiMarkdown7::XS, which avoids ANDREWF's
  Text::MultiMarkdown::XS (an MMD 4 alpha).
* Each XS distribution builds its own shared object, so the two
  libraries no longer have to share one.
* The XS code is under the Artistic License 2.0. The bundled C
  libraries are MIT, and Text::MultiMarkdown stays BSD.
* Options go in a hash reference at the end. The sources are `file`,
  `filehandle`, and `string`. A filehandle with its own `:encoding`
  or `:utf8` layer is read as is.
* MultiMarkdown 6 is built with `DISABLE_OBJECT_POOL`, because only
  its command-line program sets up the global token pool.
* In Text::MultiMarkdown6::XS, `language` warns that it is ignored.
  That was decided before we found that MultiMarkdown 6 does support
  a language; see the open questions.

## Next steps

1. Install Text::MultiMarkdown6::XS and Text::MultiMarkdown7::XS
   here, then run `t/60-version-dispatch.t` again so its XS cases run.
2. Clean up what the in-distribution XS build left behind:
   * `.gitignore`: `*.obj` and `/MultiMarkdown.c`
   * `MANIFEST.SKIP`: `^MultiMarkdown\.c$`, `\.o$`, `\.obj$`, `\.bs$`
   * `XS-PLAN.md`: it still describes the XS code in this
     distribution
3. Decide whether `README.pod` and `script/MultiMarkdown.pl` should
   mention or support `multimarkdown_version`. Neither does now.
4. Review `xs-mmd7` and merge it into `master`.
5. Release Text::MultiMarkdown 2.001: give the `Changes` entry a date.
6. In the XS distributions:
   * Check that the Linux, macOS, and Windows workflows pass. Each
     repository has them, but nobody has looked at the results.
   * Known risks from the old `XS-PLAN.md`: MMD-7 is a beta; glibc-only
     `PTHREAD_RECURSIVE_MUTEX_INITIALIZER_NP` may break musl (Alpine);
     the `kpsewhich` `popen` in MMD-7's `latex.c` was never fully
     read; process-global state (`srand`, static tables, messages on
     stderr).
7. Other issues in this repository: branches for #7, #11, and #12
   exist. #10 (MultiMarkdown 6 syntax in the pure Perl code) is on
   hold until those land.

## Open questions

* Should Text::MultiMarkdown6::XS support `language` instead of
  ignoring it? MultiMarkdown 6 has the same language codes as 7
  (`en es de fr nl sv he`). The 6.x shim already sets the language
  and the quote style separately, and the Perl code always passes
  `LC_EN`. Supporting it would take a few lines of Perl and tests.
* MultiMarkdown 6 randomizes footnote links with `random_note_ids`,
  but not the footnote's own `<li id="fn:1">`. That's upstream
  behavior. Report it, or leave it?

## Ways of working

* Commit only when asked. In commit messages, keep every line under
  70 characters.
* For an issue, make one branch from a freshly pulled `master`, and
  read the issue on the web, not with `gh`.
* The upstream clones used so far were in a scratchpad folder that
  may be gone. Clone them again:
  `https://github.com/fletcher/MultiMarkdown-6` (6.8.0, `f71254b`) and
  `https://github.com/fletcher/MultiMarkdown-7` (7.0.0-beta.2,
  `a8df014`).
