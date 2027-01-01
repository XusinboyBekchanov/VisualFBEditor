'#########################################################
'#  IncludeHints.bas                                     #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'The header file in which a name that is not declared is (vbCrLf - vbcompat.bi, Format - string.bi, CommandButton -
'mff/CommandButton.bi, MessageBox - windows.bi). It is shown in Problems and in Suggestions, the activation of the line
'offers to add the #include to the file (#688). The header files are read once, when the first such name is asked for

Dim Shared As Any Ptr IncludeHintsLock
IncludeHintsLock = MutexCreate()
Dim Shared As Boolean IncludeHintsLoaded
Dim Shared As String IncludeHintsNames()   'a hash table, lower case, "" - a free place
Dim Shared As Short IncludeHintsFiles()    'the index in IncludeHintsHeaders
Dim Shared As String IncludeHintsHeaders(Any)
Dim Shared As Integer IncludeHintsCount

'The place of the name in the table or the free one for it
Private Function IncludeHintsPlace(ByRef sName As String) As Integer
	Dim As ULong h = 5381
	For i As Integer = 0 To Len(sName) - 1
		h = h * 33 Xor sName[i]
	Next
	Dim As Integer n = UBound(IncludeHintsNames), i = h And n
	Do While IncludeHintsNames(i) <> "" AndAlso IncludeHintsNames(i) <> sName
		i = (i + 1) And n
	Loop
	Return i
End Function

Private Sub IncludeHintsAdd(ByRef sName As String, Header As Integer)
	'Short names (x, hr) and the ones that begin with _ are mostly the names of the program itself
	If Len(sName) < 3 OrElse sName[0] = Asc("_") Then Exit Sub
	Dim As Integer i = IncludeHintsPlace(sName)
	If IncludeHintsNames(i) <> "" Then Exit Sub 'The first header is the better one
	If IncludeHintsCount * 2 > UBound(IncludeHintsNames) Then
		Dim As Integer n = UBound(IncludeHintsNames)
		Dim As String Names(n)
		Dim As Short Files(n)
		For j As Integer = 0 To n
			Swap Names(j), IncludeHintsNames(j)
			Files(j) = IncludeHintsFiles(j)
		Next
		ReDim IncludeHintsNames(n * 2 + 1)
		ReDim IncludeHintsFiles(n * 2 + 1)
		For j As Integer = 0 To n
			If Names(j) = "" Then Continue For
			i = IncludeHintsPlace(Names(j))
			Swap IncludeHintsNames(i), Names(j)
			IncludeHintsFiles(i) = Files(j)
		Next
		i = IncludeHintsPlace(sName)
	End If
	IncludeHintsNames(i) = sName
	IncludeHintsFiles(i) = Header
	IncludeHintsCount += 1
End Sub

'The next word of the line from the position p (0-based), lower case
Private Function IncludeHintsWord(ByRef sLine As String, ByRef p As Integer) As String
	Dim As Integer n = Len(sLine)
	Do While p < n AndAlso (sLine[p] = 32 OrElse sLine[p] = 9): p += 1: Loop
	Dim As Integer q = p
	Do While p < n
		Select Case As Const sLine[p]
		Case 48 To 57, 65 To 90, 97 To 122, 95, 35: p += 1 '35 - #: Asc of it is not a constant on the Web
		Case Else: Exit Do
		End Select
	Loop
	Return LCase(Mid(sLine, q + 1, p - q))
End Function

'Reads the declarations of a header file and of the ones which it includes (bFollow). Only the types of the files of mff
Private Sub IncludeHintsRead(ByRef sFile As WString, ByRef sRoot As WString, Header As Integer, bFollow As Boolean, ByRef Seen As WStringList)
	If Seen.Contains(LCase(sFile)) Then Exit Sub
	Seen.Add LCase(sFile)
	Dim As Integer Fn = FreeFile_
	If Open(sFile For Binary Access Read As #Fn) <> 0 Then Exit Sub
	Dim As String Buff = Space(LOF(Fn))
	If Len(Buff) > 0 Then Get #Fn, , Buff
	CloseFile_(Fn)
	Dim As Integer iStart = 1, iEnd, p, q
	Dim As String sLine, sWord
	Do While iStart <= Len(Buff)
		iEnd = InStr(iStart, Buff, Chr(10))
		If iEnd = 0 Then iEnd = Len(Buff) + 1
		sLine = Mid(Buff, iStart, iEnd - iStart)
		iStart = iEnd + 1
		p = 0
		sWord = IncludeHintsWord(sLine, p)
		Select Case sWord
		Case "private", "public"
			sWord = IncludeHintsWord(sLine, p)
			If (bFollow AndAlso CBool(sWord = "function" OrElse sWord = "sub")) OrElse CBool(sWord = "type") Then IncludeHintsAdd IncludeHintsWord(sLine, p), Header
		Case "declare"
			sWord = IncludeHintsWord(sLine, p)
			If sWord = "function" OrElse sWord = "sub" Then
				sWord = IncludeHintsWord(sLine, p)
				'In the files of mff these are the members of the types
				If bFollow Then IncludeHintsAdd sWord, Header
			End If
		Case "type", "enum", "union"
			IncludeHintsAdd IncludeHintsWord(sLine, p), Header
		Case "#define", "#macro"
			If bFollow Then IncludeHintsAdd IncludeHintsWord(sLine, p), Header
		Case "const"
			sWord = IncludeHintsWord(sLine, p)
			If sWord = "as" Then
				'Const As Long Name = 1
				q = InStr(sLine, "=")
				If q > 0 Then
					sLine = RTrim(Left(sLine, q - 1), Any !"\t ")
					p = Len(sLine)
					Do While p > 0 AndAlso sLine[p - 1] <> 32 AndAlso sLine[p - 1] <> 9: p -= 1: Loop
					sWord = IncludeHintsWord(sLine, p)
				End If
			End If
			If bFollow Then IncludeHintsAdd sWord, Header
		Case "#include"
			If bFollow Then
				p = InStr(sLine, """")
				q = InStr(p + 1, sLine, """")
				If p > 0 AndAlso q > p Then
					Dim As UString sIncluded = Mid(sLine, p + 1, q - p - 1)
					If FileExists(GetFolderName(sFile) & sIncluded) Then
						IncludeHintsRead GetFolderName(sFile) & sIncluded, sRoot, Header, True, Seen
					ElseIf FileExists(sRoot & sIncluded) Then
						IncludeHintsRead sRoot & sIncluded, sRoot, Header, True, Seen
					End If
				End If
			End If
		End Select
	Loop
End Sub

Private Sub IncludeHintsLoad
	ReDim IncludeHintsNames(65535)
	ReDim IncludeHintsFiles(65535)
	Dim As WStringList Seen
	Seen.Sorted = True
	Dim As UString sRoot, sFile
	Dim As Integer n = -1
	'The headers of FreeBASIC: the small ones first, vbcompat.bi includes them
	Dim As String sHeaders = "string.bi,datetime.bi,file.bi,dir.bi,vbcompat.bi,fbgfx.bi,fbthread.bi,fbio.bi,fbprng.bi,fberror.bi,fblimits.bi,utf_conv.bi,|mff|,"
	#ifdef __FB_WIN32__
		sHeaders &= "windows.bi,win/commctrl.bi,win/commdlg.bi,win/shlobj.bi,win/shellapi.bi,win/shlwapi.bi,win/ole2.bi,win/mmsystem.bi,win/winsock2.bi,win/wininet.bi,win/richedit.bi,win/uxtheme.bi,win/dwmapi.bi,win/psapi.bi,win/tlhelp32.bi,win/winspool.bi,"
	#endif
	sHeaders &= "crt.bi,"
	Dim As Integer p = 1, q = InStr(sHeaders, ",")
	Do While q > 0
		Dim As String sHeader = Mid(sHeaders, p, q - p)
		p = q + 1
		q = InStr(p, sHeaders, ",")
		If sHeader = "|mff|" Then
			Dim As UString sFolder = GetFullPath(*MFFPath) & Slash & "mff" & Slash
			Dim As WStringList Files
			Dim As UString f = Dir(sFolder & "*.bi")
			Do While f <> ""
				Files.Add f
				f = Dir()
			Loop
			For i As Integer = 0 To Files.Count - 1
				n += 1
				ReDim Preserve IncludeHintsHeaders(n)
				IncludeHintsHeaders(n) = "mff/" & Files.Item(i)
				IncludeHintsRead sFolder & Files.Item(i), sFolder, n, False, Seen
			Next
		Else
			sFile = ResolvePath(GetOSPath(sHeader))
			If Not FileExists(sFile) Then Continue Do
			n += 1
			ReDim Preserve IncludeHintsHeaders(n)
			IncludeHintsHeaders(n) = sHeader
			sRoot = Left(sFile, Len(sFile) - Len(sHeader))
			IncludeHintsRead sFile, sRoot, n, True, Seen
		End If
	Loop
End Sub

'The name of the header file for #include, "" - the name is not in the known ones
Function GetNameInclude(ByRef sName As WString) As String
	Dim As String Result, sKey = LCase(sName)
	If Len(sKey) < 3 Then Return ""
	MutexLock IncludeHintsLock
	If Not IncludeHintsLoaded Then
		IncludeHintsLoad
		IncludeHintsLoaded = True
	End If
	Dim As Integer i = IncludeHintsPlace(sKey)
	If IncludeHintsNames(i) <> "" Then Result = IncludeHintsHeaders(IncludeHintsFiles(i))
	MutexUnlock IncludeHintsLock
	Return Result
End Function

'The text for the end of the message about the name: ". Add: #include once "vbcompat.bi"", "" - the header is not known
Function GetIncludeHint(ByRef sName As WString) As UString
	Dim As String sHeader = GetNameInclude(sName)
	If sHeader = "" Then Return ""
	Return ". " & ML("Add") & ": #include once """ & sHeader & """"
End Function

'The same for a message of fbc: "error 42: Variable not declared, vbCrLf in '...'", "error 14: Expected identifier, found 'RECT' in '...'".
'The text can be translated, the number and the name are not
Function GetErrorIncludeHint(ByRef ErrorText As WString) As UString
	Dim As Integer p = InStr(LCase(ErrorText), "error 42")
	If p = 0 Then p = InStr(LCase(ErrorText), "error 41")
	If p = 0 Then p = InStr(LCase(ErrorText), "error 14")
	If p = 0 Then Return ""
	Dim As UString sText = ErrorText
	p = InStr(sText, " in '")
	If p > 0 Then sText = Left(sText, p - 1)
	sText = RTrim(sText, Any !"\t '")
	p = Len(sText)
	Do While p > 0
		Select Case sText[p - 1]
		Case 48 To 57, 65 To 90, 97 To 122, 95: p -= 1
		Case Else: Exit Do
		End Select
	Loop
	Return GetIncludeHint(Mid(sText, p + 1))
End Function

'Asks and adds the #include of the message to the file (the activation of a line of Problems and of Suggestions)
Sub OfferInclude(ByRef MessageText As WString, tb As TabWindow Ptr)
	Dim As Integer p = InStrRev(MessageText, ": #include once """)
	If p = 0 OrElse tb = 0 Then Exit Sub
	Dim As UString sInclude = Trim(Mid(MessageText, p + 2)), sHeader = Mid(sInclude, 15), sLine
	sHeader = LCase(Trim(sHeader, Any !"\t """))
	Dim As Integer iDepth, iAfter = -1, iFirst = -1
	Dim As Boolean bBlockEnded
	For i As Integer = 0 To tb->txtCode.LinesCount - 1
		sLine = LCase(Trim(tb->txtCode.Lines(i), Any !"\t "))
		If StartsWith(sLine, "#if") Then
			iDepth += 1
			If iAfter <> -1 Then bBlockEnded = True
		ElseIf StartsWith(sLine, "#endif") Then
			iDepth -= 1
		ElseIf StartsWith(sLine, "#include") Then
			If InStr(Replace(sLine, "\", "/"), """" & sHeader & """") > 0 Then Exit Sub 'It is added already
			'After the last line of the first #includes which are always compiled
			If iDepth = 0 AndAlso Not bBlockEnded Then iAfter = i
		ElseIf sLine <> "" Then
			If iAfter <> -1 Then bBlockEnded = True
			If iFirst = -1 AndAlso iDepth = 0 Then
				If Not (StartsWith(sLine, "'") OrElse StartsWith(sLine, "#")) Then iFirst = i
			End If
		End If
	Next
	If MsgBox(ML("Add the line to the file") & "?" & WChr(13, 10) & WChr(13, 10) & sInclude & WChr(13, 10) & tb->FileName, "Visual FB Editor", mtQuestion, btYesNo) <> mrYes Then Exit Sub
	Dim As UString sIndent
	If iAfter <> -1 Then
		sLine = tb->txtCode.Lines(iAfter)
		sIndent = Left(sLine, Len(sLine) - Len(LTrim(sLine, Any !"\t ")))
		iAfter += 1
	Else
		iAfter = IIf(iFirst = -1, 0, iFirst)
	End If
	tb->txtCode.Changing "Add include"
	tb->txtCode.InsertLine iAfter, sIndent & sInclude
	tb->txtCode.Changed "Add include"
End Sub
