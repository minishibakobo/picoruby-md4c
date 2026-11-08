class SpecTest < Picotest::Test
  def options
    {
      "--fadmonitions" => Md4c::FLAG_ADMONITIONS,
      "--fcollapse-whitespace" => Md4c::FLAG_COLLAPSEWHITESPACE,
      "--ffootnotes" => Md4c::FLAG_FOOTNOTES,
      "--fhard-soft-breaks" => Md4c::FLAG_HARD_SOFT_BREAKS,
      "--fhighlight" => Md4c::FLAG_HIGHLIGHT,
      "--finsert" => Md4c::FLAG_INSERT,
      "--flatex-math" => Md4c::FLAG_LATEXMATHSPANS,
      "--fpermissive-autolinks" => Md4c::FLAG_PERMISSIVEAUTOLINKS,
      "--fpermissive-email-autolinks" => Md4c::FLAG_PERMISSIVEEMAILAUTOLINKS,
      "--fpermissive-url-autolinks" => Md4c::FLAG_PERMISSIVEURLAUTOLINKS,
      "--fpermissive-www-autolinks" => Md4c::FLAG_PERMISSIVEWWWAUTOLINKS,
      "--fpreserve-blank-lines" => Md4c::FLAG_PRESERVEBLANKLINES,
      "--fspoilers" => Md4c::FLAG_SPOILERS,
      "--fstrikethrough" => Md4c::FLAG_STRIKETHROUGH,
      "--fsubscripts" => Md4c::FLAG_SUBSCRIPTS,
      "--fsuperscripts" => Md4c::FLAG_SUPERSCRIPTS,
      "--ftables" => Md4c::FLAG_TABLES,
      "--ftasklists" => Md4c::FLAG_TASKLISTS,
      "--funderline" => Md4c::FLAG_UNDERLINE,
      "--fwiki-links" => Md4c::FLAG_WIKILINKS
    }
  end

  def tabs(s)
    out = ""
    while (i = s.index("→"))
      out << s[0, i] << "\t"
      s = s[(i + 1)..-1]
    end
    out + s
  end

  def examples(name)
    fence = "`" * 32
    text = File.read(File.join(ENV["PICORUBY_MD4C_ROOT"], "lib", "md4c", "test", name))
    found = []
    state = 0
    sections = ["", "", ""]
    number = 0
    text.split("\n").each do |line|
      l = line.strip
      if state == 0 && l.start_with?(fence + " example")
        state = 1
        sections = ["", "", ""]
      elsif state >= 2 && l == fence
        number += 1
        found << { number: number, markdown: tabs(sections[0]), options: sections[2] }
        state = 0
      elsif state >= 1 && l == "."
        state += 1
      elsif state >= 1
        sections[state - 1] << line << "\n"
      end
    end
    found
  end

  def md2html(markdown, opts)
    root = ENV["PICORUBY_MD4C_ROOT"]
    input = File.join(root, "vendor", "spec-input.md")
    File.open(input, "w") { |f| f.write(markdown) }
    IO.popen("#{File.join(root, 'vendor', 'md2html')} #{opts.join(' ')} #{input}", "r") { |io| io.read }
  end

  def failures(name)
    table = options
    failed = []
    list = examples(name)
    raise "no examples found in #{name}" if list.empty?

    list.each do |ex|
      opts = ex[:options].split(" ")
      flags = 0
      opts.each do |opt|
        raise "unknown option #{opt} in #{name}" unless table.key?(opt)
        flags |= table[opt]
      end
      actual = Md4c.to_html(ex[:markdown], flags, Md4c::HTML_FLAG_SKIP_UTF8_BOM)
      failed << ex[:number] unless actual == md2html(ex[:markdown], opts)
    end
    failed
  end

  def test_commonmark_spec
    assert_equal [], failures("spec.txt")
  end

  def test_admonitions
    assert_equal [], failures("spec-admonitions.txt")
  end

  def test_footnotes
    assert_equal [], failures("spec-footnotes.txt")
  end

  def test_hard_soft_breaks
    assert_equal [], failures("spec-hard-soft-breaks.txt")
  end

  def test_highlight
    assert_equal [], failures("spec-highlight.txt")
  end

  def test_insert
    assert_equal [], failures("spec-insert.txt")
  end

  def test_latex_math
    assert_equal [], failures("spec-latex-math.txt")
  end

  def test_permissive_autolinks
    assert_equal [], failures("spec-permissive-autolinks.txt")
  end

  def test_preserve_blank_lines
    assert_equal [], failures("spec-preserve-blank-lines.txt")
  end

  def test_spoilers
    assert_equal [], failures("spec-spoilers.txt")
  end

  def test_strikethrough
    assert_equal [], failures("spec-strikethrough.txt")
  end

  def test_subscripts
    assert_equal [], failures("spec-subscripts.txt")
  end

  def test_superscripts
    assert_equal [], failures("spec-superscripts.txt")
  end

  def test_tables
    assert_equal [], failures("spec-tables.txt")
  end

  def test_tasklists
    assert_equal [], failures("spec-tasklists.txt")
  end

  def test_underline
    assert_equal [], failures("spec-underline.txt")
  end

  def test_wiki_links
    assert_equal [], failures("spec-wiki-links.txt")
  end

  def test_coverage
    assert_equal [], failures("coverage.txt")
  end

  def test_regressions
    assert_equal [], failures("regressions.txt")
  end
end
