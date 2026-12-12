'#########################################################
'#  FieldDecl.bi                                         #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#           Liu XiaLin (LiuZiQi.HK@hotmail.com)         #
'#########################################################
'#  Parsing and rewriting of field declaration lines,    #
'#  shared by the designer when it reads, adds, deletes  #
'#  and renames a control. Three styles are accepted, all#
'#  legal inside the Type body of a form: Dim As <type>  #
'#  <name>, <name> is the template / designer style, Dim #
'#  <name> As <type> is the traditional style and <name> #
'#  As <type> is the same without Dim.                   #
'#  The last two take one field per line ("Dim a As T, b #
'#  As U" and "a As T, b As U" are compile errors inside #
'#  a Type), so the designer never appends to such a     #
'#  line. The Dim-less style is accepted only when       #
'#  nothing else stands on the line. Pointer (Ptr /      #
'#  Pointer) and string fields give no variables: they   #
'#  are not controls.                                    #
'#  Regression test: Tests\FieldDecl_Test.bas            #

#include once "mff/UString.bi"

'the three ways to declare a control field inside the Type body of a form
Enum FieldDeclStyle
	FieldDeclDimAs = 0     'Dim As <type> <name>, <name>   the template / designer style
	FieldDeclDimName = 1   'Dim <name> As <type>            the traditional style
	FieldDeclNameOnly = 2  '<name> As <type>                without Dim
End Enum

Type FieldDeclVar
	Name As UString        'Variable name; a control array keeps its parentheses and bounds, e.g. btn(0 To 3)
	TypeName As UString    'Type name without the Ptr / Pointer suffix
	NamePos As Integer     'Position (from 1) and length of the name itself, without the parentheses part
	NameLen As Integer
	DeclStart As Integer   'Position range of this one declaration (name, As type, initializer)
	DeclEnd As Integer
	SepBefore As Integer   'Position of the comma before / after this declaration; 0 = no declaration on that side
	SepAfter As Integer
End Type

Private Function FieldDeclIsIdentChar(ByVal nChar As UShort) As Boolean
	Return (nChar >= 48 AndAlso nChar <= 57) OrElse (nChar >= 65 AndAlso nChar <= 90) OrElse (nChar >= 97 AndAlso nChar <= 122) OrElse nChar = 95 OrElse nChar > 127
End Function

Private Sub FieldDeclSkipSpaces(ByRef sText As WString, ByRef nPos As Integer)
	While nPos <= Len(sText)
		If sText[nPos - 1] = 32 OrElse sText[nPos - 1] = 9 Then
			nPos += 1
		Else
			Exit Sub
		End If
	Wend
End Sub

Private Function FieldDeclSameText(ByRef sTextA As WString, ByRef sTextB As WString) As Boolean
	Return LCase(sTextA) = LCase(sTextB)
End Function

'Reads one identifier (letter, digit, underscore, non ASCII character) from nPos and moves nPos behind it.
'Returns an empty text when there is no identifier.
Private Function FieldDeclReadIdent(ByRef sText As WString, ByRef nPos As Integer) As UString
	Dim nStart As Integer = nPos
	While nPos <= Len(sText)
		If FieldDeclIsIdentChar(sText[nPos - 1]) Then
			nPos += 1
		Else
			Exit While
		End If
	Wend
	Dim sRes As UString
	If nPos > nStart Then sRes = Mid(sText, nStart, nPos - nStart)
	Return sRes
End Function

'Reads the type after As: it may have a namespace, Const, a Ptr / Pointer suffix and the * length of a fixed length string
Private Function FieldDeclReadType(ByRef sText As WString, ByRef nPos As Integer, ByRef bPointer As Boolean, ByRef bFixedLen As Boolean) As UString
	Dim sType As UString
	Dim sWord As UString
	FieldDeclSkipSpaces sText, nPos
	sWord = FieldDeclReadIdent(sText, nPos)
	If FieldDeclSameText(sWord, "const") Then
		FieldDeclSkipSpaces sText, nPos
		sWord = FieldDeclReadIdent(sText, nPos)
	End If
	sType = sWord
	Do While nPos <= Len(sText) AndAlso sText[nPos - 1] = 46      'namespace: My.Sys.Forms.Label
		sType &= "."
		nPos += 1
		sType &= FieldDeclReadIdent(sText, nPos)
	Loop
	Do
		Dim nSavePos As Integer = nPos
		FieldDeclSkipSpaces sText, nPos
		sWord = FieldDeclReadIdent(sText, nPos)
		If FieldDeclSameText(sWord, "ptr") OrElse FieldDeclSameText(sWord, "pointer") Then
			bPointer = True
		Else
			nPos = nSavePos
			Exit Do
		End If
	Loop
	Dim nBeforeStar As Integer = nPos
	FieldDeclSkipSpaces sText, nPos
	If nPos <= Len(sText) AndAlso sText[nPos - 1] = 42 Then      '* length: fixed length string
		bFixedLen = True
		nPos += 1
		FieldDeclSkipSpaces sText, nPos
		sWord = FieldDeclReadIdent(sText, nPos)
	Else
		nPos = nBeforeStar
	End If
	Return sType
End Function

'nPos points to "=": skips the initializer and stops at the comma, the line comment or the end of the line behind it
Private Sub FieldDeclSkipInitializer(ByRef sText As WString, ByRef nPos As Integer)
	Dim nDepth As Integer = 0
	Dim bInQuote As Boolean = False
	Do While nPos <= Len(sText)
		Dim nChar As Integer = sText[nPos - 1]
		If bInQuote Then
			If nChar = 34 Then bInQuote = False
		ElseIf nChar = 34 Then
			bInQuote = True
		ElseIf nChar = 40 Then
			nDepth += 1
		ElseIf nChar = 41 Then
			If nDepth > 0 Then nDepth -= 1
		ElseIf (nChar = 44 AndAlso nDepth = 0) OrElse nChar = 39 Then
			Exit Do
		End If
		nPos += 1
	Loop
End Sub

'Keywords that start a declaration of another scope in the type first form ("Static As Integer x"): a line that
'starts with one of them is no Dim-less field of a Type body
Private Function FieldDeclIsDeclKeyword(ByRef sWord As UString) As Boolean
	Return FieldDeclSameText(sWord, "static") OrElse FieldDeclSameText(sWord, "redim") OrElse FieldDeclSameText(sWord, "common") OrElse _
		FieldDeclSameText(sWord, "const") OrElse FieldDeclSameText(sWord, "shared") OrElse FieldDeclSameText(sWord, "extern")
End Function

'Parses one field declaration line (it may end with a line comment). Returns the number of variables that
'can be a control; 0 when the line is no field declaration or none of its variables can be a control.
'bLegacy is True for the "Dim name As type" style and for the Dim-less style "name As type" (both take one field
'per line inside a Type body) and False for the "Dim As type name" style.
Function FieldDeclParse(ByRef sLine As WString, Vars() As FieldDeclVar, ByRef bLegacy As Boolean) As Integer
	Dim nCount As Integer = 0
	Dim nPos As Integer = 1
	Dim nLen As Integer = Len(sLine)
	Dim sWord As UString
	Dim sDefaultType As UString
	Dim bDefaultPointer As Boolean = False
	Dim bDefaultFixedLen As Boolean = False
	Dim bNoDim As Boolean = False
	bLegacy = False
	Erase Vars
	FieldDeclSkipSpaces sLine, nPos
	Dim nFirstPos As Integer = nPos
	Dim nWordPos As Integer
	sWord = FieldDeclReadIdent(sLine, nPos)
	If FieldDeclSameText(sWord, "dim") Then
		FieldDeclSkipSpaces sLine, nPos
		nWordPos = nPos
		sWord = FieldDeclReadIdent(sLine, nPos)
		If nPos = nWordPos Then Return 0                                                   'nothing behind Dim
		If FieldDeclSameText(sWord, "shared") OrElse FieldDeclSameText(sWord, "static") Then Return 0    'not a type member
		If FieldDeclSameText(sWord, "as") Then
			sDefaultType = FieldDeclReadType(sLine, nPos, bDefaultPointer, bDefaultFixedLen)
		Else
			bLegacy = True
			nPos = nWordPos
		End If
	Else
		'No Dim: "name As type" is a legal field declaration inside a Type body. A line that starts with a
		'keyword (Static As Integer x) belongs to another scope
		If FieldDeclIsDeclKeyword(sWord) Then Return 0
		bNoDim = True
		nPos = nFirstPos
	End If
	Dim nLastSep As Integer = 0       'position of the comma before the declaration being read
	Dim bHasType As Boolean = False   'a type was read behind a name ("name As type")
	Do
		FieldDeclSkipSpaces sLine, nPos
		If nPos > nLen Then Exit Do
		Dim nDeclStart As Integer = nPos
		Dim sType As UString = sDefaultType
		Dim bPointer As Boolean = bDefaultPointer
		Dim bFixedLen As Boolean = bDefaultFixedLen
		Dim sName As UString
		Dim nNamePos As Integer = 0
		Dim nNameLen As Integer = 0
		nWordPos = nPos
		sWord = FieldDeclReadIdent(sLine, nPos)
		If FieldDeclSameText(sWord, "as") Then                 'the type is written before the name: Dim As T a, b As U
			sType = FieldDeclReadType(sLine, nPos, bPointer, bFixedLen)
			FieldDeclSkipSpaces sLine, nPos
			nWordPos = nPos
			sWord = FieldDeclReadIdent(sLine, nPos)
		End If
		If nPos = nWordPos Then Exit Do                       'no name can be read: incomplete declaration
		nNamePos = nWordPos
		nNameLen = nPos - nWordPos
		sName = sWord
		FieldDeclSkipSpaces sLine, nPos
		If nPos <= nLen AndAlso sLine[nPos - 1] = 40 Then     '( array bounds, kept in the name
			Dim nBoundsStart As Integer = nPos
			Dim nDepth As Integer = 0
			Do While nPos <= nLen
				Dim nChar As Integer = sLine[nPos - 1]
				nPos += 1
				If nChar = 40 Then
					nDepth += 1
				ElseIf nChar = 41 Then
					nDepth -= 1
					If nDepth = 0 Then Exit Do
				End If
			Loop
			sName &= Mid(sLine, nBoundsStart, nPos - nBoundsStart)
		End If
		Dim nAfterName As Integer = nPos
		FieldDeclSkipSpaces sLine, nPos
		sWord = FieldDeclReadIdent(sLine, nPos)
		If FieldDeclSameText(sWord, "as") Then                 'the type behind the name
			sType = FieldDeclReadType(sLine, nPos, bPointer, bFixedLen)
			bHasType = True
		Else
			nPos = nAfterName
		End If
		Dim nAfterType As Integer = nPos
		FieldDeclSkipSpaces sLine, nPos
		If nPos <= nLen AndAlso sLine[nPos - 1] = 61 Then     '= initializer
			FieldDeclSkipInitializer sLine, nPos
		Else
			nPos = nAfterType
		End If
		Dim bIsControlType As Boolean = False
		If Len(sType) > 0 Then
			If bPointer = False Then
				If bFixedLen = False Then
					Dim sTypeLower As WString = LCase(sType)
					bIsControlType = (sTypeLower <> "string") AndAlso (sTypeLower <> "wstring") AndAlso (sTypeLower <> "zstring") AndAlso (sTypeLower <> "ustring")
				End If
			End If
		End If
		If bIsControlType Then
			Dim nDeclEnd As Integer = nPos
			While nDeclEnd > nDeclStart AndAlso (sLine[nDeclEnd - 2] = 32 OrElse sLine[nDeclEnd - 2] = 9)
				nDeclEnd -= 1
			Wend
			nCount += 1
			ReDim Preserve Vars(nCount - 1)
			With Vars(nCount - 1)
				.Name = sName
				.TypeName = sType
				.NamePos = nNamePos
				.NameLen = nNameLen
				.DeclStart = nDeclStart
				.DeclEnd = nDeclEnd - 1
				.SepBefore = nLastSep
				.SepAfter = 0
			End With
		End If
		FieldDeclSkipSpaces sLine, nPos
		If nPos > nLen OrElse sLine[nPos - 1] <> 44 Then Exit Do     'no comma behind: the declaration ends here
		If bNoDim Then
			Erase Vars
			Return 0                                              'the Dim-less style takes one field per line
		End If
		If nCount > 0 Then
			If Vars(nCount - 1).SepAfter = 0 Then Vars(nCount - 1).SepAfter = nPos
		End If
		nLastSep = nPos
		nPos += 1
	Loop
	If bNoDim Then
		'Only spaces or a line comment may stand behind the declaration: anything else makes the line another
		'statement (the end of a Sub header, a second declaration behind a colon)
		FieldDeclSkipSpaces sLine, nPos
		If nPos <= nLen AndAlso sLine[nPos - 1] <> 39 Then
			Erase Vars
			Return 0
		End If
		bLegacy = bHasType
	End If
	Return nCount
End Function

'Removes sName from the declaration line. A plain variable is passed by its name; an element of a control array
'with its index (e.g. opt(3)), and then only the element at the upper bound can be removed (the upper bound
'is decreased by one). Returns the rewritten line, or an empty text when the line has no declaration left:
'the caller deletes the line.
Function FieldDeclRemoveName(ByRef sLine As WString, ByRef sName As WString) As UString
	Dim aVars() As FieldDeclVar
	Dim bLegacy As Boolean = False
	Dim nCount As Integer = FieldDeclParse(sLine, aVars(), bLegacy)
	Dim sBase As WString = sName
	Dim sIndex As WString = ""
	Dim nPosL As Integer = InStr(sName, "(")
	If nPosL > 0 Then
		Dim nPosR As Integer = InStr(nPosL, sName, ")")
		sBase = Mid(sName, 1, nPosL - 1)
		sIndex = Trim(Mid(sName, nPosL + 1, nPosR - nPosL - 1))
	End If
	For nIdx As Integer = 0 To nCount - 1
		Dim sVarBase As WString = Mid(sLine, aVars(nIdx).NamePos, aVars(nIdx).NameLen)
		If LCase(sVarBase) = LCase(sBase) Then
			If InStr(aVars(nIdx).Name, "(") > 0 Then
				Dim nBoundsStart As Integer = aVars(nIdx).NamePos + aVars(nIdx).NameLen + 1
				Dim nBoundsEnd As Integer = aVars(nIdx).NamePos + Len(aVars(nIdx).Name) - 1
				Dim sBounds As WString = Mid(sLine, nBoundsStart, nBoundsEnd - nBoundsStart)
				Dim nPosTo As Integer = InStr(LCase(sBounds), " to ")
				If nPosTo = 0 OrElse Len(sIndex) = 0 Then Return sLine
				If Val(sIndex) <> Val(Trim(Mid(sBounds, nPosTo + 4))) Then Return sLine
				Return Mid(sLine, 1, nBoundsStart - 1) & Mid(sBounds, 1, nPosTo + 3) & Trim(Str(Val(sIndex) - 1)) & Mid(sLine, nBoundsEnd)
			ElseIf sIndex = "" Then
				With aVars(nIdx)
					If .SepBefore > 0 Then
						Return Mid(sLine, 1, .SepBefore - 1) & Mid(sLine, .DeclEnd + 1)
					ElseIf .SepAfter > 0 Then
						Return Mid(sLine, 1, .DeclStart - 1) & LTrim(Mid(sLine, .SepAfter + 1))
					Else
						Return ""
					End If
				End With
			End If
		End If
	Next
	Return sLine
End Function

'Renames the variable sOld of the declaration line to sNew (the whole name must match; a control array keeps its parentheses)
Function FieldDeclRenameName(ByRef sLine As WString, ByRef sOld As WString, ByRef sNew As WString) As UString
	Dim aVars() As FieldDeclVar
	Dim bLegacy As Boolean = False
	Dim nCount As Integer = FieldDeclParse(sLine, aVars(), bLegacy)
	Dim sRes As WString = sLine
	For nIdx As Integer = nCount - 1 To 0 Step -1       'from the end, so the positions in front do not move
		Dim sVarBase As WString = Mid(sRes, aVars(nIdx).NamePos, aVars(nIdx).NameLen)
		If LCase(sVarBase) = LCase(sOld) Then
			sRes = Mid(sRes, 1, aVars(nIdx).NamePos - 1) & sNew & Mid(sRes, aVars(nIdx).NamePos + aVars(nIdx).NameLen)
		End If
	Next
	Return sRes
End Function

'Creates one new field declaration line in the given style (FieldDeclDimAs, FieldDeclDimName or FieldDeclNameOnly)
Function FieldDeclNewLine(ByRef sType As WString, ByRef sName As WString, ByVal nStyle As Integer) As UString
	Select Case nStyle
	Case FieldDeclDimName
		Return "Dim " & sName & " As " & sType
	Case FieldDeclNameOnly
		Return sName & " As " & sType
	Case Else
		Return "Dim As " & sType & " " & sName
	End Select
End Function

'Whether the line is a field declaration without the Dim keyword ("name As type"). The test is strict, so the
'continuation line of a Sub header is never taken for a field
Function FieldDeclIsBareLine(ByRef sLine As WString) As Boolean
	Dim aVars() As FieldDeclVar
	Dim bLegacy As Boolean = False
	Dim nPos As Integer = 1
	FieldDeclSkipSpaces sLine, nPos
	If FieldDeclSameText(FieldDeclReadIdent(sLine, nPos), "dim") Then Return False
	Return FieldDeclParse(sLine, aVars(), bLegacy) > 0
End Function

'Whether one of the variables of the line has the type sType (case insensitive)
Function FieldDeclHasType(ByRef sLine As WString, ByRef sType As WString) As Boolean
	Dim aVars() As FieldDeclVar
	Dim bLegacy As Boolean = False
	Dim nCount As Integer = FieldDeclParse(sLine, aVars(), bLegacy)
	For nIdx As Integer = 0 To nCount - 1
		Dim sVarType As WString = aVars(nIdx).TypeName
		If LCase(sVarType) = LCase(sType) Then Return True
	Next
	Return False
End Function
