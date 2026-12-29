# frozen_string_literal: true

# Awards trophies to users based on their current state, and creates a
# notification for each newly-earned trophy.
#
# Only grants trophies the user doesn't already hold, and updates the count of
# the ones with ranks, so it is safe to run after every session import AND as a
# full backfill (see rake trophies:recompute).
class TrophyService
  # Sync a single user, returning the list of Trophy definitions newly awarded.
  def self.sync(user, sessions: nil)
    new(user, :sessions => sessions).sync
  end

  # Convenience: sync every registered participant of a session. Never raises;
  # trophy problems must not break session imports.
  def self.sync_session_participants(session)
    usernames = session.racer_result_entries.map(&:username).compact.uniq
    return if usernames.empty?

    User.where(:username.in => usernames).each { |user| sync(user) }
  rescue StandardError => e
    Rails.logger.error("[TrophyService] session participant sync failed: #{e.class}: #{e.message}")
    Sentry.capture_exception(e) if defined?(Sentry)
  end

  def initialize(user, sessions: nil)
    @user = user
    @sessions = sessions
  end

  def sync
    return [] if @user.nil? || @user.stats.nil?

    context = TrophyContext.new(@user, :sessions => @sessions)
    newly_awarded = []

    Trophy.all.each do |trophy|
      next if trophy.manual? # granted by an admin only

      if @user.has_trophy?(trophy.key)
        update_rank(trophy, context) if trophy.ranked?
        next
      end

      next unless trophy.earned_by?(context)

      count = trophy.count_for(context) if trophy.ranked?
      newly_awarded << trophy if @user.award_trophy(trophy.key, count)
    end

    newly_awarded.each { |trophy| notify(trophy) }
    newly_awarded
  end

  private

  # Saves the new count and tells the player if they reached a new rank.
  def update_rank(trophy, context)
    count = trophy.count_for(context)
    old_count = @user.update_trophy_count(trophy.key, count)
    return if old_count.nil? # counted for the first time

    rank = trophy.rank_for(count)
    notify(trophy, rank) if rank > trophy.rank_for(old_count)
  end

  def notify(trophy, rank = nil)
    Notification.create(
      :user => @user,
      :kind => 'trophy',
      :trophy_key => trophy.key.to_s,
      :trophy_rank => rank
    )
  end
end
