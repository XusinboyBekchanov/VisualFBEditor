// jspi_lib.js: the waits (MsgBox, ShowModal, Sleep...) of a program which was compiled in the browser (worker.js).
// The page of the server uses ASYNCIFY of Emscripten, which changes the code of the program after the link (Binaryen).
// Here the browser itself stops the program (JSPI: WebAssembly.Suspending, WebAssembly.promising), $Asyncify has the
// members which mff_lib.js uses. build.py links it into program.js
mergeInto(LibraryManager.library, {
 $Asyncify: {
  State: {Normal: 0}, state: 0, currData: null, exportCallStack: [], waits: 0,
  handleSleep: function(start) {
   var A = Asyncify; A.currData = 1; A.waits++; var e = A.exportCallStack.pop();
   return new Promise(function(ok) { start(function(v) { A.currData = null; A.exportCallStack.push(e); ok(v); }); });
  },
  // an event of the page: the program can wait in it
  call: function(f) { return function() {
   var A = Asyncify, w = A.waits, args = Array.prototype.map.call(arguments, Number), n = f.length; while (args.length < n) args.push(0);
   A.exportCallStack.push(1); var p = f.apply(null, args);
   if (A.waits === w) A.exportCallStack.pop(); else p = p.finally(function() { A.exportCallStack.pop(); });
   p.catch(function(e) { if (!(e && e.name === "ExitStatus")) { console.error("program: " + (e.stack || e)); if (Module.onProgramError) Module.onProgramError(e); } });
   return p; }; },
  // an event whose result the page needs at once: no waits in it
  callNow: function(f) { return function() {
   var A = Asyncify; A.exportCallStack.push(1, 1); try { return f.apply(null, arguments); } finally { A.exportCallStack.length -= 2; } }; }
 },
 emscripten_sleep__deps: ['$Asyncify'],
 emscripten_sleep: function(ms) { if (Asyncify.currData || Asyncify.exportCallStack.length > 1) return; return Asyncify.handleSleep(function(w) { setTimeout(w, ms); }); }
});
