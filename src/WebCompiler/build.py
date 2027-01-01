# Makes Compilers/Web: the compiler of the Web IDE which works in the browser (worker.js, COMPILEONSERVER of
# WebIDE_lib.js). Without that folder the Web IDE compiles with its server (Service > Web IDE Server).
#   python src/WebCompiler/build.py [clang] [fbc] [includes] [page]      only these parts, without them all
# clang     clang and wasm-ld for the browser: the package @yowasp/clang of npm (27 MB, downloaded once)
# fbc       fbc compiled to WebAssembly
# includes  the includes of fbc and mff
# page      the JavaScript of the programs (the runtimes of FreeBASIC and Emscripten, mff_lib.js, mff.js) and the
#           libraries. Like "includes" it is needed after a change of mff
# Environment: FBCROOT (the folder of fbc with lib/js-asmjs), EMSDK (emsdk 3.1.36)
import glob, hashlib, io, json, os, re, shutil, struct, subprocess, sys, tarfile, tempfile, urllib.request
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/Compilers/Web'
MFF = ROOT + '/Controls/MyFbFramework/mff'
FBCROOT = os.environ.get('FBCROOT', 'D:/GitHub/fbc').replace('\\', '/')
EMSDK = os.environ.get('EMSDK', 'D:/emsdk.git').replace('\\', '/')
EXE = '.exe' if os.name == 'nt' else ''
FBC = FBCROOT + ('/fbc.exe' if os.name == 'nt' else '/bin/fbc')
LIB = FBCROOT + '/lib/js-asmjs'
CLANG = EMSDK + '/upstream/bin/clang' + EXE
CLANG_URL = 'https://registry.npmjs.org/@yowasp/clang/-/clang-22.0.0-git20695-13.tgz'
CLANG_SHA512 = '9cd21476840aaedb5d484bceee0a6481ccc1d5f851b62584ab160d2479680fd1017f41c1bb56ef7189e44d84e651a7170c8b511931569e88162a77d27bed380a'
LIBRARIES = ['libstubs', 'libnoexit', 'libc', 'libdlmalloc', 'libcompiler_rt', 'libsockets']


def read(path):
    with open(path, encoding='utf-8', errors='surrogateescape') as f:
        return f.read()


def write(path, text):
    with open(path, 'w', encoding='utf-8', errors='surrogateescape', newline='\n') as f:
        f.write(text)


def replace(text, old, new):
    # The places of a file of another project: an error when a new version has them no more
    if text.count(old) != 1:
        raise SystemExit('The text to change was found %d times: %s' % (text.count(old), old.strip()[:80]))
    return text.replace(old, new)


def run(args, **options):
    r = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True, errors='replace', **options)
    lines = [l for l in r.stdout.splitlines() if l.strip() and 'cache:' not in l]
    if r.returncode:
        raise SystemExit('\n'.join(lines[-30:]) + '\n' + os.path.basename(args[0]) + ': ' + str(r.returncode))
    return lines


def emcc(args, **options):
    config = EMSDK + '/.emscripten'
    env = dict(os.environ, EM_CONFIG=config.replace('/', '\\') if os.name == 'nt' else config)
    return run([sys.executable, EMSDK + '/upstream/emscripten/emcc.py'] + args, env=env, **options)


def build_clang():
    package = OUT + '/clang.tgz'
    if not os.path.exists(package):
        print('Downloading', CLANG_URL)
        with urllib.request.urlopen(CLANG_URL) as r:
            data = r.read()
        if hashlib.sha512(data).hexdigest() != CLANG_SHA512:
            raise SystemExit('The checksum of the package is wrong')
        with open(package, 'wb') as f:
            f.write(data)
    with open(package, 'rb') as f:
        if hashlib.sha512(f.read()).hexdigest() != CLANG_SHA512:
            raise SystemExit('The checksum of %s is wrong' % package)
    os.makedirs(OUT + '/clang', exist_ok=True)
    with tarfile.open(package) as tar:
        for m in tar.getmembers():
            if m.isfile() and (m.name.endswith('.wasm') or m.name.endswith('bundle.js')):
                with open(OUT + '/clang/' + os.path.basename(m.name), 'wb') as f:
                    f.write(tar.extractfile(m).read())
    # The headers of C are not used (-nostdinc): a small archive in place of 30 MB
    with tarfile.open(OUT + '/clang/llvm-resources.tar', 'w', format=tarfile.USTAR_FORMAT) as tar:
        tar.addfile(tarfile.TarInfo('a.h'), io.BytesIO())
    # A write copied the whole file: a big object file took 10 seconds. Now its space grows by doubling
    path = OUT + '/clang/bundle.js'
    write(path, replace(read(path), '''    const newData = new Uint8Array(Math.max(this.file.data.length, offset + contents.length));
    newData.set(this.file.data);
    newData.subarray(offset).set(contents);
    this.file.data = newData;''', '''    const size = Math.max(this.file.data.length, offset + contents.length);
    if (!this.space || this.file.data.buffer !== this.space.buffer || size > this.space.length) {
      this.space = new Uint8Array(Math.max(65536, size * 2));
      this.space.set(this.file.data);
    }
    this.space.set(contents, offset);
    this.file.data = this.space.subarray(0, size);'''))


def build_fbc():
    # The compiler writes its .c files next to the sources: they are compiled in a copy
    with tempfile.TemporaryDirectory(prefix='vfbe-fbc-js-') as work:
        for f in glob.glob(FBCROOT + '/src/compiler/*.b*'):
            shutil.copy(f, work)
        fb_bi = work + '/fb.bi'
        # fbc does not know itself on this target: the default CPU is the one of js-asmjs
        write(fb_bi, replace(read(fb_bi), '#else\n\t#error Unsupported CPU arch', '#elseif defined(__FB_JS__)\n\tconst FB_DEFAULT_CPUTYPE32 = FB_DEFAULT_CPUTYPE_ASMJS\n'
            '\tconst FB_DEFAULT_CPUTYPE64 = FB_DEFAULT_CPUTYPE_ASMJS\n#else\n\t#error Unsupported CPU arch'))
        modules = [os.path.basename(f) for f in sorted(glob.glob(work + '/*.bas'))]
        run([FBC, '-target', 'js-asmjs', '-gen', 'gcc', '-r', '-m', 'fbc'] + modules, cwd=work)
        # "On Error" has a computed goto without a label in this procedure, clang does not take it for WebAssembly
        path = work + '/list.c'
        write(path, replace(read(path), 'goto *vr$0;', '__builtin_trap();'))
        names = [m[:-4] for m in modules]
        with ThreadPoolExecutor(max(1, (os.cpu_count() or 2) // 2)) as pool:
            list(pool.map(lambda n: run([CLANG, '--target=wasm32-unknown-emscripten', '-c', '-O2', '-fno-strict-aliasing', '-fwrapv', '-w', n + '.c'], cwd=work), names))
        emcc([n + '.o' for n in names] + ['-L' + LIB, LIB + '/fbrt0.o', '-lfb', '-lm', '-O2', '-o', OUT + '/fbc.js', '-sALLOW_MEMORY_GROWTH=1', '-sSTACK_SIZE=8388608', '-sMODULARIZE=1',
            '-sEXPORT_NAME=createFbc', '-sEXPORTED_RUNTIME_METHODS=FS,callMain', '-sINVOKE_RUN=0', '-sEXIT_RUNTIME=0', '-sFORCE_FILESYSTEM=1', '-sCASE_INSENSITIVE_FS=1',
            '-sERROR_ON_UNDEFINED_SYMBOLS=0'], cwd=work)


def build_includes():
    files = {}
    for pattern in ['/*.bi', '/crt/**/*.bi', '/fbc-int/*.bi']:
        for f in glob.glob(FBCROOT + '/inc' + pattern, recursive=True):
            files['/inc/' + os.path.relpath(f, FBCROOT + '/inc').replace('\\', '/')] = f
    for f in glob.glob(MFF + '/*.b*') + glob.glob(MFF + '/DarkMode/*.b*'):
        files['/Controls/MyFbFramework/mff/' + os.path.relpath(f, MFF).replace('\\', '/')] = f
    data = []
    for name in sorted(files):
        with open(files[name], 'rb') as f:
            data.append((name, f.read()))
    names = json.dumps([[n, len(d)] for n, d in data]).encode()
    with open(OUT + '/inc.bin', 'wb') as f:
        f.write(struct.pack('<I', len(names)) + names + b''.join(d for n, d in data))


def build_page():
    shutil.copy(HERE + '/worker.js', OUT)
    shutil.copy(HERE + '/sw.js', OUT)
    shutil.copy(LIB + '/fbrt0.o', OUT)
    shutil.copy(LIB + '/libfb.a', OUT)
    system = EMSDK + '/upstream/emscripten/cache/sysroot/lib/wasm32-emscripten/'
    # The events of the page are the exports of the link of the IDE (Use > WASM)
    events = re.findall(r"'_([A-Z]+)'", re.search(r'EXPORTED_FUNCTIONS = "(.*)"', read(ROOT + '/src/Main.bas')).group(1))
    library = read(MFF + '/Web/mff_lib.js')
    names = re.findall(r'^\t([A-Z][A-Z0-9_]*): function', library, re.M)
    waits = re.findall(r'^\t([A-Z0-9_]+)__async: true', library, re.M) + ['emscripten_sleep']
    # The events whose result the page uses at once (the key is handled...): the program can not wait in them
    at_once = ['ONSHORTCUT', 'ONDIALOGKEY', 'ONCONTEXTMENU', 'ONKEYDOWN', 'ONKEYPRESS', 'ONKEYUP', 'ONMOUSEWHEEL']
    with tempfile.TemporaryDirectory(prefix='vfbe-page-') as work:
        # A program which uses all the functions of mff_lib.js and libfb: its JavaScript is the one of every program
        write(work + '/all.c', ''.join('extern void %s(void);\n' % n for n in names) + 'extern void emscripten_sleep(unsigned);\nvoid *volatile all[] = {' +
            ','.join('(void *)' + n for n in names) + '};\n' + ''.join('__attribute__((used)) void %s(void) {}\n' % e for e in events) +
            'int main(int argc, char **argv) { emscripten_sleep(1); return all[argc] != 0; }\n')
        emcc(['all.c', '-Wl,--no-gc-sections', '-Wl,--whole-archive', LIB + '/libfb.a', '-Wl,--no-whole-archive', '-lm', '-O1', '-w', '-o', 'program.js', '-sWASM_BIGINT=1',
            '-sALLOW_MEMORY_GROWTH=1', '-sERROR_ON_UNDEFINED_SYMBOLS=0', '-sFORCE_FILESYSTEM=1', '-sEXIT_RUNTIME=0', '-sCASE_INSENSITIVE_FS=1', '-sEXPORTED_RUNTIME_METHODS=FS',
            '-sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE=$stringToNewUTF8', '-sEXPORTED_FUNCTIONS=_main,_malloc,_free,' + ','.join('_' + e for e in events),
            '--js-library', MFF + '/Web/mff_lib.js', '--js-library', HERE + '/jspi_lib.js'], cwd=work)
        for l in LIBRARIES:
            shutil.copy(system + l + '.a', OUT)
        text = read(work + '/program.js')
    imports = re.findall(r'^\s*"?([\w$]+)"?:', re.search(r'var wasmImports = \{(.*?)\n\};', text, re.S).group(1), re.M)
    constructors = "    addOnInit(Module['asm']['__wasm_call_ctors']);"
    text = replace(text, constructors, constructors + '''
    // the JavaScript of the runtime (EM_ASM) is read from the program: its addresses are different in every program
    (function() {
      var x = Module['asm'], p = x['__start_em_asm'] && x['__start_em_asm'].value, e = x['__stop_em_asm'] && x['__stop_em_asm'].value;
      for (var k in ASM_CONSTS) delete ASM_CONSTS[k];
      while (p < e) {
        if (!HEAPU8[p]) { p++; continue; }
        var t = UTF8ToString(p), args = []; for (var i = 0; i < 16; i++) args.push('$' + i);
        ASM_CONSTS[p] = eval('(function(' + args.join(',') + '){' + t + '})');
        p += lengthBytesUTF8(t) + 1;
      }
    })();
    %s.forEach(function(n) { var f = Module['asm'][n]; Module['_' + n] = !f ? undefined : %s.indexOf(n) >= 0 ? Asyncify.callNow(f) : Asyncify.call(WebAssembly.promising(f)); });
    Module.startProgram = function() { return Asyncify.call(WebAssembly.promising(Module['asm']['main'] || Module['asm']['__main_argc_argv']))(0, 0); };''' % (json.dumps(events), json.dumps(at_once)))
    info = '  var info = {'
    text = replace(text, info, '''  %s.forEach(function(n) { if (wasmImports[n]) wasmImports[n] = new WebAssembly.Suspending(wasmImports[n]); });
  // a function which the page does not have: an error when it is called, not when the program starts
  wasmImports = new Proxy(wasmImports, { get: function(o, n) { return n in o ? o[n] : function() { abort('missing function: ' + String(n)); }; } });
''' % json.dumps(waits) + info)
    # ONSTART of mff runs after the main procedure, which can wait here
    start = replace(read(MFF + '/Web/mff.js'), 'addOnPostRun(function() {', '(Module.mffStart = function() {')
    write(OUT + '/program.js', text + '\n' + read(LIB + '/fb_rtlib.js') + '\n' + read(LIB + '/termlib_min.js') + '\n' + start)
    write(OUT + '/program.html', replace(read(MFF + '/Web/mff.html'), '{{{ SCRIPT }}}', '''<script>
/*PROGRAM*/
Module.noInitialRun = true;
Module.locateFile = function(path) { return /\\.wasm$/.test(path) ? vfbeProgram.program : path; };
vfbeProgram.resources.forEach(function(name) { Module.preRun.push(function() { FS.createPreloadedFile("/", name, encodeURIComponent(name), true, true); }); });
Module.onRuntimeInitialized = function() {
	// a program without mff has only its console, mff shows it itself (Form.bas)
	if (!Module["_ONSTART"]) document.getElementById("termContainer").style.display = "block";
	setTimeout(function() { Module.startProgram().then(function() { Module.mffStart(); }); }, 0);
};
document.write('<script src="' + vfbeProgram.base + 'program.js"><\\/script>');
</script>'''))
    exports = ('main __start_em_asm __stop_em_asm __main_argc_argv stackSave stackRestore stackAlloc __errno_location malloc free __wasm_call_ctors setThrew __funcs_on_exit fflush '
        'emscripten_builtin_memalign').split() + events
    link = ['--import-undefined', '--strip-debug'] + ['--export-if-defined=' + e for e in exports] + ['--export-table', '-z', 'stack-size=8388608', '--initial-memory=67108864',
        '--no-entry', '--max-memory=2147483648', '--global-base=1024', '--no-stack-first']
    write(OUT + '/kit.json', json.dumps({'imports': imports, 'link': link}))


PARTS = [('clang', build_clang), ('fbc', build_fbc), ('includes', build_includes), ('page', build_page)]
names = sys.argv[1:] or [n for n, f in PARTS]
for n in names:
    if n not in dict(PARTS):
        raise SystemExit('Unknown part: ' + n)
os.makedirs(OUT, exist_ok=True)
for n, f in PARTS:
    if n in names:
        print(n, flush=True)
        f()
print('Compilers/Web: %.1f MB' % (sum(os.path.getsize(os.path.join(d, f)) for d, s, fs in os.walk(OUT) for f in fs if f != 'clang.tgz') / 1048576))
