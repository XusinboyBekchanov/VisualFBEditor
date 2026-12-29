'#########################################################
'#  frmSymbols.frm                                       #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################

#include once "frmSymbols.bi"

Dim Shared As frmSymbols fSymbols
pfSymbols = @fSymbols

Const MaxShownNames = 3000
'The text boxes and the combo boxes of GTK are higher, the labels are in the middle of them
#ifdef __USE_GTK__
	Const LabelShift = 5
#else
	Const LabelShift = 0
#endif

'#Region "Form"
	Constructor frmSymbols
		With This
			.Name = "frmSymbols"
			.Text = ML("List of Names")
			#ifdef __USE_GTK__
				.Icon.LoadFromFile(ExePath & "/Resources/VisualFBEditor.ico")
			#else
				.Icon.LoadFromResourceID(1)
			#endif
			.MinimizeBox = False
			.BorderStyle = FormBorderStyle.Sizable
			.StartPosition = FormStartPosition.CenterParent
			.CancelButton = @cmdCancel
			.OnShow = @_Form_Show
			.Designer = @This
			#ifdef __USE_GTK__
				'Without the borders of the window, which are a part of the width in Windows
				.SetBounds 0, 0, 844, 540
			#else
				.SetBounds 0, 0, 860, 540
			#endif
		End With
		' lblScope
		With lblScope
			.Name = "lblScope"
			.Text = ML("Scope") & ":"
			.SetBounds 10, 13 + LabelShift, 70, 16
			.Parent = @This
		End With
		' cboScope
		With cboScope
			.Name = "cboScope"
			.Style = cbDropDownList
			.TabIndex = 0
			.AddItem ML("Module")
			.AddItem ML("Selection")
			.AddItem ML("Open Files")
			.AddItem ML("Project")
			.AddItem ML("Project and included files")
			.ItemIndex = 0
			.SetBounds 82, 10, 190, 21
			.OnSelected = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer), @_cboFilter_Selected)
			.Designer = @This
			.Parent = @This
		End With
		' lblKind
		With lblKind
			.Name = "lblKind"
			.Text = ML("Type") & ":"
			.SetBounds 290, 13 + LabelShift, 70, 16
			.Parent = @This
		End With
		' cboKind
		With cboKind
			.Name = "cboKind"
			.Style = cbDropDownList
			.TabIndex = 1
			.AddItem ML("All")
			.AddItem ML("Types")
			.AddItem ML("Enums")
			.AddItem ML("Procedures")
			.AddItem ML("Type members")
			.AddItem ML("Variables")
			.AddItem ML("Local Variables")
			.AddItem ML("Constants")
			.ItemIndex = 0
			.SetBounds 362, 10, 170, 21
			.OnSelected = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer), @_cboFilter_Selected)
			.Designer = @This
			.Parent = @This
		End With
		' lblFilter
		With lblFilter
			.Name = "lblFilter"
			.Text = ML("Filter") & ":"
			.SetBounds 550, 13 + LabelShift, 70, 16
			.Parent = @This
		End With
		' txtFilter
		With txtFilter
			.Name = "txtFilter"
			.TabIndex = 2
			.SetBounds 622, 10, 212, 21
			.OnChange = @_txtFilter_Change
			.Designer = @This
			.Parent = @This
		End With
		' lblPrefix
		With lblPrefix
			.Name = "lblPrefix"
			.Text = ML("Prefix") & ":"
			.SetBounds 10, 49 + LabelShift, 70, 16
			.Parent = @This
		End With
		' txtPrefix
		With txtPrefix
			.Name = "txtPrefix"
			.TabIndex = 3
			.SetBounds 82, 46, 190, 21
			.OnChange = @_txtFilter_Change
			.Designer = @This
			.Parent = @This
		End With
		' lblSuffix
		With lblSuffix
			.Name = "lblSuffix"
			.Text = ML("Suffix") & ":"
			.SetBounds 290, 49 + LabelShift, 70, 16
			.Parent = @This
		End With
		' txtSuffix
		With txtSuffix
			.Name = "txtSuffix"
			.TabIndex = 4
			.SetBounds 362, 46, 170, 21
			.OnChange = @_txtFilter_Change
			.Designer = @This
			.Parent = @This
		End With
		' lvNames
		With lvNames
			.Name = "lvNames"
			.TabIndex = 5
			.CheckBoxes = True
			.FullRowSelect = True
			.SetBounds 10, 84, 824, 318
			.Columns.Add ML("Name"), , 160, cfLeft
			.Columns.Add ML("New Name"), , 160, cfLeft
			.Columns.Add ML("Type"), , 100, cfLeft
			.Columns.Add ML("Owner"), , 160, cfLeft
			.Columns.Add ML("File"), , 110, cfLeft
			.Columns.Add ML("Line"), , 50, cfRight
			.Columns.Add ML("Collision"), , 220, cfLeft
			.Anchor.Top = AnchorStyle.asAnchor
			.Anchor.Left = AnchorStyle.asAnchor
			.Anchor.Right = AnchorStyle.asAnchor
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnItemActivate = @_lvNames_ItemActivate
			.Designer = @This
			.Parent = @This
		End With
		' lblInfo
		With lblInfo
			.Name = "lblInfo"
			.Text = ""
			.SetBounds 10, 408, 824, 58
			.Anchor.Left = AnchorStyle.asAnchor
			.Anchor.Right = AnchorStyle.asAnchor
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Bottom = AnchorStyle.asAnchor
			.Parent = @This
		End With
		' tmrLoad
		With tmrLoad
			.Name = "tmrLoad"
			.Interval = 10
			.Designer = @This
			.OnTimer = @_tmrLoad_Timer
			.Parent = @This
		End With
		' tmrFilter
		With tmrFilter
			.Name = "tmrFilter"
			.Interval = 300
			.Designer = @This
			.OnTimer = @_tmrFilter_Timer
			.Parent = @This
		End With
		' cmdCheckAll
		With cmdCheckAll
			.Name = "cmdCheckAll"
			.Text = ML("Check All")
			.TabIndex = 6
			.SetBounds 10, 472, 140, 24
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
			.SetBounds 156, 472, 160, 24
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnClick = @_cmdUncheckAll_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdRenameOne
		With cmdRenameOne
			.Name = "cmdRenameOne"
			.Text = ML("Rename Symbol") & "..."
			.TabIndex = 8
			.SetBounds 322, 472, 170, 24
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnClick = @_cmdRenameOne_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdRename
		With cmdRename
			.Name = "cmdRename"
			.Text = ML("&Rename")
			.TabIndex = 9
			.SetBounds 574, 472, 150, 24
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
			.TabIndex = 10
			.SetBounds 730, 472, 104, 24
			.Anchor.Top = AnchorStyle.asNone
			.Anchor.Left = AnchorStyle.asNone
			.Anchor.Right = AnchorStyle.asAnchor
			.Anchor.Bottom = AnchorStyle.asAnchor
			.OnClick = @_cmdCancel_Click
			.Designer = @This
			.Parent = @This
		End With
	End Constructor

	Private Sub frmSymbols._Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		'The names are collected after the form is drawn: in a big project it takes time
		With fSymbols
			.lvNames.ListItems.Clear
			.ShownCount = 0
			.lblInfo.Text = ML("Searching") & "..."
			.tmrLoad.Enabled = True
		End With
	End Sub

	Private Sub frmSymbols._tmrLoad_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As TimerComponent)
		With fSymbols
			If Not .Visible Then .tmrLoad.Enabled = False: Exit Sub
			'The threads that load the declarations change the lists
			If LoadFunctionsCount > 0 Then Exit Sub
			.tmrLoad.Enabled = False
			.Cursor = crWait
			.CollectNames
			.FillList
			.Cursor = 0
			.txtFilter.SetFocus
		End With
	End Sub

	Private Sub frmSymbols._tmrFilter_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As TimerComponent)
		fSymbols.tmrFilter.Enabled = False
		If fSymbols.Visible AndAlso fSymbols.bLoaded Then fSymbols.TakeChecks: fSymbols.FillList
	End Sub

	Private Sub frmSymbols._cboFilter_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		If fSymbols.Visible AndAlso fSymbols.bLoaded Then fSymbols.TakeChecks: fSymbols.FillList
	End Sub

	Private Sub frmSymbols._txtFilter_Change(ByRef Designer As My.Sys.Object, ByRef Sender As TextBox)
		'The list is filled when the typing stops
		If Not fSymbols.Visible Then Exit Sub
		fSymbols.tmrFilter.Enabled = False
		fSymbols.tmrFilter.Enabled = True
	End Sub

	Private Sub frmSymbols._lvNames_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		If ItemIndex < 0 OrElse ItemIndex >= fSymbols.ShownCount Then Exit Sub
		fSymbols.GotoName fSymbols.Shown(ItemIndex)
	End Sub

	Private Sub frmSymbols._cmdCheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fSymbols.CheckAll True
	End Sub

	Private Sub frmSymbols._cmdUncheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fSymbols.CheckAll False
	End Sub

	Private Sub frmSymbols._cmdRenameOne_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		'The dialog Rename Symbol for the selected name
		With fSymbols
			Dim As Integer i = .lvNames.SelectedItemIndex
			If i < 0 OrElse i >= .ShownCount Then Exit Sub
			If Not .GotoName(.Shown(i)) Then Exit Sub
			.bRenameOne = True
			.ModalResult = ModalResults.OK
			.CloseForm
		End With
	End Sub

	Private Sub frmSymbols._cmdRename_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fSymbols.RenameNames
	End Sub

	Private Sub frmSymbols._cmdCancel_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fSymbols.ModalResult = ModalResults.Cancel
		fSymbols.CloseForm
	End Sub
'#End Region

Private Function SymbolHash.Bucket(ByRef sKey As WString) As Integer
	Dim As ULong h = 2166136261
	For i As Integer = 0 To Len(sKey) - 1
		h = (h Xor sKey[i]) * 16777619
	Next
	Return (h Xor (h Shr 16)) And 65535
End Function

Private Sub SymbolHash.Clear
	For i As Integer = 0 To 65535
		Heads(i) = -1
	Next
	Erase Keys, Values, NextItems
	Count = 0
End Sub

Private Function SymbolHash.Find(ByRef sKey As WString) As Integer
	If Count = 0 Then Return -1
	Dim As Integer i = Heads(Bucket(sKey))
	Do While i >= 0
		If Keys(i) = sKey Then Return Values(i)
		i = NextItems(i)
	Loop
	Return -1
End Function

Private Sub SymbolHash.Set(ByRef sKey As WString, Value As Integer)
	If Count = 0 Then Clear
	Dim As Integer b = Bucket(sKey), i = Heads(b)
	Do While i >= 0
		If Keys(i) = sKey Then Values(i) = Value: Exit Sub
		i = NextItems(i)
	Loop
	If Count > UBound(Keys) Then
		ReDim Preserve Keys(Count * 2 + 63)
		ReDim Preserve Values(Count * 2 + 63)
		ReDim Preserve NextItems(Count * 2 + 63)
	End If
	Keys(Count) = sKey
	Values(Count) = Value
	NextItems(Count) = Heads(b)
	Heads(b) = Count
	Count += 1
End Sub

Private Function SymbolIsProcedure(te As TypeElement Ptr) As Boolean
	Select Case te->ElementType
	Case E_Sub, E_Function, E_Property, E_Operator, E_Constructor, E_Destructor: Return True
	End Select
	Return False
End Function

Private Function SymbolIsConstructor(te As TypeElement Ptr) As Boolean
	Return CBool(te->ElementType = E_Constructor) OrElse CBool(te->ElementType = E_Destructor)
End Function

Private Function SymbolIsTypeOrEnum(te As TypeElement Ptr) As Boolean
	Select Case te->ElementType
	Case E_Type, E_Class, E_Union, E_Enum: Return True
	End Select
	Return False
End Function

'What the name is, as in the code
Private Function SymbolKindText(ByRef Row As SymbolRow) As UString
	Select Case Row.ElementType
	Case E_ByRefParameter: Return "ByRef"
	Case E_ByValParameter: Return "ByVal"
	Case E_ExternVariable: Return "Extern"
	Case E_CommonVariable: Return "Common"
	Case E_SharedVariable: Return "Dim Shared"
	Case E_LocalVariable: Return "Dim"
	Case E_Constant: Return "Const"
	Case E_Event: Return IIf(Row.Owner <> "", ML("Field"), WStr("Dim"))
	Case E_Field: Return ML("Field")
	Case E_Define: Return "#define"
	Case E_Macro: Return "#macro"
	Case E_Namespace: Return "Namespace"
	Case E_Enum: Return "Enum"
	Case E_EnumItem: Return "Enum"
	Case E_LineLabel: Return ML("Label")
	Case E_Class: Return "Class"
	Case E_Type, E_TypeCopy: Return "Type"
	Case E_Union: Return "Union"
	Case E_Sub: Return "Sub"
	Case E_Function: Return "Function"
	Case E_Property: Return "Property"
	End Select
	Return ""
End Function

Sub frmSymbols.ClearData
	Files.Clear
	OutsideFiles.Clear
	FileOfPath.Clear
	RowOfKey.Clear
	RowOfPlace.Clear
	RowOfName.Clear
	Outside.Clear
	OutsideMembers.Clear
	Erase Rows, Decls, Order, Shown, FileOpen
	RowCount = 0
	DeclCount = 0
	ShownCount = 0
	ProjectFiles = 0
	LastPath = ""
	LastIndex = -1
	bLoaded = False
End Sub

'The index of the file in Files, -1: it is not one of them
Function frmSymbols.FileIndex(ByRef FileName As WString) As Integer
	If FileName = "" Then Return -1
	'The declarations of one file come one after another
	If LastPath <> FileName Then
		LastPath = FileName
		LastIndex = FileOfPath.Find(RenameFileKey(FileName))
	End If
	Return LastIndex
End Function

Function frmSymbols.RowAt(ByRef sNameL As WString, iFile As Integer, iLine As Integer) As Integer
	Return RowOfPlace.Find(WStr(iFile) & "|" & WStr(iLine) & "|" & sNameL)
End Function

'ProcStart >= 0: a name of the procedure of these lines
Sub frmSymbols.AddName(te As TypeElement Ptr, ByRef sOwner As WString, ByVal iFile As Integer, ProcStart As Integer = -1, ProcEnd As Integer = -1, bVariable As Boolean = False)
	If te = 0 OrElse iFile < 0 OrElse te->ElementType = E_Operator Then Exit Sub
	'The lists of a module have the names of its .bi file too
	If te->FileName <> "" Then
		iFile = FileIndex(te->FileName)
		If iFile < 0 Then Exit Sub
	End If
	Dim As UString sName = Trim(te->Name)
	If Not RenameIsValidName(sName) Then Exit Sub
	Dim As UString sNameL = LCase(sName), sPlace = WStr(iFile) & "|" & WStr(te->StartLine) & "|" & sNameL, sKey
	If RowOfPlace.Find(sPlace) >= 0 Then Exit Sub
	If ProcStart >= 0 Then
		sKey = "l|" & WStr(iFile) & "|" & WStr(ProcStart) & "|" & sNameL
	ElseIf sOwner <> "" Then
		sKey = "m|" & LCase(sOwner) & "|" & sNameL
	Else
		sKey = "g|" & sNameL
	End If
	Dim As Integer iRow = RowOfKey.Find(sKey)
	'The constructors have the name of the type
	If iRow < 0 AndAlso SymbolIsConstructor(te) Then Exit Sub
	'"Declare Constructor": there is no name
	If SymbolIsConstructor(te) AndAlso CBool(te->Declaration OrElse CBool(InStr(te->DisplayName, "[Declare]") > 0)) Then Exit Sub
	If iRow < 0 Then
		If RowCount > UBound(Rows) Then ReDim Preserve Rows(RowCount * 2 + 63)
		iRow = RowCount
		RowCount += 1
		With Rows(iRow)
			.Name = sName
			.NameL = sNameL
			.Owner = sOwner
			.ElementType = te->ElementType
			'The variables of a module in the closed files
			If bVariable AndAlso te->ElementType = E_Property Then .ElementType = E_LocalVariable
			.bLocal = CBool(ProcStart >= 0)
			.iFile = iFile
			.ProcStart = ProcStart
			.ProcEnd = ProcEnd
			.FirstDecl = -1
			.LastDecl = -1
			Select Case .ElementType
			Case E_Enum, E_EnumItem: .Kind = skEnums
			Case E_Constant, E_Define, E_Macro: .Kind = skConstants
			Case Else
				If .bLocal Then
					.Kind = skLocals
				ElseIf sOwner <> "" Then
					.Kind = skMembers
				Else
					Select Case .ElementType
					Case E_Type, E_Class, E_Union, E_TypeCopy, E_Namespace: .Kind = skTypes
					Case E_Sub, E_Function, E_Property: .Kind = skProcedures
					Case Else: .Kind = skVariables
					End Select
				End If
			End Select
			.NextSame = RowOfName.Find(sNameL)
		End With
		RowOfName.Set sNameL, iRow
		RowOfKey.Set sKey, iRow
	End If
	If DeclCount > UBound(Decls) Then ReDim Preserve Decls(DeclCount * 2 + 63)
	With Decls(DeclCount)
		.iRow = iRow
		.iFile = iFile
		.iLine = te->StartLine
		.NextDecl = -1
	End With
	If Rows(iRow).FirstDecl < 0 Then Rows(iRow).FirstDecl = DeclCount Else Decls(Rows(iRow).LastDecl).NextDecl = DeclCount
	Rows(iRow).LastDecl = DeclCount
	DeclCount += 1
	RowOfPlace.Set sPlace, iRow
End Sub

Sub frmSymbols.AddMembers(te As TypeElement Ptr, ByRef sOwner As WString, iFile As Integer, iDepth As Integer = 0)
	If te = 0 OrElse iDepth > 8 Then Exit Sub
	For i As Integer = 0 To te->Elements.Count - 1
		Dim As TypeElement Ptr te1 = te->Elements.Object(i)
		If CBool(te1 = 0) OrElse CBool(te1 = te) OrElse te1->FromMacro Then Continue For
		If Not SymbolIsConstructor(te1) Then AddName te1, sOwner, iFile
		If SymbolIsTypeOrEnum(te1) Then AddMembers te1, IIf(Trim(te1->Name) = "", sOwner, WStr(Trim(te1->Name))), iFile, iDepth + 1
	Next
End Sub

'The parameters and the variables of a procedure
Sub frmSymbols.AddLocals(te As TypeElement Ptr, iFile As Integer)
	If te->Declaration OrElse Not SymbolIsProcedure(te) Then Exit Sub
	For i As Integer = 0 To te->Elements.Count - 1
		AddName te->Elements.Object(i), "", iFile, te->StartLine, te->EndLine
	Next
End Sub

'The names of an open file: its code is parsed, the names of the procedures too
Sub frmSymbols.CollectOpenFile(tb As TabWindow Ptr, iFile As Integer)
	Dim As TypeElement Ptr te
	With tb->txtCode.Content
		For i As Integer = 0 To .Types.Count - 1
			te = .Types.Object(i)
			AddName te, "", iFile
			If te <> 0 Then AddMembers te, Trim(te->Name), iFile
		Next
		For i As Integer = 0 To .Enums.Count - 1
			te = .Enums.Object(i)
			AddName te, "", iFile
			If te <> 0 Then AddMembers te, Trim(te->Name), iFile
		Next
		For i As Integer = 0 To .TypeProcedures.Count - 1
			te = .TypeProcedures.Object(i)
			If te = 0 Then Continue For
			AddName te, te->OwnerTypeName, iFile
			AddLocals te, iFile
		Next
		For i As Integer = 0 To .Procedures.Count - 1
			te = .Procedures.Object(i)
			If te = 0 Then Continue For
			AddName te, "", iFile
			AddLocals te, iFile
		Next
		For i As Integer = 0 To .Defines.Count - 1
			AddName .Defines.Object(i), "", iFile
		Next
		For i As Integer = 0 To .Namespaces.Count - 1
			AddName .Namespaces.Object(i), "", iFile
		Next
		For i As Integer = 0 To .ConstructionBlocks.Count - 1
			Dim As ConstructionBlock Ptr cb = .ConstructionBlocks.Item(i)
			If cb = 0 Then Continue For
			For j As Integer = 0 To cb->Elements.Count - 1
				te = cb->Elements.Object(j)
				If te = 0 Then Continue For
				'The procedure around it; without one it is a name of the module
				Dim As TypeElement Ptr teProc, te1
				For k As Integer = 0 To .TypeProcedures.Count + .Procedures.Count - 1
					If k < .TypeProcedures.Count Then te1 = .TypeProcedures.Object(k) Else te1 = .Procedures.Object(k - .TypeProcedures.Count)
					If CBool(te1 = 0) OrElse te1->Declaration OrElse Not SymbolIsProcedure(te1) Then Continue For
					If te1->StartLine <= te->StartLine AndAlso te1->EndLine >= te->StartLine AndAlso te1->FileName = te->FileName Then teProc = te1: Exit For
				Next
				If teProc <> 0 Then AddName te, "", iFile, teProc->StartLine, teProc->EndLine Else AddName te, "", iFile
				If SymbolIsTypeOrEnum(te) Then AddMembers te, Trim(te->Name), iFile
			Next
		Next
		For i As Integer = 0 To .LineLabels.Count - 1
			AddName .LineLabels.Object(i), "", iFile
		Next
		For i As Integer = 0 To .Args.Count - 1
			AddName .Args.Object(i), "", iFile
		Next
	End With
End Sub

'The closed files: their declarations are in the global lists (without the names of the procedures)
Sub frmSymbols.CollectClosedFiles
	Dim As WStringOrStringList Ptr Lists(14) = {pGlobalTypes, pComps, pGlobalEnums, pGlobalTypeProcedures, pGlobalFunctions, pGlobalDefines, pGlobalNamespaces, pGlobalArgs}
	Dim As GlobalTypeElements Ptr pProject = tbStart->txtCode.Content.Globals
	If pProject <> 0 Then
		Lists(8) = @pProject->Types: Lists(9) = @pProject->Enums: Lists(10) = @pProject->TypeProcedures: Lists(11) = @pProject->Functions
		Lists(12) = @pProject->Defines: Lists(13) = @pProject->Namespaces: Lists(14) = @pProject->Args
	End If
	For k As Integer = 0 To 14
		If Lists(k) = 0 Then Continue For
		For i As Integer = 0 To Lists(k)->Count - 1
			Dim As TypeElement Ptr te = Lists(k)->Object(i)
			If te = 0 Then Continue For
			Dim As Integer iFile = FileIndex(te->FileName)
			If iFile < 0 OrElse FileOpen(iFile) Then Continue For
			Select Case k
			Case 0, 1, 2, 8, 9
				AddName te, "", iFile
				If SymbolIsTypeOrEnum(te) Then AddMembers te, Trim(te->Name), iFile
			Case 3, 10
				If SymbolIsConstructor(te) Then AddName te, "", iFile Else AddName te, te->OwnerTypeName, iFile
			Case 7, 14
				'"Enum.Item": the items were added with their enums
				If te->ElementType = E_EnumItem Then
					If RowAt(LCase(Trim(te->Name)), iFile, te->StartLine) < 0 Then AddName te, "", iFile
				Else
					AddName te, te->OwnerTypeName, iFile, , , True
				End If
			Case Else
				AddName te, te->OwnerTypeName, iFile
			End Select
		Next
	Next
End Sub

'The names that are declared in the other files: a new name can be in the way of them, and a place whose declaration is not known
'can be of them
Sub frmSymbols.CollectOutside
	Dim As WStringOrStringList Ptr Lists(7) = {pGlobalTypes, pComps, pGlobalEnums, pGlobalTypeProcedures, pGlobalFunctions, pGlobalDefines, pGlobalNamespaces, pGlobalArgs}
	Dim As UString sLast
	Dim As Integer iOutside = -1
	For k As Integer = 0 To 7
		If Lists(k) = 0 Then Continue For
		For i As Integer = 0 To Lists(k)->Count - 1
			Dim As TypeElement Ptr te = Lists(k)->Object(i)
			If te = 0 OrElse FileIndex(te->FileName) >= 0 Then Continue For
			If iOutside < 0 OrElse sLast <> te->FileName Then
				sLast = te->FileName
				iOutside = OutsideFiles.Count
				OutsideFiles.Add GetFileName(sLast)
			End If
			If CBool(k <> 3) AndAlso te->OwnerTypeName = "" Then Outside.Set LCase(Trim(te->Name)), iOutside
			If k > 2 Then Continue For
			For j As Integer = 0 To te->Elements.Count - 1
				Dim As TypeElement Ptr te1 = te->Elements.Object(j)
				If te1 <> 0 Then OutsideMembers.Set LCase(Trim(te1->Name)), iOutside
			Next
		Next
	Next
End Sub

Sub frmSymbols.CollectNames
	Dim As WStringList FileKeys
	ClearData
	If RenameIsProjectNode(MainNode) Then RenameAddNodeFiles MainNode, Files, FileKeys
	ProjectFiles = Files.Count
	RenameAddFile tbStart->FileName, Files, FileKeys
	If ProjectFiles = 0 Then
		'No project: the open files
		For j As Integer = 0 To TabPanels.Count - 1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
			For i As Integer = 0 To ptabCode->TabCount - 1
				Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
				If RenameIsCodeFile(tb->FileName) Then RenameAddFile tb->FileName, Files, FileKeys
			Next
		Next
	End If
	RenameAddIncludes Files, FileKeys
	ReDim FileOpen(Files.Count - 1)
	For i As Integer = 0 To Files.Count - 1
		FileOfPath.Set RenameFileKey(Files.Item(i)), i
		FileOpen(i) = CBool(GetTab(Files.Item(i)) <> 0)
	Next
	'Twice: a constructor takes the row of its type, the type can be in a later file
	For n As Integer = 0 To 1
		For i As Integer = 0 To Files.Count - 1
			If FileOpen(i) Then CollectOpenFile GetTab(Files.Item(i)), i
		Next
		CollectClosedFiles
	Next
	CollectOutside
	SortNames
	bLoaded = True
End Sub

Sub frmSymbols.SortNames
	If RowCount = 0 Then Exit Sub
	ReDim Order(RowCount - 1)
	Dim As Integer iGap = RowCount \ 2, j, t
	For i As Integer = 0 To RowCount - 1
		Order(i) = i
	Next
	Do While iGap > 0
		For i As Integer = iGap To RowCount - 1
			t = Order(i)
			j = i
			Do While j >= iGap
				If Rows(Order(j - iGap)).NameL < Rows(t).NameL Then Exit Do
				If Rows(Order(j - iGap)).NameL = Rows(t).NameL AndAlso Order(j - iGap) < t Then Exit Do
				Order(j) = Order(j - iGap)
				j -= iGap
			Loop
			Order(j) = t
		Next
		iGap \= 2
	Loop
End Sub

Function frmSymbols.DeclInScope(iDecl As Integer) As Boolean
	With Decls(iDecl)
		Select Case cboScope.ItemIndex
		Case 0: Return CBool(.iFile = FileIndex(tbStart->FileName))
		Case 1: Return CBool(.iFile = FileIndex(tbStart->FileName)) AndAlso CBool(.iLine >= SelStartLine) AndAlso CBool(.iLine <= SelEndLine)
		Case 2: Return FileOpen(.iFile)
		Case 3: Return CBool(ProjectFiles = 0) OrElse CBool(.iFile < ProjectFiles)
		End Select
	End With
	Return True
End Function

Function frmSymbols.NewNameOf(iRow As Integer) As UString
	Return Trim(txtPrefix.Text) & Rows(iRow).Name & Trim(txtSuffix.Text)
End Function

Function frmSymbols.DeclText(iDecl As Integer) As UString
	Return GetFileName(Files.Item(Decls(iDecl).iFile)) & ", " & ML("Line") & " " & WStr(Decls(iDecl).iLine + 1)
End Function

'Why the new name is not good, or ""
Function frmSymbols.Collision(iRow As Integer) As UString
	Dim As UString sNew = NewNameOf(iRow), sNewL = LCase(sNew)
	If sNew = Rows(iRow).Name Then Return ""
	If Not RenameIsValidName(sNew) Then Return ML("The new name is not a valid name")
	If (pkeywords1 <> 0 AndAlso pkeywords1->Contains(sNew)) OrElse (pkeywords2 <> 0 AndAlso pkeywords2->Contains(sNew)) Then Return ML("The new name is a keyword")
	'The items of the enums are seen without the name of the enum too
	Dim As Boolean bGlobal = CBool(Rows(iRow).Owner = "") OrElse CBool(Rows(iRow).ElementType = E_EnumItem), bConflict
	Dim As Integer i = RowOfName.Find(sNewL)
	Do While i >= 0
		'A checked name gets another name itself
		If Not Rows(i).bChecked Then
			If Rows(i).Owner <> "" AndAlso CBool(Rows(i).ElementType <> E_EnumItem) Then
				bConflict = CBool(LCase(Rows(i).Owner) = LCase(Rows(iRow).Owner))
			ElseIf Rows(i).bLocal AndAlso Rows(iRow).bLocal Then
				bConflict = CBool(Rows(i).iFile = Rows(iRow).iFile) AndAlso CBool(Rows(i).ProcStart = Rows(iRow).ProcStart)
			Else
				bConflict = bGlobal
			End If
			If bConflict Then Return ML("The new name is declared already") & ": " & DeclText(Rows(i).FirstDecl)
		End If
		i = Rows(i).NextSame
	Loop
	If bGlobal Then
		i = Outside.Find(sNewL)
		If i >= 0 Then Return ML("The new name is declared already") & ": " & OutsideFiles.Item(i)
	End If
	Return ""
End Function

'The check boxes of the list go to the rows
Sub frmSymbols.TakeChecks
	For i As Integer = 0 To Min(ShownCount, lvNames.ListItems.Count) - 1
		Rows(Shown(i)).bChecked = lvNames.ListItems.Item(i)->Checked
	Next
End Sub

Sub frmSymbols.FillList
	Dim As UString sFilter = LCase(Trim(txtFilter.Text))
	Dim As Boolean bNew = CBool(Trim(txtPrefix.Text) <> "") OrElse CBool(Trim(txtSuffix.Text) <> "")
	Dim As Integer iFound, iChecked, iDecl
	ShownCount = 0
	lvNames.ListItems.Clear
	ReDim Shown(MaxShownNames - 1)
	For k As Integer = 0 To RowCount - 1
		Dim As Integer iRow = Order(k)
		If Rows(iRow).bChecked Then iChecked += 1
		If cboKind.ItemIndex > 0 AndAlso Rows(iRow).Kind <> cboKind.ItemIndex Then Continue For
		If sFilter <> "" AndAlso InStr(Rows(iRow).NameL, sFilter) = 0 Then Continue For
		iDecl = Rows(iRow).FirstDecl
		Do While iDecl >= 0
			If DeclInScope(iDecl) Then Exit Do
			iDecl = Decls(iDecl).NextDecl
		Loop
		If iDecl < 0 Then Continue For
		iFound += 1
		If ShownCount >= MaxShownNames Then Continue For
		Shown(ShownCount) = iRow
		ShownCount += 1
		lvNames.ListItems.Add Rows(iRow).Name
		With *lvNames.ListItems.Item(ShownCount - 1)
			If bNew Then .Text(1) = NewNameOf(iRow)
			.Text(2) = SymbolKindText(Rows(iRow))
			If Rows(iRow).bLocal Then
				.Text(3) = ML("Procedure") & ", " & ML("Line") & " " & WStr(Rows(iRow).ProcStart + 1)
			Else
				.Text(3) = Rows(iRow).Owner
			End If
			.Text(4) = GetFileName(Files.Item(Decls(iDecl).iFile))
			.Text(5) = WStr(Decls(iDecl).iLine + 1)
			If bNew Then .Text(6) = Collision(iRow)
			If Rows(iRow).bChecked Then .Checked = True
		End With
	Next
	Dim As UString sInfo = ML("Found") & ": " & WStr(iFound) & "."
	If iFound > ShownCount Then sInfo &= " " & ML("Shown") & ": " & WStr(ShownCount) & "."
	If iChecked > 0 Then sInfo &= " " & ML("Checked") & ": " & WStr(iChecked) & "."
	sInfo &= WChr(13, 10) & ML("The names are renamed in the project and in the files that it includes. The local names of the closed files are not in the list") & "."
	lblInfo.Text = sInfo
End Sub

Sub frmSymbols.CheckAll(Value As Boolean)
	For i As Integer = 0 To lvNames.ListItems.Count - 1
		lvNames.ListItems.Item(i)->Checked = Value
	Next
	TakeChecks
End Sub

'Opens the file at the declaration of the name
Function frmSymbols.GotoName(iRow As Integer) As Boolean
	Dim As Integer iDecl = Rows(iRow).FirstDecl
	Do While iDecl >= 0
		If DeclInScope(iDecl) Then Exit Do
		iDecl = Decls(iDecl).NextDecl
	Loop
	If iDecl < 0 Then iDecl = Rows(iRow).FirstDecl
	If iDecl < 0 Then Return False
	Dim As Integer iLine = Decls(iDecl).iLine, wl = Len(Rows(iRow).Name), i
	Dim As TabWindow Ptr tb = GetTab(Files.Item(Decls(iDecl).iFile))
	If tb = 0 Then tb = AddTab(Files.Item(Decls(iDecl).iFile))
	If tb = 0 OrElse iLine >= tb->txtCode.LinesCount Then Return False
	Dim As UString sLineL = LCase(tb->txtCode.Lines(iLine))
	Do
		i = InStr(i + 1, sLineL, Rows(iRow).NameL)
		If i = 0 Then Return False
		If CBool(i = 1 OrElse Not RenameIsIdentChar(sLineL[i - 2])) AndAlso CBool(i + wl > Len(sLineL) OrElse Not RenameIsIdentChar(sLineL[i + wl - 1])) Then Exit Do
	Loop
	tb->SelectTab
	tb->txtCode.SetSelection iLine, iLine, i - 1, i - 1 + wl
	Return True
End Function

'Is a place of the name one of the checked declarations: 1 - yes, 0 - no, -1 - it is not known
Private Function SymbolPlaceMatch(iItem As Integer, teAt As TypeElement Ptr, bLocal As Boolean, ByRef FileName As WString, iLine As Integer, iKind As Integer, bClosed As Boolean) As Integer
	With fSymbols
		Dim As UString sNameL = .Rows(.BatchRows(iItem)).NameL
		Dim As Integer iFile = .FileIndex(FileName), iRow, iOne = -1, nOne
		'The place of a declaration
		iRow = .RowAt(sNameL, iFile, iLine)
		If teAt <> 0 Then
			Dim As Integer iFileAt = .FileIndex(teAt->FileName), iRowAt = .RowAt(sNameL, iFileAt, teAt->StartLine)
			If iRowAt >= 0 Then Return IIf(.Rows(iRowAt).bChecked, 1, 0)
			If iFileAt >= 0 AndAlso teAt->ElementType <> E_ByRefParameter AndAlso teAt->ElementType <> E_ByValParameter AndAlso teAt->ElementType <> E_LocalVariable Then
				'The lists can have an old line of an edited file: the only name of the file
				Dim As Integer i = .BatchRows(iItem)
				Do While i >= 0
					Dim As Integer iDecl = .Rows(i).FirstDecl
					Do While iDecl >= 0
						If CBool(.Decls(iDecl).iFile = iFileAt) AndAlso Not .Rows(i).bLocal Then nOne += 1: iOne = i: Exit Do
						iDecl = .Decls(iDecl).NextDecl
					Loop
					i = .Rows(i).NextSame
				Loop
				If nOne = 1 Then Return IIf(.Rows(iOne).bChecked, 1, 0)
			End If
			'The parser gave something else for the declaration itself
			If iRow >= 0 AndAlso teAt->ElementType <> E_ByRefParameter AndAlso teAt->ElementType <> E_ByValParameter Then Return IIf(.Rows(iRow).bChecked, 1, 0)
			Return 0
		End If
		If iRow >= 0 Then Return IIf(.Rows(iRow).bChecked, 1, 0)
		'A name of a procedure in a closed file
		If bLocal Then Return 0
		Dim As Boolean bAny
		Dim As Integer i = .BatchRows(iItem)
		Do While i >= 0
			If .Rows(i).bLocal Then
				If iKind = 0 AndAlso .Rows(i).iFile = iFile AndAlso iLine >= .Rows(i).ProcStart AndAlso iLine <= .Rows(i).ProcEnd Then Return IIf(.Rows(i).bChecked, 1, 0)
			ElseIf .Rows(i).bChecked Then
				bAny = True
			End If
			i = .Rows(i).NextSame
		Loop
		If Not bAny Then Return 0
		Return IIf(.BatchSure(iItem), 1, -1)
	End With
End Function

Sub frmSymbols.RenameNames
	If Not bLoaded Then Exit Sub
	Dim As UString sTitle = ML("List of Names"), sText, s
	If Trim(txtPrefix.Text) = "" AndAlso Trim(txtSuffix.Text) = "" Then
		MsgBox ML("Enter a prefix or a suffix"), sTitle, mtInfo
		txtPrefix.SetFocus
		Exit Sub
	End If
	TakeChecks
	Dim As Integer iChecked, iBad, iItems, i
	For k As Integer = 0 To RowCount - 1
		If Rows(k).bChecked Then
			iChecked += 1
			If Not RenameIsValidName(NewNameOf(k)) Then
				MsgBox ML("The new name is not a valid name") & ": " & NewNameOf(k), sTitle, mtWarning
				txtPrefix.SetFocus
				Exit Sub
			End If
		End If
	Next
	If iChecked = 0 Then
		MsgBox ML("No names are checked"), sTitle, mtInfo
		Exit Sub
	End If
	'The collisions
	For k As Integer = 0 To RowCount - 1
		If Not Rows(Order(k)).bChecked Then Continue For
		s = Collision(Order(k))
		If s = "" Then Continue For
		iBad += 1
		If iBad <= 10 Then sText &= NewNameOf(Order(k)) & " - " & s & WChr(13, 10)
	Next
	If iBad > 0 Then
		If iBad > 10 Then sText &= "..." & WChr(13, 10)
		Select Case MsgBox(ML("Names with a collision") & ": " & WStr(iBad) & WChr(13, 10) & WChr(13, 10) & sText & WChr(13, 10) & ML("Skip these names? (No: rename them too)"), sTitle, mtWarning, btYesNoCancel)
		Case mrYes
			'A skipped name keeps its name: it can be in the way of another one now
			Do
				iBad = 0
				For k As Integer = 0 To RowCount - 1
					If Rows(k).bChecked AndAlso Collision(k) <> "" Then Rows(k).bChecked = False: iBad += 1: iChecked -= 1
				Next
			Loop While iBad > 0
			FillList
			If iChecked = 0 Then
				MsgBox ML("No names are checked"), sTitle, mtInfo
				Exit Sub
			End If
		Case mrNo
		Case Else
			Exit Sub
		End Select
	End If
	'One item for each name
	ReDim BatchRows(iChecked - 1), BatchSure(iChecked - 1)
	ReDim fRenameSymbol.BatchItems(iChecked - 1)
	For k As Integer = 0 To RowCount - 1
		If Not Rows(k).bChecked Then Continue For
		i = RowOfName.Find(Rows(k).NameL)
		Dim As Integer iFirst = i, iFirstChecked = -1
		Dim As Boolean bSure = CBool(Outside.Find(Rows(k).NameL) < 0) AndAlso CBool(OutsideMembers.Find(Rows(k).NameL) < 0)
		Do While i >= 0
			If Rows(i).bChecked Then
				If iFirstChecked < 0 Then iFirstChecked = i
			ElseIf Not Rows(i).bLocal Then
				bSure = False
			End If
			i = Rows(i).NextSame
		Loop
		If iFirstChecked <> k Then Continue For 'The name is added with another row
		BatchRows(iItems) = iFirst
		BatchSure(iItems) = bSure
		With fRenameSymbol.BatchItems(iItems)
			.sOld = Rows(k).Name
			.sNew = NewNameOf(k)
			.FileName = Files.Item(Decls(Rows(k).FirstDecl).iFile)
			.iLine = Decls(Rows(k).FirstDecl).iLine
			.ElementType = Rows(k).ElementType
		End With
		iItems += 1
	Next
	ReDim Preserve fRenameSymbol.BatchItems(iItems - 1)
	This.Cursor = crWait
	lblInfo.Text = ML("Searching") & "..."
	fRenameSymbol.BatchMatch = @SymbolPlaceMatch
	fRenameSymbol.BatchScan tbStart, Files
	This.Cursor = 0
	'What is found
	Dim As Integer iPlaces, iUnknown, iFiles, iClosed, iMissing
	Dim As Integer nOccs = fRenameSymbol.OccCount
	Dim As UString sLastFile, sClosed
	Dim As SymbolHash Ptr Found = _New(SymbolHash)
	Found->Clear
	Dim As Boolean bChecked(Max(nOccs - 1, 0))
	For k As Integer = 0 To nOccs - 1
		With fRenameSymbol.Occs(k)
			bChecked(k) = Not .bUnknown
			If .bUnknown Then iUnknown += 1: Continue For
			iPlaces += 1
			Found->Set WStr(FileIndex(.FileName)) & "|" & WStr(.iLine) & "|" & LCase(fRenameSymbol.BatchItems(.iItem).sOld), 1
			If .FileName <> sLastFile Then
				sLastFile = .FileName
				iFiles += 1
				If GetTab(.FileName) = 0 Then
					iClosed += 1
					If iClosed <= 10 Then sClosed &= WChr(13, 10) & .FileName
				End If
			End If
		End With
	Next
	'A name whose declaration is not among the places would be renamed only where it is used
	sText = ""
	For k As Integer = 0 To DeclCount - 1
		If Not Rows(Decls(k).iRow).bChecked Then Continue For
		If Found->Find(WStr(Decls(k).iFile) & "|" & WStr(Decls(k).iLine) & "|" & Rows(Decls(k).iRow).NameL) >= 0 Then Continue For
		iMissing += 1
		If iMissing <= 10 Then sText &= WChr(13, 10) & Rows(Decls(k).iRow).Name & " (" & DeclText(k) & ")"
	Next
	_Delete(Found)
	If iPlaces = 0 Then
		FillList
		MsgBox ML("No places are found"), sTitle, mtInfo
		Exit Sub
	End If
	s = ML("Checked") & ": " & WStr(iChecked) & ", " & ML("places") & ": " & WStr(iPlaces) & ", " & ML("files") & ": " & WStr(iFiles) & "."
	If iUnknown > 0 Then s &= WChr(13, 10) & ML("Places that are not renamed, it is not known whose name it is (they are shown in the messages)") & ": " & WStr(iUnknown) & "."
	If iMissing > 0 Then s &= WChr(13, 10) & ML("Declarations that are not found") & ": " & WStr(iMissing) & "." & sText & IIf(iMissing > 10, WChr(13, 10) & "...", "")
	If iClosed > 0 Then s &= WChr(13, 10) & ML("Closed files to change on the disk") & ": " & WStr(iClosed) & "." & sClosed & IIf(iClosed > 10, WChr(13, 10) & "...", "") & WChr(13, 10) & ML("It can not be undone in the editor. Continue?")
	If MsgBox(s & WChr(13, 10) & WChr(13, 10) & ML("Rename") & "?", sTitle, IIf(iUnknown + iMissing + iClosed > 0, mtWarning, mtQuestion), btYesNo) <> mrYes Then
		FillList
		Exit Sub
	End If
	Dim As WStringList DiskFiles
	Dim As Integer iRenamed, iSkipped, iChangedFiles
	This.Cursor = crWait
	fRenameSymbol.ApplyChecked bChecked(), DiskFiles, iRenamed, iSkipped, iChangedFiles
	This.Cursor = 0
	ModalResult = ModalResults.OK
	CloseForm
	RenameReloadFiles DiskFiles
	s = ML("Renamed") & ": " & WStr(iChecked) & " " & ML("names") & ", " & WStr(iRenamed) & " " & ML("places") & ", " & WStr(iChangedFiles) & " " & ML("files")
	If iSkipped > 0 Then s &= ", " & ML("skipped") & ": " & WStr(iSkipped)
	If DiskFiles.Count > 0 Then s &= ", " & ML("changed on the disk") & ": " & WStr(DiskFiles.Count)
	ShowMessages s
	Dim As Integer nShown
	For k As Integer = 0 To nOccs - 1
		If bChecked(k) Then Continue For
		With fRenameSymbol.Occs(k)
			nShown += 1
			If nShown > 200 Then ShowMessages "...": Exit For
			ShowMessages ML("Not renamed") & ": " & .FileName & "(" & WStr(.iLine + 1) & "): " & fRenameSymbol.BatchItems(.iItem).sOld
		End With
	Next
	ClearData
End Sub

Sub ListOfNames
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 Then Exit Sub
	Dim As Integer iStartChar, iEndChar
	With fSymbols
		.tbStart = tb
		.bRenameOne = False
		tb->txtCode.GetSelection .SelStartLine, .SelEndLine, iStartChar, iEndChar
		.ClearData
		.txtFilter.Text = ""
		.cboScope.ItemIndex = IIf(.SelStartLine <> .SelEndLine, 1, 0)
		.ShowModal *pfrmMain
		If .bRenameOne Then .bRenameOne = False: RenameSymbol
	End With
End Sub
