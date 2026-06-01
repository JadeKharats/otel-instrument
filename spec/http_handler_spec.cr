require "./spec_helper"

# On capture le span courant pendant le traitement du handler suivant : c'est
# la preuve que le handler a bien ouvert (et activé) un span racine, et permet
# d'inspecter ses propriétés sans dépendre d'un exporter.
describe OTel::HTTPHandler do
  it "ouvre un span racine « serveur » nommé MÉTHODE + chemin par défaut" do
    captured = nil.as(OpenTelemetry::Span?)
    handler = OTel::HTTPHandler.new
    handler.next = ->(ctx : HTTP::Server::Context) do
      captured = OpenTelemetry.current_span
      ctx.response.status_code = 200
      nil
    end

    handler.call(build_context("GET", "/teams/16?detail=1"))

    span = captured.not_nil!
    span.name.should eq("GET /teams/16") # le nom utilise le chemin (sans query)
    span.kind.should eq(OpenTelemetry::Span::Kind::Server)
    span["http.method"].should eq("GET")
    span["http.target"].should eq("/teams/16?detail=1") # la target garde la query
  end

  it "accepte un nom de span personnalisé (faible cardinalité)" do
    captured = nil.as(OpenTelemetry::Span?)
    handler = OTel::HTTPHandler.new { |req| "route #{req.method}" }
    handler.next = ->(ctx : HTTP::Server::Context) do
      captured = OpenTelemetry.current_span
      nil
    end

    handler.call(build_context("POST", "/teams"))

    captured.not_nil!.name.should eq("route POST")
  end

  it "ne marque PAS le span en erreur sur un 4xx" do
    captured = nil.as(OpenTelemetry::Span?)
    handler = OTel::HTTPHandler.new
    handler.next = ->(ctx : HTTP::Server::Context) do
      captured = OpenTelemetry.current_span
      ctx.response.status_code = 404
      nil
    end

    handler.call(build_context("GET", "/missing"))

    captured.not_nil!.status.code.should eq(OpenTelemetry::API::AbstractStatus::StatusCode::Unset)
  end

  it "marque le span en erreur sur un 5xx" do
    captured = nil.as(OpenTelemetry::Span?)
    handler = OTel::HTTPHandler.new
    handler.next = ->(ctx : HTTP::Server::Context) do
      captured = OpenTelemetry.current_span
      ctx.response.status_code = 503
      nil
    end

    handler.call(build_context("GET", "/boom"))

    captured.not_nil!.status.code.should eq(OpenTelemetry::API::AbstractStatus::StatusCode::Error)
  end

  it "propage l'exception levée par le handler suivant" do
    handler = OTel::HTTPHandler.new
    handler.next = ->(_ctx : HTTP::Server::Context) { raise "boom" }

    expect_raises(Exception, "boom") do
      handler.call(build_context("GET", "/boom"))
    end
  end
end
