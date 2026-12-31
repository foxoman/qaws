# use the kit next to this folder if it is there, else the installed package
import std/os
for p in ["../foxoman/retroui/src", "../retroui/src"]:
  if dirExists(thisDir() / p): switch("path", thisDir() / p)
