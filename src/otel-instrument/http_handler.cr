require "http/server/handler"
require "opentelemetry-sdk"

module OTel
  # `HTTP::Handler` qui enveloppe chaque requête dans un span racine.
  #
  # À placer en tête de la chaîne de handlers pour qu'il soit le parent de tout
  # ce que produit le traitement de la requête (controller, requêtes SQL, …).
  #
  # ```
  # ActionController::Server.before(OTel::HTTPHandler.new)
  # # ou, pour un nom de span à faible cardinalité fourni par l'appelant :
  # ActionController::Server.before(OTel::HTTPHandler.new { |req| "#{req.method} #{req.path}" })
  # ```
  #
  # Le nom du span peut être affiné plus tard (une fois la route connue) en
  # renommant le span courant, p. ex. dans un `before_action` :
  # `OpenTelemetry.current_span.try &.name = "Teams#show"`.
  class HTTPHandler
    include HTTP::Handler

    alias Namer = HTTP::Request -> String

    @namer : Namer

    # Nomme le span via `namer` (défaut : `"<MÉTHODE> <chemin>"`).
    def initialize(@namer : Namer = ->(request : HTTP::Request) { "#{request.method} #{request.path}" })
    end

    # Variante bloc : `OTel::HTTPHandler.new { |req| ... }`.
    def initialize(&@namer : Namer)
    end

    def call(context : HTTP::Server::Context)
      request = context.request

      OpenTelemetry.trace.in_span(@namer.call(request)) do |span|
        span.server!
        span["http.method"] = request.method
        span["http.target"] = request.resource
        span["http.flavor"] = request.version
        if host = request.headers["Host"]?
          span["http.host"] = host
        end

        begin
          call_next(context)
        ensure
          status = context.response.status_code
          span["http.status_code"] = status
          # Convention OTel : côté serveur, seuls les 5xx sont des erreurs
          # (un 4xx vient du client, ce n'est pas un défaut du service).
          span.status.error!("HTTP #{status}") if status >= 500
        end
      end
    end
  end
end
