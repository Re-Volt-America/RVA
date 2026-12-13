namespace :announcements do
  excluded_domain = /@example\.com\s*\z/i
  email_format = /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/

  desc 'Send the season start email to one address (test) or to every user except @example.com. ' \
       'Usage: rake "announcements:season_start[you@domain.com]" or rake "announcements:season_start[everyone]"'
  task :season_start, [:recipient, :date] => :environment do |_t, args|
    recipient = args[:recipient].to_s.strip
    starts_on = Date.parse(args[:date].presence || AnnouncementMailer::DEFAULT_SEASON_START.to_s)

    usage = <<~USAGE
      Usage:
        rake "announcements:season_start[you@domain.com]"   # test: send it to one address
        rake "announcements:season_start[everyone]"         # send it to every user, one email each

      Optional second argument: the season start date (default #{AnnouncementMailer::DEFAULT_SEASON_START}),
      e.g. rake "announcements:season_start[everyone,2026-12-14]"

      Options for "everyone" (environment variables):
        DRY_RUN=1         only print who would receive it, send nothing
        CONFIRMED_ONLY=1  skip users who never confirmed their email address
        PER_MINUTE=60     how many emails Sidekiq sends per minute (default 60)
    USAGE

    if recipient.casecmp?('everyone')
      scope = User.where(:email.nin => [nil, '']).not(:email => excluded_domain)
      scope = scope.where(:confirmed_at.ne => nil) if ENV['CONFIRMED_ONLY'].present?

      emails = scope.pluck(:email)
                    .map { |e| e.to_s.strip }
                    .reject { |e| e.match?(excluded_domain) || !e.match?(email_format) }
                    .uniq(&:downcase)
                    .sort_by(&:downcase)

      per_minute = (ENV['PER_MINUTE'].presence || 60).to_i.clamp(1, 10_000)

      puts "Season start date:    #{starts_on}"
      puts "Recipients:           #{emails.size} (one email each)"
      puts "Skipped @example.com: #{User.where(:email => excluded_domain).count}"

      abort 'No recipients found, nothing to send.' if emails.empty?

      if ENV['DRY_RUN'].present?
        puts '', *emails, '', 'DRY_RUN set: nothing was sent.'
        next
      end

      # Queued on Sidekiq's 'mailers' queue and spread out over time, so we stay
      # under the SMTP provider's rate limits.
      emails.each_with_index do |email, i|
        AnnouncementMailer.season_start(email, starts_on).deliver_later(:wait => (i / per_minute).minutes)
      end

      puts "Queued #{emails.size} emails (about #{(emails.size.to_f / per_minute).ceil} min at #{per_minute}/min)."
      puts 'Progress: /admin/sidekiq'
    elsif recipient.match?(email_format)
      AnnouncementMailer.season_start(recipient, starts_on).deliver_now
      puts "Test email sent to #{recipient}."
    else
      abort usage
    end
  end
end
