# frozen_string_literal: true

require "rexml/document"

module VehicleFeed
  NS = "http://base.google.com/ns/1.0"

  def self.render(generator, store_code)
    unless store_code.is_a?(String) && store_code.match?(/\A[^\s[:cntrl:]]{1,64}\z/)
      raise ArgumentError, "Vehicle Ads requires the verified North Hollywood store code (1-64 characters)"
    end
    doc = REXML::Document.new
    doc << REXML::XMLDecl.new("1.0", "UTF-8")
    channel = doc.add_element("rss", "version" => "2.0", "xmlns:g" => NS).add_element("channel")
    channel.add_element("title").text = "New Generation Motors vehicle inventory"
    channel.add_element("link").text = generator.base_url + "/"
    channel.add_element("description").text = "Available pre-owned inventory in North Hollywood, California"
    seen = {}
    generator.active_vehicles.each do |vehicle|
      next unless vehicle["availability"] == "active"
      vin = vehicle["vin"]
      required = %w[make model exteriorColor slug]
      missing = required.reject { |key| vehicle[key].is_a?(String) && !vehicle[key].strip.empty? }
      missing << "vin" unless vin.is_a?(String) && vin.match?(/\A[A-HJ-NPR-Z0-9]{17}\z/)
      missing << "year" unless vehicle["year"].is_a?(Integer) && vehicle["year"].between?(1886, 9999)
      missing << "mileage" unless vehicle["mileage"].is_a?(Integer) && vehicle["mileage"] >= 0
      missing << "price" unless vehicle["price"].is_a?(Integer) && vehicle["price"] > 0
      missing << "condition (UsedCondition required)" unless vehicle["condition"] == "UsedCondition"
      missing << "photographs" unless vehicle["photographs"].is_a?(Array) && !vehicle["photographs"].empty?
      raise ArgumentError, "Vehicle Ads #{vin || vehicle['id']}: invalid or missing #{missing.join(', ')}" unless missing.empty?
      raise ArgumentError, "Vehicle Ads duplicate VIN: #{vin}" if seen[vin]

      seen[vin] = true
      item = channel.add_element("item")
      {
        "id" => vin, "vin" => vin, "brand" => vehicle["make"], "model" => vehicle["model"],
        "trim" => vehicle["trim"], "year" => vehicle["year"], "condition" => "used",
        "color" => vehicle["exteriorColor"], "mileage" => "#{vehicle['mileage']} miles",
        "price" => "#{vehicle['price']}.00 USD", "google_product_category" => "916",
        "link_template" => "#{generator.canonical_url(vehicle)}?store={store_code}",
        "description" => vehicle["description"],
        "body_style" => vehicle["bodyStyle"].to_s.downcase == "suv" ? "suv" : nil
      }.each { |name, value| item.add_element("g:#{name}").text = value.to_s unless value.to_s.strip.empty? }
      photos = vehicle.fetch("photographs")
      jpeg = /\.jpe?g\z/i
      raise ArgumentError, "Vehicle Ads #{vin}: lead image must be JPEG" unless photos.first.match?(jpeg)

      photos.each_index.select { |index| photos[index].match?(jpeg) }.first(11).each do |index|
        item.add_element(index.zero? ? "g:image_link" : "g:additional_image_link").text = generator.absolute_image_url(vehicle, index)
      end
      fulfillment = item.add_element("g:vehicle_fulfillment")
      fulfillment.add_element("g:option").text = "in_store"
      fulfillment.add_element("g:store_code").text = store_code
    end
    output = String.new
    doc.write(output)
    output + "\n"
  end
end
