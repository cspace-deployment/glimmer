# Who opened which Cinefiles PDF, and when (HMP-537). Only the Cinefiles portal uses this table.
class CreatePdfOpenings < ActiveRecord::Migration[8.0]
  def change
    create_table :pdf_openings do |t|
      t.integer :user_id, null: false
      t.string :document_id, null: false
      t.string :view, null: false
      t.datetime :created_at, null: false
      t.index :user_id
      t.index :document_id
      t.index :created_at
    end
  end
end
