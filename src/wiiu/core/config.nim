import std/[os]

const
  RootCaPath* = "vol/content/browser/rootca.pem"
  InitialOmaPath* = "vol/content/initial.oma"
  CaBundle* = staticRead(currentSourcePath().parentDir / "../../../data/ca.pem")
