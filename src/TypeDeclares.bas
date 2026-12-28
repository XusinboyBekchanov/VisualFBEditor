'#########################################################
'#  TypeDeclares.bas                                     #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'The declarations of the members of types (#777): the bodies "Sub MyType.Name(...)" are compared with the lines "Declare"
'in "Type MyType". There is no access to the editor here: the input is the lines, the result is the list of the edits.

#include once "mff/UString.bi"
#include once "mff/WStringList.bi"

'A procedure of a type: its header (the body) or its declaration
Type TypeMember
	IsDeclare As Boolean
	Doc As Integer
	StartLine As Integer
	EndLine As Integer
	Prefix As UString     'the words before the kind: " static virtual"
	Kind As UString       'Sub, Function, Property, Operator, Constructor, Destructor as in the code
	Owner As UString      'the name of the type (of a body), with the namespace
	MemberName As UString
	Attributes As UString 'between the name and the parameters: cdecl, Alias "a", Overload
	Params As UString     'without the brackets
	HasParams As Boolean
	Tail As UString       'the result: As Integer, ByRef As String
	Indent As UString
	Comment As UString
	Conditions As UString 'the open #if: "id" Chr(2) "lines" Chr(1) ...
	TypeIndex As Integer = -1
	Matched As Boolean
End Type

Type TypeOfMembers
	Doc As Integer
	TypeName As UString
	FullName As UString
	StartLine As Integer
	EndLine As Integer = -1
	Indent As UString
	Conditions As UString
	InsertLine As Integer = -1 'after the last declaration of the public members, or the end of the public members
	InsertAfterDeclare As Boolean
End Type

Type TypeDeclareEdit
	Doc As Integer
	StartLine As Integer
	LinesCount As Integer      'the replaced lines, 0 - the text is inserted before StartLine
	Text As UString            'lines separated by Chr(10)
	TypeName As UString
	Declaration As UString     'for the question
End Type

Private Function IsNameChar(c As Integer) As Boolean
	Return (c >= Asc("a") AndAlso c <= Asc("z")) OrElse (c >= Asc("A") AndAlso c <= Asc("Z")) OrElse (c >= Asc("0") AndAlso c <= Asc("9")) OrElse c = Asc("_")
End Function

'The position after the string that begins at Pos1 (Pos1 is the position of the quote)
Private Function SkipString(ByRef s As WString, Pos1 As Integer) As Integer
	Dim As Integer n = Len(s), i = Pos1 + 1
	Dim As Boolean bEscape = Pos1 > 1 AndAlso s[Pos1 - 2] = Asc("!")
	While i <= n
		If bEscape AndAlso s[i - 1] = Asc("\") Then
			i += 2
		ElseIf s[i - 1] = 34 Then
			If i < n AndAlso s[i] = 34 Then i += 2 Else Return i + 1
		Else
			i += 1
		End If
	Wend
	Return n + 1
End Function

'The code of the line without the comments. CommentDepth - the open /' of the lines before
Private Function CodeOfLine(ByRef sLine As WString, ByRef CommentDepth As Integer, ByRef Comment As UString) As UString
	Dim As Integer n = Len(sLine), i = 1, iStart = 1
	Dim As UString Result
	While i <= n
		If CommentDepth > 0 Then
			If sLine[i - 1] = Asc("'") AndAlso i < n AndAlso sLine[i] = Asc("/") Then
				CommentDepth -= 1: i += 2
				If CommentDepth = 0 Then Comment &= Mid(sLine, iStart, i - iStart): iStart = i: Result &= " "
			ElseIf sLine[i - 1] = Asc("/") AndAlso i < n AndAlso sLine[i] = Asc("'") Then
				CommentDepth += 1: i += 2
			Else
				i += 1
			End If
		ElseIf sLine[i - 1] = 34 Then
			i = SkipString(sLine, i)
		ElseIf sLine[i - 1] = Asc("/") AndAlso i < n AndAlso sLine[i] = Asc("'") Then
			Result &= Mid(sLine, iStart, i - iStart)
			iStart = i: CommentDepth = 1: i += 2
		ElseIf sLine[i - 1] = Asc("'") Then
			Result &= Mid(sLine, iStart, i - iStart)
			Comment &= Mid(sLine, i)
			Return Result
		Else
			i += 1
		End If
	Wend
	If CommentDepth > 0 Then Comment &= Mid(sLine, iStart) Else Result &= Mid(sLine, iStart)
	Return Result
End Function

'The position of the character outside of strings and brackets, 0 - no
Private Function FindOutside(ByRef s As WString, c As Integer, iStart As Integer = 1) As Integer
	Dim As Integer n = Len(s), i = iStart, Depth
	While i <= n
		Dim As Integer ch = s[i - 1]
		If ch = 34 Then i = SkipString(s, i): Continue While
		If Depth = 0 AndAlso ch = c Then Return i
		If ch = Asc("(") OrElse ch = Asc("[") OrElse ch = Asc("{") Then
			Depth += 1
		ElseIf ch = Asc(")") OrElse ch = Asc("]") OrElse ch = Asc("}") Then
			Depth -= 1
			If Depth = 0 AndAlso ch = c Then Return i
		End If
		i += 1
	Wend
	Return 0
End Function

'Cuts the first word (letters, digits, _)
Private Function CutWord(ByRef s As UString) As UString
	Dim As UString t = LTrim(s, Any !"\t ")
	Dim As Integer i, n = Len(t)
	While i < n AndAlso IsNameChar((*t.vptr)[i])
		i += 1
	Wend
	Dim As UString Result = Left(t, i)
	s = LTrim(Mid(t, i + 1), Any !"\t ")
	Return Result
End Function

'One space instead of the spaces and the tabs outside of the strings
Private Function OneSpace(ByRef s As WString) As UString
	Dim As Integer n = Len(s), i = 1
	Dim As UString Result
	Dim As Boolean bSpace
	While i <= n
		If s[i - 1] = 32 OrElse s[i - 1] = 9 Then
			bSpace = True: i += 1
		Else
			If bSpace AndAlso Len(Result) > 0 Then Result &= " "
			bSpace = False
			If s[i - 1] = 34 Then
				Dim As Integer iEnd = SkipString(s, i)
				Result &= Mid(s, i, iEnd - i): i = iEnd
			Else
				Dim As Integer iEnd = i
				While iEnd <= n AndAlso s[iEnd - 1] <> 32 AndAlso s[iEnd - 1] <> 9 AndAlso s[iEnd - 1] <> 34
					iEnd += 1
				Wend
				Result &= Mid(s, i, iEnd - i): i = iEnd
			End If
		End If
	Wend
	Return Result
End Function

'Reads a header of a procedure: [words] Sub|Function|... name [attributes] [(parameters)] [result]. False - it is not a header
Private Function ParseTypeMember(ByRef sStatement As WString, ByRef Member As TypeMember) As Boolean
	Dim As UString s = Trim(sStatement, Any !"\t "), w
	Do
		w = CutWord(s)
		Select Case LCase(w)
		Case "declare": If Not Member.IsDeclare Then Return False
		Case "private", "public", "protected", "export"
		Case "static", "virtual", "abstract", "const": Member.Prefix &= " " & w
		Case "sub", "function", "property", "operator", "constructor", "destructor": Member.Kind = w: Exit Do
		Case Else: Return False
		End Select
	Loop
	'"Function = 1", "Property = 1", "Constructor(1)" (a call of an other constructor), "Operator" of a pointer
	If s = "" Then
		If CBool(Member.IsDeclare = False) OrElse CBool(LCase(Member.Kind) <> "constructor" AndAlso LCase(Member.Kind) <> "destructor") Then Return False
	ElseIf Left(s, 1) = "=" Then
		Return False
	End If
	Dim As String sKind = LCase(Member.Kind)
	Dim As Integer i
	If sKind = "constructor" OrElse sKind = "destructor" Then
		Member.MemberName = sKind
		If Not Member.IsDeclare Then
			If Left(s, 1) = "(" Then Return False
			Do
				Member.Owner &= CutWord(s)
				If Left(s, 1) <> "." Then Exit Do
				Member.Owner &= ".": s = Mid(s, 2)
			Loop
			If Member.Owner = "" Then Return False
		End If
	Else
		'The names before the last point are the owner
		Do
			Dim As UString sRest = s
			w = CutWord(sRest)
			If w = "" OrElse Left(sRest, 1) <> "." Then Exit Do
			If Member.IsDeclare Then Return False
			Member.Owner &= IIf(Member.Owner = "", "", ".") & w
			s = LTrim(Mid(sRest, 2), Any !"\t ")
		Loop
		If sKind = "operator" Then
			w = s: w = CutWord(w)
			If w = "" Then
				While i < Len(s) AndAlso (*s.vptr)[i] <> Asc("(") AndAlso (*s.vptr)[i] <> 32 AndAlso (*s.vptr)[i] <> 9
					i += 1
				Wend
				Member.MemberName = Left(s, i): s = LTrim(Mid(s, i + 1), Any !"\t ")
			Else
				Member.MemberName = CutWord(s)
				If Left(s, 2) = "[]" Then Member.MemberName &= "[]": s = LTrim(Mid(s, 3), Any !"\t ")
			End If
		Else
			Member.MemberName = CutWord(s)
			'the suffix of the type of a function: Name$
			If Len(s) > 0 AndAlso InStr("$%&!#", Left(s, 1)) > 0 Then Member.MemberName &= Left(s, 1): s = LTrim(Mid(s, 2), Any !"\t ")
		End If
		If Member.MemberName = "" Then Return False
		If Not Member.IsDeclare AndAlso Member.Owner = "" Then Return False
	End If
	'The attributes up to the bracket or the result
	i = 1
	While i <= Len(s)
		Dim As Integer c = (*s.vptr)[i - 1]
		If c = 34 Then
			i = SkipString(s, i)
		ElseIf c = Asc("(") Then
			Dim As Integer iEnd = FindOutside(s, Asc(")"), i)
			If iEnd = 0 Then Return False
			Member.HasParams = True
			Member.Params = Trim(Mid(s, i + 1, iEnd - i - 1), Any !"\t ")
			Member.Attributes = Trim(Left(s, i - 1), Any !"\t ")
			Member.Tail = Trim(Mid(s, iEnd + 1), Any !"\t ")
			Exit While
		ElseIf IsNameChar(c) Then
			Dim As UString sRest = Mid(s, i)
			w = CutWord(sRest)
			If LCase(w) = "as" OrElse LCase(w) = "byref" Then
				Member.Attributes = Trim(Left(s, i - 1), Any !"\t ")
				Member.Tail = Mid(s, i)
				Exit While
			End If
			i += Len(w)
		Else
			i += 1
		End If
	Wend
	If Member.HasParams = False AndAlso Member.Tail = "" Then Member.Attributes = s
	'The words after the result are only for the body (Static, Export) or only for the declaration (Override)
	Dim As UString sWords = IIf(Member.HasParams OrElse Member.Tail <> "", Member.Tail, Member.Attributes)
	Do
		i = Len(sWords)
		While i > 0 AndAlso IsNameChar((*sWords.vptr)[i - 1])
			i -= 1
		Wend
		Select Case LCase(Mid(sWords, i + 1))
		Case "static", "export", "override", "__export__": sWords = RTrim(Left(sWords, i), Any !"\t ")
		Case Else: Exit Do
		End Select
	Loop
	If Member.HasParams OrElse Member.Tail <> "" Then Member.Tail = sWords Else Member.Attributes = sWords
	Return True
End Function

'Splits a parameter: ByRef a As Integer = 1
Private Sub ParseParameter(ByRef sParam As WString, ByRef Mode As UString, ByRef sName As UString, ByRef sType As UString, ByRef sDefault As UString)
	Dim As UString s = Trim(sParam, Any !"\t "), w, sRest
	Mode = "": sName = "": sType = "": sDefault = ""
	Dim As Integer Pos1 = FindOutside(s, Asc("="))
	If Pos1 > 0 Then
		sDefault = Trim(Mid(s, Pos1 + 1), Any !"\t ")
		s = RTrim(Left(s, Pos1 - 1), Any !"\t ")
	End If
	sRest = s: w = LCase(CutWord(sRest))
	If w = "byref" OrElse w = "byval" Then Mode = w: s = sRest: w = LCase(CutWord(sRest))
	If w <> "as" Then
		sName = w
		s = sRest
		If Left(s, 1) = "(" Then sType = "()": s = LTrim(Mid(s, FindOutside(s, Asc(")")) + 1), Any !"\t ")
		sRest = s: w = LCase(CutWord(sRest))
	End If
	If w = "as" Then s = sRest
	'The type: without the namespaces, in lower case, one space between the words
	s = LCase(OneSpace(s))
	Dim As UString Result
	Dim As Integer i = 1
	While i <= Len(s)
		Dim As Integer c = (*s.vptr)[i - 1]
		If CBool(c = Asc(".")) AndAlso CBool(i < Len(s)) AndAlso IsNameChar((*s.vptr)[i]) Then
			Dim As Integer j = Len(Result)
			While j > 0 AndAlso IsNameChar((*Result.vptr)[j - 1])
				j -= 1
			Wend
			Result = Left(Result, j)
		Else
			Result &= WChr(c)
		End If
		i += 1
	Wend
	If Result = "pointer" OrElse Right(Result, 8) = " pointer" Then Result = Left(Result, Len(Result) - 7) & "ptr"
	sType &= Result
End Sub

'"Type A As B" of the scanned files: a declaration can have an other name of the type of the body (PTreeNode = TreeNode Ptr)
Dim Shared As WStringList TypeAliasNames, TypeAliasTypes

Private Function ResolveTypeAlias(ByRef sType As WString) As UString
	Dim As UString s = sType, Result, w
	For Pass As Integer = 1 To 5
		Dim As Boolean bChanged
		Dim As Integer i = 1, iStart
		Result = ""
		While i <= Len(s)
			If IsNameChar((*s.vptr)[i - 1]) Then
				iStart = i
				While i <= Len(s) AndAlso IsNameChar((*s.vptr)[i - 1])
					i += 1
				Wend
				w = Mid(s, iStart, i - iStart)
				Dim As Integer Idx = TypeAliasNames.IndexOf(w)
				If Idx > -1 Then w = TypeAliasTypes.Item(Idx): bChanged = True
				Result &= w
			Else
				Result &= Mid(s, i, 1)
				i += 1
			End If
		Wend
		s = Result
		If Not bChanged Then Exit For
	Next
	Return s
End Function

Private Function SameType(ByRef a As WString, ByRef b As WString) As Boolean
	If a = b Then Return True
	Dim As UString sa = ResolveTypeAlias(a), sb = ResolveTypeAlias(b)
	If sa = sb Then Return True
	'An alias of an other file: PControl is Control Ptr
	If Right(sb, 4) = " ptr" AndAlso InStr(sa, " ") = 0 AndAlso InStr(sa, Left(sb, Len(sb) - 4)) > 0 Then Return True
	If Right(sa, 4) = " ptr" AndAlso InStr(sb, " ") = 0 AndAlso InStr(sb, Left(sa, Len(sa) - 4)) > 0 Then Return True
	Return False
End Function

Private Sub SplitMemberParameters(ByRef sParams As WString, Result As WStringList Ptr)
	Dim As UString s = sParams
	If Trim(s, Any !"\t ") = "" Then Exit Sub
	Dim As Integer iStart = 1, Pos1
	Do
		Pos1 = FindOutside(s, Asc(","), iStart)
		If Pos1 = 0 Then Result->Add Mid(s, iStart): Exit Do
		Result->Add Mid(s, iStart, Pos1 - iStart)
		iStart = Pos1 + 1
	Loop
End Sub

'The same parameters and result (the names of the parameters and the default values can differ)
Private Function SameSignature(ByRef a As TypeMember, ByRef b As TypeMember) As Boolean
	Dim As WStringList pa, pb
	Dim As UString ModeA, NameA, TypeA, DefA, ModeB, NameB, TypeB, DefB
	SplitMemberParameters(a.Params, @pa)
	SplitMemberParameters(b.Params, @pb)
	If pa.Count <> pb.Count Then Return False
	For i As Integer = 0 To pa.Count - 1
		ParseParameter(pa.Item(i), ModeA, NameA, TypeA, DefA)
		ParseParameter(pb.Item(i), ModeB, NameB, TypeB, DefB)
		If Not SameType(TypeA, TypeB) Then Return False
		If ModeA <> "" AndAlso ModeB <> "" AndAlso ModeA <> ModeB Then Return False
	Next
	If (LCase(a.Kind) = "sub") <> (LCase(b.Kind) = "sub") Then Return False
	ParseParameter(a.Tail, ModeA, NameA, TypeA, DefA)
	ParseParameter(b.Tail, ModeB, NameB, TypeB, DefB)
	Return CBool(ModeA = ModeB) AndAlso SameType(TypeA, TypeB)
End Function

'The words that the declaration needs too (the compiler does not accept "Static Sub T.a" without "Declare Static Sub a")
Private Function MissingPrefix(ByRef Body As TypeMember, ByRef Decl As TypeMember) As UString
	Dim As UString s = Body.Prefix, Result, w
	Do
		w = CutWord(s)
		If w = "" Then Exit Do
		'Abstract contains Virtual
		If InStr(LCase(Decl.Prefix) & " ", " " & LCase(w) & " ") = 0 AndAlso Not (LCase(w) = "virtual" AndAlso InStr(LCase(Decl.Prefix) & " ", " abstract ") > 0) Then Result &= " " & w
	Loop
	Return Result
End Function

Private Function DeclareText(ByRef Prefix As WString, ByRef Kind As WString, ByRef MemberName As WString, ByRef Attributes As WString, HasParams As Boolean, ByRef Params As WString, ByRef Tail As WString) As UString
	Dim As UString Result = "Declare" & Prefix & " " & Kind
	If LCase(Kind) <> "constructor" AndAlso LCase(Kind) <> "destructor" Then Result &= " " & MemberName
	If Attributes <> "" Then Result &= " " & Attributes & IIf(HasParams, " ", "")
	If HasParams Then Result &= "(" & Params & ")"
	If Tail <> "" Then Result &= " " & Tail
	Return Result
End Function

'The parameters of the body; a parameter that is not changed stays as it is in the declaration (the default value, the name of the type)
Private Function MergeParameters(ByRef Body As TypeMember, ByRef Decl As TypeMember) As UString
	Dim As WStringList pa, pb
	Dim As UString ModeA, NameA, TypeA, DefA, ModeB, NameB, TypeB, DefB, Result, sParam
	SplitMemberParameters(Body.Params, @pa)
	SplitMemberParameters(Decl.Params, @pb)
	For i As Integer = 0 To pa.Count - 1
		sParam = Trim(pa.Item(i), Any !"\t ")
		ParseParameter(pa.Item(i), ModeA, NameA, TypeA, DefA)
		For j As Integer = 0 To pb.Count - 1
			ParseParameter(pb.Item(j), ModeB, NameB, TypeB, DefB)
			If CBool(NameA <> "") AndAlso CBool(NameA = NameB) AndAlso SameType(TypeA, TypeB) Then
				If ModeA = ModeB Then
					sParam = Trim(pb.Item(j), Any !"\t ")
				ElseIf DefA = "" AndAlso DefB <> "" Then
					sParam &= " = " & DefB
				End If
				Exit For
			End If
		Next
		Result &= IIf(i > 0, ", ", "") & sParam
	Next
	Return Result
End Function

'The result of the body, or as it is in the declaration if it is the same
Private Function MergeTail(ByRef Body As TypeMember, ByRef Decl As TypeMember) As UString
	Dim As UString ModeA, NameA, TypeA, DefA, ModeB, NameB, TypeB, DefB
	ParseParameter(Body.Tail, ModeA, NameA, TypeA, DefA)
	ParseParameter(Decl.Tail, ModeB, NameB, TypeB, DefB)
	If CBool(ModeA = ModeB) AndAlso SameType(TypeA, TypeB) Then Return Decl.Tail Else Return Body.Tail
End Function

'The lines of #if of the body that are not open at the type
Private Sub ConditionsToAdd(ByRef BodyConditions As WString, ByRef TypeConditions As WString, bSameDoc As Boolean, ByRef sOpen As UString, ByRef sClose As UString)
	Dim As UString s = BodyConditions, t = IIf(bSameDoc, TypeConditions, ""), a, b
	Dim As Integer Pos1
	sOpen = "": sClose = ""
	Do While s <> ""
		Pos1 = InStr(s, WChr(1)): a = Left(s, Pos1): s = Mid(s, Pos1 + 1)
		Pos1 = InStr(t, WChr(1)): b = Left(t, Pos1): t = Mid(t, Pos1 + 1)
		If a <> b Then
			t = ""
			sOpen &= Mid(a, InStr(a, WChr(2)) + 1, Len(a) - InStr(a, WChr(2)) - 1) & WChr(10)
			sClose &= "#endif" & WChr(10)
		End If
	Loop
End Sub

Type TypeDeclares
	Members(Any) As TypeMember
	Types(Any) As TypeOfMembers
	Edits(Any) As TypeDeclareEdit
	SkippedCount As Integer 'the bodies whose type was not found (or found more than once)
	Declare Sub Scan(Lines As WStringList Ptr, Doc As Integer)
	Declare Sub Compare
	Declare Sub AddEdit(Doc As Integer, StartLine As Integer, LinesCount As Integer, ByRef Text As WString, ByRef sTypeName As WString, ByRef Declaration As WString)
	Declare Function FindType(ByRef Owner As WString) As Integer
End Type

'Finds the types with their declarations and the bodies of the members in the lines of a file
Sub TypeDeclares.Scan(Lines As WStringList Ptr, Doc As Integer)
	Dim As Integer CommentDepth, iType = -1, InnerDepth, CondCount, iCond, i, iNext
	Dim As UString Namespaces, Comment
	Dim As UString CondId(Any), CondLines(Any), Conditions
	Dim As Integer CondType(Any), CondDepth(Any) 'the open type at #if: the other branch begins with it again
	Dim As Boolean bMacro, bPublic
	If Doc = 0 Then TypeAliasNames.Clear: TypeAliasTypes.Clear
	While i < Lines->Count
		iNext = i + 1
		Comment = ""
		Dim As UString sStatement = Trim(CodeOfLine(Lines->Item(i), CommentDepth, Comment), Any !"\t "), sRest = sStatement, w
		If sStatement = "" Then i = iNext: Continue While
		If Left(sStatement, 1) = "#" Then
			sRest = Mid(sStatement, 2)
			w = LCase(CutWord(sRest))
			If bMacro Then
				If w = "endmacro" Then bMacro = False
			Else
				Dim As Boolean bCond = True
				Select Case w
				Case "macro": bMacro = True: bCond = False
				Case "if", "ifdef", "ifndef"
					CondCount += 1
					ReDim Preserve CondId(CondCount), CondLines(CondCount), CondType(CondCount), CondDepth(CondCount)
					CondType(CondCount) = iType
					CondDepth(CondCount) = InnerDepth
					CondId(CondCount) = Str(Doc) & "." & Str(i)
					CondLines(CondCount) = sStatement
					'#ifndef NAME, #define NAME: the file is included once, it is not a condition of the code
					If w = "ifndef" AndAlso i + 1 < Lines->Count Then
						Dim As UString sDefine = LTrim(Lines->Item(i + 1), Any !"\t ")
						If LCase(Left(sDefine, 7)) = "#define" Then
							sDefine = Mid(sDefine, 8)
							If LCase(CutWord(sDefine)) = LCase(CutWord(sRest)) Then CondLines(CondCount) = ""
						End If
					End If
				Case "else", "elseif", "elseifdef", "elseifndef"
					If CondCount > 0 Then
						CondId(CondCount) &= "," & Str(i)
						CondLines(CondCount) &= WChr(10) & sStatement
						'"Type A Extends B" in each branch with one "End Type": the last one is the type
						If iType >= 0 AndAlso iType <> CondType(CondCount) Then Types(iType).FullName = ""
						iType = CondType(CondCount)
						InnerDepth = CondDepth(CondCount)
					End If
				Case "endif": If CondCount > 0 Then CondCount -= 1
				Case Else: bCond = False
				End Select
				If bCond Then
					Conditions = ""
					For iCond = 1 To CondCount
						If CondLines(iCond) <> "" Then Conditions &= CondId(iCond) & WChr(2) & CondLines(iCond) & WChr(1)
					Next
					'The line "Type" is in #if, its members are after #endif
					If w = "endif" AndAlso iType >= 0 AndAlso iType <> CondType(CondCount + 1) Then Types(iType).Conditions = Conditions
				End If
			End If
			i = iNext: Continue While
		End If
		If bMacro Then i = iNext: Continue While
		w = LCase(CutWord(sRest))
		If w = "private" OrElse w = "public" Then
			'"Private Type"
			Dim As UString sNext = sRest
			Select Case LCase(CutWord(sNext))
			Case "type", "union", "class", "namespace": sStatement = sRest: w = LCase(CutWord(sRest))
			End Select
		End If
		Select Case w
		Case "type", "union", "class", "end", "namespace", "public", "private", "protected", "__startofclassbody__", _
			"declare", "static", "virtual", "abstract", "const", "export", "sub", "function", "property", "operator", "constructor", "destructor"
		Case Else: i = iNext: Continue While
		End Select
		'The next lines after _
		While iNext < Lines->Count AndAlso Right(sStatement, 1) = "_" AndAlso (Len(sStatement) = 1 OrElse Not IsNameChar((*sStatement.vptr)[Len(sStatement) - 2]))
			sStatement = RTrim(Left(sStatement, Len(sStatement) - 1), Any !"\t ") & " " & Trim(CodeOfLine(Lines->Item(iNext), CommentDepth, Comment), Any !"\t ")
			iNext += 1
		Wend
		'Only the first statement of the line
		Dim As Integer PosColon = FindOutside(sStatement, Asc(":"))
		Dim As UString sOthers
		If PosColon > 0 Then sOthers = LCase(OneSpace(Mid(sStatement, PosColon + 1))): sStatement = RTrim(Left(sStatement, PosColon - 1), Any !"\t ")
		sRest = sStatement: CutWord(sRest)
		Dim As UString sLine = Lines->Item(i)
		Dim As UString sIndent = Left(sLine, Len(sLine) - Len(LTrim(sLine, Any !"\t ")))
		Dim As Boolean bEndType
		Select Case w
		Case "type", "union", "class"
			'Not "Type A As B" and the field "Type As Integer"
			Dim As UString sName = CutWord(sRest)
			While Left(sRest, 1) = "."
				sRest = Mid(sRest, 2): sName &= "." & CutWord(sRest)
			Wend
			Dim As UString sNext = sRest
			sNext = LCase(CutWord(sNext))
			If iType < 0 AndAlso sNext = "as" AndAlso sName <> "" AndAlso InStr(sRest, ",") = 0 Then
				Dim As UString Mode, sParamName, sType, sDefault
				ParseParameter(sRest, Mode, sParamName, sType, sDefault)
				If InStr(sType, "(") = 0 AndAlso InStr(" " & sType & " ", " " & LCase(sName) & " ") = 0 Then TypeAliasNames.Add LCase(sName): TypeAliasTypes.Add sType
			End If
			If LCase(sName) = "as" OrElse sNext = "as" OrElse Left(sRest, 1) = "(" OrElse Left(sRest, 1) = "=" OrElse Left(sRest, 1) = "," OrElse InStr(sOthers, "end " & w) > 0 Then
			ElseIf iType >= 0 Then
				InnerDepth += 1
			ElseIf sName <> "" Then
				iType = UBound(Types) + 1
				ReDim Preserve Types(iType)
				With Types(iType)
					.Doc = Doc
					.TypeName = sName
					.FullName = LCase(Namespaces & sName)
					.StartLine = i
					.Indent = sIndent
					.Conditions = Conditions
				End With
				InnerDepth = 0: bPublic = True
			End If
		Case "end"
			w = LCase(sRest)
			If w = "type" OrElse w = "union" OrElse w = "class" Then
				If InnerDepth > 0 Then InnerDepth -= 1 Else bEndType = iType >= 0
			ElseIf w = "namespace" Then
				Dim As Integer Pos1 = InStrRev(Namespaces, ".", Len(Namespaces) - 1)
				Namespaces = Left(Namespaces, Pos1)
			End If
		Case "__startofclassbody__"
			bEndType = iType >= 0
		Case "namespace"
			'(a namespace A.B is one item, it is closed by one End Namespace)
			If sRest <> "" AndAlso InStr(sOthers, "end namespace") = 0 Then Namespaces &= Replace(LCase(CutWord(sRest)) & sRest, ".", "|") & "."
		Case Else
			If PosColon > 0 AndAlso sRest = "" AndAlso (w = "public" OrElse w = "private" OrElse w = "protected") Then
				If iType >= 0 AndAlso InnerDepth = 0 AndAlso Conditions = Types(iType).Conditions Then
					If bPublic AndAlso CBool(w <> "public") AndAlso Not Types(iType).InsertAfterDeclare Then Types(iType).InsertLine = i
					bPublic = w = "public"
				End If
			ElseIf w = "declare" Then
				If iType >= 0 AndAlso InnerDepth = 0 Then
					Dim As TypeMember Member
					Member.IsDeclare = True
					If ParseTypeMember(sStatement, Member) Then
						Member.Doc = Doc: Member.StartLine = i: Member.EndLine = iNext - 1: Member.Indent = sIndent: Member.Comment = Comment
						Member.Conditions = Conditions: Member.TypeIndex = iType
						If sOthers <> "" Then Member.Comment = ": " & sOthers 'it is not changed
						ReDim Preserve Members(UBound(Members) + 1)
						Members(UBound(Members)) = Member
						If bPublic AndAlso Conditions = Types(iType).Conditions Then Types(iType).InsertLine = iNext: Types(iType).InsertAfterDeclare = True
					End If
				End If
			ElseIf iType < 0 Then
				Dim As TypeMember Member
				If ParseTypeMember(sStatement, Member) Then
					Member.Doc = Doc: Member.StartLine = i: Member.EndLine = iNext - 1
					Member.Owner = LCase(Member.Owner)
					Member.Conditions = Conditions
					'The namespace of the code first, then the name as it is
					If Namespaces <> "" Then Member.Indent = Namespaces
					ReDim Preserve Members(UBound(Members) + 1)
					Members(UBound(Members)) = Member
				End If
			End If
		End Select
		If bEndType Then
			Types(iType).EndLine = i
			If Types(iType).InsertLine = -1 AndAlso bPublic Then Types(iType).InsertLine = i
			iType = -1
		End If
		i = iNext
	Wend
	'A type without its end is not changed
	If iType >= 0 Then Types(iType).FullName = ""
End Sub

'The type of a body, -1 - not found, -2 - there are several
Function TypeDeclares.FindType(ByRef Owner As WString) As Integer
	Dim As Integer Result = -1
	For i As Integer = 0 To UBound(Types)
		If Types(i).FullName <> "" AndAlso Replace(Types(i).FullName, "|", ".") = Owner Then
			If Result >= 0 Then Return -2
			Result = i
		End If
	Next
	Return Result
End Function

Sub TypeDeclares.AddEdit(Doc As Integer, StartLine As Integer, LinesCount As Integer, ByRef Text As WString, ByRef sTypeName As WString, ByRef Declaration As WString)
	Dim As Integer n = UBound(Edits) + 1
	ReDim Preserve Edits(n)
	Edits(n).Doc = Doc
	Edits(n).StartLine = StartLine
	Edits(n).LinesCount = LinesCount
	Edits(n).Text = Text
	Edits(n).TypeName = sTypeName
	Edits(n).Declaration = Declaration
End Sub

'Makes the edits: a changed header changes its declaration, a new body gets a declaration
Sub TypeDeclares.Compare
	Dim As Integer i, j, k
	Erase Edits
	SkippedCount = 0
	For i = 0 To UBound(Members)
		If Members(i).IsDeclare Then Continue For
		Dim As UString ns = Replace(Members(i).Indent, "|", ".")
		k = -1
		'from the inner namespace to the outer one
		Do
			k = FindType(ns & Members(i).Owner)
			If k <> -1 OrElse ns = "" Then Exit Do
			ns = Left(ns, InStrRev(ns, ".", Len(ns) - 1))
		Loop
		'"Using" of the namespace of the type: the only type with this name
		If k = -1 Then
			For j = 0 To UBound(Types)
				If Types(j).FullName <> "" AndAlso Right("." & Replace(Types(j).FullName, "|", "."), Len(Members(i).Owner) + 1) = "." & Members(i).Owner Then
					If k >= 0 Then k = -2: Exit For
					k = j
				End If
			Next
		End If
		Members(i).TypeIndex = k
		If k < 0 Then SkippedCount += 1
	Next
	'The bodies with a right declaration
	For i = 0 To UBound(Members)
		If Members(i).IsDeclare OrElse Members(i).TypeIndex < 0 Then Continue For
		For j = 0 To UBound(Members)
			If Members(j).IsDeclare AndAlso Members(j).TypeIndex = Members(i).TypeIndex AndAlso LCase(Members(j).MemberName) = LCase(Members(i).MemberName) Then
				If SameSignature(Members(i), Members(j)) Then
					Members(i).Matched = True
					Members(j).Matched = True
					Dim As UString sPrefix = MissingPrefix(Members(i), Members(j))
					If sPrefix <> "" AndAlso Left(Members(j).Comment, 1) <> ":" Then
						With Members(j)
							Dim As UString s = DeclareText(.Prefix & sPrefix, .Kind, .MemberName, .Attributes, .HasParams, .Params, .Tail)
							.Prefix &= sPrefix
							AddEdit .Doc, .StartLine, .EndLine - .StartLine + 1, .Indent & s & IIf(.Comment = "", "", " " & .Comment), Types(.TypeIndex).TypeName, s
						End With
					End If
				End If
			End If
		Next
	Next
	'The changed headers and the new bodies
	For i = 0 To UBound(Members)
		If Members(i).IsDeclare OrElse Members(i).Matched OrElse Members(i).TypeIndex < 0 Then Continue For
		Dim As String sKind = LCase(Members(i).Kind)
		Dim As Integer iDecl = -1, nDecl, nBody
		'A property is read or written by different procedures: they are compared apart
		For j = 0 To UBound(Members)
			If Members(j).TypeIndex <> Members(i).TypeIndex OrElse Members(j).Matched OrElse LCase(Members(j).MemberName) <> LCase(Members(i).MemberName) Then Continue For
			If sKind = "property" AndAlso (Members(j).Tail = "") <> (Members(i).Tail = "") Then Continue For
			If Not Members(j).IsDeclare Then
				nBody += 1
			ElseIf InStr(LCase(Members(j).Prefix) & " ", " abstract ") = 0 Then
				nDecl += 1: iDecl = j
			End If
		Next
		With Members(i)
			If nDecl = 1 AndAlso nBody = 1 AndAlso sKind <> "operator" Then
				If Left(Members(iDecl).Comment, 1) = ":" Then SkippedCount += 1: Continue For
				Dim As UString s = DeclareText(Members(iDecl).Prefix & MissingPrefix(Members(i), Members(iDecl)), .Kind, Members(iDecl).MemberName, Members(iDecl).Attributes, .HasParams, MergeParameters(Members(i), Members(iDecl)), MergeTail(Members(i), Members(iDecl)))
				AddEdit Members(iDecl).Doc, Members(iDecl).StartLine, Members(iDecl).EndLine - Members(iDecl).StartLine + 1, Members(iDecl).Indent & s & IIf(Members(iDecl).Comment = "", "", " " & Members(iDecl).Comment), Types(.TypeIndex).TypeName, s
				.Matched = True
				Members(iDecl).Matched = True
				Continue For
			End If
			'The same body in the other branch of #if: one declaration without #if
			Dim As UString sOpen, sClose
			ConditionsToAdd(.Conditions, Types(.TypeIndex).Conditions, .Doc = Types(.TypeIndex).Doc, sOpen, sClose)
			For j = i + 1 To UBound(Members)
				If CBool(Members(j).TypeIndex = .TypeIndex) AndAlso CBool(LCase(Members(j).MemberName) = LCase(.MemberName)) AndAlso Not (Members(j).IsDeclare OrElse Members(j).Matched) Then
					If SameSignature(Members(i), Members(j)) Then Members(j).Matched = True: sOpen = "": sClose = ""
				End If
			Next
			.Matched = True
			Dim As Integer iLine = Types(.TypeIndex).InsertLine
			Dim As UString sIndent = Types(.TypeIndex).Indent, sText
			If iLine = -1 Then
				'There are no public members
				iLine = Types(.TypeIndex).EndLine
				Dim As Boolean bAdded
				For j = 0 To UBound(Edits)
					If Edits(j).LinesCount = 0 AndAlso Edits(j).Doc = Types(.TypeIndex).Doc AndAlso Edits(j).StartLine = iLine Then bAdded = True
				Next
				If Not bAdded Then sText = sIndent & "Public:" & WChr(10)
			End If
			Dim As UString s = DeclareText(.Prefix, .Kind, .MemberName, .Attributes, .HasParams, OneSpace(.Params), .Tail)
			'#if can not be between the lines of an other #if with the same lines: every declaration has its own
			sText &= Replace(sOpen, "#", sIndent & !"\t#") & sIndent & IIf(sOpen = "", !"\t", !"\t\t") & s
			If sClose <> "" Then sText &= WChr(10) & Left(Replace(sClose, "#", sIndent & !"\t#"), Len(Replace(sClose, "#", sIndent & !"\t#")) - 1)
			AddEdit Types(.TypeIndex).Doc, iLine, 0, sText, Types(.TypeIndex).TypeName, s
		End With
	Next
End Sub

'Sorts the lines "Declare" from iFirst to iLast by the names of the procedures. A declaration moves with its next lines (_) and
'with the comments above it. An other line (empty, #if, Private:, a field) ends a group, each group is sorted apart. Virtual and
'Abstract members stay in their places: their order is the order in the table of the virtual methods.
'bAroundLine: only the group with the line iFirst. Returns the count of the declarations in the groups; Changed - the order is new
Function SortDeclares(Lines As WStringList Ptr, iFirst As Integer, iLast As Integer, bAroundLine As Boolean, ByRef Changed As Boolean) As Integer
	Dim As Integer CommentDepth, i, iNext, iComments = -1, nUnits, Result
	Dim As Integer UnitStart(Any), UnitEnd(Any)
	Dim As UString UnitKey(Any), Comment
	Changed = False
	While i <= Lines->Count
		Dim As Boolean bUnit, bComment
		iNext = i + 1
		If i < Lines->Count Then
			Dim As Boolean bInComment = CommentDepth > 0
			Comment = ""
			Dim As UString sStatement = Trim(CodeOfLine(Lines->Item(i), CommentDepth, Comment), Any !"\t ")
			If CommentDepth > 0 Then bInComment = True
			Dim As Boolean bRange = bAroundLine OrElse CBool(i >= iFirst)
			If sStatement = "" Then
				'(a region is not a comment of a declaration)
				bComment = CBool(Comment <> "") AndAlso bRange AndAlso Not bInComment AndAlso CBool(Left(Comment, 2) <> "'#")
			ElseIf LCase(Left(sStatement, 7)) = "declare" Then
				While iNext < Lines->Count AndAlso Right(sStatement, 1) = "_" AndAlso (Len(sStatement) = 1 OrElse Not IsNameChar((*sStatement.vptr)[Len(sStatement) - 2]))
					sStatement = RTrim(Left(sStatement, Len(sStatement) - 1), Any !"\t ") & " " & Trim(CodeOfLine(Lines->Item(iNext), CommentDepth, Comment), Any !"\t ")
					iNext += 1
				Wend
				Dim As Integer PosColon = FindOutside(sStatement, Asc(":"))
				If PosColon > 0 Then sStatement = RTrim(Left(sStatement, PosColon - 1), Any !"\t ")
				Dim As TypeMember Member
				Member.IsDeclare = True
				bUnit = bRange AndAlso CBool(CommentDepth = 0) AndAlso Not bInComment
				If bUnit Then bUnit = CBool(bAroundLine OrElse iNext - 1 <= iLast) AndAlso ParseTypeMember(sStatement, Member)
				If bUnit AndAlso InStr(LCase(Member.Prefix) & " ", " virtual ") + InStr(LCase(Member.Prefix) & " ", " abstract ") > 0 Then bUnit = False
				If bUnit Then
					ReDim Preserve UnitStart(nUnits), UnitEnd(nUnits), UnitKey(nUnits)
					UnitStart(nUnits) = IIf(iComments >= 0, iComments, i)
					UnitEnd(nUnits) = iNext - 1
					'The constructors and the destructor are the first, the operators are the last
					Select Case LCase(Member.Kind)
					Case "constructor": UnitKey(nUnits) = "0"
					Case "destructor": UnitKey(nUnits) = "1"
					Case "operator": UnitKey(nUnits) = "3" & LCase(Member.MemberName)
					Case Else: UnitKey(nUnits) = "2" & LCase(Member.MemberName)
					End Select
					nUnits += 1
				End If
			End If
		End If
		If bComment Then
			If iComments < 0 Then iComments = i
		ElseIf bUnit Then
			iComments = -1
		Else
			'The end of a group
			If CBool(nUnits > 0) AndAlso (CBool(bAroundLine = False) OrElse CBool(iFirst >= UnitStart(0) AndAlso iFirst <= UnitEnd(nUnits - 1))) Then
				Dim As Integer Order(nUnits - 1), j, k
				'The same names (Overload) keep their order: the first one has the word Overload
				For j = 0 To nUnits - 1
					k = j
					While k > 0 AndAlso UnitKey(Order(k - 1)) > UnitKey(j)
						Order(k) = Order(k - 1)
						k -= 1
						Changed = True
					Wend
					Order(k) = j
				Next
				Dim As WStringList NewLines
				For j = 0 To nUnits - 1
					For k = UnitStart(Order(j)) To UnitEnd(Order(j))
						NewLines.Add Lines->Item(k)
					Next
				Next
				For k = 0 To NewLines.Count - 1
					Lines->Item(UnitStart(0) + k) = NewLines.Item(k)
				Next
				Result += nUnits
			End If
			nUnits = 0: iComments = -1
		End If
		i = iNext
	Wend
	Return Result
End Function
