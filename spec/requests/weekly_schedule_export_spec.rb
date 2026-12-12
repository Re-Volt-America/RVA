require 'rails_helper'

RSpec.describe '/weekly_schedules/:id/track_lists/:index/export', :type => :request do
  after(:each) do
    WeeklySchedule.delete_all
    Track.delete_all
    Season.delete_all
  end

  let(:season) { create(:season) }

  # Monday: Rookie on Museum 2. Tuesday: Semi-Pro on Museum 2 reversed.
  let(:schedule) do
    create(:track, :season => season, :name => 'Museum 2', :folder_name => 'muse2')

    days = [[SYS::CATEGORY::ROOKIE, 'Museum 2', 5], [SYS::CATEGORY::SEMI_PRO, 'Museum 2 R', 4]]
    schedule = WeeklySchedule.new(:season => season, :start_date => Date.new(2026, 12, 7),
                                  :track_lists => days.map do |category, name, laps|
                                    entry = TrackListEntry.new(:track_name => name, :lap_count => laps,
                                                               :stock => true, :lego => false)
                                    TrackList.new(:category => category, :track_count => 1,
                                                  :track_list_entries => [entry])
                                  end)
    expect(schedule.save(:validate => false)).to be(true)
    schedule
  end

  it "lets anyone download a day's races as an RVGL Coordinator queue file" do
    get export_track_list_weekly_schedule_path(schedule, 1, :format => :csv)

    expect(response).to be_successful
    expect(response.media_type).to eq('text/csv')
    expect(response.headers['Content-Disposition']).to include('attachment', 'rva-tracklist-2026-12-08-semi-pro.csv')
    expect(response.body.lines.second).to eq("muse2,single_race,arcade,23,4,true,false,true,false,false,,,false\n")
  end

  it 'answers not found for a day the schedule does not have' do
    get export_track_list_weekly_schedule_path(schedule, 7, :format => :csv)

    expect(response).to have_http_status(:not_found)
  end

  it 'shows an Export as CSV button for every day of the schedule' do
    get weekly_schedule_path(schedule)

    expect(response).to be_successful
    expect(response.body).to include(export_track_list_weekly_schedule_path(schedule, 0, :format => :csv),
                                     export_track_list_weekly_schedule_path(schedule, 1, :format => :csv))
  end
end
