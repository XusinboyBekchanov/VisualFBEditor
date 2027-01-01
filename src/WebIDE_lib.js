// WebIDE_lib.js: the functions of the Web IDE (VisualFBEditor.html) which are not the ones of MyFbFramework
// (mff_lib.js). It is linked with --js-library (the #cmdline of VisualFBEditor.bas, Temp/BuildWeb.ps1).

var WebIDELibrary = {
	// The compiler which works in the browser: Compilers/Web next to the page (src/WebCompiler/build.py makes it). It runs
	// in a worker, so the page does not stop while it compiles. The worker stays for the next compilations
	$webCompiler: {
		worker: null, state: null,
		// The promise of { base, scope }; of null without the compiler (or with a page which is not from http://localhost
		// or https://), of { unable } when the browser does not have what the programs need
		prepare: function() {
			if (webCompiler.state) return webCompiler.state;
			var base = new URL("Compilers/Web/", location.href).href, scope = base + "run/";
			webCompiler.state = fetch(base + "kit.json", { method: "HEAD" }).then(function(r) { return r.ok; }, function() { return false; }).then(function(found) {
				if (!found) return null;
				if (!self.isSecureContext || !self.caches || !navigator.serviceWorker) return { unable: "the address of the page is not https:// or http://localhost" };
				// the waits of a program (MsgBox, Sleep...)
				if (!("Suspending" in WebAssembly)) return { unable: "this browser does not have JSPI (WebAssembly.Suspending)" };
				// sw.js gives the pages of the programs (run/<id>/...)
				return navigator.serviceWorker.register(base + "sw.js", { scope: scope }).then(function(reg) {
					return new Promise(function(ok, error) {
						if (reg.active) return ok({ base: base, scope: scope });
						var sw = reg.installing || reg.waiting;
						sw.addEventListener("statechange", function() {
							if (sw.state == "activated") ok({ base: base, scope: scope });
							else if (sw.state == "redundant") error(new Error("sw.js"));
						});
					});
				});
			}).catch(function(err) {
				webCompiler.state = null;
				return { unable: String(err && err.message || err) };
			});
			return webCompiler.state;
		},
		// The promise of { answer, missing }, of { unable: reason } or of {} without the compiler (worker.js)
		compile: function(request, onStage) {
			return webCompiler.prepare().then(function(state) {
				if (!state) return { unable: "" };
				if (state.unable) return state;
				request.scope = state.scope;
				return new Promise(function(ok) {
					var worker = webCompiler.worker;
					if (!worker) worker = webCompiler.worker = new Worker(state.base + "worker.js", { type: "module" });
					worker.onmessage = function(e) {
						if (e.data.stage) onStage(e.data.stage);
						else ok(e.data);
					};
					// the next compilation starts a new worker
					worker.onerror = function(e) {
						worker.terminate();
						webCompiler.worker = null;
						ok({ unable: "worker.js: " + (e.message || "error") });
					};
					worker.postMessage(request);
				});
			});
		}
	},

	// The files of the folder Root (the project) are compiled for the Web in the browser itself if it can do it
	// ($webCompiler), else they are sent with POST /compile to the server of the page (Service > Web IDE Server of the
	// desktop IDE, WebCompile of TabWindow.bas). The format of the request and of the answer is described there. The
	// address of the page with ?compiler=server: only the server, ?compiler=browser: only the browser. The FreeBASIC code waits
	// (ASYNCIFY) for the answer (UTF-8, freed with FreePtr); 0 when another wait runs. RunPage: the page of the program
	// opens in a new tab. It is opened before the request: after the wait the browser does not allow a new tab any more
	COMPILEONSERVER__deps: ['$mff', '$Asyncify', '$FS', '$stringToNewUTF8', '$webCompiler'],
	COMPILEONSERVER__async: true,
	COMPILEONSERVER: function(Root, MainFile, Options, RunPage) {
		if (Asyncify.state === Asyncify.State.Normal && mff.cannotWait()) return 0;
		return Asyncify.handleSleep(function(wakeUp) {
			var root = mff.str(Root).replace(/\\/g, "/"), main = mff.str(MainFile).replace(/\\/g, "/");
			if (root.slice(-1) != "/") root += "/";
			// ?server=http://localhost:8001/ - another server than the one of the page
			var server = new URLSearchParams(location.search).get("server") || (location.origin + "/");
			if (server.slice(-1) != "/") server += "/";
			// the folder of the compilations of this page on the server
			if (!Module.webCompileId) Module.webCompileId = Math.random().toString(36).slice(2, 12);
			var files = [], total = 0;
			var mainName = main.substring(main.lastIndexOf("/") + 1).replace(/\.[^.]*$/, "").toLowerCase();
			// the files which the compilation makes (not the ones of the project)
			var skip = /\.(exe|dll|o|obj|wasm|data|pdb|zip|7z|rar|log)$/i;
			var walk = function(dir, rel, depth) {
				var names;
				try { names = FS.readdir(dir); } catch (err) { return; }
				names.forEach(function(n) {
					if (n == "." || n == "..") return;
					var p = dir + n, st;
					try { st = FS.stat(p); } catch (err) { return; }
					if (FS.isDir(st.mode)) {
						if (depth < 8 && n.charAt(0) != ".") walk(p + "/", rel + n + "/", depth + 1);
						return;
					}
					var base = n.replace(/\.[^.]*$/, "").toLowerCase(), ext = n.substring(base.length).toLowerCase();
					if (skip.test(n) || (base == mainName && (ext == ".html" || ext == ".js" || ext == ".c"))) return;
					if (st.size > (16 << 20) || total + st.size > (64 << 20)) return;
					var data = FS.readFile(p);
					total += data.length;
					files.push({ name: rel + n, data: data });
				});
			};
			walk(root, "", 0);
			var mainFile = main.indexOf(root) == 0 ? main.substring(root.length) : main, options = mff.str(Options);
			var win = null;
			if (RunPage) {
				win = window.open("", "_blank");
				if (win) win.document.title = "Compiling...";
			}
			// the server compiles the files: the promise of its answer
			var onServer = function() {
				var enc = new TextEncoder(), parts = [];
				var line = function(s) { parts.push(enc.encode(s.replace(/[\r\n]+/g, " ") + "\n")); };
				line("VFBE-WEBCOMPILE 1");
				line("id " + Module.webCompileId);
				line("root " + root);
				line("main " + mainFile);
				line("options " + options);
				files.forEach(function(f) {
					line("file " + f.data.length + " " + f.name);
					parts.push(f.data, enc.encode("\n"));
				});
				line("end");
				return fetch(server + "compile", { method: "POST", body: new Blob(parts) }).then(function(r) {
					return r.text().then(function(t) {
						return r.ok || /^result=/.test(t) ? t : "result=0\nerror=" + server + "compile: " + r.status + " " + r.statusText + "\n";
					});
				}, function(err) {
					return "result=0\nerror=" + server + "compile: " + (err && err.message || err) + "\n";
				});
			};
			var mode = new URLSearchParams(location.search).get("compiler");
			(mode == "server" ? Promise.resolve({}) : webCompiler.compile({ id: Module.webCompileId, root: root, main: mainFile, options: options, files: files }, function(stage) {
				if (win && !win.closed) win.document.body.textContent = stage;
			})).then(function(made) {
				if (made.answer && !(made.missing && made.missing.length && mode != "browser")) return made.answer;
				if (mode == "browser") return "result=0\nerror=" + made.unable + "\n";
				return onServer().then(function(t) {
					// the program with undefined functions is better than no program: the server did not answer
					if (made.answer) return /^result=1$/m.test(t) ? t : made.answer;
					return made.unable ? "unable=" + made.unable.replace(/[\r\n]+/g, " ") + "\n" + t : t;
				});
			}).then(function(t) {
				var page = /^page=(.*)$/m.exec(t), url = "";
				// the page of the program of each main file: Start and Restart open the one of the main file (WEBRUNPAGE)
				if (/^result=1$/m.test(t) && page) {
					url = new URL(page[1], server).href;
					if (!Module.webPages) Module.webPages = {};
					Module.webPages[main.toLowerCase()] = url;
				}
				if (win) {
					if (url) win.location.href = url;
					else win.close();
				}
				wakeUp(stringToNewUTF8(t));
			});
		});
	}
};

// Start, Restart: the page of the program of the main file MainFile (its last compilation, COMPILEONSERVER) in a new
// tab; 0 - the main file was not compiled on this page
WebIDELibrary.WEBRUNPAGE__deps = ['$mff'];
WebIDELibrary.WEBRUNPAGE = function(MainFile) {
	var url = Module.webPages && Module.webPages[mff.str(MainFile).split("\\").join("/").toLowerCase()];
	if (!url) return 0;
	window.open(url, "_blank");
	return 1;
};

mergeInto(LibraryManager.library, WebIDELibrary);
