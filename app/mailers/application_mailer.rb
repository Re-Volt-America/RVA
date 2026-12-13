class ApplicationMailer < ActionMailer::Base
  default :from => ORG::MAILER_FROM, :reply_to => ORG::EMAIL
  layout 'mailer'
end
