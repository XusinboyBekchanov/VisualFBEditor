'#########################################################
'#  frmHistory.frm                                       #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################
'The savings of a file (its backup files) and what each of them deleted, added and changed

#include once "frmHistory.bi"

Dim Shared As frmHistory fHistory
pfHistory = @fHistory

'The combo boxes, the check boxes and the buttons of GTK are higher
#ifdef __USE_GTK__
	Const HistoryComboHeight = 34, HistoryButtonHeight = 34
#else
	Const HistoryComboHeight = 21, HistoryButtonHeight = 24
#endif
#ifdef __USE_WINAPI__
	Const ShiftIsMouseKey = True 'MK_SHIFT
#else
	Const ShiftIsMouseKey = False
#endif
Const HistoryScrollSize = 17, HistoryListWidth = 210

'#Region "Form"
	Constructor frmHistory
		With This
			.Name = "frmHistory"
			.Text = ML("History of Changes")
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
			.OnResize = @_Form_Resize
			.Designer = @This
			.SetBounds 0, 0, 1100, 620
		End With
		' lvVersions
		With lvVersions
			.Name = "lvVersions"
			.TabIndex = 0
			.FullRowSelect = True
			.Columns.Add ML("Saved"), , HistoryListWidth - 25, cfLeft
			.OnSelectedItemChanged = @_lvVersions_SelectedItemChanged
			.Designer = @This
			.Parent = @This
		End With
		' cboCompare
		With cboCompare
			.Name = "cboCompare"
			.Style = cbDropDownList
			.TabIndex = 1
			.OnSelected = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer), @_cboCompare_Selected)
			.Designer = @This
			.Parent = @This
		End With
		' chkAllLines
		With chkAllLines
			.Name = "chkAllLines"
			.Text = ML("Show all lines")
			.TabIndex = 2
			.OnClick = @_chkAllLines_Click
			.Designer = @This
			.Parent = @This
		End With
		' cboView
		With cboView
			.Name = "cboView"
			.Style = cbDropDownList
			.TabIndex = 3
			.OnSelected = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer), @_cboView_Selected)
			.Designer = @This
			.Parent = @This
		End With
		' chkHideSpaces
		With chkHideSpaces
			.Name = "chkHideSpaces"
			.Text = ML("Hide whitespace changes")
			.TabIndex = 4
			.OnClick = @_chkHideSpaces_Click
			.Designer = @This
			.Parent = @This
		End With
		' pnlDiff
		With pnlDiff
			.Name = "pnlDiff"
			.Text = ""
			.TabIndex = 5
			.TabStop = True
			.DoubleBuffered = True
			.OnPaint = @_pnlDiff_Paint
			.OnMouseDown = @_pnlDiff_MouseDown
			.OnMouseMove = @_pnlDiff_MouseMove
			.OnMouseUp = @_pnlDiff_MouseUp
			.OnMouseWheel = @_pnlDiff_MouseWheel
			.OnKeyDown = @_pnlDiff_KeyDown
			.Cursor = crIBeam
			mnuDiff.Add ML("Copy") & !"\tCtrl+C", "Copy", "Copy", @_mnuDiff_Click
			mnuDiff.Add ML("Select All") & !"\tCtrl+A", "", "SelectAll", @_mnuDiff_Click
			.ContextMenu = @mnuDiff
			.Designer = @This
			.Parent = @This
			#ifdef __USE_GTK__
				'Else a panel does not get the focus in GTK and Ctrl+C does not work
				gtk_widget_set_can_focus(.widget, True)
			#endif
		End With
		' scrVert
		With scrVert
			.Name = "scrVert"
			.Style = ScrollBarControlStyle.sbVertical
			.ArrowChangeSize = 1
			.OnScroll = @_scrDiff_Scroll
			.Designer = @This
			.Parent = @This
		End With
		' scrHorz
		With scrHorz
			.Name = "scrHorz"
			.Style = ScrollBarControlStyle.sbHorizontal
			.ArrowChangeSize = 1
			.OnScroll = @_scrDiff_Scroll
			.Designer = @This
			.Parent = @This
		End With
		' lblInfo
		With lblInfo
			.Name = "lblInfo"
			.Text = ""
			.Parent = @This
		End With
		' lblQuestion
		With lblQuestion
			.Name = "lblQuestion"
			.Text = ""
			.Parent = @This
		End With
		' cmdRestore
		With cmdRestore
			.Name = "cmdRestore"
			.Text = ML("Restore this Version")
			.TabIndex = 6
			.OnClick = @_cmdRestore_Click
			.Designer = @This
			.Parent = @This
		End With
		' cmdClose
		With cmdClose
			.Name = "cmdClose"
			.Text = ML("Close")
			.TabIndex = 7
			.OnClick = @_cmdClose_Click
			.Designer = @This
			.Parent = @This
		End With
		PlaceControls
	End Constructor

	Private Sub frmHistory._Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		With fHistory
			.lvVersions.Visible = Not .bExternal
			.cboCompare.Visible = Not .bExternal
			.lblQuestion.Visible = .bExternal
			.cmdRestore.Text = IIf(.bExternal, ML("Yes"), ML("Restore this Version"))
			.cmdClose.Text = IIf(.bExternal, ML("No"), ML("Close"))
			.PlaceControls
			.bLoading = True
			.cboCompare.Clear
			.cboCompare.AddItem ML("Changes of this version")
			.cboCompare.AddItem ML("Differences from the current code")
			.cboCompare.ItemIndex = 0
			.cboView.Clear
			.cboView.AddItem ML("Unified view")
			.cboView.AddItem ML("Split view")
			.bSplit = piniSettings->ReadBool("Options", "HistorySplitView", False)
			.cboView.ItemIndex = IIf(.bSplit, 1, 0)
			.SelSide = IIf(.bSplit, 1, 0)
			.chkHideSpaces.Checked = piniSettings->ReadBool("Options", "HistoryHideWhitespace", False)
			.lvVersions.ListItems.Clear
			For i As Integer = 0 To .VersionCount - 1
				.lvVersions.ListItems.Add .Versions(i).Caption
			Next
			.lvVersions.SelectedItemIndex = 0
			.bLoading = False
			.ShowVersion 0
		End With
	End Sub

	Private Sub frmHistory._Form_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
		fHistory.PlaceControls
	End Sub

	Private Sub frmHistory._lvVersions_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		With fHistory
			If .bLoading OrElse ItemIndex < 0 OrElse ItemIndex = .Current Then Exit Sub
			.ShowVersion ItemIndex
		End With
	End Sub

	Private Sub frmHistory._cboCompare_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		If Not fHistory.bLoading Then fHistory.ShowVersion fHistory.Current
	End Sub

	Private Sub frmHistory._cboView_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		With fHistory
			If .bLoading OrElse .bSplit = CBool(ItemIndex = 1) Then Exit Sub
			'The same code stays at the top
			Dim As Integer iTop, iRow = -1
			If .TopRow < .ViewCount Then iRow = Max(.ViewRow(.TopRow, 0), .ViewRow(.TopRow, 1))
			.bSplit = ItemIndex = 1
			.SelSide = IIf(.bSplit, 1, 0)
			While iTop < .ViewCount - 1 AndAlso .ViewRow(iTop, 0) < iRow AndAlso .ViewRow(iTop, 1) < iRow
				iTop += 1
			Wend
			.SelStartRow = 0: .SelStartChar = 0: .SelEndRow = 0: .SelEndChar = 0
			.ScrollTo iTop, .LeftChar
			piniSettings->WriteBool "Options", "HistorySplitView", .bSplit
		End With
	End Sub

	Private Sub frmHistory._chkAllLines_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		If Not fHistory.bLoading Then fHistory.ShowVersion fHistory.Current
	End Sub

	Private Sub frmHistory._chkHideSpaces_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		If fHistory.bLoading Then Exit Sub
		piniSettings->WriteBool "Options", "HistoryHideWhitespace", Sender.Checked
		fHistory.ShowVersion fHistory.Current
	End Sub

	Private Sub frmHistory._pnlDiff_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
		fHistory.PaintDiff Canvas
	End Sub

	Private Sub frmHistory._pnlDiff_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
		With fHistory
			.pnlDiff.SetFocus
			If MouseButton <> 0 Then Exit Sub
			#ifdef __USE_WINAPI__
				SetCapture .pnlDiff.Handle
			#endif
			.bSelecting = True
			If (Shift And IIf(ShiftIsMouseKey, 4, Keys.ShiftMask)) = 0 Then
				.bFindStart = True: .FindStartX = x: .FindStartY = y
				.SelSide = IIf(.bSplit AndAlso x >= .SideLeft(1), 1, 0)
			End If
			.bFindEnd = True: .FindEndX = x: .FindEndY = y
			.pnlDiff.Repaint
		End With
	End Sub

	Private Sub frmHistory._pnlDiff_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
		With fHistory
			If Not .bSelecting Then Exit Sub
			.bFindEnd = True: .FindEndX = x: .FindEndY = y
			'Out of the panel or of its side: it scrolls
			Dim As Integer iTop = .TopRow, iLeft = .LeftChar
			If y < 0 Then iTop -= 1 Else If y >= .pnlDiff.ClientHeight Then iTop += 1
			If x < .SideLeft(.SelSide) Then iLeft -= 2 Else If x >= .SideRight(.SelSide) Then iLeft += 2
			If iTop <> .TopRow OrElse iLeft <> .LeftChar Then .ScrollTo iTop, iLeft Else .pnlDiff.Repaint
		End With
	End Sub

	Private Sub frmHistory._pnlDiff_MouseUp(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
		If MouseButton <> 0 OrElse Not fHistory.bSelecting Then Exit Sub
		fHistory.bSelecting = False
		#ifdef __USE_WINAPI__
			ReleaseCapture
		#endif
	End Sub

	Private Sub frmHistory._mnuDiff_Click(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Object)
		If Sender.ToString = "Copy" Then fHistory.CopySelection Else fHistory.SelectAll
	End Sub

	Private Sub frmHistory._pnlDiff_MouseWheel(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Direction As Integer, x As Integer, y As Integer, Shift As Integer)
		With fHistory
			'Windows gives 1 for the wheel up, the others -1
			#ifdef __USE_WINAPI__
				.ScrollTo .TopRow - Sgn(Direction) * 3, .LeftChar
			#else
				.ScrollTo .TopRow + Sgn(Direction) * 3, .LeftChar
			#endif
		End With
	End Sub

	Private Sub frmHistory._pnlDiff_KeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
		#ifdef __USE_GTK__
			Const KeyPageUp = GDK_KEY_Page_Up, KeyPageDown = GDK_KEY_Page_Down
		#else
			Const KeyPageUp = 33, KeyPageDown = 34
		#endif
		With fHistory
			If (Shift And Keys.CtrlMask) <> 0 Then
				#ifdef __USE_GTK__
					If Key = GDK_KEY_C Then .CopySelection: Exit Sub
					If Key = GDK_KEY_A Then .SelectAll: Exit Sub
				#endif
				If Key = Keys.Key_C Then .CopySelection: Exit Sub
				If Key = Keys.Key_A Then .SelectAll: Exit Sub
			End If
			Dim As Integer iPage = Max(1, .pnlDiff.ClientHeight \ Max(1, .RowHeight) - 1)
			Select Case Key
			Case Keys.Key_Up: .ScrollTo .TopRow - 1, .LeftChar
			Case Keys.Key_Down: .ScrollTo .TopRow + 1, .LeftChar
			Case Keys.Key_Left: .ScrollTo .TopRow, .LeftChar - 4
			Case Keys.Key_Right: .ScrollTo .TopRow, .LeftChar + 4
			Case Keys.Key_Home: .ScrollTo 0, 0
			Case Keys.Key_End: .ScrollTo .ViewCount, .LeftChar
			Case KeyPageUp: .ScrollTo .TopRow - iPage, .LeftChar
			Case KeyPageDown: .ScrollTo .TopRow + iPage, .LeftChar
			End Select
		End With
	End Sub

	Private Sub frmHistory._scrDiff_Scroll(ByRef Designer As My.Sys.Object, ByRef Sender As ScrollBarControl, ByRef NewPos As Integer)
		With fHistory
			If .bLoading Then Exit Sub
			If @Sender = @.scrVert Then .TopRow = NewPos Else .LeftChar = NewPos
			.pnlDiff.Repaint
		End With
	End Sub

	Private Sub frmHistory._cmdRestore_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		If fHistory.bExternal Then
			fHistory.bReload = True
			fHistory.CloseForm
		Else
			fHistory.Restore
		End If
	End Sub

	Private Sub frmHistory._cmdClose_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		fHistory.CloseForm
	End Sub
'#End Region

Sub frmHistory.PlaceControls
	Dim As Integer w = ClientWidth, h = ClientHeight, iLeft = HistoryListWidth + 20, iTop = HistoryComboHeight + 20, iBottom, iComboTop = 10
	If w < 450 OrElse h < 200 Then Exit Sub
	iBottom = h - HistoryButtonHeight - 20
	If bExternal Then
		'The question is over the combo box, the changes take the place of the list
		iLeft = 10: iComboTop = 52: iTop += 42
		lblQuestion.SetBounds 10, 8, w - 20, 40
	Else
		lvVersions.SetBounds 10, 10, HistoryListWidth, iBottom - 10
	End If
	Dim As Integer nAll = w - iLeft - IIf(bExternal, 30, 40), nCompare = IIf(bExternal, 0, Min(280, nAll * 29 \ 100)), nView = Min(170, nAll * 19 \ 100), nLines = (nAll - nCompare - nView) * 45 \ 100
	If bExternal Then nCompare = -10 Else cboCompare.SetBounds iLeft, 10, nCompare, HistoryComboHeight
	cboView.SetBounds iLeft + nCompare + 10, iComboTop, nView, HistoryComboHeight
	chkAllLines.SetBounds iLeft + nCompare + nView + 20, iComboTop, nLines, HistoryComboHeight
	chkHideSpaces.SetBounds iLeft + nCompare + nView + nLines + 30, iComboTop, nAll - nCompare - nView - nLines, HistoryComboHeight
	pnlDiff.SetBounds iLeft, iTop, w - 10 - HistoryScrollSize - iLeft, iBottom - HistoryScrollSize - iTop
	scrVert.SetBounds w - 10 - HistoryScrollSize, iTop, HistoryScrollSize, iBottom - HistoryScrollSize - iTop
	scrHorz.SetBounds iLeft, iBottom - HistoryScrollSize, w - 10 - HistoryScrollSize - iLeft, HistoryScrollSize
	lblInfo.SetBounds 10, iBottom + 13, w - 330, 20
	cmdRestore.SetBounds w - 310, iBottom + 10, 200, HistoryButtonHeight
	cmdClose.SetBounds w - 100, iBottom + 10, 90, HistoryButtonHeight
	ScrollTo TopRow, LeftChar
End Sub

Sub frmHistory.AddVersion(ByRef Caption As WString, ByRef OldFile As WString, ByRef NewFile As WString)
	If VersionCount > UBound(Versions) Then ReDim Preserve Versions(VersionCount * 2 + 63)
	Versions(VersionCount).Caption = Caption
	Versions(VersionCount).OldFile = OldFile
	Versions(VersionCount).NewFile = NewFile
	VersionCount += 1
End Sub

Private Function HistoryFileBytes(ByRef FileName As WString) As String
	Dim As Integer Fn = FreeFile_
	Dim As String Buff
	If Open(FileName For Binary Access Read As #Fn) = 0 Then
		Buff = Space(LOF(Fn))
		If Len(Buff) > 0 Then Get #Fn, , Buff
	End If
	CloseFile_(Fn)
	Return Buff
End Function

'A backup file (GetBakFileName) has the code before the saving at its time: the code after it is in the next one, for the last
'saving in the file itself
Sub frmHistory.CollectVersions
	Dim As UString Folder = GetFolderName(GetBakFileName(tb->FileName)), BaseName = GetFileName(tb->FileName) & "_"
	Dim As WStringList Files
	Dim As WString * 1024 f = Dir(Folder & BaseName & "*.bak")
	VersionCount = 0
	While f <> ""
		'Name.ext_yyyymmdd_hhmm.bak
		Dim As String sTime = Mid(f, Len(BaseName) + 1, 13)
		Dim As Boolean bBackup = Len(f) = Len(BaseName) + 17 AndAlso Mid(sTime, 9, 1) = "_"
		For i As Integer = 0 To Len(sTime) - 1
			If i <> 8 AndAlso (sTime[i] < Asc("0") OrElse sTime[i] > Asc("9")) Then bBackup = False
		Next
		If bBackup Then
			Dim As Integer i = Files.Count
			While i > 0 AndAlso Right(Files.Item(i - 1), 17) > Right(f, 17)
				i -= 1
			Wend
			Files.Insert i, Folder & f
		End If
		f = Dir()
	Wend
	If tb->txtCode.Modified Then AddVersion ML("Unsaved changes"), tb->FileName, ""
	Dim As String sNew = HistoryFileBytes(tb->FileName), sOld
	Dim As UString NewFile = tb->FileName
	For i As Integer = Files.Count - 1 To 0 Step -1
		sOld = HistoryFileBytes(Files.Item(i))
		'Savings without changes are not shown
		If sOld <> sNew Then
			Dim As String sTime = Mid(Files.Item(i), Len(Files.Item(i)) - 16, 13)
			AddVersion Mid(sTime, 1, 4) & "-" & Mid(sTime, 5, 2) & "-" & Mid(sTime, 7, 2) & "  " & Mid(sTime, 10, 2) & ":" & Mid(sTime, 12, 2), Files.Item(i), NewFile
			NewFile = Files.Item(i)
			sNew = sOld
		End If
	Next
	'The oldest code
	If sNew <> "" OrElse VersionCount = 0 Then AddVersion ML("First version"), "", NewFile
End Sub

Function frmHistory.EditorText As WString Ptr
	Dim As Integer n, iPos, nLen
	For i As Integer = 0 To tb->txtCode.LinesCount - 1
		n += tb->txtCode.LineLength(i) + 1
	Next
	Dim As WString Ptr p = _CAllocate((n + 1) * SizeOf(WString))
	If p = 0 Then Return 0
	For i As Integer = 0 To tb->txtCode.LinesCount - 1
		Dim As WString Ptr pLine = @(tb->txtCode.Lines(i))
		nLen = tb->txtCode.LineLength(i)
		If i > 0 Then (*p)[iPos] = 10: iPos += 1
		For j As Integer = 0 To nLen - 1
			(*p)[iPos + j] = (*pLine)[j]
		Next
		iPos += nLen
	Next
	Return p
End Function

'The end of the last line: the editor of GTK does not keep the empty line after it
Private Sub HistoryCutLastEnd(p As WString Ptr)
	If p = 0 Then Exit Sub
	Dim As Integer n = Len(*p)
	If n > 0 AndAlso (*p)[n - 1] = 10 Then n -= 1: (*p)[n] = 0
	If n > 0 AndAlso (*p)[n - 1] = 13 Then (*p)[n - 1] = 0
End Sub

'pNew = 0: the file can not be read now, or it is empty
Sub frmHistory.LoadExternalTexts(ByRef pOld As WString Ptr, ByRef pNew As WString Ptr)
	If tb <> 0 Then
		'With the changes that are not saved: they are lost when the file is read again
		pOld = EditorText
	Else
		pOld = _CAllocate((Len(ExternalOldText) + 1) * SizeOf(WString))
		If pOld Then *pOld = ExternalOldText
	End If
	pNew = LoadFromFile(Versions(0).NewFile)
	HistoryCutLastEnd pOld
	HistoryCutLastEnd pNew
End Sub

'With the tabs like in the editor
Private Function HistoryExpandTabs(p As WString Ptr, nLen As Integer) As UString
	Dim As UString Result
	Dim As Integer iStart, iColumn, iTab = Max(1, TabWidth)
	For i As Integer = 0 To nLen - 1
		If (*p)[i] = 9 Then
			If i > iStart Then Result &= Mid(*p, iStart + 1, i - iStart)
			Result &= Space(iTab - iColumn Mod iTab)
			iColumn += iTab - iColumn Mod iTab
			iStart = i + 1
		Else
			iColumn += 1
		End If
	Next
	If nLen > iStart Then Result &= Mid(*p, iStart + 1, nLen - iStart)
	Return Result
End Function

Sub frmHistory.ShowVersion(Index As Integer)
	If Index < 0 OrElse Index >= VersionCount Then Exit Sub
	Dim As WString Ptr pOld, pNew
	Dim As Integer n, iTab = Max(1, TabWidth)
	Dim As Boolean bWithCurrent = cboCompare.ItemIndex = 1
	Current = Index
	With Versions(Index)
		If bExternal Then
			LoadExternalTexts pOld, pNew
		ElseIf bWithCurrent Then
			If .NewFile = "" Then pOld = EditorText Else pOld = LoadFromFile(.NewFile)
			pNew = EditorText
		Else
			If .OldFile <> "" Then pOld = LoadFromFile(.OldFile)
			If .NewFile = "" Then pNew = EditorText Else pNew = LoadFromFile(.NewFile)
		End If
	End With
	Diff.HideSpaces = chkHideSpaces.Checked
	Diff.Run pOld, pNew, IIf(chkAllLines.Checked, -1, 3)
	MaxChars = 0
	SelStartRow = 0: SelStartChar = 0: SelEndRow = 0: SelEndChar = 0
	bSelecting = False: bFindStart = False: bFindEnd = False
	For i As Integer = 0 To Diff.RowCount - 1
		'The spaces of a line without changes can be different in the old code
		For k As Integer = 0 To IIf(Diff.HideSpaces AndAlso Diff.Rows(i).Kind = drContext, 1, 0)
			Dim As WString Ptr p = Diff.RowText(i, k = 1)
			If p = 0 Then Continue For
			n = 0
			For j As Integer = 0 To Len(*p) - 1
				If (*p)[j] = 9 Then n += iTab - n Mod iTab Else n += 1
			Next
			If n > MaxChars Then MaxChars = n
		Next
	Next
	If Diff.Added + Diff.Deleted + Diff.Changed = 0 Then
		lblInfo.Text = ML("No changes")
	Else
		lblInfo.Text = ML("Added lines") & ": " & Diff.Added & ",   " & ML("Deleted lines") & ": " & Diff.Deleted & ",   " & ML("Changed lines") & ": " & Diff.Changed
	End If
	If bExternal Then
		cmdRestore.Enabled = True
	Else
		cmdRestore.Enabled = Versions(Index).NewFile <> "" AndAlso (tb->txtCode.Modified OrElse Versions(Index).NewFile <> tb->FileName)
	End If
	ScrollTo 0, 0
End Sub

Private Sub HistorySetScroll(ByRef Scroll As ScrollBarControl, nAll As Integer, nPage As Integer, iPos As Integer)
	#ifdef __USE_WINAPI__
		If Scroll.Handle = 0 Then Exit Sub
		Dim As SCROLLINFO SI
		SI.cbSize = SizeOf(SI)
		SI.fMask = SIF_ALL Or SIF_DISABLENOSCROLL
		SI.nMax = Max(0, nAll - 1)
		SI.nPage = nPage
		SI.nPos = iPos
		SetScrollInfo(Scroll.Handle, SB_CTL, @SI, True)
	#else
		Scroll.MaxValue = Max(1, nAll - nPage)
		Scroll.Position = iPos
		Scroll.Enabled = nAll > nPage
	#endif
End Sub

Function frmHistory.ViewCount As Integer
	Return IIf(bSplit, Diff.SplitCount, Diff.RowCount)
End Function

'The row of the difference that is shown in a row of a side, -1 - none
Function frmHistory.ViewRow(iRow As Integer, iSide As Integer) As Integer
	If Not bSplit Then Return iRow
	Return IIf(iSide = 0, Diff.SplitRows(iRow).OldRow, Diff.SplitRows(iRow).NewRow)
End Function

Function frmHistory.ViewText(iRow As Integer, iSide As Integer) As WString Ptr
	Dim As Integer i = ViewRow(iRow, iSide)
	If i < 0 Then Return 0
	Return Diff.RowText(i, bSplit AndAlso iSide = 0)
End Function

Function frmHistory.SideLeft(iSide As Integer) As Integer
	Return IIf(iSide = 1, pnlDiff.ClientWidth \ 2, 0)
End Function

Function frmHistory.SideRight(iSide As Integer) As Integer
	Return IIf(bSplit AndAlso iSide = 0, pnlDiff.ClientWidth \ 2, pnlDiff.ClientWidth)
End Function

Sub frmHistory.ScrollTo(NewTop As Integer, NewLeft As Integer)
	Dim As Integer nRows = Max(1, pnlDiff.ClientHeight \ Max(1, RowHeight)), nChars = Max(1, (SideRight(0) \ Max(1, CharWidth)) - IIf(bSplit, 10, 16))
	Dim As Boolean bOld = bLoading
	TopRow = Max(0, Min(NewTop, ViewCount - nRows))
	LeftChar = Max(0, Min(NewLeft, MaxChars - nChars))
	bLoading = True
	HistorySetScroll scrVert, ViewCount, nRows, TopRow
	HistorySetScroll scrHorz, MaxChars, nChars, LeftChar
	bLoading = bOld
	pnlDiff.Repaint
End Sub

Sub frmHistory.PaintDiff(ByRef Canvas As My.Sys.Drawing.Canvas)
	Dim As Integer w = pnlDiff.ClientWidth, h = pnlDiff.ClientHeight
	Dim As Integer clBack = NormalText.Background, clText = NormalText.Foreground, clNumber = LineNumbers.Foreground
	Dim As Integer clRow(3), clMark(3), clGutter(3)
	If clBack = -1 Then clBack = IIf(DarkMode, BGR(30, 30, 30), clWhite)
	Dim As Boolean bDark = GetRed(clBack) + GetGreen(clBack) + GetBlue(clBack) < 384
	If clText = -1 Then clText = IIf(bDark, clWhite, clBlack)
	clRow(drContext) = clBack: clGutter(drContext) = clBack
	If bDark Then
		If clNumber = -1 Then clNumber = BGR(140, 140, 140)
		clRow(drDeleted) = BGR(66, 30, 34): clMark(drDeleted) = BGR(140, 42, 46): clGutter(drDeleted) = BGR(92, 36, 41)
		clRow(drAdded) = BGR(24, 54, 36): clMark(drAdded) = BGR(33, 110, 57): clGutter(drAdded) = BGR(27, 76, 45)
		clRow(drHeader) = BGR(30, 44, 66): clGutter(drHeader) = clRow(drHeader)
	Else
		If clNumber = -1 Then clNumber = BGR(110, 110, 110)
		clRow(drDeleted) = BGR(255, 235, 233): clMark(drDeleted) = BGR(255, 182, 176): clGutter(drDeleted) = BGR(255, 215, 213)
		clRow(drAdded) = BGR(230, 255, 236): clMark(drAdded) = BGR(158, 236, 178): clGutter(drAdded) = BGR(204, 255, 216)
		clRow(drHeader) = BGR(221, 244, 255): clGutter(drHeader) = clRow(drHeader)
	End If
	If Canvas.Font.Name <> *EditorFontName Then Canvas.Font.Name = *EditorFontName
	If Canvas.Font.Size <> EditorFontSize Then Canvas.Font.Size = EditorFontSize
	Canvas.FillRect Type<My.Sys.Drawing.Rect>(0, 0, w, h), clBack
	'The font is selected by the drawing of a text, then it can be measured
	Canvas.TextOut 0, 0, " ", clText, -1
	Dim As Integer iCharWidth = Max(1, Canvas.TextWidth("0000000000") \ 10), iRowHeight = Max(1, Canvas.TextHeight("Wg") + 2)
	If iCharWidth <> CharWidth OrElse iRowHeight <> RowHeight Then
		CharWidth = iCharWidth
		RowHeight = iRowHeight
		ScrollTo TopRow, LeftChar
	End If
	'A side has a number and the text, in the unified view both numbers are before the text
	Dim As Integer iNumber = (Max(3, Len(Str(Max(Diff.OldText.Count, Diff.NewText.Count)))) + 1) * CharWidth, iGutter = iNumber * IIf(bSplit, 1, 2) + CharWidth, iText = iGutter + CharWidth * 2
	Dim As Integer y, iRow = TopRow, xFind = SideLeft(SelSide) + iText
	If bFindStart Then FindPlace Canvas, FindStartX, FindStartY, xFind, SelStartRow, SelStartChar: bFindStart = False
	If bFindEnd Then FindPlace Canvas, FindEndX, FindEndY, xFind, SelEndRow, SelEndChar: bFindEnd = False
	Dim As Integer iRow1, iChar1, iRow2, iChar2, clSelected = IIf(bDark, BGR(38, 79, 140), BGR(150, 200, 255))
	Dim As Integer clEmpty = IIf(bDark, BGR(42, 42, 45), BGR(242, 242, 244)), clLine = IIf(bDark, BGR(70, 70, 74), BGR(208, 215, 222))
	Dim As Boolean bSelected = GetSelection(iRow1, iChar1, iRow2, iChar2)
	While iRow < ViewCount AndAlso y < h
		'The right side is painted over the long lines of the left one
		For iSide As Integer = 0 To IIf(bSplit, 1, 0)
			Dim As Integer xSide = SideLeft(iSide), xText = xSide + iText, x0 = xText - LeftChar * CharWidth, iDiff = ViewRow(iRow, iSide)
			If iDiff < 0 Then
				Canvas.FillRect Type<My.Sys.Drawing.Rect>(xSide, y, w, y + RowHeight), clEmpty
				Continue For
			End If
			Dim As DiffRow Ptr r = @Diff.Rows(iDiff)
			Dim As WString Ptr p = ViewText(iRow, iSide)
			Canvas.FillRect Type<My.Sys.Drawing.Rect>(xSide, y, w, y + RowHeight), clRow(r->Kind)
			If p <> 0 Then
				Dim As Integer nLen = Len(*p)
				For i As Integer = r->FirstMark To r->FirstMark + r->MarkCount - 1
					Dim As Integer x1 = x0 + Canvas.TextWidth(HistoryExpandTabs(p, Diff.Marks(i).StartChar)), x2 = x0 + Canvas.TextWidth(HistoryExpandTabs(p, Diff.Marks(i).EndChar))
					If x2 > xText Then Canvas.FillRect Type<My.Sys.Drawing.Rect>(Max(x1, xText), y, x2, y + RowHeight), clMark(r->Kind)
				Next
				If bSelected AndAlso iSide = SelSide AndAlso iRow >= iRow1 AndAlso iRow <= iRow2 Then
					Dim As Integer x1 = x0, x2
					If iRow = iRow1 Then x1 += Canvas.TextWidth(HistoryExpandTabs(p, Min(iChar1, nLen)))
					'The end of the line is selected too when the selection goes on
					If iRow = iRow2 Then x2 = x0 + Canvas.TextWidth(HistoryExpandTabs(p, Min(iChar2, nLen))) Else x2 = x0 + Canvas.TextWidth(HistoryExpandTabs(p, nLen)) + CharWidth
					If x2 > Max(x1, xText) Then Canvas.FillRect Type<My.Sys.Drawing.Rect>(Max(x1, xText), y, x2, y + RowHeight), clSelected
				End If
				If nLen > 0 Then
					'Only the part that is seen
					Dim As UString sLine = Mid(HistoryExpandTabs(p, nLen), LeftChar + 1, w \ CharWidth + 200)
					If sLine <> "" Then Canvas.TextOut xText, y + 1, sLine, clText, -1
				End If
			ElseIf iSide = 0 AndAlso (r->OldLine >= 0 OrElse r->NewLine >= 0) Then
				Canvas.TextOut xText, y + 1, "@@  " & ML("Line") & " " & Str(IIf(r->NewLine >= 0, r->NewLine, r->OldLine) + 1), clNumber, -1
			End If
			Canvas.FillRect Type<My.Sys.Drawing.Rect>(xSide, y, xSide + iGutter, y + RowHeight), clGutter(r->Kind)
			If r->Kind <> drHeader Then
				Dim As Integer xNew = IIf(bSplit, xSide + iNumber, iNumber * 2)
				If r->OldLine >= 0 AndAlso iSide = 0 Then Canvas.TextOut iNumber - (Len(Str(r->OldLine + 1))) * CharWidth, y + 1, Str(r->OldLine + 1), clNumber, -1
				If r->NewLine >= 0 AndAlso (iSide = 1 OrElse Not bSplit) Then Canvas.TextOut xNew - (Len(Str(r->NewLine + 1))) * CharWidth, y + 1, Str(r->NewLine + 1), clNumber, -1
				If r->Kind = drDeleted Then Canvas.TextOut xSide + iGutter + CharWidth \ 2, y + 1, "-", clText, -1
				If r->Kind = drAdded Then Canvas.TextOut xSide + iGutter + CharWidth \ 2, y + 1, "+", clText, -1
			End If
		Next
		y += RowHeight
		iRow += 1
	Wend
	If bSplit Then Canvas.FillRect Type<My.Sys.Drawing.Rect>(SideLeft(1) - 1, 0, SideLeft(1), h), clLine
End Sub

Sub frmHistory.FindPlace(ByRef Canvas As My.Sys.Drawing.Canvas, x As Integer, y As Integer, xText0 As Integer, ByRef iRow As Integer, ByRef iChar As Integer)
	iChar = 0
	iRow = Max(0, TopRow + Int(y / RowHeight))
	If iRow >= ViewCount Then
		iRow = Max(0, ViewCount - 1)
		If ViewCount > 0 AndAlso ViewText(iRow, SelSide) <> 0 Then iChar = Len(*ViewText(iRow, SelSide))
		Exit Sub
	End If
	Dim As WString Ptr p = ViewText(iRow, SelSide)
	If p = 0 Then Exit Sub
	Dim As Integer xText = x - xText0 + LeftChar * CharWidth, i1, i2 = Len(*p), k
	If xText <= 0 Then Exit Sub
	'The last char that starts before the mouse
	While i1 < i2
		k = (i1 + i2 + 1) \ 2
		If Canvas.TextWidth(HistoryExpandTabs(p, k)) <= xText Then i1 = k Else i2 = k - 1
	Wend
	If i1 < Len(*p) Then
		If xText * 2 > Canvas.TextWidth(HistoryExpandTabs(p, i1)) + Canvas.TextWidth(HistoryExpandTabs(p, i1 + 1)) Then i1 += 1
	End If
	iChar = i1
End Sub

Function frmHistory.GetSelection(ByRef iRow1 As Integer, ByRef iChar1 As Integer, ByRef iRow2 As Integer, ByRef iChar2 As Integer) As Boolean
	iRow1 = SelStartRow: iChar1 = SelStartChar: iRow2 = SelEndRow: iChar2 = SelEndChar
	If iRow1 > iRow2 OrElse (iRow1 = iRow2 AndAlso iChar1 > iChar2) Then Swap iRow1, iRow2: Swap iChar1, iChar2
	Return iRow2 < ViewCount AndAlso (iRow1 <> iRow2 OrElse iChar1 <> iChar2)
End Function

'Only the code: without the numbers, the signs and the headers
Sub frmHistory.CopySelection
	Dim As Integer iRow1, iChar1, iRow2, iChar2, n, iPos
	If Not GetSelection(iRow1, iChar1, iRow2, iChar2) Then Exit Sub
	For i As Integer = iRow1 To iRow2
		If ViewText(i, SelSide) <> 0 Then n += Len(*ViewText(i, SelSide)) + 2
	Next
	Dim As WString Ptr pText = _CAllocate((n + 1) * SizeOf(WString)), p
	If pText = 0 Then Exit Sub
	Dim As Boolean bFirst = True
	For i As Integer = iRow1 To iRow2
		p = ViewText(i, SelSide)
		If p = 0 Then Continue For
		If Not bFirst Then
			#ifdef __FB_WIN32__
				(*pText)[iPos] = 13: iPos += 1
			#endif
			(*pText)[iPos] = 10: iPos += 1
		End If
		bFirst = False
		For j As Integer = IIf(i = iRow1, iChar1, 0) To IIf(i = iRow2, iChar2, Len(*p)) - 1
			(*pText)[iPos] = (*p)[j]: iPos += 1
		Next
	Next
	If iPos > 0 Then Clipboard.SetAsText *pText
	_Deallocate(pText)
End Sub

Sub frmHistory.SelectAll
	If ViewCount = 0 Then Exit Sub
	SelStartRow = 0: SelStartChar = 0
	SelEndRow = ViewCount - 1: SelEndChar = 0
	If ViewText(SelEndRow, SelSide) <> 0 Then SelEndChar = Len(*ViewText(SelEndRow, SelSide))
	pnlDiff.Repaint
End Sub

'The code of the version comes into the editor, Undo returns the code that was there
Sub frmHistory.Restore
	If Current < 0 OrElse Versions(Current).NewFile = "" Then Exit Sub
	Dim As UString FileName = Versions(Current).NewFile
	If Not FileExists(FileName) Then
		MsgBox ML("File not found") & ": " & FileName, ML("History of Changes"), mtWarning
		Exit Sub
	End If
	tb->txtCode.Changing "Reload"
	tb->txtCode.LoadFromFile(FileName, tb->FileEncoding, tb->NewLineType)
	tb->txtCode.Changed "Reload"
	tb->txtCode.Modified = True
	CloseForm
End Sub

Function HistoryIsOpen() As Boolean
	Return fHistory.bOpen
End Function

'The file was changed by another application: shows what is changed and asks. tb = 0: the file has no tab (a project), it is
'compared with OldText
Function AskExternalChange(ByRef FileName As WString, tb As TabWindow Ptr, ByRef OldText As WString = "") As ExternalChanges
	If Not FileExists(FileName) Then Return ecNotRead
	Dim As WString Ptr pOld, pNew
	With fHistory
		.tb = tb
		.ExternalOldText = OldText
		.Current = -1
		.VersionCount = 0
		.AddVersion "", "", FileName
		.LoadExternalTexts pOld, pNew
		If pNew = 0 AndAlso Len(HistoryFileBytes(FileName)) > 3 Then
			If pOld Then _Deallocate(pOld)
			Return ecNotRead
		End If
		.Diff.HideSpaces = False
		.Diff.Run pOld, pNew, -1
		If .Diff.Added + .Diff.Deleted + .Diff.Changed = 0 Then
			.Diff.Run 0, 0, -1
			Return ecEqual
		End If
		.bExternal = True
		.bReload = False
		.Text = ML("File Changed") & " - " & GetFileName(FileName)
		.lblQuestion.Text = FileName & !"\n" & ML("File was changed by another application. Reload it?")
		.bOpen = True
		.ShowModal *pfrmMain
		.bOpen = False
		.bExternal = False
		.ExternalOldText = ""
		'The memory of the texts
		.Diff.Run 0, 0, -1
		Return IIf(.bReload, ecReload, ecKeep)
	End With
End Function

Sub ReloadHistoryCode
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 Then Exit Sub
	If Not FileExists(tb->FileName) Then
		MsgBox ML("Save the file first"), ML("History of Changes"), mtInfo
		Exit Sub
	End If
	With fHistory
		.tb = tb
		.Current = -1
		.Text = ML("History of Changes") & " - " & GetFileName(tb->FileName)
		.CollectVersions
		If .VersionCount = 1 AndAlso Not AutoCreateBakFiles Then
			MsgBox ML("There are no saved versions of the file. They are made when this option is on") & ": " & ML("Auto create bak files before saving"), ML("History of Changes"), mtInfo
			Exit Sub
		End If
		.bOpen = True
		.ShowModal *pfrmMain
		.bOpen = False
		tb->txtCode.SetFocus
		'The memory of the texts
		.Diff.Run 0, 0, -1
	End With
End Sub
