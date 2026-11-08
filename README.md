# picoruby-md4c

[md4c](https://github.com/mity/md4c) (a CommonMark/GFM parser in C) for
[PicoRuby](https://github.com/picoruby/picoruby).

- `Md4c.events` returns md4c's callbacks as a flat array, for building your own tree or HTML.
- `Md4c.to_html` renders HTML with md4c's own renderer (`md_html`).

It builds on the mruby VM of PicoRuby (`PICORB_VM_MRUBY`): the POSIX host VM and the wasm builds.
The mruby/c VM is not supported.

## Installation

```ruby
conf.gem github: 'bash0C7/picoruby-md4c', checksum_hash: '<commit>'
```

The gem fetches md4c from `https://github.com/mity/md4c.git` at the commit pinned in
`mrbgem.rake` (v0.6.0) into `lib/md4c/` of the gem at build time. The build needs `git`
and network access.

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
| `Md4c.to_html(text, flags = DIALECT_GITHUB, html_flags = 0)` | HTML from `md_html`. `html_flags` takes `HTML_FLAG_*` |
| `Md4c.events(text, flags = DIALECT_GITHUB)` | Array of events, in the order md4c calls back |

Both raise `RuntimeError` when md4c fails.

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

String details are the source text as md4c gives it: entities such as `&amp;` are not decoded.

### Constants

The constants keep md4c's names without the `MD_` prefix: `FLAG_*`, `DIALECT_COMMONMARK`,
`DIALECT_GITHUB`, `HTML_FLAG_*`, `BLOCK_*`, `SPAN_*` and `TEXT_*` (see `md4c.h` and
`md4c-html.h`).

## Raw HTML

`to_html` passes raw HTML in the input through to the output, as CommonMark specifies. For
input you do not trust, add `FLAG_NOHTML` or sanitize the output.

## picoruby-markdown

PicoRuby ships [picoruby-markdown](https://github.com/picoruby/picoruby/tree/master/mrbgems/picoruby-markdown),
a pure Ruby parser that covers a subset of Markdown with a small footprint, also on
microcontrollers and the mruby/c VM. Use picoruby-md4c when you need full CommonMark/GFM
and the mruby VM is available.

## Testing

```
rake test
```

Fetches PicoRuby at a pinned commit into `vendor/picoruby`, builds a host VM with this gem
(`build_config/test.rb`) and runs `test/` with
[picoruby-picotest](https://github.com/picoruby/picoruby/tree/master/mrbgems/picoruby-picotest).
`test/spec_test.rb` renders every example of md4c's spec files (`lib/md4c/test/*.txt`) with
`to_html` and with md4c's `md2html` built from the same commit (`vendor/md2html`), and requires
the two outputs to be byte for byte the same.

To use a PicoRuby checkout you already have at the pinned commit instead of cloning, pass its
path: `PICORUBY_SOURCE=/path/to/picoruby rake test` (copied without its `build/`).

On macOS with Homebrew, the build links OpenSSL: set
`LIBRARY_PATH="$(brew --prefix openssl@3)/lib"`.

## License

MIT (see `LICENSE`).

md4c is MIT licensed, copyright Martin Mitáš and others (`lib/md4c/LICENSE.md`). A binary
built with this gem contains md4c: include md4c's license text when you distribute it.
