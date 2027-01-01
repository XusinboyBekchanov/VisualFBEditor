// sw.js: gives the pages of the programs which were compiled in the browser. worker.js puts the files of a program (the
// page, the .wasm and the files of the project) into the cache "vfbe-run-<id>", their addresses are run/<id>/<file>:
// so the program finds its pictures by their relative names like on a server

// The key of a file: like on Windows upper and lower case are the same
function fileKey(path) { return new URL("?" + encodeURIComponent(path.toLowerCase()), self.registration.scope).href; }

self.addEventListener("install", function() { self.skipWaiting(); });
self.addEventListener("activate", function(e) { e.waitUntil(self.clients.claim()); });
self.addEventListener("fetch", function(e) {
	var scope = new URL(self.registration.scope).pathname, path = new URL(e.request.url).pathname;
	if (path.indexOf(scope) != 0) return;
	var file = decodeURIComponent(path.slice(scope.length)), slash = file.indexOf("/");
	e.respondWith(caches.open("vfbe-run-" + file.slice(0, slash)).then(function(cache) {
		return cache.match(fileKey(file.slice(slash + 1)));
	}).then(function(r) {
		return r || new Response("Not found: " + file, { status: 404, statusText: "Not Found" });
	}));
});
