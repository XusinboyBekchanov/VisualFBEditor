# Makes Compilers/iOS: the compiler of the iOS IDE which works on the device (ProgramHost.m runs it in a WebView), and
# bridge_gen.h: the functions of Apple/mffApple.bi for the programs.
#   python src/iOSCompiler/build.py
# It takes fbc, clang and the libraries from Compilers/Web (src/WebCompiler/build.py makes it, it has to be there), the
# includes of mff are the ones of this folder. Needed again after a change of mff.
# The folder goes into the bundle of the IDE (VisualFBEditor.app/Compiler).
import glob, json, os, re, shutil, struct

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.dirname(os.path.dirname(HERE))
WEB = ROOT + '/Compilers/Web'
OUT = ROOT + '/Compilers/iOS'
MFF = ROOT + '/Controls/MyFbFramework/mff'


def read(path):
    with open(path, encoding='utf-8-sig') as f:
        return f.read()


def write(path, text):
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)


def replace(text, old, new):
    if text.count(old) != 1:
        raise SystemExit('The text to change was found %d times: %s' % (text.count(old), old.strip()[:80]))
    return text.replace(old, new)


def build_bridge():
    # A view is a number in the program (the table of bridge.c), a control a pointer of its memory, which the host only
    # gives back with the events
    types = {'Any Ptr': 0, 'Const ZString Ptr': 0, 'Long': 0, 'Single': 0, 'Double': 0, 'Long Ptr': 0, 'Any Ptr Ptr': 0, 'ZString Ptr': 0}
    functions, table, skip = [], [], False
    for line in read(MFF + '/Apple/mffApple.bi').splitlines():
        s = line.strip()
        if s.startswith('#ifdef __USE_COCOA__'):
            skip = True
        if s.startswith('#endif'):
            skip = False
        m = re.match(r"Declare (Sub|Function) (\w+)\((.*?)\)(?: As (.+?))?\s*(?:'.*)?$", s)
        if not m or skip:
            continue
        kind, name, params, result = m.groups()
        args, lists = [], ''
        for i, p in enumerate([x for x in params.split(',') if x.strip()]):
            pname, ptype = re.match(r'\s*ByVal (\w+) As (.+?)\s*$', p).groups()
            if ptype not in types:
                raise SystemExit(line)
            if ptype == 'Const ZString Ptr':
                args.append('STR(%d)' % i)
            elif ptype == 'Any Ptr' and pname in ('Id', 'Parent', 'Child', 'Page') and name not in ('mffTimerStart', 'mffTimerStop'):
                args.append('VIEW(%d)' % i)
            elif ptype == 'Any Ptr' and pname in ('Ctrl', 'Id'):
                args.append('RAW(%d)' % i)
            elif ptype in ('Any Ptr', 'Long Ptr'):
                args.append('MEM(%d)' % i)
            elif ptype == 'Any Ptr Ptr':
                lists = 'void **l_ = VIEWS(%d); ' % i
                args.append('l_')
            else:
                args.append('a[%d].%s' % (i, {'Long': 'i32', 'Single': 'f', 'Double': 'd'}[ptype]))
        call = '%s(%s)' % (name, ', '.join(args))
        if result is None:
            body = call + ';'
        elif result == 'Long':
            body = 'RET(uint32_t, %s)' % call
        elif result == 'Any Ptr':
            body = 'RET(uint32_t, %s)' % ('(uint32_t)(uintptr_t)' + call if name == 'mffViewControl' else ('newview' if name == 'mffViewCreate' else 'handle') + '(' + call + ')')
        elif result == 'ZString Ptr':
            body = 'RET(uint32_t, give(%s, 1))' % call
        elif result == 'Const ZString Ptr':
            body = 'RET(uint32_t, give((char *)%s, 0))' % call
        else:
            raise SystemExit(line)
        if name in ('mffViewFree', 'mffPageFree'):
            body = 'uint32_t a0 = a[0].u32; ' + body + ' drop(a0);'
        elif name == 'mffAppRun':
            body = '(void)a; app_run();'
        elif name == 'mffAppTerminate':
            body = '(void)a; app_end(0);'
        elif name == 'mffTimerStart':
            body = 'timer(a[0].u32, 1); ' + body
        elif name == 'mffTimerStop':
            body = 'timer(a[0].u32, 0); ' + body
        if lists:
            body = lists + body + ' free(l_);'
        if 'STR(' in body:
            body = 'Strs k_ = {.n = 0}; ' + body + ' freestrs(&k_);'
        functions.append('static void h_%s(wval *a) { %s%s }' % (name, '' if re.search(r'\ba\b|\(\d\)', body) else '(void)a; ', body))
        table.append('\t{"%s", h_%s},' % (name, name))
    write(HERE + '/bridge_gen.h', '/* Made by build.py from Apple/mffApple.bi */\n' + '\n'.join(functions) +
        '\nstatic const struct { const char *name; whost f; } mffHost[] = {\n' + '\n'.join(table) + '\n};\n')
    print(len(table), 'functions')


def build_includes():
    with open(WEB + '/inc.bin', 'rb') as f:
        data = f.read()
    size = struct.unpack('<I', data[:4])[0]
    files, p = {}, 4 + size
    for name, length in json.loads(data[4:4 + size]):
        if '/MyFbFramework/' not in name:
            files[name] = data[p:p + length]
        p += length
    for f in glob.glob(MFF + '/*.b*') + glob.glob(MFF + '/DarkMode/*.b*') + glob.glob(MFF + '/Apple/*.bi'):
        with open(f, 'rb') as g:
            files['/Controls/MyFbFramework/mff/' + os.path.relpath(f, MFF).replace('\\', '/')] = g.read()
    names = json.dumps([[n, len(files[n])] for n in sorted(files)]).encode()
    with open(OUT + '/inc.bin', 'wb') as f:
        f.write(struct.pack('<I', len(names)) + names + b''.join(files[n] for n in sorted(files)))


def build_page():
    libraries = json.loads(re.search(r'const libraries = (\[.*?\]);', read(HERE + '/../WebCompiler/worker.js')).group(1))
    for name in ['fbc.js', 'fbc.wasm'] + libraries:
        shutil.copy(WEB + '/' + name, OUT)
    shutil.rmtree(OUT + '/clang', ignore_errors=True)
    shutil.copytree(WEB + '/clang', OUT + '/clang')
    shutil.copy(HERE + '/index.html', OUT)
    events = sorted(set(re.findall(r'program_(On\w+)\(', read(HERE + '/bridge.h'))))
    link = '--no-entry --import-undefined --strip-debug --export-table -z stack-size=1048576 --initial-memory=16777216 --max-memory=1073741824 --global-base=1024 --no-stack-first'.split()
    link += ['--export-if-defined=' + e for e in ['mff' + e for e in events] + ['main', '__main_argc_argv', '__wasm_call_ctors', 'malloc', 'free', 'fflush']]
    write(OUT + '/kit.json', json.dumps({'imports': [], 'link': link}))
    # The worker of the Web IDE, without its page: the program itself is the answer
    w = read(HERE + '/../WebCompiler/worker.js')
    w = replace(w, 'get("program.html").then((r) => r.text())', '""')
    w = replace(w, '"-gen", "gcc", "-r",', '"-gen", "gcc", "-r", "-d", "__USE_UIKIT__",')
    # Compiled resources are only for Windows
    w = replace(w, '		else if (/\\.bas$/i.test(w)) modules.push(w);', '		else if (/\\.(rc|res|xpm)$/i.test(w)) continue;\n		else if (/\\.bas$/i.test(w)) modules.push(w);')
    a, b = w.index('	// The files of the page: the programs'), w.index('	notes.push("Compiled in the browser:')
    w = w[:a] + w[b:]
    w = replace(w, 'Compiled in the browser:', 'Compiled on the device:')
    w = replace(w, 'return { answer: answer(true, url, ""), missing };', 'return { answer: answer(true, "", ""), missing, program };')
    write(OUT + '/worker.js', w)


os.makedirs(OUT, exist_ok=True)
build_bridge()
build_includes()
build_page()
print('Compilers/iOS: %.1f MB' % (sum(os.path.getsize(os.path.join(d, f)) for d, s, fs in os.walk(OUT) for f in fs) / 1048576))
