#!/usr/bin/env ruby
# frozen_string_literal: true

require "rbconfig"

ROOT = File.expand_path("..", __dir__)
abort "Vehicle image generation failed." unless system(ENV.fetch("NGM_IMAGE_PYTHON", "python3"), File.join(ROOT, "scripts", "generate_vehicle_images.py"))
commands = %w[generate_site.rb validate_site.rb validate_tags.rb test_build.rb test_vehicle_feed.rb]

commands.each do |script|
  command = [RbConfig.ruby, File.join(ROOT, "scripts", script)]
  abort "Build failed while running #{script}." unless system(*command)
end

puts "NGM static build completed successfully."
