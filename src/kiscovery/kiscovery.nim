import std/logging
import prologue
import routes/errors as errorRoutes
import routes/favicon as faviconRoute
import routes/health as healthRoute
import routes/home as homeRoute
import routes/urls as urlsRoute
import server_config

const AppName = "Kiscovery"

proc main() =
  let serverConfig = loadServerConfig()
  addHandler(newConsoleLogger())
  setLogFilter(lvlInfo)

  let settings = newSettings(
    appName = AppName,
    address = serverConfig.address,
    port = serverConfig.port,
    debug = false,
    reusePort = false
  )
  var app = newApp(settings = settings)
  app.get("/", homeRoute.home)
  app.get("/favicon.ico", faviconRoute.handler)
  app.get("/health", healthRoute.health)
  app.get("/urls", urlsRoute.handler(serverConfig.urlHosts))
  app.registerErrorHandler(Http404, errorRoutes.notFound)

  info "starting " & AppName & " on " & serverConfig.address & ":" & $int(serverConfig.port)
  app.run()

main()
