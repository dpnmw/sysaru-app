# frozen_string_literal: true

module SysaruApp
  # Team Access admin tab — purchase, activate, and manage mobile-app team
  # seats. All upstream calls go through TeamAccessClient (acmanager only).
  # The license key is stored server-side in PluginStore and never sent to
  # the browser; the browser only ever sees the TeamID + member list.
  class AdminTeamAccessController < ::Admin::AdminController
    requires_plugin "sysaru-app"

    def status
      state = TeamAccessClient.state
      if state["team_id"].blank?
        return render json: {
          activated: false,
          purchase_url: purchase_url,
        }
      end

      payload = {
        activated: true,
        team_id: state["team_id"],
        group: state["group"],
        seat_limit: state["seat_limit"],
        expires_at: state["expires_at"],
        purchase_url: purchase_url,
      }

      # Live seat list (best-effort — the tab still renders local state when
      # acmanager is briefly unreachable).
      res = client(state).members
      if res.ok
        payload[:seats_used] = res.body["seats_used"]
        payload[:seat_limit] = res.body["seat_limit"] || state["seat_limit"]
        payload[:expires_at] = res.body["expires_at"] || state["expires_at"]
        payload[:members] = res.body["members"]
      else
        payload[:members_error] = res.error || "unavailable"
      end

      render json: payload
    end

    def activate
      license_key = params.require(:license_key).to_s.strip
      raise Discourse::InvalidParameters.new(:license_key) if license_key.length < 8

      res = TeamAccessClient.new(license_key).activate
      if res.ok
        TeamAccessClient.save_state(
          "license_key" => license_key,
          "team_id" => res.body["team_id"],
          "group" => res.body["group"],
          "seat_limit" => res.body["seat_limit"],
          "expires_at" => res.body["expires_at"],
        )
        render json: success_json.merge(team_id: res.body["team_id"])
      elsif res.status == 503
        render json: { error: "provisioning_pending" }, status: 503
      else
        render json: { error: res.error || "invalid_license" }, status: 422
      end
    end

    def add_member
      state = require_activated!
      email = params.require(:email).to_s.strip.downcase
      raise Discourse::InvalidParameters.new(:email) unless email.match?(URI::MailTo::EMAIL_REGEXP)

      res = client(state).add_member(email)
      if res.ok
        render json: success_json
      elsif res.status == 409
        render json: { error: res.error || "seats_full" }, status: 409
      else
        render json: { error: res.error || "unavailable" }, status: 502
      end
    end

    def remove_member
      state = require_activated!
      email = params.require(:email).to_s.strip.downcase

      res = client(state).remove_member(email)
      if res.ok
        render json: success_json
      else
        render json: { error: res.error || "unavailable" }, status: res.status == 404 ? 404 : 502
      end
    end

    private

    def require_activated!
      state = TeamAccessClient.state
      raise Discourse::InvalidAccess.new if state["team_id"].blank?
      state
    end

    def client(state)
      TeamAccessClient.new(state["license_key"])
    end

    def purchase_url
      base = SiteSetting.sysaru_app_acmanager_url.to_s.chomp("/")
      slug = SiteSetting.sysaru_app_team_product_slug
      return nil if base.blank? || slug.blank?
      "#{base}/order/#{slug}?domain=#{CGI.escape(Discourse.current_hostname.to_s)}"
    end
  end
end
