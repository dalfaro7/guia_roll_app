require "net/http"

module ReservasArc
  class KnowledgeWebPage
    class Error < StandardError; end

    def self.uri!(url)
      uri = URI.parse(url.to_s)
      unless uri.is_a?(URI::HTTPS) && %w[arenalrafting.com www.arenalrafting.com].include?(uri.host) &&
          uri.port == 443 && uri.userinfo.nil? && uri.query.nil? && uri.fragment.nil?
        raise Error, "La URL debe pertenecer al sitio oficial."
      end
      uri
    rescue URI::InvalidURIError
      raise Error, "La URL no es válida."
    end

    def fetch(url)
      uri = self.class.uri!(url)
      document = Nokogiri::HTML5(read_html(uri))
      wordpress_id = document.at_css("body")&.[]("class").to_s[/\b(?:page-id-|postid-)(\d+)\b/, 1]
      main = document.at_css("#page > [data-elementor-id='#{wordpress_id}']") ||
        document.css("#page > .elementor").find { |container| container.at_css("h1") } ||
        document.at_css(".entry-content, main, [role='main'], [data-elementor-type='wp-page'], [data-elementor-type='wp-post'], article")
      raise Error, "La página no contiene un área de contenido identificable." unless main

      main.css("script, style, noscript, header, footer, nav, form, aside, iframe, [aria-hidden='true']").remove
      blocks = main.css("h1, h2, h3, h4, h5, h6, p, li, tr, dt, dd, summary").filter_map do |node|
        next if node.ancestors.any? { |parent| %w[li tr dd].include?(parent.name) }
        text = node.name == "tr" ? node.css("th, td").map { |cell| cell.text.squish }.join(" | ") : node.text.squish
        text.presence
      end
      content = blocks.uniq.join("\n").strip
      raise Error, "La página no devolvió contenido suficiente para revisar." if content.length < 80
      raise Error, "La página es demasiado extensa para esta importación." if content.length > 60_000

      content
    rescue IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError, Net::HTTPBadResponse
      raise Error, "No fue posible leer la página oficial."
    end

    private

    def read_html(uri, remaining_redirects = 3)
      buffer = "".b
      redirect = nil
      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 4, read_timeout: 9,
        max_retries: 0) do |http|
        http.request(Net::HTTP::Get.new(uri, "User-Agent" => "ReservasARC Knowledge Base",
          "Accept" => "text/html")) do |response|
          if response.is_a?(Net::HTTPRedirection) && remaining_redirects.positive? && response["Location"].present?
            redirect = self.class.uri!(URI.join(uri, response["Location"]).to_s)
            next
          end
          unless response.is_a?(Net::HTTPOK) && response["Content-Type"].to_s.match?(/\Atext\/html\b/i)
            raise Error, "La dirección no devolvió una página HTML."
          end
          response.read_body do |chunk|
            buffer << chunk
            raise Error, "La página supera el tamaño de importación." if buffer.bytesize > 2.megabytes
          end
        end
      end
      redirect ? read_html(redirect, remaining_redirects - 1) : buffer
    rescue URI::Error
      raise Error, "La redirección de la página no es válida."
    end
  end
end
