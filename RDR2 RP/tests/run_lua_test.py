import ctypes,sys,pathlib
L=ctypes.CDLL('liblua5.4.so.0')
L.luaL_newstate.restype=ctypes.c_void_p
L.luaL_openlibs.argtypes=[ctypes.c_void_p];L.luaL_loadfilex.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_char_p];L.luaL_loadfilex.restype=ctypes.c_int
L.lua_pcallk.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_longlong,ctypes.c_void_p];L.lua_pcallk.restype=ctypes.c_int
L.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_void_p];L.lua_tolstring.restype=ctypes.c_char_p
L.lua_close.argtypes=[ctypes.c_void_p]
s=L.luaL_newstate();L.luaL_openlibs(s)
r=L.luaL_loadfilex(s,str(pathlib.Path(sys.argv[1])).encode(),None)
if not r:r=L.lua_pcallk(s,0,0,0,0,None)
if r:print(L.lua_tolstring(s,-1,None).decode(errors='replace'))
L.lua_close(s);sys.exit(bool(r))
