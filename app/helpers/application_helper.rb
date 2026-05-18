module ApplicationHelper
  FLASH_BOOTSTRAP_CLASSES = {
    "notice" => "success",
    "success" => "success",
    "alert" => "warning",
    "warning" => "warning",
    "error" => "danger",
    "danger" => "danger"
  }.freeze

  def flash_bootstrap_class(level)
    FLASH_BOOTSTRAP_CLASSES.fetch(level.to_s, "info")
  end

  # Pre-fills the search bar's hidden scope based on the current view, so that
  # searching from /archive defaults to scope=archive.
  def current_search_scope
    case request.path
    when archive_path then "archive"
    when trash_path   then "trash"
    else                   "active"
    end
  end
end
