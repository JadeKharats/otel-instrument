require "./spec_helper"
require "../src/otel-instrument/db"
require "pg"

# Spec d'intégration : on branche un exporter `io` (JSON en mémoire) et on
# vérifie qu'une requête SQL réelle produit le span attendu.
# Nécessite un PostgreSQL accessible (DATABASE_URL, défaut otapi_test).
describe "Instrumentation DB (def_around_query_or_exec)" do
  it "produit un span « db <OPÉRATION> » pour chaque requête SQL" do
    buffer = IO::Memory.new
    OpenTelemetry.configure do |config|
      config.service_name = "otel-instrument-spec"
      # Forme à bloc : on injecte notre tampon dans l'exporter `io`.
      config.exporter = OpenTelemetry::Exporter.new(variant: :io) do |exporter|
        exporter.as(OpenTelemetry::Exporter::IO).io = buffer
      end
    end

    url = ENV["DATABASE_URL"]? || "postgres://otapi:otapi@localhost:5432/otapi_test"
    db = DB.open(url)
    begin
      db.scalar("SELECT 1")
    ensure
      db.close
    end

    # Laisse le fiber d'export consommer la trace avant de lire le tampon.
    sleep 30.milliseconds

    output = buffer.to_s
    output.should contain("db SELECT") # nom du span
    output.should contain("SELECT 1")  # attribut db.statement
  end
end
