# frozen_string_literal: true

require "tmpdir"
require_relative "generate_site"

def check(value)
  raise "Feed assertion failed at #{caller.first}" unless value
end

configured = SiteGenerator.new
store_code = configured.site.dig("vehicleAds", "storeCode")
if store_code
  feed = configured.root.join("vehicle-feed.xml").read
  check(feed == VehicleFeed.render(configured, store_code))
  offers = REXML::Document.new(feed).get_elements("rss/channel/item")
  check(offers.size == configured.active_vehicles.size)
  check(offers.all? { |offer| offer.elements["g:vehicle_fulfillment/g:store_code"].text == store_code })
  offers.zip(configured.active_vehicles).each do |offer, car|
    jpeg_urls = car.fetch("photographs").each_index.select { |index| car["photographs"][index].match?(/\.jpe?g\z/i) }.first(11).map { |index| configured.absolute_image_url(car, index) }
    images = [offer.elements["g:image_link"]] + offer.get_elements("g:additional_image_link")
    check(images.map(&:text) == jpeg_urls)
  end
end

Dir.mktmpdir("ngm-feed") do |dir|
  site = SiteGenerator.new(output_root: Pathname.new(dir))
  code = "FIXTURE-ONLY"
  render = -> { VehicleFeed.render(site, code) }
  items = -> { REXML::Document.new(render.call).get_elements("rss/channel/item") }
  get = ->(item, field) { item.elements["g:#{field}"].text }
  original = render.call
  check(original == render.call)
  site.site["vehicleAds"] = { "storeCode" => code }
  site.generate
  check(File.binread(File.join(dir, "vehicle-feed.xml")).force_encoding("UTF-8") == original)
  check(items.call.size == site.active_vehicles.size)
  items.call.zip(site.active_vehicles).each do |item, car|
    html = File.read(File.join(dir, car.fetch("slug"), "index.html"))
    check(get.call(item, "id") == car["vin"] && get.call(item, "vin") == car["vin"] && html.include?(car["vin"]))
    check(get.call(item, "price") == "#{car['price']}.00 USD" && html.include?(site.money(car["price"])))
    check(get.call(item, "mileage") == "#{car['mileage']} miles" && html.include?("#{site.number(car['mileage'])} miles"))
    check(get.call(item, "link_template") == site.canonical_url(car) + "?store={store_code}")
    check(html.include?(%(<link rel="canonical" href="#{site.canonical_url(car)}">)))
    check(get.call(item, "image_link") == site.absolute_image_url(car, 0))
    check(get.call(item, "color") == car["exteriorColor"])
    check(html.include?(%(<strong>#{site.h(car["exteriorColor"])}</strong>)))
    check(html.include?(">Available<"))
  end
  car = site.active_vehicles.first
  added = car.merge("vin" => "5UXCW2C00L9A10001", "description" => "Example & <test>",
                    "price" => 31234, "mileage" => 12001)
  site.active_vehicles.unshift(added)
  check(items.call.size == site.active_vehicles.size)
  item = items.call.first
  check(get.call(item, "description") == "Example & <test>")
  check(get.call(item, "price") == "31234.00 USD" && get.call(item, "mileage") == "12001 miles")
  added["vin"] = car["vin"]
  begin
    render.call
    raise "Duplicate VIN accepted"
  rescue ArgumentError => error
    check(error.message.include?("duplicate VIN"))
  end
  added["vin"] = "5UXCW2C00L9A10001"
  added.delete("exteriorColor")
  begin
    render.call
    raise "Missing color accepted"
  rescue ArgumentError => error
    check(error.message.include?("exteriorColor"))
  end
  site.active_vehicles.shift
  check(render.call == original)
  sold = SiteGenerator.new(output_root: Pathname.new(dir))
  sold.active_vehicles.first["availability"] = "sold"
  check(!VehicleFeed.render(sold, code).include?(sold.active_vehicles.first["vin"]))
  begin
    VehicleFeed.render(site, nil)
    raise "Missing store code accepted"
  rescue ArgumentError => error
    check(error.message.include?("store code"))
  end
end
puts "Vehicle Ads feed tests passed."
