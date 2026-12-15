# frozen_string_literal: true

module TagManager
  HEAD = <<~HTML.chomp
    <!-- Google Tag Manager -->
    <script>(function(w,d,s,l,i){w[l]=w[l]||[];w[l].push({'gtm.start':
    new Date().getTime(),event:'gtm.js'});var f=d.getElementsByTagName(s)[0],
    j=d.createElement(s),dl=l!='dataLayer'?'&l='+l:'';j.async=true;j.src=
    'https://www.googletagmanager.com/gtm.js?id='+i+dl;f.parentNode.insertBefore(j,f);
    })(window,document,'script','dataLayer','GTM-TDQR5HHW');</script>
    <!-- End Google Tag Manager -->
  HTML
  BODY = <<~HTML.chomp
    <!-- Google Tag Manager (noscript) -->
    <noscript><iframe src="https://www.googletagmanager.com/ns.html?id=GTM-TDQR5HHW"
    height="0" width="0" style="display:none;visibility:hidden"></iframe></noscript>
    <!-- End Google Tag Manager (noscript) -->
  HTML

  def self.install(html)
    html.sub(/<head\b[^>]*>/i) { |tag| "#{tag}\n#{HEAD}" }
        .sub(/<body\b[^>]*>/i) { |tag| "#{tag}\n#{BODY}" }
  end
end
