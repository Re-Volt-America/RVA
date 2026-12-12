require 'rails_helper'

RSpec.describe CoordinatorQueueCsvService, :type => :service do
  after(:each) do
    Track.delete_all
    Season.delete_all
  end

  let(:season) { create(:season) }

  # [name, laps] pairs, as the tracklist generator stores them (" R" = reversed day).
  def track_list(*entries)
    TrackList.new(:category => SYS::CATEGORY::PRO, :track_count => entries.size,
                  :track_list_entries => entries.map do |name, laps|
                    TrackListEntry.new(:track_name => name, :lap_count => laps, :stock => true, :lego => false)
                  end)
  end

  def rows(csv)
    CSV.parse(csv, :headers => true).map { |row| [row['track_dir'], row['laps'], row['mirrored'], row['reversed']] }
  end

  it 'writes one race per track, in the same format as the queue file Coordinator exports' do
    create(:track, :season => season, :name => 'Museum 2', :folder_name => 'muse2')
    create(:track, :season => season, :name => 'Fairground 2', :folder_name => 'fair2')

    csv = described_class.new(track_list(['Museum 2', 5], ['Fairground 2 R', 3]), season).generate

    expect(csv).to eq(<<~CSV)
      track_dir,game_type_slug,play_mode_slug,num_cars,laps,pickups,mirrored,reversed,random_cars,snail_mode,car_name,auto_mode,random_track
      muse2,single_race,arcade,23,5,true,false,false,false,false,,,false
      fair2,single_race,arcade,23,3,true,false,true,false,false,,,false
    CSV
  end

  it 'reads the mirrored and reversed-mirrored variants, ignoring letter case' do
    create(:track, :season => season, :name => 'Toys in the Hood 1', :folder_name => 'nhood1')

    csv = described_class.new(track_list(['Toys in the Hood 1 M', 4], ['toys in the hood 1 RM', 4]), season).generate

    expect(rows(csv)).to eq([%w(nhood1 4 true false), %w(nhood1 4 true true)])
  end

  it 'keeps a track whose real name ends in R as that track, not as a reversed one' do
    create(:track, :season => season, :name => 'Formula R', :folder_name => 'formular')

    csv = described_class.new(track_list(['Formula R', 3]), season).generate

    expect(rows(csv)).to eq([%w(formular 3 false false)])
  end

  it 'leaves out names that match no track of the season and lists them' do
    create(:track, :season => create(:season), :name => 'Other Season Track', :folder_name => 'other')
    service = described_class.new(track_list(['Other Season Track', 3], ['Deleted Track R', 3]), season)

    expect(rows(service.generate)).to be_empty
    expect(service.skipped).to eq(['Other Season Track', 'Deleted Track R'])
  end
end
