# frozen_string_literal: true

module SysaruApp
  # A user's Cinema+ playlists, as one JSON document per brand.
  #
  # The app owns the shape; this is storage plus a revision counter. Anything
  # the forum wants to know about a playlist should be derived from the
  # document rather than duplicated into columns, or the two will drift the
  # first time the app adds a field.
  class CinemaPlaylist < ActiveRecord::Base
    self.table_name = "sysaru_app_cinema_playlists"

    belongs_to :user

    validates :user_id, presence: true
    validates :brand_key, presence: true
    validates :user_id, uniqueness: { scope: :brand_key }

    # Caps, mirroring the app's own (50 playlists, 200 items each). A client
    # cannot be trusted to enforce its own limits, and this table is the one
    # place a runaway document would cost the forum something.
    MAX_PLAYLISTS = 50
    MAX_ITEMS = 200
    MAX_BYTES = 512 * 1024

    def self.document_for(user_id, brand_key)
      find_by(user_id: user_id, brand_key: brand_key)
    end

    # Trim rather than reject: a document that is one item over the cap is a
    # user with a long watch list, not an attack, and losing the sync entirely
    # would be the worse answer. Genuinely oversized payloads are refused by
    # the controller before they reach here.
    def self.sanitize(payload)
      doc = payload.is_a?(Hash) ? payload : {}
      playlists = doc["playlists"]
      playlists = [] unless playlists.is_a?(Array)

      trimmed =
        playlists.first(MAX_PLAYLISTS).map do |playlist|
          next nil unless playlist.is_a?(Hash)
          items = playlist["items"]
          items = [] unless items.is_a?(Array)
          playlist.merge("items" => items.first(MAX_ITEMS))
        end.compact

      { "playlists" => trimmed, "activeId" => doc["activeId"] }
    end
  end
end
