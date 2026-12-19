# frozen_string_literal: true

require "tmpdir"
require "webrick"
require_relative "generate_site"
require_relative "at_home_review"

ENV["NGM_AT_HOME_REVIEW"] = "1"
Dir.mktmpdir("ngm-at-home-review") do |dir|
  output = Pathname.new(dir)
  %w[assets local.css financing.html inventory/vehicle.css used-hybrid-cars-los-angeles].each do |path|
    FileUtils.mkdir_p(output.join(path).dirname)
    FileUtils.cp_r(ROOT.join(path), output.join(path))
  end
  SiteGenerator.new(output_root: output).generate
  FileUtils.cp(ROOT.join("scripts/at_home_review_client.js"), output.join("review-client.js"))
  service = AtHomeReview.new(ROOT)
  port = Integer(ENV.fetch("PORT", "4180"))
  origin = "http://127.0.0.1:#{port}"
  server = WEBrick::HTTPServer.new(BindAddress: "127.0.0.1", Port: port, DocumentRoot: dir, AccessLog: [],
    RequestCallback: ->(_req, res) {
      res["X-Robots-Tag"] = "noindex, nofollow"
      res["Cache-Control"] = "no-store"
      res["Content-Security-Policy"] = "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; frame-src 'none'; form-action 'none'; base-uri 'none'"
    })
  mutex = Mutex.new
  %w[check submit].each do |action|
    server.mount_proc("/review-api/#{action}") do |req, res|
      res["Content-Type"] = "application/json"
      begin
        raise ArgumentError, "Invalid review request." unless req.request_method == "POST" && req["Origin"] == origin && req["Content-Type"] == "application/json" && req.body.to_s.bytesize.between?(1, 8192)
        input = JSON.parse(req.body)
        raise ArgumentError, "Invalid review fields." unless input.is_a?(Hash) && input.values.all? { |v| v.is_a?(String) && v.bytesize <= 1500 }
        res.body = JSON.generate(mutex.synchronize { service.public_send(action, input) })
      rescue ArgumentError, JSON::ParserError => e
        res.status = 422
        res.body = JSON.generate(error: e.is_a?(JSON::ParserError) ? "Invalid JSON." : e.message)
      end
    end
  end
  trap("INT") { server.shutdown }
  puts "Local simulated review: #{origin}/at-home-test-drive-los-angeles/"
  server.start
end
