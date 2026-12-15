# frozen_string_literal: true

require_relative "tag_manager"

Dir.chdir(File.expand_path("..", __dir__)) do
  pages = Dir.glob("**/*.html").reject { |path| path.start_with?("docs/") }
  abort "No public HTML pages found" if pages.empty?
  pages.each do |path|
    html = File.read(path, encoding: "UTF-8")
    unless html.match?(/<head\b[^>]*>\s*#{Regexp.escape(TagManager::HEAD)}/i) &&
           html.match?(/<body\b[^>]*>\s*#{Regexp.escape(TagManager::BODY)}/i) &&
           html.scan(/googletagmanager\.com\/(?:gtm\.js|ns\.html)/).size == 2 &&
           html.scan(/GTM-TDQR5HHW/).size == 2 &&
           !html.match?(/clarity\.ms|googletagmanager\.com\/gtag\/js|google-analytics\.com/i)
      abort "Incorrect or duplicate analytics installation: #{path}"
    end
  end
  puts "Verified exactly one GTM installation on each of #{pages.size} public HTML pages."
end
