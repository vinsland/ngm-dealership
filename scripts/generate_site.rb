#!/usr/bin/env ruby
# frozen_string_literal: true

require "cgi"
require "erb"
require "fileutils"
require "json"
require "optparse"
require "pathname"
require_relative "tag_manager"
require_relative "vehicle_feed"

Encoding.default_external = Encoding::UTF_8
Encoding.default_internal = Encoding::UTF_8

ROOT = Pathname.new(__dir__).join("..").expand_path

class SiteGenerator
  DOCUMENT_FEE_NOTICE = "Includes $85 dealer document processing fee."
  CASH_PRICE_DISCLOSURE = "Plus applicable government fees and taxes. Financing is optional; finance charges apply only if you choose financing. No dealer document processing fee or other mandatory dealer charge is added to the advertised cash price."

  attr_reader :root, :output_root, :site, :inventory, :active_vehicles

  def initialize(root: ROOT, output_root: ROOT)
    @root = Pathname.new(root)
    @output_root = Pathname.new(output_root)
    @site = JSON.parse(root.join("data/site.json").read)
    @inventory = JSON.parse(root.join("data/inventory.json").read).fetch("vehicles")
    @active_vehicles = inventory.select { |vehicle| vehicle["availability"] == "active" }
                                 .sort_by { |vehicle| [-vehicle.fetch("price"), vehicle.fetch("vin")] }
  end

  def generate
    store_code = site.dig("vehicleAds", "storeCode")
    feed = VehicleFeed.render(self, store_code) unless store_code.nil?
    render_homepage
    inventory.each { |vehicle| render_vehicle(vehicle) }
    render_categories
    render_sitemap
    render("at-home.html.erb", "at-home-test-drive-los-angeles/index.html")
    path = output_root.join("vehicle-feed.xml")
    if feed
      path.write(feed)
    elsif path.exist?
      raise "Vehicle Ads is unconfigured but #{path} exists; remove the stale feed before building"
    end
  end

  def at_home_review?; ENV["NGM_AT_HOME_REVIEW"] == "1"; end
  def at_home_rules; JSON.parse(root.join("data/at-home.json").read); end
  def at_home_path; "/at-home-test-drive-los-angeles/"; end
  def at_home_link(vehicle); "#{at_home_path}?vehicle=#{CGI.escape(vehicle.fetch("id"))}#request"; end

  def h(value); CGI.escapeHTML(value.to_s); end
  def number(value); value.to_i.to_s.reverse.scan(/.{1,3}/).join(",").reverse; end
  def money(value); "$#{number(value)}"; end
  def base_url; site.fetch("baseUrl").sub(%r{/$}, ""); end
  def model_name(vehicle); "#{vehicle.fetch("model")} #{vehicle.fetch("trim")}".strip; end
  def full_name(vehicle); "#{vehicle.fetch("year")} #{vehicle.fetch("make")} #{model_name(vehicle)}"; end
  def short_name(vehicle); "#{vehicle.fetch("year")} #{vehicle.fetch("make")} #{vehicle.fetch("model")}"; end
  def canonical_url(vehicle); "#{base_url}/#{vehicle.fetch("slug")}"; end
  def vehicle_label(vehicle)
    color = vehicle["exteriorColor"].to_s.strip
    identical = inventory.count do |other|
      full_name(other).casecmp?(full_name(vehicle)) &&
        other["exteriorColor"].to_s.strip.casecmp?(color)
    end
    color.empty? || identical > 1 ? "Stock #{vehicle.fetch("stockNumber")}" : color
  end

  def vehicle_seo_title(vehicle); vehicle["availability"] == "sold" ? "#{full_name(vehicle)} Sold | NGM" : "#{full_name(vehicle)} (#{vehicle_label(vehicle)}) for Sale in Los Angeles | NGM"; end
  def vehicle_seo_description(vehicle); vehicle["availability"] == "sold" ? "This #{full_name(vehicle)} has been sold. Browse current pre-owned vehicle inventory from NGM in North Hollywood, Los Angeles." : vehicle.dig("seo", "description"); end
  def vehicle_og_title(vehicle); vehicle["availability"] == "sold" ? "#{full_name(vehicle)} - Sold" : vehicle_seo_title(vehicle); end
  def vehicle_og_description(vehicle); vehicle["availability"] == "sold" ? "This vehicle has been sold. View currently available inventory from NGM." : vehicle.dig("seo", "ogDescription"); end

  def safe_json(value)
    JSON.generate(value)
        .gsub("<", "\\u003c")
        .gsub(">", "\\u003e")
        .gsub("&", "\\u0026")
        .gsub("\u2028", "\\u2028")
        .gsub("\u2029", "\\u2029")
  end

  def image_url(vehicle, index)
    path = "#{vehicle.fetch("imageDirectory")}/#{vehicle.fetch("photographs").fetch(index)}"
    version = vehicle["imageVersion"]
    version ? "#{path}?v=#{version}" : path
  end

  def absolute_image_url(vehicle, index); "#{base_url}/#{image_url(vehicle, index)}"; end

  def display_photo(vehicle, index)
    @image_manifest ||= begin
      path = root.join("data/vehicle-images.json")
      path.file? ? JSON.parse(path.read) : {}
    end
    original = "/#{image_url(vehicle, index)}"
    entry = @image_manifest[original.delete_prefix("/").split("?", 2).first]
    photo = { src: original, alt: vehicle_image_alt(vehicle, index) }
    return photo unless entry
    variants = entry.fetch("variants").sort_by { |width, _| width.to_i }
    photo.merge(src: "/#{variants.first.last}",
                srcset: variants.map { |width, path| "/#{path} #{width}w" }.join(", "),
                width: entry.fetch("width"), height: entry.fetch("height"))
  end

  def display_image(vehicle, index, sizes:, css_class: nil, priority: false)
    photo = display_photo(vehicle, index)
    attributes = photo.merge(class: css_class, sizes: photo[:srcset] && sizes,
                             loading: priority ? nil : "lazy", fetchpriority: priority ? "high" : nil)
    "<img #{attributes.compact.map { |key, value| %(#{key}=\"#{h(value)}\") }.join(" ")}>"
  end

  def vehicle_image_alt(vehicle, index)
    descriptor = vehicle.fetch("photographs").fetch(index).sub(/\A\d+-/, "").sub(/\.jpg\z/i, "").tr("-", " ")
    "#{vehicle.fetch("exteriorColor")} #{full_name(vehicle)} #{descriptor}"
  end

  def item_list_json
    safe_json(
      "@context" => "https://schema.org",
      "@type" => "ItemList",
      "name" => "NGM Used Vehicle Inventory",
      "numberOfItems" => active_vehicles.length,
      "itemListOrder" => "https://schema.org/ItemListOrderDescending",
      "itemListElement" => active_vehicles.each_with_index.map do |vehicle, index|
        { "@type" => "ListItem", "position" => index + 1, "name" => full_name(vehicle), "url" => canonical_url(vehicle) }
      end
    )
  end

  def brand_identity_json
    dealer = site.fetch("dealer")
    address = dealer.fetch("address")
    home = "#{base_url}/"
    dealer_id = "#{home}#dealer"
    identity = { "name" => dealer.fetch("legalName"), "alternateName" => dealer.fetch("name"), "url" => home }
    safe_json("@context" => "https://schema.org", "@graph" => [
      identity.merge("@type" => "WebSite", "@id" => "#{home}#website", "publisher" => { "@id" => dealer_id }),
      identity.merge("@type" => "AutoDealer", "@id" => dealer_id, "telephone" => dealer.fetch("phone"),
        "logo" => base_url + dealer.fetch("logo"), "priceRange" => "$$",
        "address" => { "@type" => "PostalAddress", "streetAddress" => address.fetch("street"),
          "addressLocality" => address.fetch("city"), "addressRegion" => address.fetch("region"),
          "postalCode" => address.fetch("postalCode"), "addressCountry" => address.fetch("country") },
        "areaServed" => ["Los Angeles", "North Hollywood", "San Fernando Valley"])
    ])
  end

  def homepage_cards
    active_vehicles.map do |vehicle|
      <<~HTML.chomp
        <article class="vehicle-card"><a class="vehicle-image-wrap" href="/#{h(vehicle.fetch("slug"))}" data-details="#{h(vehicle.fetch("id"))}">#{display_image(vehicle, 0, sizes: "(max-width: 760px) 95vw, 420px", css_class: "vehicle-image")}<span class="vehicle-badge">#{h(vehicle.fetch("badge"))}</span><span class="photo-count">#{vehicle.fetch("photographs").length} photos</span><span class="vehicle-preview-info"><span class="vehicle-preview-name">#{h(full_name(vehicle))}</span><span class="vehicle-preview-meta">#{number(vehicle.fetch("mileage"))} miles</span><strong class="vehicle-preview-price">#{money(vehicle.fetch("price"))}</strong></span></a><div class="vehicle-body"><div class="vehicle-title-row"><div><h3 class="vehicle-title">#{h(full_name(vehicle))}</h3><p class="vehicle-trim">#{h(vehicle.fetch("configuration"))}</p></div><strong class="vehicle-price">#{money(vehicle.fetch("price"))}</strong></div><div class="vehicle-specs"><div class="spec"><span>Mileage</span><strong>#{number(vehicle.fetch("mileage"))} mi</strong></div><div class="spec"><span>Stock</span><strong>#{h(vehicle.fetch("stockNumber"))}</strong></div><div class="spec"><span>Body</span><strong>#{h(vehicle.fetch("bodyStyle"))}</strong></div></div><div class="card-actions"><a class="button button-ghost" href="/#{h(vehicle.fetch("slug"))}" data-details="#{h(vehicle.fetch("id"))}">View Details</a><button class="button button-primary" type="button" data-inquire="#{h(vehicle.fetch("id"))}">I'm Interested</button></div></div></article>
      HTML
    end.join("\n")
  end

  def javascript_inventory
    payload = active_vehicles.map do |vehicle|
      {
        id: vehicle.fetch("id"), seoPath: vehicle.fetch("slug"), stock: vehicle.fetch("stockNumber"), vin: vehicle.fetch("vin"),
        year: vehicle.fetch("year"), make: vehicle.fetch("make"), model: model_name(vehicle), trim: vehicle.fetch("configuration"),
        baseModel: vehicle.fetch("model"), body: vehicle.fetch("bodyStyle"), price: vehicle.fetch("price"), miles: vehicle.fetch("mileage"),
        drivetrain: vehicle.fetch("drivetrain"), color: vehicle.fetch("exteriorColor"), badge: vehicle.fetch("badge"),
        images: vehicle.fetch("photographs").each_index.map { |index| image_url(vehicle, index) },
        displayPhotos: vehicle.fetch("photographs").each_index.map { |index| display_photo(vehicle, index) },
        description: vehicle.fetch("description"), features: vehicle.fetch("features") + ["Stock #{vehicle.fetch("stockNumber")}"],
        viewEvent: vehicle_view_payload(vehicle)
      }
    end
    safe_json(payload)
  end

  def vehicle_view_payload(vehicle)
    item = {
      item_id: vehicle.fetch("id"), item_name: short_name(vehicle),
      item_brand: vehicle.fetch("make"), item_category: vehicle.fetch("bodyStyle"),
      price: vehicle.fetch("price"), quantity: 1
    }
    trim = vehicle["trim"].to_s.strip
    item[:item_variant] = trim unless trim.empty?
    { event: "view_item", ecommerce: { currency: "USD", value: item[:price], items: [item] } }
  end

  def vehicle_json_ld(vehicle)
    offer = {
      "@type" => "Offer", "price" => vehicle.fetch("price"), "priceCurrency" => "USD",
      "availability" => vehicle["availability"] == "active" ? "https://schema.org/InStock" : "https://schema.org/SoldOut",
      "url" => canonical_url(vehicle), "seller" => { "@id" => "#{base_url}/#dealer" }
    }
    safe_json(
      "@context" => "https://schema.org", "@type" => vehicle_schema_type(vehicle),
      "name" => full_name(vehicle), "url" => canonical_url(vehicle),
      "brand" => { "@type" => "Brand", "name" => vehicle.fetch("make") },
      "image" => vehicle.fetch("photographs").each_index.map { |index| absolute_image_url(vehicle, index) },
      "description" => vehicle.fetch("description"), "sku" => vehicle.fetch("stockNumber"),
      "vehicleIdentificationNumber" => vehicle.fetch("vin"),
      "mileageFromOdometer" => { "@type" => "QuantitativeValue", "value" => vehicle.fetch("mileage"), "unitCode" => "SMI" },
      "vehicleModelDate" => vehicle.fetch("year").to_s, "manufacturer" => { "@type" => "Organization", "name" => vehicle.fetch("make") },
      "model" => model_name(vehicle), "vehicleConfiguration" => vehicle.fetch("configuration"),
      "driveWheelConfiguration" => drive_schema(vehicle.fetch("drivetrain")), "color" => vehicle.fetch("exteriorColor"),
      "itemCondition" => "https://schema.org/#{vehicle.fetch("condition")}", "offers" => offer
    )
  end

  def vehicle_schema_type(vehicle)
    return "Vehicle" unless vehicle["availability"] == "active"

    passenger_body = /\b(?:suv|sedan|coupe|hatchback|wagon|convertible|minivan|crossover)\b/i
    ["Product", vehicle.fetch("bodyStyle").match?(passenger_body) ? "Car" : "Vehicle"]
  end

  def breadcrumb_json_ld(vehicle)
    safe_json(
      "@context" => "https://schema.org", "@type" => "BreadcrumbList",
      "itemListElement" => [
        { "@type" => "ListItem", "position" => 1, "name" => "Home", "item" => "#{base_url}/" },
        { "@type" => "ListItem", "position" => 2, "name" => "Inventory", "item" => "#{base_url}/#inventory" },
        { "@type" => "ListItem", "position" => 3, "name" => full_name(vehicle), "item" => canonical_url(vehicle) }
      ]
    )
  end

  def drive_schema(drivetrain)
    { "AWD" => "https://schema.org/AllWheelDriveConfiguration", "RWD" => "https://schema.org/RearWheelDriveConfiguration", "FWD" => "https://schema.org/FrontWheelDriveConfiguration" }.fetch(drivetrain, drivetrain)
  end

  def model_inventory(model)
    template = root.join("templates/model-inventory.html.erb").read(encoding: "UTF-8")
    ERB.new(template, trim_mode: "-").result(binding)
  end

  def category_card(vehicle, category)
    stock = category[:include_stock] ? " · Stock #{h(vehicle.fetch("stockNumber"))}" : ""
    stock += " · #{h(vehicle.fetch("exteriorColor"))}" if category[:include_color] && !vehicle["exteriorColor"].to_s.empty?
    %(<a class="card" href="/#{h(vehicle.fetch("slug"))}">#{display_image(vehicle, 0, sizes: "(max-width: 760px) 95vw, 380px")}<div class="card-body"><h3>#{h(full_name(vehicle))}</h3><span class="price">#{money(vehicle.fetch("price"))}</span><p class="meta">#{number(vehicle.fetch("mileage"))} miles · #{h(vehicle.fetch("drivetrain"))}#{stock}</p></div></a>)
  end

  def category_json_ld(category)
    category_vehicles = active_vehicles.select { |vehicle| category[:filter].call(vehicle) }
    safe_json(
      "@context" => "https://schema.org", "@graph" => [
          { "@type" => "CollectionPage", "name" => category[:heading], "url" => category[:canonical], "description" => category[:schema_description] }.merge(
            category[:parent] ? { "isPartOf" => { "@id" => "#{base_url}/#website" }, "publisher" => { "@id" => "#{base_url}/#dealer" } } : { "isPartOf" => { "@id" => "#{base_url}/#dealer" } }
          ),
        { "@type" => "ItemList", "numberOfItems" => category_vehicles.length, "itemListElement" => category_vehicles.each_with_index.map { |vehicle, index| { "@type" => "ListItem", "position" => index + 1, "name" => full_name(vehicle), "url" => canonical_url(vehicle) } } },
        { "@type" => "BreadcrumbList", "itemListElement" => ([["Home", "#{base_url}/"]] + Array(category[:parent]).each_slice(2).to_a + [[category[:crumb], category[:canonical]]]).each_with_index.map do |(name, url), index|
          { "@type" => "ListItem", "position" => index + 1, "name" => name, "item" => url }
        end }
      ]
    )
  end

  private

  def render_homepage
    render("index.html.erb", "index.html")
  end

  def render_vehicle(vehicle)
    render("vehicle.html.erb", "#{vehicle.fetch("slug")}index.html", vehicle: vehicle)
  end

  def render_categories
    categories.each_value do |category|
      vehicles = active_vehicles.select { |vehicle| category[:filter].call(vehicle) }
      template = category.fetch(:template, "category.html.erb")
      render(template, "#{category[:path]}index.html", category: category, vehicles: vehicles)
    end
  end

  def render_sitemap
    sitemap_paths = site.fetch("staticSitemapUrls") + active_vehicles.map { |vehicle| vehicle.fetch("slug") }
    sitemap_images = active_vehicles.to_h { |vehicle| [vehicle.fetch("slug"), absolute_image_url(vehicle, 0)] }
    render("sitemap.xml.erb", "sitemap.xml", sitemap_paths: sitemap_paths, sitemap_images: sitemap_images, base_url: base_url)
  end

  def render(template_name, destination, locals = {})
    locals.each { |name, value| define_singleton_method(name) { value } }
    template = root.join("templates", template_name).read(encoding: "UTF-8")
    output = ERB.new(template, trim_mode: "-").result(binding)
    output = TagManager.install(output) if File.extname(destination) == ".html" && template_name != "at-home.html.erb"
    destination_path = output_root.join(destination)
    FileUtils.mkdir_p(destination_path.dirname)
    destination_path.write(output, encoding: "UTF-8")
  end

  # Keep model links on real listings until dedicated model pages are approved.
  def bmw_model_links(model)
    matches = active_vehicles.select do |v|
      v.fetch("make").strip.casecmp?("BMW") && v.fetch("model").strip.casecmp?(model)
    end
    return "" if matches.empty?

    links = matches.map do |v|
      label = "#{full_name(v)} · #{v.fetch("exteriorColor")} · #{number(v.fetch("mileage"))} miles"
      %(<a href="/#{h(v.fetch("slug"))}">#{h(label)}</a>)
    end
    %(<p>#{links.join("<br>")}</p>)
  end

  def categories
    primary = active_vehicles.first
    image = primary ? absolute_image_url(primary, 0) : "#{base_url}/assets/bmw-330i.png"
    bmw_filter = ->(vehicle) { vehicle.fetch("make").strip.casecmp?("BMW") }
    featured_bmw = active_vehicles.find(&bmw_filter)
    suv_filter = ->(vehicle) { vehicle["bodyStyle"] == "SUV" }
    featured_suv = active_vehicles.find(&suv_filter)
    dealer = site.fetch("dealer")
    model_filter = ->(model) { ->(vehicle) { bmw_filter.call(vehicle) && vehicle.fetch("model").strip.casecmp?(model) } }
    {
      cars: {
        path: "used-cars-los-angeles/", title: "Used Cars for Sale in Los Angeles | New Generation Motors",
        description: "Compare used cars for sale in Los Angeles by cash price and mileage. Check ownership history and condition, then request a test drive at NGM in North Hollywood.",
        canonical: "#{base_url}/used-cars-los-angeles/", og_description: "Browse current pre-owned vehicles from NGM in North Hollywood.", og_image: image,
        crumb: "Used Cars in Los Angeles", eyebrow: "North Hollywood used car dealer", heading: "Used Cars for Sale in Los Angeles",
        lead: "Start with your cash budget. At New Generation Motors, an independent dealership in North Hollywood, you can compare mileage and price before deciding which car to drive.",
        secondary_href: "/financing.html", secondary_text: "Apply for Financing",
        primary_href: "#current-car-inventory", primary_text: "Compare Cars", inventory_id: "current-car-inventory",
        inventory_heading: "Current inventory", inventory_copy: "Open a listing to check its cash price, photos and vehicle history highlights.", include_stock: false,
        empty_copy: "No used cars are currently available.",
        schema_description: "Compare used cars by cash price, mileage and ownership history at NGM in Los Angeles.",
        supporting_html: <<~HTML,
          <div><h2>Set a budget before you visit</h2><p>Use the <a href="/#inventory">maximum price filter</a> to narrow your choices. The advertised cash price includes the $85 dealer document processing fee. Allow for applicable government fees and taxes, and ask for a written total before you decide.</p></div>
          <div><h2>Check condition and ownership</h2><p>Compare reported owners and accidents with the mileage and service records available for each car. A history report cannot show you how the brakes feel or whether the tires wear evenly. <a href="/#contact">Request a test drive</a> with the stock number, or narrow your search to <a href="/used-suvs-los-angeles/">SUVs</a> or <a href="/used-bmw-los-angeles/">BMWs</a>.</p></div>
        HTML
        footer: "NGM · Used vehicles in North Hollywood and Los Angeles · (818) 423-3683", filter: ->(_vehicle) { true }
      },
      suvs: {
        path: "used-suvs-los-angeles/", title: "Used SUVs for Sale in Los Angeles | NGM",
        description: "Shop used SUVs for sale in Los Angeles, including luxury SUVs. Compare seating, third-row access and cargo space, then request a test drive at NGM.",
        canonical: "#{base_url}/used-suvs-los-angeles/", og_description: "Explore current used SUVs at NGM in North Hollywood.", og_image: featured_suv && absolute_image_url(featured_suv, 0),
        crumb: "Used SUVs in Los Angeles", eyebrow: "North Hollywood SUV inventory", heading: "Used SUVs for Sale in Los Angeles",
        lead: "How many people ride with you, and what needs to fit behind them? Compare used luxury SUVs and other SUVs by the space you need with the seats up.",
        secondary_href: "tel:+18184233683", secondary_text: "Call (818) 423-3683",
        primary_href: "#current-suv-inventory", primary_text: "Browse SUVs", inventory_id: "current-suv-inventory",
        inventory_heading: "Available used SUVs", inventory_copy: "Open a listing for photos, drivetrain and equipment. Use the stock number to confirm the seating layout before your visit.", include_stock: true,
        empty_copy: "No SUVs are currently available.",
        schema_description: "Compare used SUVs in Los Angeles by passenger needs, cargo space and equipment at NGM.",
        supporting_html: <<~HTML,
          <div><h2>Compact or full-size?</h2><p>The five-seat 2020 BMW X3 sDrive30i has 28.7 cubic feet of cargo room with both rows up. The full-size 2020 BMW X7 xDrive40i has three rows and seats up to seven, or six with second-row captain’s chairs. Check the specific vehicle before counting on a seventh seat.</p></div>
          <div><h2>Will your gear fit?</h2><p>Bring your stroller or measure your largest suitcase. Try loading it with every passenger seat you need upright, then check the liftgate clearance. For tight parking, measure your garage opening with room for mirrors and doors. <a href="/used-bmw-los-angeles/">Compare BMW models</a> or <a href="/#contact">request an SUV test drive</a>.</p><p><a href="/used-bmw-x7-los-angeles/">Explore the three-row BMW X7</a> or <a href="/used-bmw-x3-los-angeles/">browse the compact BMW X3</a>.</p><p><a href="/used-cars-los-angeles/">Browse all used cars</a>.</p></div>
        HTML
        footer: "NGM · Used SUVs in North Hollywood and Los Angeles · (818) 423-3683", filter: suv_filter
      },
      bmw: {
        path: "used-bmw-los-angeles/", title: "Used BMW for Sale in Los Angeles | New Generation Motors",
        heading: "Used BMW for Sale in Los Angeles",
        description: "Compare pre-owned BMW X7 and X3 models at New Generation Motors, an independent North Hollywood dealer. See current BMW prices and request a test drive.",
        canonical: "#{base_url}/used-bmw-los-angeles/", crumb: "Used BMWs",
        og_description: "Compare pre-owned BMWs at New Generation Motors in North Hollywood.",
        og_image: featured_bmw && absolute_image_url(featured_bmw, 0),
        eyebrow: "Independent dealership in North Hollywood",
        lead: "New Generation Motors is an independent used car dealership in North Hollywood focused on pre-owned BMWs. Compare the X7 and X3 below, then open a listing to request a test drive.",
        primary_href: "#current-bmw-inventory", primary_text: "Browse BMW Inventory",
        secondary_href: "tel:+18184233683", secondary_text: "Call (818) 423-3683",
        inventory_id: "current-bmw-inventory", inventory_heading: "Current BMW inventory",
        inventory_copy: "Check the color, mileage and drivetrain to tell similar BMWs apart. Select a vehicle for its full photo gallery and cash price.",
        empty_copy: "No BMWs are currently available. Browse all inventory or contact us about upcoming stock.",
        include_stock: false, include_color: true,
        schema_description: "Pre-owned BMW inventory, model comparisons and ownership considerations at New Generation Motors in North Hollywood.",
        supporting_html: <<~HTML,
          <div id="bmw-x7"><h2>BMW X7 xDrive40i</h2><p>Choose the X7 if you need a third row. The 2020 xDrive40i uses all-wheel drive. <a href="/used-bmw-x7-los-angeles/">Check current X7 inventory and cash prices</a>.</p>#{bmw_model_links("X7")}</div>
          <div id="bmw-x3"><h2>BMW X3 sDrive30i</h2><p>The smaller X3 suits a two-row commute. The 2020 sDrive30i is rear-wheel drive, unlike the X7 xDrive40i. <a href="/used-bmw-x3-los-angeles/">Explore used BMW X3 inventory and buying tips</a>.</p>#{bmw_model_links("X3")}</div>
          <div><h2>Test drive a BMW in North Hollywood</h2><p><a href="/#contact">Request a dealership test drive</a> and confirm availability before visiting #{h(dealer.fetch("address").fetch("street"))}, North Hollywood. You can also <a href="/financing.html">explore financing</a>, <a href="/used-cars-los-angeles/">compare cash prices</a> or <a href="/used-suvs-los-angeles/">check SUV seating and cargo space</a>.</p></div>
        HTML
        footer: "NGM · North Hollywood, Los Angeles · (818) 423-3683", filter: bmw_filter
      },
      x7: {
        path: "used-bmw-x7-los-angeles/", template: "bmw-x7.html.erb",
        title: "Used BMW X7 for Sale in Los Angeles | NGM",
        heading: "Used BMW X7 for Sale in Los Angeles",
        description: "Shop pre-owned BMW X7 SUVs at New Generation Motors in North Hollywood, Los Angeles. Compare available vehicles and schedule a test drive.",
        schema_description: "Current BMW X7 inventory and used X7 buying guidance from New Generation Motors.",
        canonical: "#{base_url}/used-bmw-x7-los-angeles/",
        parent: ["Used BMWs", "#{base_url}/used-bmw-los-angeles/"], crumb: "BMW X7",
        include_color: true, filter: model_filter.call("X7")
      },
      x3: {
        path: "used-bmw-x3-los-angeles/", template: "bmw-x3.html.erb",
        title: "Used BMW X3 for Sale in Los Angeles | NGM",
        heading: "Used BMW X3 for Sale in Los Angeles",
        description: "Explore pre-owned BMW X3 SUVs at New Generation Motors in North Hollywood, Los Angeles. View available vehicles and schedule a test drive.",
        schema_description: "Current BMW X3 inventory and used X3 buying guidance from New Generation Motors.",
        canonical: "#{base_url}/used-bmw-x3-los-angeles/",
        parent: ["Used BMWs", "#{base_url}/used-bmw-los-angeles/"], crumb: "BMW X3",
        include_color: true, filter: model_filter.call("X3")
      }
    }
  end
end

if $PROGRAM_NAME == __FILE__
  options = { output: ROOT }
  OptionParser.new do |parser|
    parser.banner = "Usage: ruby scripts/generate_site.rb [--output PATH]"
    parser.on("--output PATH", "Write generated files under PATH") { |path| options[:output] = Pathname.new(path).expand_path }
  end.parse!

  SiteGenerator.new(output_root: options[:output]).generate
  puts "Generated site files in #{options[:output]}"
end
