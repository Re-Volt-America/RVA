class SeasonsController < ApplicationController
  include SeasonCarUsage

  before_action :authenticate_user!, :except => [:index, :show, :car_usage]
  before_action :authenticate_admin, :except => [:index, :show, :car_usage]
  before_action :set_season, :only => [:show, :car_usage, :edit, :update, :destroy]

  respond_to :html, :json

  # GET /seasons or /seasons.json
  def index
    @seasons = Season.all.reverse

    respond_with @seasons do |format|
      format.json { render :layout => false }
    end
  end

  # GET /seasons/1 or /seasons/1.json
  def show
    @racer_entries = @season.racer_result_entries
    @racer_entries = Kaminari.paginate_array(@racer_entries).page(params[:page]).per(16)
    @count = ((@racer_entries.current_page - 1) * @racer_entries.limit_value) + 1

    @team_entries = @season.team_result_entries.order_by(points: :desc)

    respond_with @season do |format|
      format.json { render :layout => false }
    end
  end

  # GET /seasons/1/car_usage
  #
  # Public version of the admin "Season Car Usage" page: how many times each car was raced in the season, so
  # everyone can see which cars are popular and which ones could be removed for the next season.
  def car_usage
    redirect_to_chosen_season
    return if performed?

    @seasons = Season.all.reverse
    @season_stats_filters = season_stats_filter_params(:default_category => SYS::CATEGORY::ROOKIE)
    @season_car_category_options = SYS::CATEGORY::RVGL_NUMBERS_MAP.values.map { |value| [localized_category_name(value), value] }
    @season_cars_by_name = season_cars_by_name(@season)
    @season_car_usage = cached_season_car_usage(@season, @season_stats_filters)
  end

  # GET /seasons/new
  def new
    @season = Season.new
  end

  # GET /seasons/1/edit
  def edit; end

  # POST /seasons or /seasons.json
  def create
    @season = Season.new(season_params)

    respond_to do |format|
      if @season.save
        6.times do |n|
          @season.rankings << Ranking.new({ :number => n + 1, :season => @season })
        end

        Rails.cache.delete('current_season')

        Rails.cache.delete('rookie_cars')
        Rails.cache.delete('amateur_cars')
        Rails.cache.delete('advanced_cars')
        Rails.cache.delete('semipro_cars')
        Rails.cache.delete('pro_cars')
        Rails.cache.delete('superpro_cars')
        Rails.cache.delete('clockwork_cars')

        format.html { redirect_to season_url(@season), :notice => t('.controller.create') }
        format.json { render :show, :status => :created, :location => @season, :layout => false }
      else
        format.html { render :new, :status => :unprocessable_entity }
        format.json { render :json => @season.errors, :status => :unprocessable_entity, :layout => false }
      end
    end
  end

  # PATCH/PUT /seasons/1 or /seasons/1.json
  def update
    respond_to do |format|
      if @season.update(season_params)
        format.html { redirect_to season_url(@season), :notice => t('.controller.update') }
        format.json { render :show, :status => :ok, :location => @season, :layout => false }
      else
        format.html { render :edit, :status => :unprocessable_entity }
        format.json { render :json => @season.errors, :status => :unprocessable_entity, :layout => false }
      end
    end
  end

  # DELETE /seasons/1 or /seasons/1.json
  def destroy
    require 'stats_service'
    require 'team_points_service'

    @season.rankings.each do |r|
      r.sessions.each do |s|
        if s.teams?
          TeamPointsService.new(s).remove_team_points
        else
          StatsService.new(s).remove_stats
        end

        s.destroy!
      end

      r.destroy!
    end

    @season.tracks.each(&:destroy)
    @season.cars.each(&:destroy)

    respond_to do |format|
      if @season.destroy!
        format.html { redirect_to seasons_url, :notice => t('.controller.destroy') }
        format.json { head :no_content }
      else
        format.html { render :edit, :status => :unprocessable_entity }
        format.json { render :json => @season.errors, :status => :unprocessable_entity, :layout => false }
      end
    end
  end

  private

  # The car usage filters submit to the current season's URL. When another season was picked in the Season dropdown,
  # go to that season's page instead, keeping the other filters.
  def redirect_to_chosen_season
    chosen = Season.where(:id => params[:season_id]).first if params[:season_id].present?
    return if chosen.nil? || chosen == @season

    redirect_to car_usage_season_path(chosen, request.query_parameters.except('season_id'))
  end

  # Use callbacks to share common setup or constraints between actions.
  def set_season
    @season = Season.find(params[:id])
  end

  # Only allow a list of trusted parameters through.
  def season_params
    params.require(:season).permit(:name, :start_date, :end_date)
  end
end
