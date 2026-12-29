# frozen_string_literal: true

# A Trophy is an achievement players can earn by meeting some criteria on the
# site (e.g. winning a number of sessions, winning with a particular car, etc.).
#
# Trophies are NOT stored in the database. They are defined in code by admins,
# which keeps their names/descriptions translatable (they resolve to I18n keys,
# so Crowdin picks them up) and keeps the whole feature version-controlled.
#
# Add or edit trophies in `config/initializers/trophies.rb`.
#
# Each definition needs:
#   * a unique key (Symbol)         -> used for storage and for the I18n lookup
#   * an :icon (Font Awesome class) -> shown on the trophy card, e.g. "fa-medal"
#   * an optional :tier             -> :bronze (default), :silver, :gold, :platinum
#   * a condition, expressed either declaratively or as a block:
#       - declarative threshold against a Stats field:
#           Trophy.define :session_wins_10, icon: "fa-medal", stat: :session_wins, at_least: 10
#       - custom logic via a block that receives a TrophyContext:
#           Trophy.define :raton_altista, icon: "fa-cheese" do |ctx|
#             ctx.won_session_with_car?("Mouse")
#           end
#   * optional :ranks, for trophies players can earn again and again. The block
#     then returns a count, and :ranks says how many are needed for each rank:
#       Trophy.define :perfectionist, icon: "fa-star", ranks: [1, 6, 15] do |ctx|
#         ctx.perfect_session_count
#       end
#
# The name and description are looked up at render time from:
#   users.trophies.items.<key>.name
#   users.trophies.items.<key>.description
class Trophy
  # Ordered so lower tiers render/sort before higher ones.
  TIERS = %i[bronze silver gold platinum].freeze

  # The in-memory registry of every defined trophy, keyed by its Symbol key.
  # Repopulated on every code reload via `config.to_prepare` (see the initializer).
  @registry = {}

  class << self
    attr_reader :registry

    # Define (or redefine) a trophy. See the class docs for the accepted options.
    #
    # @param key [Symbol, String] unique identifier for the trophy
    # @param icon [String] a Font Awesome icon class, e.g. "fa-trophy"
    # @param tier [Symbol] one of TIERS
    # @param stat [Symbol, nil] a Stats field name for the declarative threshold form
    # @param at_least [Numeric, nil] the minimum value of `stat` required to earn it
    # @param ranks [Array<Integer>] count needed for each rank, lowest first
    # @param count_suffix [String] shown after the count on the card, e.g. "12x"
    # @yield [TrophyContext] optional block returning a truthy value when earned (or a count, with ranks)
    # @return [Trophy]
    def define(key, icon:, tier: :bronze, stat: nil, at_least: nil, name: nil, description: nil, manual: false,
               ranks: [], count_suffix: 'x', &block)
      key = key.to_sym

      unless TIERS.include?(tier)
        raise ArgumentError, "Trophy #{key}: unknown tier #{tier.inspect} (expected one of #{TIERS.inspect})"
      end

      condition =
        if manual
          # Manual trophies are only ever granted by an admin; they are never
          # earned automatically, so their condition always evaluates false.
          ->(_ctx) { false }
        elsif block_given?
          block
        elsif stat && at_least
          field = stat.to_sym
          minimum = at_least
          ->(ctx) { (ctx.stat(field) || 0) >= minimum }
        else
          raise ArgumentError, "Trophy #{key}: provide either a block, stat:/at_least:, or manual: true"
        end

      @registry[key] = new(key, icon, tier, condition, name, description, manual, ranks, count_suffix)
    end

    # @return [Array<Trophy>] every defined trophy
    def all
      @registry.values
    end

    # @return [Trophy, nil]
    def find(key)
      return nil if key.nil?

      @registry[key.to_sym]
    end

    def exists?(key)
      @registry.key?(key.to_sym)
    end

    # Wipes the registry. Called before re-loading definitions so a code reload
    # in development doesn't leave stale/duplicate trophies around.
    def reset!
      @registry = {}
    end
  end

  attr_reader :key, :icon, :tier, :condition, :ranks

  def initialize(key, icon, tier, condition, name_override = nil, description_override = nil, manual = false,
                 ranks = [], count_suffix = 'x')
    @key = key
    @icon = icon
    @tier = tier
    @condition = condition
    @name_override = name_override
    @description_override = description_override
    @manual = manual
    @ranks = ranks
    @count_suffix = count_suffix
  end

  # Manual trophies are granted by an admin only (never auto-awarded).
  def manual?
    @manual
  end

  # Evaluate whether the given context satisfies this trophy's condition.
  # @param context [TrophyContext]
  def earned_by?(context)
    return count_for(context) >= ranks.first if ranked?

    !!@condition.call(context)
  end

  # Can players rank up this trophy?
  def ranked?
    ranks.any?
  end

  # How many times the player did it.
  def count_for(context)
    @condition.call(context).to_i
  end

  # The rank for this count (nil if the trophy has no ranks).
  def rank_for(count)
    return nil unless ranked?

    [ranks.count { |needed| count.to_i >= needed }, 1].max
  end

  # The count as shown on the card, e.g. "12x".
  def count_label(count)
    "#{count}#{@count_suffix}"
  end

  # Human-readable name. A definition may pass an explicit :name override (a
  # String, or a callable resolved at render time). This is used for the dynamic,
  # data-driven per-season trophies. Otherwise it is translated from I18n.
  def name
    return resolve_override(@name_override) unless @name_override.nil?

    I18n.t("users.trophies.items.#{key}.name", :default => key.to_s.humanize)
  end

  # Description (used for tooltips). Same override rules as #name; a callable
  # override is resolved at render time so it stays translatable per viewer.
  # The text can use %{number} for the count that the given rank needs.
  def description(rank = nil)
    return resolve_override(@description_override) unless @description_override.nil?

    I18n.t("users.trophies.items.#{key}.description", :default => '', :number => ranks[(rank || 1) - 1])
  end

  def tier_index
    TIERS.index(tier) || 0
  end

  private

  def resolve_override(value)
    value.respond_to?(:call) ? value.call : value
  end

end
