require 'csv'

# Turns one day's tracklist into the race queue CSV that RVGL Coordinator (https://net.rv.gl) loads with the
# "Import" button of its Race Queue, so a host fills the queue in a few clicks instead of adding 20 races by hand
# (issue #204). The columns and their order match the queue file Coordinator itself exports.
#
# Coordinator identifies a track by its folder (track_dir), but a tracklist entry only stores the name shown on the
# site, with " R", " M" or " RM" added for the reversed / mirrored variants (see Track#name_variations). So each
# entry is looked up among the season's tracks to find its folder, and the suffix becomes the reversed and
# mirrored columns.
class CoordinatorQueueCsvService
  HEADERS = %w(track_dir game_type_slug play_mode_slug num_cars laps pickups mirrored reversed random_cars snail_mode
               car_name auto_mode random_track)

  # RVA races: single races in Arcade mode with pickups, on a full grid (same values as Coordinator's own export).
  GAME_TYPE = 'single_race'
  PLAY_MODE = 'arcade'
  NUM_CARS = 23
  PICKUPS = true

  VARIANT_SUFFIX = /\s+(RM|R|M)\z/

  # Names of entries that could not be matched to a track of the season, and so were left out of the file.
  attr_reader :skipped

  def initialize(track_list, season)
    @track_list = track_list
    @tracks_by_name = season.tracks.to_a.index_by { |track| track.name.to_s.strip.downcase }
    @skipped = []
  end

  def generate
    # Random days use random cars in every race. i forgor to add it
    random_cars = @track_list.category == SYS::CATEGORY::RANDOM

    CSV.generate do |csv|
      csv << HEADERS

      @track_list.track_list_entries.each do |entry|
        track, variant = resolve(entry.track_name)

        if track.nil? || track.folder_name.blank?
          @skipped << entry.track_name
          next
        end

        csv << [track.folder_name, GAME_TYPE, PLAY_MODE, NUM_CARS, entry.lap_count, PICKUPS,
                variant.include?('M'), variant.include?('R'), random_cars, false, nil, nil, false]
      end
    end
  end

  private

  # @return [Array(Track, String)] the track and its variant suffix ('', 'R', 'M' or 'RM') for a tracklist name such
  #   as "Toys in the Hood 1 R"; the track is nil when no track of the season has that name.
  def resolve(name)
    name = name.to_s.strip

    # Exact name first, in case a track's real name ends in " R" or " M".
    exact = @tracks_by_name[name.downcase]
    return [exact, ''] if exact

    match = name.match(VARIANT_SUFFIX)
    return [nil, ''] if match.nil?

    [@tracks_by_name[match.pre_match.downcase], match[1]]
  end
end
