import std/[algorithm, json, os, osproc, sequtils, strutils]

type
  BuildError = object of CatchableError

proc fail(message: string) {.noreturn.} =
  raise newException(BuildError, message)

proc findTool(name, envName: string, searchDirs: openArray[string]): string =
  let configured = getEnv(envName)
  let requested = if configured.len > 0: configured else: name

  if fileExists(requested):
    return absolutePath(requested)

  result = findExe(requested)
  if result.len > 0:
    return result

  for directory in searchDirs:
    let candidate = directory / requested
    if fileExists(candidate):
      return candidate

  fail("Could not find " & envName & " (" & requested & ") in PATH or the devkitPro tool directories")

proc findNimRoot(nimTool, projectSource: string): string =
  let command = quoteShell(nimTool) & " dump --dump.format:json --hints:off " & quoteShell(projectSource)
  let output = execCmdEx(command)
  if output.exitCode != 0:
    fail("Could not query Nim's standard-library path: " & output.output)

  let config = parseJson(output.output)
  if not config.hasKey("prefixdir"):
    fail("Nim did not report its installation directory")
  config["prefixdir"].getStr

proc runTool(tool: string, args: openArray[string], workingDir: string) =
  echo tool, " ", args.join(" ")
  let process = startProcess(
    tool,
    args = @args,
    workingDir = workingDir,
    options = {poUsePath, poParentStreams}
  )
  let exitCode = waitForExit(process)
  close(process)
  if exitCode != 0:
    fail(tool & " failed with exit code " & $exitCode)

proc removeGeneratedDir(path: string) =
  if dirExists(path):
    removeDir(path)

proc pluginDiscoveryConfig(root: string): tuple[host, scheme: string] =
  var domain = ""
  if existsEnv("klink_discovery_domain"):
    domain = getEnv("klink_discovery_domain")
  else:
    let envPath = root / ".env"
    if fileExists(envPath):
      for line in readFile(envPath).splitLines():
        let entry = line.strip()
        if entry.len == 0 or entry[0] == '#':
          continue
        let separator = entry.find('=')
        if separator > 0 and entry[0 ..< separator].strip() == "klink_discovery_domain":
          domain = entry[separator + 1 .. ^1].strip()

  if domain.len == 0:
    fail("Please set klink_discovery_domain in .env or the environment")
  domain = domain.strip()
  result.scheme = "https"
  if domain.startsWith("https://"):
    domain = if domain.len > "https://".len: domain["https://".len .. ^1] else: ""
  elif domain.startsWith("http://"):
    result.scheme = "http"
    domain = if domain.len > "http://".len: domain["http://".len .. ^1] else: ""

  result.host = domain
  if result.host.endsWith("/"):
    result.host.setLen(result.host.len - 1)

proc clean(root: string) =
  removeGeneratedDir(root / "build")
  for path in ["klink.wps", "klink.elf", "klink.map"]:
    let filePath = root / path
    if fileExists(filePath):
      removeFile(filePath)
  echo "clean ..."

proc addIncludeArgs(args: var seq[string], directories: openArray[string]) =
  for directory in directories:
    args.add("-I" & directory)

proc compileSource(
  compiler: string,
  source: string,
  objectPath: string,
  flags: openArray[string],
  root: string
) =
  var args = @["-c"]
  for flag in flags:
    args.add(flag)
  args.add(source)
  args.add("-o")
  args.add(objectPath)
  runTool(compiler, args, root)

proc packagePlugin(root, stripTool, elf2rpl: string) =
  let elfPath = root / "klink.elf"
  let wpsPath = root / "klink.wps"
  let stripPath = root / "build" / "klink.strip.elf"
  let stagedWpsPath = root / "build" / "klink.generated.wps"
  copyFile(elfPath, stripPath)
  if fileExists(stagedWpsPath):
    removeFile(stagedWpsPath)
  try:
    runTool(stripTool, ["-g", stripPath], root)
    runTool(elf2rpl, [stripPath, stagedWpsPath], root)

    var packageContents = readFile(stagedWpsPath)
    if packageContents.len < 11:
      fail("elf2rpl produced an invalid package: " & stagedWpsPath)
    packageContents[9] = 'P'
    packageContents[10] = 'L'
    writeFile(stagedWpsPath, packageContents)
    if fileExists(wpsPath):
      removeFile(wpsPath)
    moveFile(stagedWpsPath, wpsPath)
  finally:
    if fileExists(stripPath):
      removeFile(stripPath)
    if fileExists(stagedWpsPath):
      removeFile(stagedWpsPath)

  echo "built ... klink.wps"

proc build(root: string, debugMode: string) =
  let devkitPro = getEnv("DEVKITPRO")
  if devkitPro.len == 0:
    fail("Please set DEVKITPRO in your environment")

  let devkitPpc = getEnv("DEVKITPPC", devkitPro / "devkitPPC")
  let wutRoot = getEnv("WUT_ROOT", devkitPro / "wut")
  let wupsRoot = getEnv("WUPS_ROOT", devkitPro / "wups")
  let wumsRoot = getEnv("WUMS_ROOT", devkitPro / "wums")
  let portlibsRoot = getEnv("PORTLIBS_PATH", devkitPro / "portlibs")
  let toolDirs = @[
    devkitPpc / "bin",
    devkitPro / "tools" / "bin",
    portlibsRoot / "wiiu" / "bin",
    portlibsRoot / "ppc" / "bin"
  ]

  let nimTool = findTool("nim", "NIM", @[])
  let discovery = pluginDiscoveryConfig(root)
  let nimRoot = getEnv("NIM_ROOT")
  let nimLibraryRoot = if nimRoot.len > 0:
    nimRoot
  else:
    findNimRoot(nimTool, root / "src" / "wiiu" / "plugin.nim")
  let cc = findTool("powerpc-eabi-gcc", "CC", toolDirs)
  let cxx = findTool("powerpc-eabi-g++", "CXX", toolDirs)
  let stripTool = findTool("powerpc-eabi-strip", "STRIP", toolDirs)
  let elf2rpl = findTool("elf2rpl", "ELF2RPL", toolDirs)

  let buildDir = root / "build"
  let nimCache = buildDir / "nimcache"
  let objectDir = buildDir / "nimobj"
  createDir(buildDir)
  removeGeneratedDir(nimCache)
  removeGeneratedDir(objectDir)
  createDir(nimCache)
  createDir(objectDir)

  runTool(nimTool, [
    "c", "-d:release",
    "--cpu:powerpc", "--os:any", "--mm:arc",
    "-d:useMalloc", "-d:noSignalHandler",
    "-d:DiscoveryHost=" & discovery.host,
    "-d:DiscoveryScheme=" & discovery.scheme,
    "--compileOnly", "--noMain",
    "--nimcache:" & nimCache,
    root / "src" / "wiiu" / "plugin.nim"
  ], root)

  let libDirs = @[
    portlibsRoot / "wiiu",
    portlibsRoot / "ppc",
    wupsRoot,
    wumsRoot,
    wutRoot,
    wutRoot / "usr"
  ]
  let includeDirs = @[
    root / "src" / "wiiu",
    buildDir,
    nimLibraryRoot / "lib"
  ] & libDirs.mapIt(it / "include")

  var cFlags = @[
    "-g", "-Wall", "-O2", "-ffunction-sections",
    "-DESPRESSO", "-mcpu=750", "-meabi", "-mhard-float",
    "-D__WIIU__", "-D__WUT__", "-D__WUPS__"
  ]
  if debugMode == "debug":
    cFlags.add("-DDEBUG")
  elif debugMode == "verbose":
    cFlags.add("-DDEBUG")
    cFlags.add("-DVERBOSE_DEBUG")

  addIncludeArgs(cFlags, includeDirs)

  var objects: seq[string] = @[]
  let mainObject = buildDir / "main.o"
  var cxxFlags: seq[string] = @[]
  for flag in cFlags:
    cxxFlags.add(flag)
  cxxFlags.add("-std=c++20")
  compileSource(cxx, root / "src" / "wiiu" / "main.cpp", mainObject, cxxFlags, root)
  objects.add(mainObject)

  var cSources: seq[string] = @[]
  for source in walkFiles(nimCache / "*.c"):
    cSources.add(source)
  cSources.sort()
  if cSources.len == 0:
    fail("Nim did not generate any C source files in " & nimCache)

  for source in cSources:
    let objectPath = objectDir / (changeFileExt(extractFilename(source), ".o"))
    compileSource(cc, source, objectPath, cFlags, root)
    objects.add(objectPath)

  var linkArgs = @[
    "-g", "-mcpu=750", "-meabi", "-mhard-float",
    "-specs=" & (wutRoot / "share" / "wut.specs"),
    "-Wl,-Map," & (buildDir / "klink.map"),
    "-T" & (wumsRoot / "share" / "libkernel.ld"),
    "-T" & (wupsRoot / "share" / "wups.ld"),
    "-specs=" & (wupsRoot / "share" / "wups.specs"),
    "-Wl,--ignore-unresolved-symbol,__init_wut_stdcpp",
    "-Wl,--ignore-unresolved-symbol,__fini_wut_stdcpp"
  ]
  for objectPath in objects:
    linkArgs.add(objectPath)
  for directory in libDirs:
    linkArgs.add("-L" & (directory / "lib"))
  for library in ["wups", "functionpatcher", "notifications", "kernel", "mocha", "wut"]:
    linkArgs.add("-l" & library)
  linkArgs.add("-o")
  linkArgs.add(root / "klink.elf")
  runTool(cxx, linkArgs, root)

  packagePlugin(root, stripTool, elf2rpl)

proc runBuild() =
  let root = getCurrentDir()
  var debugMode = ""
  var cleanRequested = false
  for arg in commandLineParams():
    case arg
    of "clean":
      cleanRequested = true
    of "--debug", "DEBUG=1":
      debugMode = "debug"
    of "--verbose-debug", "DEBUG=VERBOSE":
      debugMode = "verbose"
    else:
      fail("Unknown argument: " & arg & "\nUsage: nim r build.nim [clean] [--debug|--verbose-debug]")

  if cleanRequested:
    clean(root)
  else:
    build(root, debugMode)

try:
  runBuild()
except BuildError as error:
  stderr.writeLine("Error: " & error.msg)
  quit(1)
