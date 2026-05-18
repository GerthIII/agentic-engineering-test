class MarkdownScrubber < Loofah::Scrubber
  ALLOWED_TAGS = %w[
    p h1 h2 h3 h4 h5 h6
    ul ol li
    strong em del code pre blockquote
    a hr br
    table thead tbody tr th td
    img input
  ].to_set.freeze

  PRUNE_TAGS = %w[script style iframe object embed link meta form button select textarea].to_set.freeze

  ALLOWED_ATTRIBUTES = {
    "a"     => %w[href].to_set,
    "img"   => %w[src alt].to_set,
    "input" => %w[type checked disabled data-task-index].to_set
  }.freeze

  SAFE_URL_SCHEMES = %w[http https mailto].freeze
  SAFE_IMG_SCHEMES = %w[http https].freeze

  def initialize
    @direction = :top_down
  end

  def scrub(node)
    return CONTINUE unless node.element?

    name = node.name.downcase

    if PRUNE_TAGS.include?(name)
      node.unlink
      return STOP
    end

    if name == "input" && node["type"].to_s.downcase != "checkbox"
      node.unlink
      return STOP
    end

    unless ALLOWED_TAGS.include?(name)
      node.replace(node.children)
      return STOP
    end

    keep_attrs = ALLOWED_ATTRIBUTES[name] || Set.new
    node.attribute_nodes.each do |attr|
      attr_name = attr.name.downcase
      if !keep_attrs.include?(attr_name) || unsafe_value?(name, attr_name, attr.value)
        attr.remove
      end
    end

    CONTINUE
  end

  private

  def unsafe_value?(tag, attr, value)
    case [ tag, attr ]
    when [ "a", "href" ]   then !url_scheme_allowed?(value, SAFE_URL_SCHEMES)
    when [ "img", "src" ]  then !url_scheme_allowed?(value, SAFE_IMG_SCHEMES)
    else false
    end
  end

  def url_scheme_allowed?(value, allowed)
    uri = URI.parse(value.to_s.strip)
    scheme = uri.scheme&.downcase
    return true if scheme.nil?
    allowed.include?(scheme)
  rescue URI::InvalidURIError
    false
  end
end
