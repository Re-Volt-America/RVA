require 'rails_helper'

RSpec.describe '/seasons/:id/car_usage', :type => :request do
  after(:each) do
    Session.delete_all
    Car.delete_all
    Ranking.delete_all
    Season.delete_all
    User.delete_all
  end

  let(:season) { create(:season) }
  let(:ranking) { Ranking.create!(:number => 1, :season => season) }

  def create_car(name, category = SYS::CATEGORY::ROOKIE)
    Car.create!(:season => season, :name => name, :category => category, :speed => 36, :accel => 2.1,
                :weight => 1.6, :multiplier => 1.0, :folder_name => name.parameterize, :author => 'Tester')
  end

  # One race where each given car is driven once. A real Session also needs its uploaded log to pass
  # validation; car usage only reads the date and the races, so the log is skipped here.
  def create_race_session(date, cars)
    entries = cars.each_with_index.map do |car, index|
      RacerEntry.new(:car => car, :username => "Racer#{index}", :position => index + 1, :time => '1:00:000',
                     :best_lap => '0:20:000', :finished => true, :cheating => false)
    end
    race = Race.new(:track_name => 'Toys in the Hood 1', :laps => 3, :total_racers => cars.size,
                    :racer_entries => entries)
    session = Session.new(:ranking => ranking, :number => Session.count + 1, :date => date, :teams => false,
                          :category => SYS::CATEGORY::ROOKIE, :races => [race])

    expect(session.save(:validate => false)).to be(true)
  end

  it 'shows a signed out visitor each car with how many times it was used, most used first' do
    toyeca = create_car('Toyeca')
    bandit = create_car('RC Bandit')
    create_race_session(Date.new(2026, 7, 10), [toyeca, bandit])
    create_race_session(Date.new(2026, 7, 11), [toyeca])

    get car_usage_season_path(season)

    expect(response).to be_successful
    table = response.body[response.body.index('car-usage-table')..]
    expect(table).to include('Toyeca', 'RC Bandit')
    expect(table.index('Toyeca')).to be < table.index('RC Bandit')
  end

  it 'shows only Rookie cars at first and every class when asked' do
    rookie = create_car('Rookie Car')
    amateur = create_car('Amateur Car', SYS::CATEGORY::AMATEUR)
    create_race_session(Date.new(2026, 7, 10), [rookie, amateur])

    get car_usage_season_path(season)
    expect(response.body).to include('Rookie Car')
    expect(response.body).not_to include('Amateur Car')

    get car_usage_season_path(season, :car_category => SYS::CATEGORY::AMATEUR)
    expect(response.body).to include('Amateur Car')
    expect(response.body).not_to include('Rookie Car')

    get car_usage_season_path(season, :car_category => '')
    expect(response.body).to include('Rookie Car', 'Amateur Car')
  end

  it 'counts only the sessions inside the chosen dates' do
    early = create_car('Early Car')
    late = create_car('Late Car')
    create_race_session(Date.new(2026, 7, 10), [early])
    create_race_session(Date.new(2026, 8, 10), [late])

    get car_usage_season_path(season, :from_date => '2026-08-01')

    expect(response.body).to include('Late Car')
    expect(response.body).not_to include('Early Car')
  end

  it 'says there is no data when the season has no sessions yet' do
    get car_usage_season_path(season)

    expect(response).to be_successful
    expect(response.body).to include(I18n.t('seasons.car-usage.empty'))
  end

  it 'is linked from the season page' do
    get season_path(season)

    expect(response.body).to include(car_usage_season_path(season))
  end

  it 'is linked from the ranking page next to the session pages' do
    create_race_session(Date.new(2026, 7, 10), [create_car('Toyeca')])

    get ranking_path(ranking)

    expect(response).to be_successful
    expect(response.body).to include(car_usage_season_path(season))
  end

  it 'goes to the season picked in the Season dropdown, keeping the other filters' do
    other = create(:season)

    get car_usage_season_path(season, :season_id => other.id.to_s, :car_category => '1', :from_date => '2026-08-01')

    location = URI.parse(response.location)
    expect(response).to have_http_status(:redirect)
    expect(location.path).to eq(URI.parse(car_usage_season_path(other)).path)
    expect(Rack::Utils.parse_query(location.query)).to include('car_category' => '1', 'from_date' => '2026-08-01')
    expect(Rack::Utils.parse_query(location.query)).not_to have_key('season_id')
  end

  it 'has the same filters as the admin page, but no Excel export' do
    create_race_session(Date.new(2026, 7, 10), [create_car('Toyeca')])

    get car_usage_season_path(season)

    expect(response.body).to include('name="season_id"', 'name="car_category"',
                                     I18n.t('seasons.car-usage.filters.apply'))
    expect(response.body).not_to include(I18n.t('seasons.car-usage.filters.export'))
  end

  describe 'admin page (same panel)' do
    it 'still shows the car usage with the Export to Excel button' do
      create_race_session(Date.new(2026, 7, 10), [create_car('Toyeca')])
      sign_in create(:user, :admin => true)

      get admin_season_stats_path(:season_id => season.id)

      expect(response).to be_successful
      expect(response.body).to include('Toyeca', 'Export to Excel',
                                       admin_season_stats_export_path(:season_id => season.id))
    end
  end
end
