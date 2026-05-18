class MarkdownRenderer
  COMMONMARKER_OPTIONS = {
    extension: {
      table: true,
      strikethrough: true,
      tagfilter: true,
      autolink: true,
      tasklist: true,
      header_ids: nil
    },
    render: {
      unsafe: false,
      hardbreaks: false
    }
  }.freeze

  def self.call(source)
    new(source.to_s).render
  end

  def initialize(source)
    @source = source
  end

  def render
    raw_html = Commonmarker.to_html(@source, options: COMMONMARKER_OPTIONS)
    sanitized = sanitize(raw_html)
    fragment = Loofah.html5_fragment(sanitized)
    index_task_checkboxes(fragment)
    %(<div class="markdown-body">#{fragment.to_html}</div>).html_safe
  end

  private

  def sanitize(html)
    Loofah.html5_fragment(html).scrub!(MarkdownScrubber.new).to_html
  end

  def index_task_checkboxes(fragment)
    fragment.css('input[type="checkbox"]').each_with_index do |node, idx|
      node["data-task-index"] = idx.to_s
    end
  end
end
