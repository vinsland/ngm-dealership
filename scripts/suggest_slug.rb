#!/usr/bin/env ruby
# frozen_string_literal: true

if ARGV.length < 5
  warn "Usage: ruby scripts/suggest_slug.rb YEAR MAKE MODEL TRIM VIN"
  warn "Example: ruby scripts/suggest_slug.rb 2024 BMW X5 xDrive40i 5UXCR6C08R9S12345"
  exit 1
end

year, make, model, trim, vin = ARGV
unless vin.match?(/\A[A-HJ-NPR-Z0-9]{17}\z/i)
  warn "VIN must contain 17 valid characters."
  exit 1
end

tokens = [year, make, model, trim, vin[-8..]].join("-").downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|\z-/, "")
puts "inventory/#{tokens}/"
