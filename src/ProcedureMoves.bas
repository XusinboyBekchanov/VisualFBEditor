'#########################################################
'#  ProcedureMoves.bas                                   #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'Moves the bodies of procedures from one file to another one (#778). There is no access to the editor here: the input is the lines
'of the two files and how they include each other, the result is the new lines with the numbers of the old ones.

#include once "TypeDeclares.bas"

'A procedure that can be moved
Type MoveItem
	Caption As UString
	Kind As UString
	bFree As Boolean     'an ordinary procedure (Index - in Procs), else a member of a type (in Members)
	Index As Integer
	StartLine As Integer 'the header
	FirstLine As Integer 'with the comments above it
	EndLine As Integer
	bMove As Boolean
	bChecked As Boolean  'in the list of the dialog
End Type

Type MoveDoc
	Lines As WStringList
	Origins(Any) As Integer 'the number of the line in the file before the changes, -1 - a new line
	Codes As WStringList    'the lines without the comments
	Items(Any) As MoveItem
	ItemsCount As Integer
	Scan As TypeDeclares Ptr
	IncludeLine As Integer = -1 'the line #include that includes the other file (itself or with its own #include), -1 - no
	Declare Sub Load
	Declare Sub SetLines(NewLines As WStringList Ptr, NewOrigins() As Integer)
	Declare Sub NumberLines
	Declare Destructor
End Type

Type ProcedureMoves
	Docs(0 To 1) As MoveDoc
	FirstDoc As Integer = -1    'no file includes the other one: the file that a third file includes first; -1 - they are not connected
	IncludeText(0 To 1) As UString '#include of the other file, it is added when the files are not connected
	Declared As WStringList     'the procedures that the other files declare
	ErrorText As UString
	AddedInclude As Boolean
	AddedDeclares As Integer
	LateNames As WStringList    'the moved code uses them, but they are declared after the place where its new file is included
	Declare Constructor
	Declare Sub AddDeclared(ByRef Scan As TypeDeclares)
	Declare Function IsDeclared(ByRef Proc As TypeMember) As Boolean
	Declare Function MoveFrom(s As Integer) As Boolean
	Declare Function Build As Boolean
End Type

Destructor MoveDoc
	If Scan <> 0 Then Delete Scan
End Destructor

'Finds the procedures in Lines
Sub MoveDoc.Load
	Dim As Integer n = Lines.Count, CommentDepth, i, j, k
	Dim As Integer Kinds(n), Depths(n) 'Kinds: 0 - code, 1 - empty, 2 - only a comment
	Codes.Clear
	For i = 0 To n - 1
		Dim As UString Comment, sCode
		Depths(i) = CommentDepth
		sCode = CodeOfLine(Lines.Item(i), CommentDepth, Comment)
		Codes.Add sCode
		If Trim(sCode, Any !"\t ") = "" Then
			Kinds(i) = IIf(CBool(Comment <> "") OrElse CBool(Depths(i) > 0), 2, 1)
			Dim As UString sComment = LCase(Comment)
			If Left(sComment, 8) = "'#region" OrElse Left(sComment, 12) = "'#end region" Then Kinds(i) = 0
		End If
	Next
	If Scan <> 0 Then Delete Scan
	Scan = New TypeDeclares
	Scan->Scan @Lines, 0
	ItemsCount = 0
	Erase Items
	Dim As Integer iProc, iMember
	Do
		While iProc <= UBound(Scan->Procs) AndAlso (Scan->Procs(iProc).IsDeclare OrElse Scan->Procs(iProc).InExtern OrElse CBool(Scan->Procs(iProc).BodyEnd < 0))
			iProc += 1
		Wend
		While iMember <= UBound(Scan->Members) AndAlso (Scan->Members(iMember).IsDeclare OrElse Scan->Members(iMember).InExtern OrElse CBool(Scan->Members(iMember).BodyEnd < 0))
			iMember += 1
		Wend
		Dim As Boolean bProc = iProc <= UBound(Scan->Procs), bMember = iMember <= UBound(Scan->Members)
		If Not (bProc OrElse bMember) Then Exit Do
		If bProc AndAlso bMember Then bProc = Scan->Procs(iProc).StartLine < Scan->Members(iMember).StartLine
		Dim As TypeMember Ptr pMember = IIf(bProc, @Scan->Procs(iProc), @Scan->Members(iMember))
		If ItemsCount > UBound(Items) Then ReDim Preserve Items(ItemsCount * 2 + 63)
		With Items(ItemsCount)
			.bFree = bProc
			.Index = IIf(bProc, iProc, iMember)
			.StartLine = pMember->StartLine
			.EndLine = pMember->BodyEnd
			.Kind = pMember->Kind
			If LCase(.Kind) = "property" Then .Kind &= IIf(pMember->Tail = "", " (Set)", " (Get)")
			.Caption = Replace(pMember->SpaceText, "|", ".") & IIf(bProc, WStr(""), pMember->OwnerText & ".") & IIf(pMember->MemberName = LCase(pMember->Kind), *pMember->Kind.vptr, *pMember->MemberName.vptr)
			'The comments above. The ones at the beginning of the file are about the file
			.FirstLine = .StartLine
			j = .StartLine
			While j > 0 AndAlso Kinds(j - 1) = 2
				j -= 1
			Wend
			If j > 0 AndAlso Depths(j) = 0 Then .FirstLine = j
			.bMove = False
		End With
		ItemsCount += 1
		If bProc Then iProc += 1 Else iMember += 1
	Loop
End Sub

Sub MoveDoc.SetLines(NewLines As WStringList Ptr, NewOrigins() As Integer)
	Lines.Clear
	ReDim Origins(NewLines->Count)
	For i As Integer = 0 To NewLines->Count - 1
		Lines.Add NewLines->Item(i): Origins(i) = NewOrigins(i)
	Next
End Sub

Sub MoveDoc.NumberLines
	ReDim Origins(Lines.Count)
	For i As Integer = 0 To Lines.Count - 1
		Origins(i) = i
	Next
End Sub

Constructor ProcedureMoves
	Declared.Sorted = True
	LateNames.Sorted = True
End Constructor

Private Sub AddOnce(pNames As WStringList Ptr, ByRef s As WString)
	If Not pNames->Contains(s) Then pNames->Add s
End Sub

Sub ProcedureMoves.AddDeclared(ByRef Scan As TypeDeclares)
	For i As Integer = 0 To UBound(Scan.Procs)
		If Scan.Procs(i).IsDeclare Then AddOnce @Declared, Scan.Procs(i).Owner & ProcedureName(Scan.Procs(i))
	Next
End Sub

Function ProcedureMoves.IsDeclared(ByRef Proc As TypeMember) As Boolean
	Return Declared.Contains(Proc.Owner & ProcedureName(Proc))
End Function

'Adds the words of the line that are in Names to Used
Private Sub FindWords(ByRef sText As WString, Names As WStringList Ptr, Used As WStringList Ptr)
	Dim As Integer n = Len(sText), i = 1, iStart
	While i <= n
		If sText[i - 1] = 34 Then
			i = SkipString(sText, i)
		ElseIf IsNameChar(sText[i - 1]) Then
			iStart = i
			While i <= n AndAlso IsNameChar(sText[i - 1])
				i += 1
			Wend
			Dim As UString w = LCase(Mid(sText, iStart, i - iStart))
			If Names->Contains(w) Then AddOnce Used, w
		Else
			i += 1
		End If
	Wend
End Sub

'The names of "Dim Shared a As Integer, b(1) As String", "Common Shared As Integer a, b"
Private Sub AddSharedNames(ByRef sText As WString, Names As WStringList Ptr)
	Dim As UString s = sText, w = LCase(CutWord(s))
	If w <> "dim" AndAlso w <> "redim" AndAlso w <> "common" AndAlso w <> "static" AndAlso w <> "extern" Then Exit Sub
	If w <> "extern" AndAlso LCase(CutWord(s)) <> "shared" Then Exit Sub
	Dim As WStringList Parts
	SplitMemberParameters(s, @Parts)
	For i As Integer = 0 To Parts.Count - 1
		s = Trim(Parts.Item(i), Any !"\t ")
		Dim As UString sRest = s
		w = LCase(CutWord(sRest))
		If w = "import" OrElse w = "preserve" OrElse w = "byref" Then s = sRest: w = LCase(CutWord(sRest))
		If w = "as" Then
			'the name is the last word before the bracket or the value
			Dim As Integer iEnd = FindOutside(s, Asc("="))
			If iEnd > 0 Then s = Left(s, iEnd - 1)
			If InStr(s, "(") > 0 Then s = Left(s, InStr(s, "(") - 1)
			s = RTrim(s, Any !"\t ")
			iEnd = Len(s)
			While iEnd > 0 AndAlso IsNameChar((*s.vptr)[iEnd - 1])
				iEnd -= 1
			Wend
			w = LCase(Mid(s, iEnd + 1))
		End If
		If w <> "" Then AddOnce Names, w
	Next
End Sub

Private Function DeclareOfBody(ByRef Proc As TypeMember) As UString
	Return DeclareText(Proc.Prefix, Proc.Kind, Proc.MemberName, Proc.Attributes, Proc.HasParams, OneSpace(Proc.Params), Proc.Tail)
End Function

Private Sub OpenWrap(Text As WStringList Ptr, ByRef Conditions As WString, ByRef SpaceText As WString, ByRef sClose As UString)
	Dim As UString sOpen
	ConditionsToAdd(Conditions, "", False, sOpen, sClose)
	If SpaceText <> "" Then
		sOpen &= "Namespace " & Replace(Left(SpaceText, Len(SpaceText) - 1), "|", ".") & WChr(10)
		sClose = "End Namespace" & WChr(10) & sClose
	End If
	Dim As Integer Pos1 = InStr(sOpen, WChr(10))
	While Pos1 > 0
		Text->Add Left(sOpen, Pos1 - 1)
		sOpen = Mid(sOpen, Pos1 + 1)
		Pos1 = InStr(sOpen, WChr(10))
	Wend
End Sub

Private Sub CloseWrap(Text As WStringList Ptr, ByRef sClose As UString)
	Dim As Integer Pos1 = InStr(sClose, WChr(10))
	While Pos1 > 0
		Text->Add Left(sClose, Pos1 - 1)
		sClose = Mid(sClose, Pos1 + 1)
		Pos1 = InStr(sClose, WChr(10))
	Wend
End Sub

Private Function IsEmptyLine(ByRef sLine As WString) As Boolean
	Return Trim(sLine, Any !"\t ") = ""
End Function

'Moves the marked procedures of the file s to the other file
Function ProcedureMoves.MoveFrom(s As Integer) As Boolean
	Const AfterAll = &h7FFFFFFF
	Dim As MoveDoc Ptr pSrc = @Docs(s), pDst = @Docs(1 - s)
	Dim As TypeDeclares Ptr pScan = pSrc->Scan
	Dim As Integer i, j, k, n = pSrc->Lines.Count, iFirst = -1, iLast = -1, Place, NewInclude = -1, DstPlace
	For i = 0 To pSrc->ItemsCount - 1
		If pSrc->Items(i).bMove Then
			If iFirst < 0 Then iFirst = i
			iLast = i
		End If
	Next
	If iFirst < 0 Then Return True
	'The item of every line
	Dim As Integer ItemOf(n)
	For i = 0 To n
		ItemOf(i) = -1
	Next
	For i = 0 To pSrc->ItemsCount - 1
		For j = pSrc->Items(i).FirstLine To pSrc->Items(i).EndLine
			ItemOf(j) = i
		Next
	Next
	'Place: the line of this file where the code of the other one comes
	DstPlace = -1
	If pSrc->IncludeLine >= 0 Then
		Place = pSrc->IncludeLine
	ElseIf pDst->IncludeLine >= 0 Then
		Place = AfterAll
		'After #include of this file: the rest of the other file can call the procedures as before
		DstPlace = pDst->Scan->PlaceOf(0, pDst->IncludeLine + 1, pDst->Lines.Count, "")
		If DstPlace < 0 Then ErrorText = "place": Return False
	ElseIf FirstDoc >= 0 Then
		Place = IIf(FirstDoc = s, AfterAll, -1)
	Else
		'#include is added in the place of the first procedure, but after the other code (types, variables) up to the last one
		Place = pSrc->Items(iFirst).FirstLine
		For i = Place To pSrc->Items(iLast).EndLine
			If ItemOf(i) >= 0 OrElse IsEmptyLine(pSrc->Codes.Item(i)) Then Continue For
			Dim As UString sRest = LTrim(pSrc->Codes.Item(i), Any !"\t #"), w = LCase(CutWord(sRest))
			Select Case w
			Case "if", "ifdef", "ifndef", "else", "elseif", "elseifdef", "elseifndef", "endif", "namespace"
			Case "end": If LCase(Left(sRest, 9)) <> "namespace" Then Place = i + 1
			Case Else: Place = i + 1
			End Select
		Next
		Place = pScan->PlaceOf(0, Place, n, "")
		If Place < 0 Then ErrorText = "include": Return False
		NewInclude = Place
	End If
	If pSrc->IncludeLine >= 0 AndAlso pDst->IncludeLine >= 0 AndAlso pSrc->IncludeLine * pDst->Lines.Count < pDst->IncludeLine * n Then
		'They include each other: this file at its beginning, the other one (a header) at its end. Before that #include
		DstPlace = pDst->IncludeLine
		While DstPlace > 0 AndAlso pDst->Scan->Places(0).Item(DstPlace) <> ""
			DstPlace -= 1
		Wend
		If pDst->Scan->Places(0).Item(DstPlace) <> "" Then ErrorText = "place": Return False
		While DstPlace > 0 AndAlso IsEmptyLine(pDst->Lines.Item(DstPlace - 1))
			DstPlace -= 1
		Wend
	End If
	If DstPlace < 0 Then
		'The end of the file (before #endif of #ifndef NAME)
		DstPlace = pDst->Scan->LastPlace(0)
		If pDst->Scan->Places(0).Item(DstPlace) <> "" Then ErrorText = "place": Return False
		While DstPlace > 0 AndAlso IsEmptyLine(pDst->Lines.Item(DstPlace - 1))
			DstPlace -= 1
		Wend
	End If
	AddDeclared *pScan
	AddDeclared *pDst->Scan
	Dim As WStringList Names, Used, NewDeclares
	Names.Sorted = True: Used.Sorted = True
	'The calls of the moved procedures that are now before the bodies: the declarations stay in this file
	Dim As Boolean NeedDeclare(pSrc->ItemsCount)
	For i = iFirst To iLast
		With pSrc->Items(i)
			If .bMove AndAlso .bFree AndAlso CBool(LCase(.Kind) <> "operator") AndAlso CBool(.StartLine < Place) AndAlso Not IsDeclared(pScan->Procs(.Index)) Then AddOnce @Names, ProcedureName(pScan->Procs(.Index))
		End With
	Next
	If Names.Count > 0 Then
		'The other file comes after them and gets the bodies at its end: its own code calls them before that
		If pSrc->IncludeLine >= 0 OrElse pDst->IncludeLine < 0 Then
			For i = 0 To DstPlace - 1
				FindWords pDst->Codes.Item(i), @Names, @Used
			Next
		End If
		'From the end: Used has the names that are used after the line
		For i = IIf(Place < n, Place, n) - 1 To 0 Step -1
			k = ItemOf(i)
			If k >= 0 AndAlso pSrc->Items(k).bMove Then
				If i = pSrc->Items(k).StartLine AndAlso pSrc->Items(k).bFree Then NeedDeclare(k) = Used.Contains(ProcedureName(pScan->Procs(pSrc->Items(k).Index)))
			Else
				FindWords pSrc->Codes.Item(i), @Names, @Used
			End If
		Next
		For i = iFirst To iLast
			If NeedDeclare(i) Then If IsDeclared(pScan->Procs(pSrc->Items(i).Index)) Then NeedDeclare(i) = False
		Next
	End If
	'What the moved code uses from the lines after the place
	Names.Clear: Used.Clear
	Dim As WStringList Late
	Late.Sorted = True
	If Place < n Then
		For i = 0 To UBound(pScan->Headers)
			With pScan->Headers(i)
				If CBool(.LineAfter - 1 >= Place) AndAlso CBool(.HeaderName <> "") AndAlso CBool(Left(.HeaderName, 1) <> "#") Then AddOnce @Late, .HeaderName
			End With
		Next
		For i = IIf(Place < 0, 0, Place) To n - 1
			If ItemOf(i) < 0 Then AddSharedNames pSrc->Codes.Item(i), @Late
		Next
		For i = 0 To UBound(pScan->Procs)
			With pScan->Procs(i)
				If .StartLine < Place OrElse LCase(.Kind) = "operator" Then Continue For
				If .IsDeclare Then
					AddOnce @Late, ProcedureName(pScan->Procs(i))
				ElseIf Not IsDeclared(pScan->Procs(i)) Then
					AddOnce @Names, ProcedureName(pScan->Procs(i))
				End If
			End With
		Next
	End If
	'The declarations of the moved procedures after the place: the compiler does not accept them after the bodies
	Dim As Boolean bDelete(n)
	For i = 0 To UBound(pScan->Procs)
		If Not pScan->Procs(i).IsDeclare OrElse pScan->Procs(i).StartLine < Place Then Continue For
		For j = iFirst To iLast
			If Not pSrc->Items(j).bMove OrElse Not pSrc->Items(j).bFree Then Continue For
			Dim As TypeMember Ptr pBody = @pScan->Procs(pSrc->Items(j).Index)
			If pBody->Owner <> pScan->Procs(i).Owner OrElse ProcedureName(*pBody) <> ProcedureName(pScan->Procs(i)) OrElse LCase(pBody->Kind) <> LCase(pScan->Procs(i).Kind) Then Continue For
			If Not SameSignature(*pBody, pScan->Procs(i)) Then Continue For
			If Left(pScan->Procs(i).Comment, 1) = ":" Then Exit For
			For k = pScan->Procs(i).StartLine To pScan->Procs(i).EndLine
				bDelete(k) = True
			Next
			If Late.Contains(ProcedureName(*pBody)) Then Late.Remove Late.IndexOf(ProcedureName(*pBody))
			Exit For
		Next
	Next
	Dim As WStringList UsedLate
	UsedLate.Sorted = True
	For i = iFirst To iLast
		If Not pSrc->Items(i).bMove Then Continue For
		For j = pSrc->Items(i).StartLine To pSrc->Items(i).EndLine
			If Names.Count > 0 Then FindWords pSrc->Codes.Item(j), @Names, @Used
			If Late.Count > 0 Then FindWords pSrc->Codes.Item(j), @Late, @UsedLate
		Next
	Next
	'The declarations of the procedures that stay in this file, before the moved code
	Dim As UString sClose, sKey
	Dim As Integer nDeclares
	For i = 0 To UBound(pScan->Procs)
		With pScan->Procs(i)
			If .IsDeclare OrElse CBool(.StartLine < Place) OrElse Not Used.Contains(ProcedureName(pScan->Procs(i))) Then Continue For
			If ItemOf(.StartLine) >= 0 AndAlso pSrc->Items(ItemOf(.StartLine)).bMove Then Continue For
			If CBool(.Conditions <> "") OrElse .InExtern Then AddOnce @UsedLate, ProcedureName(pScan->Procs(i)): Continue For
			OpenWrap @NewDeclares, "", .SpaceText, sClose
			NewDeclares.Add IIf(.SpaceText = "", "", !"\t") & DeclareOfBody(pScan->Procs(i))
			CloseWrap @NewDeclares, sClose
			nDeclares += 1
			'the types of its parameters
			If Late.Count > 0 Then FindWords DeclareOfBody(pScan->Procs(i)), @Late, @UsedLate
		End With
	Next
	For i = 0 To UsedLate.Count - 1
		AddOnce @LateNames, UsedLate.Item(i)
	Next
	'The moved text
	Dim As WStringList Text
	If DstPlace > 0 AndAlso Not IsEmptyLine(pDst->Lines.Item(DstPlace - 1)) Then Text.Add ""
	For i = 0 To NewDeclares.Count - 1
		Text.Add NewDeclares.Item(i)
	Next
	Dim As Boolean bText = NewDeclares.Count > 0
	sKey = "": sClose = ""
	For i = iFirst To iLast
		If Not pSrc->Items(i).bMove Then Continue For
		Dim As TypeMember Ptr pBody = IIf(pSrc->Items(i).bFree, @pScan->Procs(pSrc->Items(i).Index), @pScan->Members(pSrc->Items(i).Index))
		Dim As UString sNewKey = pBody->Conditions & WChr(3) & pBody->SpaceText
		Dim As Boolean bOpen = CBool(sNewKey <> sKey) OrElse Not bText
		If bOpen Then CloseWrap @Text, sClose
		If bText Then Text.Add ""
		If bOpen Then OpenWrap @Text, pBody->Conditions, pBody->SpaceText, sClose
		sKey = sNewKey
		For j = pSrc->Items(i).FirstLine To pSrc->Items(i).EndLine
			Text.Add pSrc->Lines.Item(j)
		Next
		bText = True
	Next
	CloseWrap @Text, sClose
	If DstPlace < pDst->Lines.Count AndAlso Not IsEmptyLine(pDst->Lines.Item(DstPlace)) Then Text.Add ""
	'The new lines of this file
	Dim As WStringList NewLines
	Dim As Integer NewOrigins(n + pSrc->ItemsCount + 1), nNew, NewIncludeLine = -1
	Dim As Boolean bCut
	i = 0
	While i <= n
		If i = NewInclude Then
			NewLines.Add IncludeText(s): NewOrigins(nNew) = -1: NewIncludeLine = nNew: nNew += 1
			bCut = False
		End If
		If i = n Then Exit While
		k = ItemOf(i)
		If k >= 0 AndAlso pSrc->Items(k).bMove Then
			bCut = True
			If NeedDeclare(k) Then
				NewLines.Add DeclareOfBody(pScan->Procs(pSrc->Items(k).Index)): NewOrigins(nNew) = -1: nNew += 1
				nDeclares += 1
				bCut = False
			End If
			i = pSrc->Items(k).EndLine + 1
			Continue While
		End If
		If bDelete(i) Then i += 1: Continue While
		'One empty line instead of the two around the moved procedure
		If bCut AndAlso IsEmptyLine(pSrc->Lines.Item(i)) Then
			Dim As Boolean bEmpty = nNew = 0
			If Not bEmpty Then bEmpty = IsEmptyLine(NewLines.Item(nNew - 1))
			If bEmpty Then i += 1: Continue While
		End If
		bCut = False
		If i = pSrc->IncludeLine Then NewIncludeLine = nNew
		NewLines.Add pSrc->Lines.Item(i): NewOrigins(nNew) = pSrc->Origins(i): nNew += 1
		i += 1
	Wend
	pSrc->SetLines @NewLines, NewOrigins()
	pSrc->IncludeLine = NewIncludeLine
	If NewInclude >= 0 Then AddedInclude = True
	AddedDeclares += nDeclares
	'The new lines of the other file
	Dim As Integer m = pDst->Lines.Count
	ReDim NewOrigins(m + Text.Count)
	NewLines.Clear: nNew = 0
	For i = 0 To m
		If i = DstPlace Then
			For j = 0 To Text.Count - 1
				NewLines.Add Text.Item(j): NewOrigins(nNew) = -1: nNew += 1
			Next
		End If
		If i < m Then NewLines.Add pDst->Lines.Item(i): NewOrigins(nNew) = pDst->Origins(i): nNew += 1
	Next
	'The marks of the procedures of the other file, which move back to this one
	Dim As Integer nBefore, nMoved, nOld = pDst->ItemsCount
	Dim As Boolean bMarks(nOld)
	For i = 0 To nOld - 1
		bMarks(i) = pDst->Items(i).bMove
		If pDst->Items(i).StartLine < DstPlace Then nBefore += 1
	Next
	For i = iFirst To iLast
		If pSrc->Items(i).bMove Then nMoved += 1
	Next
	If pDst->IncludeLine >= DstPlace Then pDst->IncludeLine += Text.Count
	pDst->SetLines @NewLines, NewOrigins()
	Dim As Integer nLeft = pSrc->ItemsCount - nMoved
	pSrc->Load
	pDst->Load
	If pDst->ItemsCount <> nOld + nMoved OrElse pSrc->ItemsCount <> nLeft Then ErrorText = "count": Return False
	For i = 0 To nOld - 1
		pDst->Items(IIf(i < nBefore, i, i + nMoved)).bMove = bMarks(i)
	Next
	Return True
End Function

'Moves the marked procedures of both files. False: ErrorText
Function ProcedureMoves.Build As Boolean
	For s As Integer = 0 To 1
		Docs(s).NumberLines
	Next
	If Not MoveFrom(0) Then Return False
	Return MoveFrom(1)
End Function
