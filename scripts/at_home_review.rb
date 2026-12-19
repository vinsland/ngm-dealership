# frozen_string_literal: true

require "date"
require "json"
require "securerandom"

class AtHomeReview
  SCENARIOS = {
    "standard" => 8046.72, "exact10" => 16093.44, "over10" => 16093.45,
    "extended" => 24140.16, "exact20" => 32186.88, "over20" => 32186.89,
    "santa-barbara" => 140_000, "invalid" => "invalid", "ambiguous" => "ambiguous",
    "timeout" => "manual", "quota" => "manual"
  }.freeze
  WINDOWS = %w[Morning Afternoon Evening Flexible].freeze

  def initialize(root, clock: -> { Time.now })
    @root, @clock = root, clock
    @rules = JSON.parse(root.join("data/at-home.json").read)
    @tokens = {}
  end

  def classify(meters)
    return "standard" if meters <= @rules.fetch("standardMiles") * @rules.fetch("metersPerMile")
    return "extended" if meters <= @rules.fetch("extendedMiles") * @rules.fetch("metersPerMile")

    "outside"
  end

  def check(input)
    now = @clock.call
    @tokens.delete_if { |_, result| result[:expires] <= now }
    raise ArgumentError, "Too many outstanding checks. Try again later." if @tokens.size >= 100
    address = address_key(input)
    raise ArgumentError, "Enter a street, city, state and valid ZIP." unless address.take(3).none?(&:empty?) && address[3].match?(/\A\d{5}(?:-\d{4})?\z/)
    distance = SCENARIOS.fetch(input["scenario"]) { raise ArgumentError, "Select a simulated route." }
    zone = distance.is_a?(Numeric) ? classify(distance) : distance
    result = { zone: zone, meters: distance.is_a?(Numeric) ? distance : nil, fee: zone == "standard" ? @rules.fetch("fee") : nil }
    if %w[standard extended manual].include?(zone)
      result[:token] = SecureRandom.urlsafe_base64(24)
      @tokens[result[:token]] = result.merge(address: address, expires: now + @rules.fetch("eligibilitySeconds"))
    end
    result.merge(simulated: true)
  end

  def submit(input)
    token = input["token"]
    result = @tokens[token]
    raise ArgumentError, "Check your address again before submitting." unless result && result[:expires] > @clock.call && result[:address] == address_key(input)
    vehicle = JSON.parse(@root.join("data/inventory.json").read).fetch("vehicles").find do |entry|
      entry["availability"] == "active" && entry["id"] == input["vehicle"]
    end
    raise ArgumentError, "This vehicle is no longer available." unless vehicle
    raise ArgumentError, "Enter a name, valid phone number and email." unless !input["name"].to_s.strip.empty? && input["phone"].to_s.gsub(/\D/, "").size.between?(10, 15) && input["email"].to_s.match?(/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/)
    raise ArgumentError, "Acknowledge the provisional terms." unless input["terms"] == "yes"
    unless result[:zone] == "manual"
      today = latoday
      date = valid_date(input["date"])
      alternative = input["alternative"].to_s
      raise ArgumentError, "Choose a valid current or future appointment preference." unless date && date >= today && WINDOWS.include?(input["window"]) && (alternative.empty? || (valid_date(alternative) && valid_date(alternative) >= today))
    end
    raise ArgumentError, "Simulated provider rejected the request. No inquiry was sent." if input["submission"] == "rejected"
    @tokens.delete(token)
    { accepted: true, simulated: true, requestId: SecureRandom.uuid, zone: result[:zone] }
  end

  private

  def address_key(input)
    %w[street city state zip unit].map { |k| input[k].to_s.strip.downcase }
  end

  def latoday
    previous = ENV["TZ"]
    ENV["TZ"] = @rules.fetch("timezone")
    @clock.call.getlocal.to_date
  ensure
    ENV["TZ"] = previous
  end

  def valid_date(value)
    return unless value.to_s.match?(/\A\d{4}-\d{2}-\d{2}\z/)
    Date.iso8601(value)
  rescue ArgumentError
    nil
  end
end
