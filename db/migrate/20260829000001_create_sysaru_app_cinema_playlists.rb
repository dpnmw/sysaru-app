# frozen_string_literal: true

# Cinema+ playlist sync.
#
# One row per user per brand, holding the whole playlist document as JSON
# rather than a normalised playlists/items pair of tables. The document is
# what the app already keeps in AsyncStorage, the client is the only editor,
# and nothing on the forum reads INTO it — so a second table and a join would
# buy nothing but migrations to keep in step with the app's shape.
#
# `revision` is what makes the sync safe: the client sends the revision it
# started from, and a mismatch means another device wrote in between, so the
# server returns the current document rather than overwriting it.
class CreateSysaruAppCinemaPlaylists < ActiveRecord::Migration[7.0]
  def up
    create_table :sysaru_app_cinema_playlists do |t|
      t.integer :user_id, null: false
      t.string :brand_key, null: false, default: "sysaru"
      # The playlist document: { playlists: [...], activeId: string|null }.
      t.column :payload, :jsonb, null: false, default: {}
      t.integer :revision, null: false, default: 1
      # Which device wrote last, so a client can tell its own echo from a
      # genuine change made elsewhere.
      t.string :device_id
      t.timestamps
    end

    add_index :sysaru_app_cinema_playlists,
              %i[user_id brand_key],
              unique: true,
              name: "idx_sysaru_app_cinema_playlists_user_brand"
    add_foreign_key :sysaru_app_cinema_playlists, :users, column: :user_id
  end

  def down
    drop_table :sysaru_app_cinema_playlists
  end
end
