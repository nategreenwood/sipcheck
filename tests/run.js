// Runs SipCheck's fight logic against a mocked WoW API (tests/harness.lua) outside the game.
// From the repo root:
//   npm install --no-save fengari@0.1.4
//   node tests/run.js tests/harness.lua tests/scenarios.lua SipCheck
// With Nate's Toolkit checked out beside this repo:
//   node tests/run.js tests/harness.lua tests/ntk_scenarios.lua SipCheck ../natestoolkit/NatesToolkit
// Exits with code 1 on a Lua error or a failed check.
const {lua, lauxlib, lualib, to_luastring} = require('fengari');
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
const [harness, scen, dir, ntkDir] = process.argv.slice(2);
lua.lua_pushstring(L, to_luastring(harness)); lua.lua_setglobal(L, to_luastring('HARNESS'));
lua.lua_pushstring(L, to_luastring(dir)); lua.lua_setglobal(L, to_luastring('ADDON_DIR'));
if (ntkDir) { lua.lua_pushstring(L, to_luastring(ntkDir)); lua.lua_setglobal(L, to_luastring('NTK_DIR')); }
if (lauxlib.luaL_dofile(L, to_luastring(scen)) !== 0) {
  console.log('LUA ERROR: ' + lua.lua_tojsstring(L, -1)); process.exit(1);
}
lua.lua_getglobal(L, to_luastring('FAILS'));
process.exit(lua.lua_tonumber(L, -1) > 0 ? 1 : 0);
