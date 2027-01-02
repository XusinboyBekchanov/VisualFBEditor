'#########################################################
'#  frmHistory.bi                                        #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################

#include once "Main.bi"
#include once "TabWindow.bi"
#include once "mff/Form.bi"
#include once "mff/Panel.bi"
#include once "mff/Label.bi"
#include once "mff/ListView.bi"
#include once "mff/CheckBox.bi"
#include once "mff/ComboBoxEdit.bi"
#include once "mff/CommandButton.bi"
#include once "mff/ScrollBarControl.bi"
#include once "mff/Menus.bi"
#include once "mff/Clipboard.bi"
#include once "LineDiff.bas"

Using My.Sys.Forms

'One saving of the file
Type HistoryVersion
	Caption As UString
	OldFile As UString 'the code before it, "" - there is none
	NewFile As UString 'the code after it, "" - the code in the editor
End Type

'#Region "Form"
	Type frmHistory Extends Form
		Declare Static Sub _Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		Declare Static Sub _Form_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
		Declare Static Sub _lvVersions_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub _cboCompare_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		Declare Static Sub _cboView_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		Declare Static Sub _chkAllLines_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub _chkHideSpaces_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub _pnlDiff_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
		Declare Static Sub _pnlDiff_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
		Declare Static Sub _pnlDiff_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
		Declare Static Sub _pnlDiff_MouseUp(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
		Declare Static Sub _mnuDiff_Click(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Object)
		Declare Static Sub _pnlDiff_MouseWheel(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Direction As Integer, x As Integer, y As Integer, Shift As Integer)
		Declare Static Sub _pnlDiff_KeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
		Declare Static Sub _scrDiff_Scroll(ByRef Designer As My.Sys.Object, ByRef Sender As ScrollBarControl, ByRef NewPos As Integer)
		Declare Static Sub _cmdRestore_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdClose_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub PlaceControls
		Declare Sub AddVersion(ByRef Caption As WString, ByRef OldFile As WString, ByRef NewFile As WString)
		Declare Sub CollectVersions
		Declare Function EditorText As WString Ptr
		Declare Sub LoadExternalTexts(ByRef pOld As WString Ptr, ByRef pNew As WString Ptr)
		Declare Sub ShowVersion(Index As Integer)
		Declare Sub ScrollTo(NewTop As Integer, NewLeft As Integer)
		Declare Function ViewCount As Integer
		Declare Function ViewRow(iRow As Integer, iSide As Integer) As Integer
		Declare Function ViewText(iRow As Integer, iSide As Integer) As WString Ptr
		Declare Function SideLeft(iSide As Integer) As Integer
		Declare Function SideRight(iSide As Integer) As Integer
		Declare Sub PaintDiff(ByRef Canvas As My.Sys.Drawing.Canvas)
		Declare Sub FindPlace(ByRef Canvas As My.Sys.Drawing.Canvas, x As Integer, y As Integer, xText0 As Integer, ByRef iRow As Integer, ByRef iChar As Integer)
		Declare Function GetSelection(ByRef iRow1 As Integer, ByRef iChar1 As Integer, ByRef iRow2 As Integer, ByRef iChar2 As Integer) As Boolean
		Declare Sub CopySelection
		Declare Sub SelectAll
		Declare Sub Restore
		Declare Constructor

		Dim As ListView lvVersions
		Dim As ComboBoxEdit cboCompare, cboView
		Dim As CheckBox chkAllLines, chkHideSpaces
		Dim As Label lblInfo, lblQuestion
		Dim As Panel pnlDiff
		Dim As ScrollBarControl scrVert, scrHorz
		Dim As CommandButton cmdRestore, cmdClose
		Dim As PopupMenu mnuDiff

		tb As TabWindow Ptr
		Versions(Any) As HistoryVersion
		VersionCount As Integer
		Current As Integer = -1
		bLoading As Boolean
		'The file was changed by another application (AskExternalChange): only its changes and a question are shown
		bExternal As Boolean
		bOpen As Boolean
		bReload As Boolean
		ExternalOldText As UString
		Diff As LineDiff
		bSplit As Boolean 'the old code is on the left side (0), the new one on the right side (1)
		TopRow As Integer
		LeftChar As Integer
		MaxChars As Integer 'the length of the longest line
		CharWidth As Integer
		RowHeight As Integer
		'The selected text: from the start of the dragging to the mouse
		SelSide As Integer 'in the split view the text of one side is selected
		SelStartRow As Integer
		SelStartChar As Integer
		SelEndRow As Integer
		SelEndChar As Integer
		bSelecting As Boolean
		'The places of the mouse, the next painting finds their chars (the font can be measured there)
		bFindStart As Boolean
		bFindEnd As Boolean
		FindStartX As Integer
		FindStartY As Integer
		FindEndX As Integer
		FindEndY As Integer
	End Type

	Common Shared As frmHistory Ptr pfHistory
'#End Region

#ifndef __USE_MAKE__
	#include once "frmHistory.frm"
#endif
