#!/usr/bin/env ruby
# frozen_string_literal: true

require "cgi"
require "digest"
require "json"
require "open3"
require "pathname"
require "set"
require "tmpdir"
require "uri"

Encoding.default_external = Encoding::UTF_8
Encoding.default_internal = Encoding::UTF_8

ROOT = Pathname.new(__dir__).join("..").expand_path
SITE = JSON.parse(ROOT.join("data/site.json").read)
VEHICLES = JSON.parse(ROOT.join("data/inventory.json").read).fetch("vehicles")
BASE_URL = SITE.fetch("baseUrl").sub(%r{/$}, "")
ERRORS = []
ALLOWED_VEHICLE_FIELDS = %w[vin stockNumber slug slugPolicy id year make model trim configuration bodyStyle exteriorColor interiorColor mileage price condition availability soldDate drivetrain badge description serviceHistory features options photographs imageDirectory imageVersion seo].freeze
ALLOWED_SEO_FIELDS = %w[title description ogTitle ogDescription].freeze
SENSITIVE_VALUE_PATTERNS = [
  /acquisition\s+cost/i, /dealer\s+margin/i, /purchase\s+price/i,
  /auction\s+(?:credential|password|login)/i, /customer\s+(?:ssn|social security|driver.?s license)/i,
  /internal\s+(?:note|comment)/i
].freeze

def error(message); ERRORS << message; end
def full_name(vehicle); "#{vehicle["year"]} #{vehicle["make"]} #{vehicle["model"]} #{vehicle["trim"]}".strip; end
def format_number(value); value.to_i.to_s.reverse.scan(/.{1,3}/).join(",").reverse; end
def image_path(vehicle, filename); ROOT.join(vehicle.fetch("imageDirectory"), filename); end

required = %w[vin stockNumber slug slugPolicy id year make model trim configuration bodyStyle exteriorColor mileage price condition availability drivetrain badge description serviceHistory features options photographs imageDirectory seo]
VEHICLES.each_with_index do |vehicle, index|
  label = vehicle["vin"] || "record #{index + 1}"
  missing = required.reject { |key| vehicle.key?(key) }
  error("#{label}: missing fields: #{missing.join(", ")}") unless missing.empty?
  unknown = vehicle.keys - ALLOWED_VEHICLE_FIELDS
  error("#{label}: non-public or unknown fields are forbidden: #{unknown.join(", ")}") unless unknown.empty?
  unknown_seo = vehicle.fetch("seo", {}).keys - ALLOWED_SEO_FIELDS
  error("#{label}: unknown SEO fields: #{unknown_seo.join(", ")}") unless unknown_seo.empty?
  serialized = JSON.generate(vehicle)
  SENSITIVE_VALUE_PATTERNS.each { |pattern| error("#{label}: potentially confidential content matches #{pattern.inspect}") if serialized.match?(pattern) }
  error("#{label}: VIN must be 17 valid characters") unless vehicle.fetch("vin", "").match?(/\A[A-HJ-NPR-Z0-9]{17}\z/)
  error("#{label}: slug must start with inventory/ and end with /") unless vehicle.fetch("slug", "").match?(%r{\Ainventory/[a-z0-9-]+/\z})
  error("#{label}: availability must be active or sold") unless %w[active sold].include?(vehicle["availability"])
  error("#{label}: active vehicle cannot have soldDate") if vehicle["availability"] == "active" && vehicle["soldDate"]
  error("#{label}: sold vehicle requires soldDate") if vehicle["availability"] == "sold" && vehicle["soldDate"].to_s.empty?
  error("#{label}: price must be a positive integer") unless vehicle["price"].is_a?(Integer) && vehicle["price"].positive?
  error("#{label}: mileage must be a non-negative integer") unless vehicle["mileage"].is_a?(Integer) && vehicle["mileage"] >= 0
  error("#{label}: photographs cannot be empty") unless vehicle["photographs"].is_a?(Array) && !vehicle["photographs"].empty?
  vehicle.fetch("photographs", []).each { |photo| error("#{label}: missing image #{image_path(vehicle, photo).relative_path_from(ROOT)}") unless image_path(vehicle, photo).file? }
  %w[title description ogTitle ogDescription].each { |key| error("#{label}: missing seo.#{key}") if vehicle.dig("seo", key).to_s.empty? }

  if vehicle["slugPolicy"] == "preserved"
    expected = SITE.fetch("preservedUrls")[vehicle["vin"]]
    error("#{label}: preserved URL changed; expected #{expected.inspect}") unless expected == vehicle["slug"]
  elsif vehicle["slugPolicy"] == "vin"
    tokens = [vehicle["year"], vehicle["make"], vehicle["model"], vehicle["trim"], vehicle["vin"][-8..]].join("-").downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|\z-/, "")
    expected = "inventory/#{tokens}/"
    error("#{label}: VIN-policy slug must be #{expected}") unless vehicle["slug"] == expected
  else
    error("#{label}: slugPolicy must be preserved or vin")
  end
end

%w[vin stockNumber slug id].each do |key|
  duplicates = VEHICLES.group_by { |vehicle| vehicle[key] }.select { |_value, records| records.length > 1 }.keys
  error("duplicate #{key}: #{duplicates.join(", ")}") unless duplicates.empty?
end

SITE.fetch("preservedUrls").each do |vin, slug|
  vehicle = VEHICLES.find { |record| record["vin"] == vin }
  error("preserved URL mapping #{vin} has no inventory record") unless vehicle
  error("preserved URL mapping mismatch for #{vin}") if vehicle && vehicle["slug"] != slug
end

active = VEHICLES.select { |vehicle| vehicle["availability"] == "active" }.sort_by { |vehicle| [-vehicle["price"], vehicle["vin"]] }
sold = VEHICLES.select { |vehicle| vehicle["availability"] == "sold" }
homepage = ROOT.join("index.html").read

active.each do |vehicle|
  error("homepage missing active link /#{vehicle["slug"]}") unless homepage.include?(%(href="/#{vehicle["slug"]}"))
  error("homepage missing active VIN #{vehicle["vin"]}") unless homepage.include?(vehicle["vin"])
end
sold.each { |vehicle| error("homepage lists sold vehicle #{vehicle["vin"]}") if homepage.include?(vehicle["vin"]) }

VEHICLES.each do |vehicle|
  page_path = ROOT.join(vehicle["slug"], "index.html")
  unless page_path.file?
    error("missing generated VDP #{vehicle["slug"]}")
    next
  end
  html = page_path.read
  canonical = "#{BASE_URL}/#{vehicle["slug"]}"
  error("#{vehicle["vin"]}: canonical mismatch") unless html.include?(%(<link rel="canonical" href="#{canonical}">))
  error("#{vehicle["vin"]}: price inconsistent on VDP") unless html.include?("$#{format_number(vehicle["price"])}") || vehicle["availability"] == "sold"
  error("#{vehicle["vin"]}: mileage inconsistent on VDP") unless html.include?("#{format_number(vehicle["mileage"])} miles")
  json_blocks = html.scan(%r{<script type="application/ld\+json">(.*?)</script>}m).flatten
  parsed = json_blocks.each_with_object([]) do |block, entries|
    entries << JSON.parse(block)
  rescue JSON::ParserError => exception
    error("#{vehicle["vin"]}: invalid JSON-LD: #{exception.message}")
  end
  entities = parsed.select { |entry| (Array(entry["@type"]) & %w[Vehicle Car Product]).any? }
  schema = entities.first
  error("#{vehicle["vin"]}: expected one automotive entity") unless entities.length == 1
  if schema
    types = Array(schema["@type"])
    error("#{vehicle["vin"]}: Product type does not match active inventory") unless types.include?("Product") == (vehicle["availability"] == "active")
    error("#{vehicle["vin"]}: structured brand mismatch") unless schema.dig("brand", "name") == vehicle["make"]
    expected_availability = vehicle["availability"] == "active" ? "https://schema.org/InStock" : "https://schema.org/SoldOut"
    error("#{vehicle["vin"]}: structured price mismatch") unless schema.dig("offers", "price") == vehicle["price"]
    error("#{vehicle["vin"]}: structured mileage mismatch") unless schema.dig("mileageFromOdometer", "value") == vehicle["mileage"]
    error("#{vehicle["vin"]}: structured availability mismatch") unless schema.dig("offers", "availability") == expected_availability
  end
  if vehicle["availability"] == "sold"
    error("#{vehicle["vin"]}: sold VDP retains purchase CTA") if html.include?("Ask About This Vehicle") || html.include?("mobile-call")
    error("#{vehicle["vin"]}: sold VDP lacks inventory link") unless html.include?("View Available Inventory")
  end
end

sitemap = ROOT.join("sitemap.xml").read
expected_sitemap = SITE.fetch("staticSitemapUrls") + active.map { |vehicle| vehicle["slug"] }
actual_sitemap = sitemap.scan(%r{<loc>#{Regexp.escape(BASE_URL)}/(.*?)</loc>}).flatten
error("sitemap entries mismatch: expected #{expected_sitemap.inspect}, got #{actual_sitemap.inspect}") unless actual_sitemap == expected_sitemap
sold.each { |vehicle| error("sitemap includes sold vehicle #{vehicle["vin"]}") if sitemap.include?(vehicle["slug"]) }
error("noindex hybrid page was added to sitemap") if sitemap.include?("used-hybrid-cars-los-angeles")
expected_images = active.map do |vehicle|
  version = vehicle["imageVersion"] ? "?v=#{vehicle["imageVersion"]}" : ""
  "#{BASE_URL}/#{vehicle.fetch("imageDirectory")}/#{vehicle.fetch("photographs").first}#{version}"
end
actual_images = sitemap.scan(%r{<image:loc>(.*?)</image:loc>}).flatten.map { |url| CGI.unescapeHTML(url) }
error("sitemap image entries do not match active lead photos") unless expected_images == actual_images

image_manifest = JSON.parse(ROOT.join("data/vehicle-images.json").read)
VEHICLES.each do |vehicle|
  vehicle.fetch("photographs").each do |photo|
    source = "#{vehicle.fetch("imageDirectory")}/#{photo}"
    record = image_manifest[source]
    unless record && ROOT.join(source).file? && Digest::SHA256.file(ROOT.join(source)).hexdigest == record["source"]
      error("Missing or stale display images for #{source}")
      next
    end
    expected_widths = [480, 800, 1280].map { |width| [width, record.fetch("width")].min }.uniq
    error("Invalid display widths for #{source}") unless record.fetch("variants").keys.map(&:to_i).sort == expected_widths
    record.fetch("variants").each_value do |path|
      error("Missing display image #{path}") unless ROOT.join(path).file?
    end
  end
end

generated_html = [ROOT.join("index.html"), ROOT.join("used-cars-los-angeles/index.html"), ROOT.join("used-suvs-los-angeles/index.html")] + VEHICLES.map { |vehicle| ROOT.join(vehicle["slug"], "index.html") }
generated_html.each do |file|
  next unless file.file?
  file.read.scan(/href="([^"]+)"/).flatten.each do |href|
    next if href.include?("${")
    next if href.start_with?("#", "http://", "https://", "tel:", "mailto:")
    path = href.split(/[?#]/, 2).first
    next if path.empty?
    target = if path.start_with?("/")
               ROOT.join(path.delete_prefix("/"))
             else
               file.dirname.join(path).cleanpath
             end
    target = target.join("index.html") if path.end_with?("/") || target.directory?
    error("broken internal link #{href} in #{file.relative_path_from(ROOT)}") unless target.exist?
  end
end

Dir.mktmpdir("ngm-build-a") do |first|
  Dir.mktmpdir("ngm-build-b") do |second|
    [first, second].each do |destination|
      _stdout, stderr, status = Open3.capture3("ruby", ROOT.join("scripts/generate_site.rb").to_s, "--output", destination)
      error("deterministic build failed: #{stderr}") unless status.success?
    end
    files_a = Dir.glob("**/*", base: first).select { |path| File.file?(File.join(first, path)) }.sort
    files_b = Dir.glob("**/*", base: second).select { |path| File.file?(File.join(second, path)) }.sort
    error("deterministic build file sets differ") unless files_a == files_b
    files_a.each do |path|
      error("non-deterministic output: #{path}") unless Digest::SHA256.file(File.join(first, path)).hexdigest == Digest::SHA256.file(File.join(second, path)).hexdigest
    end
  end
end

if ERRORS.empty?
  puts "Validation passed: #{VEHICLES.length} vehicles (#{active.length} active, #{sold.length} sold), #{expected_sitemap.length} sitemap URLs."
else
  warn "Validation failed with #{ERRORS.length} error(s):"
  ERRORS.each { |message| warn "  - #{message}" }
  exit 1
end
