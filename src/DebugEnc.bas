'#########################################################
'#  DebugEnc.bas                                         #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################

'Edit and Continue of the Integrated IDE Debugger (Windows: -gen gas64/gas -g or -gen gcc -g -O0,
'Linux x86-64: -gen gas64 -g or -gen gcc -g -O0, macOS x86-64: -gen gas64 -g, macOS arm64: -gen gcc -g -O0)

'Debug > Apply Code Changes, while the program is stopped (step, breakpoint):
' 1. The changed files are saved, every module (.bas given to fbc) with a changed file (itself or an included file)
'    is compiled again with the options of the program (fbc -c) to an object file (COFF, Linux: ELF).
' 2. The debug data (.dbgdat, .dbgstr) of the module in the program and of the object are compared: a procedure with
'    another signature, a changed Type/Enum or a shared/static variable of another type cannot be applied.
' 3. The object is loaded in the program (VirtualAllocEx near the program, Linux: mmap made by the program with
'    ptrace, relocations). The procedures which are not
'    changed and the shared/static variables are those of the program, only the changed procedures are new.
' 4. The first instruction of every changed procedure jumps to the new one (jmp rel32): every call (also with a pointer
'    to the procedure or a virtual method) runs the new code.
' 5. The debug data of the new procedures goes to the tables of the debugger (procedures, lines, variables).
' 6. When the current line is in a changed procedure with the same frame (same local variables), the execution goes on
'    at the same line of the new procedure (also in the code of the main module); otherwise the current call of the
'    procedure ends with the old code.

#ifdef __USE_ENC__

'the program is 32-bit (the 64-bit IDE debugs it in WOW64)
#ifndef __FB_WIN32__
	#define ENC_T32 False 'Linux: x86-64
	#define CopyMemory(d, s, n) memcpy(d, s, n)
#elseif defined(__FB_64BIT__)
	#define ENC_T32 CBool(dbgT32)
#else
	#define ENC_T32 True
#endif

'macOS arm64: the instructions of 4 bytes (b imm26, adrp + add/ldr), W^X (the code read and execute, the data read and write)
#if defined(__FB_DARWIN__) AndAlso defined(__FB_ARM__)
	#define ENC_A64
	#define ENC_MACLIB "darwin-aarch64"
#else
	#define ENC_MACLIB "darwin-x86_64"
#endif

'the names of the files: in lower case on Windows (the case of the names on Linux)
#ifdef __FB_WIN32__
	#define enc_lc(s) LCase(s)
#else
	#define enc_lc(s) (s)
#endif

Type EncStab
	cod As Long
	desc As Long
	value As LongInt
	s As String
	sym As Long = -1 'object: the symbol of the relocation of the value
End Type

Type EncLine
	nu As Long
	fl As String 'file (key)
	ofs As LongInt
End Type

Type EncProc
	key As String    'name in the debug data (NAME, main, {MODLEVEL}, mangled name)
	stab As String   'NAME:F9
	sig As String    'parameters
	frame As String  'local variables (offsets) and size of the frame
	fl As String     'file of the procedure
	nu As Long       'line of Sub/Function
	lastnu As Long   'last line in its file
	adr As LongInt
	sym As Long = -1
	ismain As Boolean
	ln(Any) As EncLine
	nln As Long
	s0 As Long       'first and last stab
	s1 As Long
	changed As Boolean
	oldi As Long = -1
End Type

Type EncVar
	key As String 'procedure|NAME (static) or |NAME (shared)
	stab As String
	adr As LongInt
	sym As Long = -1
End Type

Type EncModule
	dir As String  'folder of the compilation
	file As String 'file as given to fbc
	key As String  'full path in lower case
	pr(Any) As EncProc
	npr As Long
	vr(Any) As EncVar
	nvr As Long
	types As String
	files As String '|key|key|: the module and its included files
End Type

Type EncSec
	nm As String
	dat As String
	chr As ULong
	ofs As LongInt = -1 'offset in the memory of the module (-1: not loaded)
	praw As ULong 'its data in the file
	relofs(Any) As ULong
	relsym(Any) As ULong
	reltyp(Any) As UShort
	reladd(Any) As LongInt 'arm64 Mach-O: the addend (ARM64_RELOC_ADDEND) of a relocation of an instruction
	nrel As Long
End Type

Type EncSym
	nm As String
	value As ULong
	sec As Long
	kls As Long
	adr As LongInt
	isvar As Boolean
	fixed As Boolean 'address given (old procedure, variable of the program)
	got As Long 'arm64 Mach-O: its slot of the GOT of the module + 1 (0: none)
End Type

'A variable of the new module that is the one of the program: [s0, s1) in the section sec -> target
'(the debug data and the code give it as section + offset, e.g. .bss+8, so the section symbol is not changed)
Type EncAlias
	sec As Long
	s0 As LongInt
	s1 As LongInt
	target As LongInt
End Type

Type EncPlan
	al(Any) As EncAlias
	nal As Long
	oldm As Long
	nm As EncModule
	st(Any) As EncStab
	nst As Long
	sec(Any) As EncSec
	nsec As Long
	sym(Any) As EncSym
	nsym As Long
	textsec As Long
	base As LongInt
	size As LongInt
	raw As String 'the object file
	is32 As Boolean 'COFF i386 (-gen gas, 32-bit -gen gcc)
	ismacho As Boolean 'Mach-O object (macOS)
	codeofs As LongInt 'arm64: the code of the module from here (pages read and execute), the data before it
	'ELF (-gen gcc, GOTPCREL): the GOT of the module after its sections, a slot for every relocation
	ngot As Long
	ngotused As Long
	gotofs As LongInt
	got As String
	'Linux: the functions of the shared libraries (far from the module): jmp [rip] to their address, 16 bytes each
	nstub As Long
	stubofs As LongInt
	stub As String
End Type

Type EncFileMap
	key As String
	na As Long
	nb As Long
	mp(Any) As Long     'new line of an old line, 0: changed/deleted
	ins(Any) As Boolean 'new line without old line
	newtxt As String
End Type

Type EncXSym
	nm As String
	adr As LongInt
	kls As Long
	fl As String
End Type

Dim Shared As LongInt encexebase, encimgend, encnexthint
Dim Shared As EncModule encmods(Any)
Dim Shared As Long encnmods = -1
Dim Shared As String encsnapkey(Any), encsnaptxt(Any)
Dim Shared As Long encnsnap
Dim Shared As EncFileMap encfm(Any)
Dim Shared As Long encnfm
Dim Shared As EncXSym encx(Any)
Dim Shared As Long encnx = -1

Private Function enc_full(ByRef p As String) As String
	#ifdef __FB_WIN32__
		Dim As WString * 1024 w = p, f
		If GetFullPathNameW(@w, 1024, @f, NULL) = 0 Then f = w
		Dim As String s = LCase(f)
		For i As Integer = 0 To Len(s) - 1
			If s[i] = Asc("/") Then s[i] = Asc("\")
		Next
		Return s
	#else
		'Linux: the full path without . and .. (the case of the names is kept)
		If p = "" Then Return ""
		Dim As String s = p, r, part
		If Left(s, 1) <> "/" Then s = CurDir & "/" & s
		Dim As Long i = 2, q
		Do
			q = InStr(i, s, "/")
			part = IIf(q = 0, Mid(s, i), Mid(s, i, q - i))
			If part = ".." Then
				If InStrRev(r, "/") > 0 Then r = Left(r, InStrRev(r, "/") - 1)
			ElseIf part <> "" AndAlso part <> "." Then
				r &= "/" & part
			End If
			If q = 0 Then Exit Do
			i = q + 1
		Loop
		If r = "" Then r = "/"
		Return r
	#endif
End Function

'Linux: a section of an ELF file (in d): offset and size in the file, False not found
Private Function enc_elf_sec(ByRef d As String, ByRef nm As String, ByRef ofs As LongInt, ByRef sz As LongInt) As Boolean
	If Len(d) < 64 OrElse Left(d, 4) <> Chr(&h7F) & "ELF" Then Return False
	Dim As UByte Ptr b = StrPtr(d)
	Dim As ULongInt shoff = *Cast(ULongInt Ptr, b + &h28)
	Dim As Long shnum = *Cast(UShort Ptr, b + &h3C), shstrndx = *Cast(UShort Ptr, b + &h3E)
	If shoff = 0 OrElse shoff + shnum * 64 > Len(d) OrElse shstrndx >= shnum Then Return False
	Dim As ULongInt stroff = *Cast(ULongInt Ptr, b + shoff + shstrndx * 64 + &h18)
	For i As Long = 1 To shnum - 1
		Dim As UByte Ptr h = b + shoff + i * 64
		If stroff + *Cast(ULong Ptr, h) >= Len(d) Then Continue For
		If *Cast(ZString Ptr, b + stroff + *Cast(ULong Ptr, h)) = nm Then
			ofs = *Cast(ULongInt Ptr, h + &h18): sz = *Cast(ULongInt Ptr, h + &h20)
			Return ofs + sz <= Len(d)
		End If
	Next
	Return False
End Function

Private Function enc_key(ByRef d As String, ByRef f As String) As String
	If Mid(f, 2, 1) = ":" OrElse Left(f, 1) = "\" OrElse Left(f, 1) = "/" Then Return enc_full(f)
	Return enc_full(d & f)
End Function

Private Function enc_readfile(ByRef fname As String, ByRef txt As String) As Boolean
	Dim As Long f = FreeFile
	If Open(fname For Binary Access Read As #f) <> 0 Then Return False
	txt = Space(LOF(f))
	If Len(txt) Then Get #f, , txt
	Close #f
	Return True
End Function

'LT_0006:9 --> LT_:9 (the numbers of the temporary variables change with the code)
Private Function enc_norm(ByRef s As String) As String
	Dim As Long p = InStr(s, "LT_")
	If p = 0 Then Return s
	Dim As Long q = p + 3
	While q <= Len(s) AndAlso InStr("0123456789ABCDEFabcdef", Mid(s, q, 1)) > 0
		q += 1
	Wend
	Return Left(s, p + 2) & Mid(s, q)
End Function

'push rbp / mov rbp, rsp / sub rsp, N (gcc: add rsp, -N): N (-1 another prologue)
Private Function enc_frame_size(b As UByte Ptr) As Long
	#ifdef ENC_A64
		'arm64 (clang -O0): sub sp, sp, #N (also lsl 12) and stp x29, x30, [sp, #-N]! in the first 4 instructions. The
		'first byte of an instruction can be CC (a breakpoint of the debugger, DebugMac.bi dbgmac_read): not checked
		Dim As Long fs = -1
		For k As Long = 0 To 3
			Dim As ULong ins = *Cast(ULong Ptr, b + k * 4)
			If (ins And &hFF800300) = &hD1000300 Then 'sub sp, sp, #imm12 {, lsl 12}
				Dim As Long imm = (ins Shr 10) And &hFFF
				If (ins And &h400000) <> 0 Then imm Shl= 12
				If fs < 0 Then fs = 0
				fs += imm
			ElseIf (ins And &hFFC00300) = &hA9800300 Then 'stp Xt1, Xt2, [sp, #imm7 * 8]! (pre-index)
				Dim As Long imm7 = (ins Shr 15) And &h7F
				If imm7 >= 64 Then imm7 -= 128
				If fs < 0 Then fs = 0
				fs -= imm7 * 8
			End If
		Next
		Return fs
	#endif
	If b[1] = &h48 AndAlso b[2] = &h89 AndAlso b[3] = &hE5 Then
		If b[4] = &h48 AndAlso b[5] = &h81 AndAlso b[6] = &hEC Then Return *Cast(Long Ptr, b + 7)
		If b[4] = &h48 AndAlso b[5] = &h83 AndAlso b[6] = &hEC Then Return b[7]
		If b[4] = &h48 AndAlso b[5] = &h81 AndAlso b[6] = &hC4 Then Return -*Cast(Long Ptr, b + 7) 'gcc: add rsp, -N
		If b[4] = &h48 AndAlso b[5] = &h83 AndAlso b[6] = &hC4 Then Return -CLng(CByte(b[7]))
		Return 0
	End If
	If (b[1] = &h89 AndAlso b[2] = &hE5) OrElse (b[1] = &h8B AndAlso b[2] = &hEC) Then '32-bit: mov ebp, esp
		If b[3] = &h81 AndAlso b[4] = &hEC Then Return *Cast(Long Ptr, b + 5)
		If b[3] = &h83 AndAlso b[4] = &hEC Then Return b[5]
		Return 0
	End If
	Return -1
End Function

'=========================== Debug data -> procedures, lines, variables of a module ===========================
Private Sub enc_mod_build(st() As EncStab, i0 As Long, i1 As Long, ByRef md As EncModule)
	Dim As Long p = -1, lastp = -1 'lastp: the procedure which ended (its Static variables come after its end)
	Dim As String curfl, d, nm
	md.npr = 0: md.nvr = 0: md.types = "": md.files = ""
	For i As Long = i0 To i1
		Select Case st(i).cod
		Case 100
			If st(i).s <> "" Then
				If Right(st(i).s, 1) = "\" OrElse Right(st(i).s, 1) = "/" Then
					d = st(i).s
				Else
					md.dir = d: md.file = st(i).s: md.key = enc_key(d, st(i).s)
					curfl = md.key
					md.files &= "|" & curfl & "|"
				End If
			End If
		Case 132
			curfl = enc_key(d, st(i).s)
			If InStr(md.files, "|" & curfl & "|") = 0 Then md.files &= "|" & curfl & "|"
		Case 36
			If st(i).desc <> 0 AndAlso st(i).s <> "" Then
				p = md.npr: md.npr += 1
				If p > UBound(md.pr) Then ReDim Preserve md.pr(p * 2 + 8)
				md.pr(p).key = Left(st(i).s, InStr(st(i).s, ":") - 1)
				md.pr(p).stab = st(i).s
				md.pr(p).sig = "": md.pr(p).frame = ""
				md.pr(p).nu = st(i).desc
				md.pr(p).lastnu = st(i).desc
				md.pr(p).fl = curfl
				md.pr(p).adr = st(i).value
				md.pr(p).sym = st(i).sym
				md.pr(p).ismain = (md.pr(p).key = "main" OrElse md.pr(p).key = "{MODLEVEL}" OrElse Left(md.pr(p).key, 9) = "fb_ctor__")
				md.pr(p).nln = 0
				md.pr(p).s0 = i: md.pr(p).s1 = i
				md.pr(p).changed = False: md.pr(p).oldi = -1
			ElseIf st(i).desc = 0 AndAlso p >= 0 Then
				md.pr(p).s1 = i
				lastp = p
				p = -1
			End If
		Case 68
			If p >= 0 AndAlso st(i).value <> 0 Then
				With md.pr(p)
					'the file of the procedure comes after its stab (132): the one of its first line
					If .nln = 0 AndAlso Not .ismain Then .fl = curfl: .lastnu = .nu
					If .nln > UBound(.ln) Then ReDim Preserve .ln(.nln * 2 + 16)
					.ln(.nln).nu = st(i).desc
					.ln(.nln).fl = curfl
					.ln(.nln).ofs = st(i).value
					.nln += 1
					If curfl = .fl AndAlso st(i).desc > .lastnu Then .lastnu = st(i).desc
				End With
			End If
		Case 160
			#ifdef __FB_WIN32__
				If p >= 0 Then md.pr(p).sig &= st(i).s & "@" & st(i).value & ";"
			#else
				'Linux x86-64: the procedure puts its parameters (given in registers) in its frame, under the local variables
				'(-gen gcc): their place is a part of the frame (changed: the current call ends with the old code), not of the
				'declaration
				If p >= 0 Then md.pr(p).sig &= st(i).s & ";": md.pr(p).frame &= st(i).s & "@" & st(i).value & ";"
			#endif
		Case 128
			If InStr(st(i).s, ":t") > 0 OrElse InStr(st(i).s, ":T") > 0 Then
				md.types &= st(i).s & Chr(10)
			ElseIf p >= 0 Then
				md.pr(p).frame &= enc_norm(st(i).s) & "@" & st(i).value & ";"
			End If
		Case 32, 38, 40
			nm = Left(st(i).s, InStr(st(i).s, ":") - 1)
			If md.nvr > UBound(md.vr) Then ReDim Preserve md.vr(md.nvr * 2 + 16)
			With md.vr(md.nvr)
				Dim As Long pp = IIf(p >= 0, p, lastp)
				If pp >= 0 AndAlso InStr(st(i).s, ":V") > 0 Then .key = md.pr(pp).key & "|" & nm Else .key = "|" & nm
				.stab = st(i).s
				.adr = st(i).value
				.sym = st(i).sym
			End With
			md.nvr += 1
		End Select
	Next
	'Procedures made by the compiler (Let, Constructor, Destructor of a Type) have no lines: no file of the source,
	'else their line (the one of the Type in its file) was taken in the file of the module
	For i As Long = 0 To md.npr - 1
		If md.pr(i).nln = 0 AndAlso Not md.pr(i).ismain Then md.pr(i).fl = ""
	Next
End Sub

Private Function enc_find_proc(ByRef md As EncModule, ByRef key As String) As Long
	For i As Long = 0 To md.npr - 1
		If md.pr(i).key = key Then Return i
	Next
	Return -1
End Function

Private Function enc_find_var(ByRef md As EncModule, ByRef key As String) As Long
	For i As Long = 0 To md.nvr - 1
		If md.vr(i).key = key Then Return i
	Next
	Return -1
End Function

'the string of a stab: in the strings of its module (base)
Private Function enc_str(ByRef strs As String, ofs As LongInt) As String
	If ofs < 0 OrElse ofs >= Len(strs) Then Return ""
	Return *Cast(ZString Ptr, StrPtr(strs) + ofs)
End Function

'The STABS made from the DWARF (-gen gcc) by DebugDwarf.bas (dwcap*)
Private Sub enc_dw_take(st() As EncStab, ByRef nst As Long)
	ReDim st(dwcapnb)
	nst = dwcapnb
	For i As Long = 0 To dwcapnb - 1
		st(i).cod = dwcapcod(i): st(i).desc = dwcapdesc(i): st(i).value = dwcapval(i): st(i).s = dwcaps(i): st(i).sym = -1
	Next
	Erase dwcapcod, dwcapdesc, dwcapval, dwcaps
	dwcapnb = 0
End Sub

'=========================== The modules of the program (debug data in its memory) ===========================
Declare Sub enc_exe_build(st() As EncStab, nst As Long, mstart() As Long, nmod As Long)
Declare Function enc_exe_modules_dwarf(ByRef er As String) As Boolean
Declare Function enc_exe_modules_stab32(pe As ULong, optsz As Long, nsec As Long, ByRef er As String) As Boolean

#ifdef __FB_DARWIN__
'macOS: the end of the program (its segments, without __PAGEZERO) and a section of the Mach-O file in d (offset and
'size in the file, size 0: not found)
Private Sub enc_macho_exe(ByRef d As String, ByRef secnm As String, ByRef ofs As LongInt, ByRef sz As LongInt)
	ofs = 0: sz = 0
	If Len(d) < 32 OrElse *Cast(ULong Ptr, StrPtr(d)) <> &hFEEDFACF Then Exit Sub
	Dim As UByte Ptr b = StrPtr(d)
	Dim As Long ncmds = *Cast(ULong Ptr, b + 16)
	Dim As ULongInt o = 32
	For c As Long = 1 To ncmds
		If o + 72 > Len(d) Then Exit For
		Dim As ULong cmd = *Cast(ULong Ptr, b + o), cmdsize = *Cast(ULong Ptr, b + o + 4)
		If cmd = &h19 Then
			Dim As ZString * 17 sg
			For k As Long = 0 To 15: sg[k] = b[o + 8 + k]: Next
			Dim As LongInt e = *Cast(LongInt Ptr, b + o + 24) + *Cast(LongInt Ptr, b + o + 32)
			If sg <> "__PAGEZERO" AndAlso e > encimgend Then encimgend = e
			Dim As Long nsects = *Cast(ULong Ptr, b + o + 64)
			For s As Long = 0 To nsects - 1
				Dim As UByte Ptr h = b + o + 72 + s * 80
				If h + 80 > b + Len(d) Then Exit For
				Dim As ZString * 17 sn
				For k As Long = 0 To 15: sn[k] = h[k]: Next
				'(gas64 of fbc 1.20: Mach-O names without the dot, dbgdat and dbgstr)
				If (sn = secnm OrElse "." & sn = secnm) AndAlso sz = 0 Then
					ofs = *Cast(ULong Ptr, h + 48): sz = *Cast(ULongInt Ptr, h + 40)
					If ofs + sz > Len(d) Then ofs = 0: sz = 0
				End If
			Next
		End If
		o += cmdsize
	Next
End Sub
#endif

Private Function enc_exe_modules(ByRef er As String) As Boolean
	#ifdef __FB_DARWIN__
		'macOS: .dbgdat and .dbgstr of the Mach-O file of the program (without ASLR: the same addresses in its memory)
		Dim As String fd
		If enc_readfile(exename, fd) = False OrElse Len(fd) < 32 Then er = ML("File not found") & ": " & exename: Return False
		Dim As LongInt dofs, dsz, sofs, ssz
		encimgend = 0
		enc_macho_exe(fd, ".dbgdat", dofs, dsz)
		enc_macho_exe(fd, ".dbgstr", sofs, ssz)
		If dsz = 0 OrElse ssz = 0 Then Return enc_exe_modules_dwarf(er)
		Dim As Long datsz = dsz
		Dim As String dat = Mid(fd, dofs + 1, dsz), strs = Mid(fd, sofs + 1, ssz)
		fd = ""
	#elseif Not defined(__FB_WIN32__)
		'Linux: .dbgdat and .dbgstr of the file of the program (not moved: the same addresses in its memory), the end of
		'the program from its segments (PT_LOAD)
		Dim As String fd
		If enc_readfile(exename, fd) = False OrElse Len(fd) < 64 OrElse Left(fd, 4) <> Chr(&h7F) & "ELF" Then er = ML("File not found") & ": " & exename: Return False
		Dim As UByte Ptr fb = StrPtr(fd)
		Dim As ULongInt phoff = *Cast(ULongInt Ptr, fb + &h20)
		Dim As Long phentsize = *Cast(UShort Ptr, fb + &h36), phnum = *Cast(UShort Ptr, fb + &h38)
		encimgend = 0
		For i As Long = 0 To phnum - 1
			Dim As UByte Ptr ph = fb + phoff + i * phentsize
			If ph + 56 > fb + Len(fd) Then Exit For
			If *Cast(ULong Ptr, ph) = 1 Then 'PT_LOAD
				Dim As LongInt e = *Cast(LongInt Ptr, ph + &h10) + *Cast(LongInt Ptr, ph + &h28)
				If e > encimgend Then encimgend = e
			End If
		Next
		Dim As LongInt dofs, dsz, sofs, ssz
		If enc_elf_sec(fd, ".dbgdat", dofs, dsz) = False OrElse enc_elf_sec(fd, ".dbgstr", sofs, ssz) = False Then Return enc_exe_modules_dwarf(er)
		Dim As Long datsz = dsz
		Dim As String dat = Mid(fd, dofs + 1, dsz), strs = Mid(fd, sofs + 1, ssz)
		fd = ""
	#else
	Dim As ULong pe, va, vsz, datva, datsz, strva, strsz
	Dim As UShort nsec, optsz
	Dim As ZString * 9 secnm
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + &h3C)), @pe, 4, 0)
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + pe + 6)), @nsec, 2, 0)
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + pe + 20)), @optsz, 2, 0)
	Dim As ULong imgsz
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + pe + 24 + 56)), @imgsz, 4, 0)
	encimgend = encexebase + imgsz
	For i As Long = 0 To nsec - 1
		Dim As LongInt sh = encexebase + pe + 24 + optsz + i * 40
		secnm = String(9, 0)
		ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(sh)), @secnm, 8, 0)
		ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(sh + 8)), @vsz, 4, 0)
		ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(sh + 12)), @va, 4, 0)
		If secnm = ".dbgdat" Then datva = va: datsz = vsz
		If secnm = ".dbgstr" Then strva = va: strsz = vsz
	Next
	If ENC_T32 Then Return enc_exe_modules_stab32(pe, optsz, nsec, er)
	If datva = 0 OrElse strva = 0 Then Return enc_exe_modules_dwarf(er)
	Dim As String dat = String(datsz, 0), strs = String(strsz, 0)
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + datva)), StrPtr(dat), datsz, 0)
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + strva)), StrPtr(strs), strsz, 0)
	#endif
	Dim As Long n = datsz \ 16, nst = 0
	Dim As EncStab st(n)
	Dim As LongInt strbase = 0, maxend = 0
	Dim As Long mstart(Any), nmod = 0
	For i As Long = 0 To n - 1
		Dim As ULongInt full = *Cast(ULongInt Ptr, StrPtr(dat) + i * 16)
		Dim As LongInt value = *Cast(LongInt Ptr, StrPtr(dat) + i * 16 + 8)
		Dim As Long stro = full And &hFFFFFFFF, cod = (full Shr 32) And &hFFFF, desc = (full Shr 48) And &hFFFF
		If full = 0 AndAlso value = 0 Then Continue For 'padding
		If cod = 0 Then 'header of a module: its strings begin after those of the previous one
			If nst > 0 Then
				strbase = maxend
				For b As LongInt = maxend To maxend + 64
					If enc_str(strs, b + stro) = "DUMMY" Then strbase = b: Exit For
				Next
			End If
			If nmod > UBound(mstart) Then ReDim Preserve mstart(nmod * 2 + 8)
			mstart(nmod) = nst: nmod += 1
		End If
		st(nst).cod = cod: st(nst).desc = desc: st(nst).value = value
		st(nst).s = enc_str(strs, strbase + stro)
		If strbase + stro + Len(st(nst).s) + 1 > maxend Then maxend = strbase + stro + Len(st(nst).s) + 1
		nst += 1
	Next
	If nmod = 0 Then er = ML("No debug data of gas64 (-gen gas64 -g) in the program"): Return False
	enc_exe_build(st(), nst, mstart(), nmod)
	Return True
End Function

'the modules from the debug data (mstart: the first stab of each module)
Private Sub enc_exe_build(st() As EncStab, nst As Long, mstart() As Long, nmod As Long)
	ReDim encmods(nmod - 1)
	encnmods = nmod
	For k As Long = 0 To nmod - 1
		enc_mod_build(st(), mstart(k), IIf(k = nmod - 1, nst - 1, mstart(k + 1) - 1), encmods(k))
		For i As Long = 0 To encmods(k).npr - 1
			Dim As UByte b(15)
			ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encmods(k).pr(i).adr)), @b(0), 16, 0)
			encmods(k).pr(i).frame &= "#" & enc_frame_size(@b(0))
		Next
	Next
End Sub

#ifdef __FB_WIN32__
'32-bit (-gen gas): .stab and .stabstr of the program, stabs of 12 bytes. The linker gives one table for all the
'modules (one header, the strings of every module in .stabstr), a module ends with a stab 100 without name
Private Function enc_exe_modules_stab32(pe As ULong, optsz As Long, nsec As Long, ByRef er As String) As Boolean
	Dim As ULong va, vsz, datva, datsz, strva, strsz, imgbase
	Dim As ZString * 9 secnm
	'ImageBase of the file: the loader puts the address of the load in the header in memory
	imgbase = &h400000
	Dim As Long ff = FreeFile
	If Open(exename For Binary Access Read As #ff) = 0 Then
		Dim As ULong fpe
		Get #ff, &h3C + 1, fpe
		Get #ff, fpe + 24 + 28 + 1, imgbase
		Close #ff
	End If
	For i As Long = 0 To nsec - 1
		Dim As LongInt sh = encexebase + pe + 24 + optsz + i * 40
		secnm = String(9, 0)
		ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(sh)), @secnm, 8, 0)
		ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(sh + 8)), @vsz, 4, 0)
		ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(sh + 12)), @va, 4, 0)
		If secnm = ".stab" Then datva = va: datsz = vsz
		If secnm = ".stabstr" Then strva = va: strsz = vsz
	Next
	If datva = 0 OrElse strva = 0 Then Return enc_exe_modules_dwarf(er) '-gen gcc
	Dim As String dat = String(datsz, 0), strs = String(strsz, 0)
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + datva)), StrPtr(dat), datsz, 0)
	ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(encexebase + strva)), StrPtr(strs), strsz, 0)
	Dim As LongInt delta = encexebase - imgbase 'the addresses of the stabs are the ones of the link
	Dim As Long n = datsz \ 12, nst = 0
	Dim As EncStab st(n)
	Dim As Long mstart(Any), nmod = 0
	Dim As Boolean ended = True
	For i As Long = 1 To n - 1 'the first one: header
		Dim As UByte Ptr e = StrPtr(dat) + i * 12
		Dim As Long cod = e[4], desc = *Cast(UShort Ptr, e + 6)
		Dim As LongInt value = *Cast(Long Ptr, e + 8)
		If cod = 0 Then Exit For
		Dim As String txt = enc_str(strs, *Cast(ULong Ptr, e))
		If cod = 100 Then
			If txt = "" Then ended = True: Continue For
			If ended Then
				If nmod > UBound(mstart) Then ReDim Preserve mstart(nmod * 2 + 8)
				mstart(nmod) = nst: nmod += 1
				ended = False
			End If
		End If
		If (cod = 36 AndAlso desc <> 0) OrElse cod = 32 OrElse cod = 38 OrElse cod = 40 Then value = CULng(value) + delta
		st(nst).cod = cod: st(nst).desc = desc: st(nst).value = value: st(nst).s = txt
		nst += 1
	Next
	If nmod = 0 Then er = ML("No debug data in the program (-gen gas -g)"): Return False
	enc_exe_build(st(), nst, mstart(), nmod)
	Return True
End Function
#endif

'-gen gcc: the DWARF of the file of the program (the same as the one in its memory)
Private Function enc_exe_modules_dwarf(ByRef er As String) As Boolean
	dwcap = True: dwcapnb = 0
	dwarf_extract(exename, encexebase)
	dwcap = False
	Dim As EncStab st()
	Dim As Long nst, mstart(Any), nmod
	enc_dw_take(st(), nst)
	For i As Long = 0 To nst - 1
		If st(i).cod = 0 Then
			If nmod > UBound(mstart) Then ReDim Preserve mstart(nmod * 2 + 8)
			mstart(nmod) = i: nmod += 1
		End If
	Next
	If nmod = 0 Then er = ML("No debug data in the program (-gen gas64 -g or -gen gcc -g)"): Return False
	enc_exe_build(st(), nst, mstart(), nmod)
	Return True
End Function

'=========================== Symbols of the program (COFF symbol table of the file) ===========================
Private Function enc_exe_syms(ByRef er As String) As Boolean
	If encnx >= 0 Then Return True
	Dim As String d
	If enc_readfile(exename, d) = False OrElse Len(d) < &h100 Then er = ML("File not found") & ": " & exename: Return False
	Dim As UByte Ptr b = StrPtr(d)
	#ifdef __FB_DARWIN__
		'macOS: LC_SYMTAB of the Mach-O file (the program is not moved), the symbols of the sections. The file of a local
		'symbol is not known (no STT_FILE): enc_xfind takes it for every module
		If *Cast(ULong Ptr, b) <> &hFEEDFACF Then er = ML("The program has no symbol table (compile with -g)"): Return False
		Dim As Long ncmds = *Cast(ULong Ptr, b + 16), symoff, nsyms, stroff, strsize
		Dim As ULongInt o = 32
		For c As Long = 1 To ncmds
			If o + 24 > Len(d) Then Exit For
			If *Cast(ULong Ptr, b + o) = 2 Then 'LC_SYMTAB
				symoff = *Cast(ULong Ptr, b + o + 8): nsyms = *Cast(ULong Ptr, b + o + 12)
				stroff = *Cast(ULong Ptr, b + o + 16): strsize = *Cast(ULong Ptr, b + o + 20)
				Exit For
			End If
			o += *Cast(ULong Ptr, b + o + 4)
		Next
		If nsyms = 0 OrElse symoff + nsyms * 16 > Len(d) Then er = ML("The program has no symbol table (compile with -g)"): Return False
		ReDim encx(nsyms + 16)
		encnx = 0
		For i As Long = 0 To nsyms - 1
			Dim As UByte Ptr e = b + symoff + i * 16
			Dim As Long ntype = e[4]
			If (ntype And &hE0) <> 0 OrElse (ntype And &hE) <> &hE Then Continue For 'N_STAB, not N_SECT
			Dim As ULong strx = *Cast(ULong Ptr, e)
			If strx >= strsize Then Continue For
			Dim As String nm = *Cast(ZString Ptr, b + stroff + strx)
			If nm = "" OrElse Left(nm, 1) = "." Then Continue For
			encx(encnx).nm = nm
			encx(encnx).adr = *Cast(LongInt Ptr, e + 8)
			encx(encnx).kls = IIf((ntype And 1) <> 0, 2, 3)
			encx(encnx).fl = ""
			encnx += 1
		Next
		Return True
	#elseif Not defined(__FB_WIN32__)
		'Linux: .symtab of the ELF file (the program is not moved), the local symbols after the symbol of their file
		Dim As LongInt symofs, symsz
		If enc_elf_sec(d, ".symtab", symofs, symsz) = False Then er = ML("The program has no symbol table (compile with -g)"): Return False
		Dim As LongInt strofs, strsz
		If enc_elf_sec(d, ".strtab", strofs, strsz) = False Then er = ML("The program has no symbol table (compile with -g)"): Return False
		Dim As Long nsym = symsz \ 24
		Dim As String curfl
		ReDim encx(nsym + 16)
		encnx = 0
		For i As Long = 1 To nsym - 1
			Dim As UByte Ptr e = b + symofs + i * 24
			Dim As ULong nmo = *Cast(ULong Ptr, e)
			Dim As String nm
			If nmo < strsz Then nm = *Cast(ZString Ptr, b + strofs + nmo)
			'stdout@GLIBC_2.2.5: a variable of a library copied in the program (R_X86_64_COPY), its name without the version
			Dim As Long nat = InStr(nm, "@")
			If nat > 1 Then nm = Left(nm, nat - 1)
			Dim As Long typ = e[4] And 15, sbind = e[4] Shr 4, shndx = *Cast(UShort Ptr, e + 6)
			If typ = 4 Then 'STT_FILE
				curfl = LCase(GetFileName(nm, False)) 'without .asm/.c
			ElseIf shndx <> 0 AndAlso shndx < &hFF00 AndAlso typ <> 3 AndAlso nm <> "" AndAlso Left(nm, 1) <> "." Then
				encx(encnx).nm = nm
				encx(encnx).adr = *Cast(LongInt Ptr, e + 8)
				encx(encnx).kls = IIf(sbind = 0, 3, 2)
				encx(encnx).fl = curfl
				encnx += 1
			End If
		Next
		Return True
	#endif
	#ifdef __FB_WIN32__
	Dim As ULong pe = *Cast(ULong Ptr, b + &h3C)
	Dim As Long nsec = *Cast(UShort Ptr, b + pe + 6)
	Dim As ULong psym = *Cast(ULong Ptr, b + pe + 12), nsym = *Cast(ULong Ptr, b + pe + 16)
	Dim As Long optsz = *Cast(UShort Ptr, b + pe + 20)
	Dim As ULongInt imagebase = *Cast(ULongInt Ptr, b + pe + 24 + 24)
	If *Cast(UShort Ptr, b + pe + 24) = &h10B Then imagebase = *Cast(ULong Ptr, b + pe + 24 + 28) 'PE32
	If psym = 0 OrElse nsym = 0 Then er = ML("The program has no symbol table (compile with -g)"): Return False
	Dim As ULong secva(nsec)
	For i As Long = 1 To nsec
		secva(i) = *Cast(ULong Ptr, b + pe + 24 + optsz + (i - 1) * 40 + 12)
	Next
	Dim As LongInt delta = encexebase - imagebase
	Dim As ULong strtab = psym + nsym * 18
	Dim As String curfl
	ReDim encx(nsym \ 2 + 16)
	encnx = 0
	Dim As ULong i = 0
	While i < nsym
		Dim As UByte Ptr e = b + psym + i * 18
		Dim As String nm
		If *Cast(ULong Ptr, e) = 0 Then
			nm = *Cast(ZString Ptr, b + strtab + *Cast(ULong Ptr, e + 4))
		Else
			Dim As ZString * 9 z
			For k As Long = 0 To 7: z[k] = e[k]: Next
			nm = z
		End If
		Dim As ULong value = *Cast(ULong Ptr, e + 8)
		Dim As Short sec = *Cast(Short Ptr, e + 12)
		Dim As Long kls = e[16], aux = e[17]
		If kls = 103 AndAlso aux > 0 Then '.file
			Dim As ZString * 256 z
			For k As Long = 0 To aux * 18 - 1
				If k > 254 Then Exit For
				z[k] = e[18 + k]
			Next
			curfl = LCase(GetFileName(z, False)) 'without .asm/.c
		ElseIf (kls = 2 OrElse kls = 3 OrElse kls = 6) AndAlso sec > 0 AndAlso sec <= nsec AndAlso Left(nm, 1) <> "." Then
			If encnx > UBound(encx) Then ReDim Preserve encx(encnx * 2)
			encx(encnx).nm = nm
			encx(encnx).adr = imagebase + secva(sec) + value + delta
			encx(encnx).kls = kls
			encx(encnx).fl = curfl
			encnx += 1
		End If
		i += 1 + aux
	Wend
	Return True
	#endif
End Function

'global symbol of the program, or static of the module (file: name of the .bas)
Declare Function enc_xfind(ByRef nm As String, ByRef fl As String, globalonly As Boolean) As LongInt

#ifdef __FB_DARWIN__
	'=========================== macOS: symbols of the libraries (C library, ...) ===========================
	Extern "C"
		Declare Function dbgenc_dlsym Alias "dlsym" (ByVal h As Any Ptr, ByVal nm As Const ZString Ptr) As Any Ptr
		Declare Function dbgenc_vm_allocate Alias "mach_vm_allocate" (ByVal task As ULong, ByVal adr As ULongInt Ptr, ByVal size As ULongInt, ByVal flags As Long) As Long
		Declare Function dbgenc_vm_region_recurse Alias "mach_vm_region_recurse" (ByVal task As ULong, ByVal adr As ULongInt Ptr, ByVal size As ULongInt Ptr, ByVal depth As ULong Ptr, ByVal info As Long Ptr, ByVal cnt As ULong Ptr) As Long
		Declare Function dbgenc_dladdr Alias "dladdr" (ByVal adr As Const Any Ptr, ByVal info As Any Ptr) As Long
	End Extern
	Type dbgenc_dlinfo 'Dl_info
		fname As ZString Ptr
		fbase As Any Ptr
		sname As ZString Ptr
		saddr As Any Ptr
	End Type

	'w(0..n-1) sorted: the index of s, -1 if not there
	Private Function enc_ext_idx(w() As String, n As Long, ByRef s As String) As Long
		Dim As Long lo = 0, hi = n - 1
		While lo <= hi
			Dim As Long mi = (lo + hi) \ 2
			If w(mi) = s Then Return mi
			If w(mi) < s Then lo = mi + 1 Else hi = mi - 1
		Wend
		Return -1
	End Function

	'The address is in the code (executable) of the IDE. mach_vm_region_recurse: the shared cache of dyld is a submap,
	'mach_vm_region gives its protection (read only), not the one of its code
	Private Function enc_ide_code(ByVal ad As ULongInt) As Boolean
		Dim As ULongInt radr = ad, rsize
		Dim As Long info(31)
		Dim As ULong depth = 64, cnt = 19 'VM_REGION_SUBMAP_INFO_COUNT_64
		If dbgenc_vm_region_recurse(dbgmac_task_self, @radr, @rsize, @depth, @info(0), @cnt) <> 0 OrElse ad < radr Then Return False
		Return (info(0) And DBGMAC_VM_PROT_EXECUTE) <> 0
	End Function

	'The addresses of the symbols w() (sorted, with _ as in the objects) in the program: the libraries of macOS are in the
	'shared cache of dyld, at the same addresses in all the processes (one slide from the start of macOS), dlsym in the
	'IDE gives them. The code of malloc in the program is the one of the IDE, else no address is given
	Private Sub enc_ext_resolve(w() As String, n As Long, adr() As LongInt, isfn() As Boolean)
		Dim As UByte Ptr pm = dbgenc_dlsym(Cast(Any Ptr, -2), "malloc") 'RTLD_DEFAULT
		If pm = 0 Then Exit Sub
		Dim As UByte bp(15)
		If dbgmac_read(Cast(ULongInt, pm), @bp(0), 16) = False Then Exit Sub
		For k As Long = 0 To 15
			If bp(k) <> pm[k] Then Exit Sub 'the shared cache of the program is not the one of the IDE
		Next
		'the image of the IDE (its functions, the library of FreeBASIC in it) is not in the program
		Dim As dbgenc_dlinfo di
		Dim As Any Ptr idebase
		If dbgenc_dladdr(@enc_ext_idx, @di) <> 0 Then idebase = di.fbase
		For k As Long = 0 To n - 1
			If Left(w(k), 1) <> "_" Then Continue For
			Dim As Any Ptr a = dbgenc_dlsym(Cast(Any Ptr, -2), StrPtr(w(k)) + 1)
			If a = 0 Then Continue For
			If dbgenc_dladdr(a, @di) = 0 OrElse di.fbase = idebase Then Continue For
			adr(k) = CLngInt(Cast(UInteger, a))
			isfn(k) = enc_ide_code(adr(k))
		Next
	End Sub
#elseif Not defined(__FB_WIN32__)
	'=========================== Linux: symbols of the shared libraries (GTK, C library, ...) ===========================
	Declare Function enc_syscall(nr As LongInt, a1 As LongInt, a2 As LongInt, a3 As LongInt = 0, a4 As LongInt = 0, a5 As LongInt = 0, a6 As LongInt = 0) As LongInt

	'w(0..n-1) sorted: the index of s, -1 if not there
	Private Function enc_ext_idx(w() As String, n As Long, ByRef s As String) As Long
		Dim As Long lo = 0, hi = n - 1
		While lo <= hi
			Dim As Long mi = (lo + hi) \ 2
			If w(mi) = s Then Return mi
			If w(mi) < s Then lo = mi + 1 Else hi = mi - 1
		Wend
		Return -1
	End Function

	'the symbols exported by a library loaded at the address base (its file at the offset 0 of the memory)
	Private Sub enc_ext_so(ByRef path As String, base_ As LongInt, w() As String, n As Long, adr() As LongInt, isfn() As Boolean, ByRef left_ As Long)
		Dim As String d
		If enc_readfile(path, d) = False OrElse Len(d) < 64 OrElse Left(d, 4) <> Chr(&h7F) & "ELF" Then Exit Sub
		Dim As UByte Ptr b = StrPtr(d)
		If b[4] <> 2 Then Exit Sub '64-bit
		'the address of the file in the memory: base_ minus the address of its first PT_LOAD
		Dim As ULongInt phoff = *Cast(ULongInt Ptr, b + &h20)
		Dim As Long phent = *Cast(UShort Ptr, b + &h36), phnum = *Cast(UShort Ptr, b + &h38)
		Dim As LongInt bias = base_
		For i As Long = 0 To phnum - 1
			If phoff + (i + 1) * phent > Len(d) Then Exit For
			Dim As UByte Ptr ph = b + phoff + i * phent
			If *Cast(ULong Ptr, ph) = 1 Then bias = base_ - (*Cast(LongInt Ptr, ph + 16) And Not CLngInt(&hFFF)): Exit For
		Next
		Dim As LongInt so, sz, to_, tz
		If enc_elf_sec(d, ".dynsym", so, sz) = False OrElse enc_elf_sec(d, ".dynstr", to_, tz) = False Then Exit Sub
		For i As Long = 1 To sz \ 24 - 1
			Dim As UByte Ptr e = b + so + i * 24
			Dim As Long typ = e[4] And 15, sbind = e[4] Shr 4
			If *Cast(UShort Ptr, e + 6) = 0 OrElse (sbind <> 1 AndAlso sbind <> 2) OrElse (typ <> 1 AndAlso typ <> 2 AndAlso typ <> 10) Then Continue For
			Dim As ULong nmo = *Cast(ULong Ptr, e)
			If nmo >= tz Then Continue For
			Dim As Long k = enc_ext_idx(w(), n, *Cast(ZString Ptr, b + to_ + nmo))
			If k < 0 OrElse adr(k) <> 0 Then Continue For
			adr(k) = bias + *Cast(LongInt Ptr, e + 8)
			isfn(k) = (typ <> 1)
			If typ = 10 Then
				'IFUNC (strlen, strcspn, memcpy, ...): the address is the one of its resolver, the program calls it
				adr(k) = enc_syscall(-1, adr(k), 0)
				If adr(k) = -1 Then adr(k) = 0: Continue For
			End If
			left_ -= 1
			If left_ <= 0 Then Exit For
		Next
	End Sub

	'the addresses of the symbols w() (sorted) in the process: the imports of the program (the value of its GOT, also
	'the functions IFUNC of the C library and the functions not yet called: their PLT), then the libraries of the process
	Private Sub enc_ext_resolve(w() As String, n As Long, adr() As LongInt, isfn() As Boolean)
		Dim As Long left_ = n
		Dim As String d
		If enc_readfile(exename, d) AndAlso Len(d) > 64 Then
			Dim As UByte Ptr b = StrPtr(d)
			Dim As LongInt so, sz, to_, tz
			If enc_elf_sec(d, ".dynsym", so, sz) AndAlso enc_elf_sec(d, ".dynstr", to_, tz) Then
				For r As Long = 0 To 1
					Dim As LongInt ro, rz
					If enc_elf_sec(d, IIf(r = 0, ".rela.plt", ".rela.dyn"), ro, rz) = False Then Continue For
					For e As Long = 0 To rz \ 24 - 1
						Dim As UByte Ptr q = b + ro + e * 24
						Dim As ULongInt info = *Cast(ULongInt Ptr, q + 8)
						Dim As Long typ = info And &hFFFFFFFF, si = info Shr 32
						If (typ <> 6 AndAlso typ <> 7) OrElse si <= 0 OrElse (si + 1) * 24 > sz Then Continue For 'GLOB_DAT, JUMP_SLOT
						Dim As UByte Ptr sp = b + so + si * 24
						Dim As ULong nmo = *Cast(ULong Ptr, sp)
						If nmo >= tz Then Continue For
						Dim As Long k = enc_ext_idx(w(), n, *Cast(ZString Ptr, b + to_ + nmo))
						If k < 0 OrElse adr(k) <> 0 Then Continue For
						Dim As LongInt v
						ReadProcessMemory(dbghand, Cast(LPCVOID, CUInt(*Cast(LongInt Ptr, q))), @v, 8, 0)
						If v = 0 Then Continue For
						adr(k) = v
						isfn(k) = (typ = 7) OrElse (sp[4] And 15) = 2 OrElse (sp[4] And 15) = 10
						left_ -= 1
					Next
				Next
			End If
		End If
		If left_ <= 0 Then Exit Sub
		'the libraries of the process: the first mapping (offset 0) of each file
		Dim As Long ff = FreeFile
		If Open("/proc/" & dbghand & "/maps" For Input As #ff) <> 0 Then Exit Sub
		Dim As String ln, done = "|"
		While Not EOF(ff)
			Line Input #ff, ln
			Dim As Long ps = InStr(ln, " /")
			If ps = 0 Then Continue While
			Dim As String path = Mid(ln, ps + 1)
			If InStr(path, ".so") = 0 OrElse InStr(done, "|" & path & "|") > 0 Then Continue While
			'start-end perms offset ...
			Dim As Long p1 = InStr(ln, "-"), p2 = InStr(ln, " ")
			Dim As Long p3 = InStr(p2 + 1, ln, " ")
			Dim As Long p4 = InStr(p3 + 1, ln, " ")
			If p1 = 0 OrElse p2 = 0 OrElse p3 = 0 OrElse p4 = 0 Then Continue While
			If ValLng("&h" & Mid(ln, p3 + 1, p4 - p3 - 1)) <> 0 Then Continue While
			done &= path & "|"
			enc_ext_so(path, ValLng("&h" & Left(ln, p1 - 1)), w(), n, adr(), isfn(), left_)
			If left_ <= 0 Then Exit While
		Wend
		Close #ff
	End Sub
#endif

Private Function enc_xfind(ByRef nm As String, ByRef fl As String, globalonly As Boolean) As LongInt
	For i As Long = 0 To encnx - 1
		If encx(i).nm = nm Then
			If encx(i).kls = 2 Then Return encx(i).adr
			If (Not globalonly) AndAlso encx(i).fl = fl Then Return encx(i).adr
			#ifdef __FB_DARWIN__
				If (Not globalonly) AndAlso encx(i).fl = "" Then Return encx(i).adr 'macOS: the file is not known
			#endif
		End If
	Next
	Return 0
End Function

'=========================== Changes of the source files ===========================
Private Sub enc_lines(ByRef txt As String, a() As String, ByRef n As Long)
	n = 0
	ReDim a(64)
	Dim As Long p = 1, q
	Do
		q = InStr(p, txt, Chr(10))
		Dim As String l = IIf(q = 0, Mid(txt, p), Mid(txt, p, q - p))
		If Right(l, 1) = Chr(13) Then l = Left(l, Len(l) - 1)
		If q = 0 AndAlso l = "" AndAlso n > 0 Then Exit Do
		n += 1
		If n > UBound(a) Then ReDim Preserve a(n * 2)
		a(n) = l
		If q = 0 Then Exit Do
		p = q + 1
	Loop
End Sub

Private Sub enc_diff(a() As String, na As Long, b() As String, nb As Long, ByRef fm As EncFileMap)
	fm.na = na: fm.nb = nb
	ReDim fm.mp(na + 1)
	ReDim fm.ins(nb + 1)
	Dim As Long pre = 0, suf = 0
	While pre < na AndAlso pre < nb AndAlso a(pre + 1) = b(pre + 1)
		pre += 1: fm.mp(pre) = pre
	Wend
	While suf < na - pre AndAlso suf < nb - pre AndAlso a(na - suf) = b(nb - suf)
		fm.mp(na - suf) = nb - suf: suf += 1
	Wend
	Dim As Long a0 = pre + 1, b0 = pre + 1, la = na - suf - pre, lb = nb - suf - pre
	For j As Long = b0 To b0 + lb - 1
		fm.ins(j) = True
	Next
	If la <= 0 OrElse lb <= 0 OrElse CLngInt(la + 1) * (lb + 1) > 4000000 Then Exit Sub
	'longest common subsequence of the changed part
	Dim As UShort Ptr t = Callocate((la + 1) * (lb + 1), SizeOf(UShort))
	For i As Long = la - 1 To 0 Step -1
		For j As Long = lb - 1 To 0 Step -1
			If a(a0 + i) = b(b0 + j) Then
				t[i * (lb + 1) + j] = t[(i + 1) * (lb + 1) + j + 1] + 1
			ElseIf t[(i + 1) * (lb + 1) + j] >= t[i * (lb + 1) + j + 1] Then
				t[i * (lb + 1) + j] = t[(i + 1) * (lb + 1) + j]
			Else
				t[i * (lb + 1) + j] = t[i * (lb + 1) + j + 1]
			End If
		Next
	Next
	Dim As Long i = 0, j = 0
	While i < la AndAlso j < lb
		If a(a0 + i) = b(b0 + j) Then
			fm.mp(a0 + i) = b0 + j: fm.ins(b0 + j) = False
			i += 1: j += 1
		ElseIf t[(i + 1) * (lb + 1) + j] >= t[i * (lb + 1) + j + 1] Then
			i += 1
		Else
			j += 1
		End If
	Wend
	Deallocate t
End Sub

Private Function enc_fm(ByRef fl As String) As Long
	For i As Long = 0 To encnfm - 1
		If encfm(i).key = fl Then Return i
	Next
	Return -1
End Function

'new line of an old line (0: changed or deleted)
Private Function enc_map(ByRef fl As String, nu As Long) As Long
	Dim As Long f = enc_fm(fl)
	If f < 0 Then Return nu
	If nu < 1 OrElse nu > encfm(f).na Then Return 0
	Return encfm(f).mp(nu)
End Function

'the source files of the program are kept when it starts: the changes are found with them
Sub enc_session_start(exebase As Integer)
	encexebase = exebase
	encnexthint = 0
	encnmods = -1
	encnx = -1
	encnsnap = 0
	ReDim encsnapkey(sourcenb + 1)
	ReDim encsnaptxt(sourcenb + 1)
	'every source of the program (also the included ones of other folders, e.g. MyFbFramework/mff)
	For j As Integer = 0 To sourcenb
		Dim As String k = enc_full(source(j))
		If k = "" Then Continue For
		Dim As Boolean isdup = False
		For s As Long = 0 To encnsnap - 1
			If encsnapkey(s) = k Then isdup = True: Exit For
		Next
		If isdup Then Continue For
		Dim As String txt
		If enc_readfile(k, txt) Then
			encsnapkey(encnsnap) = k
			encsnaptxt(encnsnap) = txt
			encnsnap += 1
		End If
	Next
End Sub

'=========================== Compilation of a module (fbc -c) ===========================
Private Function enc_tokens(ByRef cmd As String, t() As String) As Long
	Dim As Long n = 0, p = 1, l = Len(cmd)
	ReDim t(64)
	While p <= l
		While p <= l AndAlso Mid(cmd, p, 1) = " ": p += 1: Wend
		If p > l Then Exit While
		Dim As String tk
		While p <= l AndAlso Mid(cmd, p, 1) <> " "
			If Mid(cmd, p, 1) = """" Then
				Dim As Long q = InStr(p + 1, cmd, """")
				If q = 0 Then q = l + 1
				tk &= Mid(cmd, p + 1, q - p - 1)
				p = q + 1
			Else
				tk &= Mid(cmd, p, 1)
				p += 1
			End If
		Wend
		If n > UBound(t) Then ReDim Preserve t(n * 2)
		t(n) = tk: n += 1
	Wend
	Return n
End Function

Private Function enc_q(ByRef s As String) As String
	Return """" & s & """"
End Function

Private Function enc_run(ByRef cmd As String, ByRef cwd As String, ByRef logfile As String, ByRef exitcode As Long) As Boolean
	#ifndef __FB_WIN32__
		'Linux: with the shell, in the folder cwd, the output in logfile
		Dim As Long r = Shell("cd " & enc_q(cwd) & " && " & cmd & " > " & enc_q(logfile) & " 2>&1")
		If r = -1 Then Return False
		exitcode = r
		Return True
	#else
	Dim sa As SECURITY_ATTRIBUTES
	sa.nLength = SizeOf(sa): sa.bInheritHandle = True
	Dim As HANDLE hf = CreateFileA(logfile, GENERIC_WRITE, FILE_SHARE_READ, @sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0)
	If hf = INVALID_HANDLE_VALUE Then Return False
	Dim si As STARTUPINFOA
	si.cb = SizeOf(si)
	si.dwFlags = STARTF_USESTDHANDLES Or STARTF_USESHOWWINDOW
	si.hStdOutput = hf: si.hStdError = hf
	si.wShowWindow = SW_HIDE
	Dim pi As PROCESS_INFORMATION
	Dim As ZString * 32768 zc = cmd
	Dim As ZString * 1024 zd = cwd
	If CreateProcessA(0, @zc, 0, 0, True, CREATE_NO_WINDOW, 0, @zd, @si, @pi) = 0 Then CloseHandle hf: Return False
	WaitForSingleObject(pi.hProcess, 300000)
	GetExitCodeProcess(pi.hProcess, Cast(DWORD Ptr, @exitcode))
	CloseHandle pi.hThread: CloseHandle pi.hProcess: CloseHandle hf
	Return True
	#endif
End Function

#if Not defined(__FB_WIN32__) AndAlso Not defined(__FB_DARWIN__)
	'Linux: the functions of the library of FreeBASIC (libfb.a, libfbgfx.a) not linked in the program (fb_PrintULongint
	'when the program did not print such a number): their objects from the library are linked with the object (ld -r)
	Private Function enc_rtlib_add(ByRef objname As String, ByRef fbc As String, ByRef cwd As String, ByRef logfile As String, ByRef er As String) As Boolean
		If enc_exe_syms(er) = False Then Return False
		'the folder of the libraries: lib/freebasic/linux-x86_64 near the bin folder of fbc (lib/linux-x86_64: standalone)
		Dim As String libdir, cand(3)
		Dim As String up = GetFolderName(fbc)
		If up <> "" Then up = GetFolderName(Left(up, Len(up) - 1))
		If up <> "" Then cand(0) = up & "lib/freebasic/linux-x86_64/": cand(1) = up & "lib/linux-x86_64/"
		cand(2) = "/usr/local/lib/freebasic/linux-x86_64/": cand(3) = "/usr/lib/freebasic/linux-x86_64/"
		For i As Long = 0 To 3
			If cand(i) <> "" AndAlso Dir(cand(i) & "libfb.a") <> "" Then libdir = cand(i): Exit For
		Next
		If libdir = "" Then Return True
		Dim As String arc(1), arcsym(1)
		Dim As Long arcn(1)
		Dim As String arcnm(1) = {"libfb.a", "libfbgfx.a"}
		For a As Long = 0 To 1
			'the index of the symbols ("/" member): count and offsets (big-endian), then the names
			If enc_readfile(libdir & arcnm(a), arc(a)) = False OrElse Len(arc(a)) < 68 OrElse Left(arc(a), 8) <> "!<arch>" & Chr(10) OrElse Mid(arc(a), 9, 2) <> "/ " Then arc(a) = "": Continue For
			Dim As UByte Ptr q = StrPtr(arc(a)) + 68
			arcn(a) = (q[0] Shl 24) Or (q[1] Shl 16) Or (q[2] Shl 8) Or q[3]
		Next
		Dim As String pulled = "|", defs
		Dim As Long nfile
		For pass As Long = 1 To 16
			Dim As String od
			If enc_readfile(objname, od) = False Then Return True
			Dim As LongInt so, sz, to_, tz
			If enc_elf_sec(od, ".symtab", so, sz) = False OrElse enc_elf_sec(od, ".strtab", to_, tz) = False Then Return True
			Dim As UByte Ptr b = StrPtr(od)
			'the defined global symbols, then the undefined ones
			defs = "|"
			For i As Long = 1 To sz \ 24 - 1
				Dim As UByte Ptr e = b + so + i * 24
				If (e[4] Shr 4) <> 0 AndAlso *Cast(UShort Ptr, e + 6) <> 0 AndAlso *Cast(ULong Ptr, e) < tz Then defs &= *Cast(ZString Ptr, b + to_ + *Cast(ULong Ptr, e)) & "|"
			Next
			Dim As String files
			For i As Long = 1 To sz \ 24 - 1
				Dim As UByte Ptr e = b + so + i * 24
				If (e[4] Shr 4) = 0 OrElse *Cast(UShort Ptr, e + 6) <> 0 OrElse *Cast(ULong Ptr, e) >= tz Then Continue For
				Dim As String nm = *Cast(ZString Ptr, b + to_ + *Cast(ULong Ptr, e))
				If nm = "" OrElse InStr(defs, "|" & nm & "|") > 0 OrElse enc_xfind(nm, "", True) <> 0 Then Continue For
				For a As Long = 0 To 1
					If arc(a) = "" Then Continue For
					Dim As UByte Ptr ab = StrPtr(arc(a))
					Dim As Long p = 68 + 4 + arcn(a) * 4, ofs = -1, lim = 60 + 8 + Val(Mid(arc(a), 8 + 49, 10))
					For k As Long = 0 To arcn(a) - 1
						If p >= lim Then Exit For
						Dim As Long ln = Len(*Cast(ZString Ptr, ab + p))
						If ln = Len(nm) AndAlso *Cast(ZString Ptr, ab + p) = nm Then
							Dim As UByte Ptr q = ab + 72 + k * 4
							ofs = (q[0] Shl 24) Or (q[1] Shl 16) Or (q[2] Shl 8) Or q[3]
							Exit For
						End If
						p += ln + 1
					Next
					If ofs < 0 OrElse ofs + 60 > Len(arc(a)) Then Continue For
					Dim As String key = a & ":" & ofs
					If InStr(pulled, "|" & key & "|") = 0 Then
						pulled &= key & "|"
						Dim As Long msz = Val(Mid(arc(a), ofs + 49, 10))
						nfile += 1
						Dim As String fo = GetUserTempPath("EditAndContinueRt" & nfile & ".o")
						Dim As Long ff = FreeFile
						If Open(fo For Binary Access Write As #ff) <> 0 Then Return True
						Put #ff, 1, Mid(arc(a), ofs + 61, msz)
						Close #ff
						files &= " " & enc_q(fo)
					End If
					Exit For
				Next
			Next
			If files = "" Then Exit For
			Dim As String o2 = objname & ".rt.o"
			If Dir(o2) <> "" Then Kill o2
			Dim As Long exitcode = 1
			Dim As String cmd = "ld -r -o " & enc_q(o2) & " " & enc_q(objname) & files
			ShowMessages(Time & ": " & ML("Edit and Continue") & ": " & cmd)
			If enc_run(cmd, cwd, logfile, exitcode) = False OrElse exitcode <> 0 OrElse Dir(o2) = "" Then
				Dim As String lg
				enc_readfile(logfile, lg)
				If Trim(lg, Any !" \r\n") <> "" Then ShowMessages(lg)
				Return True
			End If
			Kill objname
			Name o2, objname
		Next
		For i As Long = 1 To nfile
			Kill GetUserTempPath("EditAndContinueRt" & i & ".o")
		Next
		Return True
	End Function
#elseif defined(__FB_DARWIN__)
	'macOS: the functions of the library of FreeBASIC (libfbmt.a, libfb.a, libfbgfx*.a) not linked in the program: their
	'objects from the library (BSD ar, index __.SYMDEF) are linked with the object (ld -r). dlsym would give the ones of
	'the IDE (the IDE has the library too), not at the same addresses in the program
	Private Function enc_rtlib_add(ByRef objname As String, ByRef fbc As String, ByRef cwd As String, ByRef logfile As String, ByRef er As String) As Boolean
		If enc_exe_syms(er) = False Then Return False
		'the folder of the libraries: lib/freebasic/darwin-x86_64 (arm64: darwin-aarch64) near the bin folder of fbc
		'(lib/darwin-x86_64: standalone)
		Dim As String libdir, cand(3)
		Dim As String up = GetFolderName(fbc)
		If up <> "" Then up = GetFolderName(Left(up, Len(up) - 1))
		If up <> "" Then cand(0) = up & "lib/freebasic/" & ENC_MACLIB & "/": cand(1) = up & "lib/" & ENC_MACLIB & "/"
		cand(2) = "/usr/local/lib/freebasic/" & ENC_MACLIB & "/": cand(3) = "/opt/homebrew/lib/freebasic/" & ENC_MACLIB & "/"
		For i As Long = 0 To 3
			If cand(i) <> "" AndAlso (Dir(cand(i) & "libfbmt.a") <> "" OrElse Dir(cand(i) & "libfb.a") <> "") Then libdir = cand(i): Exit For
		Next
		If libdir = "" Then Return True
		'the library of the threads first (the IDE links the program with it, -mt)
		Const NARC = 4
		Dim As String arcnm(NARC - 1) = {"libfbmt.a", "libfb.a", "libfbgfxmt.a", "libfbgfx.a"}
		Dim As String arc(NARC - 1)
		Dim As Long arcsymofs(NARC - 1), arcn(NARC - 1), arcstr(NARC - 1), arcstrsz(NARC - 1)
		For a As Long = 0 To NARC - 1
			'the first member: __.SYMDEF (SORTED) with its long name (#1/n), the size of the ranlib (ran_strx, ran_off),
			'them, the size of the strings, the strings
			If enc_readfile(libdir & arcnm(a), arc(a)) = False OrElse Len(arc(a)) < 80 OrElse Left(arc(a), 8) <> "!<arch>" & Chr(10) Then arc(a) = "": Continue For
			Dim As String hn = RTrim(Mid(arc(a), 9, 16))
			Dim As Long nn = 0, p = 8 + 60
			If Left(hn, 3) = "#1/" Then nn = Val(Mid(hn, 4)): hn = Mid(arc(a), p + 1, nn)
			If Left(hn, 9) <> "__.SYMDEF" Then arc(a) = "": Continue For
			p += nn
			Dim As UByte Ptr ab = StrPtr(arc(a))
			Dim As Long rsz = *Cast(ULong Ptr, ab + p)
			arcsymofs(a) = p + 4: arcn(a) = rsz \ 8
			If p + 8 + rsz > Len(arc(a)) Then arc(a) = "": Continue For
			arcstrsz(a) = *Cast(ULong Ptr, ab + p + 4 + rsz)
			arcstr(a) = p + 8 + rsz
			If arcstr(a) + arcstrsz(a) > Len(arc(a)) Then arc(a) = ""
		Next
		Dim As String pulled = "|"
		Dim As Long nfile
		For pass As Long = 1 To 16
			Dim As String od
			If enc_readfile(objname, od) = False OrElse Len(od) < 32 OrElse *Cast(ULong Ptr, StrPtr(od)) <> &hFEEDFACF Then Return True
			Dim As UByte Ptr b = StrPtr(od)
			Dim As Long ncmds = *Cast(ULong Ptr, b + 16), symoff, nsyms, stroff, strsize
			Dim As ULongInt o = 32
			For c As Long = 1 To ncmds
				If o + 24 > Len(od) Then Exit For
				If *Cast(ULong Ptr, b + o) = 2 Then 'LC_SYMTAB
					symoff = *Cast(ULong Ptr, b + o + 8): nsyms = *Cast(ULong Ptr, b + o + 12)
					stroff = *Cast(ULong Ptr, b + o + 16): strsize = *Cast(ULong Ptr, b + o + 20)
				End If
				o += *Cast(ULong Ptr, b + o + 4)
			Next
			If nsyms = 0 OrElse symoff + nsyms * 16 > Len(od) Then Return True
			'the defined external symbols, then the undefined ones (not common: n_value 0)
			Dim As String defs = "|"
			For i As Long = 0 To nsyms - 1
				Dim As UByte Ptr e = b + symoff + i * 16
				If (e[4] And &hE0) = 0 AndAlso (e[4] And &hE) = &hE AndAlso (e[4] And 1) <> 0 AndAlso *Cast(ULong Ptr, e) < strsize Then defs &= *Cast(ZString Ptr, b + stroff + *Cast(ULong Ptr, e)) & "|"
			Next
			Dim As String files
			For i As Long = 0 To nsyms - 1
				Dim As UByte Ptr e = b + symoff + i * 16
				If (e[4] And &hE0) <> 0 OrElse (e[4] And &hE) <> 0 OrElse (e[4] And 1) = 0 OrElse *Cast(ULongInt Ptr, e + 8) <> 0 OrElse *Cast(ULong Ptr, e) >= strsize Then Continue For
				Dim As String nm = *Cast(ZString Ptr, b + stroff + *Cast(ULong Ptr, e))
				If nm = "" OrElse InStr(defs, "|" & nm & "|") > 0 OrElse enc_xfind(nm, "", True) <> 0 Then Continue For
				For a As Long = 0 To NARC - 1
					If arc(a) = "" Then Continue For
					Dim As UByte Ptr ab = StrPtr(arc(a))
					Dim As Long ofs = -1
					For k As Long = 0 To arcn(a) - 1
						Dim As ULong strx = *Cast(ULong Ptr, ab + arcsymofs(a) + k * 8)
						If strx < arcstrsz(a) AndAlso *Cast(ZString Ptr, ab + arcstr(a) + strx) = nm Then ofs = *Cast(ULong Ptr, ab + arcsymofs(a) + k * 8 + 4): Exit For
					Next
					If ofs < 0 OrElse ofs + 60 > Len(arc(a)) Then Continue For
					Dim As String key = a & ":" & ofs
					If InStr(pulled, "|" & key & "|") = 0 Then
						pulled &= key & "|"
						'the member: its header (60 bytes), its long name (#1/n: n bytes, in its size), its data
						Dim As String hn = RTrim(Mid(arc(a), ofs + 1, 16))
						Dim As Long msz = Val(Mid(arc(a), ofs + 49, 10)), nn = 0
						If Left(hn, 3) = "#1/" Then nn = Val(Mid(hn, 4))
						nfile += 1
						Dim As String fo = GetUserTempPath("EditAndContinueRt" & nfile & ".o")
						Dim As Long ff = FreeFile
						If Open(fo For Binary Access Write As #ff) <> 0 Then Return True
						Put #ff, 1, Mid(arc(a), ofs + 61 + nn, msz - nn)
						Close #ff
						files &= " " & enc_q(fo)
					End If
					Exit For
				Next
			Next
			If files = "" Then Exit For
			Dim As String o2 = objname & ".rt.o"
			If Dir(o2) <> "" Then Kill o2
			Dim As Long exitcode = 1
			Dim As String cmd = "ld -r -o " & enc_q(o2) & " " & enc_q(objname) & files
			ShowMessages(Time & ": " & ML("Edit and Continue") & ": " & cmd)
			If enc_run(cmd, cwd, logfile, exitcode) = False OrElse exitcode <> 0 OrElse Dir(o2) = "" Then
				Dim As String lg
				enc_readfile(logfile, lg)
				If Trim(lg, Any !" \r\n") <> "" Then ShowMessages(lg)
				Return True
			End If
			Kill objname
			Name o2, objname
		Next
		For i As Long = 1 To nfile
			Kill GetUserTempPath("EditAndContinueRt" & i & ".o")
		Next
		Return True
	End Function
#endif

Private Function enc_compile(ByRef md As EncModule, ByRef objname As String, ByRef er As String) As Boolean
	Dim As String cmd = WGet(EncFbcCommand)
	If cmd = "" Then er = ML("The compilation command of the program is not known (Start With Compile)"): Return False
	Dim As String t()
	Dim As Long n = enc_tokens(cmd, t())
	Dim As String kept, mainname, firstbas
	Dim As String genval, optval, waval
	Dim As Boolean bg
	Const withArg = "|x|o|m|s|l|p|i|d|lang|forcelang|gen|arch|target|include|t|map|Wa|Wc|Wl|O|fpu|fpmode|vec|asm|maxerr|w|z|b|a|"
	Const dropArg = "|x|o|m|s|l|p|t|map|Wl|b|a|"
	Const dropFlag = "|c|r|R|rr|RR|dll|dylib|lib|pp|export|nodeflibs|static|strip|"
	Dim As Long i = 1
	While i < n
		Dim As String tk = t(i)
		If Left(tk, 1) = "-" Then
			Dim As String o = Mid(tk, 2)
			If InStr(withArg, "|" & o & "|") > 0 Then
				Dim As String arg
				If i + 1 < n Then arg = t(i + 1)
				If o = "m" Then mainname = arg
				If o = "b" AndAlso firstbas = "" Then firstbas = arg 'the IDE gives the files with -b
				If o = "gen" Then genval = LCase(arg)
				If o = "O" Then optval = arg
				If o = "Wa" Then waval &= "," & arg
				If InStr(dropArg, "|" & o & "|") = 0 Then kept &= " " & tk & " " & enc_q(arg)
				i += 2
				Continue While
			End If
			If o = "g" Then bg = True
			If InStr(dropFlag, "|" & o & "|") = 0 Then kept &= " " & tk
		Else
			If firstbas = "" AndAlso LCase(Right(tk, 4)) = ".bas" Then firstbas = tk
		End If
		i += 1
	Wend
	'the backend can also be in the source (#cmdline): without debug data of gas64 the object is refused later
	If genval <> "" AndAlso genval <> "gas64" AndAlso genval <> "gas" AndAlso genval <> "gcc" Then er = ML("Edit and Continue needs a program compiled with -gen gas64/gas -g or -gen gcc -g"): Return False
	If genval = "gcc" AndAlso optval <> "" AndAlso optval <> "0" Then er = ML("Edit and Continue with -gen gcc needs -O0 (no optimization)"): Return False
	If Not bg Then kept &= " -g"
	If mainname = "" Then mainname = firstbas
	mainname = GetFileName(mainname, False)
	'-gen gcc: the file of the module from the DWARF is in upper case (ENCGCC.BAS), -m must be the same name
	If LCase(GetFileName(md.file, False)) = LCase(mainname) Then mainname = GetFileName(md.file, False)
	Dim As String logfile = GetUserTempPath("EditAndContinue.log")
	Dim As String cwd = md.dir
	If cwd = "" Then cwd = WGet(EncFbcFolder)
	If Dir(objname) <> "" Then Kill objname
	'The assembler of the compiler (bin\win32 or bin\win64 near fbc): fbc gives only the final asm (-rr) and the object is
	'made here, so the resources of the program (.rc in #cmdline of the source) are not compiled every time
	'(Linux: fbc -c, no resources)
	#ifdef __FB_WIN32__
		Dim As String asexe = GetFolderName(t(0)) & "bin\" & IIf(ENC_T32, "win32", "win64") & "\as.exe"
		If GetFolderName(t(0)) = "" OrElse Dir(asexe) = "" Then asexe = ""
	#else
		Dim As String asexe
	#endif
	Dim As String asmname = Left(objname, InStrRev(objname, ".") - 1) & ".asm"
	If asexe <> "" AndAlso Dir(asmname) <> "" Then Kill asmname
	'-b: the file can also be .frm (fbc takes only .bas/.bi without -b)
	Dim As String full = enc_q(t(0)) & kept & IIf(asexe <> "", " -rr", " -c") & " -b " & enc_q(md.file) & " -o " & enc_q(objname) & " -m " & enc_q(mainname)
	ShowMessages(Time & ": " & ML("Edit and Continue") & ": " & full)
	Dim As Long exitcode = 1
	If enc_run(full, cwd, logfile, exitcode) = False Then er = ML("Error: Couldn't Create Process") & ": " & t(0): Return False
	Dim As String lg
	enc_readfile(logfile, lg)
	If Trim(lg, Any !" \r\n") <> "" Then ShowMessages(lg)
	If asexe <> "" AndAlso exitcode = 0 Then
		If Dir(asmname) = "" Then er = ML("Compilation failed") & ": " & md.file: Return False
		'like fbc: --32/--64, the options of -Wa
		Dim As String asargs
		Dim As Long wp = 2
		While wp <= Len(waval)
			Dim As Long wq = InStr(wp, waval, ",")
			If wq = 0 Then wq = Len(waval) + 1
			If wq > wp Then asargs &= " " & Mid(waval, wp, wq - wp)
			wp = wq + 1
		Wend
		Dim As String asfull = enc_q(asexe) & IIf(ENC_T32, " --32 ", " --64 ") & enc_q(asmname) & " -o " & enc_q(objname) & asargs
		ShowMessages(Time & ": " & ML("Edit and Continue") & ": " & asfull)
		exitcode = 1
		If enc_run(asfull, cwd, logfile, exitcode) = False Then er = ML("Error: Couldn't Create Process") & ": " & asexe: Return False
		enc_readfile(logfile, lg)
		If Trim(lg, Any !" \r\n") <> "" Then ShowMessages(lg)
		Kill asmname
	End If
	If exitcode <> 0 OrElse Dir(objname) = "" Then er = ML("Compilation failed") & ": " & md.file: Return False
	#ifndef __FB_WIN32__
		If enc_rtlib_add(objname, t(0), cwd, logfile, er) = False Then Return False
	#endif
	Return True
End Function

'=========================== Object file (ELF x86-64, Linux) ===========================
'Like a COFF object: section i of the ELF file is pl.sec(i), the relocations with the types of COFF x86-64 and their
'addends in the data (ADDR64 1, REL32 4, SECREL 11 in the debug data), 102: ADDR32 with sign, 100: GOTPCREL
Private Function enc_elf_read(ByRef d As String, ByRef pl As EncPlan, ByRef er As String) As Boolean
	Dim As UByte Ptr b = StrPtr(d)
	If b[4] <> 2 OrElse *Cast(UShort Ptr, b + 16) <> 1 OrElse *Cast(UShort Ptr, b + 18) <> 62 Then er = "Not an object file x86-64 (ELF)": Return False
	Dim As ULongInt shoff = *Cast(ULongInt Ptr, b + &h28)
	Dim As Long shnum = *Cast(UShort Ptr, b + &h3C), shstrndx = *Cast(UShort Ptr, b + &h3E)
	If shoff = 0 OrElse shoff + shnum * 64 > Len(d) OrElse shstrndx >= shnum Then er = "Not an object file x86-64 (ELF)": Return False
	Dim As ULongInt stroff = *Cast(ULongInt Ptr, b + shoff + shstrndx * 64 + &h18)
	pl.is32 = False
	pl.nsec = shnum - 1
	ReDim pl.sec(shnum)
	pl.textsec = 0
	pl.ngot = 0
	Dim As Long symsec = 0
	For i As Long = 1 To shnum - 1
		Dim As UByte Ptr h = b + shoff + i * 64
		pl.sec(i).nm = *Cast(ZString Ptr, b + stroff + *Cast(ULong Ptr, h))
		If *Cast(ULong Ptr, h + 4) = 2 Then symsec = i 'SHT_SYMTAB
	Next
	'the relocations (SHT_RELA): their addends in the file
	For i As Long = 1 To shnum - 1
		Dim As UByte Ptr h = b + shoff + i * 64
		If *Cast(ULong Ptr, h + 4) <> 4 Then Continue For
		Dim As Long ts = *Cast(ULong Ptr, h + &h2C)
		If ts < 1 OrElse ts >= shnum Then Continue For
		Dim As UByte Ptr th = b + shoff + ts * 64
		Dim As ULongInt tofs = *Cast(ULongInt Ptr, th + &h18), tlen = *Cast(ULongInt Ptr, th + &h20)
		Dim As Boolean tbss = (*Cast(ULong Ptr, th + 4) = 8), talloc = (*Cast(ULongInt Ptr, th + 8) And 2) <> 0
		Dim As Boolean tdbg = (Left(pl.sec(ts).nm, 7) = ".debug_")
		Dim As ULongInt rofs = *Cast(ULongInt Ptr, h + &h18)
		Dim As Long n = *Cast(ULongInt Ptr, h + &h20) \ 24
		With pl.sec(ts)
			.nrel = n
			ReDim .relofs(n): ReDim .relsym(n): ReDim .reltyp(n)
			For r As Long = 0 To n - 1
				Dim As UByte Ptr e = b + rofs + r * 24
				Dim As ULongInt ro = *Cast(ULongInt Ptr, e), info = *Cast(ULongInt Ptr, e + 8)
				Dim As LongInt addend = *Cast(LongInt Ptr, e + 16)
				Dim As Long rt = info And &hFFFFFFFF, ct, w
				Select Case rt
				Case 0: ct = 0: w = 0                     'R_X86_64_NONE
				Case 1: ct = 1: w = 8                     'R_X86_64_64
				Case 2, 4: ct = 4: w = 4: addend += 4     'R_X86_64_PC32, PLT32
				Case 10, 11: ct = IIf(tdbg, 11, 102): w = 4 'R_X86_64_32, 32S
				Case 9, 41, 42: ct = 100: w = 4: addend += 4: pl.ngot += 1 'GOTPCREL, GOTPCRELX, REX_GOTPCRELX
				Case Else
					If talloc Then er = "Relocation " & rt & " (ELF)": Return False
					ct = 0: w = 0
				End Select
				.relofs(r) = ro: .relsym(r) = info Shr 32: .reltyp(r) = ct
				If w > 0 AndAlso Not tbss AndAlso ro + w <= tlen AndAlso tofs + ro + w <= Len(d) Then
					If w = 8 Then *Cast(LongInt Ptr, b + tofs + ro) = addend Else *Cast(Long Ptr, b + tofs + ro) = CLng(addend)
				End If
			Next
		End With
	Next
	'the sections: COFF characteristics (&h80 no data, &h800 not loaded, alignment in bits 20-23)
	For i As Long = 1 To shnum - 1
		Dim As UByte Ptr h = b + shoff + i * 64
		Dim As ULong typ = *Cast(ULong Ptr, h + 4)
		Dim As ULongInt flags = *Cast(ULongInt Ptr, h + 8), fo = *Cast(ULongInt Ptr, h + &h18), sz = *Cast(ULongInt Ptr, h + &h20)
		Dim As ULongInt sal = *Cast(ULongInt Ptr, h + &h30)
		With pl.sec(i)
			.chr = 0
			If typ = 8 Then .chr Or= &h80
			If (flags And 2) = 0 Then .chr Or= &h800
			Dim As Long alc = 1
			While alc < 15 AndAlso (1ULL Shl (alc - 1)) < sal
				alc += 1
			Wend
			.chr Or= CULng(alc) Shl 20
			If typ = 8 OrElse fo + sz > Len(d) Then
				.praw = 0: .dat = String(sz, 0)
			Else
				.praw = fo: .dat = Mid(d, fo + 1, sz)
			End If
			.ofs = -1
			If .nm = ".text" AndAlso pl.textsec = 0 Then pl.textsec = i
		End With
	Next
	pl.raw = d
	If symsec = 0 Then er = ML("No debug data in the object file"): Return False
	'the symbols (COFF: kls 2 global, 3 static, 103 file; section 0 undefined or common, -1 absolute)
	Dim As UByte Ptr sh = b + shoff + symsec * 64
	Dim As ULongInt symofs = *Cast(ULongInt Ptr, sh + &h18), symsz = *Cast(ULongInt Ptr, sh + &h20)
	Dim As Long strsec = *Cast(ULong Ptr, sh + &h28)
	Dim As ULongInt str2 = *Cast(ULongInt Ptr, b + shoff + strsec * 64 + &h18)
	Dim As Long nsym = symsz \ 24
	pl.nsym = nsym
	ReDim pl.sym(nsym)
	For i As Long = 0 To nsym - 1
		Dim As UByte Ptr e = b + symofs + i * 24
		Dim As Long typ = e[4] And 15, sbind = e[4] Shr 4, shndx = *Cast(UShort Ptr, e + 6)
		With pl.sym(i)
			.value = *Cast(ULongInt Ptr, e + 8)
			If shndx = &hFFF1 Then
				.sec = -1
			ElseIf shndx = 0 OrElse shndx = &hFFF2 Then
				.sec = 0
			ElseIf shndx >= shnum Then
				.sec = -2
			Else
				.sec = shndx
			End If
			.kls = IIf(sbind = 0, 3, 2)
			If typ = 3 AndAlso .sec > 0 Then
				.nm = pl.sec(.sec).nm
			Else
				.nm = *Cast(ZString Ptr, b + str2 + *Cast(ULong Ptr, e))
			End If
			If typ = 4 Then .kls = 103
		End With
	Next
	Return True
End Function

#ifdef __FB_DARWIN__
'=========================== Object file (Mach-O x86-64, macOS) ===========================
'Like a COFF object: section i of the Mach-O file (the order of the sections of its segments, as n_sect of the
'symbols) is pl.sec(i), the values of the symbols are offsets in their sections. A relocation without symbol (of a
'section: r_extern 0) gets the symbol of its section, added after the symbols of the file (nm: the name of the
'section, value 0). The relocations with the types of COFF x86-64 and their addends in the data: ADDR64 1, REL32 4
'(SIGNED, BRANCH, SIGNED_1/2/4: S + A - (P + 4)), 102: ADDR32, 100: GOT (GOT_LOAD, GOT)
Private Function enc_macho_read(ByRef d As String, ByRef pl As EncPlan, ByRef er As String) As Boolean
	Dim As UByte Ptr b = StrPtr(d)
	If Len(d) < 32 OrElse *Cast(ULong Ptr, b + 12) <> 1 Then er = "Not an object file (Mach-O)": Return False 'MH_OBJECT
	#ifdef ENC_A64
		If *Cast(ULong Ptr, b + 4) <> &h0100000C Then er = "Not an object file arm64 (Mach-O)": Return False
	#else
		If *Cast(ULong Ptr, b + 4) <> &h01000007 Then er = "Not an object file x86-64 (Mach-O)": Return False
	#endif
	Dim As Long ncmds = *Cast(ULong Ptr, b + 16)
	Dim As ULongInt secaddr(Any), secrel(Any)
	Dim As Long secnrel(Any), symoff, nsyms, stroff, strsize
	Dim As Boolean secdw(Any)
	pl.is32 = False
	pl.ismacho = True
	pl.nsec = 0
	pl.textsec = 0
	pl.ngot = 0
	ReDim pl.sec(16)
	Dim As ULongInt o = 32
	For c As Long = 1 To ncmds
		If o + 8 > Len(d) Then Exit For
		Dim As ULong cmd = *Cast(ULong Ptr, b + o), cmdsize = *Cast(ULong Ptr, b + o + 4)
		If cmd = &h19 Then 'LC_SEGMENT_64: its sections (section_64, 80 bytes) after the 72 bytes of the segment
			Dim As Long nsects = *Cast(ULong Ptr, b + o + 64)
			For s As Long = 0 To nsects - 1
				Dim As UByte Ptr h = b + o + 72 + s * 80
				If h + 80 > b + Len(d) Then Exit For
				pl.nsec += 1
				Dim As Long i = pl.nsec
				If i > UBound(pl.sec) Then ReDim Preserve pl.sec(i * 2)
				ReDim Preserve secaddr(i), secrel(i), secnrel(i), secdw(i)
				Dim As ZString * 17 sn, sg
				For k As Long = 0 To 15: sn[k] = h[k]: sg[k] = h[16 + k]: Next
				Dim As ULongInt addr = *Cast(ULongInt Ptr, h + 32), sz = *Cast(ULongInt Ptr, h + 40)
				Dim As ULong fo = *Cast(ULong Ptr, h + 48), algn = *Cast(ULong Ptr, h + 52), flags = *Cast(ULong Ptr, h + 64)
				secaddr(i) = addr
				secrel(i) = *Cast(ULong Ptr, h + 56)
				secnrel(i) = *Cast(ULong Ptr, h + 60)
				With pl.sec(i)
					.nm = sn
					If sn = "dbgdat" OrElse sn = "dbgstr" Then .nm = "." & sn 'gas64 of fbc 1.20: without the dot
					'the DWARF of clang (-gen gcc): __DWARF,__debug_info -> .debug_info (enc_obj_dwarf)
					secdw(i) = sg = "__DWARF" AndAlso Left(sn, 8) = "__debug_"
					If secdw(i) Then .nm = "." & Mid(sn, 3)
					.chr = 0
					'code: S_ATTR_PURE_INSTRUCTIONS, S_ATTR_SOME_INSTRUCTIONS (arm64: pages read and execute)
					If (flags And &h80000400) <> 0 Then .chr Or= &h20
					Dim As Long styp = flags And &hFF
					'S_ZEROFILL, S_GB_ZEROFILL, S_THREAD_LOCAL_ZEROFILL: no data
					If styp = 1 OrElse styp = &hC OrElse styp = &h12 Then .chr Or= &h80
					'not loaded: the debug data of the linker (DWARF, unwind), the constructors (FB module constructors run
					'when the program starts)
					If (flags And &h02000000) <> 0 OrElse sg = "__DWARF" OrElse sg = "__LD" OrElse sn = "__eh_frame" _
						OrElse sn = "__mod_init_func" OrElse sn = "__mod_term_func" Then .chr Or= &h800
					Dim As Long alc = algn + 1
					If alc > 14 Then alc = 14
					.chr Or= CULng(alc) Shl 20
					If (.chr And &h80) <> 0 OrElse fo = 0 OrElse fo + sz > Len(d) Then
						.praw = 0: .dat = String(sz, 0)
					Else
						.praw = fo: .dat = Mid(d, fo + 1, sz)
					End If
					.ofs = -1
					.nrel = 0
					If .nm = "__text" AndAlso pl.textsec = 0 Then pl.textsec = i
				End With
			Next
		ElseIf cmd = 2 Then 'LC_SYMTAB
			symoff = *Cast(ULong Ptr, b + o + 8): nsyms = *Cast(ULong Ptr, b + o + 12)
			stroff = *Cast(ULong Ptr, b + o + 16): strsize = *Cast(ULong Ptr, b + o + 20)
		End If
		o += cmdsize
	Next
	pl.raw = d
	If nsyms = 0 OrElse symoff + nsyms * 16 > Len(d) Then er = ML("No debug data in the object file"): Return False
	'the symbols (COFF: kls 2 global, 3 static; section 0 undefined or common, -1 absolute, -2 other), then the symbols
	'of the sections
	pl.nsym = nsyms + pl.nsec
	ReDim pl.sym(pl.nsym)
	For i As Long = 0 To nsyms - 1
		Dim As UByte Ptr e = b + symoff + i * 16
		Dim As ULong strx = *Cast(ULong Ptr, e)
		Dim As Long ntype = e[4], nsect = e[5]
		With pl.sym(i)
			.value = *Cast(ULongInt Ptr, e + 8)
			.kls = IIf((ntype And 1) <> 0, 2, 3) 'N_EXT
			If strx < strsize Then .nm = *Cast(ZString Ptr, b + stroff + strx)
			If (ntype And &hE0) <> 0 Then 'N_STAB
				.sec = -2: .nm = "": .kls = 0
			ElseIf (ntype And &hE) = &hE Then 'N_SECT
				If nsect >= 1 AndAlso nsect <= pl.nsec Then
					.sec = nsect: .value -= secaddr(nsect)
				Else
					.sec = -2
				End If
			ElseIf (ntype And &hE) = 2 Then 'N_ABS
				.sec = -1
			ElseIf (ntype And &hE) = 0 Then 'N_UNDF (also common)
				.sec = 0
			Else
				.sec = -2
			End If
		End With
	Next
	For k As Long = 1 To pl.nsec
		With pl.sym(nsyms + k - 1)
			.nm = pl.sec(k).nm: .sec = k: .value = 0: .kls = 3
		End With
	Next
	'the relocations of the loaded sections and of the debug data (.dbgdat; DWARF: only the addresses, UNSIGNED of 8
	'bytes)
	For i As Long = 1 To pl.nsec
		With pl.sec(i)
			If ((.chr And &h800) <> 0 AndAlso Not secdw(i)) OrElse secnrel(i) = 0 Then Continue For
			Dim As Long n = secnrel(i)
			If secrel(i) + n * 8 > Len(d) Then er = "Relocations (Mach-O)": Return False
			ReDim .relofs(n): ReDim .relsym(n): ReDim .reltyp(n), .reladd(n)
			.nrel = 0
			Dim As LongInt addend 'arm64: ARM64_RELOC_ADDEND for the next relocation
			Dim As Boolean wsub 'SUBTRACTOR: the next relocation (UNSIGNED) with it
			For r As Long = 0 To n - 1
				Dim As UByte Ptr e = b + secrel(i) + r * 8
				Dim As Long ra = *Cast(Long Ptr, e)
				Dim As ULong info = *Cast(ULong Ptr, e + 4)
				If ra < 0 Then
					If secdw(i) Then Continue For
					er = "Scattered relocation (Mach-O)": Return False
				End If
				Dim As Long symnum = info And &hFFFFFF, rlen = (info Shr 25) And 3, rext = (info Shr 27) And 1, rtyp = info Shr 28
				Dim As Long w = IIf(rlen = 3, 8, 4)
				If secdw(i) Then
					'DWARF: SUBTRACTOR + UNSIGNED (a difference, already in the data), ADDEND: not addresses
					Dim As Boolean wassub = wsub
					wsub = (rtyp = 1)
					If rtyp <> 0 OrElse wassub OrElse w <> 8 Then Continue For
				End If
				#ifdef ENC_A64
					If rtyp = 10 Then 'ARM64_RELOC_ADDEND: the addend (24 bits with sign) in r_symbolnum
						addend = symnum: If addend >= &h800000 Then addend -= &h1000000
						Continue For
					End If
				#endif
				If ra + w > Len(.dat) Then er = "Relocation outside its section (Mach-O)": Return False
				If rext = 0 AndAlso (symnum < 1 OrElse symnum > pl.nsec) Then er = "Relocation " & rtyp & " without symbol (Mach-O)": Return False
				If rext <> 0 AndAlso symnum >= nsyms Then er = "Relocation " & rtyp & " (Mach-O symbol)": Return False
				Dim As UByte Ptr q = StrPtr(.dat) + ra
				Dim As LongInt cv
				If w = 8 Then cv = *Cast(LongInt Ptr, q) Else cv = *Cast(Long Ptr, q)
				Dim As LongInt A
				Dim As Long ct
				#ifdef ENC_A64
				Dim As LongInt ad = addend
				addend = 0
				Select Case rtyp
				Case 0 'ARM64_RELOC_UNSIGNED: S + A (r_extern 0: the address in the object)
					ct = IIf(w = 8, 1, 102)
					If rext <> 0 Then A = cv Else A = cv - CLngInt(secaddr(symnum))
					If w = 8 Then *Cast(LongInt Ptr, q) = A Else *Cast(Long Ptr, q) = CLng(A)
				Case 2, 3, 4, 5, 6 'BRANCH26, PAGE21, PAGEOFF12, GOT_LOAD_PAGE21, GOT_LOAD_PAGEOFF12: the addend not in the
					'instruction
					If rext = 0 Then er = "Relocation " & rtyp & " without symbol (Mach-O arm64)": Return False
					ct = 108 + rtyp '110 .. 114
					If rtyp >= 5 Then
						If pl.sym(symnum).got = 0 Then pl.ngot += 1: pl.sym(symnum).got = pl.ngot 'a slot for each symbol
					End If
				Case Else
					er = "Relocation " & rtyp & " (Mach-O arm64)": Return False
				End Select
				.relofs(.nrel) = ra
				.relsym(.nrel) = IIf(rext <> 0, symnum, nsyms + symnum - 1)
				.reltyp(.nrel) = ct
				.reladd(.nrel) = ad
				.nrel += 1
				Continue For
				#endif
				Select Case rtyp
				Case 0 'X86_64_RELOC_UNSIGNED: S + A (r_extern 0: the address in the object)
					ct = IIf(w = 8, 1, 102)
					If rext <> 0 Then A = cv Else A = cv - CLngInt(secaddr(symnum))
				Case 1, 2, 6, 7, 8 'SIGNED, BRANCH, SIGNED_1, SIGNED_2, SIGNED_4
					Dim As Long k = IIf(rtyp = 6, 1, IIf(rtyp = 7, 2, IIf(rtyp = 8, 4, 0)))
					ct = 4
					If rext <> 0 Then
						A = cv
					Else
						'the target in the object: after the displacement and the k bytes of the instruction after it
						Dim As LongInt target = CLngInt(secaddr(i)) + ra + 4 + k + cv
						A = target - CLngInt(secaddr(symnum)) - k
					End If
				Case 3, 4 'GOT_LOAD, GOT
					If rext = 0 Then er = "Relocation GOT without symbol (Mach-O)": Return False
					ct = 100: A = cv: pl.ngot += 1
				Case Else
					er = "Relocation " & rtyp & " (Mach-O)": Return False
				End Select
				If w = 8 Then *Cast(LongInt Ptr, q) = A Else *Cast(Long Ptr, q) = CLng(A)
				.relofs(.nrel) = ra
				.relsym(.nrel) = IIf(rext <> 0, symnum, nsyms + symnum - 1)
				.reltyp(.nrel) = ct
				.nrel += 1
			Next
		End With
	Next
	Return True
End Function
#endif

'=========================== Object file (COFF x86-64) ===========================
Private Function enc_coff_read(ByRef fname As String, ByRef pl As EncPlan, ByRef er As String) As Boolean
	Dim As String d
	If enc_readfile(fname, d) = False OrElse Len(d) < 20 Then er = ML("File not found") & ": " & fname: Return False
	If Left(d, 4) = Chr(&h7F) & "ELF" Then Return enc_elf_read(d, pl, er)
	#ifdef __FB_DARWIN__
		If *Cast(ULong Ptr, StrPtr(d)) = &hFEEDFACF Then Return enc_macho_read(d, pl, er)
	#endif
	Dim As UByte Ptr b = StrPtr(d)
	pl.is32 = (*Cast(UShort Ptr, b) = &h14C)
	If *Cast(UShort Ptr, b) <> &h8664 AndAlso Not pl.is32 Then er = "Not an object file x86-64/i386: " & fname: Return False
	If pl.is32 <> ENC_T32 Then er = "The object file is not for the program (32/64-bit): " & fname: Return False
	Dim As Long nsec = *Cast(UShort Ptr, b + 2)
	Dim As ULong psym = *Cast(ULong Ptr, b + 8), nsym = *Cast(ULong Ptr, b + 12)
	Dim As Long optsz = *Cast(UShort Ptr, b + 16)
	Dim As ULong strtab = psym + nsym * 18
	pl.raw = d
	pl.nsec = nsec
	ReDim pl.sec(nsec)
	pl.textsec = 0
	For i As Long = 1 To nsec
		Dim As UByte Ptr h = b + 20 + optsz + (i - 1) * 40
		Dim As ZString * 9 z
		For k As Long = 0 To 7: z[k] = h[k]: Next
		Dim As String nm = z
		If Left(nm, 1) = "/" Then nm = *Cast(ZString Ptr, b + strtab + ValInt(Mid(nm, 2)))
		With pl.sec(i)
			.nm = nm
			Dim As ULong sz = *Cast(ULong Ptr, h + 16), praw = *Cast(ULong Ptr, h + 20), prel = *Cast(ULong Ptr, h + 24)
			.nrel = *Cast(UShort Ptr, h + 32)
			.chr = *Cast(ULong Ptr, h + 36)
			.praw = praw
			If praw <> 0 AndAlso (.chr And &h80) = 0 Then .dat = Mid(d, praw + 1, sz) Else .dat = String(sz, 0)
			.ofs = -1
			ReDim .relofs(.nrel): ReDim .relsym(.nrel): ReDim .reltyp(.nrel)
			For r As Long = 0 To .nrel - 1
				.relofs(r) = *Cast(ULong Ptr, b + prel + r * 10)
				.relsym(r) = *Cast(ULong Ptr, b + prel + r * 10 + 4)
				.reltyp(r) = *Cast(UShort Ptr, b + prel + r * 10 + 8)
			Next
			If nm = ".text" AndAlso pl.textsec = 0 Then pl.textsec = i
		End With
	Next
	pl.nsym = nsym
	ReDim pl.sym(nsym)
	Dim As ULong i = 0
	While i < nsym
		Dim As UByte Ptr e = b + psym + i * 18
		With pl.sym(i)
			If *Cast(ULong Ptr, e) = 0 Then
				.nm = *Cast(ZString Ptr, b + strtab + *Cast(ULong Ptr, e + 4))
			Else
				Dim As ZString * 9 z
				For k As Long = 0 To 7: z[k] = e[k]: Next
				.nm = z
			End If
			.value = *Cast(ULong Ptr, e + 8)
			.sec = *Cast(Short Ptr, e + 12)
			.kls = e[16]
		End With
		i += 1 + e[17]
	Wend
	Return True
End Function

Private Function enc_sec_find(ByRef pl As EncPlan, ByRef nm As String) As Long
	For i As Long = 1 To pl.nsec
		If pl.sec(i).nm = nm Then Return i
	Next
	Return 0
End Function

'-gen gcc: the DWARF of the object. The addresses in it are section i at i Shl 40 (32-bit: 24) (relocations in a copy of
'the file), then symbol of the section + offset like the stabs of gas64
Private Function enc_obj_dwarf(ByRef pl As EncPlan, ByRef er As String) As Boolean
	Dim As Integer sz = Len(pl.raw)
	Dim As UByte Ptr b = Allocate(sz + 16)
	If b = 0 Then er = "Out of memory": Return False
	CopyMemory(b, StrPtr(pl.raw), sz)
	b[sz] = 0
	For i As Long = 1 To pl.nsec
		If Left(pl.sec(i).nm, 7) <> ".debug_" OrElse pl.sec(i).praw = 0 Then Continue For
		'Mach-O: the addends of the relocations are in the data of the section (enc_macho_read)
		If pl.ismacho AndAlso pl.sec(i).nrel > 0 AndAlso CLngInt(pl.sec(i).praw) + Len(pl.sec(i).dat) <= sz Then CopyMemory(b + pl.sec(i).praw, StrPtr(pl.sec(i).dat), Len(pl.sec(i).dat))
		For r As Long = 0 To pl.sec(i).nrel - 1
			Dim As LongInt o = CLngInt(pl.sec(i).praw) + pl.sec(i).relofs(r)
			Dim As Long rs = pl.sec(i).relsym(r)
			If rs < 0 OrElse rs >= pl.nsym Then Continue For
			Dim As Long ssec = pl.sym(rs).sec
			Dim As LongInt sval = pl.sym(rs).value
			Dim As Long rt = pl.sec(i).reltyp(r)
			If pl.is32 AndAlso rt = 6 Then 'i386 DIR32: section i at i Shl 24
				If o + 4 > sz Then Continue For
				Dim As ULong Ptr q4 = Cast(ULong Ptr, b + o)
				If ssec > 0 AndAlso ssec <= pl.nsec Then *q4 = (CULng(ssec) Shl 24) + CULng(sval) + *q4 Else *q4 = 0
				Continue For
			End If
			If pl.is32 AndAlso rt <> 11 Then Continue For
			Select Case rt
			Case 1 'ADDR64
				If o + 8 > sz Then Continue For
				Dim As LongInt Ptr q = Cast(LongInt Ptr, b + o)
				If ssec > 0 AndAlso ssec <= pl.nsec Then *q = (CLngInt(ssec) Shl 40) + sval + *q Else *q = 0
			Case 11 'SECREL (offset in the section of the symbol)
				If o + 4 > sz Then Continue For
				*Cast(ULong Ptr, b + o) += CULng(sval)
			End Select
		Next
	Next
	dwcap = True: dwcapnb = 0
	dwarf_extract("", 0, b, sz) 'deallocates b
	dwcap = False
	enc_dw_take(pl.st(), pl.nst)
	If pl.nst = 0 Then er = ML("No debug data in the object file"): Return False
	'section i at i Shl 40 -> symbol of the section + offset
	Dim As Long secsym(pl.nsec)
	For k As Long = 1 To pl.nsec
		secsym(k) = -1
		For j As Long = 0 To pl.nsym - 1
			If pl.sym(j).sec = k AndAlso pl.sym(j).kls = 3 AndAlso pl.sym(j).value = 0 AndAlso pl.sym(j).nm = pl.sec(k).nm Then secsym(k) = j: Exit For
		Next
		If secsym(k) < 0 Then
			For j As Long = 0 To pl.nsym - 1
				If pl.sym(j).sec = k AndAlso (pl.sym(j).nm <> "" OrElse pl.sym(j).kls <> 0) Then secsym(k) = j: Exit For
			Next
		End If
	Next
	For i As Long = 0 To pl.nst - 1
		With pl.st(i)
			If (.cod = 36 AndAlso .desc <> 0) OrElse .cod = 32 OrElse .cod = 38 OrElse .cod = 40 Then
				Dim As Long sh = IIf(pl.is32, 24, 40)
				If pl.is32 Then .value And= &hFFFFFFFFLL
				Dim As Long sc = .value Shr sh
				If sc >= 1 AndAlso sc <= pl.nsec AndAlso secsym(sc) >= 0 Then
					.sym = secsym(sc)
					.value = (.value And ((1LL Shl sh) - 1)) - pl.sym(.sym).value
				End If
			End If
		End With
	Next
	Return True
End Function

'the debug data of the object (values: addends, the symbols are in .sym)
Private Function enc_obj_stabs(ByRef pl As EncPlan, ByRef er As String) As Boolean
	Dim As Long sd = enc_sec_find(pl, ".dbgdat"), ss = enc_sec_find(pl, ".dbgstr")
	If pl.is32 Then sd = enc_sec_find(pl, ".stab"): ss = enc_sec_find(pl, ".stabstr")
	If (sd = 0 OrElse ss = 0) AndAlso enc_sec_find(pl, ".debug_info") > 0 Then Return enc_obj_dwarf(pl, er)
	If sd = 0 OrElse ss = 0 Then er = ML("No debug data in the object file"): Return False
	If pl.is32 Then
		'stabs of 12 bytes: string, type, other, desc, value (Long)
		Dim As Long n32 = Len(pl.sec(sd).dat) \ 12
		ReDim pl.st(n32)
		pl.nst = n32
		For i As Long = 0 To n32 - 1
			Dim As UByte Ptr e = StrPtr(pl.sec(sd).dat) + i * 12
			With pl.st(i)
				.cod = IIf(i = 0, 0, e[4]) 'the first one: header
				.desc = *Cast(UShort Ptr, e + 6)
				.value = *Cast(Long Ptr, e + 8)
				.s = enc_str(pl.sec(ss).dat, *Cast(ULong Ptr, e))
				.sym = -1
			End With
		Next
		For r As Long = 0 To pl.sec(sd).nrel - 1
			If pl.sec(sd).relofs(r) Mod 12 = 8 Then pl.st(pl.sec(sd).relofs(r) \ 12).sym = pl.sec(sd).relsym(r)
		Next
		Return True
	End If
	Dim As Long n = Len(pl.sec(sd).dat) \ 16
	ReDim pl.st(n)
	pl.nst = 0
	For i As Long = 0 To n - 1
		Dim As ULongInt full = *Cast(ULongInt Ptr, StrPtr(pl.sec(sd).dat) + i * 16)
		Dim As LongInt value = *Cast(LongInt Ptr, StrPtr(pl.sec(sd).dat) + i * 16 + 8)
		If full = 0 AndAlso value = 0 Then Continue For
		With pl.st(i)
			.cod = (full Shr 32) And &hFFFF
			.desc = (full Shr 48) And &hFFFF
			.value = value
			.s = enc_str(pl.sec(ss).dat, full And &hFFFFFFFF)
			.sym = -1
		End With
		pl.nst = i + 1
	Next
	For r As Long = 0 To pl.sec(sd).nrel - 1
		If pl.sec(sd).relofs(r) Mod 16 = 8 Then pl.st(pl.sec(sd).relofs(r) \ 16).sym = pl.sec(sd).relsym(r)
	Next
	Return True
End Function

#if Not defined(__FB_WIN32__) AndAlso Not defined(__FB_DARWIN__)
'Linux: a system call made by the program (Debug.bas, KPT_SYSCALL)
Private Function enc_syscall(nr As LongInt, a1 As LongInt, a2 As LongInt, a3 As LongInt = 0, a4 As LongInt = 0, a5 As LongInt = 0, a6 As LongInt = 0) As LongInt
	encsysarg(0) = nr: encsysarg(1) = a1: encsysarg(2) = a2: encsysarg(3) = a3
	encsysarg(4) = a4: encsysarg(5) = a5: encsysarg(6) = a6
	encsysret = -1
	exec_order(KPT_SYSCALL)
	Return encsysret
End Function
#endif

Private Sub enc_free(ad As LongInt, size As LongInt)
	If ad = 0 Then Exit Sub
	#ifdef __FB_WIN32__
		VirtualFreeEx(dbghand, Cast(Any Ptr, CUInt(ad)), 0, MEM_RELEASE)
	#elseif defined(__FB_DARWIN__)
		dbgmac_vm_deallocate(dbgmac_task, ad, (size + &h3FFF) And Not CLngInt(&h3FFF))
	#else
		enc_syscall(11, ad, size) 'munmap
	#endif
End Sub

Private Sub enc_flush(ad As LongInt, size As LongInt)
	#ifdef __FB_WIN32__
		FlushInstructionCache(dbghand, Cast(LPCVOID, CUInt(ad)), size)
	#elseif defined(__FB_DARWIN__) AndAlso defined(__FB_ARM__)
		Dim As Long cacheval = DBGMAC_MATTR_VAL_CACHE_FLUSH
		dbgmac_vm_machine_attribute(dbgmac_task, ad, size, DBGMAC_MATTR_CACHE, @cacheval)
	#endif
End Sub

'The code and data of the new module in its memory (no breakpoints there yet). arm64: without the breakpoints of
'DebugMac.bi dbgmac_write (a word CC of the data would be a BRK in the code pages)
Private Sub enc_wrnew(ad As LongInt, p As Any Ptr, n As LongInt)
	#ifdef ENC_A64
		dbgmac_rawwrite(ad, p, n)
	#else
		WriteProcessMemory(dbghand, Cast(LPVOID, CUInt(ad)), p, n, 0)
	#endif
End Sub

Private Function enc_alloc(size As LongInt) As LongInt
	#ifdef __FB_DARWIN__
		'macOS: the memory of the task of the program (Mach), 16 MB after its end (without ASLR the program is at
		'4 GB: call/jmp rel32 to the program). x86-64: read, write and execute; arm64: read and execute (W^X), the
		'writes of Debug.bas make a copy of the page writable (DebugMac.bi dbgmac_write)
		Dim As LongInt sz = (size + &h3FFF) And Not CLngInt(&h3FFF)
		Dim As LongInt a = (encimgend + &h1000000 + &hFFFF) And Not CLngInt(&hFFFF)
		If encnexthint > a Then a = encnexthint
		For k As Long = 0 To 100
			Dim As ULongInt adr = a
			If dbgenc_vm_allocate(dbgmac_task, @adr, sz, 0) = 0 Then 'VM_FLAGS_FIXED
				#ifdef __FB_ARM__
					dbgmac_vm_protect(dbgmac_task, adr, sz, 0, DBGMAC_VM_PROT_READ Or DBGMAC_VM_PROT_EXECUTE)
				#else
					dbgmac_vm_protect(dbgmac_task, adr, sz, 0, DBGMAC_VM_PROT_READ Or DBGMAC_VM_PROT_WRITE Or DBGMAC_VM_PROT_EXECUTE)
				#endif
				encnexthint = (adr + sz + &hFFFF) And Not CLngInt(&hFFFF)
				Return adr
			End If
			a += &h1000000
		Next
		Return 0
	#elseif Not defined(__FB_WIN32__)
		'Linux: mmap in the program, 256 MB after its end (its heap grows after it), below 2 GB (call rel32 to the
		'program, addresses of 32 bits of the code of gas64)
		Dim As LongInt a = (encimgend + &h10000000 + &hFFFF) And Not CLngInt(&hFFFF)
		If encnexthint > a Then a = encnexthint
		For k As Long = 0 To 64
			'PROT_READ|WRITE|EXEC, MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED_NOREPLACE
			Dim As LongInt r = enc_syscall(9, a, size, 7, &h22 Or &h100000, -1, 0)
			If r = a Then encnexthint = (a + size + &hFFFF) And Not CLngInt(&hFFFF): Return a
			If r > 0 AndAlso r < &h7FFFFFFFFFFF000LL Then enc_syscall(11, r, size) 'old kernel: another address
			a += &h1000000
			If a + size > &h7FFF0000 Then Exit For
		Next
		Return 0
	#else
	Dim As LongInt a = (encimgend + &hFFFF) And Not CLngInt(&hFFFF)
	For k As Long = 0 To 20000
		Dim As Any Ptr p = VirtualAllocEx(dbghand, Cast(Any Ptr, CUInt(a)), size, MEM_COMMIT Or MEM_RESERVE, PAGE_EXECUTE_READWRITE)
		If p Then Return CLngInt(Cast(UInteger, p))
		a += &h10000
	Next
	Return 0
	#endif
End Function

'The definition of the type number n in the stabs of the object ("" not found)
Private Function enc_tdef(ByRef pl As EncPlan, n As Long) As String
	Dim As String k = n & "="
	For i As Long = 0 To pl.nst - 1
		Dim As Long p = InStr(pl.st(i).s, k)
		While p > 0
			If p = 1 OrElse InStr("0123456789", Mid(pl.st(i).s, p - 1, 1)) = 0 Then Return Mid(pl.st(i).s, p + Len(k))
			p = InStr(p + 1, pl.st(i).s, k)
		Wend
	Next
	Return ""
End Function

Private Function enc_num(ByRef d As String, ByRef p As Long) As LongInt
	Dim As Long q = p
	If Mid(d, q, 1) = "-" Then q += 1
	While q <= Len(d) AndAlso InStr("0123456789", Mid(d, q, 1)) > 0: q += 1: Wend
	Dim As LongInt v = ValLng(Mid(d, p, q - p))
	p = q
	Return v
End Function

'The size of the type at d[p] in bytes (-1 not known)
Private Function enc_tsize(ByRef pl As EncPlan, ByRef d As String, ByVal p As Long, depth As Long) As LongInt
	If depth > 30 OrElse p > Len(d) Then Return -1
	Dim As String c = Mid(d, p, 1)
	If InStr("0123456789", c) > 0 Then
		Dim As Long n = enc_num(d, p)
		If Mid(d, p, 1) = "=" Then Return enc_tsize(pl, d, p + 1, depth + 1)
		Dim As String df = enc_tdef(pl, n)
		If df = "" Then Return -1
		Return enc_tsize(pl, df, 1, depth + 1)
	ElseIf c = "-" Then
		Select Case enc_num(d, p)
		Case -2, -5, -6, -16: Return 1
		Case -3, -7, -30: Return 2
		Case -1, -8, -12: Return 4
		Case -13, -31, -32: Return 8
		Case Else: Return -1
		End Select
	ElseIf c = "*" Then
		Return 8
	ElseIf c = "s" OrElse c = "u" Then
		p += 1
		Return enc_num(d, p)
	ElseIf Mid(d, p, 2) = "ar" Then 'ar<index type>;lo;hi;<element type>
		Dim As Long q = InStr(p, d, ";")
		If q = 0 Then Return -1
		q += 1
		Dim As LongInt lo = enc_num(d, q)
		If Mid(d, q, 1) <> ";" Then Return -1
		q += 1
		Dim As LongInt hi = enc_num(d, q)
		If Mid(d, q, 1) <> ";" Then Return -1
		Dim As LongInt es = enc_tsize(pl, d, q + 1, depth + 1)
		If es <= 0 OrElse hi < lo Then Return -1
		Return (hi - lo + 1) * es
	ElseIf c = "@" Then 'attribute (@s8;): the type after it
		Dim As Long q = InStr(p, d, ";")
		If q = 0 Then Return -1
		Return enc_tsize(pl, d, q + 1, depth + 1)
	End If
	Return -1
End Function

'NAME:S9, NAME:V20=ar1;0;9;9: the size of the variable (-1 not known)
Private Function enc_var_size(ByRef pl As EncPlan, ByRef stab As String) As LongInt
	Dim As Long p = InStr(stab, ":")
	If p = 0 Then Return -1
	p += 1
	While p <= Len(stab) AndAlso InStr("0123456789-", Mid(stab, p, 1)) = 0: p += 1: Wend
	Return enc_tsize(pl, stab, p, 0)
End Function

'The address of symbol + A: in a variable of the program when it is one
Private Function enc_sadr(ByRef pl As EncPlan, si As Long, A As LongInt) As LongInt
	With pl.sym(si)
		If .sec > 0 Then
			Dim As LongInt o = CLngInt(.value) + A
			For k As Long = 0 To pl.nal - 1
				If pl.al(k).sec = .sec AndAlso o >= pl.al(k).s0 AndAlso o < pl.al(k).s1 Then Return pl.al(k).target + (o - pl.al(k).s0)
			Next
		End If
		Return .adr + A
	End With
End Function

Private Function enc_relocate(ByRef pl As EncPlan, si As Long, ByRef er As String) As Boolean
	With pl.sec(si)
		For r As Long = 0 To .nrel - 1
			Dim As ULong o = .relofs(r)
			Dim As Long rs = .relsym(r)
			Dim As LongInt P = pl.base + .ofs + o
			Dim As UByte Ptr q = StrPtr(.dat) + o
			If pl.is32 Then
				Select Case .reltyp(r)
				Case 0 'IMAGE_REL_I386_ABSOLUTE
				Case 6 'DIR32
					*Cast(ULong Ptr, q) = CULng(enc_sadr(pl, rs, *Cast(Long Ptr, q)) And &hFFFFFFFFLL)
				Case 7 'DIR32NB
					*Cast(ULong Ptr, q) = CULng((enc_sadr(pl, rs, *Cast(Long Ptr, q)) - encexebase) And &hFFFFFFFFLL)
				Case 20 'REL32
					*Cast(ULong Ptr, q) = CULng((enc_sadr(pl, rs, *Cast(Long Ptr, q)) - (P + 4)) And &hFFFFFFFFLL)
				Case Else
					er = "Relocation " & .reltyp(r) & " (" & pl.sym(.relsym(r)).nm & ")": Return False
				End Select
				Continue For
			End If
			Select Case .reltyp(r)
			Case 0 'IMAGE_REL_AMD64_ABSOLUTE
			Case 1 'ADDR64
				*Cast(LongInt Ptr, q) = enc_sadr(pl, rs, *Cast(LongInt Ptr, q))
			Case 2 'ADDR32
				*Cast(ULong Ptr, q) = enc_sadr(pl, rs, *Cast(ULong Ptr, q))
			Case 3 'ADDR32NB
				*Cast(ULong Ptr, q) = enc_sadr(pl, rs, *Cast(ULong Ptr, q)) - encexebase
			Case 4 To 9 'REL32, REL32_1 .. REL32_5
				Dim As LongInt v = enc_sadr(pl, rs, *Cast(Long Ptr, q)) - (P + 4 + (.reltyp(r) - 4))
				If v < -2147483648LL OrElse v > 2147483647LL Then er = ML("Address too far") & ": " & pl.sym(.relsym(r)).nm: Return False
				*Cast(Long Ptr, q) = v
			Case 100 'ELF GOTPCREL: a slot of the GOT of the module with the address of the symbol
				If pl.ngotused >= pl.ngot Then er = "GOT": Return False
				*Cast(LongInt Ptr, StrPtr(pl.got) + pl.ngotused * 8) = enc_sadr(pl, rs, 0)
				Dim As LongInt v = pl.base + pl.gotofs + pl.ngotused * 8 + *Cast(Long Ptr, q) - (P + 4)
				pl.ngotused += 1
				If v < -2147483648LL OrElse v > 2147483647LL Then er = ML("Address too far") & ": " & pl.sym(.relsym(r)).nm: Return False
				*Cast(Long Ptr, q) = v
			Case 102 'ELF R_X86_64_32/32S: address of 32 bits
				Dim As LongInt v = enc_sadr(pl, rs, *Cast(Long Ptr, q))
				If v < -2147483648LL OrElse v > &hFFFFFFFFLL Then er = ML("Address too far") & ": " & pl.sym(.relsym(r)).nm: Return False
				*Cast(ULong Ptr, q) = CULng(v And &hFFFFFFFFLL)
			#ifdef ENC_A64
			Case 110 To 114 'arm64: BRANCH26, PAGE21, PAGEOFF12, GOT_LOAD_PAGE21, GOT_LOAD_PAGEOFF12
				Dim As ULong ins = *Cast(ULong Ptr, q)
				Dim As LongInt T
				If .reltyp(r) >= 113 Then
					'the slot of the GOT of the module with the address of the symbol
					Dim As Long gs = pl.sym(rs).got - 1
					If gs < 0 OrElse gs >= pl.ngot Then er = "GOT": Return False
					*Cast(LongInt Ptr, StrPtr(pl.got) + gs * 8) = enc_sadr(pl, rs, 0)
					T = pl.base + pl.gotofs + gs * 8 + .reladd(r)
				Else
					T = enc_sadr(pl, rs, .reladd(r))
				End If
				Select Case .reltyp(r)
				Case 110 'b/bl imm26
					Dim As LongInt v = T - P
					If (v And 3) <> 0 OrElse v < -&h8000000LL OrElse v >= &h8000000LL Then er = ML("Address too far") & ": " & pl.sym(rs).nm: Return False
					ins = (ins And &hFC000000) Or (CULng(v Shr 2) And &h3FFFFFF)
				Case 111, 113 'adrp: the page (4 KB) of the target from the page of the instruction
					Dim As LongInt pg = ((T And Not &hFFFLL) - (P And Not &hFFFLL)) Shr 12
					If pg < -&h100000LL OrElse pg >= &h100000LL Then er = ML("Address too far") & ": " & pl.sym(rs).nm: Return False
					ins = (ins And &h9F00001F) Or ((CULng(pg) And 3) Shl 29) Or (((CULng(pg) Shr 2) And &h7FFFF) Shl 5)
				Case 112, 114 'add imm12 or ldr/str [Xn, #imm12 * size]: the offset in the page
					Dim As Long off = T And &hFFF, sc = 0
					If (ins And &h3B000000) = &h39000000 Then 'load/store (unsigned offset): size, 128 bits for q
						sc = ins Shr 30
						If (ins And &h04000000) <> 0 AndAlso sc = 0 AndAlso (ins And &h00800000) <> 0 Then sc = 4
					End If
					If (off And ((1 Shl sc) - 1)) <> 0 Then er = "Relocation PAGEOFF12 not aligned: " & pl.sym(rs).nm: Return False
					ins = (ins And &hFFC003FF) Or (CULng(off Shr sc) Shl 10)
				End Select
				*Cast(ULong Ptr, q) = ins
			#endif
			Case Else
				er = "Relocation " & .reltyp(r) & " (" & pl.sym(.relsym(r)).nm & ")": Return False
			End Select
		Next
	End With
	Return True
End Function

'=========================== Phase 1: compile, load, compare (the program is not changed) ===========================
Private Function enc_prepare(ByRef pl As EncPlan, mi As Long, ByRef er As String) As Boolean
	Dim As EncModule Ptr om = @encmods(mi)
	pl.oldm = mi
	Static As Long objcount
	objcount += 1
	Dim As String objname = GetUserTempPath("EditAndContinue" & objcount & ".o")
	If enc_compile(*om, objname, er) = False Then Return False
	If enc_coff_read(objname, pl, er) = False Then Return False
	If enc_obj_stabs(pl, er) = False Then Return False
	enc_mod_build(pl.st(), 0, pl.nst - 1, pl.nm)
	Dim As EncModule Ptr nm = @pl.nm
	For i As Long = 0 To nm->npr - 1
		Dim As Long psc = IIf(nm->pr(i).sym >= 0, pl.sym(nm->pr(i).sym).sec, 0)
		If psc > 0 AndAlso psc <= pl.nsec Then
			Dim As LongInt o = pl.sym(nm->pr(i).sym).value + nm->pr(i).adr
			If o >= 0 AndAlso o + 16 <= Len(pl.sec(psc).dat) Then
				nm->pr(i).frame &= "#" & enc_frame_size(StrPtr(pl.sec(psc).dat) + o)
			Else
				nm->pr(i).frame &= "#-1"
			End If
		Else
			nm->pr(i).frame &= "#-1"
		End If
	Next
	'Types/Enums
	If om->types <> nm->types Then er = ML("A Type or an Enum was changed") & " (" & om->file & ")": Return False
	'procedures: same signature, changed or not
	For i As Long = 0 To nm->npr - 1
		With nm->pr(i)
			.oldi = enc_find_proc(*om, .key)
			If .oldi < 0 Then .changed = True: Continue For
			Dim As EncProc Ptr op = @om->pr(.oldi)
			If op->stab <> .stab OrElse op->sig <> .sig Then er = ML("The declaration of a procedure was changed") & ": " & .key: Return False
			Dim As Boolean same = (op->frame = .frame) AndAlso (op->nln = .nln)
			If same Then
				For k As Long = 0 To .nln - 1
					If op->ln(k).fl <> .ln(k).fl OrElse enc_map(op->ln(k).fl, op->ln(k).nu) <> .ln(k).nu Then same = False: Exit For
				Next
			End If
			If same AndAlso Not .ismain Then 'every line of the procedure (also comments) without change
				If (.lastnu - .nu) <> (op->lastnu - op->nu) Then same = False
				Dim As Long m0 = enc_map(op->fl, op->nu)
				For k As Long = op->nu To op->lastnu
					If same = False Then Exit For
					If enc_map(op->fl, k) <> m0 + k - op->nu OrElse m0 = 0 Then same = False
				Next
			End If
			.changed = Not same
		End With
	Next
	'main / {MODLEVEL}: a changed line outside the other procedures
	For f As Long = 0 To encnfm - 1
		If InStr(om->files, "|" & encfm(f).key & "|") = 0 Then Continue For
		Dim As Boolean touched = False
		For k As Long = 1 To encfm(f).na
			If encfm(f).mp(k) <> 0 Then Continue For
			Dim As Boolean inproc = False
			For i As Long = 0 To om->npr - 1
				If (Not om->pr(i).ismain) AndAlso om->pr(i).fl = encfm(f).key AndAlso k >= om->pr(i).nu AndAlso k <= om->pr(i).lastnu Then inproc = True: Exit For
			Next
			If Not inproc Then touched = True: Exit For
		Next
		If Not touched Then
			For k As Long = 1 To encfm(f).nb
				If encfm(f).ins(k) = False Then Continue For
				Dim As Boolean inproc = False
				For i As Long = 0 To nm->npr - 1
					If (Not nm->pr(i).ismain) AndAlso nm->pr(i).fl = encfm(f).key AndAlso k >= nm->pr(i).nu AndAlso k <= nm->pr(i).lastnu Then inproc = True: Exit For
				Next
				If Not inproc Then touched = True: Exit For
			Next
		End If
		If touched Then
			For i As Long = 0 To nm->npr - 1
				If nm->pr(i).ismain Then nm->pr(i).changed = True
			Next
		End If
	Next
	'variables: same type
	For i As Long = 0 To nm->nvr - 1
		With nm->vr(i)
			If .sym >= 0 Then pl.sym(.sym).isvar = True
			Dim As Long o = enc_find_var(*om, .key)
			If o >= 0 AndAlso om->vr(o).stab <> .stab Then er = ML("The type of a variable was changed") & ": " & Mid(.key, InStr(.key, "|") + 1): Return False
		End With
	Next
	'memory of the module near the program (jmp rel32, call rel32 to the program)
	pl.size = 0
	pl.codeofs = 0
	#ifdef ENC_A64
		Const ENC_NPASS = 1 'arm64: the data and the GOT (read and write), then the code from a page (read and execute)
	#else
		Const ENC_NPASS = 0
	#endif
	For pass As Long = 0 To ENC_NPASS
		For i As Long = 1 To pl.nsec
			With pl.sec(i)
				If (.chr And &h800) <> 0 OrElse Left(.nm, 4) = ".dbg" OrElse Left(.nm, 6) = ".debug" OrElse Left(.nm, 5) = ".stab" OrElse .nm = ".drectve" OrElse Left(.nm, 6) = ".ctors" OrElse Left(.nm, 6) = ".dtors" _
					OrElse Left(.nm, 11) = ".init_array" OrElse Left(.nm, 11) = ".fini_array" Then Continue For
				#ifdef ENC_A64
					If ((.chr And &h20) <> 0) <> (pass = 1) Then Continue For
				#endif
				Dim As Long al = (.chr Shr 20) And 15
				al = IIf(al = 0, 16, 1 Shl (al - 1))
				pl.size = (pl.size + al - 1) And Not CLngInt(al - 1)
				.ofs = pl.size
				pl.size += Len(.dat)
			End With
		Next
		If pass = 0 AndAlso pl.ngot > 0 Then
			pl.size = (pl.size + 7) And Not CLngInt(7)
			pl.gotofs = pl.size
			pl.size += pl.ngot * 8
			pl.got = String(pl.ngot * 8, 0)
		End If
		#ifdef ENC_A64
			If pass = 0 Then pl.size = (pl.size + &h3FFF) And Not CLngInt(&h3FFF): pl.codeofs = pl.size
		#endif
	Next
	pl.ngotused = 0
	pl.nstub = 0: pl.stubofs = 0: pl.stub = ""
	#ifndef __FB_WIN32__
		'the functions and variables of the shared libraries (not in the symbols of the program)
		If enc_exe_syms(er) = False Then Return False
		Dim As String extw()
		Dim As LongInt extadr()
		Dim As Boolean extfn()
		Dim As Long extn, extst()
		For i As Long = 0 To pl.nsym - 1
			With pl.sym(i)
				If .sec <> 0 OrElse .kls <> 2 OrElse .nm = "" Then Continue For
				If enc_xfind(.nm, "", True) <> 0 Then Continue For
				If extn > UBound(extw) Then ReDim Preserve extw(extn * 2 + 16)
				extw(extn) = .nm: extn += 1
			End With
		Next
		If extn > 0 Then
			'sorted, without the same name twice
			For i As Long = 1 To extn - 1
				Dim As String s = extw(i)
				Dim As Long j = i - 1
				While j >= 0 AndAlso extw(j) > s
					extw(j + 1) = extw(j): j -= 1
				Wend
				extw(j + 1) = s
			Next
			Dim As Long nu = 1
			For i As Long = 1 To extn - 1
				If extw(i) <> extw(nu - 1) Then extw(nu) = extw(i): nu += 1
			Next
			extn = nu
			ReDim extadr(extn - 1), extfn(extn - 1), extst(extn - 1)
			enc_ext_resolve(extw(), extn, extadr(), extfn())
			For i As Long = 0 To extn - 1
				extst(i) = -1
				If extadr(i) <> 0 AndAlso extfn(i) Then pl.nstub += 1
			Next
			If pl.nstub > 0 Then
				pl.size = (pl.size + 15) And Not CLngInt(15)
				pl.stubofs = pl.size
				pl.size += pl.nstub * 16
				pl.stub = String(pl.nstub * 16, 0)
				pl.nstub = 0
			End If
		End If
	#endif
	If pl.size = 0 Then pl.size = 16
	pl.base = enc_alloc(pl.size)
	If pl.base = 0 Then er = ML("No memory near the program"): Return False
	#ifdef ENC_A64
		If pl.codeofs > 0 Then dbgmac_vm_protect(dbgmac_task, pl.base, pl.codeofs, 0, DBGMAC_VM_PROT_READ Or DBGMAC_VM_PROT_WRITE)
	#endif
	'symbols
	If enc_exe_syms(er) = False Then Return False
	Dim As String unitfl = LCase(GetFileName(om->file, False))
	Dim As String missing
	'the symbols used by the relocations of the code and data: an undefined symbol without use is not needed
	'(_GLOBAL_OFFSET_TABLE_ of an object of gcc, local in the program)
	Dim As Boolean symused(pl.nsym)
	For s As Long = 1 To pl.nsec
		If (pl.sec(s).chr And &h800) <> 0 Then Continue For
		For r As Long = 0 To pl.sec(s).nrel - 1
			If pl.sec(s).relsym(r) >= 0 AndAlso pl.sec(s).relsym(r) < pl.nsym Then symused(pl.sec(s).relsym(r)) = True
		Next
	Next
	For i As Long = 0 To pl.nsym - 1
		With pl.sym(i)
			If .nm = "" AndAlso .sec = 0 Then Continue For
			If .sec > 0 Then
				If pl.sec(.sec).ofs >= 0 Then .adr = pl.base + pl.sec(.sec).ofs + .value Else .adr = 0
				'named data (not a variable of the debug data): the one of the program (vtable, RTTI, ...)
				If .sec <> pl.textsec AndAlso Not .isvar AndAlso (.kls = 2 OrElse .kls = 3) AndAlso pl.sec(.sec).ofs >= 0 _
					AndAlso Left(.nm, 1) <> "." AndAlso Left(.nm, 3) <> "Lt_" AndAlso Left(.nm, 4) <> "_Lt_" AndAlso Left(.nm, 2) <> "_{" AndAlso .nm <> pl.sec(.sec).nm Then
					Dim As LongInt x = enc_xfind(.nm, unitfl, .kls = 2)
					If x Then .adr = x: .fixed = True
				End If
			ElseIf .sec = 0 Then
				If .kls = 2 Then
					.adr = enc_xfind(.nm, unitfl, True)
					#ifndef __FB_WIN32__
						Dim As Long k = IIf(.adr = 0 AndAlso extn > 0, enc_ext_idx(extw(), extn, .nm), -1)
						If k >= 0 AndAlso extadr(k) <> 0 Then
							.adr = extadr(k)
							Dim As LongInt dist = .adr - pl.base
							#ifdef ENC_A64
								Const ENC_FAR = &h7000000LL 'b/bl: 128 MB
							#else
								Const ENC_FAR = &h70000000LL 'call rel32: 2 GB
							#endif
							If CBool(extfn(k)) AndAlso CBool(dist < -ENC_FAR OrElse dist > ENC_FAR) Then
								'a function of a library, far from the module: jmp [rip+0] / its address (arm64: ldr x16, #8;
								'br x16; its address)
								If extst(k) < 0 Then
									extst(k) = pl.nstub: pl.nstub += 1
									Dim As UByte Ptr sb = StrPtr(pl.stub) + extst(k) * 16
									#ifdef ENC_A64
										*Cast(ULong Ptr, sb) = &h58000050: *Cast(ULong Ptr, sb + 4) = &hD61F0200
										*Cast(LongInt Ptr, sb + 8) = extadr(k)
									#else
										sb[0] = &hFF: sb[1] = &h25
										*Cast(LongInt Ptr, sb + 6) = extadr(k)
									#endif
								End If
								.adr = pl.base + pl.stubofs + extst(k) * 16
							End If
						End If
					#endif
					If .adr = 0 AndAlso symused(i) Then missing &= " " & .nm
				End If
			ElseIf .sec = -1 Then
				.adr = .value
			End If
		End With
	Next
	If missing <> "" Then er = ML("Not in the program (restart it)") & ":" & missing: enc_free(pl.base, pl.size): pl.base = 0: Return False
	'variables of the program: the range of each one up to the next variable or named symbol of its section
	ReDim pl.al(nm->nvr)
	pl.nal = 0
	For i As Long = 0 To nm->nvr - 1
		Dim As Long o = enc_find_var(*om, nm->vr(i).key)
		Dim As Long vs = nm->vr(i).sym
		If o < 0 OrElse vs < 0 Then Continue For
		Dim As Long sc = pl.sym(vs).sec
		If sc <= 0 Then
			pl.sym(vs).adr = om->vr(o).adr: pl.sym(vs).fixed = True 'external symbol of the variable
			Continue For
		End If
		Dim As LongInt s0 = CLngInt(pl.sym(vs).value) + nm->vr(i).adr
		Dim As LongInt s1 = Len(pl.sec(sc).dat)
		For j As Long = 0 To nm->nvr - 1
			Dim As Long js = nm->vr(j).sym
			If j <> i AndAlso js >= 0 AndAlso pl.sym(js).sec = sc Then
				Dim As LongInt x = CLngInt(pl.sym(js).value) + nm->vr(j).adr
				If x > s0 AndAlso x < s1 Then s1 = x
			End If
		Next
		For j As Long = 0 To pl.nsym - 1
			If pl.sym(j).sec = sc AndAlso pl.sym(j).nm <> "" AndAlso Left(pl.sym(j).nm, 1) <> "." AndAlso CLngInt(pl.sym(j).value) > s0 AndAlso CLngInt(pl.sym(j).value) < s1 Then s1 = pl.sym(j).value
		Next
		'its size: the data after it (string literals, ...) is the one of the new module
		Dim As LongInt vsz = enc_var_size(pl, nm->vr(i).stab)
		If vsz > 0 AndAlso s0 + vsz < s1 Then s1 = s0 + vsz
		If s1 <= s0 Then s1 = s0 + 1
		With pl.al(pl.nal)
			.sec = sc: .s0 = s0: .s1 = s1: .target = om->vr(o).adr
		End With
		pl.nal += 1
	Next
	'debug data with the addresses
	For i As Long = 0 To pl.nst - 1
		If pl.st(i).sym >= 0 Then pl.st(i).value = enc_sadr(pl, pl.st(i).sym, pl.st(i).value)
	Next
	For i As Long = 0 To nm->npr - 1
		If nm->pr(i).sym >= 0 Then nm->pr(i).adr += pl.sym(nm->pr(i).sym).adr
	Next
	For i As Long = 0 To nm->nvr - 1
		If nm->vr(i).sym >= 0 Then nm->vr(i).adr = enc_sadr(pl, nm->vr(i).sym, nm->vr(i).adr)
	Next
	For i As Long = 1 To pl.nsec
		If pl.sec(i).ofs >= 0 Then
			If enc_relocate(pl, i, er) = False Then enc_free(pl.base, pl.size): pl.base = 0: Return False
		End If
	Next
	Return True
End Function

'index of the procedure of the debugger at this address
Private Function enc_dbg_proc(adr As LongInt, first As Long = 1, withstale As Boolean = False) As Long
	For j As Long = first To procnb
		If proc(j).db = adr AndAlso (withstale OrElse proc(j).stale = False) Then Return j
	Next
	Return 0
End Function

Private Sub enc_jmp(fromad As LongInt, toad As LongInt)
	#ifdef ENC_A64
		'b imm26 (the module is less than 128 MB from the program)
		Dim As ULong ins = &h14000000 Or (CULng((toad - fromad) Shr 2) And &h3FFFFFF)
		WriteProcessMemory(dbghand, Cast(LPVOID, CUInt(fromad)), @ins, 4, 0)
		enc_flush(fromad, 4)
		Exit Sub
	#endif
	Dim As UByte jmp(4)
	jmp(0) = &hE9
	*Cast(Long Ptr, @jmp(1)) = CLng(toad - (fromad + 5))
	WriteProcessMemory(dbghand, Cast(LPVOID, CUInt(fromad)), @jmp(0), 5, 0)
	enc_flush(fromad, 5)
End Sub

'=========================== Phase 2: the program is changed ===========================
'the next procedure in the debug data is changed (loaded in the debugger)
Private Function enc_next_changed(ByRef pl As EncPlan, i As Long) As Boolean
	For k As Long = i + 1 To pl.nst - 1
		If pl.st(k).cod = 36 AndAlso pl.st(k).desc <> 0 AndAlso pl.st(k).s <> "" Then
			For p As Long = 0 To pl.nm.npr - 1
				If pl.nm.pr(p).s0 = k Then Return pl.nm.pr(p).changed
			Next
			Return True
		End If
	Next
	Return False
End Function

Private Sub enc_commit(ByRef pl As EncPlan, ByRef applied As String)
	Dim As EncModule Ptr om = @encmods(pl.oldm), nm = @pl.nm
	'code and data
	For i As Long = 1 To pl.nsec
		With pl.sec(i)
			If .ofs >= 0 AndAlso Len(.dat) > 0 AndAlso (.chr And &h80) = 0 Then
				enc_wrnew(pl.base + .ofs, StrPtr(.dat), Len(.dat))
			End If
		End With
	Next
	If pl.ngot > 0 Then enc_wrnew(pl.base + pl.gotofs, StrPtr(pl.got), Len(pl.got))
	If Len(pl.stub) > 0 Then enc_wrnew(pl.base + pl.stubofs, StrPtr(pl.stub), Len(pl.stub))
	enc_flush(pl.base, pl.size)
	'old procedures of the debugger (before the new ones are added)
	Dim As Long olddbg(nm->npr)
	For i As Long = 0 To nm->npr - 1
		If nm->pr(i).changed AndAlso nm->pr(i).oldi >= 0 Then olddbg(i) = enc_dbg_proc(om->pr(nm->pr(i).oldi).adr)
	Next
	'debug data of the changed procedures (like debug_extract)
	Dim As Long linestart = linenb + 1, procstart = procnb + 1, vrbgblsave = vrbgbl
	proc(procnb + 1).vr = vrbloc + 1
	udtcpt = udtmax - TYPESTD
	skipline = False
	flagmain = (enc_find_proc(*nm, "main") >= 0)
	encloading = True: encprocstart = procstart
	Dim As String d
	Dim As Boolean gen997
	Dim As Long i = 0
	While i < pl.nst
		With pl.st(i)
			Select Case .cod
			Case 100
				dbg_file(.s, .value)
				If .s <> "" Then
					If Right(.s, 1) = "\" OrElse Right(.s, 1) = "/" Then
						d = .s
					Else
						Dim As Long sx = check_source(enc_lc(d & .s))
						If sx >= 0 Then sourceix = sx
					End If
				End If
			Case 32, 38, 40
				parse_var(.s, .value)
			Case 128, 160
				If skipline = False OrElse stab_is_typedef(.s) Then parse_var(.s, .value)
			Case 132
				dbg_include(.s)
			Case 36
				If .desc <> 0 AndAlso .s <> "" Then
					Dim As Long p = -1
					For k As Long = 0 To nm->npr - 1
						If nm->pr(k).s0 = i Then p = k: Exit For
					Next
					If p >= 0 AndAlso nm->pr(p).changed = False Then
						'procedure not changed: only the definitions of types in it
						For k As Long = i + 1 To nm->pr(p).s1
							If pl.st(k).cod = 128 AndAlso stab_is_typedef(pl.st(k).s) Then parse_var(pl.st(k).s, pl.st(k).value)
							If pl.st(k).cod = 132 Then dbg_include(pl.st(k).s)
						Next
						i = nm->pr(p).s1 + 1
						Continue While
					End If
				End If
				Dim As Boolean wasin = (skipline = False)
				dbg_proc(.s, .desc, .value)
				If CBool(.desc = 0) AndAlso gen997 AndAlso wasin Then
					'-gen gcc: procedure added by the compiler (DebugDwarf.bas dw_procs)
					proc(procnb).nu = -1
					While linenb >= linestart AndAlso rline(linenb).px = procnb
						linenb -= 1
					Wend
				End If
				gen997 = False
			Case 68
				'32-bit: the line of the stabd before main (an address): only before a new main, like debug_extract
				If .sym >= 0 AndAlso enc_next_changed(pl, i) = False Then i += 1: Continue While
				If skipline = False Then dbg_line(.desc, .value)
			Case 224
				If skipline = False Then dbg_epilog(.value)
			Case 996 '32-bit -gen gcc: a line before main (DebugDwarf.bas dw_procs)
				If flagmain AndAlso enc_next_changed(pl, i) Then linenb += 1
			Case 997
				gen997 = True
			Case 998
				If skipline = False Then proc(procnb).frofs = .value
			Case 999
				If skipline = False Then proc(procnb).rvadr = .value
			End Select
		End With
		i += 1
	Wend
	dbg_file("", 0)
	vrbgbl = vrbgblsave
	encloading = False
	flagmain = False
	skipline = False
	For l As Long = linestart To linenb
		rline(l).sv = 0 'put_breakcpu reads one byte
	Next
	Dim As Integer ccsave = ccstate
	put_breakcpu(linestart) 'CC on the new lines
	If ccsave <> KCC_ALL Then
		'after Start (fast run: CC only on the breakpoints) the new lines are like the other lines: without CC
		For l As Long = linestart To linenb
			WriteProcessMemory(dbghand, Cast(LPVOID, CUInt(rline(l).ad)), @rline(l).sv, 1, 0)
		Next
		ccstate = ccsave
	End If
	'jmp from the old procedures to the new ones
	For k As Long = 0 To nm->npr - 1
		If nm->pr(k).changed = False Then
			'the copy of a procedure not changed (called by the new code without relocation): to the old one
			If nm->pr(k).oldi >= 0 AndAlso nm->pr(k).adr <> om->pr(nm->pr(k).oldi).adr Then
				If nm->pr(k).adr >= pl.base AndAlso nm->pr(k).adr < pl.base + pl.size Then enc_jmp(nm->pr(k).adr, om->pr(nm->pr(k).oldi).adr)
				nm->pr(k).adr = om->pr(nm->pr(k).oldi).adr
			End If
			Continue For
		End If
		Dim As Long nj = enc_dbg_proc(nm->pr(k).adr, procstart)
		If nm->pr(k).oldi < 0 OrElse olddbg(k) = 0 Then
			If nj Then applied &= " " & proc(nj).nm & " (" & ML("new") & ")"
			Continue For
		End If
		Dim As Long oj = olddbg(k)
		Dim As LongInt oad = proc(oj).db
		For l As Long = 1 To linestart - 1
			If rline(l).px = oj AndAlso rline(l).ad = oad Then rline(l).ad = 0 'no more CC on the first instruction
		Next
		enc_jmp(oad, nm->pr(k).adr)
		proc(oj).stale = True
		applied &= " " & proc(oj).nm
	Next
	'the lines of the old procedures move with the changes of the source
	For k As Long = 0 To om->npr - 1
		Dim As Long oj = enc_dbg_proc(om->pr(k).adr, 1, True)
		If oj = 0 Then Continue For
		For l As Long = 1 To linestart - 1
			If rline(l).px <> oj OrElse rline(l).nu = 99999999 Then Continue For
			Dim As Long nl = enc_map(enc_full(source(rline(l).sx)), rline(l).nu)
			If nl > 0 Then rline(l).nu = nl
		Next
		Dim As Long np = enc_map(enc_full(source(proc(oj).sr)), proc(oj).nu)
		If np > 0 Then proc(oj).nu = np
	Next
	'the module is now the new one (procedures not changed: those of the program)
	Swap encmods(pl.oldm), pl.nm
End Sub

'=========================== Current line in a changed procedure: the same line of the new one ===========================
Private Sub enc_remap(ByRef oldkey As String, oldnu As Long, ByRef oldfl As String, oldframe As String, oldj As Long, ByRef msg As String)
	If oldj = 0 OrElse proc(oldj).stale = False Then Exit Sub
	'new procedure: the last one with this name in the modules
	Dim As EncProc Ptr np
	For mm As Long = 0 To encnmods - 1
		Dim As Long k = enc_find_proc(encmods(mm), oldkey)
		If k >= 0 AndAlso InStr(encmods(mm).files, "|" & oldfl & "|") > 0 Then np = @encmods(mm).pr(k): Exit For
	Next
	If np = 0 Then Exit Sub
	Dim As Long nj = enc_dbg_proc(np->adr)
	If nj = 0 Then Exit Sub
	If np->frame <> oldframe Then
		msg &= !"\r\n" & ML("The local variables of the current procedure were changed: its current call ends with the old code") & " (" & proc(nj).nm & ")"
		Exit Sub
	End If
	Dim As Long target = enc_map(oldfl, oldnu)
	If target = 0 Then 'the current line was changed: the first new line after the last line without change
		Dim As Long prevnew = np->nu
		For l As Long = oldnu - 1 To 1 Step -1
			Dim As Long t = enc_map(oldfl, l)
			If t > 0 Then prevnew = t: Exit For
		Next
		target = prevnew + 1
	Else
		'new lines just before the current line in the procedure (e.g. the fix of an error): from the first one
		Dim As Long fi = enc_fm(oldfl)
		If fi >= 0 Then
			While CBool(target - 1 > np->nu) AndAlso CBool(target - 1 <= encfm(fi).nb) AndAlso encfm(fi).ins(target - 1)
				target -= 1
			Wend
		End If
	End If
	'the line of the new procedure (the first one from target)
	Dim As Long best = 0
	For l As Long = 1 To linenb
		If rline(l).px <> nj OrElse rline(l).ad = proc(nj).db OrElse rline(l).nu = 99999999 Then Continue For
		If enc_full(source(rline(l).sx)) <> oldfl Then Continue For
		If rline(l).nu >= target AndAlso (best = 0 OrElse rline(l).nu < rline(best).nu) Then best = l
	Next
	If best = 0 Then
		msg &= !"\r\n" & ML("The current line is not in the new procedure: its current call ends with the old code")
		Exit Sub
	End If
	#ifdef __FB_WIN32__
		Dim vcontext As DBGCONTEXT
		vcontext.ContextFlags = CONTEXT_CONTROL Or CONTEXT_INTEGER
		DbgGetThreadContext(threadhs, @vcontext)
		Dim As Integer regbp = vcontext.regbp
		vcontext.regip = rline(best).ad
		DbgSetThreadContext(threadhs, @vcontext)
	#else
		exec_order(KPT_GETREGS)
		Dim As Integer regbp = regs.xbp
		regs.xip = rline(best).ad
		exec_order(KPT_SETREGS)
	#endif
	thread(threadcur).od = thread(threadcur).sv
	thread(threadcur).sv = best
	rlinecur = best
	procsv = nj
	proccurad = rline(best).ad
	For k As Long = 1 To procrnb
		If procr(k).idx = oldj AndAlso procr(k).thid = thread(threadcur).id AndAlso procr(k).sk = regbp Then procr(k).idx = nj
	Next
	msg &= !"\r\n" & ML("The execution goes on in the new procedure") & ": " & proc(nj).nm & ", " & ML("Line") & " " & rline(best).nu
End Sub

'=========================== Debug > Apply Code Changes ===========================
Private Function enc_failed(ByRef er As String, bAuto As Boolean) As Boolean
	If bAuto Then
		'Apply code changes automatically: the program continues with the old code only if the user wants
		Return MsgBox(ML("Edit and Continue") & ": " & er & !"\r\n\r\n" & ML("The changes are not applied. Continue with the old code?"), "VisualFBEditor", mtWarning, btYesNo) = mrYes
	End If
	MsgBox ML("Edit and Continue") & ": " & er & !"\r\n\r\n" & ML("The changes are not applied, the program continues with the old code."), "VisualFBEditor"
	Return False
End Function

'bAuto: before Continue or a Step (Options > Debugger > Debugging: Apply code changes automatically), nothing is said when
'nothing changed. Returns False when the program must not continue (the changes are not applied)
Function enc_apply(bAuto As Boolean = False) As Boolean
	Dim As String er, msg
	'stopped: after a step (RTSTEP) or at a breakpoint/cursor after Start (RTFRUN)
	If dbghand = 0 OrElse (runtype <> RTSTEP AndAlso runtype <> RTFRUN) OrElse thread(threadcur).sts <> KTHD_STOP Then
		If bAuto Then Return True
		MsgBox ML("Edit and Continue: the program must be stopped (Step, Breakpoint)"), "VisualFBEditor"
		Return False
	End If
	SaveAll()
	'changed files
	encnfm = 0
	ReDim encfm(encnsnap)
	For s As Long = 0 To encnsnap - 1
		Dim As String txt
		If enc_readfile(encsnapkey(s), txt) = False OrElse txt = encsnaptxt(s) Then Continue For
		Dim As String a(), b()
		Dim As Long na, nb
		enc_lines(encsnaptxt(s), a(), na)
		enc_lines(txt, b(), nb)
		encfm(encnfm).key = encsnapkey(s)
		encfm(encnfm).newtxt = txt
		enc_diff(a(), na, b(), nb, encfm(encnfm))
		encnfm += 1
	Next
	If encnfm = 0 Then
		If Not bAuto Then ShowMessages(Time & ": " & ML("Edit and Continue") & ": " & ML("No changes"))
		Return True
	End If
	If encnmods < 0 Then
		If enc_exe_modules(er) = False Then Return enc_failed(er, bAuto)
	End If
	'the modules with a changed file
	Dim As EncPlan pl(encnmods)
	Dim As Long npl = 0
	For mi As Long = 0 To encnmods - 1
		Dim As Boolean f = False
		For k As Long = 0 To encnfm - 1
			If InStr(encmods(mi).files, "|" & encfm(k).key & "|") > 0 Then f = True: Exit For
		Next
		If Not f Then Continue For
		If enc_prepare(pl(npl), mi, er) = False Then
			For k As Long = 0 To npl - 1
				enc_free(pl(k).base, pl(k).size)
			Next
			Return enc_failed(er, bAuto)
		End If
		npl += 1
	Next
	If npl = 0 Then
		If Not bAuto Then ShowMessages(Time & ": " & ML("Edit and Continue") & ": " & ML("The changed files are not in the program"))
		Return True
	End If
	'current line (before the change of the numbers of the lines)
	'(rlinecur: also the line of an exception, thread().sv is not changed by the crash)
	Dim As Long curln = IIf(rlinecur > 0 AndAlso rlinecur <= linenb, rlinecur, thread(threadcur).sv), curj = rline(curln).px
	Dim As Long curnu = rline(curln).nu
	Dim As String curfl = enc_full(source(rline(curln).sx)), curkey, curframe
	For mm As Long = 0 To encnmods - 1
		For k As Long = 0 To encmods(mm).npr - 1
			If encmods(mm).pr(k).adr = proc(curj).db Then curkey = encmods(mm).pr(k).key: curframe = encmods(mm).pr(k).frame: Exit For, For
		Next
	Next
	Dim As String applied
	For k As Long = 0 To npl - 1
		enc_commit(pl(k), applied)
	Next
	'the source files of the program are now the new ones
	For k As Long = 0 To encnfm - 1
		For s As Long = 0 To encnsnap - 1
			If encsnapkey(s) = encfm(k).key Then encsnaptxt(s) = encfm(k).newtxt
		Next
	Next
	If curkey <> "" Then enc_remap(curkey, curnu, curfl, curframe, curj, msg)
	'breakpoints of the editor on the new lines
	brknb = 0
	brk_apply()
	For j As Integer = 1 To brknb
		If brkol(j).typ < 3 Then WriteProcessMemory(dbghand, Cast(LPVOID, CUInt(brkol(j).ad)), @breakcpu, 1, 0)
	Next
	'stack of the procedures and their variables
	#ifdef __FB_WIN32__
		proc_newfast()
		dsp_change(thread(threadcur).sv)
	#else
		'GTK: the event of the menu holds the lock of GDK, the tree views take it (ThreadsEnter)
		ThreadsLeave
		proc_runnew()
		dsp_change(thread(threadcur).sv)
		ThreadsEnter
	#endif
	If applied = "" Then applied = " " & ML("no procedure changed")
	ShowMessages(Time & ": " & ML("Edit and Continue") & ": " & ML("Applied") & ":" & applied & msg)
	Return True
End Function

#endif