class Md4cTest < Picotest::Test
  def test_events_of_a_paragraph
    expected = [
      [Md4c::ENTER_BLOCK, Md4c::BLOCK_DOC, nil],
      [Md4c::ENTER_BLOCK, Md4c::BLOCK_P, nil],
      [Md4c::TEXT, Md4c::TEXT_NORMAL, "Hello "],
      [Md4c::ENTER_SPAN, Md4c::SPAN_EM, nil],
      [Md4c::TEXT, Md4c::TEXT_NORMAL, "world"],
      [Md4c::LEAVE_SPAN, Md4c::SPAN_EM],
      [Md4c::LEAVE_BLOCK, Md4c::BLOCK_P],
      [Md4c::LEAVE_BLOCK, Md4c::BLOCK_DOC]
    ]
    assert_equal expected, Md4c.events("Hello *world*\n")
  end

  def test_events_carry_block_details
    events = Md4c.events("## Title\n\n3. one\n4. two\n\n```ruby title\nx\n```\n")
    detail = ->(type) { events.find { |ev| ev[0] == Md4c::ENTER_BLOCK && ev[1] == type }[2] }
    assert_equal({ level: 2 }, detail.call(Md4c::BLOCK_H))
    assert_equal({ tight: true, start: 3, delimiter: "." }, detail.call(Md4c::BLOCK_OL))
    assert_equal({ info: "ruby title", lang: "ruby", fence: "`" }, detail.call(Md4c::BLOCK_CODE))
  end

  def test_events_carry_list_and_task_details
    events = Md4c.events("- [x] done\n- [ ] todo\n")
    details = events.select { |ev| ev[0] == Md4c::ENTER_BLOCK }.map { |ev| ev[2] }
    assert_equal({ tight: true, mark: "-" }, details[1])
    assert_equal({ task: true, checked: true }, details[2])
    assert_equal({ task: true, checked: false }, details[3])
  end

  def test_events_carry_table_details
    events = Md4c.events("| a | b |\n|:--|--:|\n| 1 | 2 |\n")
    entered = events.select { |ev| ev[0] == Md4c::ENTER_BLOCK }
    assert_equal({ col_count: 2, head_row_count: 1, body_row_count: 1 }, entered[1][2])
    assert_equal [Md4c::BLOCK_TH, { align: :left }], [entered[4][1], entered[4][2]]
    assert_equal [Md4c::BLOCK_TH, { align: :right }], [entered[5][1], entered[5][2]]
  end

  def test_events_carry_span_details
    events = Md4c.events("[a](/x \"T\") ![b](/y.png) https://example.com\n")
    spans = events.select { |ev| ev[0] == Md4c::ENTER_SPAN }.map { |ev| [ev[1], ev[2]] }
    assert_equal [Md4c::SPAN_A, { href: "/x", title: "T", autolink: false }], spans[0]
    assert_equal [Md4c::SPAN_IMG, { src: "/y.png", title: nil }], spans[1]
    assert_equal [Md4c::SPAN_A, { href: "https://example.com", title: nil, autolink: true }], spans[2]
  end

  def test_events_carry_extension_details
    flags = Md4c::DIALECT_GITHUB | Md4c::FLAG_WIKILINKS
    events = Md4c.events("> [!NOTE]\n> text\n\na[^n] [[Page]]\n\n[^n]: note\n\n| a |\n|:-:|\n| 1 |\n", flags)
    detail = ->(kind, type) { events.find { |ev| ev[0] == kind && ev[1] == type }[2] }
    assert_equal({ type: "note" }, detail.call(Md4c::ENTER_BLOCK, Md4c::BLOCK_ADMONITION))
    assert_equal({ id: 1, ref_id: 1, label: "n" }, detail.call(Md4c::ENTER_SPAN, Md4c::SPAN_FOOTNOTE_REF))
    assert_equal({ id: 1, ref_count: 1, label: "n" }, detail.call(Md4c::ENTER_BLOCK, Md4c::BLOCK_FOOTNOTE_DEF))
    assert_equal({ target: "Page" }, detail.call(Md4c::ENTER_SPAN, Md4c::SPAN_WIKILINK))
    assert_equal({ align: :center }, detail.call(Md4c::ENTER_BLOCK, Md4c::BLOCK_TH))
  end

  def test_events_report_a_nul_byte
    texts = Md4c.events("a\0b\n").select { |ev| ev[0] == Md4c::TEXT }.map { |ev| ev[1] }
    assert_equal [Md4c::TEXT_NORMAL, Md4c::TEXT_NULLCHAR, Md4c::TEXT_NORMAL], texts
  end

  def test_events_of_a_large_document_stay_intact_across_gc
    text = "- *a* `b` [c](/d) ~~e~~\n" * 300
    first = Md4c.events(text)
    GC.start
    second = Md4c.events(text)
    assert first.size > 5000
    assert_equal first, second
    count = ->(kind) { first.select { |ev| ev[0] == kind }.size }
    assert_equal count.call(Md4c::ENTER_BLOCK), count.call(Md4c::LEAVE_BLOCK)
    assert_equal count.call(Md4c::ENTER_SPAN), count.call(Md4c::LEAVE_SPAN)
  end

  def test_rejects_flags_out_of_range
    assert_raise(ArgumentError) { Md4c.to_html("a", -1) }
    assert_raise(ArgumentError) { Md4c.events("a", 1 << 32) }
    assert_raise(ArgumentError) { Md4c.to_html("a", 0, 1 << 32) }
  end

  def test_events_follow_the_flags
    commonmark = Md4c.events("~~gone~~\n", Md4c::DIALECT_COMMONMARK)
    github = Md4c.events("~~gone~~\n", Md4c::DIALECT_GITHUB)
    assert_false commonmark.any? { |ev| ev[0] == Md4c::ENTER_SPAN }
    assert_equal [Md4c::ENTER_SPAN, Md4c::SPAN_DEL, nil], github[2]
  end

  def test_events_report_blank_lines
    events = Md4c.events("a\n\n\nb\n", Md4c::FLAG_PRESERVEBLANKLINES)
    blank = events.find { |ev| ev[0] == Md4c::ENTER_BLOCK && ev[1] == Md4c::BLOCK_BLANK }
    assert_equal({ lines: 2 }, blank[2])
  end

  def test_events_report_raw_html_as_text
    events = Md4c.events("<div>\nhi\n</div>\n")
    html = events.select { |ev| ev[0] == Md4c::TEXT }.map { |ev| [ev[1], ev[2]] }
    assert_equal "<div>\nhi\n</div>\n", html.map { |ev| ev[1] }.join
    assert html.all? { |ev| ev[0] == Md4c::TEXT_HTML }
  end

  def test_to_html_renders_github_by_default
    assert_equal "<p><del>a</del> <a href=\"https://example.com\">https://example.com</a></p>\n",
                 Md4c.to_html("~~a~~ https://example.com\n")
  end

  def test_to_html_follows_the_flags
    assert_equal "<p>~~a~~</p>\n", Md4c.to_html("~~a~~\n", Md4c::DIALECT_COMMONMARK)
  end

  def test_to_html_passes_raw_html_unless_told_not_to
    assert_equal "<p><b>x</b></p>\n", Md4c.to_html("<b>x</b>\n")
    assert_equal "<p>&lt;b&gt;x&lt;/b&gt;</p>\n", Md4c.to_html("<b>x</b>\n", Md4c::DIALECT_GITHUB | Md4c::FLAG_NOHTML)
  end

  def test_to_html_takes_renderer_flags
    assert_equal "<hr>\n", Md4c.to_html("---\n")
    assert_equal "<hr />\n", Md4c.to_html("---\n", Md4c::DIALECT_GITHUB, Md4c::HTML_FLAG_XHTML)
  end

  def test_to_html_keeps_multibyte_text
    assert_equal "<h1>見出し</h1>\n<p>日本語の<strong>本文</strong></p>\n", Md4c.to_html("# 見出し\n\n日本語の**本文**\n")
  end

  def test_rejects_a_non_string
    assert_raise(TypeError) { Md4c.to_html(nil) }
    assert_raise(TypeError) { Md4c.events(1) }
  end
end
