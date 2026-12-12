class WeeklySchedulesController < ApplicationController
  before_action :authenticate_user!, :except => [:index, :show, :export_track_list]
  before_action :authenticate_staff, :except => [:index, :show, :export_track_list]
  before_action :set_weekly_schedule, :only => [:show, :export_track_list, :edit, :update, :destroy]

  respond_to :html, :json

  # GET /weekly_schedules or /weekly_schedules.json
  def index
    @weekly_schedules = WeeklySchedule.all.reverse!
    @weekly_schedules = Kaminari.paginate_array(@weekly_schedules).page(params[:page]).per(10)

    @count = 1

    respond_with @weekly_schedules do |format|
      format.json { render :layout => false }
    end
  end

  # GET /weekly_schedules/1 or /weekly_schedules/1.json
  def show
    @count = 0
    @table_count = 0

    respond_with @weekly_schedule do |format|
      format.json { render :layout => false }
    end
  end

  # GET /weekly_schedules/1/track_lists/0/export.csv
  #
  # One day's tracklist as a race queue file for RVGL Coordinator's "Import" button, so whoever hosts the session can
  # load all its races at once (issue #204). Public, like the schedule itself.
  def export_track_list
    index = params[:index].to_i
    track_list = @weekly_schedule.track_lists.to_a[index]
    return head(:not_found) if track_list.nil?

    export = CoordinatorQueueCsvService.new(track_list, @weekly_schedule.season)
    csv = export.generate
    if export.skipped.any?
      Rails.logger.warn("Tracklist export #{@weekly_schedule.id}/#{index} left out tracks not in its season: " \
                        "#{export.skipped.join(', ')}")
    end

    send_data csv, :filename => track_list_csv_filename(track_list, index), :type => 'text/csv'
  end

  # GET /weekly_schedules/new
  def new
    @weekly_schedule = WeeklySchedule.new
  end

  # GET /weekly_schedules/1/edit
  def edit; end

  # POST /weekly_schedules or /weekly_schedules.json
  def create
    require 'rva_generate_weekly_schedule_service'

    @weekly_schedule = RvaGenerateWeeklyScheduleService.new(weekly_schedule_params).generate

    respond_to do |format|
      if @weekly_schedule.save
        format.html do
          redirect_to weekly_schedule_url(@weekly_schedule), :notice => 'Weekly schedule was successfully created.'
        end
        format.json { render :show, :status => :created, :location => @weekly_schedule }
      else
        format.html { render :new, :status => :unprocessable_entity }
        format.json { render :json => @weekly_schedule.errors, :status => :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /weekly_schedules/1 or /weekly_schedules/1.json
  def update
    respond_to do |format|
      if @weekly_schedule.update(weekly_schedule_params)
        format.html do
          redirect_to weekly_schedule_url(@weekly_schedule), :notice => 'Weekly schedule was successfully updated.'
        end
        format.json { render :show, :status => :ok, :location => @weekly_schedule }
      else
        format.html { render :edit, :status => :unprocessable_entity }
        format.json { render :json => @weekly_schedule.errors, :status => :unprocessable_entity }
      end
    end
  end

  # DELETE /weekly_schedules/1 or /weekly_schedules/1.json
  def destroy
    @weekly_schedule.destroy!

    respond_to do |format|
      format.html { redirect_to weekly_schedules_url, :notice => 'Weekly schedule was successfully destroyed.' }
      format.json { head :no_content }
    end
  end

  private

  # Use callbacks to share common setup or constraints between actions.
  def set_weekly_schedule
    @weekly_schedule = WeeklySchedule.find(params[:id])
  end

  # e.g. "rva-tracklist-2026-12-07-semi-pro.csv": the day it is played and its class.
  def track_list_csv_filename(track_list, index)
    day = @weekly_schedule.start_date && (@weekly_schedule.start_date + index.days)
    category = track_list.category && SYS::RVA_CATEGORY_NAMES[track_list.category]
    parts = ['rva-tracklist', day&.iso8601, category]
    "#{parts.compact.join('-')}.csv"
  end

  # Only allow a list of trusted parameters through.
  def weekly_schedule_params
    params.require(:weekly_schedule).permit(:season, :start_date)
  end
end
