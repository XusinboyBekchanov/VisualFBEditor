// worker.js: compiles a project for the Web in the browser, without a server. It is a module worker of the page of the
// Web IDE (COMPILEONSERVER of WebIDE_lib.js): fbc makes C code, clang an object file and wasm-ld the program, all of them
// are WebAssembly. build.py makes the files which it loads.
// Request: { id, root, main, options, scope, files: [{ name, data }] }, the names are relative to root.
// Answers: { stage } while it works, then { answer } (the text of WebCompile of TabWindow.bas) or { unable: reason }, the
// server has to compile the program. missing: functions which the program needs and the page does not have

const now = () => performance.now();
const seconds = (t) => ((now() - t) / 1000).toFixed(1) + " s";
const decoder = new TextDecoder(), encoder = new TextEncoder();
const libraries = ["fbrt0.o", "libfb.a", "libstubs.a", "libnoexit.a", "libc.a", "libdlmalloc.a", "libcompiler_rt.a", "libsockets.a"];

// The reason why the server has to compile the program
class Unable extends Error {}

async function get(name) {
	const r = await fetch(new URL(name, import.meta.url));
	if (!r.ok) throw new Unable(name + ": " + r.status + " " + r.statusText);
	return r;
}

// The output of fbc goes to the console of the runtime, which is the one of the page elsewhere
let output = "";
self.__fb_rtlib = { console: {
	write(s) { output += s; }, writeSubs(s, n) { output += s.substring(0, n); },
	color_get: () => 0, color_set() {}, pos_get: () => 0, size_get: () => 0
} };

let kit = null;
function loadKit() {
	if (!kit) kit = (async () => {
		const [info, fbcJs, fbcWasm, inc, page, clang, ...libs] = await Promise.all([
			get("kit.json").then((r) => r.json()), get("fbc.js").then((r) => r.text()), get("fbc.wasm").then((r) => r.arrayBuffer()),
			get("inc.bin").then((r) => r.arrayBuffer()), get("program.html").then((r) => r.text()), import("./clang/bundle.js"),
			...libraries.map((l) => get(l).then((r) => r.arrayBuffer()))]);
		(0, eval)(fbcJs + "\n;self.createFbc = createFbc;");
		// inc.bin: the length of the list (4 bytes), the list [[name, size]...] as JSON, the files
		const size = new DataView(inc).getUint32(0, true), includes = [];
		let position = 4 + size;
		for (const [name, length] of JSON.parse(decoder.decode(new Uint8Array(inc, 4, size)))) {
			includes.push([name, new Uint8Array(inc, position, length)]);
			position += length;
		}
		return { info, fbcWasm, includes, page, clang, libs: Object.fromEntries(libraries.map((l, i) => [l, new Uint8Array(libs[i])])) };
	})().catch((e) => { kit = null; throw e; });
	return kit;
}

// The arguments of fbc of the IDE: [the ones of the compilation here, the other modules]
function parseOptions(options, notes) {
	const words = [], args = [], modules = [];
	options.replace(/"([^"]*)"|[^\s"]+/g, (w, quoted) => { words.push(quoted === undefined ? w : quoted); return w; });
	// with a value: used here; not used (the link, the C compiler, the target); only the server can do it
	const used = /^-(d|i|lang|forcelang|w|maxerr|include|s)$/, unused = /^-(gen|target|x|o|t|O|Wc|Wa|asm|arch|fpu|fpmode|vec|buildprefix|prefix|sysroot|title|entry|map|print|profgen|p|m)$/;
	const server = /^-(a|l|Wl|nolib|dll|dylib|lib|pp)$/;
	for (let i = 0; i < words.length; i++) {
		const w = words[i];
		// "-b {S}" or "{S}" of the settings of the IDE is the main file
		if (w === "{S}" || (w === "-b" && words[i + 1] === "{S}")) { if (w === "-b") i++; continue; }
		if (server.test(w)) throw new Unable("the option " + w);
		if (used.test(w)) args.push(w, words[++i] || "");
		else if (w === "-b") modules.push(words[++i] || "");
		else if (unused.test(w)) i++;
		// -e, -ex and -exx generate computed gotos, which WebAssembly does not support
		else if (/^-(e|ex|exx)$/.test(w)) notes.push("Option " + w + " is not supported for WebAssembly and was ignored");
		else if (/^-(noerrline|earraydims|earray|enullptr|eassert|edebug|edebuginfo|elocation)$/.test(w)) args.push(w);
		else if (w.charAt(0) === "-" || w.charAt(0) === "@") { if (w.charAt(0) === "@") throw new Unable("the option " + w); }
		else if (/\.bas$/i.test(w)) modules.push(w);
		else throw new Unable("the file " + w);
	}
	return [args, modules];
}

const folderOf = (p) => p.substring(0, p.lastIndexOf("/") + 1);
// The path without "." and "..", the beginning (the folder of the IDE) stays as it is
function fullPath(p, folder) {
	const parts = [];
	for (const part of ((p.charAt(0) === "/" ? "" : folder) + p).split("/")) {
		if (part === "..") parts.pop();
		else if (part !== ".") parts.push(part);
	}
	return parts.join("/");
}

// The messages of fbc: "file.bas(3) error 41: Variable not declared, a in 'Print a'"
function findProblems(text, folder) {
	const problems = [];
	for (const line of text.split("\n")) {
		const m = /^(.*?)\((\d+)\) (error|warning) (.*)$/.exec(line) || /^()()(error|warning) (\d+.*)$/.exec(line);
		if (!m) continue;
		const file = m[1] ? fullPath(m[1].replace(/\\/g, "/"), folder) : "";
		problems.push((m[3] === "error" ? "Error" : "Warning") + "\t" + m[2] + "\t" + file + "\t" + m[3] + " " + m[4]);
	}
	return problems;
}

const fileKey = (path, scope) => new URL("?" + encodeURIComponent(path.toLowerCase()), scope).href;

async function compile(request) {
	const { id, root, main, options, scope, files } = request, notes = [], start = now();
	const [args, modules] = parseOptions(options, notes);
	const stage = (text) => self.postMessage({ stage: text });
	stage("Loading the compiler...");
	const { info, fbcWasm, includes, page, clang, libs } = await loadKit();
	if (now() - start > 1000) notes.push("loading the compiler: " + seconds(start));

	stage("fbc...");
	let t = now();
	output = "";
	const print = (s) => { output += s + "\n"; };
	const fbc = await self.createFbc({ print, printErr: print, wasmBinary: fbcWasm }), FS = fbc.FS, folders = new Set();
	const write = (path, data) => {
		const folder = folderOf(path);
		if (!folders.has(folder)) { FS.mkdirTree(folder); folders.add(folder); }
		FS.writeFile(path, data);
	};
	// The includes of fbc and mff where the IDE has them, then the files of the project (the same paths as in the IDE)
	for (const [name, data] of includes) write(name, data);
	for (const f of files) write(root + f.name, f.data);
	const mainFile = root + main, folder = folderOf(mainFile), name = mainFile.substring(folder.length).replace(/\.[^.]*$/, "");
	FS.chdir(folder);
	const sources = [mainFile.substring(folder.length), ...modules];
	let code;
	try {
		code = fbc.callMain([...args, "-target", "js-asmjs", "-gen", "gcc", "-r", "-m", name, "-i", "/Controls/MyFbFramework", "-i", "/inc",
			...sources.flatMap((s) => /\.bas$/i.test(s) ? [s] : ["-b", s])]);
	} catch (e) {
		if (!e || e.name !== "ExitStatus") throw new Unable("fbc: " + (e && e.message || e));
		code = e.status;
	}
	const messages = output.replace(/\r/g, "").trim();
	const answer = (result, pageUrl, text) => "result=" + (result ? 1 : 0) + "\n" + (pageUrl ? "page=" + pageUrl + "\n" : "") + "\n" +
		[...notes, messages, text].filter((s) => s).join("\n") + "\n[problems]\n" + findProblems(messages, folder).join("\n") + "\n";
	if (code) return { answer: answer(false, "", "") };
	const fbcTime = seconds(t);

	stage("clang...");
	t = now();
	let errors = "";
	const streams = { stdout: (b) => { if (b) errors += decoder.decode(b); }, stderr: (b) => { if (b) errors += decoder.decode(b); } };
	const objects = {};
	for (let i = 0; i < sources.length; i++) {
		const source = "m" + i + ".c", object = "m" + i + ".o";
		// WebAssembly has no common symbols (Common Shared), clang stops with them: weak ones are merged by wasm-ld too
		const code = encoder.encode(decoder.decode(FS.readFile(sources[i].replace(/\.[^.\/]*$/, "") + ".c")).replaceAll(" __attribute__((common))", " __attribute__((weak))"));
		// -O1: at -O0 a big procedure has more locals than WebAssembly allows ("local count too large")
		const made = await clang.commands.clang(["--target=wasm32-unknown-emscripten", "-nostdinc", "-c", "-O1", "-w", "-fno-strict-aliasing",
			"-fwrapv", "-fno-math-errno", source, "-o", object], { [source]: code }, streams)
			.catch((e) => { throw new Unable("clang: " + (errors || e.message || e)); });
		objects[object] = made[object];
	}
	const clangTime = seconds(t);

	stage("wasm-ld...");
	t = now();
	const linked = await clang.commands["wasm-ld"](["-o", "program.wasm", ...Object.keys(objects), ...libraries, ...info.link], { ...libs, ...objects }, streams)
		.catch((e) => { throw new Unable("wasm-ld: " + (errors || e.message || e)); });
	const program = linked["program.wasm"], known = new Set(info.imports);
	const missing = WebAssembly.Module.imports(await WebAssembly.compile(program)).filter((i) => i.kind === "function" && !known.has(i.name)).map((i) => i.name);

	// The files of the page: the programs of the last pages stay, so their tabs can be loaded again
	stage("Starting...");
	const cacheName = "vfbe-run-" + id;
	await caches.delete(cacheName);
	const old = (await caches.keys()).filter((n) => n.startsWith("vfbe-run-"));
	for (const n of old.slice(0, Math.max(0, old.length - 9))) await caches.delete(n);
	const cache = await caches.open(cacheName), pageFolder = folderOf(main);
	const types = { html: "text/html; charset=utf-8", wasm: "application/wasm", js: "text/javascript", css: "text/css", svg: "image/svg+xml", png: "image/png",
		jpg: "image/jpeg", jpeg: "image/jpeg", gif: "image/gif", bmp: "image/bmp", ico: "image/x-icon", json: "application/json", txt: "text/plain; charset=utf-8" };
	const put = (path, data) => cache.put(fileKey(path, scope), new Response(data, { headers: { "Cache-Control": "no-cache",
		"Content-Type": types[path.substring(path.lastIndexOf(".") + 1).toLowerCase()] || "application/octet-stream" } }));
	for (const f of files) await put(f.name, f.data);
	// The .rc files next to the main file are in the files of the program: Form.Icon finds its ICON there (FindIconFile)
	const resources = files.filter((f) => folderOf(f.name) === pageFolder && /\.rc$/i.test(f.name)).map((f) => f.name.substring(pageFolder.length));
	const settings = { base: new URL(".", import.meta.url).href, program: encodeURIComponent(name) + ".wasm", resources };
	await put(pageFolder + name + ".wasm", program);
	await put(pageFolder + name + ".html", page.replace("/*PROGRAM*/", () => "var vfbeProgram = " + JSON.stringify(settings).replace(/</g, "\\u003c") + ";"));
	const url = scope + id + "/" + (pageFolder + name).split("/").map(encodeURIComponent).join("/") + ".html";
	if (missing.length) notes.push("warning: undefined functions: " + missing.join(", "));
	notes.push("Compiled in the browser: fbc " + fbcTime + ", clang " + clangTime + ", wasm-ld " + seconds(t) + ", " + program.length + " bytes");
	return { answer: answer(true, url, ""), missing };
}

self.onmessage = async (e) => {
	let result;
	try {
		result = await compile(e.data);
	} catch (err) {
		result = { unable: err instanceof Unable ? err.message : String(err && err.stack || err) };
	}
	self.postMessage(result);
};
