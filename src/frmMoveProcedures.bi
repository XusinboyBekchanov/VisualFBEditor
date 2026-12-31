'#########################################################
'#  frmMoveProcedures.bi                                 #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################

#include once "frmRenameSymbol.bi"
#include once "ProcedureMoves.bas"

Using My.Sys.Forms

'The lines #include of the files, in the order of the lines (each file is read once)
Type IncludeGraph
	Files As WStringList
	Keys As WStringList
	Loaded(Any) As Boolean
	FirstLink(Any) As Integer
	LastLink(Any) As Integer
	LinkLine(Any) As Integer
	LinkFile(Any) As Integer
	LinkNext(Any) As Integer
	LinkCount As Integer
	Declare Function Node(ByRef FileName As WString) As Integer
	Declare Sub Load(iFile As Integer)
	Declare Function Reaches(iFrom As Integer, iTo As Integer, Visited() As Boolean) As Boolean
	Declare Function LineOf(iFrom As Integer, iTo As Integer, ByRef iNext As Integer) As Integer '-1: it is not included
End Type

'#Region "Form"
	Type frmMoveProcedures Extends Form
		Declare Static Sub _Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		Declare Static Sub _Form_Close(ByRef Designer As My.Sys.Object, ByRef Sender As Form, ByRef Action As Integer)
		Declare Static Sub _Form_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
		Declare Static Sub _cboFile_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		Declare Static Sub _txtFilter_Change(ByRef Designer As My.Sys.Object, ByRef Sender As TextBox)
		Declare Static Sub _lvItems_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub _cmdToRight_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdToLeft_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdNewFile_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdApply_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdClose_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub PlaceControls
		Declare Sub AddFile(ByRef FileName As WString, bNew As Boolean = False)
		Declare Sub CollectFiles
		Declare Sub LoadLines(iSide As Integer)
		Declare Sub LoadFiles
		Declare Sub ReadFiles
		Declare Sub FillLists
		Declare Sub TakeChecks
		Declare Sub MoveItems(iSide As Integer, iOnly As Integer = -1)
		Declare Function PendingCount As Integer
		Declare Function AskPending As Boolean
		Declare Sub SetLinks
		Declare Function EditorOf(iSide As Integer) As TabWindow Ptr
		Declare Sub WriteLines(iSide As Integer, tb As TabWindow Ptr)
		Declare Function Apply As Boolean
		Declare Constructor
		Declare Destructor

		Dim As Label lblFilter, lblInfo
		Dim As ComboBoxEdit cboFile(1)
		Dim As TextBox txtFilter
		Dim As CommandButton cmdToRight, cmdToLeft, cmdNewFile, cmdApply, cmdClose
		Dim As ListView lvItems(1)

		tbStart As TabWindow Ptr
		SelStartLine As Integer
		SelEndLine As Integer
		bLoading As Boolean
		Folder As UString 'The folder of the project
		Files As WStringList
		FileKeys As WStringList
		NewFiles As WStringList 'The files that are created with the first procedures
		SideFile(1) As Integer
		Moves As ProcedureMoves Ptr
		Shown(Any, Any) As Integer 'The items of the lists: the index * 2 + the file where the procedure is now
		ShownCount(1) As Integer
	End Type

	Common Shared As frmMoveProcedures Ptr pfMoveProcedures
'#End Region

Declare Sub MoveProcedures

#ifndef __USE_MAKE__
	#include once "frmMoveProcedures.frm"
#endif
