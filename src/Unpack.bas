'#########################################################
'#  Unpack.bas                                           #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'SHA-256 and the unpacking of .zip, .tar.xz (.txz) and .tar.zst for the packages of the targets (TargetPacks.bas, #689).
'There are no libraries and no tools of the system: old versions of Windows have none for .xz and .zst. The caller checks
'the SHA-256 of the whole file before, so the check sums in the archives (only the CRC-32 of .zip) are not needed.
'The archives are read in parts: base.txz of FreeBSD is about 1 GB unpacked.

#include once "crt/stdio.bi"
#include once "crt/string.bi"
#include once "mff/UString.bi"
#include once "mff/WStringList.bi"

#ifdef __FB_WIN32__
	#include once "windows.bi"
	Extern "C"
		Declare Function pack_wfopen Alias "_wfopen" (ByVal FileName As WString Ptr, ByVal Mode As WString Ptr) As FILE Ptr
	End Extern
	#define PackSlash "\"
#else
	Extern "C"
		Declare Function pack_access Alias "access" (ByVal FileName As ZString Ptr, ByVal Mode As Long) As Long
		Declare Function pack_mkdir Alias "mkdir" (ByVal FileName As ZString Ptr, ByVal Mode As ULong) As Long
		Declare Function pack_rename Alias "rename" (ByVal OldName As ZString Ptr, ByVal NewName As ZString Ptr) As Long
		Declare Function pack_rmdir Alias "rmdir" (ByVal FolderName As ZString Ptr) As Long
		Declare Function pack_unlink Alias "unlink" (ByVal FileName As ZString Ptr) As Long
		Declare Function pack_chmod Alias "chmod" (ByVal FileName As ZString Ptr, ByVal Mode As ULong) As Long
		Declare Function pack_link Alias "link" (ByVal OldName As ZString Ptr, ByVal NewName As ZString Ptr) As Long
		Declare Function pack_symlink Alias "symlink" (ByVal Target As ZString Ptr, ByVal LinkName As ZString Ptr) As Long
	End Extern
	#define PackSlash "/"
#endif

'---------- The files of all the systems ----------
Private Function PackPath(ByRef FileName As WString) As UString
	#ifdef __FB_WIN32__
		Return Replace(FileName, "/", "\")
	#else
		Return Replace(FileName, "\", "/")
	#endif
End Function

#ifdef __FB_WIN32__
	'A path which is longer than MAX_PATH (the SDK of Android has names of 165 characters) needs the prefix \\?\ and no "/"
	Private Function PackLong(ByRef FileName As WString) As UString
		If Len(FileName) < 240 OrElse Mid(FileName, 2, 2) <> ":\" Then Return FileName
		Return "\\?\" & Replace(FileName, "/", "\")
	End Function
#endif

Private Function PackFolderExists(ByRef FolderName As WString) As Boolean
	#ifdef __FB_WIN32__
		Dim As DWORD Attributes = GetFileAttributesW(PackLong(FolderName).vptr)
		Return Attributes <> INVALID_FILE_ATTRIBUTES AndAlso CBool((Attributes And FILE_ATTRIBUTE_DIRECTORY) <> 0)
	#else
		Return pack_access(ToUtf8(FolderName & "/."), 0) = 0
	#endif
End Function

Private Function PackFileExists(ByRef FileName As WString) As Boolean
	#ifdef __FB_WIN32__
		Dim As DWORD Attributes = GetFileAttributesW(PackLong(FileName).vptr)
		Return Attributes <> INVALID_FILE_ATTRIBUTES AndAlso CBool((Attributes And FILE_ATTRIBUTE_DIRECTORY) = 0)
	#else
		Return pack_access(ToUtf8(FileName), 0) = 0 AndAlso Not PackFolderExists(FileName)
	#endif
End Function

'The folder with the ones above it
Private Function PackMakeFolder(ByRef FolderName As WString) As Boolean
	Dim As UString sFolder = PackPath(FolderName)
	If Right(sFolder, 1) = PackSlash Then sFolder = Left(sFolder, Len(sFolder) - 1)
	If CBool(sFolder = "") OrElse CBool(Right(sFolder, 1) = ":") OrElse PackFolderExists(sFolder) Then Return True
	Dim As Integer Pos1 = InStrRev(sFolder, PackSlash)
	If Pos1 > 1 Then
		If Not PackMakeFolder(Left(sFolder, Pos1 - 1)) Then Return False
	End If
	#ifdef __FB_WIN32__
		Return CBool(CreateDirectoryW(PackLong(sFolder).vptr, NULL) <> 0) OrElse PackFolderExists(sFolder)
	#else
		Return CBool(pack_mkdir(ToUtf8(sFolder), &o755) = 0) OrElse PackFolderExists(sFolder)
	#endif
End Function

Private Function PackOpenFile(ByRef FileName As WString, bWrite As Boolean) As FILE Ptr
	#ifdef __FB_WIN32__
		Dim As WString * 3 Mode = IIf(bWrite, "wb", "rb")
		Return pack_wfopen(PackLong(FileName).vptr, @Mode)
	#else
		Return fopen(ToUtf8(FileName), IIf(bWrite, "wb", "rb"))
	#endif
End Function

Private Sub PackDeleteFile(ByRef FileName As WString)
	#ifdef __FB_WIN32__
		DeleteFileW(PackLong(FileName).vptr)
	#else
		pack_unlink(ToUtf8(FileName))
	#endif
End Sub

'A file which is there is not replaced
Private Function PackMoveFile(ByRef OldName As WString, ByRef NewName As WString) As Boolean
	#ifdef __FB_WIN32__
		Return MoveFileW(PackLong(OldName).vptr, PackLong(NewName).vptr) <> 0
	#else
		If PackFileExists(NewName) Then Return False
		Return pack_rename(ToUtf8(OldName), ToUtf8(NewName)) = 0
	#endif
End Function

Private Function PackCopyFile(ByRef OldName As WString, ByRef NewName As WString) As Boolean
	Dim As FILE Ptr fOld = PackOpenFile(OldName, False)
	If fOld = 0 Then Return False
	Dim As FILE Ptr fNew = PackOpenFile(NewName, True)
	If fNew = 0 Then fclose(fOld): Return False
	Dim As UByte Ptr Buffer = Allocate(65536)
	Dim As Boolean bOk = True
	Do
		Dim As Integer n = fread(Buffer, 1, 65536, fOld)
		If n <= 0 Then Exit Do
		If fwrite(Buffer, 1, n, fNew) <> n Then bOk = False: Exit Do
	Loop
	Deallocate Buffer
	fclose(fOld)
	If fclose(fNew) <> 0 Then bOk = False
	Return bOk
End Function

Private Sub PackRemoveFolder(ByRef FolderName As WString)
	#ifdef __FB_WIN32__
		RemoveDirectoryW(PackLong(FolderName).vptr)
	#else
		pack_rmdir(ToUtf8(FolderName))
	#endif
End Sub

'Deletes the files Names of a folder made by PackWriter with their folders. Other files are kept
Private Sub PackDeleteFiles(ByRef FolderName As WString, ByRef Names As WStringList)
	For i As Integer = 0 To Names.Count - 1
		PackDeleteFile PackPath(FolderName & "/" & Names.Item(i))
	Next
	Dim As UString LastFolder
	For i As Integer = Names.Count - 1 To 0 Step -1
		Dim As UString sFolder = Names.Item(i)
		sFolder = Left(sFolder, InStrRev(sFolder, "/"))
		If sFolder = LastFolder Then Continue For
		LastFolder = sFolder
		Do While sFolder <> ""
			sFolder = Left(sFolder, Len(sFolder) - 1)
			PackRemoveFolder PackPath(FolderName & "/" & sFolder)
			sFolder = Left(sFolder, InStrRev(sFolder, "/"))
		Loop
	Next
	PackRemoveFolder FolderName
End Sub

'---------- SHA-256 ----------
Type Sha256
	h(7) As ULong = {&h6A09E667, &hBB67AE85, &h3C6EF372, &hA54FF53A, &h510E527F, &h9B05688C, &h1F83D9AB, &h5BE0CD19}
	Block(63) As UByte
	Used As Integer
	Length As ULongInt
	Declare Sub Transform
	Declare Sub Add(pData As UByte Ptr, Count As Integer)
	Declare Function Finish As String
End Type

#define PackRotR(x, n) (((x) Shr (n)) Or ((x) Shl (32 - (n))))

Private Sub Sha256.Transform
	Static As ULong k(63) = { _
		&h428A2F98, &h71374491, &hB5C0FBCF, &hE9B5DBA5, &h3956C25B, &h59F111F1, &h923F82A4, &hAB1C5ED5, _
		&hD807AA98, &h12835B01, &h243185BE, &h550C7DC3, &h72BE5D74, &h80DEB1FE, &h9BDC06A7, &hC19BF174, _
		&hE49B69C1, &hEFBE4786, &h0FC19DC6, &h240CA1CC, &h2DE92C6F, &h4A7484AA, &h5CB0A9DC, &h76F988DA, _
		&h983E5152, &hA831C66D, &hB00327C8, &hBF597FC7, &hC6E00BF3, &hD5A79147, &h06CA6351, &h14292967, _
		&h27B70A85, &h2E1B2138, &h4D2C6DFC, &h53380D13, &h650A7354, &h766A0ABB, &h81C2C92E, &h92722C85, _
		&hA2BFE8A1, &hA81A664B, &hC24B8B70, &hC76C51A3, &hD192E819, &hD6990624, &hF40E3585, &h106AA070, _
		&h19A4C116, &h1E376C08, &h2748774C, &h34B0BCB5, &h391C0CB3, &h4ED8AA4A, &h5B9CCA4F, &h682E6FF3, _
		&h748F82EE, &h78A5636F, &h84C87814, &h8CC70208, &h90BEFFFA, &hA4506CEB, &hBEF9A3F7, &hC67178F2}
	Dim As ULong w(63), v(7), t1, t2
	For i As Integer = 0 To 15
		w(i) = (CULng(Block(i * 4)) Shl 24) Or (CULng(Block(i * 4 + 1)) Shl 16) Or (CULng(Block(i * 4 + 2)) Shl 8) Or Block(i * 4 + 3)
	Next
	For i As Integer = 16 To 63
		t1 = PackRotR(w(i - 15), 7) Xor PackRotR(w(i - 15), 18) Xor (w(i - 15) Shr 3)
		t2 = PackRotR(w(i - 2), 17) Xor PackRotR(w(i - 2), 19) Xor (w(i - 2) Shr 10)
		w(i) = w(i - 16) + t1 + w(i - 7) + t2
	Next
	For i As Integer = 0 To 7: v(i) = h(i): Next
	For i As Integer = 0 To 63
		t1 = v(7) + (PackRotR(v(4), 6) Xor PackRotR(v(4), 11) Xor PackRotR(v(4), 25)) + ((v(4) And v(5)) Xor ((Not v(4)) And v(6))) + k(i) + w(i)
		t2 = (PackRotR(v(0), 2) Xor PackRotR(v(0), 13) Xor PackRotR(v(0), 22)) + ((v(0) And v(1)) Xor (v(0) And v(2)) Xor (v(1) And v(2)))
		v(7) = v(6): v(6) = v(5): v(5) = v(4): v(4) = v(3) + t1
		v(3) = v(2): v(2) = v(1): v(1) = v(0): v(0) = t1 + t2
	Next
	For i As Integer = 0 To 7: h(i) += v(i): Next
End Sub

Private Sub Sha256.Add(pData As UByte Ptr, Count As Integer)
	Length += Count
	Do While Count > 0
		Dim As Integer n = 64 - Used
		If n > Count Then n = Count
		memcpy(@Block(Used), pData, n)
		Used += n: pData += n: Count -= n
		If Used = 64 Then Transform: Used = 0
	Loop
End Sub

Private Function Sha256.Finish As String
	Dim As ULongInt Bits_ = Length * 8
	Dim As UByte b = &h80
	Add @b, 1
	b = 0
	Do While Used <> 56
		Add @b, 1
	Loop
	For i As Integer = 7 To 0 Step -1
		b = (Bits_ Shr (i * 8)) And &hFF
		Add @b, 1
	Next
	Dim As String Result
	For i As Integer = 0 To 7: Result &= LCase(Hex(h(i), 8)): Next
	Return Result
End Function

Private Function PackFileSha256(ByRef FileName As WString, ByRef FileSize As LongInt) As String
	FileSize = 0
	Dim As FILE Ptr f = PackOpenFile(FileName, False)
	If f = 0 Then Return ""
	Dim As Sha256 Hash
	Dim As UByte Ptr Buffer = Allocate(65536)
	Do
		Dim As Integer n = fread(Buffer, 1, 65536, f)
		If n <= 0 Then Exit Do
		Hash.Add Buffer, n
		FileSize += n
	Loop
	Deallocate Buffer
	fclose(f)
	Return Hash.Finish
End Function

'---------- The files of an archive ----------
'A relative path in the folder of the package only
Private Function PackNameIsSafe(ByRef EntryName As WString) As Boolean
	If EntryName = "" OrElse Left(EntryName, 1) = "/" OrElse InStr(EntryName, ":") > 0 Then Return False
	For i As Integer = 0 To Len(EntryName) - 1
		If EntryName[i] < 32 Then Return False
	Next
	Return InStr("/" & EntryName & "/", "/../") = 0
End Function

'Shows that the unpacking goes on, False stops it
Type UnpackProgress As Function() As Boolean

'A rule of PackWriter, divided
Type PackRule
	Before As UString 'the part before "*" or the whole name
	After_ As UString
	RuleTo As UString
	Copy As UString
	BeforeLen As Integer
	AfterLen As Integer
	bStar As Boolean
End Type

'Writes the files of an archive to Folder_. Rules: "from>to;..." - only these files are taken. "from" can have one "*", if
'"to" ends with "/" or "-", the part of "*" with the rest after it is added. Without rules all the files are taken.
'"from>to>to2" - the file is written to both names
Type PackWriter
	Folder_ As UString
	Rules As UString
	OnProgress As UnpackProgress
	Names As WStringList      'the written files, relative to Folder_
	ArchiveNames As WStringList 'their names in the archive (for the links)
	LinkNames As WStringList  'the links of a .tar: the new name and the name in the archive
	LinkTargets As WStringList
	bCollect As Boolean       'the text of all the files goes to Collected, nothing is written
	Collected As String
	sError As UString
	CopyName As UString       'the second name of the last file of Map
	CurrentCopy As UString    'and of the file which is written now
	Mode As ULong             'the permissions of the next file in the archive (Unix): a program stays one
	f As FILE Ptr
	Parsed(Any) As PackRule
	ParsedText As UString     'the rules which are in Parsed
	RuleCount As Integer
	Declare Sub ParseRules
	Declare Function Map(ByRef FileName As WString) As UString
	Declare Function Begin(ByRef FileName As WString) As Boolean
	Declare Function Put_(pData As UByte Ptr, Count As Integer) As Boolean
	Declare Function End_() As Boolean
	Declare Function MakeLinks() As Boolean
	Declare Destructor
End Type

Private Destructor PackWriter
	If f Then fclose(f)
End Destructor

Private Sub PackWriter.ParseRules
	Dim As UString Rest = Rules & ";"
	Dim As Integer Pos1 = InStr(Rest, ";"), PosTo
	RuleCount = 0
	Do While Pos1 > 0
		Dim As UString Rule = Trim(Left(Rest, Pos1 - 1))
		Rest = Mid(Rest, Pos1 + 1)
		PosTo = InStr(Rule, ">")
		If PosTo > 0 Then
			ReDim Preserve Parsed(RuleCount)
			With Parsed(RuleCount)
				.Before = Left(Rule, PosTo - 1): .RuleTo = Mid(Rule, PosTo + 1)
				PosTo = InStr(.RuleTo, ">")
				If PosTo > 0 Then .Copy = Mid(.RuleTo, PosTo + 1): .RuleTo = Left(.RuleTo, PosTo - 1) Else .Copy = ""
				PosTo = InStr(.Before, "*")
				.bStar = PosTo > 0
				If .bStar Then .After_ = Mid(.Before, PosTo + 1): .Before = Left(.Before, PosTo - 1) Else .After_ = ""
				.BeforeLen = Len(.Before): .AfterLen = Len(.After_)
			End With
			RuleCount += 1
		End If
		Pos1 = InStr(Rest, ";")
	Loop
	ParsedText = Rules
End Sub

Private Function PackWriter.Map(ByRef sName As WString) As UString
	If Rules = "" Then Return sName
	'The NDK of Android has 60000 files: the rules are divided once
	If ParsedText <> Rules Then ParseRules
	Dim As Integer n = Len(sName)
	For i As Integer = 0 To RuleCount - 1
		With Parsed(i)
			If .bStar Then
				If n < .BeforeLen + .AfterLen Then Continue For
			ElseIf n <> .BeforeLen Then
				Continue For
			End If
			If .BeforeLen > 0 AndAlso memcmp(@sName, .Before.vptr, .BeforeLen * SizeOf(WString)) <> 0 Then Continue For
			If .AfterLen > 0 AndAlso memcmp(@sName + n - .AfterLen, .After_.vptr, .AfterLen * SizeOf(WString)) <> 0 Then Continue For
			Dim As UString RuleTo = .RuleTo, Rest = IIf(.bStar, Mid(sName, .BeforeLen + 1), Mid(sName, InStrRev(sName, "/") + 1))
			CopyName = .Copy
			If Right(CopyName, 1) = "/" Then CopyName &= Rest
			If Right(RuleTo, 1) = "/" OrElse (.bStar AndAlso CBool(Right(RuleTo, 1) = "-")) Then RuleTo &= Rest
			Return RuleTo
		End With
	Next
	CopyName = ""
	Return ""
End Function

'False: the file is not taken (sError = "") or an error
Private Function PackWriter.Begin(ByRef FileName As WString) As Boolean
	If bCollect Then Return True
	Dim As UString NewName = Map(FileName)
	If NewName = "" Then Return False
	If Not PackNameIsSafe(NewName) Then sError = ML("The package is damaged") & ": " & FileName: Return False
	Dim As UString FullName = PackPath(Folder_ & "/" & NewName)
	If PackMakeFolder(Left(FullName, InStrRev(FullName, PackSlash) - 1)) Then f = PackOpenFile(FullName, True)
	If f = 0 Then sError = ML("Unable to write file") & ": " & FullName: Return False
	Names.Add NewName
	ArchiveNames.Add FileName
	CurrentCopy = CopyName
	Return True
End Function

Private Function PackWriter.Put_(pData As UByte Ptr, Count As Integer) As Boolean
	If Count <= 0 Then Return True
	If bCollect Then
		Dim As Integer n = Len(Collected)
		Collected &= Space(Count)
		memcpy(StrPtr(Collected) + n, pData, Count)
	ElseIf fwrite(pData, 1, Count, f) <> Count Then
		sError = ML("Unable to write to the folder") & ": " & Folder_
		Return False
	End If
	Return True
End Function

Private Function PackWriter.End_() As Boolean
	If f = 0 Then Return True
	Dim As Boolean bOk = fclose(f) = 0
	f = 0
	If Not bOk Then sError = ML("Unable to write to the folder") & ": " & Folder_
	#ifndef __FB_WIN32__
		If bOk AndAlso (Mode And &o111) <> 0 Then pack_chmod(ToUtf8(PackPath(Folder_ & "/" & Names.Item(Names.Count - 1))), &o755)
	#endif
	If bOk AndAlso CBool(CurrentCopy <> "") AndAlso PackNameIsSafe(CurrentCopy) Then
		Dim As UString FullName = PackPath(Folder_ & "/" & CurrentCopy)
		PackMakeFolder Left(FullName, InStrRev(FullName, PackSlash) - 1)
		bOk = PackCopyFile(PackPath(Folder_ & "/" & Names.Item(Names.Count - 1)), FullName)
		If bOk Then
			Names.Add CurrentCopy
			ArchiveNames.Add ""
		Else
			sError = ML("Unable to write file") & ": " & FullName
		End If
	End If
	Return bOk
End Function

'The links are copies: a file system or a user of Windows may not have links. A link can point to a link
Private Function PackWriter.MakeLinks() As Boolean
	Dim As Boolean bAgain = True
	Do While bAgain
		bAgain = False
		For i As Integer = LinkNames.Count - 1 To 0 Step -1
			Dim As Integer Index = ArchiveNames.IndexOf(LinkTargets.Item(i))
			If Index < 0 Then Continue For
			Dim As UString NewName = Map(LinkNames.Item(i))
			If NewName <> "" AndAlso PackNameIsSafe(NewName) Then
				Dim As UString FullName = PackPath(Folder_ & "/" & NewName)
				PackMakeFolder Left(FullName, InStrRev(FullName, PackSlash) - 1)
				Dim As Boolean bLinked
				#ifndef __FB_WIN32__
					'The same file under two names (clang, clang++): no place on the disk, the permissions stay
					bLinked = pack_link(ToUtf8(PackPath(Folder_ & "/" & Names.Item(Index))), ToUtf8(FullName)) = 0
				#endif
				If Not bLinked AndAlso Not PackCopyFile(PackPath(Folder_ & "/" & Names.Item(Index)), FullName) Then sError = ML("Unable to write file") & ": " & FullName: Return False
				Names.Add NewName
				ArchiveNames.Add LinkNames.Item(i)
				bAgain = True
			End If
			LinkNames.Remove i
			LinkTargets.Remove i
		Next
	Loop
	Return True
End Function

'---------- .tar ----------
Type TarReader
	Writer As PackWriter Ptr
	Header(511) As UByte
	HeaderUsed As Integer
	Rest As LongInt      'the bytes of the current file
	Padding As Integer
	Kind As Integer      '0 - skipped, 1 - written, 2 - the long name, 3 - the long link, 4 - pax
	LongText As String
	LongName As String
	LongLink As String
	bDone As Boolean
	bError As Boolean
	Declare Function Text_(Offset As Integer, Size As Integer) As String
	Declare Sub ReadHeader
	Declare Function Put_(pData As UByte Ptr, Count As Integer) As Boolean
End Type

Private Function TarReader.Text_(Offset As Integer, Size As Integer) As String
	Dim As String Result
	For i As Integer = Offset To Offset + Size - 1
		If Header(i) = 0 Then Exit For
		Result &= Chr(Header(i))
	Next
	Return Result
End Function

Private Function PackUtf8(ByRef Text As String) As UString
	Dim As WString Ptr p = FromUtf8(StrPtr(Text))
	Dim As UString Result = WGet(p)
	WDeAllocate(p)
	Return Result
End Function

Private Sub TarReader.ReadHeader
	If Header(0) = 0 Then bDone = True: Exit Sub
	Dim As String sName = Text_(0, 100), sLink = Text_(157, 100)
	If Text_(257, 5) = "ustar" AndAlso Header(345) <> 0 AndAlso Header(262) = 0 Then sName = Text_(345, 155) & "/" & sName
	Rest = 0
	If Header(124) And &h80 Then
		For i As Integer = 125 To 135: Rest = (Rest Shl 8) Or Header(i): Next
	Else
		For i As Integer = 124 To 135
			If Header(i) >= Asc("0") AndAlso Header(i) <= Asc("7") Then Rest = Rest * 8 + Header(i) - Asc("0")
		Next
	End If
	If Rest < 0 Then bError = True: Exit Sub
	Padding = (512 - (Rest And 511)) And 511
	Kind = 0
	Select Case Header(156)
	Case Asc("L"): Kind = 2: LongText = "": Exit Sub
	Case Asc("K"): Kind = 3: LongText = "": Exit Sub
	Case Asc("x"): Kind = 4: LongText = "": Exit Sub
	Case Asc("g"): Exit Sub
	End Select
	If LongName <> "" Then sName = LongName
	If LongLink <> "" Then sLink = LongLink
	LongName = "": LongLink = ""
	If Left(sName, 2) = "./" Then sName = Mid(sName, 3)
	Dim As UString wName = PackUtf8(sName)
	Select Case Header(156)
	Case 0, Asc("0")
		Writer->Mode = ValUInt("&o" & Trim(Text_(100, 8), Any " " & Chr(0)))
		If Writer->Begin(wName) Then
			Kind = 1
			If Rest = 0 Then
				If Not Writer->End_() Then bError = True
			End If
		ElseIf Writer->sError <> "" Then
			bError = True
		End If
	Case Asc("1"), Asc("2")
		If Writer->bCollect OrElse Writer->Map(wName) = "" Then Exit Sub
		If Header(156) = Asc("2") Then
			'A symbolic link is relative to its folder
			If Left(sLink, 1) = "/" Then
				sLink = Mid(sLink, 2)
			Else
				Dim As String sFolder = Left(sName, InStrRev(sName, "/"))
				Do
					If Left(sLink, 3) = "../" Then
						sLink = Mid(sLink, 4)
						sFolder = Left(sFolder, InStrRev(sFolder, "/", Len(sFolder) - 1))
					ElseIf Left(sLink, 2) = "./" Then
						sLink = Mid(sLink, 3)
					Else
						Exit Do
					End If
				Loop
				sLink = sFolder & sLink
			End If
		ElseIf Left(sLink, 2) = "./" Then
			sLink = Mid(sLink, 3)
		End If
		Writer->LinkNames.Add wName
		Writer->LinkTargets.Add PackUtf8(sLink)
	End Select
End Sub

Private Function TarReader.Put_(pData As UByte Ptr, Count As Integer) As Boolean
	Do While Count > 0 AndAlso Not bDone
		If Rest > 0 Then
			Dim As Integer n = IIf(Rest < Count, Rest, Count)
			Select Case Kind
			Case 1
				If Not Writer->Put_(pData, n) Then bError = True: Return False
			Case 2 To 4
				If Rest > 1000000 Then bError = True: Return False
				Dim As Integer Old = Len(LongText)
				LongText &= Space(n)
				memcpy(StrPtr(LongText) + Old, pData, n)
			End Select
			Rest -= n: pData += n: Count -= n
			If Rest = 0 Then
				Select Case Kind
				Case 1
					If Not Writer->End_() Then bError = True: Return False
				Case 2: LongName = RTrim(LongText, Chr(0))
				Case 3: LongLink = RTrim(LongText, Chr(0))
				Case 4
					'"30 path=name" and the end of the line; 30 is the length of all of it
					Dim As Integer Position = 1
					Do While Position <= Len(LongText)
						Dim As Integer Size = ValInt(Mid(LongText, Position, 12)), PosSpace = InStr(Position, LongText, " ")
						If Size <= 0 OrElse PosSpace = 0 Then Exit Do
						Dim As String Record_ = Mid(LongText, PosSpace + 1, Position + Size - PosSpace - 2)
						If Left(Record_, 5) = "path=" Then LongName = Mid(Record_, 6)
						If Left(Record_, 9) = "linkpath=" Then LongLink = Mid(Record_, 10)
						Position += Size
					Loop
				End Select
			End If
		ElseIf Padding > 0 Then
			Dim As Integer n = IIf(Padding < Count, Padding, Count)
			Padding -= n: pData += n: Count -= n
		Else
			Dim As Integer n = IIf(512 - HeaderUsed < Count, 512 - HeaderUsed, Count)
			memcpy(@Header(HeaderUsed), pData, n)
			HeaderUsed += n: pData += n: Count -= n
			If HeaderUsed = 512 Then
				HeaderUsed = 0
				ReadHeader
				If bError Then Return False
			End If
		End If
	Loop
	Return True
End Function

'---------- The input and the window of .xz and .zst ----------
Type PackInput
	f As FILE Ptr
	Buffer As UByte Ptr
	Used As Integer
	Position As Integer
	bEnd As Boolean
	Declare Function GetByte() As Long
	Declare Function GetBytes(Target As UByte Ptr, Count As Integer) As Boolean
	Declare Function GetNumber(Count As Integer) As ULongInt 'little endian
	Declare Destructor
End Type

Private Destructor PackInput
	If f Then fclose(f)
	If Buffer Then Deallocate Buffer
End Destructor

'-1 at the end of the file
Private Function PackInput.GetByte() As Long
	If Position >= Used Then
		If Buffer = 0 Then Buffer = Allocate(65536)
		Used = fread(Buffer, 1, 65536, f)
		Position = 0
		If Used <= 0 Then Used = 0: bEnd = True: Return -1
	End If
	Position += 1
	Return Buffer[Position - 1]
End Function

Private Function PackInput.GetBytes(Target As UByte Ptr, Count As Integer) As Boolean
	Do While Count > 0
		If Position >= Used Then
			Dim As Long b = GetByte()
			If b < 0 Then Return False
			*Target = b
			Target += 1: Count -= 1
		Else
			Dim As Integer n = IIf(Used - Position < Count, Used - Position, Count)
			memcpy(Target, Buffer + Position, n)
			Position += n: Target += n: Count -= n
		End If
	Loop
	Return True
End Function

Private Function PackInput.GetNumber(Count As Integer) As ULongInt
	Dim As ULongInt Result
	For i As Integer = 0 To Count - 1
		Result Or= CULngInt(GetByte() And &hFF) Shl (i * 8)
	Next
	Return Result
End Function

'The unpacked bytes: the last Keep of them are needed for the copies
Type PackWindow
	Tar As TarReader Ptr
	Buffer As UByte Ptr
	Size As Integer
	Keep As Integer
	Position As Integer
	Written As Integer
	Total As LongInt 'since the start of the frame
	Declare Function Open_(KeepSize As Integer) As Boolean
	Declare Function Prepare(Count As Integer) As Boolean
	Declare Function Flush_() As Boolean
	Declare Destructor
End Type

Private Destructor PackWindow
	If Buffer Then Deallocate Buffer
End Destructor

Private Function PackWindow.Open_(KeepSize As Integer) As Boolean
	If Buffer = 0 OrElse KeepSize > Keep Then
		If Not Flush_() Then Return False
		If Buffer Then Deallocate Buffer
		Keep = KeepSize
		Size = Keep + IIf(Keep > 16777216, Keep \ 2, Keep) + 4194304
		Buffer = Allocate(Size)
		If Buffer = 0 Then Return False
	Else
		If Not Flush_() Then Return False
	End If
	Position = 0: Written = 0: Total = 0
	Return True
End Function

'Makes place for Count bytes (at most 2 MB)
Private Function PackWindow.Prepare(Count As Integer) As Boolean
	If Position + Count + 32 <= Size Then Return True
	If Not Flush_() Then Return False
	Dim As Integer n = IIf(Position < Keep, Position, Keep)
	memmove(Buffer, Buffer + Position - n, n)
	Position = n: Written = n
	Return Position + Count + 32 <= Size
End Function

Private Function PackWindow.Flush_() As Boolean
	If Buffer = 0 OrElse Position = Written Then Return True
	Dim As Integer n = Position - Written
	Dim As Boolean bOk = Tar->Put_(Buffer + Written, n)
	Written = Position
	If bOk AndAlso Tar->Writer->OnProgress <> 0 Then
		If Tar->Writer->OnProgress() = False Then
			Tar->Writer->sError = ML("The download was stopped")
			bOk = False
		End If
	End If
	Return bOk
End Function

'---------- .xz (LZMA2) ----------
Type LzmaState
	Probs(14399) As UShort
	lc As Long
	lp As Long
	pb As Long
	State As Long
	Rep(3) As ULong
	Declare Sub Reset_
	Declare Function Run(Win As PackWindow Ptr, Source As UByte Ptr, SourceSize As Integer, Count As Integer) As Boolean
End Type

Private Sub LzmaState.Reset_
	For i As Integer = 0 To 14399: Probs(i) = 1024: Next
	State = 0
	Rep(0) = 0: Rep(1) = 0: Rep(2) = 0: Rep(3) = 0
End Sub

'Decodes one bit to b
#macro LzmaBit(Index_, b)
	pProb = @Probs(Index_)
	Bound = (Range_ Shr 11) * *pProb
	If Code < Bound Then
		Range_ = Bound
		*pProb += (2048 - *pProb) Shr 5
		b = 0
	Else
		Range_ -= Bound: Code -= Bound
		*pProb -= *pProb Shr 5
		b = 1
	End If
	If Range_ < &h1000000 Then
		If p >= pEnd Then Return False
		Range_ Shl= 8
		Code = (Code Shl 8) Or *p
		p += 1
	End If
#endmacro

#macro LzmaLength(Base_, Result_)
	LzmaBit(Base_, b)
	If b = 0 Then
		m = 1
		For i As Integer = 1 To 3
			LzmaBit((Base_) + 2 + (PosState Shl 3) + m, b)
			m = (m Shl 1) Or b
		Next
		Result_ = m - 8 + 2
	Else
		LzmaBit((Base_) + 1, b)
		If b = 0 Then
			m = 1
			For i As Integer = 1 To 3
				LzmaBit((Base_) + 130 + (PosState Shl 3) + m, b)
				m = (m Shl 1) Or b
			Next
			Result_ = m - 8 + 10
		Else
			m = 1
			For i As Integer = 1 To 8
				LzmaBit((Base_) + 258 + m, b)
				m = (m Shl 1) Or b
			Next
			Result_ = m - 256 + 18
		End If
	End If
#endmacro

'The places of the probabilities
Const LzmaIsMatch = 0, LzmaIsRep = 192, LzmaIsRepG0 = 204, LzmaIsRepG1 = 216, LzmaIsRepG2 = 228, LzmaIsRep0Long = 240
Const LzmaPosSlot = 432, LzmaSpecPos = 688, LzmaAlign = 804, LzmaLenCoder = 820, LzmaRepLenCoder = 1336, LzmaLiteral = 1852

Private Function LzmaState.Run(Win As PackWindow Ptr, Source As UByte Ptr, SourceSize As Integer, Count As Integer) As Boolean
	If SourceSize < 5 Then Return False
	Dim As UByte Ptr p = Source + 1, pEnd = Source + SourceSize, Target = Win->Buffer
	Dim As ULong Range_ = &hFFFFFFFF, Code, Bound, m, Symbol, MatchByte, Distance
	Dim As UShort Ptr pProb
	Dim As Long b, Bit_, PosState, Length, PosMask = (1 Shl pb) - 1, LiteralMask = (1 Shl lp) - 1
	Dim As Integer Position = Win->Position, Limit = Win->Position + Count, Before = Win->Total - Win->Position
	For i As Integer = 0 To 3
		Code = (Code Shl 8) Or *p
		p += 1
	Next
	Do While Position < Limit
		PosState = (Before + Position) And PosMask
		LzmaBit(LzmaIsMatch + (State Shl 4) + PosState, b)
		If b = 0 Then
			Dim As Integer Literal = LzmaLiteral
			If Before + Position > 0 Then
				Literal += &h300 * ((((Before + Position) And LiteralMask) Shl lc) + (Target[Position - 1] Shr (8 - lc)))
			ElseIf lp > 0 Then
				Literal += &h300 * (((Before + Position) And LiteralMask) Shl lc)
			End If
			Symbol = 1
			If State >= 7 Then
				If Rep(0) >= Position Then Return False
				MatchByte = Target[Position - Rep(0) - 1]
				Do
					Bit_ = (MatchByte Shr 7) And 1
					MatchByte Shl= 1
					LzmaBit(Literal + ((1 + Bit_) Shl 8) + Symbol, b)
					Symbol = (Symbol Shl 1) Or b
					If Bit_ <> b Then Exit Do
				Loop While Symbol < &h100
			End If
			Do While Symbol < &h100
				LzmaBit(Literal + Symbol, b)
				Symbol = (Symbol Shl 1) Or b
			Loop
			Target[Position] = Symbol
			Position += 1
			If State < 4 Then
				State = 0
			ElseIf State < 10 Then
				State -= 3
			Else
				State -= 6
			End If
			Continue Do
		End If
		LzmaBit(LzmaIsRep + State, b)
		If b Then
			LzmaBit(LzmaIsRepG0 + State, b)
			If b = 0 Then
				LzmaBit(LzmaIsRep0Long + (State Shl 4) + PosState, b)
				If b = 0 Then
					State = IIf(State < 7, 9, 11)
					If Rep(0) >= Position Then Return False
					Target[Position] = Target[Position - Rep(0) - 1]
					Position += 1
					Continue Do
				End If
			Else
				LzmaBit(LzmaIsRepG1 + State, b)
				If b = 0 Then
					Distance = Rep(1)
				Else
					LzmaBit(LzmaIsRepG2 + State, b)
					If b = 0 Then
						Distance = Rep(2)
					Else
						Distance = Rep(3)
						Rep(3) = Rep(2)
					End If
					Rep(2) = Rep(1)
				End If
				Rep(1) = Rep(0)
				Rep(0) = Distance
			End If
			LzmaLength(LzmaRepLenCoder, Length)
			State = IIf(State < 7, 8, 11)
		Else
			Rep(3) = Rep(2): Rep(2) = Rep(1): Rep(1) = Rep(0)
			LzmaLength(LzmaLenCoder, Length)
			State = IIf(State < 7, 7, 10)
			Dim As Long LenState = IIf(Length < 6, Length - 2, 3)
			m = 1
			For i As Integer = 1 To 6
				LzmaBit(LzmaPosSlot + (LenState Shl 6) + m, b)
				m = (m Shl 1) Or b
			Next
			Dim As Long Slot = m - 64
			If Slot < 4 Then
				Distance = Slot
			Else
				Dim As Long DirectBits = (Slot Shr 1) - 1
				Distance = (2 Or (Slot And 1)) Shl DirectBits
				If Slot < 14 Then
					Dim As Integer SpecBase = LzmaSpecPos + Distance - Slot - 1
					m = 1
					For i As Integer = 0 To DirectBits - 1
						LzmaBit(SpecBase + m, b)
						m = (m Shl 1) Or b
						Distance Or= CULng(b) Shl i
					Next
				Else
					Dim As ULong Direct
					For i As Integer = 1 To DirectBits - 4
						Range_ Shr= 1
						Direct Shl= 1
						If Code >= Range_ Then Code -= Range_: Direct Or= 1
						If Range_ < &h1000000 Then
							If p >= pEnd Then Return False
							Range_ Shl= 8
							Code = (Code Shl 8) Or *p
							p += 1
						End If
					Next
					Distance += Direct Shl 4
					m = 1
					For i As Integer = 0 To 3
						LzmaBit(LzmaAlign + m, b)
						m = (m Shl 1) Or b
						Distance Or= CULng(b) Shl i
					Next
				End If
			End If
			Rep(0) = Distance
		End If
		If Rep(0) >= Position OrElse Position + Length > Limit Then Return False
		For i As Integer = 1 To Length
			Target[Position] = Target[Position - Rep(0) - 1]
			Position += 1
		Next
	Loop
	Win->Total += Count
	Win->Position = Position
	Return True
End Function

Private Function PackVarInt(ByRef Source As PackInput, ByRef Count As Integer) As ULongInt
	Dim As ULongInt Result
	For i As Integer = 0 To 8
		Dim As Long b = Source.GetByte()
		If b < 0 Then Return 0
		Count += 1
		Result Or= CULngInt(b And &h7F) Shl (i * 7)
		If (b And &h80) = 0 Then Exit For
	Next
	Return Result
End Function

Private Function UnpackXz(ByRef Source As PackInput, ByRef Win As PackWindow) As Boolean
	Dim As UByte Header(11)
	Static As UByte Magic(5) = {&hFD, &h37, &h7A, &h58, &h5A, 0}
	If Not Source.GetBytes(@Header(0), 12) OrElse memcmp(@Header(0), @Magic(0), 6) <> 0 Then Return False
	Dim As Integer CheckSize
	Select Case Header(7) And 15
	Case 0: CheckSize = 0
	Case 1 To 3: CheckSize = 4
	Case 4 To 6: CheckSize = 8
	Case 7 To 9: CheckSize = 16
	Case 10 To 12: CheckSize = 32
	Case Else: CheckSize = 64
	End Select
	Dim As LzmaState Ptr Lzma = New LzmaState
	Dim As UByte Ptr Chunk = Allocate(65536 + 16)
	Dim As Boolean bOk = True
	Do While bOk AndAlso Not Win.Tar->bDone
		Dim As Long HeaderSize = Source.GetByte()
		If HeaderSize <= 0 Then bOk = HeaderSize = 0: Exit Do 'the index: the end of the blocks
		HeaderSize = (HeaderSize + 1) * 4
		Dim As Integer Count = 1
		Dim As Long Flags = Source.GetByte()
		Count += 1
		If Flags And &h40 Then PackVarInt(Source, Count)
		If Flags And &h80 Then PackVarInt(Source, Count)
		'Only LZMA2 without the filters for programs
		If (Flags And 3) <> 0 OrElse PackVarInt(Source, Count) <> &h21 OrElse PackVarInt(Source, Count) <> 1 Then bOk = False: Exit Do
		Dim As Long DictBits = Source.GetByte()
		Count += 1
		If DictBits < 0 OrElse DictBits > 34 Then bOk = False: Exit Do 'at most 512 MB
		Do While Count < HeaderSize
			Source.GetByte()
			Count += 1
		Loop
		If Not Win.Open_((2 Or (DictBits And 1)) Shl (DictBits \ 2 + 11)) Then bOk = False: Exit Do
		Dim As LongInt PackedSize
		Dim As Boolean bNeedProps = True
		Do
			Dim As Long Control_ = Source.GetByte()
			PackedSize += 1
			If Control_ <= 0 Then bOk = Control_ = 0: Exit Do
			Dim As Integer Unpacked, Packed
			If Control_ >= &h80 Then
				Unpacked = ((Control_ And &h1F) Shl 16) + (Source.GetByte() Shl 8)
				Unpacked += Source.GetByte() + 1
				Packed = Source.GetByte() Shl 8
				Packed += Source.GetByte() + 1
				PackedSize += 4 + Packed
				If Control_ >= &hE0 Then Win.Total = 0
				If Control_ >= &hC0 Then
					Dim As Long Props = Source.GetByte()
					PackedSize += 1
					If Props < 0 OrElse Props >= 225 Then bOk = False: Exit Do
					Lzma->pb = Props \ 45: Props Mod= 45
					Lzma->lp = Props \ 9: Lzma->lc = Props Mod 9
					If Lzma->lc + Lzma->lp > 4 Then bOk = False: Exit Do
					bNeedProps = False
				End If
				If bNeedProps Then bOk = False: Exit Do
				If Control_ >= &hA0 Then Lzma->Reset_
				If Not Source.GetBytes(Chunk, Packed) OrElse Not Win.Prepare(Unpacked) Then bOk = False: Exit Do
				If Not Lzma->Run(@Win, Chunk, Packed, Unpacked) Then bOk = False: Exit Do
			ElseIf Control_ <= 2 Then
				Unpacked = Source.GetByte() Shl 8
				Unpacked += Source.GetByte() + 1
				PackedSize += 2 + Unpacked
				If Control_ = 1 Then Win.Total = 0
				If Not Win.Prepare(Unpacked) OrElse Not Source.GetBytes(Win.Buffer + Win.Position, Unpacked) Then bOk = False: Exit Do
				Win.Position += Unpacked
				Win.Total += Unpacked
			Else
				bOk = False: Exit Do
			End If
			If Not Win.Flush_() Then bOk = False: Exit Do
		Loop Until Win.Tar->bDone
		If bOk AndAlso Not Win.Tar->bDone Then
			For i As Integer = 1 To ((4 - (PackedSize And 3)) And 3) + CheckSize: Source.GetByte(): Next
		End If
	Loop
	Deallocate Chunk
	Delete Lzma
	Return bOk
End Function

'---------- .zst ----------
'The bits are read from the end of the data
Type ZstdBits
	Source As UByte Ptr
	Position As LongInt 'the bits which are left, negative after the end
	Declare Function Open_(pData As UByte Ptr, Count As Integer) As Boolean
	Declare Function Get_(Count As Integer) As ULong
End Type

Private Function ZstdBits.Open_(pData As UByte Ptr, Count As Integer) As Boolean
	If Count <= 0 OrElse pData[Count - 1] = 0 Then Return False
	Source = pData
	Position = Count * 8 - 8
	Dim As UByte b = pData[Count - 1]
	Do While b > 1
		b Shr= 1
		Position += 1
	Loop
	Return True
End Function

Private Function ZstdBits.Get_(Count As Integer) As ULong
	If Count = 0 Then Return 0
	Position -= Count
	If Position >= 0 Then
		Return (*Cast(ULongInt Ptr, Source + (Position Shr 3)) Shr (Position And 7)) And ((1ULL Shl Count) - 1)
	ElseIf Position + Count > 0 Then
		Return (*Cast(ULongInt Ptr, Source) And ((1ULL Shl (Position + Count)) - 1)) Shl (-Position)
	End If
	Return 0
End Function

Type ZstdTable
	Accuracy As Long = -1
	Symbol(511) As UByte
	Bits(511) As UByte
	Baseline(511) As UShort
	Declare Function Build(Counts As Short Ptr, SymbolCount As Integer, AccuracyLog As Integer) As Boolean
	Declare Sub SetRle(Value As UByte)
	Declare Function Read_(Source As UByte Ptr, Size As Integer, MaxAccuracy As Integer, MaxSymbol As Integer) As Integer
End Type

Private Sub ZstdTable.SetRle(Value As UByte)
	Accuracy = 0
	Symbol(0) = Value: Bits(0) = 0: Baseline(0) = 0
End Sub

Private Function ZstdTable.Build(Counts As Short Ptr, SymbolCount As Integer, AccuracyLog As Integer) As Boolean
	Dim As Integer Size = 1 Shl AccuracyLog, High = Size, Position
	Dim As UShort NextState(255)
	Accuracy = AccuracyLog
	For i As Integer = 0 To SymbolCount - 1
		If Counts[i] = -1 Then
			High -= 1
			If High < 0 Then Return False
			Symbol(High) = i
			NextState(i) = 1
		End If
	Next
	For i As Integer = 0 To SymbolCount - 1
		If Counts[i] <= 0 Then Continue For
		NextState(i) = Counts[i]
		For j As Integer = 1 To Counts[i]
			Symbol(Position) = i
			Do
				Position = (Position + (Size Shr 1) + (Size Shr 3) + 3) And (Size - 1)
			Loop While Position >= High
		Next
	Next
	If Position <> 0 Then Return False
	For i As Integer = 0 To Size - 1
		Dim As UShort n = NextState(Symbol(i))
		NextState(Symbol(i)) += 1
		Dim As Integer HighBit
		Do While (n Shr (HighBit + 1)) > 0
			HighBit += 1
		Loop
		Bits(i) = AccuracyLog - HighBit
		Baseline(i) = (CLng(n) Shl Bits(i)) - Size
	Next
	Return True
End Function

'The table written before the data; the result is its size in bytes, -1 - an error
Private Function ZstdTable.Read_(Source As UByte Ptr, Size As Integer, MaxAccuracy As Integer, MaxSymbol As Integer) As Integer
	Dim As Short Counts(255)
	Dim As Integer Position, SymbolCount
	#macro ZstdForward(n, Result_)
		If Position + (n) > Size * 8 + 32 Then Return -1
		Result_ = (*Cast(ULongInt Ptr, Source + (Position Shr 3)) Shr (Position And 7)) And ((1UL Shl (n)) - 1)
	#endmacro
	Dim As Long Value
	ZstdForward(4, Value)
	Position += 4
	Dim As Integer AccuracyLog = Value + 5, Rest = (1 Shl AccuracyLog) + 1
	If AccuracyLog > MaxAccuracy Then Return -1
	Do While Rest > 1
		If SymbolCount > MaxSymbol Then Return -1
		Dim As Integer nBits
		Do While (Rest Shr (nBits + 1)) > 0
			nBits += 1
		Loop
		nBits += 1
		ZstdForward(nBits, Value)
		Dim As Integer Threshold = (1 Shl nBits) - 1 - Rest, LowMask = (1 Shl (nBits - 1)) - 1
		If (Value And LowMask) < Threshold Then
			Position += nBits - 1
			Value = Value And LowMask
		Else
			Position += nBits
			If Value > LowMask Then Value -= Threshold
		End If
		Value -= 1
		Counts(SymbolCount) = Value
		SymbolCount += 1
		Rest -= Abs(Value)
		If Value = 0 Then
			Do
				ZstdForward(2, Value)
				Position += 2
				SymbolCount += Value
				If SymbolCount > MaxSymbol + 1 Then Return -1
			Loop While Value = 3
		End If
	Loop
	If Rest <> 1 OrElse SymbolCount > MaxSymbol + 1 Then Return -1
	If Not Build(@Counts(0), SymbolCount, AccuracyLog) Then Return -1
	Dim As Integer Result = (Position + 7) Shr 3
	Return IIf(Result > Size, -1, Result)
End Function

Type ZstdState
	HuffmanBits As Long
	HuffmanSymbol(2047) As UByte
	HuffmanLength(2047) As UByte
	Lengths As ZstdTable
	Offsets As ZstdTable
	Matches As ZstdTable
	Rep(2) As ULongInt
	Literals As UByte Ptr
	LiteralCount As Integer
	Declare Function ReadHuffman(Source As UByte Ptr, Size As Integer) As Integer
	Declare Function DecodeStream(Source As UByte Ptr, Size As Integer, Target As UByte Ptr, Count As Integer) As Boolean
	Declare Function ReadLiterals(Source As UByte Ptr, Size As Integer) As Integer
	Declare Function Block(Source As UByte Ptr, Size As Integer, ByRef Win As PackWindow) As Boolean
	Declare Constructor
	Declare Destructor
End Type

Private Constructor ZstdState
	Literals = Allocate(131072 + 64)
End Constructor

Private Destructor ZstdState
	Deallocate Literals
End Destructor

Private Function ZstdState.ReadHuffman(Source As UByte Ptr, Size As Integer) As Integer
	If Size < 1 Then Return -1
	Dim As UByte Weights(255)
	Dim As Integer Count, Result
	If Source[0] >= 128 Then
		Count = Source[0] - 127
		Result = 1 + (Count + 1) \ 2
		If Result > Size Then Return -1
		For i As Integer = 0 To Count - 1
			Weights(i) = IIf(i And 1, Source[1 + i \ 2] And 15, Source[1 + i \ 2] Shr 4)
		Next
	Else
		Result = 1 + Source[0]
		If Result > Size Then Return -1
		Dim As ZstdTable Table
		Dim As Integer n = Table.Read_(Source + 1, Source[0], 6, 255)
		If n < 0 Then Return -1
		Dim As ZstdBits Bits
		If Not Bits.Open_(Source + 1 + n, Source[0] - n) Then Return -1
		Dim As ULong State1 = Bits.Get_(Table.Accuracy), State2 = Bits.Get_(Table.Accuracy)
		Do
			If Count > 253 Then Return -1
			Weights(Count) = Table.Symbol(State1): Count += 1
			State1 = Table.Baseline(State1) + Bits.Get_(Table.Bits(State1))
			If Bits.Position < 0 Then Weights(Count) = Table.Symbol(State2): Count += 1: Exit Do
			Weights(Count) = Table.Symbol(State2): Count += 1
			State2 = Table.Baseline(State2) + Bits.Get_(Table.Bits(State2))
			If Bits.Position < 0 Then Weights(Count) = Table.Symbol(State1): Count += 1: Exit Do
		Loop
	End If
	'The last weight is not written: the sum is a power of two
	Dim As ULong Sum
	For i As Integer = 0 To Count - 1
		If Weights(i) > 11 Then Return -1
		If Weights(i) > 0 Then Sum += 1UL Shl (Weights(i) - 1)
	Next
	If Sum = 0 Then Return -1
	HuffmanBits = 0
	Do While (1UL Shl HuffmanBits) <= Sum
		HuffmanBits += 1
	Loop
	If HuffmanBits > 11 Then Return -1
	Dim As ULong Rest = (1UL Shl HuffmanBits) - Sum
	Dim As Integer LastWeight
	Do While (Rest Shr LastWeight) > 0
		LastWeight += 1
	Loop
	If (1UL Shl (LastWeight - 1)) <> Rest Then Return -1
	Weights(Count) = LastWeight
	Count += 1
	Dim As Integer Position
	For w As Integer = 1 To HuffmanBits
		For i As Integer = 0 To Count - 1
			If Weights(i) <> w Then Continue For
			For j As Integer = 1 To 1 Shl (w - 1)
				If Position > 2047 Then Return -1
				HuffmanSymbol(Position) = i
				HuffmanLength(Position) = HuffmanBits + 1 - w
				Position += 1
			Next
		Next
	Next
	Return IIf(Position = 1 Shl HuffmanBits, Result, -1)
End Function

Private Function ZstdState.DecodeStream(Source As UByte Ptr, Size As Integer, Target As UByte Ptr, Count As Integer) As Boolean
	Dim As ZstdBits Bits
	If HuffmanBits = 0 OrElse Not Bits.Open_(Source, Size) Then Return False
	Dim As ULong State = Bits.Get_(HuffmanBits), Mask = (1UL Shl HuffmanBits) - 1
	For i As Integer = 0 To Count - 1
		Target[i] = HuffmanSymbol(State)
		Dim As Long n = HuffmanLength(State)
		State = ((State Shl n) Or Bits.Get_(n)) And Mask
	Next
	Return Bits.Position = -HuffmanBits
End Function

Private Function ZstdState.ReadLiterals(Source As UByte Ptr, Size As Integer) As Integer
	If Size < 1 Then Return -1
	Dim As Integer Kind = Source[0] And 3, SizeFormat = (Source[0] Shr 2) And 3, HeaderSize
	Dim As ULongInt Header = *Cast(ULongInt Ptr, Source)
	If Kind < 2 Then
		Select Case SizeFormat
		Case 0, 2: LiteralCount = Source[0] Shr 3: HeaderSize = 1
		Case 1: LiteralCount = (Header Shr 4) And &hFFF: HeaderSize = 2
		Case 3: LiteralCount = (Header Shr 4) And &hFFFFF: HeaderSize = 3
		End Select
		If LiteralCount > 131072 Then Return -1
		If Kind = 0 Then
			If HeaderSize + LiteralCount > Size Then Return -1
			memcpy(Literals, Source + HeaderSize, LiteralCount)
			Return HeaderSize + LiteralCount
		End If
		If HeaderSize >= Size Then Return -1
		memset(Literals, Source[HeaderSize], LiteralCount)
		Return HeaderSize + 1
	End If
	Dim As Integer Packed, Streams = IIf(SizeFormat = 0, 1, 4)
	Select Case SizeFormat
	Case 0, 1: LiteralCount = (Header Shr 4) And &h3FF: Packed = (Header Shr 14) And &h3FF: HeaderSize = 3
	Case 2: LiteralCount = (Header Shr 4) And &h3FFF: Packed = (Header Shr 18) And &h3FFF: HeaderSize = 4
	Case 3: LiteralCount = (Header Shr 4) And &h3FFFF: Packed = (Header Shr 22) And &h3FFFF: HeaderSize = 5
	End Select
	If LiteralCount > 131072 OrElse HeaderSize + Packed > Size Then Return -1
	Dim As UByte Ptr p = Source + HeaderSize
	Dim As Integer Rest = Packed
	If Kind = 2 Then
		Dim As Integer n = ReadHuffman(p, Rest)
		If n < 0 Then Return -1
		p += n: Rest -= n
	End If
	If Streams = 1 Then
		If Not DecodeStream(p, Rest, Literals, LiteralCount) Then Return -1
	Else
		If Rest < 6 Then Return -1
		Dim As Integer Sizes(3), Part = (LiteralCount + 3) \ 4
		For i As Integer = 0 To 2: Sizes(i) = p[i * 2] Or (CInt(p[i * 2 + 1]) Shl 8): Next
		Sizes(3) = Rest - 6 - Sizes(0) - Sizes(1) - Sizes(2)
		If Sizes(3) < 1 OrElse LiteralCount < Part * 3 Then Return -1
		p += 6
		For i As Integer = 0 To 3
			If Not DecodeStream(p, Sizes(i), Literals + i * Part, IIf(i = 3, LiteralCount - Part * 3, Part)) Then Return -1
			p += Sizes(i)
		Next
	End If
	Return HeaderSize + Packed
End Function

Private Function ZstdState.Block(Source As UByte Ptr, Size As Integer, ByRef Win As PackWindow) As Boolean
	Static As Short DefaultLengths(35) = {4, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 1, -1, -1, -1, -1}
	Static As Short DefaultOffsets(28) = {1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1}
	Static As Short DefaultMatches(52) = {1, 4, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1}
	Static As ULong LengthBase(35) = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 28, 32, 40, 48, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536}
	Static As UByte LengthBits(35) = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16}
	Static As ULong MatchBase(52) = {3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 37, 39, 41, 43, 47, 51, 59, 67, 83, 99, 131, 259, 515, 1027, 2051, 4099, 8195, 16387, 32771, 65539}
	Static As UByte MatchBits(52) = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 4, 5, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16}
	Dim As Integer n = ReadLiterals(Source, Size), Count, Taken
	If n < 0 OrElse n >= Size Then Return False
	Dim As UByte Ptr p = Source + n, pEnd = Source + Size
	Count = p[0]
	If Count < 128 Then
		p += 1
	ElseIf Count < 255 Then
		Count = ((Count - 128) Shl 8) + p[1]
		p += 2
	Else
		Count = p[1] + (CInt(p[2]) Shl 8) + &h7F00
		p += 3
	End If
	Dim As Integer Start = Win.Position
	If Count > 0 Then
		If p >= pEnd Then Return False
		Dim As UByte Modes = *p
		p += 1
		For i As Integer = 0 To 2
			Dim As ZstdTable Ptr Table = IIf(i = 0, @Lengths, IIf(i = 1, @Offsets, @Matches))
			Select Case (Modes Shr (6 - i * 2)) And 3
			Case 0
				Select Case i
				Case 0: Table->Build(@DefaultLengths(0), 36, 6)
				Case 1: Table->Build(@DefaultOffsets(0), 29, 5)
				Case 2: Table->Build(@DefaultMatches(0), 53, 6)
				End Select
			Case 1
				If p >= pEnd Then Return False
				Table->SetRle(*p)
				p += 1
			Case 2
				n = Table->Read_(p, pEnd - p, IIf(i = 1, 8, 9), IIf(i = 0, 35, IIf(i = 1, 31, 52)))
				If n < 0 Then Return False
				p += n
			Case 3
				If Table->Accuracy < 0 Then Return False
			End Select
		Next
		Dim As ZstdBits Bits
		If Not Bits.Open_(p, pEnd - p) Then Return False
		Dim As ULong LengthState = Bits.Get_(Lengths.Accuracy), OffsetState = Bits.Get_(Offsets.Accuracy), MatchState = Bits.Get_(Matches.Accuracy)
		For i As Integer = 1 To Count
			Dim As Integer LengthCode = Lengths.Symbol(LengthState), OffsetCode = Offsets.Symbol(OffsetState), MatchCode = Matches.Symbol(MatchState)
			If LengthCode > 35 OrElse OffsetCode > 31 OrElse MatchCode > 52 Then Return False
			Dim As ULongInt Offset = (1ULL Shl OffsetCode) + Bits.Get_(OffsetCode), Distance
			Dim As Integer MatchLength = MatchBase(MatchCode) + Bits.Get_(MatchBits(MatchCode))
			Dim As Integer Literal = LengthBase(LengthCode) + Bits.Get_(LengthBits(LengthCode))
			If Offset > 3 Then
				Distance = Offset - 3
				Rep(2) = Rep(1): Rep(1) = Rep(0): Rep(0) = Distance
			Else
				If Literal = 0 Then Offset += 1
				Select Case Offset
				Case 1: Distance = Rep(0)
				Case 2: Distance = Rep(1): Rep(1) = Rep(0): Rep(0) = Distance
				Case 3: Distance = Rep(2): Rep(2) = Rep(1): Rep(1) = Rep(0): Rep(0) = Distance
				Case 4: Distance = Rep(0) - 1: Rep(2) = Rep(1): Rep(1) = Rep(0): Rep(0) = Distance
				End Select
			End If
			If Taken + Literal > LiteralCount OrElse Win.Position - Start + Literal + MatchLength > 131072 Then Return False
			memcpy(Win.Buffer + Win.Position, Literals + Taken, Literal)
			Taken += Literal
			Win.Position += Literal
			If Distance = 0 OrElse Distance > Win.Position Then Return False
			Dim As UByte Ptr Target = Win.Buffer + Win.Position, From = Target - Distance
			If Distance >= MatchLength Then
				memcpy(Target, From, MatchLength)
			Else
				For j As Integer = 0 To MatchLength - 1: Target[j] = From[j]: Next
			End If
			Win.Position += MatchLength
			If i < Count Then
				LengthState = Lengths.Baseline(LengthState) + Bits.Get_(Lengths.Bits(LengthState))
				MatchState = Matches.Baseline(MatchState) + Bits.Get_(Matches.Bits(MatchState))
				OffsetState = Offsets.Baseline(OffsetState) + Bits.Get_(Offsets.Bits(OffsetState))
			End If
		Next
		If Bits.Position <> 0 Then Return False
	End If
	If Win.Position - Start + LiteralCount - Taken > 131072 Then Return False
	memcpy(Win.Buffer + Win.Position, Literals + Taken, LiteralCount - Taken)
	Win.Position += LiteralCount - Taken
	Win.Total += Win.Position - Start
	Return True
End Function

Private Function UnpackZstd(ByRef Source As PackInput, ByRef Win As PackWindow) As Boolean
	Dim As UByte Ptr Buffer = Allocate(131072 + 64)
	Dim As Boolean bOk = True
	Do While bOk AndAlso Not Win.Tar->bDone
		Dim As Long First = Source.GetByte()
		If First < 0 Then Exit Do
		Dim As ULong Magic = First Or (CULng(Source.GetNumber(3)) Shl 8)
		If (Magic And &hFFFFFFF0) = &h184D2A50 Then
			For i As LongInt = 1 To CLngInt(Source.GetNumber(4)): Source.GetByte(): Next
			Continue Do
		End If
		If Magic <> &hFD2FB528 Then bOk = False: Exit Do
		Dim As Long Descriptor = Source.GetByte()
		Dim As ULongInt WindowSize, ContentSize
		Dim As Integer SizeBytes = 1 Shl (Descriptor Shr 6), DictionaryBytes = (1 Shl (Descriptor And 3)) Shr 1
		If SizeBytes = 1 AndAlso (Descriptor And &h20) = 0 Then SizeBytes = 0
		If (Descriptor And &h20) = 0 Then
			Dim As Long b = Source.GetByte()
			WindowSize = 1ULL Shl (10 + (b Shr 3))
			WindowSize += (WindowSize Shr 3) * (b And 7)
		End If
		If Source.GetNumber(DictionaryBytes) <> 0 Then bOk = False: Exit Do 'a dictionary
		ContentSize = Source.GetNumber(SizeBytes)
		If SizeBytes = 2 Then ContentSize += 256
		If Descriptor And &h20 Then WindowSize = ContentSize
		If WindowSize > 536870912 Then bOk = False: Exit Do
		If Not Win.Open_(WindowSize) Then bOk = False: Exit Do
		Dim As ZstdState Ptr State = New ZstdState
		State->Rep(0) = 1: State->Rep(1) = 4: State->Rep(2) = 8
		Do
			Dim As ULong Header = Source.GetNumber(3)
			Dim As Integer Size = Header Shr 3
			If Source.bEnd OrElse Not Win.Prepare(131072) Then bOk = False: Exit Do
			Select Case (Header Shr 1) And 3
			Case 0
				If Size > 131072 OrElse Not Source.GetBytes(Win.Buffer + Win.Position, Size) Then bOk = False: Exit Do
				Win.Position += Size
			Case 1
				If Size > 131072 Then bOk = False: Exit Do
				memset(Win.Buffer + Win.Position, Source.GetByte(), Size)
				Win.Position += Size
			Case 2
				If Size > 131072 OrElse Not Source.GetBytes(Buffer, Size) Then bOk = False: Exit Do
				memset(Buffer + Size, 0, 32)
				If Not State->Block(Buffer, Size, Win) Then bOk = False: Exit Do
			Case 3
				bOk = False: Exit Do
			End Select
			If Not Win.Flush_() Then bOk = False: Exit Do
			If Header And 1 Then Exit Do
		Loop Until Win.Tar->bDone
		Delete State
		If bOk AndAlso (Descriptor And 4) <> 0 Then Source.GetNumber(4)
	Loop
	Deallocate Buffer
	Return bOk
End Function

Declare Function UnpackGzip(ByRef FileName As WString, ByRef Win As PackWindow) As Boolean

'Unpacks a .tar.xz, .tar.zst or .tar.gz with the writer. False: Writer.sError has the error
Private Function UnpackTar(ByRef FileName As WString, ByRef Writer As PackWriter) As Boolean
	Dim As PackInput Source
	Dim As PackWindow Win
	Dim As TarReader Tar
	Tar.Writer = @Writer
	Win.Tar = @Tar
	Source.f = PackOpenFile(FileName, False)
	If Source.f = 0 Then Writer.sError = ML("Unable to read the file") & ": " & FileName: Return False
	Dim As Long First = Source.GetByte()
	Source.Position = 0
	Dim As Boolean bOk
	Select Case First
	Case &hFD: bOk = UnpackXz(Source, Win)
	Case &h1F: bOk = UnpackGzip(FileName, Win)
	Case Else: bOk = UnpackZstd(Source, Win)
	End Select
	If bOk Then bOk = Win.Flush_() AndAlso Not Tar.bError AndAlso CBool(Tar.Rest = 0) AndAlso CBool(Tar.HeaderUsed = 0)
	If bOk Then bOk = Writer.MakeLinks()
	If Not bOk AndAlso Writer.sError = "" Then Writer.sError = ML("The package is damaged") & ": " & FileName
	Return bOk
End Function

'---------- .zip ----------
Type InflateHuffman
	Count(15) As UShort
	Symbol(287) As UShort
End Type

Type InflateState
	Source As UByte Ptr
	SourceSize As Integer
	SourcePos As Integer
	Target As UByte Ptr
	TargetSize As Integer
	TargetPos As Integer
	BitBuffer As ULong
	BitCount As Integer
	bError As Boolean
	Declare Function GetBits(Need As Integer) As Long
	Declare Sub Build(ByRef Table As InflateHuffman, Lengths As UByte Ptr, n As Integer)
	Declare Function Decode(ByRef Table As InflateHuffman) As Long
	Declare Function Run As Boolean
End Type

Private Function InflateState.GetBits(Need As Integer) As Long
	Do While BitCount < Need
		If SourcePos >= SourceSize Then bError = True: Return 0
		BitBuffer Or= CULng(Source[SourcePos]) Shl BitCount
		SourcePos += 1
		BitCount += 8
	Loop
	Dim As Long Result = BitBuffer And ((1 Shl Need) - 1)
	BitBuffer Shr= Need
	BitCount -= Need
	Return Result
End Function

Private Sub InflateState.Build(ByRef Table As InflateHuffman, Lengths As UByte Ptr, n As Integer)
	Dim As Integer Offsets(15), LeftCodes = 1
	For i As Integer = 0 To 15: Table.Count(i) = 0: Next
	For i As Integer = 0 To n - 1: Table.Count(Lengths[i]) += 1: Next
	For i As Integer = 1 To 15
		LeftCodes = LeftCodes * 2 - Table.Count(i)
		If LeftCodes < 0 Then bError = True: Exit Sub
	Next
	For i As Integer = 1 To 14: Offsets(i + 1) = Offsets(i) + Table.Count(i): Next
	For i As Integer = 0 To n - 1
		If Lengths[i] <> 0 Then
			Table.Symbol(Offsets(Lengths[i])) = i
			Offsets(Lengths[i]) += 1
		End If
	Next
End Sub

Private Function InflateState.Decode(ByRef Table As InflateHuffman) As Long
	Dim As Long Code, First, Index
	For i As Integer = 1 To 15
		Code Or= GetBits(1)
		If bError Then Return -1
		If Code - Table.Count(i) < First Then Return Table.Symbol(Index + (Code - First))
		Index += Table.Count(i)
		First = (First + Table.Count(i)) Shl 1
		Code Shl= 1
	Next
	bError = True
	Return -1
End Function

Private Function InflateState.Run As Boolean
	Static As UShort LengthBase(28) = {3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258}
	Static As UByte LengthExtra(28) = {0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0}
	Static As UShort DistBase(29) = {1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577}
	Static As UByte DistExtra(29) = {0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13}
	Static As UByte LengthOrder(18) = {16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15}
	Dim As InflateHuffman LengthCodes, DistCodes
	Dim As UByte Lengths(319)
	Dim As Long IsLast, Kind
	Do
		IsLast = GetBits(1)
		Kind = GetBits(2)
		If bError Then Return False
		Select Case Kind
		Case 0 'stored
			BitBuffer = 0: BitCount = 0
			If SourcePos + 4 > SourceSize Then Return False
			Dim As Integer n = Source[SourcePos] Or (CInt(Source[SourcePos + 1]) Shl 8)
			If ((n Xor &hFFFF) And &hFFFF) <> (Source[SourcePos + 2] Or (CInt(Source[SourcePos + 3]) Shl 8)) Then Return False
			SourcePos += 4
			If SourcePos + n > SourceSize OrElse TargetPos + n > TargetSize Then Return False
			If n > 0 Then memcpy(Target + TargetPos, Source + SourcePos, n)
			SourcePos += n: TargetPos += n
			If IsLast Then Return TargetPos = TargetSize
			Continue Do
		Case 1 'the fixed codes
			For i As Integer = 0 To 287: Lengths(i) = IIf(i < 144, 8, IIf(i < 256, 9, IIf(i < 280, 7, 8))): Next
			Build LengthCodes, @Lengths(0), 288
			For i As Integer = 0 To 29: Lengths(i) = 5: Next
			Build DistCodes, @Lengths(0), 30
		Case 2
			Dim As Integer nLen = GetBits(5) + 257, nDist = GetBits(5) + 1, nCode = GetBits(4) + 4, Index
			If bError OrElse nLen > 286 OrElse nDist > 30 Then Return False
			For i As Integer = 0 To 18: Lengths(i) = 0: Next
			For i As Integer = 0 To nCode - 1: Lengths(LengthOrder(i)) = GetBits(3): Next
			Build LengthCodes, @Lengths(0), 19
			If bError Then Return False
			Do While Index < nLen + nDist
				Dim As Long Symbol = Decode(LengthCodes)
				If bError Then Return False
				If Symbol < 16 Then
					Lengths(Index) = Symbol
					Index += 1
				Else
					Dim As UByte Value
					Dim As Integer Times
					If Symbol = 16 Then
						If Index = 0 Then Return False
						Value = Lengths(Index - 1)
						Times = 3 + GetBits(2)
					ElseIf Symbol = 17 Then
						Times = 3 + GetBits(3)
					Else
						Times = 11 + GetBits(7)
					End If
					If bError OrElse Index + Times > nLen + nDist Then Return False
					For i As Integer = 1 To Times
						Lengths(Index) = Value
						Index += 1
					Next
				End If
			Loop
			Build LengthCodes, @Lengths(0), nLen
			Build DistCodes, @Lengths(nLen), nDist
		Case Else
			Return False
		End Select
		If bError Then Return False
		Do
			Dim As Long Symbol = Decode(LengthCodes)
			If bError Then Return False
			If Symbol < 256 Then
				If TargetPos >= TargetSize Then Return False
				Target[TargetPos] = Symbol
				TargetPos += 1
			ElseIf Symbol = 256 Then
				Exit Do
			Else
				Symbol -= 257
				If Symbol > 28 Then Return False
				Dim As Integer n = LengthBase(Symbol) + GetBits(LengthExtra(Symbol))
				Symbol = Decode(DistCodes)
				If bError OrElse Symbol > 29 Then Return False
				Dim As Integer Distance = DistBase(Symbol) + GetBits(DistExtra(Symbol))
				If bError OrElse Distance > TargetPos OrElse TargetPos + n > TargetSize Then Return False
				For i As Integer = 1 To n
					Target[TargetPos] = Target[TargetPos - Distance]
					TargetPos += 1
				Next
			End If
		Loop
	Loop Until IsLast
	Return TargetPos = TargetSize
End Function

Private Function PackCrc32(pData As UByte Ptr, Count As Integer) As ULong
	Static As ULong Table(255)
	If Table(1) = 0 Then
		For i As Integer = 255 To 0 Step -1
			Dim As ULong c = i
			For j As Integer = 1 To 8
				If c And 1 Then c = &hEDB88320 Xor (c Shr 1) Else c Shr= 1
			Next
			Table(i) = c
		Next
	End If
	Dim As ULong Crc = &hFFFFFFFF
	For i As Integer = 0 To Count - 1
		Crc = Table((Crc Xor pData[i]) And &hFF) Xor (Crc Shr 8)
	Next
	Return Not Crc
End Function

Private Function PackWord(p As UByte Ptr) As ULong
	Return p[0] Or (CULng(p[1]) Shl 8)
End Function

Private Function PackDWord(p As UByte Ptr) As ULong
	Return PackWord(p) Or (PackWord(p + 2) Shl 16)
End Function

Private Function PackReadFile(ByRef FileName As WString, ByRef FileSize As Integer) As UByte Ptr
	FileSize = 0
	Dim As FILE Ptr f = PackOpenFile(FileName, False)
	If f = 0 Then Return 0
	fseek(f, 0, SEEK_END)
	Dim As Integer n = ftell(f)
	fseek(f, 0, SEEK_SET)
	Dim As UByte Ptr Buffer
	If n > 0 Then Buffer = Allocate(n)
	If Buffer <> 0 Then
		If fread(Buffer, 1, n, f) = n Then
			FileSize = n
		Else
			Deallocate Buffer
			Buffer = 0
		End If
	End If
	fclose(f)
	Return Buffer
End Function

'.tar.gz (the JDK for Linux and macOS): all of it is in the memory
Private Function UnpackGzip(ByRef FileName As WString, ByRef Win As PackWindow) As Boolean
	Dim As Integer FileSize, Position = 10
	Dim As UByte Ptr Source = PackReadFile(FileName, FileSize)
	If Source = 0 Then Return False
	Dim As Boolean bOk = CBool(FileSize > 18) AndAlso CBool(Source[1] = &h8B) AndAlso CBool(Source[2] = 8)
	If bOk Then
		Dim As UByte Flags = Source[3]
		If Flags And 4 Then Position += 2 + PackWord(Source + Position)
		For i As Integer = 0 To 1 'the name and the comment
			If Flags And IIf(i = 0, 8, 16) Then
				Do While Position < FileSize AndAlso Source[Position] <> 0: Position += 1: Loop
				Position += 1
			End If
		Next
		If Flags And 2 Then Position += 2
		Dim As InflateState State
		State.TargetSize = PackDWord(Source + FileSize - 4)
		bOk = CBool(Position < FileSize - 8) AndAlso CBool(State.TargetSize <= 1500000000)
		If bOk Then
			State.Source = Source + Position: State.SourceSize = FileSize - 8 - Position
			State.Target = Allocate(State.TargetSize + 1)
			bOk = State.Target <> 0
			If bOk Then bOk = State.Run
			If bOk Then bOk = PackCrc32(State.Target, State.TargetSize) = PackDWord(Source + FileSize - 8)
			Dim As Integer Done
			Do While bOk AndAlso Done < State.TargetSize
				Dim As Integer n = IIf(State.TargetSize - Done > 1048576, 1048576, State.TargetSize - Done)
				bOk = Win.Tar->Put_(State.Target + Done, n)
				Done += n
				If bOk AndAlso Win.Tar->Writer->OnProgress <> 0 Then
					If Win.Tar->Writer->OnProgress() = False Then Win.Tar->Writer->sError = ML("The download was stopped"): bOk = False
				End If
			Loop
			Deallocate State.Target
		End If
	End If
	Deallocate Source
	Return bOk
End Function

'Count bytes of a file from Position
Private Function PackReadAt(f As FILE Ptr, Position As LongInt, Buffer As UByte Ptr, Count As Integer) As Boolean
	If Count = 0 Then Return True
	If fseek(f, Position, SEEK_SET) <> 0 Then Return False
	Return fread(Buffer, 1, Count, f) = Count
End Function

'Unpacks a .zip with the writer, a file after the other: the NDK of Android has 700 MB. False: Writer.sError has the error
Private Function UnpackZip(ByRef FileName As WString, ByRef Writer As PackWriter) As Boolean
	Dim As FILE Ptr f = PackOpenFile(FileName, False)
	If f = 0 Then Writer.sError = ML("Unable to read the file") & ": " & FileName: Return False
	fseek(f, 0, SEEK_END)
	Dim As LongInt ZipSize = ftell(f)
	'The end of the archive, then the list of its files
	Dim As Integer TailSize = IIf(ZipSize > 65557, 65557, ZipSize), EndPos = -1
	Dim As UByte Ptr Tail = Allocate(TailSize + 1), FileList
	Dim As Boolean bOk = PackReadAt(f, ZipSize - TailSize, Tail, TailSize)
	If bOk Then
		For i As Integer = TailSize - 22 To 0 Step -1
			If PackDWord(Tail + i) = &h06054B50 Then EndPos = i: Exit For
		Next
		bOk = EndPos >= 0
	End If
	If bOk Then
		Dim As Integer Count = PackWord(Tail + EndPos + 10), ListSize = PackDWord(Tail + EndPos + 12)
		Dim As LongInt ListPos = PackDWord(Tail + EndPos + 16)
		Dim As Integer Position
		bOk = ListPos + ListSize <= ZipSize
		If bOk Then FileList = Allocate(ListSize + 1): bOk = PackReadAt(f, ListPos, FileList, ListSize)
		If Not bOk Then Count = 0
		For i As Integer = 1 To Count
			bOk = False
			If Position + 46 > ListSize Then Exit For
			Dim As UByte Ptr Header = FileList + Position
			If PackDWord(Header) <> &h02014B50 Then Exit For
			Dim As Integer Method = PackWord(Header + 10), NameSize = PackWord(Header + 28)
			Dim As LongInt Packed = PackDWord(Header + 20), Unpacked = PackDWord(Header + 24), LocalPos = PackDWord(Header + 42)
			If Position + 46 + NameSize > ListSize Then Exit For
			Dim As String sName = Space(NameSize)
			If NameSize > 0 Then memcpy(StrPtr(sName), Header + 46, NameSize)
			Position += 46 + NameSize + PackWord(Header + 30) + PackWord(Header + 32)
			Dim As UString EntryName = Replace(PackUtf8(sName), "\", "/")
			If Not PackNameIsSafe(EntryName) Then Exit For
			If Right(EntryName, 1) = "/" Then bOk = True: Continue For
			If Packed > ZipSize OrElse Unpacked > 1000000000 Then Exit For
			If (PackWord(Header + 8) And 1) <> 0 OrElse (Method <> 0 AndAlso Method <> 8) Then Exit For
			'Made on Unix: the permissions
			Writer.Mode = IIf(Header[5] = 3, PackWord(Header + 40), 0)
			If Not Writer.Begin(EntryName) Then
				If Writer.sError <> "" Then Exit For
				bOk = True
				Continue For
			End If
			Dim As UByte LocalHeader(29)
			If Not PackReadAt(f, LocalPos, @LocalHeader(0), 30) OrElse PackDWord(@LocalHeader(0)) <> &h04034B50 Then Exit For
			Dim As UByte Ptr PackedData = Allocate(Packed + 1), Buffer = PackedData
			If PackedData = 0 Then Exit For
			bOk = PackReadAt(f, LocalPos + 30 + PackWord(@LocalHeader(26)) + PackWord(@LocalHeader(28)), PackedData, Packed)
			If bOk Then
				If Method = 0 Then
					bOk = Packed = Unpacked
				Else
					Buffer = Allocate(Unpacked + 1)
					bOk = Buffer <> 0
					If bOk Then
						Dim As InflateState State
						State.Source = PackedData: State.SourceSize = Packed
						State.Target = Buffer: State.TargetSize = Unpacked
						bOk = State.Run
					End If
				End If
			End If
			If bOk Then bOk = PackCrc32(Buffer, Unpacked) = PackDWord(Header + 16)
			If bOk Then bOk = Writer.Put_(Buffer, Unpacked)
			If bOk Then bOk = Writer.End_()
			If Buffer <> PackedData Then Deallocate Buffer
			Deallocate PackedData
			If bOk AndAlso Writer.OnProgress <> 0 Then
				If Writer.OnProgress() = False Then Writer.sError = ML("The download was stopped"): bOk = False
			End If
			If Not bOk Then Exit For
		Next
	End If
	If FileList Then Deallocate FileList
	Deallocate Tail
	fclose(f)
	If Not bOk AndAlso Writer.sError = "" Then Writer.sError = ML("The package is damaged") & ": " & FileName
	Return bOk
End Function

'Unpacks an archive with the writer by its first bytes
Private Function UnpackArchive(ByRef FileName As WString, ByRef Writer As PackWriter) As Boolean
	Dim As FILE Ptr f = PackOpenFile(FileName, False)
	If f = 0 Then Writer.sError = ML("Unable to read the file") & ": " & FileName: Return False
	Dim As UByte First = 0
	fread(@First, 1, 1, f)
	fclose(f)
	If First = &h50 Then Return UnpackZip(FileName, Writer)
	If Not UnpackTar(FileName, Writer) Then Return False
	If Writer.Rules = "" OrElse Writer.bCollect Then Return True
	'A link is taken but the file of its content is not (ld.exe and ld.bfd.exe): the file is read again under the name of
	'the link. The content can be a link too
	For Pass As Integer = 1 To 5
		Dim As PackWriter Again
		Dim As WStringList Targets
		For i As Integer = Writer.LinkNames.Count - 1 To 0 Step -1
			Dim As UString Target = Writer.LinkTargets.Item(i), TargetName = Writer.Map(Target), NewName = Writer.Map(Writer.LinkNames.Item(i))
			'The rules take the file of the link, but it was not in the archive: a link to a folder
			If TargetName <> "" OrElse NewName = "" OrElse Targets.IndexOf(Target) >= 0 Then Continue For
			Targets.Add Target
			Again.Rules &= IIf(Again.Rules = "", "", ";") & Target & ">" & NewName & IIf(Writer.CopyName = "", "", ">" & Writer.CopyName)
			Writer.LinkNames.Remove i
			Writer.LinkTargets.Remove i
		Next
		If Targets.Count = 0 Then Return True
		Again.Folder_ = Writer.Folder_
		Again.OnProgress = Writer.OnProgress
		If Not UnpackTar(FileName, Again) Then Writer.sError = Again.sError: Return False
		For i As Integer = 0 To Again.Names.Count - 1
			Writer.Names.Add Again.Names.Item(i)
			Writer.ArchiveNames.Add Again.ArchiveNames.Item(i)
		Next
		For i As Integer = 0 To Again.LinkNames.Count - 1
			If Targets.IndexOf(Again.LinkNames.Item(i)) < 0 Then Continue For
			'Its rules give the name which was asked for
			Writer.Rules = Again.Rules & ";" & Writer.Rules
			Writer.LinkNames.Add Again.LinkNames.Item(i)
			Writer.LinkTargets.Add Again.LinkTargets.Item(i)
		Next
		If Not Writer.MakeLinks() Then Return False
	Next
	Return True
End Function
