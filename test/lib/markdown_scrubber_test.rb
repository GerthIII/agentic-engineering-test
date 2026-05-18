require "test_helper"
require "loofah"

class MarkdownScrubberTest < ActiveSupport::TestCase
  def scrub(html)
    Loofah.html5_fragment(html).scrub!(MarkdownScrubber.new).to_html
  end

  test "strips script tags entirely (including text content)" do
    out = scrub("<p>hi</p><script>alert(1)</script>")
    assert_no_match(/alert/, out)
    assert_no_match(/<script/i, out)
  end

  test "strips input type=text" do
    out = scrub(%q{<input type="text" name="x">})
    assert_no_match(/<input/i, out)
  end

  test "strips input type=hidden" do
    out = scrub(%q{<input type="hidden" name="x">})
    assert_no_match(/<input/i, out)
  end

  test "strips input type=submit" do
    out = scrub(%q{<input type="submit">})
    assert_no_match(/<input/i, out)
  end

  test "strips javascript: in anchor href" do
    out = scrub(%q{<a href="javascript:alert(1)">x</a>})
    assert_no_match(/javascript:/i, out)
    assert_no_match(/href=/, out)
    assert_match %r{<a>x</a>}, out
  end

  test "strips data: in img src" do
    out = scrub(%q{<img src="data:text/html,foo" alt="x">})
    assert_no_match(/data:/i, out)
    assert_no_match(/src=/, out)
  end

  test "strips on* event handlers" do
    out = scrub(%q{<a href="http://x.com" onclick="bad()">x</a>})
    assert_no_match(/onclick/i, out)
    assert_match %r{href="http://x.com"}, out
  end

  test "strips id and class attributes" do
    out = scrub(%q{<p id="x" class="y">hi</p>})
    assert_no_match(/id=/, out)
    assert_no_match(/class=/, out)
    assert_match %r{<p>hi</p>}, out
  end

  test "allows input type=checkbox with disabled and data-task-index" do
    out = scrub(%q{<input type="checkbox" data-task-index="0" disabled>})
    assert_match %r{<input}, out
    assert_match %r{type="checkbox"}, out
    assert_match %r{data-task-index="0"}, out
    assert_match %r{disabled}, out
  end

  test "allows http(s) and mailto in anchor href" do
    [ "http://x.com", "https://x.com", "mailto:hi@x.com" ].each do |href|
      out = scrub(%(<a href="#{href}">x</a>))
      assert_match %r{href="#{Regexp.escape(href)}"}, out, "expected href to survive: #{href}"
    end
  end

  test "strips style and iframe entirely" do
    out_style  = scrub("<style>body{background:red}</style><p>hi</p>")
    out_iframe = scrub(%q{<iframe src="http://x.com"></iframe><p>hi</p>})
    assert_no_match(/<style/i, out_style)
    assert_no_match(/background/i, out_style)
    assert_no_match(/<iframe/i, out_iframe)
  end
end
