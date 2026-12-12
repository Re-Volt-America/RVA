RVA::Application.routes.draw do
  default_url_options :host => 'localhost'

  # Administration Panel (admins only). Declared here, in the higher-priority
  # application routes, so /admin/* resolves ahead of the catch-all
  # `/:username` route defined in config/routes/user.rb.
  require 'sidekiq/web'
  require 'sidekiq/cron/web'

  namespace :admin do
    root :to => 'dashboard#index'

    get 'seasons/stats', to: 'seasons#stats', as: :season_stats
    get 'seasons/stats/export', to: 'seasons#stats_export', as: :season_stats_export

    resources :users, :only => [:index]
    resources :session_imports, :only => [:index, :show]
  end

  # Sidekiq's own dashboard, restricted to signed-in admins via Warden.
  authenticate :user, ->(user) { user.respond_to?(:admin?) && (user.admin? || user.developer?) } do
    mount Sidekiq::Web => '/admin/sidekiq'
  end

  root :to => 'application#index', :via => 'get'

  get 'about' => 'application#about'
  get 'rules' => 'rules#index'
  get 'terms' => 'rules#terms'
  get 'privacy' => 'rules#privacy'
  get 'logos' => 'assets#index'
  get 'play' => 'play#index'
  get 'downloads' => 'downloads#index'
  get 'staff' => 'staff#index'
  get 'points' => 'points#index'
  get 'stats' => 'stats#index'
  get 'faq' => 'faq#index'

  resources :repositories

  resources :seasons do
    member do
      get :car_usage
    end
  end
  resources :rankings, :except => [:new, :edit]
  resources :tracks do
    collection do
      post :import
    end

    resource :rating, :only => [:create], :controller => 'track_ratings'
  end

  # NOTE: Maybe not the best way of adding routing exceptions?
  get '/cars/rookie' => 'cars#rookie'
  get '/cars/amateur' => 'cars#amateur'
  get '/cars/advanced' => 'cars#advanced'
  get '/cars/semipro' => 'cars#semipro'
  get '/cars/pro' => 'cars#pro'
  get '/cars/superpro' => 'cars#superpro'
  get '/cars/clockwork' => 'cars#clockwork'

  resources :cars do
    collection do
      post :import
    end

    resource :rating, :only => [:create], :controller => 'car_ratings'
  end

  resources :tournaments
  resources :teams do
    collection do
      put :add_member, :to => 'teams#add_member'
    end
  end

  resources :sessions do
    collection do
      get :rankings
      post :import
    end
  end

  # Uploader-facing import progress screen. After uploading a Session log the
  # user is sent here to watch a progress bar; `status` is polled as JSON and
  # the page redirects to the parsed Session's results once it completes.
  # (Distinct from the admin-only /admin/session_imports monitor.)
  resources :session_imports, :only => [:show] do
    member do
      get :status
    end
  end

  resources :weekly_schedules do
    member do
      # One day's tracklist as an RVGL Coordinator race queue CSV (issue #204). :index is the day, 0 = first day.
      get 'track_lists/:index/export', :action => :export_track_list, :as => :export_track_list,
                                       :constraints => { :index => /\d+/ }
    end
  end

  # On-site notifications (trophy awards, etc.)
  resources :notifications, :only => [:index] do
    collection do
      post :mark_all_read
    end
  end

  match '404', :to => 'errors#not_found', :via => :all
  match '422', :to => 'errors#illegal', :via => :all
  match '500', :to => 'errors#internal_error', :via => :all

  devise_for :users,
             :controllers => {
               :sessions => 'users/sessions',
               :confirmations => 'users/confirmations',
               :registrations => 'users/registrations',
               :passwords => 'users/passwords',
               :unlocks => 'users/unlocks'
             },
             :path_names => {
               :sign_in => 'login',
               :sign_out => 'logout',
               :sign_up => 'register',
               :password => 'forgot',
               :confirmation => 'confirm'
             }

  devise_scope :user do
    get '/login' => 'devise/sessions#new'
    post '/login' => 'devise/sessions#create'
    delete '/logout' => 'devise/sessions#destroy'

    post '/forgot' => 'devise/passwords#create'
    get '/forgot' => 'devise/passwords#new'
    get '/forgot/:reset_password_token' => 'devise/passwords#edit'
    put '/forgot' => 'devise/passwords#update'

    post '/register' => 'users/registrations#create'
    get '/register' => 'users/registrations#new'
    get '/account' => 'users/registrations#edit'
    put '/account' => 'users/registrations#update'

    post '/confirm' => 'users/confirmations#create'
    get '/confirm' => 'users/confirmations#new'
    get '/confirm/:confirmation_token' => 'users/confirmations#show', :as => :confirmify
  end
end
