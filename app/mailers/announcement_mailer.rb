# Community-wide announcements (season starts, big events, ...).
#
# Each recipient gets their own email, greeted by username and written in their
# own locale (falling back to English for untranslated strings).
#
# These emails are self-contained: they don't use the shared 'mailer' layout,
# and every image is loaded from ASSET_HOST so it shows up in any email client.
# Run `rails assets:precompile` (i.e. deploy) before sending so the
# app/assets/images/mailer/* files exist on the asset host.
class AnnouncementMailer < ApplicationMailer
  ASSET_HOST = ENV.fetch('MAILER_ASSET_HOST', ORG::URL)
  DEFAULT_SEASON_START = Date.new(2026, 12, 14)

  self.asset_host = ASSET_HOST
  layout false

  # @param email [String] recipient. If it belongs to a user, the email is
  #   personalised with their username and locale; otherwise it is generic.
  # @param starts_on [Date] first day of the new season
  def season_start(email, starts_on = DEFAULT_SEASON_START)
    email = email.to_s.strip
    @user = User.where(:email => email).first ||
            User.where(:email => /\A#{Regexp.escape(email)}\z/i).first
    @starts_on = starts_on.is_a?(Date) ? starts_on : Date.parse(starts_on.to_s)
    @links = links

    headers['List-Unsubscribe'] = "<mailto:#{ORG::EMAIL}?subject=unsubscribe>"

    I18n.with_locale(locale_for(@user)) do
      @date = I18n.l(@starts_on, :format => :long)
      mail :to => email,
           :subject => t('announcement_mailer.season_start.subject', :date => @date)
    end
  end

  private

  def locale_for(user)
    locale = user&.locale.to_s.tr('_', '-').presence
    I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end

  def links
    site = ORG::URL
    {
      :site => site,
      :play => "#{site}/play",
      :seasons => "#{site}/seasons",
      :downloads => "#{site}/downloads",
      :faq => "#{site}/faq",
      :schedule => "#{site}/weekly_schedules",
      :launcher => DISTRIBUTE::RVGL_LAUNCHER,
      :car_pack => DISTRIBUTE::RVA_CARS,
      :track_pack => DISTRIBUTE::RVA_TRACKS,
      :discord => ORG::DISCORD_URL,
      :github => ORG::GIT,
      :issues => ORG::GIT_ISSUES_URL,
      :crowdin => ORG::CROWDIN_URL,
      :sponsor => ORG::SPONSOR_URL,
      :email => "mailto:#{ORG::EMAIL}"
    }
  end
end
