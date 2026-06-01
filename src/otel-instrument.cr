# otel-instrument — instrumentation OpenTelemetry minimale et idiomatique,
# posée sur wyhaines/opentelemetry-sdk.cr.
#
# Deux briques, sur des points d'extension *intentionnels* (pas de monkey-patch
# de la stdlib) :
#
#   * `OTel::HTTPHandler` — un `HTTP::Handler` qui ouvre un span racine par
#     requête. À insérer en tête de la chaîne (ex. `ActionController::Server.before`).
#
#   * Le hook DB — `require "otel-instrument/db"` active un span enfant par
#     requête SQL via le hook public `DB::Statement#def_around_query_or_exec`.
#
# Le span DB (et tout span ouvert dans le même fiber pendant le traitement de la
# requête) s'imbrique automatiquement sous le span racine du handler, grâce au
# contexte fiber-local du SDK.
require "./otel-instrument/version"
require "./otel-instrument/http_handler"
