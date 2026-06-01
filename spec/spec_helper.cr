require "spec"
require "../src/otel-instrument"

# Construit un `HTTP::Server::Context` minimal pour tester un handler isolément.
def build_context(method = "GET", resource = "/", headers = HTTP::Headers.new)
  request = HTTP::Request.new(method, resource, headers)
  response = HTTP::Server::Response.new(IO::Memory.new)
  HTTP::Server::Context.new(request, response)
end
