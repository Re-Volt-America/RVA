# View helpers for the season car usage chart, shared by the public season page (seasons/car_usage) and the
# Administration Panel (admin/seasons/stats).
module CarUsageHelper
  CAR_USAGE_CHART_ID = 'season-car-usage-chart'

  # Horizontal bar chart of { car_name => times_used }. The car-usage-chart Stimulus controller looks the chart up
  # by its id to add click-to-row and the tooltip text, so keep the id in sync with the controller's chart-id value.
  def car_usage_chart(usage, x_title:)
    bar_chart usage,
              :id => CAR_USAGE_CHART_ID,
              :colors => ['#ffd966'],
              :legend => false,
              :height => '100%',
              :horizontal => true,
              :dataset => {
                :hoverBackgroundColor => '#ffe89a',
                :borderRadius => 3,
                :borderSkipped => false,
                :maxBarThickness => 26,
                :categoryPercentage => 0.86,
                :barPercentage => 0.9
              },
              :library => {
                :responsive => true,
                :maintainAspectRatio => false,
                :layout => { :padding => { :right => 16 } },
                :interaction => { :mode => 'nearest', :axis => 'y', :intersect => false },
                :animation => { :duration => 700, :easing => 'easeOutQuart' },
                :scales => {
                  :x => {
                    :beginAtZero => true,
                    :title => {
                      :display => true,
                      :text => x_title,
                      :color => '#a49fa2',
                      :font => { :family => 'Bahnschrift-Light', :size => 13 }
                    },
                    :ticks => {
                      :stepSize => 1,
                      :precision => 0,
                      :color => '#a49fa2',
                      :font => { :family => 'Bahnschrift-Light' }
                    },
                    :grid => { :color => '#2b2b2b' },
                    :border => { :display => false }
                  },
                  :y => {
                    :ticks => { :autoSkip => false, :color => '#e8e4e6', :font => { :family => 'Bahnschrift-Light' } },
                    :grid => { :display => false },
                    :border => { :display => false }
                  }
                },
                :plugins => {
                  :tooltip => {
                    :backgroundColor => '#1a1a1a',
                    :borderColor => '#646464',
                    :borderWidth => 1,
                    :titleColor => '#ffd966',
                    :bodyColor => '#ffffff',
                    :padding => 10,
                    :cornerRadius => 3,
                    :displayColors => false
                  }
                }
              }
  end

  # Chart height in pixels that gives every car a readable bar, so the "All classes" view (every car in the season)
  # doesn't squash the labels together the way a fixed height would.
  def car_usage_chart_height(usage)
    [(usage.size * 30) + 70, 240].max
  end

  # Share of all counted uses, as a percentage with one decimal (e.g. 12.5).
  def car_usage_share(uses, total)
    return 0 if total.to_i.zero?

    (uses * 100.0 / total).round(1)
  end
end
