'#########################################################
'#  frmRenameSymbol.frm                                  #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################

#include once "frmRenameSymbol.bi"

Dim Shared As frmRenameSymbol fRenameSymbol
pfRenameSymbol = @fRenameSymbol

'#Region "Form"
	Constructor frmRenameSymbol
		With This
			.Name = "frmRenameSymbol"
			.Text = ML("Rename Symbol")
			#ifdef __USE_GTK__
				.Icon.LoadFromFile(ExePath & "/Resources/VisualFBEditor.ico")
			#else
				.Icon.LoadFromResourceID(1)
			#endif
			.MinimizeBox = False
			.BorderStyle = FormBorderStyle.Sizable
			.StartPosition = FormStartPosition.CenterParent
			.DefaultButton = @cmdRename
			.CancelButton = @cmdCancel
			.OnShow = @_Form_Show
			.Designer = @This
			.SetBounds 0, 0, 760, 460
		End With
		' lblOld
		With lblOld
			.Name = "lblOld"
			.Text = ML("Name") & ":"
			.SetBounds 10, 13, 90, 16
			.Parent = @This
		End With
		' txtOld
		With txtOld
			.Name = "txtOld"
			.ReadOnly = True
			.TabIndex = 0
			.SetBounds 100, 10, 230, 21
			.Parent = @This
		End With
		' lblNew
		With lblNew
			.Name = "lblNew"
			.Text = ML("New Name") & ":"
			.SetBounds 10, 41, 90, 16
			.Parent = @This
		End With
		' txtNew
		With txtNew
			.Name = "txtNew"
			.TabIndex = 1
			.SetBounds 100, 38, 230, 21
			.Parent = @This
		End With
		' lblScope
		With lblScope
			.Name = "lblScope"
			.Text = ML("Scope") & ":"
			.SetBounds 350, 13, 60, 16
			.Parent = @This
		End With
		' cboScope
		With cboScope
			.Name = "cboScope"
			.Style = cbDropDownList
			.TabIndex = 2
			.AddItem ML("Procedure")
			.AddItem ML("Module")
			.AddItem ML("Open Files")
			.AddItem ML("Project")
			.AddItem ML("Selection")
			.AddItem ML("Project and included files")
			.SetBounds 410, 10, 200, 21
			.OnSelected = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer), @_cboScope_Selected)
			.Designer = @This
			.Parent = @This
		End With
		' chkText
		With chkText
			.Name = "chkText"
			.Text = ML("Also in comments and strings")
			.TabIndex = 3
			.SetBounds 350, 40, 260, 18
			.OnClick = @_chkText_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdFind
		With cmdFind
			.Name = "cmdFind"
			.Text = ML("&Find")
			.TabIndex = 4
			.SetBounds 630, 9, 104, 24
			.Anchor.Right = AnchorStyle.asAnchor
			.OnClick = @_cmdFind_Click
			.Designer = @This
			.Parent = @This
		End With
		' lvResults
		With lvResults
			.Name = "lvResults"
			.TabIndex = 5
			.CheckBoxes = True
			.FullRowSelect = True
			.SetBounds 10, 70, 724, 270
			.Columns.Add ML("Line Text"), , 330, cfLeft
			.Columns.Add ML("Line"), , 50, cfRight
			.Columns.Add ML("Column"), , 55, cfRight
			.Columns.Add ML("File"), , 200, cfLeft
			.Columns.Add ML("Declaration"), , 250, cfLeft
			.Anchor.Top = AnchorStyle.asAnchor
			.Anchor.Left = AnchorStyle.asAnchor
			.Anchor.Right = AnchorStyle.asAnchor
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnItemActivate = @_lvResults_ItemActivate
			.Designer = @This
			.Parent = @This
		End With
		' lblInfo
		With lblInfo
			.Name = "lblInfo"
			.Text = ""
			.SetBounds 10, 346, 724, 40
			.Anchor.Left = AnchorStyle.asAnchor
			.Anchor.Right = AnchorStyle.asAnchor
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Bottom = AnchorStyle.asAnchor
			.Parent = @This
		End With
		' tmrFind
		With tmrFind
			.Name = "tmrFind"
			.Interval = 10
			.Designer = @This
			.OnTimer = @_tmrFind_Timer
			.Parent = @This
		End With
		' cmdCheckAll
		With cmdCheckAll
			.Name = "cmdCheckAll"
			.Text = ML("Check All")
			.TabIndex = 6
			.SetBounds 10, 392, 110, 24
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnClick = @_cmdCheckAll_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdUncheckAll
		With cmdUncheckAll
			.Name = "cmdUncheckAll"
			.Text = ML("Uncheck All")
			.TabIndex = 7
			.SetBounds 126, 392, 110, 24
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnClick = @_cmdUncheckAll_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdRename
		With cmdRename
			.Name = "cmdRename"
			.Text = ML("&Rename")
			.TabIndex = 8
			.Default = True
			.SetBounds 520, 392, 104, 24
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Left = AnchorStyle.asNone
			.Anchor.Right = AnchorStyle.asAnchor
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnClick = @_cmdRename_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdCancel
		With cmdCancel
			.Name = "cmdCancel"
			.Text = ML("&Cancel")
			.TabIndex = 9
			.SetBounds 630, 392, 104, 24
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Left = AnchorStyle.asNone
			.Anchor.Right = AnchorStyle.asAnchor
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnClick = @_cmdCancel_Click
			.Designer = @This
			.Parent = @This
		End With
	End Constructor

	Private Sub frmRenameSymbol._cmdFind_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fRenameSymbol.FindOccurrences
	End Sub

	Private Sub frmRenameSymbol._cmdRename_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fRenameSymbol.RenameChecked
	End Sub

	Private Sub frmRenameSymbol._cmdCancel_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fRenameSymbol.ModalResult = ModalResults.Cancel
		fRenameSymbol.CloseForm
	End Sub

	Private Sub frmRenameSymbol._cmdCheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fRenameSymbol.CheckAll True
	End Sub

	Private Sub frmRenameSymbol._cmdUncheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fRenameSymbol.CheckAll False
	End Sub

	Private Sub frmRenameSymbol._Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		'The search runs after the form is drawn: in a big project it takes time. The check boxes of the list can be set
		'only when its window is made
		With fRenameSymbol
			.lvResults.ListItems.Clear
			.lblInfo.Text = ML("Searching") & "..."
			.txtNew.SelectAll
			.txtNew.SetFocus
			.tmrFind.Enabled = True
		End With
	End Sub

	Private Sub frmRenameSymbol._tmrFind_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As TimerComponent)
		With fRenameSymbol
			.tmrFind.Enabled = False
			If Not .Visible Then Exit Sub
			.Cursor = crWait
			.FindOccurrences
			.Cursor = 0
			.txtNew.SetFocus
		End With
	End Sub

	Private Sub frmRenameSymbol._lvResults_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		With fRenameSymbol
			If ItemIndex < 0 OrElse ItemIndex >= .OccCount Then Exit Sub
			Dim As TabWindow Ptr tb = GetTab(.Occs(ItemIndex).FileName)
			'A closed file is opened
			If tb = 0 Then tb = AddTab(.Occs(ItemIndex).FileName)
			If tb = 0 Then Exit Sub
			tb->SelectTab
			tb->txtCode.SetSelection .Occs(ItemIndex).iLine, .Occs(ItemIndex).iLine, .Occs(ItemIndex).iChar, .Occs(ItemIndex).iChar + Len(.OldName)
		End With
	End Sub

	Private Sub frmRenameSymbol._cboScope_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		If fRenameSymbol.Visible Then fRenameSymbol.FindOccurrences
	End Sub

	Private Sub frmRenameSymbol._chkText_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		If fRenameSymbol.Visible Then fRenameSymbol.FindOccurrences
	End Sub
'#End Region

Function RenameIsIdentChar(c As Integer) As Boolean
	Return (c >= 48 AndAlso c <= 57) OrElse (c >= 65 AndAlso c <= 90) OrElse (c >= 97 AndAlso c <= 122) OrElse c = 95
End Function

Private Function RenameIsIdentStart(c As Integer) As Boolean
	Return (c >= 65 AndAlso c <= 90) OrElse (c >= 97 AndAlso c <= 122) OrElse c = 95
End Function

Function RenameIsValidName(ByRef sName As WString) As Boolean
	If Len(sName) = 0 OrElse Not RenameIsIdentStart(sName[0]) Then Return False
	For i As Integer = 1 To Len(sName) - 1
		If Not RenameIsIdentChar(sName[i]) Then Return False
	Next
	Return sName <> "_"
End Function

'Finds the whole words sWord (case is not looked at) in a line of FreeBASIC code.
'The depth of the block comments (/' '/) goes from line to line in iDepth.
'Kinds: 0 - code, 1 - after "." or "->", 2 - in a comment or a string
Private Sub RenameScanLine(ByRef sLine As WString, ByRef sWord As WString, ByRef iDepth As Integer, Positions() As Integer, Kinds() As Integer, ByRef iCount As Integer)
	Dim As Integer n = Len(sLine), wl = Len(sWord), i, j, k, c
	Dim As Boolean bString, bEscape, bLineComment, bStatementStart = True, bText
	Dim As UString sWordL = LCase(sWord)
	iCount = 0
	Do While i < n
		c = sLine[i]
		If iDepth > 0 Then
			If c = 47 AndAlso i + 1 < n AndAlso sLine[i + 1] = 39 Then iDepth += 1: i += 2: Continue Do
			If c = 39 AndAlso i + 1 < n AndAlso sLine[i + 1] = 47 Then iDepth -= 1: i += 2: Continue Do
		ElseIf bString Then
			If c = 34 Then
				If i + 1 < n AndAlso sLine[i + 1] = 34 Then i += 2: Continue Do
				bString = False: i += 1: Continue Do
			ElseIf bEscape AndAlso c = 92 Then
				i += 2: Continue Do
			End If
		ElseIf Not bLineComment Then
			If c = 39 Then bLineComment = True: i += 1: Continue Do
			If c = 47 AndAlso i + 1 < n AndAlso sLine[i + 1] = 39 Then iDepth = 1: i += 2: Continue Do
			If c = 34 Then
				bString = True: bEscape = i > 0 AndAlso sLine[i - 1] = 33
				bStatementStart = False: i += 1: Continue Do
			End If
			If c = 38 AndAlso i + 1 < n AndAlso InStr("hHoObB", WChr(sLine[i + 1])) > 0 Then
				'&H, &O and &B numbers
				i += 2
				Do While i < n AndAlso RenameIsIdentChar(sLine[i]): i += 1: Loop
				bStatementStart = False: Continue Do
			End If
			If c >= 48 AndAlso c <= 57 Then
				'Numbers as 1e5, 10ul, 1.5
				Do While i < n AndAlso (RenameIsIdentChar(sLine[i]) OrElse sLine[i] = 46): i += 1: Loop
				bStatementStart = False: Continue Do
			End If
			If c = 58 Then bStatementStart = True: i += 1: Continue Do
		End If
		bText = CBool(iDepth > 0) OrElse bString OrElse bLineComment
		If RenameIsIdentStart(c) Then
			j = i
			Do While j < n AndAlso RenameIsIdentChar(sLine[j]): j += 1: Loop
			If (Not bText) AndAlso bStatementStart AndAlso j - i = 3 AndAlso LCase(Mid(sLine, i + 1, 3)) = "rem" Then
				bLineComment = True: i = j: Continue Do
			End If
			If j - i = wl AndAlso (i = 0 OrElse Not RenameIsIdentChar(sLine[i - 1])) AndAlso LCase(Mid(sLine, i + 1, wl)) = sWordL Then
				If iCount > UBound(Positions) Then
					ReDim Preserve Positions(iCount * 2 + 7)
					ReDim Preserve Kinds(iCount * 2 + 7)
				End If
				Positions(iCount) = i
				If bText Then
					Kinds(iCount) = 2
				Else
					k = i - 1
					Do While k >= 0 AndAlso (sLine[k] = 32 OrElse sLine[k] = 9): k -= 1: Loop
					If k >= 0 AndAlso (sLine[k] = 46 OrElse (sLine[k] = 62 AndAlso k > 0 AndAlso sLine[k - 1] = 45)) Then
						Kinds(iCount) = 1
					Else
						Kinds(iCount) = 0
					End If
				End If
				iCount += 1
			End If
			If Not bText Then bStatementStart = False
			i = j: Continue Do
		End If
		If (Not bText) AndAlso c <> 32 AndAlso c <> 9 Then bStatementStart = False
		i += 1
	Loop
End Sub

Function RenameIsCodeFile(ByRef FileName As WString) As Boolean
	Dim As UString sExt = LCase(Mid(FileName, InStrRev(FileName, ".") + 1))
	Return sExt = "bas" OrElse sExt = "bi" OrElse sExt = "frm" OrElse sExt = "inc" OrElse sExt = "rpt"
End Function

Private Function RenameResolveAt(ec As EditControl Ptr, iLine As Integer, iChar As Integer, wl As Integer) As TypeElement Ptr
	Dim As TypeElement Ptr te, teOld, teTypeOld
	Dim As String OldTypeName
	ec->Content.GetLeftArgTypeName(iLine, iChar + wl, te, teOld, teTypeOld, OldTypeName)
	'The parser may give the type of something else
	If te <> 0 AndAlso LCase(Trim(te->Name)) <> LCase(Mid(ec->Lines(iLine), iChar + 1, wl)) Then Return 0
	Return te
End Function

'The same declaration can be in more than one list (of the file, of the project and of the included files)
Function RenameIsTypeName(te As TypeElement Ptr) As Boolean
	Select Case te->ElementType
	Case E_Type, E_Class, E_Union, E_Constructor, E_Destructor: Return True
	End Select
	Return False
End Function

'A name after "As" is the name of a type, not of a field of the type around it
Private Function RenameAfterAs(ByRef sLine As WString, iChar As Integer) As Boolean
	Dim As Integer i = iChar - 1
	While i >= 0 AndAlso (sLine[i] = 32 OrElse sLine[i] = 9)
		i -= 1
	Wend
	If i < 1 OrElse (sLine[i] <> 83 AndAlso sLine[i] <> 115) OrElse (sLine[i - 1] <> 65 AndAlso sLine[i - 1] <> 97) Then Return False
	Return i < 2 OrElse Not RenameIsIdentChar(sLine[i - 2])
End Function

Private Function RenameSameDeclaration(te1 As TypeElement Ptr, te2 As TypeElement Ptr) As Boolean
	If te1 = 0 OrElse te2 = 0 Then Return False
	If te1 = te2 Then Return True
	'The parser gives the constructor for the name of a type in some places: the constructors, the destructor and the type are one name
	If RenameIsTypeName(te1) AndAlso RenameIsTypeName(te2) AndAlso (CBool(te1->ElementType = E_Constructor) OrElse CBool(te1->ElementType = E_Destructor) OrElse CBool(te2->ElementType = E_Constructor) OrElse CBool(te2->ElementType = E_Destructor)) Then
		Return LCase(Trim(te1->Name)) = LCase(Trim(te2->Name))
	End If
	Return CBool(LCase(Trim(te1->Name)) = LCase(Trim(te2->Name))) AndAlso CBool(te1->StartLine = te2->StartLine) AndAlso EqualPaths(te1->FileName, te2->FileName)
End Function

'The closed files: the IDE keeps their declarations in the global lists, with their files and lines
Private Sub RenameFindInList(pList As WStringOrStringList Ptr, ByRef sName As WString, ByRef FileName As WString, iLine As Integer, teTarget As TypeElement Ptr, ByRef teAt As TypeElement Ptr, ByRef teAny As TypeElement Ptr)
	If pList = 0 Then Exit Sub
	Dim As Integer Idx = pList->IndexOf(sName)
	If Idx < 0 Then Exit Sub
	For i As Integer = Idx To pList->Count - 1
		If LCase(pList->Item(i)) <> LCase(sName) Then Exit For
		Dim As TypeElement Ptr te = pList->Object(i)
		If te = 0 Then Continue For
		If te->StartLine = iLine AndAlso EqualPaths(te->FileName, FileName) Then teAt = te: Exit Sub
		If teAny = 0 OrElse RenameSameDeclaration(te, teTarget) Then teAny = te
	Next
End Sub

'The declaration at this place, or the global declaration of the name (the one of teTarget, if it is one of them)
'The lists of the project (as the parser looks: first them, then the ones of all files)
Private Function RenameResolveClosed(ByRef sName As WString, ByRef FileName As WString, iLine As Integer, teTarget As TypeElement Ptr, pProject As GlobalTypeElements Ptr) As TypeElement Ptr
	Dim As TypeElement Ptr teAt, teAny
	Dim As WStringOrStringList Ptr Lists(11) = {pGlobalArgs, pGlobalFunctions, pGlobalTypes, pGlobalEnums, pGlobalDefines, pGlobalNamespaces}
	If pProject <> 0 Then
		Lists(6) = @pProject->Args: Lists(7) = @pProject->Functions: Lists(8) = @pProject->Types
		Lists(9) = @pProject->Enums: Lists(10) = @pProject->Defines: Lists(11) = @pProject->Namespaces
	End If
	For k As Integer = 0 To 11
		RenameFindInList Lists(k), sName, FileName, iLine, teTarget, teAt, teAny
		If teAt <> 0 Then Return teAt
	Next
	Return teAny
End Function

'Is there a variable of this name that the procedures see: Dim Shared, Common Shared, Extern
Private Function RenameIsShared(ByRef sName As WString, pProject As GlobalTypeElements Ptr) As Boolean
	Dim As WStringOrStringList Ptr Lists(1) = {pGlobalArgs}
	If pProject <> 0 Then Lists(1) = @pProject->Args
	For k As Integer = 0 To 1
		If Lists(k) = 0 Then Continue For
		Dim As Integer Idx = Lists(k)->IndexOf(sName)
		If Idx < 0 Then Continue For
		For i As Integer = Idx To Lists(k)->Count - 1
			If LCase(Lists(k)->Item(i)) <> LCase(sName) Then Exit For
			Dim As TypeElement Ptr te = Lists(k)->Object(i)
			If te = 0 Then Continue For
			Select Case te->ElementType
			Case E_SharedVariable, E_CommonVariable, E_ExternVariable: Return True
			End Select
		Next
	Next
	Return False
End Function

'The first line of a procedure (with its body)
Private Function RenameIsProcHeader(ByRef sTrim As WString) As Boolean
	Dim As UString s = sTrim, sRest
	If StartsWith(s, "private ") Then
		s = LTrim(Mid(s, 9))
	ElseIf StartsWith(s, "public ") Then
		s = LTrim(Mid(s, 8))
	End If
	Dim As String Keywords(5) = {"sub ", "function ", "property ", "operator ", "constructor ", "destructor "}
	For k As Integer = 0 To 5
		If StartsWith(s, Keywords(k)) Then
			sRest = LTrim(Mid(s, Len(Keywords(k)) + 1))
			'"Function = Value" is the result of the function
			Return Not StartsWith(sRest, "=")
		End If
	Next
	Return False
End Function

Private Function RenameIsProcEnd(ByRef sTrim As WString) As Boolean
	Return StartsWith(sTrim, "end sub") OrElse StartsWith(sTrim, "end function") OrElse StartsWith(sTrim, "end property") OrElse StartsWith(sTrim, "end operator") OrElse StartsWith(sTrim, "end constructor") OrElse StartsWith(sTrim, "end destructor")
End Function

'The name of a type after "As" from iFrom (1-based): "As TPoint", "As TPoint Ptr", "As NS.TPoint"
Private Function RenameTypeAfterAs(ByRef sL As WString, iFrom As Integer) As UString
	Dim As Integer i = iFrom - 1, n = Len(sL), j
	If i < n AndAlso sL[i] = 40 Then
		'An array: "Items(Any) As TPoint"
		Do While i < n
			If sL[i] = 40 Then j += 1
			If sL[i] = 41 Then j -= 1
			i += 1
			If j = 0 Then Exit Do
		Loop
	End If
	Do While i < n AndAlso (sL[i] = 32 OrElse sL[i] = 9): i += 1: Loop
	If i + 2 > n OrElse LCase(Mid(sL, i + 1, 2)) <> "as" Then Return ""
	i += 2
	If i < n AndAlso RenameIsIdentChar(sL[i]) Then Return ""
	Do While i < n AndAlso (sL[i] = 32 OrElse sL[i] = 9): i += 1: Loop
	j = i
	Do While j < n AndAlso (RenameIsIdentChar(sL[j]) OrElse sL[j] = 46): j += 1: Loop
	Return Mid(sL, i + 1, j - i)
End Function

'A declaration of the name in a statement of a procedure: Dim, Static, Var, ReDim, Const, or "For i As Integer" (bFor)
Private Function RenameStatementDeclPos(ByRef sL As WString, ByRef sWordL As WString, ByRef bFor As Boolean, ByRef bReDim As Boolean) As Integer
	Dim As Integer i, j, k, c, n = Len(sL), iParen
	Dim As Boolean bNew = True, bDecl, bValue
	Dim As UString sName
	bFor = False
	bReDim = False
	Do While i < n
		c = sL[i]
		If c = 39 Then Exit Do 'A comment
		If c = 34 Then
			i += 1
			Do While i < n AndAlso sL[i] <> 34: i += 1: Loop
		ElseIf RenameIsIdentChar(c) Then
			j = i
			Do While j < n AndAlso RenameIsIdentChar(sL[j]): j += 1: Loop
			sName = Mid(sL, i + 1, j - i)
			If bNew Then
				bNew = False
				bFor = CBool(sName = "for")
				bReDim = CBool(sName = "redim")
				bDecl = bFor OrElse bReDim OrElse CBool(sName = "dim") OrElse CBool(sName = "static") OrElse CBool(sName = "var") OrElse CBool(sName = "const")
			ElseIf bDecl AndAlso CBool(iParen = 0) AndAlso Not bValue AndAlso CBool(sName = sWordL) AndAlso Not RenameAfterAs(sL, i) Then
				k = i - 1
				Do While k >= 0 AndAlso (sL[k] = 32 OrElse sL[k] = 9): k -= 1: Loop
				'Not a member and not the length in "String * N"; "For i = 0 To 5" declares nothing
				If CBool(sL[k] <> 46) AndAlso CBool(sL[k] <> 62) AndAlso CBool(sL[k] <> 42) AndAlso (CBool(Not bFor) OrElse CBool(RenameTypeAfterAs(sL, j + 1) <> "")) Then Return i + 1
			End If
			i = j: Continue Do
		ElseIf c = 40 OrElse c = 123 Then
			iParen += 1
		ElseIf c = 41 OrElse c = 125 Then
			iParen -= 1
		ElseIf iParen = 0 Then
			Select Case c
			Case 58: bNew = True: bDecl = False: bFor = False: bReDim = False: bValue = False 'The next statement
			Case 61: bValue = True
			Case 44: bValue = False 'The next name
			End Select
		End If
		i += 1
	Loop
	bFor = False
	bReDim = False
	Return 0
End Function

'Counts the For blocks of a line in iDepth; gives True when the first of them is closed
Private Function RenameForCloses(ByRef sL As WString, ByRef iDepth As Integer) As Boolean
	Dim As Integer i, j, c, n = Len(sL), iParen
	Dim As Boolean bNew = True, bNext
	Dim As UString sName
	Do While i < n
		c = sL[i]
		If c = 39 Then Exit Do
		If c = 34 Then
			i += 1
			Do While i < n AndAlso sL[i] <> 34: i += 1: Loop
		ElseIf RenameIsIdentChar(c) Then
			j = i
			Do While j < n AndAlso RenameIsIdentChar(sL[j]): j += 1: Loop
			If bNew Then
				bNew = False
				sName = Mid(sL, i + 1, j - i)
				bNext = CBool(sName = "next")
				If sName = "for" Then iDepth += 1
				If bNext Then
					iDepth -= 1
					If iDepth <= 0 Then Return True
				End If
			End If
			i = j: Continue Do
		ElseIf c = 40 Then
			iParen += 1
		ElseIf c = 41 Then
			iParen -= 1
		ElseIf c = 58 AndAlso iParen = 0 Then
			bNew = True: bNext = False
		ElseIf c = 44 AndAlso bNext Then
			'"Next j, i"
			iDepth -= 1
			If iDepth <= 0 Then Return True
		End If
		i += 1
	Loop
	Return False
End Function

'A declaration of the name in a procedure: in a statement, or a parameter in the first line
Private Function RenameLocalDeclPos(ByRef sLine As WString, ByRef sWordL As WString, bHeader As Boolean) As Integer
	Dim As UString sL = LCase(sLine)
	Dim As Integer iStart, iPos, k, wl = Len(sWordL)
	Dim As Boolean bFor, bReDim
	If Not bHeader Then Return RenameStatementDeclPos(sL, sWordL, bFor, bReDim)
	iStart = InStr(sL, "(")
	If iStart = 0 Then Return 0
	iPos = InStr(iStart, sL, sWordL)
	Do While iPos > 0
		If (CBool(iPos = 1) OrElse Not RenameIsIdentChar(sL[iPos - 2])) AndAlso (CBool(iPos + wl > Len(sL)) OrElse Not RenameIsIdentChar(sL[iPos + wl - 1])) AndAlso Not RenameAfterAs(sLine, iPos - 1) Then
			k = iPos - 2
			Do While k >= 0 AndAlso (sL[k] = 32 OrElse sL[k] = 9): k -= 1: Loop
			'A parameter: after "(", "," or ByRef, ByVal, Const
			If CBool(k >= 0) AndAlso (CBool(sL[k] = 40) OrElse CBool(sL[k] = 44) OrElse EndsWith(Left(sL, k + 1), "byref") OrElse EndsWith(Left(sL, k + 1), "byval") OrElse EndsWith(Left(sL, k + 1), "const")) Then Return iPos
		End If
		iPos = InStr(iPos + wl, sL, sWordL)
	Loop
	Return 0
End Function

Private Function RenameDeclaresLocal(ByRef sLine As WString, ByRef sWordL As WString, bHeader As Boolean) As Boolean
	Return RenameLocalDeclPos(sLine, sWordL, bHeader) > 0
End Function

'The line iDecl declares the name, and the declaration is seen at iLine: the one of a For only up to its Next
'bShared: there is a shared variable of this name, ReDim resizes it and declares nothing
Private Function RenameLocalSeen(Lines() As UString, iDecl As Integer, iLine As Integer, ByRef sWordL As WString, bHeader As Boolean, bShared As Boolean) As Boolean
	If bHeader Then Return RenameDeclaresLocal(Lines(iDecl), sWordL, True)
	Dim As UString sL = LCase(Lines(iDecl))
	Dim As Boolean bFor, bReDim
	Dim As Integer iDepth
	If RenameStatementDeclPos(sL, sWordL, bFor, bReDim) = 0 Then Return False
	If bReDim AndAlso bShared Then Return False
	If bFor Then
		For i As Integer = iDecl To iLine - 1
			sL = LCase(Lines(i))
			If RenameForCloses(sL, iDepth) Then Return False
		Next
	End If
	Return True
End Function

'The type of a local name: "Dim p As TPoint", "Dim As TPoint p", "ByRef p As TPoint" in the first line of the procedure
Private Function RenameLocalType(ByRef sLine As WString, ByRef sWordL As WString, bHeader As Boolean) As UString
	Dim As Integer iPos = RenameLocalDeclPos(sLine, sWordL, bHeader), iAs
	If iPos = 0 Then Return ""
	Dim As UString sL = LCase(sLine), sType = RenameTypeAfterAs(sL, iPos + Len(sWordL))
	If sType = "" AndAlso Not bHeader Then
		'"Dim As TPoint a, b": the type is before the names
		iAs = InStr(sL, " as ")
		If iAs > 0 AndAlso iAs < iPos Then sType = RenameTypeAfterAs(sL, iAs + 1)
	End If
	Return sType
End Function

'The name of the type from the first line of a type: "Type TPoint", "Private Type TPoint Extends Object"
Private Function RenameTypeHeaderName(ByRef sTrim As WString) As UString
	Dim As UString s = sTrim
	If StartsWith(s, "private ") Then
		s = LTrim(Mid(s, 9))
	ElseIf StartsWith(s, "public ") Then
		s = LTrim(Mid(s, 8))
	End If
	Dim As Integer i = InStr(s, " ")
	If i = 0 Then Return ""
	s = LTrim(Mid(s, i + 1), Any !"\t ")
	i = 0
	Do While i < Len(s) AndAlso RenameIsIdentChar(s[i]): i += 1: Loop
	Return Left(s, i)
End Function

'The type of the procedure in its first line: "Sub TPoint.Move(...)", "Constructor TPoint"
Private Function RenameProcOwner(ByRef sLine As WString) As UString
	Dim As UString s = LTrim(LCase(sLine), Any !"\t ")
	If StartsWith(s, "private ") Then
		s = LTrim(Mid(s, 9))
	ElseIf StartsWith(s, "public ") Then
		s = LTrim(Mid(s, 8))
	End If
	Dim As Boolean bConstructor = StartsWith(s, "constructor ") OrElse StartsWith(s, "destructor ")
	Dim As Integer i = InStr(s, " ")
	If i = 0 Then Return ""
	s = LTrim(Mid(s, i + 1), Any !"\t ")
	i = InStr(s, "(")
	If i > 0 Then s = Left(s, i - 1)
	i = InStr(s, " ")
	If i > 0 Then s = Left(s, i - 1)
	If bConstructor Then Return s
	i = InStrRev(s, ".")
	If i = 0 Then Return ""
	Return Left(s, i - 1)
End Function

'The names before "." or "->" at iChar, from the right to the left: "a.b(i)->c.Name" gives c, b, a. "" is the object of a block With.
'The result is their count, 0: it is not a chain of names
Private Function RenameLeftNames(ByRef sLine As WString, iChar As Integer, Names() As UString) As Integer
	Dim As Integer k = iChar - 1, e, n, iDepth
	Do
		Do While k >= 0 AndAlso (sLine[k] = 32 OrElse sLine[k] = 9): k -= 1: Loop
		If k >= 0 AndAlso sLine[k] = 46 Then
			k -= 1
		ElseIf k >= 1 AndAlso sLine[k] = 62 AndAlso sLine[k - 1] = 45 Then
			k -= 2
		Else
			Return n
		End If
		If n > UBound(Names) Then ReDim Preserve Names(n * 2 + 3)
		If k < 0 OrElse CBool(CBool(sLine[k] <> 41) AndAlso CBool(sLine[k] <> 93) AndAlso Not RenameIsIdentChar(sLine[k])) Then
			Names(n) = ""
			Return IIf(k >= 0 AndAlso sLine[k] = 46, 0, n + 1) '".." is not With
		End If
		'An element of an array, a call
		Do While k >= 0 AndAlso (sLine[k] = 41 OrElse sLine[k] = 93)
			iDepth = 0
			Do While k >= 0
				Select Case sLine[k]
				Case 41, 93: iDepth += 1
				Case 40, 91: iDepth -= 1
				Case 34
					k -= 1
					Do While k >= 0 AndAlso sLine[k] <> 34: k -= 1: Loop
				End Select
				k -= 1
				If iDepth = 0 Then Exit Do
			Loop
		Loop
		e = k
		Do While k >= 0 AndAlso RenameIsIdentChar(sLine[k]): k -= 1: Loop
		If e = k Then Return 0
		Names(n) = LCase(Mid(sLine, k + 2, e - k))
		n += 1
	Loop
End Function

'The line of the block With around iLine, or -1
Private Function RenameWithLine(Lines() As UString, iLine As Integer) As Integer
	Dim As Integer iDepth
	For i As Integer = iLine - 1 To 0 Step -1
		Dim As UString s = LCase(Trim(Lines(i), Any !"\t "))
		If StartsWith(s, "end with") Then
			iDepth += 1
		ElseIf StartsWith(s, "with ") Then
			If iDepth = 0 Then Return i
			iDepth -= 1
		ElseIf RenameIsProcEnd(s) Then
			Return -1
		End If
	Next
	Return -1
End Function

'"My.Sys.Forms.Form Ptr" -> "form": the types are in the lists without the namespace
Private Function RenameTypeOnly(ByRef sType As WString) As UString
	Dim As UString s = LCase(Trim(sType))
	If InStr(s, " ") > 0 Then s = Left(s, InStr(s, " ") - 1)
	Return Mid(s, InStrRev(s, ".") + 1)
End Function

'The member of a type in the lists: the one at iLine of FileName, or (iLine < 0) the first one, also of the types that it extends
Private Function RenameFindMember(ByRef sType As WString, ByRef sName As WString, ByRef FileName As WString, iLine As Integer, pProject As GlobalTypeElements Ptr) As TypeElement Ptr
	Dim As WStringOrStringList Ptr Lists(2) = {pGlobalTypes, 0, pComps}
	Dim As UString sLook = sType, sBase
	If pProject <> 0 Then Lists(1) = @pProject->Types
	For n As Integer = 0 To 15
		sBase = ""
		For k As Integer = 0 To 2
			If Lists(k) = 0 Then Continue For
			Dim As Integer Idx = Lists(k)->IndexOf(sLook)
			If Idx < 0 Then Continue For
			For i As Integer = Idx To Lists(k)->Count - 1
				If LCase(Lists(k)->Item(i)) <> LCase(sLook) Then Exit For
				Dim As TypeElement Ptr teType = Lists(k)->Object(i)
				If teType = 0 Then Continue For
				For j As Integer = 0 To teType->Elements.Count - 1
					If LCase(teType->Elements.Item(j)) <> LCase(sName) Then Continue For
					Dim As TypeElement Ptr te = teType->Elements.Object(j)
					If te = 0 Then Continue For
					If iLine < 0 OrElse (te->StartLine = iLine AndAlso EqualPaths(te->FileName, FileName)) Then Return te
				Next
				If sBase = "" Then sBase = RenameTypeOnly(teType->TypeName)
			Next
		Next
		If iLine >= 0 OrElse sBase = "" OrElse sBase = LCase(sLook) Then Return 0
		sLook = sBase
	Next
	Return 0
End Function

'The type of the object before "." or "->" at iChar of the text, which is in the line iLine of a closed file (FileLines)
Function frmRenameSymbol.LeftType(ByRef sText As WString, iChar As Integer, iLine As Integer, iProcStart As Integer, ByRef FileName As WString, iDepth As Integer = 0) As UString
	Dim As UString Names(Any), sName, sType, sOwner
	Dim As TypeElement Ptr te
	Dim As GlobalTypeElements Ptr pProject = tbStart->txtCode.Content.Globals
	Dim As Integer n = RenameLeftNames(sText, iChar, Names())
	If n = 0 OrElse iDepth > 8 Then Return ""
	sName = Names(n - 1)
	If iProcStart >= 0 Then sOwner = RenameTypeOnly(RenameProcOwner(FileLines(iProcStart)))
	If sName = "" Then
		Dim As Integer iWith = RenameWithLine(FileLines(), iLine)
		If iWith < 0 Then Return ""
		Dim As UString s = Mid(Trim(FileLines(iWith), Any !"\t "), 6)
		If InStr(s, "'") > 0 Then s = ..Left(s, InStr(s, "'") - 1)
		s = Trim(s, Any !"\t *")
		sType = LeftType(s & ".", Len(s) + 1, iWith, iProcStart, FileName, iDepth + 1)
	ElseIf sName = "this" Then
		sType = sOwner
	Else
		If iProcStart >= 0 Then
			Dim As Boolean bShared = RenameIsShared(sName, pProject)
			For j As Integer = iProcStart To iLine
				If RenameLocalSeen(FileLines(), j, iLine, sName, j = iProcStart, bShared) Then sType = RenameLocalType(FileLines(j), sName, j = iProcStart)
				If sType <> "" Then Exit For
			Next
		End If
		If sType = "" Then
			'A member without "This.", then a global name
			If sOwner <> "" Then te = RenameFindMember(sOwner, sName, FileName, -1, pProject)
			If te = 0 Then te = RenameResolveClosed(sName, FileName, -1, 0, pProject)
			If te <> 0 Then sType = te->TypeName
		End If
	End If
	For i As Integer = n - 2 To 0 Step -1
		If sType = "" Then Return ""
		te = RenameFindMember(RenameTypeOnly(sType), Names(i), FileName, -1, pProject)
		If te = 0 Then Return ""
		sType = te->TypeName
	Next
	Return RenameTypeOnly(sType)
End Function

Function frmRenameSymbol.ScanEditor(ec As EditControl Ptr, ByRef FileName As WString, ByRef sWord As WString, bRecord As Boolean, bIncludeText As Boolean, Line1 As Integer, Char1 As Integer, Line2 As Integer, Char2 As Integer) As Integer
	Dim As Integer Positions(Any), Kinds(Any), iDepth, iCount, iFound, wl = Len(sWord), nLines, iTypeDepth, iTypeAdd, iProcStart = -1
	Dim As UString sLine, sTrim, sWordL = LCase(sWord), sTypeName
	Dim As Boolean bParsed, bShared
	If bRecord AndAlso CBool(ec = 0) Then bShared = RenameIsShared(sWord, tbStart->txtCode.Content.Globals)
	'Without an editor: the lines of a closed file in FileLines
	If ec <> 0 Then nLines = ec->LinesCount Else nLines = UBound(FileLines) + 1
	If bRecord AndAlso CBool(teTarget <> 0) AndAlso CBool(ec <> 0) Then
		Dim As TabWindow Ptr tb = GetTab(FileName)
		bParsed = CBool(tb <> 0) AndAlso CBool(@tb->txtCode = ec)
	End If
	For i As Integer = 0 To Min(Line2, nLines - 1)
		If ec <> 0 Then sLine = ec->Lines(i) Else sLine = FileLines(i)
		If bBatch AndAlso iDepth = 0 AndAlso InStr(sLine, "/'") = 0 AndAlso InStr(LCase(sLine), sWordL) = 0 Then
			iCount = 0
		Else
			RenameScanLine sLine, sWord, iDepth, Positions(), Kinds(), iCount
		End If
		If ec = 0 Then
			'The bodies of types and procedures in a closed file, by its text
			iTypeDepth += iTypeAdd: iTypeAdd = 0
			sTrim = LCase(Trim(sLine, Any !"\t "))
			If StartsWith(sTrim, "end type") OrElse StartsWith(sTrim, "end union") OrElse StartsWith(sTrim, "end class") Then
				If iTypeDepth > 0 Then iTypeDepth -= 1
			ElseIf (StartsWith(sTrim, "type ") OrElse StartsWith(sTrim, "union") OrElse StartsWith(sTrim, "class ") OrElse StartsWith(sTrim, "private type ") OrElse StartsWith(sTrim, "public type ")) AndAlso InStr(sTrim, " as ") = 0 Then
				iTypeAdd = 1 'The name of the type is not in its body: the body starts at the next line
				If iTypeDepth = 0 Then sTypeName = RenameTypeHeaderName(sTrim)
			ElseIf RenameIsProcEnd(sTrim) Then
				iProcStart = -1
			ElseIf iTypeDepth = 0 AndAlso RenameIsProcHeader(sTrim) Then
				iProcStart = i
			End If
		End If
		If i < Line1 Then Continue For
		For k As Integer = 0 To iCount - 1
			If i = Line1 AndAlso Positions(k) < Char1 Then Continue For
			If i = Line2 AndAlso Positions(k) + wl > Char2 Then Continue For
			If Kinds(k) = 2 AndAlso Not bIncludeText Then Continue For
			iFound += 1
			If bRecord Then
				'The declaration of the name at this place, as Define finds it: only in the open files, their code is parsed
				Dim As TypeElement Ptr teAt
				Dim As Boolean bLocal
				If bParsed AndAlso Kinds(k) <> 2 Then teAt = RenameResolveAt(ec, i, Positions(k), wl)
				'The parser does not know some places: the name of a type after "As" is looked up in the lists
				If bParsed AndAlso CBool(teAt = 0) AndAlso CBool(Kinds(k) = 0) AndAlso RenameAfterAs(sLine, Positions(k)) Then teAt = RenameResolveClosed(sWord, FileName, i, teTarget, tbStart->txtCode.Content.Globals)
				'A closed file: a local name of its procedure, or a declaration from the global lists
				If CBool(ec = 0) AndAlso CBool(teTarget <> 0) AndAlso CBool(Kinds(k) = 0) AndAlso CBool(iTypeDepth = 0) AndAlso CBool(iTypeAdd = 0 OrElse Positions(k) > InStr(LCase(sLine), "type ")) Then
					'A parameter in a declaration of a procedure
					If (StartsWith(sTrim, "declare ") OrElse StartsWith(sTrim, "private declare ") OrElse StartsWith(sTrim, "public declare ")) AndAlso RenameDeclaresLocal(sLine, sWordL, True) Then
						bLocal = True
					ElseIf iProcStart >= 0 Then
						For j As Integer = iProcStart To i
							If RenameLocalSeen(FileLines(), j, i, sWordL, j = iProcStart, bShared) Then bLocal = True: Exit For
						Next
					End If
					'A member without "This." in a member procedure
					If (Not bLocal) AndAlso CBool(iProcStart >= 0) AndAlso CBool(iProcStart < i) AndAlso Not RenameAfterAs(sLine, Positions(k)) Then
						Dim As UString sOwner = RenameTypeOnly(RenameProcOwner(FileLines(iProcStart)))
						If sOwner <> "" Then teAt = RenameFindMember(sOwner, sWord, FileName, -1, tbStart->txtCode.Content.Globals)
					End If
					If Not bLocal AndAlso CBool(teAt = 0) Then teAt = RenameResolveClosed(sWord, FileName, i, teTarget, tbStart->txtCode.Content.Globals)
				ElseIf CBool(ec = 0) AndAlso CBool(teTarget <> 0) AndAlso CBool(Kinds(k) = 0) AndAlso CBool(iTypeDepth > 0) AndAlso RenameAfterAs(sLine, Positions(k)) Then
					'"Field As TPoint" in the body of a type: the name of a type, not a field
					teAt = RenameResolveClosed(sWord, FileName, i, teTarget, tbStart->txtCode.Content.Globals)
				ElseIf CBool(ec = 0) AndAlso CBool(teTarget <> 0) AndAlso CBool(Kinds(k) = 0) AndAlso CBool(iTypeDepth > 0) AndAlso StartsWith(sTrim, "declare ") AndAlso CBool(InStr(sLine, "(") > 0) AndAlso CBool(Positions(k) >= InStr(sLine, "(")) Then
					'A parameter of a member procedure
					bLocal = RenameDeclaresLocal(sLine, sWordL, True)
				ElseIf CBool(ec = 0) AndAlso CBool(teTarget <> 0) AndAlso CBool(Kinds(k) = 0) AndAlso CBool(iTypeDepth > 0) AndAlso sTypeName <> "" Then
					'A field in the body of a type: its declaration in the type
					teAt = RenameFindMember(sTypeName, sWord, FileName, i, tbStart->txtCode.Content.Globals)
				ElseIf CBool(ec = 0) AndAlso CBool(teTarget <> 0) AndAlso CBool(Kinds(k) = 1) Then
					'"x.Member", "x->Member", "This.Member": the type of x
					Dim As UString sType = LeftType(sLine, Positions(k), i, iProcStart, FileName)
					If sType <> "" Then teAt = RenameFindMember(sType, sWord, FileName, -1, tbStart->txtCode.Content.Globals)
				End If
				Dim As Integer iMatch = 1
				If bBatch Then
					iMatch = BatchMatch(BatchIndex, teAt, bLocal, FileName, i, Kinds(k), CBool(ec = 0))
					If iMatch = 0 Then Continue For
				End If
				If OccCount > UBound(Occs) Then ReDim Preserve Occs(OccCount * 2 + 15)
				Occs(OccCount).FileName = FileName
				Occs(OccCount).iLine = i
				Occs(OccCount).iChar = Positions(k)
				Occs(OccCount).Ordinal = k
				Occs(OccCount).Kind = Kinds(k)
				Occs(OccCount).iItem = IIf(bBatch, BatchIndex, 0)
				Occs(OccCount).bUnknown = CBool(iMatch < 0)
				OccCount += 1
				If bBatch Then Continue For
				lvResults.ListItems.Add Trim(sLine, Any !"\t ")
				With *lvResults.ListItems.Item(lvResults.ListItems.Count - 1)
					.Text(1) = WStr(i + 1)
					.Text(2) = WStr(Positions(k) + 1)
					.Text(3) = FileName
					If bLocal Then
						AnalyzedCount += 1
						.Checked = False
						.Text(4) = ML("Local name") & " (" & GetFileName(FileName) & ", " & WStr(IIf(iProcStart >= 0, iProcStart, i) + 1) & ")"
					ElseIf teAt <> 0 Then
						AnalyzedCount += 1
						.Checked = RenameSameDeclaration(teAt, teTarget)
						.Text(4) = teAt->DisplayName & IIf(teAt->FileName <> "", " (" & GetFileName(teAt->FileName) & ", " & WStr(teAt->StartLine + 1) & ")", "")
					Else
						'A name after "." or "->" is a member of some type: it is renamed only when the name itself is a member
						'In a closed file the type is not known here ("With", "a.b.Member", "f(x).Member"): it can be a member of another type
						.Checked = Kinds(k) <> 1 OrElse (bMember AndAlso CBool(ec <> 0))
						If CBool(Kinds(k) = 1) AndAlso bMember AndAlso CBool(ec = 0) Then UnknownCount += 1
						'A field declared in the body of a type is not the name outside of it
						If .Checked AndAlso CBool(Kinds(k) = 0) AndAlso Not bMember AndAlso Not RenameAfterAs(sLine, Positions(k)) Then
							Dim As EditControlLine Ptr ECLine
							If ec <> 0 Then
								ECLine = ec->Content.Lines.Item(i)
							ElseIf iTypeDepth > 0 Then
								.Checked = False
							End If
							If CBool(ECLine <> 0) AndAlso CBool(ECLine->InConstruction <> 0) Then
								Select Case ECLine->InConstruction->ElementType
								Case E_Type, E_Class, E_Union: .Checked = False
								End Select
							End If
						End If
						If .Checked AndAlso CBool(Kinds(k) <> 2) Then NameOnlyCount += 1
						.Text(4) = IIf(Kinds(k) = 2, "", "?")
					End If
				End With
			End If
		Next
	Next
	Return iFound
End Function

'A name of a file to compare: small letters, one kind of slashes, without "folder/../"
Function RenameFileKey(ByRef FileName As WString) As UString
	Dim As UString sKey = LCase(Replace(FileName, "\", "/"))
	Dim As Integer i = InStr(sKey, "/../"), j
	Do While i > 1
		j = InStrRev(sKey, "/", i - 1)
		If j = 0 Then Exit Do
		sKey = Left(sKey, j) & Mid(sKey, i + 4)
		i = InStr(sKey, "/../")
	Loop
	Return sKey
End Function

'The headers of the compiler are not changed
Private Function RenameIsCompilerFile(ByRef sKey As WString) As Boolean
	Dim As WString Ptr Paths(1) = {Compiler32Path, Compiler64Path}
	For i As Integer = 0 To 1
		If Paths(i) = 0 OrElse *Paths(i) = "" Then Continue For
		Dim As UString sFolder = GetFolderName(GetFullPath(*Paths(i)))
		If sFolder = "" Then Continue For
		If StartsWith(sKey, RenameFileKey(sFolder & "inc/")) Then Return True
		sFolder = GetFolderName(GetFolderName(GetFullPath(*Paths(i))))
		If sFolder <> "" AndAlso StartsWith(sKey, RenameFileKey(sFolder & "include/freebasic/")) Then Return True
	Next
	Return False
End Function

Sub RenameAddFile(ByRef FileName As WString, ByRef Files As WStringList, ByRef Keys As WStringList)
	Dim As UString sKey = RenameFileKey(FileName)
	If Keys.Contains(sKey) Then Exit Sub
	Keys.Add sKey
	Files.Add FileName
End Sub

'The code files of a project
Sub RenameAddNodeFiles(tn As TreeNode Ptr, ByRef Files As WStringList, ByRef Keys As WStringList)
	If tn = 0 Then Exit Sub
	For i As Integer = 0 To tn->Nodes.Count - 1
		If tn->Nodes.Item(i)->ImageKey = "Opened" Then
			RenameAddNodeFiles tn->Nodes.Item(i), Files, Keys
		ElseIf tn->Nodes.Item(i)->Tag <> 0 Then
			Dim As ExplorerElement Ptr ee = tn->Nodes.Item(i)->Tag
			If ee->FileName <> 0 AndAlso RenameIsCodeFile(*ee->FileName) Then RenameAddFile *ee->FileName, Files, Keys
		End If
	Next
End Sub

Function RenameIsProjectNode(tn As TreeNode Ptr) As Boolean
	If tn = 0 OrElse tn->Tag = 0 Then Return False
	Dim As ExplorerElement Ptr ee = tn->Tag
	Return CBool(ee->FileName <> 0) AndAlso EndsWith(LCase(*ee->FileName), ".vfp")
End Function

'The path of a file in #include (code files, not the ones of the compiler), or ""
Private Function RenameIncludePath(ByRef sPath As WString, ByRef FromFile As WString) As UString
	If Not RenameIsCodeFile(sPath) Then Return ""
	Dim As UString sFile = ResolvePath(sPath, FromFile)
	If RenameIsCompilerFile(RenameFileKey(sFile)) OrElse Not FileExists(sFile) Then Return ""
	Return sFile
End Function

'Adds the files that the files of the list include, and the ones that these include (not the ones of the file SkipIndex)
Sub RenameAddIncludes(ByRef Files As WStringList, ByRef Keys As WStringList, SkipIndex As Integer)
	Dim As Integer iFile, n, q, q1, q2, qEnd
	Dim As UString sLine, sFile, sFolder, sPath, sKey
	Dim As WStringList Seen '"folder|path": the same path from the same folder is one file
	Seen.Sorted = True
	Do While iFile < Files.Count
		If iFile = SkipIndex Then iFile += 1: Continue Do
		sFile = Files.Item(iFile)
		sFolder = GetFolderName(sFile)
		Dim As TabWindow Ptr tb = GetTab(sFile)
		Dim As WString Ptr pText
		If tb <> 0 Then
			n = tb->txtCode.LinesCount
		Else
			pText = LoadFromFile(sFile)
			n = IIf(pText = 0, 0, 1)
			q = 1
		End If
		Dim As Integer i
		Do While i < n
			If tb <> 0 Then
				sLine = tb->txtCode.Lines(i)
				i += 1
				If InStr(sLine, "#") = 0 Then Continue Do
			Else
				'Only the lines with "#" of the text
				q = InStr(q, *pText, "#")
				If q = 0 Then Exit Do
				qEnd = InStr(q, *pText, WChr(10))
				If qEnd = 0 Then qEnd = Len(*pText) + 1
				q1 = q - 1
				Do While q1 > 0 AndAlso ((*pText)[q1 - 1] = 32 OrElse (*pText)[q1 - 1] = 9): q1 -= 1: Loop
				If q1 > 0 AndAlso (*pText)[q1 - 1] <> 10 AndAlso (*pText)[q1 - 1] <> 13 Then q += 1: Continue Do
				sLine = Mid(*pText, q, qEnd - q)
				q = qEnd
			End If
			sLine = LTrim(sLine, Any !"\t ")
			If Not StartsWith(LCase(sLine), "#include") Then Continue Do
			q1 = InStr(sLine, """")
			If q1 = 0 Then Continue Do
			q2 = InStr(q1 + 1, sLine, """")
			If q2 = 0 Then Continue Do
			sPath = Mid(sLine, q1 + 1, q2 - q1 - 1)
			sKey = LCase(sFolder & "|" & sPath)
			If Seen.Contains(sKey) Then Continue Do
			Seen.Add sKey
			sPath = RenameIncludePath(sPath, sFile)
			If sPath <> "" Then RenameAddFile sPath, Files, Keys
		Loop
		If pText <> 0 Then _Deallocate(pText)
		iFile += 1
	Loop
End Sub

'The files that the file includes, then (from ProjectFrom) the other files of the project with the files that they include.
'The file itself and SkipFile are not in the list; bFollowSkip - the files that SkipFile includes are
Sub CollectOtherFiles(tnProject As TreeNode Ptr, ByRef FileName As WString, ByRef SkipFile As WString, bFollowSkip As Boolean, Files As WStringList Ptr, ByRef ProjectFrom As Integer)
	Dim As WStringList AllFiles, AllKeys
	Dim As UString sKey = RenameFileKey(FileName), sSkip = RenameFileKey(SkipFile)
	RenameAddFile FileName, AllFiles, AllKeys
	If SkipFile <> "" Then RenameAddFile SkipFile, AllFiles, AllKeys
	RenameAddIncludes AllFiles, AllKeys, IIf(bFollowSkip, -1, 1)
	Dim As Integer nIncluded = AllFiles.Count
	If RenameIsProjectNode(tnProject) Then
		RenameAddNodeFiles tnProject, AllFiles, AllKeys
		RenameAddIncludes AllFiles, AllKeys
	End If
	Files->Clear
	For i As Integer = 0 To AllFiles.Count - 1
		If i = nIncluded Then ProjectFrom = Files->Count
		If AllKeys.Item(i) <> sKey AndAlso AllKeys.Item(i) <> sSkip Then Files->Add AllFiles.Item(i)
	Next
	If nIncluded = AllFiles.Count Then ProjectFrom = Files->Count
End Sub

Function frmRenameSymbol.ScanFile(ByRef FileName As WString, ByRef sWord As WString, bRecord As Boolean, bIncludeText As Boolean) As Integer
	Dim As TabWindow Ptr tb = GetTab(FileName)
	If tb <> 0 Then Return ScanEditor(@tb->txtCode, tb->FileName, sWord, bRecord, bIncludeText, 0, 0, tb->txtCode.LinesCount - 1, &h7FFFFFFF)
	'Only the text: loading into an editor takes much time in a big project
	Dim As WString Ptr pText = LoadFromFile(FileName)
	If pText = 0 Then Return 0
	If InStr(LCase(*pText), LCase(sWord)) = 0 Then _Deallocate(pText): Return 0
	Split(Replace(Replace(*pText, WChr(13, 10), WChr(10)), WChr(13), WChr(10)), WChr(10), FileLines())
	_Deallocate(pText)
	Function = ScanEditor(0, FileName, sWord, bRecord, bIncludeText, 0, 0, UBound(FileLines), &h7FFFFFFF)
	Erase FileLines
End Function

'The files of the scope "Project and included files": the ones of the project and all that they include. The other open projects
'that have the file of the declaration (a library with its own project) are taken too
Sub frmRenameSymbol.CollectFiles
	If ScopeFiles.Count > 0 Then Exit Sub
	Dim As WStringList ScopeKeys
	If RenameIsProjectNode(MainNode) Then RenameAddNodeFiles MainNode, ScopeFiles, ScopeKeys
	RenameAddFile tbStart->FileName, ScopeFiles, ScopeKeys
	RenameAddIncludes ScopeFiles, ScopeKeys
	If teTarget = 0 OrElse teTarget->FileName = "" Then Exit Sub
	Dim As UString sDecl = RenameFileKey(teTarget->FileName)
	For i As Integer = 0 To ptvExplorer->Nodes.Count - 1
		Dim As TreeNode Ptr tn = ptvExplorer->Nodes.Item(i)
		If tn = MainNode OrElse Not RenameIsProjectNode(tn) Then Continue For
		Dim As WStringList Files, FileKeys
		RenameAddNodeFiles tn, Files, FileKeys
		RenameAddIncludes Files, FileKeys
		If Not FileKeys.Contains(sDecl) Then Continue For
		For j As Integer = 0 To Files.Count - 1
			RenameAddFile Files.Item(j), ScopeFiles, ScopeKeys
		Next
	Next
End Sub

'Is the declaration in the places of the scope? If not, renaming the places leaves the declaration with the old name
Function frmRenameSymbol.DeclarationOutside As Boolean
	If teTarget = 0 OrElse teTarget->FileName = "" Then Return False
	Dim As UString sDecl = RenameFileKey(teTarget->FileName), sLast
	Select Case cboScope.ItemIndex
	Case 0
		Return sDecl <> RenameFileKey(tbStart->FileName) OrElse teTarget->StartLine < ProcStartLine OrElse teTarget->StartLine > ProcEndLine
	Case 4
		Return sDecl <> RenameFileKey(tbStart->FileName) OrElse teTarget->StartLine < SelStartLine OrElse teTarget->StartLine > SelEndLine
	End Select
	For k As Integer = 0 To OccCount - 1
		If k = 0 OrElse Occs(k).FileName <> sLast Then
			sLast = Occs(k).FileName
			If RenameFileKey(sLast) = sDecl Then Return False
		End If
	Next
	Return True
End Function

'Counts (and with bRecord adds to the list) the places of sWord in the scope
Function frmRenameSymbol.ScanScope(ByRef sWord As WString, bRecord As Boolean, bIncludeText As Boolean) As Integer
	Dim As Integer iFound
	Dim As Boolean bOpenFiles
	Select Case cboScope.ItemIndex
	Case 0
		iFound = ScanEditor(@tbStart->txtCode, tbStart->FileName, sWord, bRecord, bIncludeText, ProcStartLine, 0, ProcEndLine, &h7FFFFFFF)
	Case 1
		iFound = ScanEditor(@tbStart->txtCode, tbStart->FileName, sWord, bRecord, bIncludeText, 0, 0, tbStart->txtCode.LinesCount - 1, &h7FFFFFFF)
	Case 4
		If SelStartLine <> SelEndLine OrElse SelStartChar <> SelEndChar Then
			iFound = ScanEditor(@tbStart->txtCode, tbStart->FileName, sWord, bRecord, bIncludeText, SelStartLine, SelStartChar, SelEndLine, SelEndChar)
		End If
	Case 3
		Dim As ExplorerElement Ptr ee
		If MainNode <> 0 Then ee = MainNode->Tag
		If CBool(ee <> 0) AndAlso CBool(ee->FileName <> 0) AndAlso EndsWith(LCase(*ee->FileName), ".vfp") Then
			Dim As WStringList Files, ScopeKeys
			RenameAddNodeFiles MainNode, Files, ScopeKeys
			For i As Integer = 0 To Files.Count - 1
				iFound += ScanFile(Files.Item(i), sWord, bRecord, bIncludeText)
			Next
		Else
			'No project: the open files
			bOpenFiles = True
		End If
	Case 5
		CollectFiles
		For i As Integer = 0 To ScopeFiles.Count - 1
			iFound += ScanFile(ScopeFiles.Item(i), sWord, bRecord, bIncludeText)
		Next
	Case Else
		bOpenFiles = True
	End Select
	If bOpenFiles Then
		Dim As TabWindow Ptr tb
		For j As Integer = 0 To TabPanels.Count - 1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
			For i As Integer = 0 To ptabCode->TabCount - 1
				tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
				If tb <> tbStart AndAlso Not RenameIsCodeFile(tb->FileName) Then Continue For
				iFound += ScanEditor(@tb->txtCode, tb->FileName, sWord, bRecord, bIncludeText, 0, 0, tb->txtCode.LinesCount - 1, &h7FFFFFFF)
			Next
		Next
	End If
	Return iFound
End Function

Private Function RenameFindIn(pList As WStringOrStringList Ptr, ByRef sNameL As WString, bMembers As Boolean) As TypeElement Ptr
	Dim As TypeElement Ptr te
	If pList = 0 Then Return 0
	For i As Integer = 0 To pList->Count - 1
		te = pList->Object(i)
		If te = 0 Then Continue For
		If LCase(Trim(te->Name)) <> sNameL AndAlso LCase(Trim(pList->Item(i))) <> sNameL Then Continue For
		'Methods and fields of the types are not in the way of a name outside of them
		If (Not bMembers) AndAlso te->OwnerTypeName <> "" Then Continue For
		Return te
	Next
	Return 0
End Function

'The local declaration of the name at the line of the cursor: in the blocks around the line and in its procedure
Function frmRenameSymbol.FindLocal(ByRef sNameL As WString) As TypeElement Ptr
	Dim As TypeElement Ptr te
	Dim As EditControlLine Ptr ECLine = tbStart->txtCode.Content.Lines.Item(SelEndLine)
	If ECLine <> 0 Then
		Dim As ConstructionBlock Ptr cb = ECLine->InConstructionBlock
		Do While cb <> 0
			Select Case cb->ConstructionIndex
			Case C_Type, C_Union, C_Class, C_Enum: Exit Do
			End Select
			te = RenameFindIn(@cb->Elements, sNameL, True)
			If te <> 0 Then Return te
			cb = cb->InConstructionBlock
		Loop
	End If
	If teProcedure <> 0 Then Return RenameFindIn(@teProcedure->Elements, sNameL, True)
	Return 0
End Function

'Gives the reasons why the new name may not be good; bError: it cannot be used at all
Function frmRenameSymbol.CheckNewName(ByRef sNew As WString, ByRef bError As Boolean) As UString
	Dim As UString sResult, sNewL = LCase(sNew)
	bError = False
	If sNew = "" Then Return ""
	If Not RenameIsValidName(sNew) Then
		bError = True
		Return ML("The new name is not a valid name") & ": " & sNew
	End If
	If sNewL = LCase(OldName) Then Return ""
	If (pkeywords1 <> 0 AndAlso pkeywords1->Contains(sNew)) OrElse (pkeywords2 <> 0 AndAlso pkeywords2->Contains(sNew)) Then
		sResult = ML("The new name is a keyword") & ". "
	End If
	Dim As TypeElement Ptr te
	te = FindLocal(sNewL)
	If te = 0 Then
		With tbStart->txtCode.Content
			te = RenameFindIn(@.Functions, sNewL, bMember)
			If te = 0 Then te = RenameFindIn(@.Types, sNewL, bMember)
			If te = 0 Then te = RenameFindIn(@.Enums, sNewL, bMember)
			If te = 0 Then te = RenameFindIn(@.Args, sNewL, bMember)
			If te = 0 Then te = RenameFindIn(@.Defines, sNewL, bMember)
			If te = 0 Then te = RenameFindIn(@.LineLabels, sNewL, bMember)
		End With
	End If
	If te = 0 Then te = RenameFindIn(pGlobalFunctions, sNewL, bMember)
	If te = 0 Then te = RenameFindIn(pGlobalTypes, sNewL, bMember)
	If te = 0 Then te = RenameFindIn(pGlobalEnums, sNewL, bMember)
	If te = 0 Then te = RenameFindIn(pGlobalArgs, sNewL, bMember)
	If te = 0 Then te = RenameFindIn(pGlobalDefines, sNewL, bMember)
	If te = 0 Then te = RenameFindIn(pGlobalNamespaces, sNewL, bMember)
	If te = 0 Then te = RenameFindIn(pComps, sNewL, bMember)
	If te <> 0 Then
		sResult &= ML("The new name is declared already") & ": " & te->DisplayName
		If te->FileName <> "" Then sResult &= " (" & GetFileName(te->FileName) & ", " & ML("Line") & " " & WStr(te->StartLine + 1) & ")"
		sResult &= ". "
	End If
	Dim As Integer iUsed = ScanScope(sNew, False, False)
	If iUsed > 0 Then sResult &= ML("The new name is used in the scope already") & ": " & WStr(iUsed) & ". "
	Return sResult
End Function

Sub frmRenameSymbol.FindOccurrences
	If tbStart = 0 Then Exit Sub
	lvResults.ListItems.Clear
	OccCount = 0
	AnalyzedCount = 0
	NameOnlyCount = 0
	UnknownCount = 0
	ReDim Occs(15)
	Dim As Integer iFound = ScanScope(OldName, True, chkText.Checked)
	Dim As Integer iFiles
	For k As Integer = 0 To OccCount - 1
		If k = 0 OrElse Occs(k).FileName <> Occs(k - 1).FileName Then iFiles += 1
	Next
	Dim As UString sInfo = ML("Found") & ": " & WStr(iFound) & ", " & ML("files") & ": " & WStr(iFiles) & "."
	If teTarget <> 0 Then
		sInfo &= " " & ML("Declaration") & ": " & teTarget->DisplayName & "."
		If NameOnlyCount > 0 Then sInfo &= " " & ML("Places checked only by name (closed files or not analyzed)") & ": " & WStr(NameOnlyCount) & "."
	ElseIf Not bMember Then
		sInfo &= " " & ML("The places after ""."" or ""->"" are not checked: they are members of types") & "."
	End If
	If DeclarationOutside Then sInfo &= " " & ML("The declaration is outside of the scope") & ": " & teTarget->FileName & "."
	If cboScope.ItemIndex = 3 Then
		For i As Integer = 0 To ptvExplorer->Nodes.Count - 1
			If ptvExplorer->Nodes.Item(i) <> MainNode AndAlso RenameIsProjectNode(ptvExplorer->Nodes.Item(i)) Then
				sInfo &= " " & ML("The other open projects are not searched") & "."
				Exit For
			End If
		Next
	End If
	If UnknownCount > 0 Then sInfo &= " " & ML("Not checked, the type is not known (closed files)") & ": " & WStr(UnknownCount) & "."
	Dim As Boolean bError
	Dim As UString sCheck = CheckNewName(Trim(txtNew.Text), bError)
	If sCheck <> "" Then sInfo &= WChr(13, 10) & sCheck
	lblInfo.Text = sInfo
End Sub

Sub frmRenameSymbol.CheckAll(Value As Boolean)
	For i As Integer = 0 To lvResults.ListItems.Count - 1
		lvResults.ListItems.Item(i)->Checked = Value
	Next
End Sub

Private Function RenameWriteBytes(ByRef FileName As WString, ByRef sBytes As String) As Boolean
	Dim As Integer ff = FreeFile_, iSize
	If Open(FileName For Output As #ff) <> 0 Then CloseFile_(ff): Return False
	CloseFile_(ff)
	ff = FreeFile_
	If Open(FileName For Binary Access Read Write As #ff) <> 0 Then CloseFile_(ff): Return False
	If Len(sBytes) > 0 Then Put #ff, , sBytes
	iSize = LOF(ff)
	CloseFile_(ff)
	Return iSize = Len(sBytes)
End Function

'Renames the checked places iFirst..iLast of one closed file in the file itself: only the bytes of the names change, the encoding
'and the ends of the lines stay. False: nothing was changed (UTF-16, UTF-32, or the file can not be read or written)
Function frmRenameSymbol.RenameOnDisk(iFirst As Integer, iLast As Integer, bChecked() As Boolean, ByRef iRenamed As Integer, ByRef iSkipped As Integer) As Boolean
	Dim As UString FileName = Occs(iFirst).FileName, sWide
	Dim As String sBytes, sOut, sLine
	Dim As Integer ff = FreeFile_, n, i, j, iLine, iDepth, iCount, iDone, iMissed, k = iFirst, kEnd, iItem, iLineDepth
	Dim As Integer Positions(Any), Kinds(Any)
	If Open(FileName For Binary Access Read As #ff) <> 0 Then CloseFile_(ff): Return False
	n = LOF(ff)
	If n > 0 Then sBytes = Space(n): Get #ff, , sBytes
	CloseFile_(ff)
	If n = 0 OrElse InStr(sBytes, Chr(0)) > 0 OrElse ..Left(sBytes, 2) = Chr(255, 254) OrElse ..Left(sBytes, 2) = Chr(254, 255) Then Return False
	Do While i < n AndAlso k <= iLast
		'The line without its end; each byte is one character of sWide: the letters of a name are in ASCII
		j = i
		Do While j < n AndAlso sBytes[j] <> 10 AndAlso sBytes[j] <> 13: j += 1: Loop
		sLine = Mid(sBytes, i + 1, j - i)
		sWide = WSpace(j - i)
		For m As Integer = 0 To j - i - 1
			sWide[m] = sLine[m]
		Next
		iLineDepth = iDepth
		iItem = Occs(k).iItem
		RenameScanLine sWide, BatchItems(iItem).sOld, iDepth, Positions(), Kinds(), iCount
		If Occs(k).iLine = iLine Then
			kEnd = k
			Do While kEnd < iLast AndAlso Occs(kEnd + 1).iLine = iLine: kEnd += 1: Loop
			For m As Integer = kEnd To k Step -1
				If Not bChecked(m) Then Continue For
				If Occs(m).iItem <> iItem Then
					'Another name of the same line
					Dim As Integer iDepthOf = iLineDepth
					iItem = Occs(m).iItem
					RenameScanLine sWide, BatchItems(iItem).sOld, iDepthOf, Positions(), Kinds(), iCount
				End If
				If Occs(m).Ordinal >= iCount Then iMissed += 1: Continue For
				sLine = ..Left(sLine, Positions(Occs(m).Ordinal)) & Str(BatchItems(iItem).sNew) & Mid(sLine, Positions(Occs(m).Ordinal) + Len(BatchItems(iItem).sOld) + 1)
				iDone += 1
			Next
			k = kEnd + 1
		End If
		If j < n Then
			sLine &= Chr(sBytes[j])
			If sBytes[j] = 13 AndAlso j + 1 < n AndAlso sBytes[j + 1] = 10 Then sLine &= Chr(10): j += 1
			j += 1
		End If
		sOut &= sLine
		i = j
		iLine += 1
	Loop
	For m As Integer = k To iLast
		If bChecked(m) Then iMissed += 1
	Next
	sOut &= Mid(sBytes, i + 1)
	If iDone > 0 Then
		'First a copy next to the file: it stays if the file itself can not be written
		Dim As UString TempName = FileName & ".rename.tmp"
		If Not RenameWriteBytes(TempName, sOut) Then Kill TempName: Return False
		If AutoCreateBakFiles Then FileCopy FileName, GetBakFileName(FileName)
		If Not RenameWriteBytes(FileName, sOut) Then
			If FileLen(FileName) = n Then Kill TempName
			Return False
		End If
		Kill TempName
	End If
	iRenamed += iDone
	iSkipped += iMissed
	Return True
End Function

Sub RenameReloadFiles(ByRef DiskFiles As WStringList)
	'The declarations of the files changed on the disk are read again, as after a save in the editor
	For i As Integer = 0 To DiskFiles.Count - 1
		If Not IncludeFilesContains(DiskFiles.Item(i)) Then Continue For
		RemoveGlobalTypeElements DiskFiles.Item(i)
		ThreadCounter(ThreadCreate_(@LoadOnlyFilePathOverwrite, AddLoadPath(DiskFiles.Item(i)), LoadThreadStack))
	Next
End Sub

'Renames the checked places of Occs: each one from BatchItems(iItem).sOld to BatchItems(iItem).sNew. The places of one file are
'together and in the order of the text
Sub frmRenameSymbol.ApplyChecked(bChecked() As Boolean, ByRef DiskFiles As WStringList, ByRef iRenamed As Integer, ByRef iSkipped As Integer, ByRef iFiles As Integer)
	Dim As Integer kEnd, wl
	Dim As TabWindow Ptr tb
	Dim As UString sLine
	Dim As Integer k = 0
	Do While k < OccCount
		'The places of one file come one after another
		kEnd = k
		Do While kEnd + 1 < OccCount AndAlso Occs(kEnd + 1).FileName = Occs(k).FileName: kEnd += 1: Loop
		Dim As Boolean bAny
		For m As Integer = k To kEnd
			If bChecked(m) Then bAny = True: Exit For
		Next
		If bAny Then
			tb = GetTab(Occs(k).FileName)
			If tb = 0 AndAlso RenameOnDisk(k, kEnd, bChecked(), iRenamed, iSkipped) Then
				DiskFiles.Add Occs(k).FileName
				iFiles += 1
				k = kEnd + 1
				Continue Do
			End If
			'UTF-16 or the file can not be written: in the editor
			If tb = 0 Then tb = AddTab(Occs(k).FileName, , , True)
			If tb = 0 Then
				For m As Integer = k To kEnd
					If bChecked(m) Then iSkipped += 1
				Next
			Else
				tb->txtCode.Changing "Rename"
				'From the end, so that the places before do not move
				For m As Integer = kEnd To k Step -1
					If Not bChecked(m) Then Continue For
					If Occs(m).iLine >= tb->txtCode.LinesCount Then iSkipped += 1: Continue For
					sLine = tb->txtCode.Lines(Occs(m).iLine)
					wl = Len(BatchItems(Occs(m).iItem).sOld)
					If LCase(Mid(sLine, Occs(m).iChar + 1, wl)) <> LCase(BatchItems(Occs(m).iItem).sOld) Then iSkipped += 1: Continue For
					tb->txtCode.ReplaceLine Occs(m).iLine, ..Left(sLine, Occs(m).iChar) & BatchItems(Occs(m).iItem).sNew & Mid(sLine, Occs(m).iChar + wl + 1)
					iRenamed += 1
				Next
				tb->txtCode.Changed "Rename"
				tb->FormDesign
				tb->txtCode.PaintControl True
				iFiles += 1
			End If
		End If
		k = kEnd + 1
	Loop
End Sub

'Finds the places of the names of BatchItems in the files; BatchMatch says which of the places are taken. The places that are found
'are in Occs, bUnknown: a place of the name that may be of another declaration
Sub frmRenameSymbol.BatchScan(tb As TabWindow Ptr, ByRef Files As WStringList)
	Dim As Integer iFirst, n
	Dim As UString sLow
	Dim As Boolean bSplit
	tbStart = tb
	teTarget = @teBatch
	bBatch = True
	OccCount = 0
	ReDim Occs(15)
	For i As Integer = 0 To Files.Count - 1
		Dim As TabWindow Ptr tbFile = GetTab(Files.Item(i))
		Dim As WString Ptr pText
		iFirst = OccCount
		If tbFile = 0 Then
			pText = LoadFromFile(Files.Item(i))
			If pText = 0 Then Continue For
			sLow = LCase(*pText)
			bSplit = False
		End If
		For k As Integer = 0 To UBound(BatchItems)
			BatchIndex = k
			OldName = BatchItems(k).sOld
			teBatch.Name = OldName
			teBatch.FileName = BatchItems(k).FileName
			teBatch.StartLine = BatchItems(k).iLine
			teBatch.ElementType = BatchItems(k).ElementType
			If tbFile <> 0 Then
				ScanEditor @tbFile->txtCode, tbFile->FileName, OldName, True, False, 0, 0, tbFile->txtCode.LinesCount - 1, &h7FFFFFFF
			ElseIf InStr(sLow, LCase(OldName)) > 0 Then
				If Not bSplit Then
					bSplit = True
					Split(Replace(Replace(*pText, WChr(13, 10), WChr(10)), WChr(13), WChr(10)), WChr(10), FileLines())
				End If
				ScanEditor 0, Files.Item(i), OldName, True, False, 0, 0, UBound(FileLines), &h7FFFFFFF
			End If
		Next
		If pText <> 0 Then _Deallocate(pText)
		Erase FileLines
		'The places were found name by name: in the order of the text now (by the indexes, the strings are copied once)
		n = OccCount - iFirst
		If n > 1 Then
			Dim As Integer Order(n - 1), iGap = n \ 2, j, t
			For k As Integer = 0 To n - 1: Order(k) = iFirst + k: Next
			Do While iGap > 0
				For k As Integer = iGap To n - 1
					t = Order(k)
					j = k
					Do While j >= iGap
						With Occs(Order(j - iGap))
							If .iLine < Occs(t).iLine OrElse (.iLine = Occs(t).iLine AndAlso .iChar <= Occs(t).iChar) Then Exit Do
						End With
						Order(j) = Order(j - iGap)
						j -= iGap
					Loop
					Order(j) = t
				Next
				iGap \= 2
			Loop
			Dim As RenameOccurrence Sorted(n - 1)
			For k As Integer = 0 To n - 1: Sorted(k) = Occs(Order(k)): Next
			For k As Integer = 0 To n - 1: Occs(iFirst + k) = Sorted(k): Next
		End If
	Next
	bBatch = False
	teTarget = 0
	teProcedure = 0
End Sub

Sub frmRenameSymbol.RenameChecked
	Dim As UString sNew = Trim(txtNew.Text)
	If sNew = "" OrElse sNew = OldName Then
		txtNew.SetFocus
		Exit Sub
	End If
	Dim As Boolean bError
	Dim As UString sCheck = CheckNewName(sNew, bError)
	If bError Then
		MsgBox sCheck, ML("Rename Symbol"), mtWarning
		txtNew.SetFocus
		Exit Sub
	End If
	Dim As Integer iChecked
	For k As Integer = 0 To Min(OccCount, lvResults.ListItems.Count) - 1
		If lvResults.ListItems.Item(k)->Checked Then iChecked += 1
	Next
	If iChecked = 0 Then
		MsgBox ML("No places are checked"), ML("Rename Symbol"), mtInfo
		Exit Sub
	End If
	If DeclarationOutside Then sCheck &= ML("The declaration is outside of the scope") & ": " & teTarget->FileName & ". "
	If sCheck <> "" Then
		If MsgBox(sCheck & WChr(13, 10) & WChr(13, 10) & ML("Rename anyway?"), ML("Rename Symbol"), mtWarning, btYesNo) <> mrYes Then Exit Sub
	End If
	Dim As Boolean bChecked(OccCount - 1)
	For k As Integer = 0 To OccCount - 1
		bChecked(k) = k < lvResults.ListItems.Count AndAlso lvResults.ListItems.Item(k)->Checked
	Next
	'The open files are changed in the editor (not saved), the closed ones on the disk: opening many files takes minutes
	Dim As Integer iClosed, iOnDisk
	Dim As Boolean bCounted
	For k As Integer = 0 To OccCount - 1
		If k = 0 OrElse Occs(k).FileName <> Occs(k - 1).FileName Then bCounted = False
		If bChecked(k) AndAlso Not bCounted Then
			bCounted = True
			If GetTab(Occs(k).FileName) = 0 Then iClosed += 1
		End If
	Next
	If iClosed > 0 Then
		If MsgBox(ML("Closed files to change on the disk") & ": " & WStr(iClosed) & "." & WChr(13, 10) & ML("It can not be undone in the editor. Continue?"), ML("Rename Symbol"), mtWarning, btYesNo) <> mrYes Then Exit Sub
	End If
	Dim As WStringList DiskFiles
	Dim As Integer iRenamed, iSkipped, iFiles
	ReDim BatchItems(0)
	BatchItems(0).sOld = OldName
	BatchItems(0).sNew = sNew
	ApplyChecked bChecked(), DiskFiles, iRenamed, iSkipped, iFiles
	ModalResult = ModalResults.OK
	CloseForm
	iOnDisk = DiskFiles.Count
	If iOnDisk > 0 Then teTarget = 0: teProcedure = 0
	RenameReloadFiles DiskFiles
	Dim As UString sMessage = ML("Renamed") & ": " & OldName & " -> " & sNew & ", " & WStr(iRenamed) & " " & ML("places") & ", " & WStr(iFiles) & " " & ML("files")
	If iSkipped > 0 Then sMessage &= ", " & ML("skipped") & ": " & WStr(iSkipped)
	ShowMessages sMessage
	If iOnDisk > 0 Then sMessage &= ", " & ML("changed on the disk") & ": " & WStr(iOnDisk)
	If iFiles > 1 Then MsgBox sMessage & "." & IIf(iFiles > iOnDisk, WChr(13, 10) & ML("The files changed in the editor are not saved yet"), ""), ML("Rename Symbol"), mtInfo
End Sub

'Takes the name under the cursor (or the selected name) of the tab
Function frmRenameSymbol.Start(tb As TabWindow Ptr) As Boolean
	If tb = 0 Then Return False
	tbStart = tb
	Dim As Integer iStartChar, iEndChar
	tb->txtCode.GetSelection SelStartLine, SelEndLine, SelStartChar, SelEndChar
	OldName = tb->txtCode.GetWordAt(SelEndLine, SelEndChar, , , iStartChar, iEndChar)
	If SelStartLine = SelEndLine AndAlso SelStartChar <> SelEndChar Then
		'The selected name
		Dim As UString sSel = Mid(tb->txtCode.Lines(SelStartLine), SelStartChar + 1, SelEndChar - SelStartChar)
		If RenameIsValidName(sSel) Then OldName = sSel: iStartChar = SelStartChar
	End If
	If Not RenameIsValidName(OldName) Then
		MsgBox ML("Place the cursor on a name"), ML("Rename Symbol"), mtInfo
		Return False
	End If
	'Is the name a member of a type: it is after "." or "->", or it is declared in the body of a type
	Dim As Integer Positions(Any), Kinds(Any), iDepth, iCount
	For i As Integer = 0 To SelEndLine
		RenameScanLine tb->txtCode.Lines(i), OldName, iDepth, Positions(), Kinds(), iCount
	Next
	bMember = False
	For k As Integer = 0 To iCount - 1
		If Positions(k) = iStartChar Then bMember = Kinds(k) = 1
	Next
	teTarget = RenameResolveAt(@tb->txtCode, SelEndLine, iStartChar, Len(OldName))
	Dim As EditControlLine Ptr ECLine = tb->txtCode.Content.Lines.Item(SelEndLine)
	If CBool(ECLine <> 0) AndAlso CBool(ECLine->InConstruction <> 0) AndAlso Not RenameAfterAs(tb->txtCode.Lines(SelEndLine), iStartChar) Then
		Select Case ECLine->InConstruction->ElementType
		Case E_Type, E_Class, E_Union: bMember = True
		End Select
	End If
	'The procedure of the cursor
	Dim As Integer l1, l2, c1, c2
	tb->txtCode.GetSelection l1, l2, c1, c2, True
	ProcStartLine = l1: ProcEndLine = l2
	teProcedure = 0
	For i As Integer = 0 To tb->txtCode.Content.Functions.Count - 1
		Dim As TypeElement Ptr te = tb->txtCode.Content.Functions.Object(i)
		If te <> 0 AndAlso te->StartLine <= SelEndLine AndAlso te->EndLine >= SelEndLine Then teProcedure = te: Exit For
	Next
	'Types and enums are in the list too: their fields and items are not local names
	Dim As Boolean bInProcedure
	If teProcedure <> 0 Then
		Select Case teProcedure->ElementType
		Case E_Sub, E_Function, E_Property, E_Operator, E_Constructor, E_Destructor: bInProcedure = True
		End Select
	End If
	'The scope at first
	If SelStartLine <> SelEndLine Then
		cboScope.ItemIndex = 4
	ElseIf CBool(FindLocal(LCase(OldName)) <> 0) AndAlso (Not bMember) AndAlso CBool(bInProcedure OrElse CBool(teProcedure = 0)) Then
		'Outside of the procedures: a name of a block of the module
		cboScope.ItemIndex = IIf(bInProcedure, 0, 1)
	ElseIf CBool(teTarget <> 0) AndAlso bInProcedure AndAlso (Not bMember) AndAlso (Not RenameSameDeclaration(teTarget, teProcedure)) AndAlso EqualPaths(teTarget->FileName, tb->FileName) AndAlso CBool(teTarget->StartLine >= ProcStartLine) AndAlso CBool(teTarget->StartLine <= ProcEndLine) Then
		'Declared in the procedure: a parameter or a local
		cboScope.ItemIndex = 0
	ElseIf CBool(MainNode <> 0) AndAlso CBool(MainNode->Tag <> 0) AndAlso CBool(Cast(ExplorerElement Ptr, MainNode->Tag)->FileName <> 0) AndAlso EndsWith(LCase(*Cast(ExplorerElement Ptr, MainNode->Tag)->FileName), ".vfp") Then
		cboScope.ItemIndex = 3
	Else
		cboScope.ItemIndex = 2
	End If
	ScopeFiles.Clear
	If CBool(cboScope.ItemIndex = 3 OrElse cboScope.ItemIndex = 2) AndAlso CBool(teTarget <> 0) AndAlso teTarget->FileName <> "" Then
		'Declared in a file that the project only includes (a library): without it the declaration keeps the old name
		Dim As UString sDecl = RenameFileKey(teTarget->FileName)
		Dim As WStringList Files, ScopeKeys
		If cboScope.ItemIndex = 3 Then RenameAddNodeFiles MainNode, Files, ScopeKeys
		If Not ScopeKeys.Contains(sDecl) AndAlso (CBool(cboScope.ItemIndex = 3) OrElse CBool(GetTab(teTarget->FileName) = 0)) AndAlso FileExists(teTarget->FileName) AndAlso Not RenameIsCompilerFile(sDecl) Then cboScope.ItemIndex = 5
	End If
	txtOld.Text = OldName
	txtNew.Text = OldName
	lvResults.ListItems.Clear
	lblInfo.Text = ""
	Return True
End Function

Sub RenameSymbol
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 Then Exit Sub
	If Not fRenameSymbol.Start(tb) Then Exit Sub
	fRenameSymbol.ShowModal *pfrmMain
End Sub
