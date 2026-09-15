# frozen_string_literal: true

# Daily totals for the Analytics tab.
#
# One row per day per metric, holding a count. Nothing here names a member:
# the tab answers "how much" and never "who", so the only columns are the day,
# the metric name and the number.
class CreateSysaruAppDailyStats < ActiveRecord::Migration[7.0]
  def up
    create_table :sysaru_app_daily_stats do |t|
      t.date :date, null: false
      t.string :metric, null: false, limit: 64
      t.bigint :value, null: false, default: 0
    end

    add_index :sysaru_app_daily_stats,
              %i[date metric],
              unique: true,
              name: "idx_sysaru_app_daily_stats_date_metric"
    add_index :sysaru_app_daily_stats, :metric, name: "idx_sysaru_app_daily_stats_metric"
  end

  def down
    drop_table :sysaru_app_daily_stats
  end
end
