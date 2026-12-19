# frozen_string_literal: true

require "tmpdir"
require_relative "generate_site"
require_relative "at_home_review"

def assert(value)
  raise "At-home assertion failed at #{caller.first}" unless value
end

def rejects
  yield
  raise "Expected request rejection"
rescue ArgumentError
  true
end

Dir.mktmpdir do |dir|
  root = Pathname.new(dir)
  FileUtils.cp_r(ROOT.join("data"), root)
  now = Time.utc(2026, 12, 19, 2)
  review = AtHomeReview.new(root, clock: -> { now })
  base = { "street" => "123 Fictional Ave", "city" => "North Hollywood", "state" => "CA",
           "zip" => "91605", "name" => "Fictional Tester", "phone" => "2025550199",
           "email" => "test@example.test", "terms" => "yes", "date" => "2026-12-18", "window" => "Morning" }
  path = root.join("data/inventory.json")
  inventory = JSON.parse(path.read)
  chosen = inventory["vehicles"].find { |v| v["availability"] == "active" }
  base["vehicle"] = chosen.fetch("id")
  expected = %w[standard standard extended extended extended outside outside invalid ambiguous manual manual]
  AtHomeReview::SCENARIOS.keys.zip(expected).each do |scenario, zone|
    result = review.check(base.merge("scenario" => scenario))
    assert(result[:zone] == zone)
    assert(result[:fee] == (zone == "standard" ? 100 : nil))
    assert(result.key?(:token) == %w[standard extended manual].include?(zone))
    if result[:token]
      input = base.merge("token" => result[:token], "fee" => "0", "zone" => "outside")
      rejects { review.submit(input.merge("street" => "456 Modified Ave")) }
      rejects { review.submit(input.merge("token" => "tampered")) }
      rejects { review.submit(input.merge("vehicle" => "unknown")) }
      rejects { review.submit(input.merge("terms" => "")) }
      rejects { review.submit(input.merge("email" => "invalid")) }
      rejects { review.submit(input.merge("phone" => "123")) }
      rejects { review.submit(input.merge("submission" => "rejected")) }
      rejects { review.submit(input.merge("date" => "2026-12-17")) } unless zone == "manual"
      accepted = review.submit(input)
      assert(accepted[:accepted] && accepted[:simulated] && accepted[:zone] == zone)
      rejects { review.submit(input) }
    end
  end
  token = review.check(base.merge("scenario" => "standard"))[:token]
  chosen["availability"] = "sold"
  path.write(JSON.generate(inventory))
  rejects { review.submit(base.merge("token" => token)) }
  chosen["availability"] = "active"
  path.write(JSON.generate(inventory))
  now += 901
  rejects { review.submit(base.merge("token" => token)) }
end
puts "At-home review boundaries, authority, expiry, validation and replay checks passed."
