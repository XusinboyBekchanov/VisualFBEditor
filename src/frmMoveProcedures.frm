'#########################################################
'#  frmMoveProcedures.frm                                #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################
'Two lists with the procedures of two files and the buttons that move them from one file to the other one (#778)

#include once "frmMoveProcedures.bi"

Dim Shared As frmMoveProcedures fMoveProcedures
pfMoveProcedures = @fMoveProcedures

'The combo boxes, the text boxes and the buttons of GTK are higher
#ifdef __USE_GTK__
	Const MoveComboHeight = 34, MoveButtonHeight = 34
#else
	Const MoveComboHeight = 21, MoveButtonHeight = 24
#endif

'#Region "Form"
	Constructor frmMoveProcedures
		With This
			.Name = "frmMoveProcedures"
			.Text = ML("Move Procedures")
			#ifdef __USE_GTK__
				.Icon.LoadFromFile(ExePath & "/Resources/VisualFBEditor.ico")
			#else
				.Icon.LoadFromResourceID(1)
			#endif
			.MinimizeBox = False
			.BorderStyle = FormBorderStyle.Sizable
			.StartPosition = FormStartPosition.CenterParent
			.CancelButton = @cmdClose
			.OnShow = @_Form_Show
			.OnClose = @_Form_Close
			.OnResize = @_Form_Resize
			.Designer = @This
			.SetBounds 0, 0, 900, 560
		End With
		For i As Integer = 0 To 1
			With cboFile(i)
				.Name = "cboFile" & WStr(i)
				.Style = cbDropDownList
				.TabIndex = i
				.Tag = Cast(Any Ptr, i)
				.OnSelected = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer), @_cboFile_Selected)
				.Designer = @This
				.Parent = @This
			End With
			With lvItems(i)
				.Name = "lvItems" & WStr(i)
				.TabIndex = IIf(i = 0, 2, 5)
				.Tag = Cast(Any Ptr, i)
				.CheckBoxes = True
				.FullRowSelect = True
				.Columns.Add ML("Name"), , 200, cfLeft
				.Columns.Add ML("Type"), , 110, cfLeft
				.Columns.Add ML("Line"), , 60, cfRight
				.OnItemActivate = @_lvItems_ItemActivate
				.Designer = @This
				.Parent = @This
			End With
		Next
		' cmdToRight
		With cmdToRight
			.Name = "cmdToRight"
			.Text = "->"
			.TabIndex = 3
			.OnClick = @_cmdToRight_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdToLeft
		With cmdToLeft
			.Name = "cmdToLeft"
			.Text = "<-"
			.TabIndex = 4
			.OnClick = @_cmdToLeft_Click
			.Designer = @This
			.Parent = @This
		End With
		' lblFilter
		With lblFilter
			.Name = "lblFilter"
			.Text = ML("Filter") & ":"
			.Parent = @This
		End With
		' txtFilter
		With txtFilter
			.Name = "txtFilter"
			.TabIndex = 6
			.OnChange = @_txtFilter_Change
			.Designer = @This
			.Parent = @This
		End With
		' cmdNewFile
		With cmdNewFile
			.Name = "cmdNewFile"
			.Text = ML("New File") & "..."
			.TabIndex = 7
			.OnClick = @_cmdNewFile_Click
			.Designer = @This
			.Parent = @This
		End With
		' lblInfo
		With lblInfo
			.Name = "lblInfo"
			.Text = ""
			.Parent = @This
		End With
		' cmdApply
		With cmdApply
			.Name = "cmdApply"
			.Text = ML("Apply")
			.TabIndex = 8
			.OnClick = @_cmdApply_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdClose
		With cmdClose
			.Name = "cmdClose"
			.Text = ML("Close")
			.TabIndex = 9
			.OnClick = @_cmdClose_Click
			.Designer = @This
			.Parent = @This
		End With
		PlaceControls
	End Constructor

	Destructor frmMoveProcedures
		If Moves <> 0 Then _Delete(Moves)
	End Destructor

	Private Sub frmMoveProcedures._Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		With fMoveProcedures
			.PlaceControls
			.LoadFiles
		End With
	End Sub

	Private Sub frmMoveProcedures._Form_Close(ByRef Designer As My.Sys.Object, ByRef Sender As Form, ByRef Action As Integer)
		If Not fMoveProcedures.AskPending Then Action = 0
	End Sub

	Private Sub frmMoveProcedures._Form_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
		fMoveProcedures.PlaceControls
	End Sub

	Private Sub frmMoveProcedures._cboFile_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		With fMoveProcedures
			If .bLoading Then Exit Sub
			If ItemIndex = .SideFile(0) AndAlso ItemIndex = .SideFile(1) Then Exit Sub
			If Not .AskPending Then
				.bLoading = True
				For i As Integer = 0 To 1
					.cboFile(i).ItemIndex = .SideFile(i)
				Next
				.bLoading = False
				Exit Sub
			End If
			.LoadFiles
		End With
	End Sub

	Private Sub frmMoveProcedures._txtFilter_Change(ByRef Designer As My.Sys.Object, ByRef Sender As TextBox)
		If Not fMoveProcedures.Visible Then Exit Sub
		fMoveProcedures.TakeChecks
		fMoveProcedures.FillLists
	End Sub

	Private Sub frmMoveProcedures._lvItems_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		'A double click moves the procedure
		fMoveProcedures.MoveItems IIf(@Sender = @fMoveProcedures.lvItems(1), 1, 0), ItemIndex
	End Sub

	Private Sub frmMoveProcedures._cmdToRight_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fMoveProcedures.MoveItems 0
	End Sub

	Private Sub frmMoveProcedures._cmdToLeft_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fMoveProcedures.MoveItems 1
	End Sub

	Private Sub frmMoveProcedures._cmdNewFile_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		With fMoveProcedures
			If Not .AskPending Then Exit Sub
			Dim As SaveFileDialog SaveD
			SaveD.InitialDir = GetFolderName(.Files.Item(.SideFile(0)))
			SaveD.DefaultExt = "bas"
			SaveD.Filter = ML("FreeBasic Module") & " (*.bas)|*.bas|" & ML("FreeBasic Include File") & " (*.bi)|*.bi|" & ML("Other Include File") & " (*.inc)|*.inc|"
			If Not SaveD.Execute Then .LoadFiles: Exit Sub
			Dim As UString FileName = SaveD.FileName
			If Not RenameIsCodeFile(FileName) Then FileName &= ".bas"
			.AddFile FileName, Not FileExists(FileName)
			.bLoading = True
			.cboFile(1).ItemIndex = .FileKeys.IndexOf(RenameFileKey(FileName))
			.bLoading = False
			.LoadFiles
		End With
	End Sub

	Private Sub frmMoveProcedures._cmdApply_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		If fMoveProcedures.Apply Then fMoveProcedures.LoadFiles
	End Sub

	Private Sub frmMoveProcedures._cmdClose_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fMoveProcedures.CloseForm
	End Sub
'#End Region

Function IncludeGraph.Node(ByRef FileName As WString) As Integer
	Dim As UString sKey = RenameFileKey(FileName)
	Dim As Integer i = Keys.IndexOf(sKey)
	If i >= 0 Then Return i
	i = Keys.Count
	Keys.Add sKey
	Files.Add FileName
	If i > UBound(Loaded) Then
		ReDim Preserve Loaded(i * 2 + 63), FirstLink(i * 2 + 63), LastLink(i * 2 + 63)
	End If
	Loaded(i) = False: FirstLink(i) = -1: LastLink(i) = -1
	Return i
End Function

Sub IncludeGraph.Load(iFile As Integer)
	If Loaded(iFile) Then Exit Sub
	Loaded(iFile) = True
	Dim As UString FileName = Files.Item(iFile), sLines(Any)
	Dim As TabWindow Ptr tb = GetTab(FileName)
	Dim As Integer n
	If tb <> 0 Then
		n = tb->txtCode.LinesCount
	ElseIf Not FileExists(FileName) Then
		'A new file
		Exit Sub
	Else
		Dim As WString Ptr pText = LoadFromFile(FileName)
		If pText = 0 Then Exit Sub
		If InStr(*pText, "#") > 0 Then
			Split(Replace(Replace(*pText, WChr(13, 10), WChr(10)), WChr(13), WChr(10)), WChr(10), sLines())
			n = UBound(sLines) + 1
		End If
		_Deallocate(pText)
	End If
	For i As Integer = 0 To n - 1
		Dim As UString sLine
		If tb <> 0 Then sLine = tb->txtCode.Lines(i) Else sLine = sLines(i)
		sLine = LTrim(sLine, Any !"\t ")
		If ..Left(sLine, 1) <> "#" Then Continue For
		sLine = LTrim(Mid(sLine, 2), Any !"\t ")
		If Not StartsWith(LCase(sLine), "include") Then Continue For
		Dim As Integer q1 = InStr(sLine, """"), q2 = InStr(q1 + 1, sLine, """")
		If q1 = 0 OrElse q2 = 0 Then Continue For
		Dim As UString sPath = RenameIncludePath(Mid(sLine, q1 + 1, q2 - q1 - 1), FileName)
		If sPath = "" Then Continue For
		Dim As Integer iTo = Node(sPath)
		If LinkCount > UBound(LinkLine) Then
			ReDim Preserve LinkLine(LinkCount * 2 + 63), LinkFile(LinkCount * 2 + 63), LinkNext(LinkCount * 2 + 63)
		End If
		LinkLine(LinkCount) = i: LinkFile(LinkCount) = iTo: LinkNext(LinkCount) = -1
		If FirstLink(iFile) < 0 Then FirstLink(iFile) = LinkCount Else LinkNext(LastLink(iFile)) = LinkCount
		LastLink(iFile) = LinkCount
		LinkCount += 1
	Next
End Sub

Function IncludeGraph.Reaches(iFrom As Integer, iTo As Integer, Visited() As Boolean) As Boolean
	If iFrom = iTo Then Return True
	If iFrom > UBound(Visited) Then ReDim Preserve Visited(iFrom * 2 + 63)
	If Visited(iFrom) Then Return False
	Visited(iFrom) = True
	Load iFrom
	Dim As Integer i = FirstLink(iFrom)
	While i >= 0
		If Reaches(LinkFile(i), iTo, Visited()) Then Return True
		i = LinkNext(i)
	Wend
	Return False
End Function

'The first line of the file that includes iTo (itself or with the files that it includes)
Function IncludeGraph.LineOf(iFrom As Integer, iTo As Integer, ByRef iNext As Integer) As Integer
	Dim As Boolean Visited(Any)
	ReDim Visited(Keys.Count + 63)
	Load iFrom
	If iFrom <= UBound(Visited) Then Visited(iFrom) = True
	Dim As Integer i = FirstLink(iFrom)
	While i >= 0
		If Reaches(LinkFile(i), iTo, Visited()) Then iNext = LinkFile(i): Return LinkLine(i)
		i = LinkNext(i)
	Wend
	Return -1
End Function

'The path of a file for #include in another file
Private Function RelativeIncludePath(ByRef FileName As WString, ByRef FromFile As WString) As UString
	Dim As UString sFile = Replace(FileName, "\", "/"), sFrom = Replace(FromFile, "\", "/"), Result
	Dim As Integer iCommon, i
	Do
		i = InStr(iCommon + 1, sFile, "/")
		If i = 0 Then Exit Do
		#ifdef __FB_WIN32__
			If LCase(..Left(sFile, i)) <> LCase(..Left(sFrom, i)) Then Exit Do
		#else
			If ..Left(sFile, i) <> ..Left(sFrom, i) Then Exit Do
		#endif
		iCommon = i
	Loop
	'An other disk
	If iCommon = 0 Then Return sFile
	i = InStr(iCommon + 1, sFrom, "/")
	While i > 0
		Result &= "../"
		i = InStr(i + 1, sFrom, "/")
	Wend
	Return Result & Mid(sFile, iCommon + 1)
End Function

'The two halves of the form and the buttons between them
Sub frmMoveProcedures.PlaceControls
	Dim As Integer w = ClientWidth, h = ClientHeight, iHalf, iBottom, iTop, iList
	If w < 300 OrElse h < 250 Then Exit Sub
	iHalf = (w - 90) \ 2
	iBottom = h - MoveButtonHeight - 10
	iTop = MoveComboHeight + 20
	iList = iBottom - 74 - iTop
	cboFile(0).SetBounds 10, 10, iHalf, MoveComboHeight
	cboFile(1).SetBounds w - 10 - iHalf, 10, iHalf, MoveComboHeight
	lvItems(0).SetBounds 10, iTop, iHalf, iList
	lvItems(1).SetBounds w - 10 - iHalf, iTop, iHalf, iList
	cmdToRight.SetBounds iHalf + 20, iTop + iList \ 2 - MoveButtonHeight - 5, 50, MoveButtonHeight
	cmdToLeft.SetBounds iHalf + 20, iTop + iList \ 2 + 5, 50, MoveButtonHeight
	lblInfo.SetBounds 10, iBottom - 66, w - 20, 58
	lblFilter.SetBounds 10, iBottom + (MoveButtonHeight - 16) \ 2, 50, 18
	txtFilter.SetBounds 64, iBottom, IIf(iHalf - 54 > 220, 220, iHalf - 54), MoveButtonHeight
	cmdNewFile.SetBounds w - 370, iBottom, 120, MoveButtonHeight
	cmdApply.SetBounds w - 240, iBottom, 110, MoveButtonHeight
	cmdClose.SetBounds w - 120, iBottom, 110, MoveButtonHeight
End Sub

Sub frmMoveProcedures.AddFile(ByRef FileName As WString, bNew As Boolean = False)
	Dim As UString sKey = RenameFileKey(FileName), sText = FileName
	If FileKeys.Contains(sKey) Then Exit Sub
	FileKeys.Add sKey
	Files.Add FileName
	If bNew Then NewFiles.Add sKey
	If Folder <> "" AndAlso StartsWith(sKey, RenameFileKey(Folder)) Then sText = Mid(FileName, Len(Folder) + 1)
	For i As Integer = 0 To 1
		cboFile(i).AddItem sText
	Next
End Sub

'The files of the project, the open files and the files that they include, if they are in the folder of the project
Sub frmMoveProcedures.CollectFiles
	Dim As WStringList FoundFiles, FoundKeys
	Dim As TreeNode Ptr tn = GetParentNode(tbStart->tn)
	Folder = GetFolderName(tbStart->FileName)
	If RenameIsProjectNode(tn) Then
		Dim As ExplorerElement Ptr ee = tn->Tag
		Folder = GetFolderName(*ee->FileName)
		RenameAddNodeFiles tn, FoundFiles, FoundKeys
	End If
	RenameAddFile tbStart->FileName, FoundFiles, FoundKeys
	Dim As Integer n = FoundFiles.Count
	RenameAddIncludes FoundFiles, FoundKeys
	Files.Clear: FileKeys.Clear: NewFiles.Clear
	For i As Integer = 0 To 1
		cboFile(i).Clear
	Next
	For i As Integer = 0 To FoundFiles.Count - 1
		If FileExists(FoundFiles.Item(i)) AndAlso CBool(i < n OrElse StartsWith(FoundKeys.Item(i), RenameFileKey(Folder))) Then AddFile FoundFiles.Item(i)
	Next
	For j As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If RenameIsCodeFile(tb->FileName) AndAlso FileExists(tb->FileName) Then AddFile tb->FileName
		Next
	Next
End Sub

Sub frmMoveProcedures.LoadLines(iSide As Integer)
	Dim As WStringList Ptr pLines = @Moves->Docs(iSide).Lines
	Dim As UString FileName = Files.Item(SideFile(iSide))
	pLines->Clear
	If NewFiles.Contains(FileKeys.Item(SideFile(iSide))) Then
		pLines->Add ""
	Else
		Dim As TabWindow Ptr tb = GetTab(FileName)
		Dim As EditControl txtFile
		Dim As EditControl Ptr ptxtCode = @txtFile
		Dim As FileEncodings FileEncoding
		Dim As NewLineTypes NewLine
		If tb <> 0 Then ptxtCode = @tb->txtCode Else txtFile.LoadFromFile(FileName, FileEncoding, NewLine)
		For i As Integer = 0 To ptxtCode->LinesCount - 1
			pLines->Add ptxtCode->Lines(i)
		Next
	End If
	Moves->Docs(iSide).Load
End Sub

'Reads the two chosen files, the marks are cleared
Sub frmMoveProcedures.LoadFiles
	For i As Integer = 0 To 1
		SideFile(i) = cboFile(i).ItemIndex
	Next
	ReadFiles
End Sub

Sub frmMoveProcedures.ReadFiles
	If Moves <> 0 Then _Delete(Moves)
	Moves = _New(ProcedureMoves)
	This.Cursor = crWait
	For i As Integer = 0 To 1
		If SideFile(i) >= 0 AndAlso CBool(i = 0 OrElse SideFile(1) <> SideFile(0)) Then LoadLines i
	Next
	'The procedures of the selected lines are checked
	If SelStartLine <> SelEndLine AndAlso SideFile(0) = FileKeys.IndexOf(RenameFileKey(tbStart->FileName)) Then
		For i As Integer = 0 To Moves->Docs(0).ItemsCount - 1
			With Moves->Docs(0).Items(i)
				.bChecked = CBool(.StartLine <= SelEndLine) AndAlso CBool(.EndLine >= SelStartLine)
			End With
		Next
	End If
	SelEndLine = SelStartLine
	This.Cursor = 0
	FillLists
End Sub

Function frmMoveProcedures.PendingCount As Integer
	Dim As Integer n
	If Moves = 0 Then Return 0
	For s As Integer = 0 To 1
		For i As Integer = 0 To Moves->Docs(s).ItemsCount - 1
			If Moves->Docs(s).Items(i).bMove Then n += 1
		Next
	Next
	Return n
End Function

Sub frmMoveProcedures.FillLists
	Dim As UString sFilter = LCase(Trim(txtFilter.Text))
	Dim As Integer nPending = PendingCount
	ReDim Shown(1, Moves->Docs(0).ItemsCount + Moves->Docs(1).ItemsCount)
	For iSide As Integer = 0 To 1
		lvItems(iSide).ListItems.Clear
		ShownCount(iSide) = 0
		'First the ones of the file, then the ones that come from the other file
		For Pass As Integer = 0 To 1
			Dim As Integer s = IIf(Pass = 0, iSide, 1 - iSide)
			For i As Integer = 0 To Moves->Docs(s).ItemsCount - 1
				With Moves->Docs(s).Items(i)
					If .bMove <> CBool(Pass = 1) Then Continue For
					If sFilter <> "" AndAlso InStr(LCase(.Caption), sFilter) = 0 Then Continue For
					Dim As Integer n = ShownCount(iSide)
					Shown(iSide, n) = i * 2 + s
					ShownCount(iSide) = n + 1
					lvItems(iSide).ListItems.Add .Caption
					lvItems(iSide).ListItems.Item(n)->Text(1) = .Kind
					lvItems(iSide).ListItems.Item(n)->Text(2) = IIf(Pass = 0, WStr(.StartLine + 1), WStr("+"))
					If .bChecked Then lvItems(iSide).ListItems.Item(n)->Checked = True
				End With
			Next
		Next
	Next
	Dim As Boolean bTwo = CBool(SideFile(0) >= 0) AndAlso CBool(SideFile(1) >= 0) AndAlso CBool(SideFile(0) <> SideFile(1))
	cmdToRight.Enabled = bTwo
	cmdToLeft.Enabled = bTwo
	cmdApply.Enabled = nPending > 0
	If bTwo Then
		lblInfo.Text = ML("Check the procedures and press the button with the arrow, or double-click a procedure. The files are changed with the button Apply, it can be undone in the editor") & "." & WChr(13, 10) & ML("To move") & ": " & WStr(nPending) & "."
	Else
		lblInfo.Text = ML("Choose another file in the right list or create a new one") & "."
	End If
End Sub

Sub frmMoveProcedures.TakeChecks
	For iSide As Integer = 0 To 1
		For i As Integer = 0 To Min(ShownCount(iSide), lvItems(iSide).ListItems.Count) - 1
			Moves->Docs(Shown(iSide, i) And 1).Items(Shown(iSide, i) \ 2).bChecked = lvItems(iSide).ListItems.Item(i)->Checked
		Next
	Next
End Sub

'Moves the checked procedures of the list to the other list, without checks - the selected one
Sub frmMoveProcedures.MoveItems(iSide As Integer, iOnly As Integer = -1)
	If Moves = 0 OrElse SideFile(0) = SideFile(1) OrElse SideFile(0) < 0 OrElse SideFile(1) < 0 Then Exit Sub
	TakeChecks
	Dim As Integer n
	If iOnly < 0 Then
		For i As Integer = 0 To ShownCount(iSide) - 1
			With Moves->Docs(Shown(iSide, i) And 1).Items(Shown(iSide, i) \ 2)
				If .bChecked Then .bMove = Not .bMove: .bChecked = False: n += 1
			End With
		Next
		If n = 0 Then iOnly = lvItems(iSide).SelectedItemIndex
	End If
	If iOnly >= 0 AndAlso iOnly < ShownCount(iSide) Then
		With Moves->Docs(Shown(iSide, iOnly) And 1).Items(Shown(iSide, iOnly) \ 2)
			.bMove = Not .bMove: .bChecked = False
		End With
		n += 1
	End If
	If n > 0 Then FillLists
End Sub

'False: the user wants to stay with the marked procedures
Function frmMoveProcedures.AskPending As Boolean
	If PendingCount = 0 Then Return True
	Select Case MsgBox(ML("Apply the marked moves?"), ML("Move Procedures"), mtQuestion, btYesNoCancel)
	Case mrYes: Return Apply
	Case mrNo
		For s As Integer = 0 To 1
			For i As Integer = 0 To Moves->Docs(s).ItemsCount - 1
				Moves->Docs(s).Items(i).bMove = False
			Next
		Next
		Return True
	End Select
	Return False
End Function

'How the two files include each other, and what the other files declare
Sub frmMoveProcedures.SetLinks
	Dim As IncludeGraph Ptr Graph = _New(IncludeGraph)
	Dim As Integer iNode(1), iNext, iNextB, iLineA, iLineB
	Dim As Boolean bLinked
	For i As Integer = 0 To 1
		iNode(i) = Graph->Node(Files.Item(SideFile(i)))
	Next
	For i As Integer = 0 To 1
		Moves->Docs(i).IncludeLine = Graph->LineOf(iNode(i), iNode(1 - i), iNext)
		If Moves->Docs(i).IncludeLine >= 0 Then bLinked = True
		Moves->IncludeText(i) = "#include once """ & RelativeIncludePath(Files.Item(SideFile(1 - i)), Files.Item(SideFile(i))) & """"
	Next
	Moves->FirstDoc = -1
	If Not bLinked Then
		'A file that includes both
		For i As Integer = 0 To Files.Count - 1
			Dim As Integer iParent = Graph->Node(Files.Item(i))
			If iParent = iNode(0) OrElse iParent = iNode(1) Then Continue For
			For iDepth As Integer = 0 To 50
				iLineA = Graph->LineOf(iParent, iNode(0), iNext)
				iLineB = Graph->LineOf(iParent, iNode(1), iNextB)
				If iLineA < 0 OrElse iLineB < 0 Then Exit For
				If iLineA <> iLineB Then Moves->FirstDoc = IIf(iLineA < iLineB, 0, 1): Exit For, For
				iParent = iNext
			Next
		Next
	End If
	_Delete(Graph)
	'The declarations in the other files
	Dim As WStringList Others
	Dim As Integer ProjectFrom
	Moves->Declared.Clear
	'(a new file is not on the disk yet)
	Dim As Integer iOld = IIf(NewFiles.Contains(FileKeys.Item(SideFile(0))), 1, 0)
	Dim As UString sSkip = Files.Item(SideFile(1 - iOld))
	If NewFiles.Contains(FileKeys.Item(SideFile(1 - iOld))) Then sSkip = ""
	If Not NewFiles.Contains(FileKeys.Item(SideFile(iOld))) Then CollectOtherFiles GetParentNode(tbStart->tn), Files.Item(SideFile(iOld)), sSkip, True, @Others, ProjectFrom
	For i As Integer = 0 To Others.Count - 1
		Dim As TabWindow Ptr tb = GetTab(Others.Item(i))
		Dim As UString sText
		If tb <> 0 Then
			sText = tb->txtCode.Text
		Else
			Dim As WString Ptr pText = LoadFromFile(Others.Item(i))
			If pText = 0 Then Continue For
			sText = *pText
			_Deallocate(pText)
		End If
		If Not (Moves->Docs(0).Scan->DeclaresHere(sText) OrElse Moves->Docs(1).Scan->DeclaresHere(sText)) Then Continue For
		Dim As WStringList FileLines
		Dim As UString sLines(Any)
		Split(Replace(Replace(sText, WChr(13, 10), WChr(10)), WChr(13), WChr(10)), WChr(10), sLines())
		For j As Integer = 0 To UBound(sLines)
			FileLines.Add sLines(j)
		Next
		Dim As TypeDeclares Scan
		Scan.Scan @FileLines, 2
		Moves->AddDeclared Scan
	Next
End Sub

'The tab of the file; a new file is created and added to the project
Function frmMoveProcedures.EditorOf(iSide As Integer) As TabWindow Ptr
	Dim As UString FileName = Files.Item(SideFile(iSide)), sKey = FileKeys.Item(SideFile(iSide))
	Dim As TabWindow Ptr tb = GetTab(FileName)
	If tb <> 0 Then Return tb
	If Not NewFiles.Contains(sKey) Then Return AddTab(FileName, , , True)
	Dim As Integer ff = FreeFile_
	If Open(FileName For Output As #ff) <> 0 Then CloseFile_(ff): Return 0
	CloseFile_(ff)
	NewFiles.Remove NewFiles.IndexOf(sKey)
	Dim As TreeNode Ptr ptn = GetParentNode(tbStart->tn), tn
	If RenameIsProjectNode(ptn) Then
		Dim As String IconName = GetIconName(FileName)
		Dim As ExplorerElement Ptr ee = _New(ExplorerElement)
		WLet(ee->FileName, FileName)
		tn = GetTreeNodeChild(ptn, FileName)->Nodes.Add(GetFileName(FileName), , FileName, IconName, IconName, True)
		tn->Tag = ee
		If Not EndsWith(ptn->Text, "*") Then ptn->Text = ptn->Text & "*"
	End If
	tb = AddTab(FileName, , tn, True)
	If tb = 0 Then Return 0
	'As the other file: the compiler takes the strings of a file with BOM as WString
	Dim As TabWindow Ptr tbOther = EditorOf(1 - iSide)
	If tbOther <> 0 Then tb->FileEncoding = tbOther->FileEncoding: tb->NewLineType = tbOther->NewLineType
	Return tb
End Function

'Only the changed lines are changed in the editor: the bookmarks and the breakpoints of the other lines stay
Sub frmMoveProcedures.WriteLines(iSide As Integer, tb As TabWindow Ptr)
	With tb->txtCode
		Dim As Integer k = .LinesCount - 1
		.UpdateLock
		.Changing "Move procedures"
		For i As Integer = Moves->Docs(iSide).Lines.Count - 1 To 0 Step -1
			Dim As Integer iOld = Moves->Docs(iSide).Origins(i)
			If iOld < 0 Then
				.InsertLine k + 1, Moves->Docs(iSide).Lines.Item(i)
			Else
				While k > iOld
					.DeleteLine k
					k -= 1
				Wend
				k -= 1
			End If
		Next
		While k >= 0
			.DeleteLine k
			k -= 1
		Wend
		If .LinesCount = 0 Then .InsertLine 0, ""
		'The caret can be in the lines that are cut out
		Dim As Integer iStartLine, iEndLine, iStartChar, iEndChar
		.GetSelection iStartLine, iEndLine, iStartChar, iEndChar
		iEndLine = Max(0, Min(iEndLine, .LinesCount - 1))
		iEndChar = Max(0, Min(iEndChar, Len(.Lines(iEndLine))))
		.SetSelection iEndLine, iEndLine, iEndChar, iEndChar, True
		bNotDesignForms = True
		.Changed "Move procedures"
		bNotDesignForms = False
		.UpdateUnLock
	End With
End Sub

'Moves the marked procedures in the editor. False: nothing is changed
Function frmMoveProcedures.Apply As Boolean
	Dim As Integer nMoves = PendingCount, nLines(1)
	Dim As UString sTitle = ML("Move Procedures"), s, sNewLine = WChr(13, 10)
	Dim As Boolean bMarks(1, Max(Moves->Docs(0).ItemsCount, Moves->Docs(1).ItemsCount))
	If nMoves = 0 Then Return False
	For i As Integer = 0 To 1
		nLines(i) = Moves->Docs(i).Lines.Count
		For j As Integer = 0 To Moves->Docs(i).ItemsCount - 1
			bMarks(i, j) = Moves->Docs(i).Items(j).bMove
		Next
	Next
	This.Cursor = crWait
	SetLinks
	Dim As Boolean bOK = Moves->Build
	This.Cursor = 0
	If Not bOK Then
		Select Case Moves->ErrorText
		Case "include": s = ML("There is no place for #include of the other file: the procedures are in #if or in a namespace up to the end of the file")
		Case "place": s = ML("There is no place for the procedures in the other file: its end is in #if, in a namespace or in Extern")
		Case Else: s = ML("The procedures can not be cut out of the file")
		End Select
		MsgBox s & ".", sTitle, mtWarning
	Else
		s = ML("Procedures to move") & ": " & WStr(nMoves) & "." & sNewLine
		If Moves->AddedInclude Then s &= ML("#include of the other file is added") & "." & sNewLine
		If Moves->AddedDeclares > 0 Then s &= ML("Added declarations") & ": " & WStr(Moves->AddedDeclares) & "." & sNewLine
		If Moves->LateNames.Count > 0 Then
			s &= sNewLine & ML("The moved code uses names that are declared after the line that includes its new file. Their declarations must be moved before that line") & ":" & sNewLine
			For i As Integer = 0 To Moves->LateNames.Count - 1
				If i = 20 Then s &= ", ...": Exit For
				s &= IIf(i = 0, "", ", ") & Moves->LateNames.Item(i)
			Next
			s &= sNewLine
		End If
		bOK = MsgBox(s & sNewLine & ML("Continue?"), sTitle, IIf(Moves->LateNames.Count > 0, mtWarning, mtQuestion), btYesNo) = mrYes
	End If
	If bOK Then
		Dim As TabWindow Ptr tb(1)
		For i As Integer = 0 To 1
			Dim As Boolean bNew = NewFiles.Contains(FileKeys.Item(SideFile(i)))
			tb(i) = EditorOf(i)
			If tb(i) = 0 Then
				bOK = False
			ElseIf Not bNew AndAlso tb(i)->txtCode.LinesCount <> nLines(i) Then
				bOK = False
			End If
			If Not bOK Then MsgBox ML("File not found") & ": " & Files.Item(SideFile(i)), sTitle, mtWarning: Exit For
		Next
		If bOK Then
			For i As Integer = 0 To 1
				WriteLines i, tb(i)
			Next
			tbStart->SelectTab
			ShowMessages ML("Moved procedures") & ": " & WStr(nMoves) & " (" & Files.Item(SideFile(0)) & ", " & Files.Item(SideFile(1)) & ")"
			For i As Integer = 0 To Moves->LateNames.Count - 1
				ShowMessages ML("Declared after the line that includes the file") & ": " & Moves->LateNames.Item(i)
			Next
			'The lists are read again
			For i As Integer = 0 To 1
				For j As Integer = 0 To Moves->Docs(i).ItemsCount - 1
					Moves->Docs(i).Items(j).bMove = False
				Next
			Next
			Return True
		End If
	End If
	'The files as they are, with the marks
	ReadFiles
	For i As Integer = 0 To 1
		For j As Integer = 0 To Min(Moves->Docs(i).ItemsCount - 1, UBound(bMarks, 2))
			Moves->Docs(i).Items(j).bMove = bMarks(i, j)
		Next
	Next
	FillLists
	Return False
End Function

Sub MoveProcedures
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 Then Exit Sub
	If Not RenameIsCodeFile(tb->FileName) OrElse Not FileExists(tb->FileName) Then
		MsgBox ML("Save the file first"), ML("Move Procedures"), mtInfo
		Exit Sub
	End If
	Dim As Integer iStartChar, iEndChar
	With fMoveProcedures
		.tbStart = tb
		tb->txtCode.GetSelection .SelStartLine, .SelEndLine, iStartChar, iEndChar
		.bLoading = True
		.txtFilter.Text = ""
		.CollectFiles
		.cboFile(0).ItemIndex = .FileKeys.IndexOf(RenameFileKey(tb->FileName))
		.cboFile(1).ItemIndex = .cboFile(0).ItemIndex
		.bLoading = False
		.ShowModal *pfrmMain
		If .Moves <> 0 Then _Delete(.Moves): .Moves = 0
	End With
End Sub
