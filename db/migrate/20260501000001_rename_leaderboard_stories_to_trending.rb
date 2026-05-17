# frozen_string_literal: true

class RenameLeaderboardStoriesToTrending < ActiveRecord::Migration[7.0]
  # Migrates the leaderboard_stories drawer entry on live servers from the
  # old "Leaderboard Stories / Top 10 This Week" labels (gated by the
  # gamification feature flag) to the new "Trending Stories / Hot Right Now"
  # labels (no feature gating — Hot is core to Discourse 3.2+).
  #
  # The config_value is a JSON text column. Three string substitutions, all
  # specific enough to be unambiguous:
  #
  # 1. Title: "Leaderboard Stories" → "Trending Stories"
  # 2. Description: "Top 10 This Week" → "Hot Right Now"
  # 3. Drop the trailing `,"featureKey":"gamification"` segment
  #
  # The config_key (`leaderboard_stories`) intentionally stays — renaming it
  # would require a separate REPLACE on the key column plus more elaborate
  # backfill. Internal name vs. user-facing label is a normal divergence.
  #
  # Safe to re-run: REPLACE is idempotent and the WHERE LIKE clauses guard
  # against rewriting unrelated rows.
  def up
    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(config_value, '"title":"Leaderboard Stories"', '"title":"Trending Stories"'),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_key = 'leaderboard_stories'
        AND config_value LIKE '%"title":"Leaderboard Stories"%'
    SQL

    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(config_value, '"description":"Top 10 This Week"', '"description":"Hot Right Now"'),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_key = 'leaderboard_stories'
        AND config_value LIKE '%"description":"Top 10 This Week"%'
    SQL

    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(config_value, ',"featureKey":"gamification"', ''),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_key = 'leaderboard_stories'
        AND config_value LIKE '%,"featureKey":"gamification"%'
    SQL
  end

  def down
    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(config_value, '"title":"Trending Stories"', '"title":"Leaderboard Stories"'),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_key = 'leaderboard_stories'
        AND config_value LIKE '%"title":"Trending Stories"%'
    SQL

    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(config_value, '"description":"Hot Right Now"', '"description":"Top 10 This Week"'),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_key = 'leaderboard_stories'
        AND config_value LIKE '%"description":"Hot Right Now"%'
    SQL

    # Re-add the gamification feature key. Insert it just before the closing
    # brace so the JSON shape matches what the prior seed migration produced.
    execute <<~SQL
      UPDATE sysaru_app_configs
      SET config_value = REPLACE(
            config_value,
            '"toggleKey":"storyModeTop10"}',
            '"toggleKey":"storyModeTop10","featureKey":"gamification"}'
          ),
          updated_at = NOW()
      WHERE brand_key = 'sysaru'
        AND config_type = 'drawer'
        AND config_key = 'leaderboard_stories'
        AND config_value LIKE '%"toggleKey":"storyModeTop10"}%'
    SQL
  end
end
