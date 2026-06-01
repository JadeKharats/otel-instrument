require "db"
require "opentelemetry-sdk"

# Active le traçage des requêtes SQL : chaque `exec`/`query` ouvre un span
# enfant nommé `db <OPÉRATION>` (ex. `db SELECT`).
#
# À requérir explicitement — l'effet est global dès le require :
#
# ```
# require "otel-instrument/db"
# ```
#
# On s'appuie sur le hook *public* `DB::Statement#def_around_query_or_exec`
# (mécanisme prévu par crystal-db), pas sur du monkey-patching. Les définitions
# s'empilent via `previous_def` : notre span enveloppe le comportement existant.
class DB::Statement
  def_around_query_or_exec do |args|
    sql = command
    operation = sql.strip.split(/\s+/, 2).first?.presence || "query"

    OpenTelemetry.trace.in_span("db #{operation.upcase}") do |span|
      span.client!
      span["db.system"] = "sql"
      span["db.statement"] = sql
      span["db.operation"] = operation.upcase

      yield # exécute réellement la requête (chaîne previous_def de crystal-db)
    end
  end
end
