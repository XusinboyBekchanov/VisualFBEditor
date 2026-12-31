'#########################################################
'#  TypeDeclares.bas                                     #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'The declarations of the members of types (#777): the bodies "Sub MyType.Name(...)" are compared with the lines "Declare"
'in "Type MyType"; the ordinary procedures are compared with the lines "Declare" outside of types. There is no access to the editor here: the input is the lines, the result is the list of the edits.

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
	IsFree As Boolean     'an ordinary procedure is read too (without the owner)
	IsPrivate As Boolean
	InExtern As Boolean
	SpaceText As UString  'the namespace of the procedure as in the code
	OwnerText As UString  'the owner of a body as in the code
	BodyEnd As Integer = -1 'the last line of a body, -1 - the body can not be cut out as whole lines (#778)
End Type

'A line that the declarations can need: #include, a type, an enumeration, a constant
Type DeclareHeader
	Doc As Integer
	HeaderName As UString 'in lower case; "#" and the path of #include
	LineAfter As Integer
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
		Case "private": Member.IsPrivate = True
		Case "public", "protected", "export"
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
		If Not (Member.IsDeclare OrElse Member.IsFree) AndAlso Member.Owner = "" Then Return False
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
		If CBool(TypeB <> "any") AndAlso Not SameType(TypeA, TypeB) Then Return False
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
	Procs(Any) As TypeMember 'the ordinary procedures and their declarations
	Headers(Any) As DeclareHeader
	Places(0 To 1) As WStringList 'for every line: the namespace where a declaration can be written before it, "?" - it can not
	LastPlace(0 To 1) As Integer 'the end of #ifndef NAME, #define NAME
	Declare Sub Scan(Lines As WStringList Ptr, Doc As Integer)
	Declare Sub AddHeader(Doc As Integer, ByRef sName As WString, LineAfter As Integer)
	Declare Function PlaceOf(Doc As Integer, iFrom As Integer, iTo As Integer, ByRef sSpace As WString) As Integer
	SignatureWords As WStringList
	VisibleTypes As WStringList 'the types that the .bi file and the files that it includes define
	HiddenTypes As WStringList  'the types of the other files
	Declare Sub FindTypes(ByRef sText As WString, bVisible As Boolean)
	Declare Function DeclaresHere(ByRef sText As WString) As Boolean
	Declare Function CompareProcedures(Lines As WStringList Ptr, HasBi As Boolean, ByRef BasName As WString) As Integer
	Declare Sub Compare
	Declare Sub AddEdit(Doc As Integer, StartLine As Integer, LinesCount As Integer, ByRef Text As WString, ByRef sTypeName As WString, ByRef Declaration As WString)
	Declare Function FindType(ByRef Owner As WString) As Integer
End Type

Sub TypeDeclares.AddHeader(Doc As Integer, ByRef sName As WString, LineAfter As Integer)
	If Doc > 1 Then Exit Sub
	Dim As Integer n = UBound(Headers) + 1
	ReDim Preserve Headers(n)
	Headers(n).Doc = Doc
	Headers(n).HeaderName = LCase(sName)
	Headers(n).LineAfter = LineAfter
End Sub

'Finds the types with their declarations and the bodies of the members in the lines of a file
Sub TypeDeclares.Scan(Lines As WStringList Ptr, Doc As Integer)
	Dim As Integer CommentDepth, iType = -1, InnerDepth, CondCount, iCond, i, iNext
	Dim As UString Namespaces, Comment
	Dim As UString CondId(Any), CondLines(Any), Conditions
	Dim As Integer CondType(Any), CondDepth(Any) 'the open type at #if: the other branch begins with it again
	Dim As Boolean bMacro, bPublic, bExtern, bBody, bAsm
	Dim As UString SpaceText
	Dim As UString EnumName
	Dim As Integer FormRegion 'the depth of the regions in '#Region "Form": the designer writes this part
	Dim As Integer GuardLevel
	Dim As Integer OpenList, OpenIndex 'the open body: 1 - in Procs, 2 - in Members, 0 - no or it can not be cut out
	Dim As UString OpenCond, CondKey   'the branch of #if of its header
	If Doc < 2 Then Places(Doc).Clear: LastPlace(Doc) = Lines->Count
	If Doc = 0 Then TypeAliasNames.Clear: TypeAliasTypes.Clear
	While i < Lines->Count
		iNext = i + 1
		Comment = ""
		If Doc < 2 Then
			While Places(Doc).Count < i
				Places(Doc).Add "?"
			Wend
			Places(Doc).Add IIf(CBool(CommentDepth > 0) OrElse CBool(FormRegion > 0) OrElse bMacro OrElse bExtern OrElse bBody OrElse CBool(iType >= 0) OrElse CBool(Conditions <> ""), WStr("?"), *Namespaces.vptr)
		End If
		Dim As Integer StartDepth = CommentDepth
		Dim As UString sStatement = Trim(CodeOfLine(Lines->Item(i), CommentDepth, Comment), Any !"\t "), sRest = sStatement, w
		If sStatement = "" Then
			If LCase(Left(Comment, 9)) = "'#region " Then
				If FormRegion > 0 OrElse LCase(RTrim(Comment, Any !"\t ")) = "'#region ""form""" Then FormRegion += 1
			ElseIf FormRegion > 0 AndAlso LCase(Left(Comment, 12)) = "'#end region" Then
				FormRegion -= 1
			End If
			i = iNext: Continue While
		End If
		If Left(sStatement, 1) = "#" Then
			'The next lines after _
			Dim As UString sLast = sStatement
			While iNext < Lines->Count AndAlso Right(sLast, 1) = "_" AndAlso (Len(sLast) = 1 OrElse Not IsNameChar((*sLast.vptr)[Len(sLast) - 2]))
				sLast = Trim(CodeOfLine(Lines->Item(iNext), CommentDepth, Comment), Any !"\t ")
				iNext += 1
			Wend
			sRest = Mid(sStatement, 2)
			w = LCase(CutWord(sRest))
			If bMacro Then
				If w = "endmacro" Then bMacro = False: AddHeader Doc, "", iNext
			Else
				Dim As Boolean bCond = True
				Select Case w
				Case "macro": bMacro = True: bCond = False
				Case "include"
					bCond = False
					Dim As Integer Pos1 = InStr(sRest, """"), Pos2 = InStr(Pos1 + 1, sRest, """")
					If Pos1 > 0 AndAlso Pos2 > 0 Then AddHeader Doc, "#" & Replace(Mid(sRest, Pos1 + 1, Pos2 - Pos1 - 1), "\", "/"), iNext
				Case "define": bCond = False: AddHeader Doc, CutWord(sRest), iNext
				Case "pragma": bCond = False: AddHeader Doc, "", iNext
				Case "if", "ifdef", "ifndef"
					CondCount += 1
					ReDim Preserve CondId(CondCount), CondLines(CondCount), CondType(CondCount), CondDepth(CondCount)
					CondType(CondCount) = iType
					CondDepth(CondCount) = InnerDepth
					CondId(CondCount) = Str(Doc) & "." & Str(i)
					CondLines(CondCount) = sStatement
					'#ifndef NAME, #define NAME: the file is included once, it is not a condition of the code
					Dim As Integer iDefine = i + 1
					While iDefine < Lines->Count
						Dim As UString sNext = LTrim(Lines->Item(iDefine), Any !"\t ")
						If sNext <> "" AndAlso Left(sNext, 1) <> "'" Then Exit While
						iDefine += 1
					Wend
					If CBool(w = "ifndef" OrElse w = "if") AndAlso iDefine < Lines->Count Then
						Dim As UString sDefine = LTrim(Lines->Item(iDefine), Any !"\t ")
						If LCase(Left(sDefine, 7)) = "#define" Then
							sDefine = Mid(sDefine, 8)
							sDefine = LCase(CutWord(sDefine))
							Dim As UString sGuard = LCase(OneSpace(sRest))
							If w = "ifndef" Then sGuard = CutWord(sGuard) Else sGuard = Replace(sGuard, " ", "")
							If sGuard = IIf(w = "ifndef", sDefine, "notdefined(" & sDefine & ")") Then
								CondLines(CondCount) = ""
								If CondCount = 1 Then GuardLevel = 1
							End If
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
				Case "endif"
					If CondCount > 0 Then CondCount -= 1
					If CondCount = 0 AndAlso GuardLevel = 1 Then
						GuardLevel = 0
						If Doc < 2 Then LastPlace(Doc) = i
					End If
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
		'"sub eax, 4" is not a procedure
		If bAsm Then
			If w = "end" AndAlso LCase(Left(sRest, 3)) = "asm" Then bAsm = False
			i = iNext: Continue While
		ElseIf w = "asm" Then
			bAsm = sRest = ""
			i = iNext: Continue While
		End If
		If w = "private" OrElse w = "public" Then
			'"Private Type"
			Dim As UString sNext = sRest
			Select Case LCase(CutWord(sNext))
			Case "type", "union", "class", "namespace", "enum", "const": sStatement = sRest: w = LCase(CutWord(sRest))
			End Select
		End If
		Select Case w
		Case "type", "union", "class", "end", "namespace", "public", "private", "protected", "__startofclassbody__", _
			"declare", "static", "virtual", "abstract", "const", "export", "sub", "function", "property", "operator", "constructor", "destructor", "extern", "enum"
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
		CondKey = ""
		If CondCount > 0 Then CondKey = CondId(CondCount)
		Select Case w
		Case "extern"
			'Extern "C" (not "Extern a As Integer")
			If Left(sRest, 1) = """" Then bExtern = InStr(sOthers, "end extern") = 0
		Case "enum"
			'(the name of the type; the names of its values are not needed: they are used with the type)
			If iType < 0 Then EnumName = CutWord(sRest): If LCase(EnumName) = "explicit" Then EnumName = ""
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
			If iType < 0 AndAlso sNext = "as" AndAlso LCase(sName) <> "as" AndAlso sName <> "" Then AddHeader Doc, sName, iNext
			If iType < 0 AndAlso LCase(sName) = "as" Then
				'Type As Integer A, B
				Dim As WStringList Names
				SplitMemberParameters(sRest, @Names)
				For n As Integer = 0 To Names.Count - 1
					Dim As UString sAlias = RTrim(Names.Item(n), Any !"\t ")
					Dim As Integer iStart = Len(sAlias)
					While iStart > 0 AndAlso IsNameChar((*sAlias.vptr)[iStart - 1])
						iStart -= 1
					Wend
					AddHeader Doc, Mid(sAlias, iStart + 1), iNext
				Next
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
			ElseIf w = "extern" Then
				bExtern = False
			ElseIf w = "enum" Then
				If iType < 0 Then AddHeader Doc, EnumName, iNext
			ElseIf w = "sub" OrElse w = "function" OrElse w = "property" OrElse w = "operator" OrElse w = "constructor" OrElse w = "destructor" Then
				bBody = False
				If CBool(OpenList > 0) AndAlso CBool(CondKey = OpenCond) AndAlso CBool(PosColon = 0) AndAlso CBool(CommentDepth = 0) Then
					If OpenList = 1 Then
						If LCase(Procs(OpenIndex).Kind) = w Then Procs(OpenIndex).BodyEnd = iNext - 1
					ElseIf LCase(Members(OpenIndex).Kind) = w Then
						Members(OpenIndex).BodyEnd = iNext - 1
					End If
				End If
				OpenList = 0
			ElseIf w = "namespace" Then
				Dim As Integer Pos1 = InStrRev(Namespaces, ".", Len(Namespaces) - 1)
				Namespaces = Left(Namespaces, Pos1)
				SpaceText = Left(SpaceText, Pos1)
			End If
		Case "__startofclassbody__"
			bEndType = iType >= 0
		Case "namespace"
			'(a namespace A.B is one item, it is closed by one End Namespace)
			If sRest <> "" AndAlso InStr(sOthers, "end namespace") = 0 Then
				Dim As UString sSpace = CutWord(sRest)
				sSpace = Replace(sSpace & sRest, ".", "|") & "."
				Namespaces &= LCase(sSpace): SpaceText &= sSpace
			End If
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
				ElseIf iType < 0 AndAlso Not bBody Then
					Dim As TypeMember Member
					Member.IsDeclare = True
					If ParseTypeMember(sStatement, Member) Then
						Member.Doc = Doc: Member.StartLine = i: Member.EndLine = iNext - 1: Member.Indent = sIndent: Member.Comment = Comment
						Member.Conditions = Conditions: Member.Owner = Namespaces: Member.SpaceText = SpaceText: Member.InExtern = bExtern
						If sOthers <> "" Then Member.Comment = ": " & sOthers 'it is not changed
						ReDim Preserve Procs(UBound(Procs) + 1)
						Procs(UBound(Procs)) = Member
						AddHeader Doc, "", iNext
					End If
				End If
			ElseIf w = "const" AndAlso InStr(sRest, "=") > 0 Then
				'Const a = 1, b As Integer = 2; Const As Integer a = 1
				If iType < 0 AndAlso Not bBody Then
					Dim As WStringList Names
					SplitMemberParameters(sRest, @Names)
					For n As Integer = 0 To Names.Count - 1
						Dim As UString sName = Names.Item(n), sWord
						sName = Left(sName, InStr(sName & "=", "=") - 1)
						sWord = CutWord(sName)
						If LCase(sWord) = "as" Then sWord = Mid(RTrim(sName, Any !"\t "), InStrRev(RTrim(sName, Any !"\t "), " ") + 1)
						AddHeader Doc, sWord, iNext
					Next
				End If
			ElseIf iType < 0 Then
				Dim As TypeMember Member
				Member.IsFree = True
				Dim As Boolean bCut = CBool(StartDepth = 0) AndAlso CBool(FormRegion = 0) AndAlso CBool(CommentDepth = 0)
				If Not ParseTypeMember(sStatement, Member) Then
				ElseIf Member.Owner = "" Then
					bBody = InStr(sOthers, "end " & LCase(Member.Kind)) = 0
					Member.Doc = Doc: Member.StartLine = i: Member.EndLine = iNext - 1
					Member.Conditions = Conditions: Member.Owner = Namespaces: Member.SpaceText = SpaceText: Member.InExtern = bExtern
					If CBool(bBody = False) AndAlso bCut AndAlso Right(sOthers, 4 + Len(Member.Kind)) = "end " & LCase(Member.Kind) Then Member.BodyEnd = iNext - 1
					ReDim Preserve Procs(UBound(Procs) + 1)
					Procs(UBound(Procs)) = Member
					OpenList = IIf(bBody AndAlso bCut, 1, 0): OpenIndex = UBound(Procs): OpenCond = CondKey
				Else
					bBody = InStr(sOthers, "end " & LCase(Member.Kind)) = 0
					Member.Doc = Doc: Member.StartLine = i: Member.EndLine = iNext - 1
					Member.OwnerText = Member.Owner
					Member.Owner = LCase(Member.Owner)
					Member.Conditions = Conditions: Member.SpaceText = SpaceText: Member.InExtern = bExtern
					If CBool(bBody = False) AndAlso bCut AndAlso Right(sOthers, 4 + Len(Member.Kind)) = "end " & LCase(Member.Kind) Then Member.BodyEnd = iNext - 1
					'The namespace of the code first, then the name as it is
					If Namespaces <> "" Then Member.Indent = Namespaces
					ReDim Preserve Members(UBound(Members) + 1)
					Members(UBound(Members)) = Member
					OpenList = IIf(bBody AndAlso bCut, 2, 0): OpenIndex = UBound(Members): OpenCond = CondKey
				End If
			End If
		End Select
		If bEndType Then
			Types(iType).EndLine = i
			AddHeader Doc, Types(iType).TypeName, iNext
			If Types(iType).InsertLine = -1 AndAlso bPublic Then Types(iType).InsertLine = i
			iType = -1
		End If
		i = iNext
	Wend
	'A type without its end is not changed
	If iType >= 0 Then Types(iType).FullName = ""
	If Doc < 2 Then
		While Places(Doc).Count < Lines->Count
			Places(Doc).Add "?"
		Wend
		Places(Doc).Add IIf(CBool(CommentDepth > 0) OrElse CBool(FormRegion > 0) OrElse bMacro OrElse bExtern OrElse bBody OrElse CBool(iType >= 0) OrElse CBool(Conditions <> ""), WStr("?"), *Namespaces.vptr)
	End If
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

'The first line from iFrom to iTo where a declaration of the namespace can be written, -1 - no
Function TypeDeclares.PlaceOf(Doc As Integer, iFrom As Integer, iTo As Integer, ByRef sSpace As WString) As Integer
	For i As Integer = iFrom To IIf(iTo < LastPlace(Doc), iTo, LastPlace(Doc))
		If Places(Doc).Item(i) = sSpace Then Return i
	Next
	Return -1
End Function

'The name without the suffix of the type
Private Function ProcedureName(ByRef Member As TypeMember) As UString
	Dim As UString s = LCase(Member.MemberName)
	If LCase(Member.Kind) <> "operator" AndAlso Len(s) > 1 AndAlso InStr("$%&!#", Right(s, 1)) > 0 Then s = Left(s, Len(s) - 1)
	Return s
End Function

'Is there a declaration of a procedure of the file (Doc 0) in the text? (a fast check: most files are not scanned)
Function TypeDeclares.DeclaresHere(ByRef sText As WString) As Boolean
	Dim As WStringList Names
	Names.Sorted = True
	For i As Integer = 0 To UBound(Procs)
		If Procs(i).Doc = 0 AndAlso Not Procs(i).IsDeclare Then Names.Add IIf(LCase(Procs(i).Kind) = "operator", WStr("operator"), *ProcedureName(Procs(i)).vptr)
	Next
	If Names.Count = 0 Then Return False
	Dim As UString sLower = LCase(sText)
	Dim As Integer Pos1 = InStr(sLower, "declare")
	While Pos1 > 0
		Dim As UString s = Mid(sLower, Pos1 + 7, 300), w
		w = CutWord(s)
		If w = "static" Then w = CutWord(s)
		If w = "operator" Then
			If Names.Contains(w) Then Return True
		ElseIf w = "sub" OrElse w = "function" Then
			If Names.Contains(CutWord(s)) Then Return True
		End If
		Pos1 = InStr(Pos1 + 7, sLower, "declare")
	Wend
	Return False
End Function

'Adds the words of the types and of the default values of the parameters and of the result
Private Sub AddSignatureWords(ByRef Member As TypeMember, Words As WStringList Ptr)
	Dim As WStringList Params
	Dim As UString Mode, sName, sType, sDefault, s, w
	SplitMemberParameters(Member.Params, @Params)
	Params.Add Member.Tail
	For i As Integer = 0 To Params.Count - 1
		ParseParameter(Params.Item(i), Mode, sName, sType, sDefault)
		s = sType & " " & LCase(sDefault)
		Do While s <> ""
			w = CutWord(s)
			If w = "" Then s = Mid(s, 2) Else Words->Add w
		Loop
	Next
End Sub

'Finds the types of the parameters that the text of a file defines (after the scan of Doc 0)
Sub TypeDeclares.FindTypes(ByRef sText As WString, bVisible As Boolean)
	If SignatureWords.Count = 0 Then
		SignatureWords.Sorted = True
		For i As Integer = 0 To UBound(Procs)
			If Procs(i).Doc = 0 AndAlso Not Procs(i).IsDeclare Then AddSignatureWords Procs(i), @SignatureWords
		Next
		SignatureWords.Add "?"
	End If
	Dim As UString sLower = LCase(sText), s, w
	Dim As Integer n = Len(sLower), iStart = 1, iEnd
	While iStart <= n
		iEnd = InStr(iStart, sLower, WChr(10))
		If iEnd = 0 Then iEnd = n + 1
		While iStart < iEnd AndAlso ((*sLower.vptr)[iStart - 1] = 32 OrElse (*sLower.vptr)[iStart - 1] = 9)
			iStart += 1
		Wend
		Select Case (*sLower.vptr)[iStart - 1]
		Case Asc("t"), Asc("u"), Asc("e"), Asc("c")
			s = RTrim(Mid(sLower, iStart, iEnd - iStart), Any !"\t \r")
			w = CutWord(s)
			If w = "type" OrElse w = "union" OrElse w = "enum" OrElse w = "class" OrElse w = "const" Then
				w = CutWord(s)
				If w = "as" Then w = Mid(s, InStrRev(s, " ") + 1)
				If w <> "" AndAlso SignatureWords.Contains(w) Then
					If bVisible Then VisibleTypes.Add w Else HiddenTypes.Add w
				End If
			End If
		End Select
		iStart = iEnd + 1
	Wend
End Sub

'The declarations of the ordinary procedures of the file (Doc 0). A new one is written to the .bi file with the same name (Doc 1),
'and to the file itself if there is no such file, the procedure is Private or it uses a type that the .bi file does not see. Doc 2 - the files
'that are included, Doc 3 - the other files of the project: a procedure that is declared there is not declared again.
'BasName: the name of the file, without the folder. Lines(0 To 1). Returns the count of the new and of the changed ones
Function TypeDeclares.CompareProcedures(Lines As WStringList Ptr, HasBi As Boolean, ByRef BasName As WString) As Integer
	Dim As Integer i, j, k, FirstBody = Lines[0].Count, EndOfBi = IIf(HasBi, Lines[1].Count, 0)
	Dim As Integer NewProcs(Any), NewDocs(Any), NewLines(Any), nNew
	Dim As Boolean NewWrap(Any)
	Erase Edits
	SkippedCount = 0
	For i = 0 To UBound(Procs)
		If CBool(Procs(i).Doc = 0) AndAlso Not Procs(i).IsDeclare AndAlso CBool(Procs(i).StartLine < FirstBody) Then FirstBody = Procs(i).StartLine
	Next
	For i = 0 To UBound(Members)
		If CBool(Members(i).Doc = 0) AndAlso Not Members(i).IsDeclare AndAlso CBool(Members(i).StartLine < FirstBody) Then FirstBody = Members(i).StartLine
	Next
	'The .bi file includes the .bas file: the declarations are before it
	For i = 0 To UBound(Headers)
		If CBool(Headers(i).Doc = 1) AndAlso Right("/" & Mid(Headers(i).HeaderName, 2), Len(BasName) + 1) = "/" & LCase(BasName) AndAlso Headers(i).LineAfter - 1 < EndOfBi Then EndOfBi = Headers(i).LineAfter - 1
	Next
	'The right declarations
	For i = 0 To UBound(Procs)
		If Procs(i).IsDeclare OrElse CBool(Procs(i).Doc <> 0) Then Continue For
		For j = 0 To UBound(Procs)
			If Not Procs(j).IsDeclare OrElse (Procs(i).IsPrivate AndAlso CBool(Procs(j).Doc = 3)) Then Continue For
			If CBool(Procs(j).Owner = Procs(i).Owner) AndAlso CBool(ProcedureName(Procs(j)) = ProcedureName(Procs(i))) Then
				If SameSignature(Procs(i), Procs(j)) OrElse CBool(LCase(Procs(j).MemberName) <> LCase(Procs(i).MemberName)) Then Procs(i).Matched = True: Procs(j).Matched = True
			End If
		Next
	Next
	For i = 0 To UBound(Procs)
		If Procs(i).IsDeclare OrElse CBool(Procs(i).Doc <> 0) OrElse Procs(i).Matched Then Continue For
		With Procs(i)
			'They are called by the program or by Windows, not by the code
			Dim As UString sWords = LCase(" " & OneSpace(.Attributes) & " " & OneSpace(.Tail) & " "), sName = ProcedureName(Procs(i))
			If InStr(sWords, " constructor ") + InStr(sWords, " destructor ") > 0 OrElse sName = "winmain" OrElse sName = "dllmain" Then Continue For
			If CBool(.Conditions <> "") OrElse .InExtern Then SkippedCount += 1: Continue For
			Dim As Integer iDecl = -1, nDecl, nBody, nOther
			Dim As Boolean bOverload = InStr(sWords, " overload ") > 0
			For j = 0 To UBound(Procs)
				If CBool(Procs(j).Owner <> .Owner) OrElse CBool(ProcedureName(Procs(j)) <> sName) OrElse (.IsPrivate AndAlso CBool(Procs(j).Doc = 3)) Then Continue For
				If Procs(j).IsDeclare AndAlso InStr(LCase(" " & Procs(j).Attributes & " "), " overload ") > 0 Then bOverload = True
				If Procs(j).Matched Then Continue For
				If Not Procs(j).IsDeclare Then
					If Procs(j).Doc = 0 Then nBody += 1
				ElseIf Procs(j).Doc > 1 Then
					nOther += 1
				Else
					nDecl += 1: iDecl = j
				End If
			Next
			If CBool(nDecl = 1) AndAlso CBool(nBody = 1) AndAlso CBool(LCase(.Kind) <> "operator") Then
				If CBool(Left(Procs(iDecl).Comment, 1) = ":") OrElse CBool(Procs(iDecl).Conditions <> "") OrElse Procs(iDecl).InExtern Then SkippedCount += 1: Continue For
				Dim As UString s = DeclareText(Procs(iDecl).Prefix & MissingPrefix(Procs(i), Procs(iDecl)), .Kind, Procs(iDecl).MemberName, Procs(iDecl).Attributes, .HasParams, MergeParameters(Procs(i), Procs(iDecl)), MergeTail(Procs(i), Procs(iDecl)))
				AddEdit Procs(iDecl).Doc, Procs(iDecl).StartLine, Procs(iDecl).EndLine - Procs(iDecl).StartLine + 1, Procs(iDecl).Indent & s & IIf(Procs(iDecl).Comment = "", "", " " & Procs(iDecl).Comment), "", s
				Continue For
			End If
			'Declared with other parameters
			If CBool(nDecl + nOther > 0) AndAlso Not bOverload AndAlso CBool(LCase(.Kind) <> "operator") Then SkippedCount += 1: Continue For
			'The file and the line
			Dim As WStringList Words
			AddSignatureWords Procs(i), @Words
			Dim As Integer iDoc = IIf(HasBi AndAlso Not .IsPrivate, 1, 0), iLine, iAfterDeclare, iMin
			Dim As Boolean bWrap
			If iDoc = 1 Then
				For j = 0 To UBound(Headers)
					If CBool(Headers(j).Doc = 0) AndAlso CBool(Headers(j).HeaderName <> "") AndAlso Words.Contains(Headers(j).HeaderName) Then iDoc = 0: Exit For
				Next
			End If
			Dim As Boolean bHidden
			For j = 0 To Words.Count - 1
				If HiddenTypes.Contains(Words.Item(j)) AndAlso Not VisibleTypes.Contains(Words.Item(j)) Then iDoc = 0: bHidden = True: Exit For
			Next
			Dim As Integer iLast = IIf(iDoc = 1, EndOfBi, .StartLine)
			For j = 0 To UBound(Headers)
				If CBool(Headers(j).Doc <> iDoc) OrElse CBool(Headers(j).LineAfter > iLast) Then Continue For
				If (CBool(iDoc = 1) OrElse CBool(Headers(j).LineAfter <= FirstBody)) AndAlso CBool(Headers(j).LineAfter > iLine) Then iLine = Headers(j).LineAfter
				'(the file with the type can be included after the first procedure)
				If bHidden AndAlso CBool(Left(Headers(j).HeaderName, 1) = "#") AndAlso CBool(Headers(j).LineAfter > iMin) Then iMin = Headers(j).LineAfter
				If CBool(Headers(j).HeaderName <> "") AndAlso CBool(Headers(j).LineAfter > iMin) AndAlso Words.Contains(Headers(j).HeaderName) Then iMin = Headers(j).LineAfter
			Next
			If iDoc = 1 Then
				'After the declarations of the .bi file
				For j = 0 To UBound(Procs)
					If Procs(j).IsDeclare AndAlso CBool(Procs(j).Doc = 1) AndAlso CBool(Procs(j).Owner = .Owner) AndAlso CBool(Procs(j).Conditions = "") AndAlso Not Procs(j).InExtern AndAlso CBool(Procs(j).EndLine < iLast) AndAlso CBool(Procs(j).EndLine >= iAfterDeclare) Then iAfterDeclare = Procs(j).EndLine + 1
				Next
				If iAfterDeclare > 0 Then iLine = iAfterDeclare
			End If
			If iMin > iLine Then iLine = iMin
			k = PlaceOf(iDoc, iLine, iLast, .Owner)
			If k = -1 AndAlso CBool(.Owner <> "") Then k = PlaceOf(iDoc, iLine, iLast, ""): bWrap = True
			If k = -1 Then SkippedCount += 1: Continue For
			ReDim Preserve NewProcs(nNew), NewDocs(nNew), NewLines(nNew), NewWrap(nNew)
			'In the order of the files, of the lines and of the names; the same names keep their order (Overload)
			j = nNew
			While j > 0
				Dim As Integer p = NewProcs(j - 1)
				If NewDocs(j - 1) < iDoc Then Exit While
				If NewDocs(j - 1) = iDoc Then
					If NewLines(j - 1) < k Then Exit While
					If NewLines(j - 1) = k Then
						Dim As UString a = Procs(p).Owner & WChr(1) & IIf(LCase(Procs(p).Kind) = "operator", "1", "0") & ProcedureName(Procs(p))
						If a <= .Owner & WChr(1) & IIf(LCase(.Kind) = "operator", "1", "0") & sName Then Exit While
					End If
				End If
				NewProcs(j) = NewProcs(j - 1): NewDocs(j) = NewDocs(j - 1): NewLines(j) = NewLines(j - 1): NewWrap(j) = NewWrap(j - 1)
				j -= 1
			Wend
			NewProcs(j) = i: NewDocs(j) = iDoc: NewLines(j) = k: NewWrap(j) = bWrap
			nNew += 1
		End With
	Next
	For i = 0 To nNew - 1
		With Procs(NewProcs(i))
			Dim As Integer iDoc = NewDocs(i), iLine = NewLines(i)
			Dim As Boolean bFirst = i = 0, bLast = i = nNew - 1, bFirstOfSpace, bLastOfSpace
			If Not bFirst Then bFirst = CBool(NewDocs(i - 1) <> iDoc) OrElse CBool(NewLines(i - 1) <> iLine)
			If Not bLast Then bLast = CBool(NewDocs(i + 1) <> iDoc) OrElse CBool(NewLines(i + 1) <> iLine)
			bFirstOfSpace = bFirst: bLastOfSpace = bLast
			If Not bFirst Then bFirstOfSpace = Procs(NewProcs(i - 1)).Owner <> .Owner
			If Not bLast Then bLastOfSpace = Procs(NewProcs(i + 1)).Owner <> .Owner
			Dim As UString s = DeclareText(.Prefix, .Kind, .MemberName, .Attributes, .HasParams, OneSpace(.Params), .Tail), sText, sIndent, sLine
			If bFirst AndAlso CBool(iLine > 0) Then
				'An empty line, if there is no declaration above
				sLine = Trim(Lines[iDoc].Item(iLine - 1), Any !"\t ")
				Dim As Boolean bDeclare
				For j = 0 To UBound(Procs)
					If Procs(j).IsDeclare AndAlso CBool(Procs(j).Doc = iDoc) AndAlso CBool(Procs(j).EndLine = iLine - 1) Then bDeclare = True: Exit For
				Next
				If CBool(sLine <> "") AndAlso Not bDeclare Then sText = WChr(10)
			End If
			If .Owner <> "" Then
				sIndent = !"\t"
				If Not NewWrap(i) Then
					'As the declarations of the namespace
					For j = 0 To UBound(Procs)
						If Procs(j).IsDeclare AndAlso CBool(Procs(j).Doc = iDoc) AndAlso CBool(Procs(j).Owner = .Owner) Then sIndent = Procs(j).Indent
					Next
				ElseIf bFirstOfSpace Then
					sText &= "Namespace " & Replace(Left(.SpaceText, Len(.SpaceText) - 1), "|", ".") & WChr(10)
				End If
			End If
			sText &= sIndent & s
			If NewWrap(i) AndAlso bLastOfSpace Then sText &= WChr(10) & "End Namespace"
			If bLast AndAlso CBool(iLine < Lines[iDoc].Count) Then
				sLine = Trim(Lines[iDoc].Item(iLine), Any !"\t ")
				If CBool(sLine <> "") AndAlso CBool(LCase(Left(sLine, 7)) <> "declare") AndAlso CBool(LCase(Left(sLine, 4)) <> "end ") Then sText &= WChr(10)
			End If
			AddEdit iDoc, iLine, 0, sText, "", s
		End With
	Next
	Return UBound(Edits) + 1
End Function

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
