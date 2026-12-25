# (the kit beside this folder when it is there, else the installed one)
import std/os
for p in ["../foxoman/retroui/src", "../retroui/src"]:
  if dirExists(thisDir() / p): switch("path", thisDir() / p)
