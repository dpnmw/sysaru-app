# frozen_string_literal: true

module SysaruApp
  # Cinema+ playlist sync.
  #
  #   GET  /sysaru-app/cinema/playlists  → the stored document + revision
  #   PUT  /sysaru-app/cinema/playlists  → store, if the revision still matches
  #
  # Signed in only, and scoped to the requesting user: a playlist is personal,
  # and nothing here is readable by anyone else.
  #
  # Conflicts are answered rather than resolved. The client sends the revision
  # it started from; if the stored one has moved, the server returns 409 with
  # the current document and lets the app merge — it is the only side that
  # knows what a playlist means.
  class CinemaController < ::ApplicationController
    requires_plugin ::SysaruApp::PLUGIN_NAME
    before_action :ensure_logged_in
    before_action :ensure_sync_enabled

    def show
      SysaruApp::AppSessions.count_request(request, "feature.watch_mode_sync")
      record = CinemaPlaylist.document_for(current_user.id, brand_key)
      render json: serialize(record)
    end

    def update
      payload = params[:payload]
      payload = payload.to_unsafe_h if payload.respond_to?(:to_unsafe_h)
      return render_json_error("payload must be an object", status: 422) unless payload.is_a?(Hash)

      if payload.to_json.bytesize > CinemaPlaylist::MAX_BYTES
        return render_json_error("payload too large", status: 413)
      end

      record = CinemaPlaylist.find_or_initialize_by(user_id: current_user.id, brand_key: brand_key)

      # A client that has never synced sends no revision and takes whatever is
      # there; one that HAS sends the revision it read, and a mismatch means a
      # different device wrote in between.
      sent = params[:revision]
      if record.persisted? && sent.present? && sent.to_i != record.revision
        return render json: serialize(record).merge(conflict: true), status: 409
      end

      record.payload = CinemaPlaylist.sanitize(payload)
      record.revision = record.persisted? ? record.revision + 1 : 1
      record.device_id = params[:device_id].to_s.presence
      record.save!

      render json: serialize(record)
    end

    private

    def brand_key
      params[:brand].presence || "sysaru"
    end

    def ensure_sync_enabled
      return if SiteSetting.sysaru_app_cinema_sync_enabled
      render_json_error("Cinema+ sync is not enabled on this forum", status: 404)
    end

    def serialize(record)
      {
        payload: record&.payload || { "playlists" => [], "activeId" => nil },
        revision: record&.revision || 0,
        device_id: record&.device_id,
        updated_at: record&.updated_at&.iso8601,
      }
    end
  end
end
