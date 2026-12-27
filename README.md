# picoruby-md4c

[md4c](https://github.com/mity/md4c) (a CommonMark/GFM parser in C) for
[PicoRuby](https://github.com/picoruby/picoruby).

- `Md4c.to_html` renders HTML with md4c's own renderer (`md_html`).
- `Md4c.events` returns md4c's callbacks as a flat array, for building your own tree or HTML.

It builds on the mruby VM of PicoRuby (`PICORB_VM_MRUBY`): the POSIX host VM and the wasm builds.
The mruby/c VM is not supported.

## Installation

Add the gem to your build config (`MRuby::Build` or `MRuby::CrossBuild`), pinned to a commit of
this repository:

```ruby
conf.gem github: 'minishibakobo/picoruby-md4c', checksum_hash: '<commit of minishibakobo/picoruby-md4c>'
```

At build time the gem fetches md4c from `https://github.com/mity/md4c.git` at the commit pinned in
`mrbgem.rake`, into `lib/md4c/` of the gem, and compiles it with the gem. The build needs `git` and
network access.

## Usage

```ruby
Md4c.to_html("# Title\n\n~~old~~ *new*\n")
# => "<h1>Title</h1>\n<p><del>old</del> <em>new</em></p>\n"

Md4c.to_html(text, Md4c::DIALECT_COMMONMARK)
Md4c.to_html(text, Md4c::DIALECT_GITHUB | Md4c::FLAG_NOHTML)
Md4c.to_html(text, Md4c::DIALECT_GITHUB, Md4c::HTML_FLAG_XHTML)

Md4c.events("Hello *world*\n")
# => [[Md4c::ENTER_BLOCK, Md4c::BLOCK_DOC, nil],
#     [Md4c::ENTER_BLOCK, Md4c::BLOCK_P, nil],
#     [Md4c::TEXT, Md4c::TEXT_NORMAL, "Hello "],
#     [Md4c::ENTER_SPAN, Md4c::SPAN_EM, nil],
#     [Md4c::TEXT, Md4c::TEXT_NORMAL, "world"],
#     [Md4c::LEAVE_SPAN, Md4c::SPAN_EM],
#     [Md4c::LEAVE_BLOCK, Md4c::BLOCK_P],
#     [Md4c::LEAVE_BLOCK, Md4c::BLOCK_DOC]]
```

| Method | Behavior |
|---|---|
| `Md4c.to_html(text, flags = DIALECT_GITHUB, html_flags = 0)` | HTML from `md_html`. `flags` takes `FLAG_*` and `DIALECT_*`, `html_flags` takes `HTML_FLAG_*` |
| `Md4c.events(text, flags = DIALECT_GITHUB)` | Array of events, in the order md4c calls back. `flags` takes `FLAG_*` and `DIALECT_*` |

`text` is a String, passed to md4c byte for byte and read as UTF-8; anything else raises
`TypeError`. Flags outside an unsigned 32-bit value, or a text longer than 4 GiB, raise
`ArgumentError`. Both methods raise `RuntimeError` when md4c fails.

### Events

| Event | Shape |
|---|---|
| enter a block | `[ENTER_BLOCK, BLOCK_*, detail]` |
| leave a block | `[LEAVE_BLOCK, BLOCK_*]` |
| enter a span | `[ENTER_SPAN, SPAN_*, detail]` |
| leave a span | `[LEAVE_SPAN, SPAN_*]` |
| text | `[TEXT, TEXT_*, "string"]` |

`detail` is a Hash with Symbol keys, or `nil` for the types without details:

| Type | Detail |
|---|---|
| `BLOCK_UL` | `tight`, `mark` |
| `BLOCK_OL` | `tight`, `start`, `delimiter` |
| `BLOCK_LI` | `task`, `checked` |
| `BLOCK_H` | `level` |
| `BLOCK_CODE` | `info`, `lang`, `fence` (`nil` for an indented block) |
| `BLOCK_TABLE` | `col_count`, `head_row_count`, `body_row_count` |
| `BLOCK_TH`, `BLOCK_TD` | `align` (`:left`, `:center`, `:right` or `nil`) |
| `BLOCK_ADMONITION` | `type` |
| `BLOCK_FOOTNOTE_DEF` | `id`, `ref_count`, `label` |
| `BLOCK_BLANK` | `lines` |
| `SPAN_A` | `href`, `title`, `autolink` |
| `SPAN_IMG` | `src`, `title` |
| `SPAN_WIKILINK` | `target` |
| `SPAN_FOOTNOTE_REF` | `id`, `ref_id`, `label` |

Counts and ids are Integers, flags are `true`/`false`, the rest are Strings or `nil`. String
details are md4c's attribute text: backslash escapes are resolved, entities such as `&amp;` are
left as written, and an empty or missing one is `nil`.

### Constants

The event kinds `ENTER_BLOCK`, `LEAVE_BLOCK`, `ENTER_SPAN`, `LEAVE_SPAN` and `TEXT` belong to
this gem. The other constants are Integers named after md4c's without the `MD_` prefix: `FLAG_*`,
`DIALECT_COMMONMARK`, `DIALECT_GITHUB`, `BLOCK_*`, `SPAN_*` and `TEXT_*` from
[md4c.h](https://github.com/mity/md4c/blob/master/src/md4c.h), and `HTML_FLAG_VERBATIM_ENTITIES`,
`HTML_FLAG_SKIP_UTF8_BOM` and `HTML_FLAG_XHTML` from
[md4c-html.h](https://github.com/mity/md4c/blob/master/src/md4c-html.h). md4c.h also lists the
flag each extension block or span needs (for example `FLAG_ADMONITIONS` for `BLOCK_ADMONITION`).

## Raw HTML

`to_html` passes raw HTML in the input through to the output, as CommonMark specifies. For input
you do not trust, add `FLAG_NOHTML` or sanitize the output.

## picoruby-markdown

PicoRuby ships [picoruby-markdown](https://github.com/picoruby/picoruby/tree/master/mrbgems/picoruby-markdown),
a pure Ruby parser that covers a subset of Markdown with a small footprint, also on
microcontrollers and the mruby/c VM. Use picoruby-md4c when you need full CommonMark/GFM and the
mruby VM is available.

## Development

The tests need git, a C compiler and the CRuby in `.ruby-version`.

```
rake test
```

[picorake](https://github.com/minishibakobo/picorake) runs the same tasks. The first run fetches PicoRuby at the commit in
`test/run.rb` and builds it with this gem (`test/build_config.rb`), and md4c's `md2html`, in `build/`. They are built again
when the content of what they are made from changes. The tests run with
[picoruby-picotest](https://github.com/picoruby/picoruby/tree/master/mrbgems/picoruby-picotest). `test/spec_test.rb` renders
every example of md4c's own test files and compares the result with `md2html`.

`bundle install` and `rake lint` check the code that CRuby runs with RuboCop's Lint.

## License

MIT (see `LICENSE`).

md4c is MIT licensed, copyright Martin Mitáš and others (`lib/md4c/LICENSE.md`). A binary built
with this gem contains md4c: include md4c's license text when you distribute it.
