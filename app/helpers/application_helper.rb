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
end
