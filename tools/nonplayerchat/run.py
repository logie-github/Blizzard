#!/usr/bin/env python3
"""Runs the Non-Player Chat add-on's tests with Lua standing in for the game (pip install lupa)."""
import sys, os
from lupa import LuaRuntime
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "app", "src", "main", "resources", "NonPlayerChat")
here = os.path.dirname(os.path.abspath(__file__))
for name in sys.argv[1:] or ["core_test.lua", "ui_test.lua"]:
    if not os.path.exists(os.path.join(here, name)):
        continue
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ROOT = os.path.abspath(root)
    lua.execute(open(os.path.join(here, name), encoding="utf-8").read())
