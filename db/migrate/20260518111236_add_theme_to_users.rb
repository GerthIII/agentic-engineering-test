class AddThemeToUsers < ActiveRecord::Migration[8.1]
  ALLOWED_THEMES = %w[auto light dark sepia ocean forest rose].freeze

  def up
    add_column :users, :theme, :string, default: "auto", null: false
    add_check_constraint :users,
      "theme IN (#{ALLOWED_THEMES.map { |t| "'#{t}'" }.join(',')})",
      name: "users_theme_check"
  end

  def down
    remove_check_constraint :users, name: "users_theme_check"
    remove_column :users, :theme
  end
end
