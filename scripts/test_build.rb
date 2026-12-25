#!/usr/bin/env ruby
# frozen_string_literal: true

require "digest"
require "fileutils"
require "json"
require "pathname"
require "tmpdir"
require_relative "generate_site"

SOURCE_ROOT = Pathname.new(__dir__).join("..").expand_path

def assert(condition, message)
  raise "Build test failed: #{message}" unless condition
end

def write_inventory(path, inventory)
  path.write(JSON.pretty_generate(inventory) + "\n")
end

def generate(source, output)
  FileUtils.rm_rf(output)
  FileUtils.mkdir_p(output)
  SiteGenerator.new(root: source, output_root: output).generate
end

Dir.mktmpdir("ngm-lifecycle-source") do |source_dir|
  source = Pathname.new(source_dir)
  FileUtils.cp_r(SOURCE_ROOT.join("data"), source.join("data"))
  FileUtils.cp_r(SOURCE_ROOT.join("templates"), source.join("templates"))

  inventory_path = source.join("data/inventory.json")
  inventory = JSON.parse(inventory_path.read)
  original = Marshal.load(Marshal.dump(inventory))

  Dir.mktmpdir("ngm-lifecycle-output") do |output_dir|
    output = Pathname.new(output_dir)

    # Add two same-model vehicles with different VIN-based URLs.
    first_new = Marshal.load(Marshal.dump(inventory.fetch("vehicles").first))
    first_new.merge!("vin" => "5UXCW2C00L9A10001", "stockNumber" => "FIXTURE1", "id" => "fixture-x7-1", "slugPolicy" => "vin", "slug" => "inventory/2020-bmw-x7-xdrive40i-l9a10001/", "price" => 32001)
    second_new = Marshal.load(Marshal.dump(first_new))
    second_new.merge!("vin" => "5UXCW2C00L9A10002", "stockNumber" => "FIXTURE2", "id" => "fixture-x7-2", "slug" => "inventory/2020-bmw-x7-xdrive40i-l9a10002/", "price" => 32002)
    non_bmw = second_new.merge("make" => "Audi", "vin" => "5UXCW2C00L9A10003", "stockNumber" => "FIXTURE3", "id" => "fixture-audi", "slug" => "inventory/fixture-audi/")
    inventory["vehicles"].concat([first_new, second_new])
    inventory["vehicles"] << non_bmw
    write_inventory(inventory_path, inventory)
    generate(source, output)
    homepage = output.join("index.html").read
    assert(homepage.scan(/<title\b[^>]*>/i).size == 1, "homepage must have exactly one title")
    sitemap = output.join("sitemap.xml").read
    homepage_vehicles = JSON.parse(homepage[/const vehicles = (.+);$/, 1]).to_h { |entry| [entry.fetch("id"), entry] }
    inventory.fetch("vehicles").each do |vehicle|
      page = output.join(vehicle.fetch("slug"), "index.html").read
      events = page.scan(/window\.dataLayer\.push\((\{"event":"view_item",[^\n]+\})\);/).flatten
      assert(events.size == 1, "active VDP must emit exactly one view_item")
      head, body = page.split("</head>", 2)
      assert(!head.include?('class="actions"') && body.include?("Request a Test Drive"), "active VDP CTA outside body")
      assert(homepage_vehicles.fetch(vehicle.fetch("id")).fetch("viewEvent") == JSON.parse(events.first), "modal and VDP analytics differ")
      item = {
        "item_id" => vehicle.fetch("id"),
        "item_name" => vehicle.values_at("year", "make", "model").join(" "),
        "item_brand" => vehicle.fetch("make"),
        "item_category" => vehicle.fetch("bodyStyle"),
        "price" => vehicle.fetch("price"), "quantity" => 1
      }
      trim = vehicle["trim"].to_s.strip
      item["item_variant"] = trim unless trim.empty?
      assert(JSON.parse(events.first) == {
        "event" => "view_item", "ecommerce" => { "currency" => "USD", "value" => item["price"], "items" => [item] }
      }, "view_item does not match inventory")
      assert(page.include?("push({ ecommerce: null });\n    window.dataLayer.push(#{events.first}"), "ecommerce was not cleared")
    end
    %w[used-cars-los-angeles/index.html used-suvs-los-angeles/index.html].each do |path|
      assert(!output.join(path).read.include?('"view_item"'), "non-VDP emits view_item: #{path}")
    end
    [first_new, second_new].each do |vehicle|
      assert(output.join(vehicle["slug"], "index.html").file?, "new VDP was not generated")
      assert(homepage.include?(vehicle["vin"]), "new vehicle missing from homepage data")
      assert(sitemap.include?(vehicle["slug"]), "new active vehicle missing from sitemap")
    end
    assert(first_new["slug"] != second_new["slug"], "identical models collided on URL")
    bmw_path = "used-bmw-los-angeles/index.html"
    bmw = output.join(bmw_path).read
    assert(bmw.include?(first_new["slug"]) && !bmw.include?(non_bmw["slug"]), "BMW filter does not match active make")
    assert(sitemap.include?("/used-bmw-los-angeles/"), "BMW category missing from sitemap")

    # Update all content types and photograph ordering.
    updated = inventory.fetch("vehicles").find { |vehicle| vehicle["vin"] == original.fetch("vehicles").first["vin"] }
    old_cover = updated["photographs"].first
    new_cover = updated["photographs"][1]
    updated["price"] = 30_123
    updated["mileage"] = 72_456
    updated["description"] = "Verified fixture description <script>alert('x')</script>"
    updated["features"] = ["Fixture equipment"]
    updated["photographs"] = [new_cover, old_cover] + updated["photographs"][2..]
    write_inventory(inventory_path, inventory)
    generate(source, output)
    homepage = output.join("index.html").read
    vdp = output.join(updated["slug"], "index.html").read
    category = output.join("used-suvs-los-angeles/index.html").read
    assert(homepage.include?("$30,123") && category.include?("$30,123") && vdp.include?("$30,123"), "price did not propagate")
    assert(output.join(bmw_path).read.include?("$30,123") && output.join(bmw_path).read.include?("72,456"), "BMW inventory updates did not propagate")
    assert(homepage.include?("72,456") && category.include?("72,456") && vdp.include?("72,456"), "mileage did not propagate")
    assert(vdp.include?("Fixture equipment"), "equipment did not propagate")
    assert(vdp.include?("&lt;script&gt;") && !vdp.include?("<script>alert"), "VDP content was not escaped")
    assert(homepage.include?("\\u003cscript\\u003e") && vdp.include?("\\u003c/script\\u003e"), "embedded JSON was not safely encoded")
    assert(vdp.index(new_cover) < vdp.index(old_cover), "photograph order did not propagate")
    assert(homepage.include?(new_cover), "new cover photograph did not propagate")

    # Sold state and restoration.
    sold = updated
    sold["availability"] = "sold"
    sold["soldDate"] = "2026-12-14"
    write_inventory(inventory_path, inventory)
    generate(source, output)

    homepage = output.join("index.html").read
    sitemap = output.join("sitemap.xml").read
    vdp = output.join(sold.fetch("slug"), "index.html").read

    assert(!homepage.include?(sold.fetch("vin")), "sold VIN remains in homepage inventory")
    assert(!sitemap.include?(sold.fetch("slug")), "sold URL remains in sitemap")
    assert(!sitemap.scan(%r{<url>.*?</url>}m).any? { |entry| entry.include?(sold.fetch("slug")) }, "sold vehicle has a sitemap image entry")
    assert(!vdp.include?('"@type":["Product","Car"]'), "sold VDP is marked up as an active Product")
    assert(vdp.include?("Sold"), "sold status is not visible on retained VDP")
    assert(vdp.include?("https://schema.org/SoldOut"), "sold structured availability is missing")
    assert(!vdp.include?('"view_item"'), "sold VDP emits view_item")
    assert(!vdp.include?("Ask About This Vehicle"), "sold VDP retains vehicle purchase CTA")
    assert(!vdp.include?("mobile-call"), "sold VDP retains sticky vehicle call CTA")
    assert(vdp.include?("View Available Inventory"), "sold VDP does not link to active inventory")
    assert(vdp.include?("</head>\n<body>") && vdp.include?("</body>") && !vdp.include?("Request a Test Drive"), "sold VDP has invalid document or active CTA")
    assert(!output.join(bmw_path).read.include?(sold["slug"]), "sold BMW remains in category")
    Dir.mktmpdir do |fixture_dir|
      fixture_output = Pathname.new(fixture_dir)
      begin
        ENV["NGM_AT_HOME_REVIEW"] = "1"
        generate(source, fixture_output)
        review = fixture_output.join(first_new["slug"], "index.html").read
        head, body = review.split("</head>", 2)
        assert(!head.include?("Test Drive at Home") && body.include?("Test Drive at Home") && head.include?('"view_item"'), "review CTA displaced head or analytics")
      ensure
        ENV.delete("NGM_AT_HOME_REVIEW")
      end
      empty = Marshal.load(Marshal.dump(inventory))
      empty["vehicles"].each { |v| v["availability"] = "sold" if v["make"].casecmp?("BMW") }
      write_inventory(inventory_path, empty)
      generate(source, fixture_output)
      page = fixture_output.join(bmw_path).read
      graph = JSON.parse(page[/<script type="application\/ld\+json">(.*?)<\/script>/m, 1]).fetch("@graph")
      assert(page.include?("No BMWs are currently available") && !page.include?('class="card"'), "BMW empty state unavailable")
      assert(graph.find { |node| node["@type"] == "ItemList" }.fetch("itemListElement").empty?, "empty BMW schema advertises stock")
    end

    Dir.mktmpdir("ngm-x7-lifecycle") do |x7_output|
      candidate = Marshal.load(Marshal.dump(original))
      matches = candidate.fetch("vehicles").select { |v| v["make"] == "BMW" && v["model"] == "X7" }
      [2, 1, 0].each do |count|
        matches.each_with_index do |v, i|
          v["availability"] = i < count ? "active" : "sold"
          v["soldDate"] = i < count ? nil : "2026-12-24"
        end
        write_inventory(inventory_path, candidate)
        generate(source, Pathname.new(x7_output))
        x7 = Pathname.new(x7_output).join("used-bmw-x7-los-angeles/index.html").read
        graph = JSON.parse(x7[/<script type="application\/ld\+json">(.*?)<\/script>/m, 1]).fetch("@graph")
        list = graph.find { |entry| entry["@type"] == "ItemList" }
        assert(list.fetch("numberOfItems") == count && x7.scan('class="card"').length == count, "X7 stock mismatch")
        matches.drop(count).each { |v| assert(!x7.include?(v.fetch("slug")), "sold X7 remains on model page") }
        assert(x7.include?("Compare Our Pre-Owned BMW X7 Models") == (count > 1), "X7 comparison state mismatch")
        assert(x7.include?("No BMW X7 vehicles are currently available.") == count.zero?, "X7 empty state mismatch")
      end
    end

    Dir.mktmpdir("ngm-x3-lifecycle") do |dir|
      fixture = Marshal.load(Marshal.dump(original))
      first = fixture.fetch("vehicles").find { |v| v["make"] == "BMW" && v["model"] == "X3" }
      second = first.merge("vin" => "5UXTY3C07L9A10004", "id" => "fixture-x3", "stockNumber" => "FIXTUREX3", "slug" => "inventory/fixture-x3/")
      fixture.fetch("vehicles") << second
      [2, 1, 0].each do |count|
        [first, second].each_with_index do |v, i|
          v["availability"] = i < count ? "active" : "sold"
          v["soldDate"] = i < count ? nil : "2026-12-24"
        end
        write_inventory(inventory_path, fixture)
        generate(source, Pathname.new(dir))
        x3 = Pathname.new(dir).join("used-bmw-x3-los-angeles/index.html").read
        graph = JSON.parse(x3[/<script type="application\/ld\+json">(.*?)<\/script>/m, 1]).fetch("@graph")
        list = graph.find { |entry| entry["@type"] == "ItemList" }
        expected = [first, second].first(count).sort_by { |v| [-v["price"], v["vin"]] }.map { |v| "https://ngm.fndmycar.com/#{v.fetch("slug")}" }
        assert(list.fetch("itemListElement").map { |item| item.fetch("url") } == expected, "X3 ItemList includes wrong inventory")
        assert(x3.scan('class="card"').length == count, "X3 card count mismatch")
        [first, second].drop(count).each { |v| assert(!x3.include?(v.fetch("slug")), "sold X3 remains on model page") }
        assert(x3.include?("Compare Our Pre-Owned BMW X3 Models") == (count > 1), "X3 comparison state mismatch")
        assert(x3.include?("No BMW X3 vehicles are currently available.") == count.zero?, "X3 empty state mismatch")
      end
    end

    sold["availability"] = "active"
    sold["soldDate"] = nil
    write_inventory(inventory_path, inventory)
    generate(source, output)
    assert(output.join("index.html").read.include?(sold["vin"]), "restored vehicle missing from homepage")
    assert(output.join("sitemap.xml").read.include?(sold["slug"]), "restored vehicle missing from sitemap")
    assert(output.join(sold["slug"], "index.html").read.include?("https://schema.org/InStock"), "restored structured status is not active")

    # Repeated builds must produce identical bytes.
    first_hashes = Dir.glob("**/*", base: output).select { |path| File.file?(output.join(path)) }.sort.to_h { |path| [path, Digest::SHA256.file(output.join(path)).hexdigest] }
    generate(source, output)
    second_hashes = Dir.glob("**/*", base: output).select { |path| File.file?(output.join(path)) }.sort.to_h { |path| [path, Digest::SHA256.file(output.join(path)).hexdigest] }
    assert(first_hashes == second_hashes, "repeated lifecycle build was not deterministic")
  end
end

puts "Build lifecycle tests passed."
