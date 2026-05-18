class CreateNotes < ActiveRecord::Migration[8.1]
  def change
    create_table :notes do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, default: "", null: false
      t.text :body, default: "", null: false
      t.datetime :pinned_at
      t.datetime :archived_at
      t.datetime :deleted_at
      t.virtual :search_vector,
        type: :tsvector,
        as: "to_tsvector('english', coalesce(title, '') || ' ' || coalesce(body, ''))",
        stored: true

      t.timestamps
    end

    add_index :notes, [ :user_id, :pinned_at ]
    add_index :notes, [ :user_id, :archived_at ]
    add_index :notes, [ :user_id, :deleted_at ]
    add_index :notes, [ :user_id, :updated_at ]
    add_index :notes, :search_vector, using: :gin
  end
end
