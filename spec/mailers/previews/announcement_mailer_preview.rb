# Preview at http://localhost:3000/rails/mailers/announcement_mailer/season_start
# Start the server with MAILER_ASSET_HOST=http://localhost:3000 to load images locally.
class AnnouncementMailerPreview < ActionMailer::Preview
  def season_start
    user = User.where(:email.nin => [nil, '']).first
    AnnouncementMailer.season_start(user.email, AnnouncementMailer::DEFAULT_SEASON_START)
  end
end
