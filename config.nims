# (the kit beside this folder when it is there, else the installed one; QAWS_KIT: another copy of its code, before both)
import std/os
for p in ["../foxoman/retroui/src", "../retroui/src"]:
  if dirExists(thisDir() / p): switch("path", thisDir() / p)
if getEnv("QAWS_KIT").len > 0: switch("path", getEnv("QAWS_KIT"))
