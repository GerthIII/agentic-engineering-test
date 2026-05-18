require "test_helper"

class MarkdownRendererTest < ActiveSupport::TestCase
  test "renders headings, lists, code, links" do
    html = MarkdownRenderer.call(<<~MD)
      # Heading

      - first
      - second

      `code` and [link](https://example.com)
    MD

    assert_match %r{<h1>Heading</h1>}, html
    assert_match %r{<ul>\s*<li>first</li>}, html
    assert_match %r{<code>code</code>}, html
    assert_match %r{<a href="https://example.com">link</a>}, html
  end

  test "renders GFM task lists as input type=checkbox" do
    html = MarkdownRenderer.call("- [x] done\n- [ ] todo")
    assert_match %r{<input[^>]*type="checkbox"[^>]*checked}, html
    assert_match %r{<input[^>]*type="checkbox"(?![^>]*checked)}, html
  end

  test "adds data-task-index in document order" do
    html = MarkdownRenderer.call("- [ ] a\n- [ ] b\n- [x] c")
    assert_match %r{data-task-index="0"}, html
    assert_match %r{data-task-index="1"}, html
    assert_match %r{data-task-index="2"}, html
  end

  test "wraps output in div.markdown-body" do
    html = MarkdownRenderer.call("hello")
    assert_match %r{\A<div class="markdown-body">}, html
    assert_match %r{</div>\z}, html
  end
end
