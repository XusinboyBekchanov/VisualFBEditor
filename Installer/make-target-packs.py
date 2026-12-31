#!/usr/bin/env python3
"""Writes the sections of the packages into Settings/TargetPacks.ini (#689).

GTK for Windows: the packages are the ones of MSYS2 (https://packages.msys2.org): the IDE downloads them from the server of MSYS2, the list has
their addresses, sizes and SHA-256 from the database of MSYS2. Run it again when GTK is updated there:

    curl -O https://repo.msys2.org/mingw/ucrt64/ucrt64.db
    python Installer/make-target-packs.py ucrt64.db

MSYS2 does not build GTK for 32-bit programs any more, its server still has the last packages. They are not in the database:
the newest ones up to the date are downloaded once, for their dependencies, sizes and SHA-256:

    python Installer/make-target-packs.py --server https://repo.msys2.org/mingw/mingw32/ 2025-10-31

The compiler: the files of the release which .github/workflows/target-packs.yml made (<target>-lib.tar.xz,
<target>-tools-<host>.tar.xz, <target>-gcc-<host>.tar.xz) and as, ld and gcc of MSYS2 for x86_64 on Windows (with ucrt64.db):

    python Installer/make-target-packs.py --release <folder of the files> <address of the release> <version of fbc> ucrt64.db

Python 3.9 or newer with zstd in PATH (the database is a .tar.zst), or a database unpacked with zstd -d."""
import datetime, hashlib, io, os, re, subprocess, sys, tarfile, tempfile, urllib.parse, urllib.request

ENVIRONMENTS = {'ucrt64': ('mingw-w64-ucrt-x86_64-', 64), 'mingw64': ('mingw-w64-x86_64-', 64), 'mingw32': ('mingw-w64-i686-', 32)}
# They have no files which a program needs when it runs
SKIPPED = {'tzdata', 'iso-codes', 'directx-headers', 'directxmath', 'gles-headers', 'egl-headers', 'cc-libs'}
LIST = os.environ.get('TARGETPACKS') or os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Settings', 'TargetPacks.ini')

def read_database(name):
    data = open(name, 'rb').read()
    if data[:4] == b'\x28\xb5\x2f\xfd':
        data = subprocess.run(['zstd', '-dc', name], capture_output=True, check=True).stdout
    packages = {}
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        for member in tar:
            if member.name.endswith('/desc'):
                fields = {}
                for block in tar.extractfile(member).read().decode().split('\n\n'):
                    lines = block.strip().split('\n')
                    fields[lines[0].strip('%')] = lines[1:]
                packages[fields['NAME'][0]] = fields
    return packages

def with_dependencies(packages, name):
    provided = {}
    for key, fields in packages.items():
        for item in fields.get('PROVIDES', []):
            provided.setdefault(item.split('=')[0], key)
    found, rest = [], [name]
    while rest:
        item = re.split('[<>=]', rest.pop(0))[0]
        item = item if item in packages else provided.get(item)
        if item and item not in found:
            found.append(item)
            rest += packages[item].get('DEPENDS', [])
    return found

def rules(environment):
    e = environment
    return ';'.join([
        f'{e}/bin/*.dll>bin/', f'{e}/bin/glib-compile-schemas.exe>bin/', f'{e}/bin/gdk-pixbuf-query-loaders.exe>bin/',
        f'{e}/bin/gspawn-*>bin/gspawn-', f'{e}/lib/*.dll.a>lib/', f'{e}/lib/gdk-pixbuf-2.0/*.dll>lib/gdk-pixbuf-2.0/',
        f'{e}/lib/gtk-*.dll>lib/gtk-', f'{e}/etc/*>etc/', f'{e}/share/glib-2.0/schemas/*>share/glib-2.0/schemas/',
        f'{e}/share/icons/*>share/icons/', f'{e}/share/themes/*>share/themes/', f'{e}/share/gtk-*>share/gtk-',
        f'{e}/share/mime/*>share/mime/', f'{e}/share/licenses/*>share/licenses/'])

def package_info(name):
    """The fields of .PKGINFO of a package file"""
    fields = {}
    pipe = subprocess.Popen(['zstd', '-dc', name], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) if name.endswith('.zst') else None
    with tarfile.open(fileobj=pipe.stdout, mode='r|') if pipe else tarfile.open(name, 'r|*') as tar:
        for member in tar:
            if member.name == '.PKGINFO':
                for line in tar.extractfile(member).read().decode().split('\n'):
                    key, found, value = line.partition(' = ')
                    if found:
                        fields.setdefault(key, []).append(value)
                break
    if pipe:
        pipe.kill()
    return fields

def read_server(address, until, wanted):
    """The packages of a folder of the server which the wanted ones need, the newest ones up to the date"""
    text = urllib.request.urlopen(address).read().decode()
    prefix = 'mingw-w64-i686-'
    files = {}
    for name, rest in re.findall(r'<a href="([^"]+\.pkg\.tar\.(?:zst|xz))"[^>]*>[^<]*</a>([^\n<]*)', text):
        name = urllib.parse.unquote(name)
        parts = re.fullmatch(r'(.+)-([^-]+)-([^-]+)-any\.pkg\.tar\.\w+', name)
        if not parts:
            continue
        date = re.search(r'\d\d-\w{3}-\d{4}', rest)
        date = datetime.datetime.strptime(date.group(), '%d-%b-%Y').date() if date else datetime.date.min
        version = [int(x) if x.isdigit() else -1 for x in re.findall(r'\d+|[a-z]+', parts[2] + '.' + parts[3])]
        if until is None or date <= until:
            files.setdefault(parts[1], []).append((date, version, name))
    packages, rest = {}, [prefix + x for x in wanted]
    with tempfile.TemporaryDirectory() as folder:
        while rest:
            item = re.split('[<>=]', rest.pop(0))[0]
            if item in packages or not item.startswith(prefix) or item[len(prefix):] in SKIPPED:
                continue
            if item not in files:
                print('not on the server:', item)
                continue
            name = max(files[item])[2]
            data = urllib.request.urlopen(address + urllib.parse.quote(name)).read()
            path = os.path.join(folder, 'package' + os.path.splitext(name)[1])
            with open(path, 'wb') as file:
                file.write(data)
            info = package_info(path)
            packages[item] = {'NAME': [item], 'VERSION': info['pkgver'], 'FILENAME': [name], 'CSIZE': [str(len(data))],
                              'SHA256SUM': [hashlib.sha256(data).hexdigest()], 'DEPENDS': info.get('depend', []), 'PROVIDES': info.get('provides', [])}
            rest += packages[item]['DEPENDS']
    return packages

TITLES = {'linux-x86': 'Linux 32-bit', 'linux-x86_64': 'Linux 64-bit', 'linux-arm': 'Linux ARM 32-bit', 'linux-aarch64': 'Linux ARM 64-bit',
          'freebsd-x86_64': 'FreeBSD 64-bit', 'win32': 'Windows 32-bit', 'win64': 'Windows 64-bit'}
MSYS2 = 'https://repo.msys2.org/mingw/ucrt64/'

def msys2_files(packages, name, rules_of):
    lines = []
    for item in with_dependencies(packages, 'mingw-w64-ucrt-x86_64-' + name):
        rule = rules_of(item[len('mingw-w64-ucrt-x86_64-'):])
        if rule:
            fields = packages[item]
            lines.append(f'{MSYS2}{fields["FILENAME"][0]}|{fields["CSIZE"][0]}|{fields["SHA256SUM"][0]}|{rule}')
    return lines

def release_sections(folder, address, version, database):
    """The sections of the targets: the libraries are the same for every host, as, ld and gcc are of the host"""
    packages = read_database(database)
    names = sorted(os.listdir(folder))
    def ours(name):
        data = open(os.path.join(folder, name), 'rb').read()
        return f'{address.rstrip("/")}/{name}|{len(data)}|{hashlib.sha256(data).hexdigest()}'
    def tools_rules(target):
        def rule(item):
            if item == 'x86_64-elf-binutils':
                return ';'.join(f'ucrt64/bin/x86_64-elf-{x}.exe>bin/{target}/{x}.exe' for x in ('as', 'ld', 'ar'))
            return '' if item in SKIPPED else f'ucrt64/bin/*.dll>bin/{target}/'
        return rule
    def gcc_rules(target):
        def rule(item):
            if item == 'x86_64-elf-gcc':
                gcc = packages['mingw-w64-ucrt-x86_64-x86_64-elf-gcc']['VERSION'][0].split('-')[0]
                cc1 = f'lib/gcc/x86_64-elf/{gcc}/'
                return f'ucrt64/bin/x86_64-elf-gcc.exe>bin/{target}/gcc.exe;ucrt64/{cc1}cc1.exe>bin/{cc1}cc1.exe'
            if item in SKIPPED or item.startswith('x86_64-elf-'):
                return ''
            gcc = packages['mingw-w64-ucrt-x86_64-x86_64-elf-gcc']['VERSION'][0].split('-')[0]
            return f'ucrt64/bin/*.dll>bin/{target}/>bin/lib/gcc/x86_64-elf/{gcc}/'
        return rule
    for target, title in TITLES.items():
        library = f'{target}-lib.tar.xz'
        if library not in names:
            continue
        needs = f'bin/{target}/as{{exe}};bin/{target}/ld{{exe}};lib/{target}/libfb.a'
        needs += f';lib/{target}/crt2.o;lib/{target}/libkernel32.a' if target.startswith('win') else f';lib/{target}/crt1.o;lib/{target}/crtbegin.o;lib/{target}/libc.so'
        for kind in ('tools', 'gcc'):
            suffix = '-gcc' if kind == 'gcc' else ''
            name = ('gcc: ' if suffix else '') + title
            found = {}
            for file in names:
                match = re.fullmatch(re.escape(f'{target}-{kind}-') + r'(.+)\.tar\.xz', file)
                if match:
                    found[match[1]] = [ours(file)]
            notes = 'GNU binutils and GCC (GNU GPL 3), libraries of FreeBASIC (GNU LGPL 2), files of the system: share/licenses'
            if target in ('linux-x86', 'linux-x86_64', 'freebsd-x86_64') and 'windows' not in found:
                found['windows'] = msys2_files(packages, 'x86_64-elf-' + ('gcc' if suffix else 'binutils'), (gcc_rules if suffix else tools_rules)(target))
            for host, files in sorted(found.items()):
                lines = [f'[{target}{suffix}@{host}]', f'Title={name}', f'Notes={notes}']
                if not suffix:
                    lines += [f'Compiler={version}', f'Needs={needs}']
                    files = [ours(library)] + files
                lines += [f'File{i}={x}' for i, x in enumerate(files, 1)]
                yield f'{target}{suffix}@{host}', '\n'.join(lines) + '\n'

def section(packages, environment, version):
    prefix, bits = ENVIRONMENTS[environment]
    main = packages.get(f'{prefix}gtk{version}')
    if not main:
        return None
    lines = [f'[gtk{version}-win{bits}]', f'Title=GTK {main["VERSION"][0].split("-")[0]} for Windows {bits}-bit',
             'Notes=MSYS2 (packages.msys2.org), GNU LGPL and other free licences: share/licenses',
             f'Rules={rules(environment)}']
    number = 0
    for name in with_dependencies(packages, prefix + f'gtk{version}'):
        if name[len(prefix):] in SKIPPED:
            continue
        fields = packages[name]
        number += 1
        lines.append(f'File{number}=https://repo.msys2.org/mingw/{environment}/{fields["FILENAME"][0]}|{fields["CSIZE"][0]}|{fields["SHA256SUM"][0]}')
    return f'gtk{version}-win{bits}', '\n'.join(lines) + '\n'

def write_section(text, title, body):
    start = text.find(f'[{title}]\n')
    if start < 0:
        text = text.rstrip('\n') + '\n\n' + body
    else:
        end = text.find('\n[', start)
        text = text[:start] + body + (text[end:] if end >= 0 else '')
    print(title, body.count('\nFile'), 'files')
    return text

def main():
    text = open(LIST, encoding='utf-8', newline='').read().replace('\r\n', '\n')
    arguments = sys.argv[1:]
    if arguments[:1] == ['--release']:
        for title, body in release_sections(*arguments[1:5]):
            text = write_section(text, title, body)
    else:
        sources = []
        if arguments[:1] == ['--server']:
            until = datetime.date.fromisoformat(arguments[2]) if len(arguments) > 2 else None
            sources.append(('mingw32', read_server(arguments[1], until, ('gtk2', 'gtk3', 'gtk4'))))
        else:
            sources += [(os.path.basename(name).split('.')[0], read_database(name)) for name in arguments]
        for environment, packages in sources:
            for version in (2, 3, 4):
                result = section(packages, environment, version)
                if result:
                    text = write_section(text, *result)
    open(LIST, 'w', encoding='utf-8', newline='').write(text.replace('\n', '\r\n'))

main()
