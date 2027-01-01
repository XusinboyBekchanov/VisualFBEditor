'#########################################################
'#  TargetPacks.bas                                      #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'The packages of the targets of the compiler (-target) and of GTK for the programs of Windows: the list
'Settings/TargetPacks.ini, the missing files, the download, the unpacking (Unpack.bas) and the folder of GTK (#689).
'It works in the IDE for Windows, Linux, FreeBSD and macOS. The questions and the messages are in Main.bas

#if defined(__USE_WINAPI__) Or (defined(__FB_UNIX__) And (Not defined(__FB_ANDROID__)) And (Not defined(__FB_JS__)) And (Not defined(__USE_UIKIT__)))
	#define __USE_TARGETPACKS__
#endif

#ifdef __USE_TARGETPACKS__
#include once "Unpack.bas"
#include once "mff/IniFile.bi"
#ifdef __FB_WIN32__
	#include once "win/wininet.bi"
	#define PackHost "windows"
	#define PackExe ".exe"
#else
	#ifdef __FB_DARWIN__
		#define PackHost "darwin"
	#elseif defined(__FB_FREEBSD__)
		#define PackHost "freebsd"
	#else
		#define PackHost "linux"
	#endif
	#define PackExe ""
	Extern "C"
		Declare Function pack_popen Alias "popen" (ByVal CommandLine As ZString Ptr, ByVal Mode As ZString Ptr) As FILE Ptr
		Declare Function pack_getpid Alias "getpid" () As Long
		Declare Function pack_pclose Alias "pclose" (ByVal f As FILE Ptr) As Long
	End Extern
#endif
#if defined(__FB_ARM__) And defined(__FB_64BIT__)
	#define PackProcessor "aarch64"
#elseif defined(__FB_ARM__)
	#define PackProcessor "arm"
#elseif defined(__FB_64BIT__)
	#define PackProcessor "x86_64"
#else
	#define PackProcessor "x86"
#endif

'A file of a package: "address|size|SHA-256|rules" in the list
Type PackFile
	URL As UString
	Size As LongInt
	SHA256 As String
	Rules As UString     'the files which are taken and their new names, "" - all (PackWriter in Unpack.bas)
End Type

Type TargetPack
	Section As UString
	Title As UString
	Files(Any) As PackFile
	FileCount As Integer
	Size As LongInt      'the sum of the files
	Compiler As UString  'the version of the compiler, "" - any
	Needs As UString     'the files, "/" in their paths, ";" between them
	Notes As UString     'the source and the licence, shown in the question
End Type

'Shows the progress of a download, False stops it
Type PackProgress As Function(Done As LongInt, Total As LongInt) As Boolean

'---------- The download ----------
'The bytes of an address: WinInet on Windows, curl or wget on the other systems (macOS has curl)
Type PackConnection
	#ifdef __FB_WIN32__
		hSession As HINTERNET
		hRequest As HINTERNET
	#else
		Pipe As FILE Ptr
	#endif
	URL As UString
	sError As UString
	Declare Function Open_(ByRef Address As WString) As Boolean
	Declare Function Read_(Buffer As UByte Ptr, Size As Integer) As Integer '0 - the end, -1 - an error
	Declare Function Close_(bStopped As Boolean) As Boolean
End Type

Private Function PackUrlIsSafe(ByRef URL As WString) As Boolean
	If Not (StartsWith(LCase(URL), "https://") OrElse StartsWith(LCase(URL), "http://")) Then Return False
	For i As Integer = 0 To Len(URL) - 1
		Select Case URL[i]
		Case Asc("a") To Asc("z"), Asc("A") To Asc("Z"), Asc("0") To Asc("9")
		Case Asc(":"), Asc("/"), Asc("."), Asc("-"), Asc("_"), Asc("~"), Asc("%"), Asc("+"), Asc("?"), Asc("&"), Asc("="), Asc("@")
		Case Else: Return False
		End Select
	Next
	Return True
End Function

#ifdef __FB_WIN32__
	Private Function PackConnection.Open_(ByRef Address As WString) As Boolean
		URL = Address
		Dim As WString * 32 Agent = "VisualFBEditor"
		'The proxy of the settings of Windows is used
		hSession = InternetOpenW(@Agent, INTERNET_OPEN_TYPE_PRECONFIG, NULL, NULL, 0)
		If hSession = 0 Then sError = ML("Unable to connect to the server") & ": " & URL: Return False
		'Windows 7 has TLS 1.1 and 1.2 turned off, GitHub needs them (31 - INTERNET_OPTION_SECURE_PROTOCOLS)
		Dim As DWORD Protocols, OptionSize = SizeOf(DWORD)
		If InternetQueryOptionW(hSession, 31, @Protocols, @OptionSize) Then
			Protocols Or= &h200 Or &h800
			InternetSetOptionW(hSession, 31, @Protocols, SizeOf(DWORD))
		End If
		Dim As DWORD Flags = INTERNET_FLAG_RELOAD Or INTERNET_FLAG_NO_CACHE_WRITE Or INTERNET_FLAG_NO_UI Or INTERNET_FLAG_NO_COOKIES
		hRequest = InternetOpenUrlW(hSession, URL.vptr, NULL, 0, Flags, 0)
		If hRequest = 0 Then
			sError = ML("Unable to connect to the server") & ": " & URL & " (" & GetLastError() & ")"
			Return False
		End If
		Dim As DWORD HttpStatus, StatusSize = SizeOf(DWORD)
		HttpQueryInfoW(hRequest, HTTP_QUERY_STATUS_CODE Or HTTP_QUERY_FLAG_NUMBER, @HttpStatus, @StatusSize, NULL)
		If HttpStatus <> 200 Then sError = ML("The server returned") & " " & HttpStatus & ": " & URL: Return False
		Return True
	End Function

	Private Function PackConnection.Read_(Buffer As UByte Ptr, Size As Integer) As Integer
		Dim As DWORD BytesRead
		If InternetReadFile(hRequest, Buffer, Size, @BytesRead) = 0 Then sError = ML("The connection was interrupted") & ": " & URL: Return -1
		Return BytesRead
	End Function

	Private Function PackConnection.Close_(bStopped As Boolean) As Boolean
		If hRequest Then InternetCloseHandle hRequest: hRequest = 0
		If hSession Then InternetCloseHandle hSession: hSession = 0
		Return sError = ""
	End Function
#else
	'The libraries of an AppImage are not for the programs of the system
	#define PackShell "unset LD_LIBRARY_PATH; "

	Private Function PackConnection.Open_(ByRef Address As WString) As Boolean
		URL = Address
		'The address has only the characters of PackUrlIsSafe. curl returns 22 for the errors of the server
		Dim As String sURL = "'" & Str(Address) & "'"
		Pipe = pack_popen(PackShell & "if command -v curl >/dev/null 2>&1; then exec curl -fsSL --connect-timeout 30 --speed-limit 1 --speed-time 60 " & sURL & " 2>/dev/null; elif command -v wget >/dev/null 2>&1; then exec wget -q --timeout=60 --tries=2 -O - " & sURL & "; else exit 127; fi", "r")
		If Pipe = 0 Then sError = ML("Unable to connect to the server") & ": " & URL
		Return Pipe <> 0
	End Function

	Private Function PackConnection.Read_(Buffer As UByte Ptr, Size As Integer) As Integer
		Return fread(Buffer, 1, Size, Pipe)
	End Function

	Private Function PackConnection.Close_(bStopped As Boolean) As Boolean
		If Pipe = 0 Then Return False
		'If it was stopped, curl ends itself: nobody reads its pipe
		Dim As Long ExitCode = (pack_pclose(Pipe) Shr 8) And 255
		Pipe = 0
		If sError = "" AndAlso Not bStopped AndAlso ExitCode <> 0 Then
			If ExitCode = 127 Then
				sError = ML("curl or wget is needed for the download")
			ElseIf ExitCode = 22 Then
				sError = ML("The server returned") & " 404...: " & URL
			Else
				sError = ML("Unable to connect to the server") & ": " & URL & " (" & ExitCode & ")"
			End If
		End If
		Return sError = ""
	End Function
#endif

'A file of a package to FileName. Its size and SHA-256 must be the ones of the list. Before, After_: the bytes of the files
'before it and of all the files, for OnProgress. Returns "" or the error
Private Function DownloadPack(ByRef Source As PackFile, ByRef FileName As WString, OnProgress As PackProgress, Before As LongInt = 0, Total As LongInt = 0) As UString
	If Len(Source.SHA256) <> 64 Then Return ML("The list of the packages has no SHA-256 of") & " " & Source.URL
	If Not PackUrlIsSafe(Source.URL) Then Return ML("Wrong address") & ": " & Source.URL
	Dim As PackConnection Connection
	Dim As UString sError
	Dim As Boolean bStopped
	If Connection.Open_(Source.URL) Then
		Dim As FILE Ptr f = PackOpenFile(FileName, True)
		If f = 0 Then
			sError = ML("Unable to write file") & ": " & FileName
			bStopped = True
		Else
			Const BufferSize_ = 65536
			Dim As UByte Ptr Buffer = Allocate(BufferSize_)
			Dim As Sha256 Hash
			Dim As LongInt Done
			Do
				Dim As Integer n = Connection.Read_(Buffer, BufferSize_)
				If n <= 0 Then Exit Do
				Hash.Add Buffer, n
				Done += n
				If Source.Size > 0 AndAlso Done > Source.Size Then bStopped = True: Exit Do
				If fwrite(Buffer, 1, n, f) <> n Then sError = ML("Unable to write file") & ": " & FileName: bStopped = True: Exit Do
				If OnProgress <> 0 AndAlso OnProgress(Before + Done, IIf(Total > 0, Total, Source.Size)) = False Then sError = ML("The download was stopped"): bStopped = True: Exit Do
			Loop
			Deallocate Buffer
			If fclose(f) <> 0 AndAlso sError = "" Then sError = ML("Unable to write file") & ": " & FileName
			If Not Connection.Close_(bStopped) AndAlso sError = "" Then sError = Connection.sError
			If sError = "" AndAlso ((Source.Size > 0 AndAlso Done <> Source.Size) OrElse Hash.Finish <> LCase(Source.SHA256)) Then
				sError = ML("The downloaded file is not the one of the list (SHA-256), it was deleted") & ": " & Source.URL
			End If
			If sError <> "" Then PackDeleteFile FileName
		End If
	End If
	Connection.Close_(bStopped)
	If sError = "" Then sError = Connection.sError
	Return sError
End Function

'---------- The installation ----------
'Downloads the files of a package to TempFolder, checks and unpacks them there and moves the files to FolderName. The files
'which are there are kept. Nothing is changed in FolderName if there is an error before the end. Returns "" or the error
Private Function InstallPack(ByRef Pack As TargetPack, ByRef TempFolder As WString, ByRef FolderName As WString, OnProgress As PackProgress, OnUnpack As UnpackProgress) As UString
	Dim As UString sError, Stage = PackPath(FolderName)
	If Right(Stage, 1) = PackSlash Then Stage = Left(Stage, Len(Stage) - 1)
	#ifdef __FB_WIN32__
		Stage &= "\.pack" & GetCurrentProcessId() & ".tmp"
	#else
		Stage &= "/.pack" & pack_getpid() & ".tmp"
	#endif
	'On the same disk as FolderName: the files are moved
	If Not PackMakeFolder(Stage) Then Return ML("Unable to write to the folder") & ": " & FolderName
	PackMakeFolder TempFolder
	Dim As PackWriter Writer
	Writer.Folder_ = Stage
	Writer.OnProgress = OnUnpack
	Dim As LongInt Before
	For i As Integer = 0 To Pack.FileCount - 1
		Dim As UString FileName = PackPath(TempFolder & "/TargetPack.tmp")
		sError = DownloadPack(Pack.Files(i), FileName, OnProgress, Before, Pack.Size)
		If sError <> "" Then Exit For
		Before += Pack.Files(i).Size
		Writer.Rules = Pack.Files(i).Rules
		Writer.ArchiveNames.Clear
		Dim As Integer First = Writer.Names.Count
		'The names of the archive are for its own links only
		For j As Integer = 0 To First - 1: Writer.ArchiveNames.Add "": Next
		Dim As Boolean bOk = UnpackArchive(FileName, Writer)
		PackDeleteFile FileName
		If Not bOk Then sError = Writer.sError: Exit For
		Writer.LinkNames.Clear
		Writer.LinkTargets.Clear
	Next
	If Writer.f Then fclose(Writer.f): Writer.f = 0
	If sError = "" Then
		For i As Integer = 0 To Writer.Names.Count - 1
			Dim As UString Source = PackPath(Stage & "/" & Writer.Names.Item(i)), Target = PackPath(FolderName & "/" & Writer.Names.Item(i))
			If PackFileExists(Target) OrElse Not PackFileExists(Source) Then Continue For
			#ifndef __FB_WIN32__
				If StartsWith(Writer.Names.Item(i), "bin/") Then pack_chmod(ToUtf8(Source), &o755)
			#endif
			PackMakeFolder Left(Target, InStrRev(Target, PackSlash) - 1)
			If Not PackMoveFile(Source, Target) Then sError = ML("Unable to write file") & ": " & Target: Exit For
		Next
	End If
	PackDeleteFiles Stage, Writer.Names
	Return sError
End Function

'---------- The list ----------
Private Function PackField(ByRef Text As WString, Index As Integer) As UString
	Dim As UString Rest = Text & "|"
	For i As Integer = 1 To Index
		Rest = Mid(Rest, InStr(Rest, "|") + 1)
	Next
	Return Trim(Left(Rest, InStr(Rest & "|", "|") - 1))
End Function

'The package of a target. The sections from the first: "target@host version", "target@host", "target version", "target"; host is
'windows, linux, freebsd or darwin - the system of the IDE. False: the list has none for this compiler
Private Function FindTargetPack(ByRef ListFile As WString, ByRef TargetName As WString, ByRef CompilerVersion As WString, ByRef Pack As TargetPack) As Boolean
	If Not PackFileExists(ListFile) Then Return False
	Dim As IniFile Ini
	Ini.Load ListFile
	For i As Integer = 0 To 5
		If (i And 1) = 0 AndAlso CompilerVersion = "" Then Continue For
		Dim As UString Section = TargetName & IIf(i < 2, "@" & PackHost & "-" & PackProcessor, IIf(i < 4, "@" & PackHost, "")) & IIf((i And 1) = 0, " " & CompilerVersion, "")
		If Ini.SectionExists(Section) < 0 Then Continue For
		Pack.Section = Section
		Pack.Title = Ini.ReadString(Section, "Title", Section)
		Pack.Compiler = Trim(Ini.ReadString(Section, "Compiler"))
		Pack.Needs = Trim(Ini.ReadString(Section, "Needs"))
		Pack.Notes = Trim(Ini.ReadString(Section, "Notes"))
		If Pack.Compiler <> "" AndAlso CompilerVersion <> "" AndAlso Pack.Compiler <> CompilerVersion Then Continue For
		Pack.FileCount = 0
		Pack.Size = 0
		Do
			Dim As UString Value = Ini.ReadString(Section, "File" & (Pack.FileCount + 1))
			If Trim(Value) = "" Then Exit Do
			ReDim Preserve Pack.Files(Pack.FileCount)
			With Pack.Files(Pack.FileCount)
				.URL = PackField(Value, 0)
				.Size = ValLng(PackField(Value, 1))
				.SHA256 = LCase(PackField(Value, 2))
				.Rules = PackField(Value, 3)
				If .Rules = "" Then .Rules = Trim(Ini.ReadString(Section, "Rules"))
				Pack.Size += .Size
			End With
			Pack.FileCount += 1
		Loop
		Return True
	Next
	Return False
End Function

'The files of Needs which are not in the folder. "{exe}" is ".exe" on Windows
Private Function MissingPackFiles(ByRef FolderName As WString, ByRef Needs As WString) As UString
	Dim As UString Rest = Replace(Needs, "{exe}", PackExe) & ";", Result
	Dim As Integer Pos1 = InStr(Rest, ";")
	Do While Pos1 > 0
		Dim As UString FileName = Trim(Left(Rest, Pos1 - 1))
		Rest = Mid(Rest, Pos1 + 1)
		If FileName <> "" AndAlso Not PackFileExists(PackPath(FolderName & "/" & FileName)) Then Result &= IIf(Result = "", "", ", ") & FileName
		Pos1 = InStr(Rest, ";")
	Loop
	Return Result
End Function

'The first line which fbc prints with the arguments, "" if it fails
Private Function AskCompiler(ByRef FbcExe As WString, ByRef Arguments As WString) As String
	Dim As String Result
	#ifdef __FB_WIN32__
		Dim As SECURITY_ATTRIBUTES sa = Type(SizeOf(SECURITY_ATTRIBUTES), NULL, True)
		Dim As HANDLE hRead, hWrite
		If CreatePipe(@hRead, @hWrite, @sa, 0) = 0 Then Return ""
		SetHandleInformation(hRead, HANDLE_FLAG_INHERIT, 0)
		Dim As STARTUPINFOW si
		Dim As PROCESS_INFORMATION pi
		si.cb = SizeOf(si)
		si.dwFlags = STARTF_USESTDHANDLES
		si.hStdOutput = hWrite
		si.hStdError = hWrite
		Dim As WString Ptr CommandLine
		WLet(CommandLine, """" & FbcExe & """ " & Arguments)
		Dim As Boolean bStarted = CreateProcessW(NULL, CommandLine, NULL, NULL, True, CREATE_NO_WINDOW, NULL, NULL, @si, @pi) <> 0
		WDeAllocate(CommandLine)
		CloseHandle hWrite
		If bStarted Then
			Dim As ZString * 1025 Buffer
			Dim As DWORD BytesRead, ExitCode = 1
			Do While ReadFile(hRead, @Buffer, 1024, @BytesRead, NULL) <> 0 AndAlso BytesRead > 0
				Buffer[BytesRead] = 0
				If Len(Result) < 4096 Then Result &= Buffer
			Loop
			WaitForSingleObject pi.hProcess, INFINITE
			GetExitCodeProcess(pi.hProcess, @ExitCode)
			CloseHandle pi.hThread
			CloseHandle pi.hProcess
			If ExitCode <> 0 Then Result = ""
		End If
		CloseHandle hRead
	#else
		Dim As String CommandLine = ToUtf8("'" & Replace(FbcExe, "'", "'\''") & "' " & Arguments & " 2>/dev/null")
		Dim As FILE Ptr Pipe = pack_popen(CommandLine, "r")
		If Pipe = 0 Then Return ""
		Dim As ZString * 1025 Buffer
		Do
			Dim As Integer n = fread(@Buffer, 1, 1024, Pipe)
			If n <= 0 Then Exit Do
			Buffer[n] = 0
			If Len(Result) < 4096 Then Result &= Buffer
		Loop
		If pack_pclose(Pipe) <> 0 Then Return ""
	#endif
	Dim As Integer Pos1 = InStr(Result, Any !"\r\n")
	If Pos1 > 0 Then Result = Left(Result, Pos1 - 1)
	Return Trim(Result)
End Function

#ifndef __FB_WIN32__
	'fbc of the system has its files where the user can not write. The folder of the packages is made a prefix for it (-prefix):
	'include/freebasic and lib/freebasic are links, the tools are taken from bin/<target>/ (-buildprefix)
	Private Function LinkPackPrefix(ByRef FolderName As WString, ByRef IncludeFolder As WString) As Boolean
		Dim As String sFolder = ToUtf8(FolderName)
		If Not PackMakeFolder(FolderName & "/include") OrElse Not PackMakeFolder(FolderName & "/lib") Then Return False
		'Another compiler of the same version may have been the last one
		pack_unlink(sFolder & "/include/freebasic")
		pack_symlink(ToUtf8(IncludeFolder), sFolder & "/include/freebasic")
		pack_symlink(".", sFolder & "/lib/freebasic")
		'fbc of some systems with 64 bits (ENABLE_LIB64)
		pack_symlink("lib", sFolder & "/lib64")
		Return PackFolderExists(FolderName & "/include/freebasic")
	End Function
#endif

'---------- GTK for the programs of Windows ----------
'2, 3 or 4 from the options of the compilation, 0 without GTK
Private Function GetGtkVersion(ByRef Arguments As WString) As Integer
	If InStr(Arguments, "__USE_GTK4__") > 0 Then Return 4
	If InStr(Arguments, "__USE_GTK3__") > 0 Then Return 3
	'MyFbFramework takes GTK2 without a version (SysUtils.bas)
	If InStr(Arguments, "__USE_GTK2__") > 0 OrElse InStr(Arguments, "__USE_GTK__") > 0 Then Return 2
	Return 0
End Function

'The machine of a .dll: 32, 64 or 0
Private Function GetDllBitness(ByRef FileName As WString) As Integer
	Dim As FILE Ptr f = PackOpenFile(FileName, False)
	If f = 0 Then Return 0
	Dim As UByte Header(63), PeHeader(5)
	Dim As Integer Result
	If fread(@Header(0), 1, 64, f) = 64 AndAlso PackWord(@Header(0)) = &h5A4D Then
		fseek(f, PackDWord(@Header(60)), SEEK_SET)
		If fread(@PeHeader(0), 1, 6, f) = 6 AndAlso PackDWord(@PeHeader(0)) = &h4550 Then
			Select Case PackWord(@PeHeader(4))
			Case &h14C: Result = 32
			Case &h8664: Result = 64
			End Select
		End If
	End If
	fclose(f)
	Return Result
End Function

'A folder with bin (.dll) and lib (.dll.a) of GTK of this version and bitness
Private Function IsGtkFolder(ByRef FolderName As WString, GtkVersion As Integer, Bitness As Integer) As Boolean
	Dim As String DllName, LibName
	Select Case GtkVersion
	Case 2: DllName = "libgtk-win32-2.0-0.dll": LibName = "libgtk-win32-2.0.dll.a"
	Case 3: DllName = "libgtk-3-0.dll": LibName = "libgtk-3.dll.a"
	Case 4: DllName = "libgtk-4-1.dll": LibName = "libgtk-4.dll.a"
	End Select
	'The runtimes of GTK have no .dll.a
	If Not PackFileExists(FolderName & "/lib/" & LibName) Then Return False
	Return GetDllBitness(FolderName & "/bin/" & DllName) = Bitness
End Function

'The folder of GTK: a package of the IDE, on Windows also a folder of PATH or MSYS2 in the root of a disk. "" - there is none
Private Function FindGtkFolder(ByRef PacksFolder As WString, GtkVersion As Integer, Bitness As Integer) As UString
	Dim As UString sFolder = PackPath(PacksFolder & "/gtk" & GtkVersion & "-win" & Bitness)
	If IsGtkFolder(sFolder, GtkVersion, Bitness) Then Return sFolder
	#ifdef __FB_WIN32__
		Dim As WString Ptr PathList = CAllocate(32768 * SizeOf(WString))
		GetEnvironmentVariableW("PATH", PathList, 32767)
		Dim As UString Rest = *PathList & ";"
		Deallocate PathList
		Dim As Integer Pos1 = InStr(Rest, ";")
		Do While Pos1 > 0
			sFolder = Trim(Replace(Left(Rest, Pos1 - 1), """", ""))
			Rest = Mid(Rest, Pos1 + 1)
			If Right(sFolder, 1) = "\" Then sFolder = Left(sFolder, Len(sFolder) - 1)
			If LCase(Right(sFolder, 4)) = "\bin" Then
				sFolder = Left(sFolder, Len(sFolder) - 4)
				If IsGtkFolder(sFolder, GtkVersion, Bitness) Then Return sFolder
			End If
			Pos1 = InStr(Rest, ";")
		Loop
		Dim As String Environments(2) = {IIf(Bitness = 64, "mingw64", "mingw32"), IIf(Bitness = 64, "ucrt64", "clang32"), "clang64"}
		Dim As DWORD Drives = GetLogicalDrives()
		For i As Integer = 2 To 25
			If (Drives And (1UL Shl i)) = 0 Then Continue For
			Dim As WString * 8 Root = Chr(65 + i) & ":\"
			If GetDriveTypeW(@Root) <> DRIVE_FIXED Then Continue For
			For j As Integer = 0 To 2
				sFolder = Root & "msys64\" & Environments(j)
				If IsGtkFolder(sFolder, GtkVersion, Bitness) Then Return sFolder
			Next
		Next
	#endif
	Return ""
End Function

#ifdef __FB_WIN32__
	'The packages of MSYS2 do not have the files which its pacman makes after an installation: without gschemas.compiled a
	'program with the dialog of files ends itself, loaders.cache has the formats of the pictures
	Private Sub FinishGtkFolder(ByRef GtkFolder As WString)
		For i As Integer = 0 To 1
			Dim As UString Program = GtkFolder & IIf(i = 0, "\bin\glib-compile-schemas.exe", "\bin\gdk-pixbuf-query-loaders.exe"), Arguments
			If i = 0 Then Arguments = """" & GtkFolder & "\share\glib-2.0\schemas""" Else Arguments = "--update-cache"
			If Not PackFileExists(Program) Then Continue For
			Dim As STARTUPINFOW si
			Dim As PROCESS_INFORMATION pi
			si.cb = SizeOf(si)
			Dim As WString Ptr CommandLine
			WLet(CommandLine, """" & Program & """ " & Arguments)
			If CreateProcessW(NULL, CommandLine, NULL, NULL, False, CREATE_NO_WINDOW, NULL, NULL, @si, @pi) Then
				WaitForSingleObject pi.hProcess, 60000
				CloseHandle pi.hThread
				CloseHandle pi.hProcess
			End If
			WDeAllocate(CommandLine)
		Next
	End Sub
#endif

'Copies the import libraries of GTK to TargetFolder. The whole lib of MSYS2 can not be given to fbc: its C runtime would be
'taken in place of the one of the compiler
Private Function CopyGtkLibraries(ByRef GtkFolder As WString, ByRef TargetFolder As WString) As Boolean
	Static As ZString * 24 LibNames(25) = {"gtk-win32-2.0", "gdk-win32-2.0", "gtk-3", "gdk-3", "gtk-4", "gdk_pixbuf-2.0", "glib-2.0", "gobject-2.0", "gio-2.0", _
		"gmodule-2.0", "gthread-2.0", "pango-1.0", "pangocairo-1.0", "pangowin32-1.0", "pangoft2-1.0", "cairo", "cairo-gobject", _
		"atk-1.0", "graphene-1.0", "harfbuzz", "epoxy", "fontconfig", "freetype", "rsvg-2", "gtksourceview-3.0", "gtksourceview-4"}
	If Not PackMakeFolder(TargetFolder) Then Return False
	For i As Integer = 0 To 25
		Dim As UString Source = PackPath(GtkFolder & "/lib/lib" & LibNames(i) & ".dll.a"), Target = PackPath(TargetFolder & "/lib" & LibNames(i) & ".dll.a")
		If Not PackFileExists(Source) Then
			PackDeleteFile Target 'of another folder of GTK
			Continue For
		End If
		'The same content is not copied again: a compilation in another window may read it
		Dim As LongInt SourceSize, TargetSize
		If PackFileSha256(Source, SourceSize) = PackFileSha256(Target, TargetSize) Then Continue For
		If Not PackCopyFile(Source, Target) Then Return False
	Next
	Return True
End Function
#endif

#ifdef __USE_WINAPI__
	'The folder of the .dll of GTK for the program which starts next (RunPr, RunWithDebug), "" without GTK
	Common Shared As WString Ptr RunDllFolder

	'GTK on Windows (Use > GTK): the folder of its .dll for the start of the program (RunPathBegin)
	Private Sub SetRunDllFolder(ByRef ExeFileName As WString, ByRef Arguments As WString)
		Dim As Integer GtkVersion = GetGtkVersion(Arguments)
		Dim As UString GtkFolder
		If GtkVersion <> 0 Then GtkFolder = FindGtkFolder(ExePath & "\Targets", GtkVersion, GetDllBitness(ExeFileName))
		If GtkFolder <> "" Then GtkFolder &= "\bin"
		WLet(RunDllFolder, GtkFolder)
	End Sub

	'The folder of the .dll is the first one of PATH while the program is started: only the program gets it, the tools of MSYS2
	'in the same folder must not be found by the compiler. PathEnd restores the returned value
	Private Function RunPathBegin() As WString Ptr
		If WGet(RunDllFolder) = "" Then Return 0
		Dim As WString Ptr OldPath = CAllocate(32768 * SizeOf(WString))
		GetEnvironmentVariableW("PATH", OldPath, 32767)
		Dim As WString Ptr NewPath
		WLet(NewPath, *RunDllFolder & ";" & *OldPath)
		SetEnvironmentVariableW("PATH", NewPath)
		WDeAllocate(NewPath)
		Return OldPath
	End Function

	Private Sub RunPathEnd(OldPath As WString Ptr)
		If OldPath = 0 Then Exit Sub
		'The error of CreateProcess is kept for its message
		Dim As DWORD ErrorCode = GetLastError()
		SetEnvironmentVariableW("PATH", OldPath)
		Deallocate OldPath
		SetLastError ErrorCode
	End Sub
#else
	#define SetRunDllFolder(ExeFileName, Arguments)
	#define RunPathBegin() 0
	#define RunPathEnd(OldPath)
#endif
