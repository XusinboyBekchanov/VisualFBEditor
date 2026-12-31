'#########################################################
'#  frmRenameSymbol.bi                                   #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################

#include once "mff/Form.bi"
#include once "mff/Label.bi"
#include once "mff/TextBox.bi"
#include once "mff/ComboBoxEdit.bi"
#include once "mff/CheckBox.bi"
#include once "mff/CommandButton.bi"
#include once "mff/ListView.bi"
#include once "mff/TimerComponent.bi"
#include once "Main.bi"
#include once "TabWindow.bi"

Using My.Sys.Forms

'One place of the name in the code
Type RenameOccurrence
	FileName As UString
	iLine As Integer 'Zero-based
	iChar As Integer 'Zero-based
	Ordinal As Integer 'Which one of the places of the name in the line it is, zero-based
	Kind As Integer '0 - code, 1 - after "." or "->", 2 - comment or string
	iItem As Integer 'Which one of BatchItems it is
	bUnknown As Boolean 'It may be a place of another declaration of the same name
End Type

'One name to rename: Rename Symbol has one, the list of names (frmSymbols) many
Type RenameBatchItem
	sOld As UString
	sNew As UString
	FileName As UString 'Its declaration
	iLine As Integer
	ElementType As ElementTypes
End Type

'#Region "Form"
	Type frmRenameSymbol Extends Form
		Declare Static Sub _cmdFind_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdRename_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdCancel_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdCheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdUncheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		Declare Static Sub _lvResults_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub _cboScope_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		Declare Static Sub _chkText_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub _tmrFind_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As TimerComponent)
		Declare Sub FindOccurrences
		Declare Sub RenameChecked
		Declare Sub CheckAll(Value As Boolean)
		Declare Function CheckNewName(ByRef sNew As WString, ByRef bError As Boolean) As UString
		Declare Function ScanScope(ByRef sWord As WString, bRecord As Boolean, bIncludeText As Boolean) As Integer
		Declare Function ScanEditor(ec As EditControl Ptr, ByRef FileName As WString, ByRef sWord As WString, bRecord As Boolean, bIncludeText As Boolean, Line1 As Integer, Char1 As Integer, Line2 As Integer, Char2 As Integer) As Integer
		Declare Function LeftType(ByRef sText As WString, iChar As Integer, iLine As Integer, iProcStart As Integer, ByRef FileName As WString, iDepth As Integer = 0) As UString
		Declare Function ScanFile(ByRef FileName As WString, ByRef sWord As WString, bRecord As Boolean, bIncludeText As Boolean) As Integer
		Declare Sub CollectFiles
		Declare Function RenameOnDisk(iFirst As Integer, iLast As Integer, bChecked() As Boolean, ByRef iRenamed As Integer, ByRef iSkipped As Integer) As Boolean
		Declare Sub ApplyChecked(bChecked() As Boolean, ByRef DiskFiles As WStringList, ByRef iRenamed As Integer, ByRef iSkipped As Integer, ByRef iFiles As Integer)
		Declare Sub BatchScan(tb As TabWindow Ptr, ByRef Files As WStringList)
		Declare Function DeclarationOutside As Boolean
		Declare Function Start(tb As TabWindow Ptr) As Boolean
		Declare Function FindLocal(ByRef sNameL As WString) As TypeElement Ptr
		Declare Constructor

		Dim As Label lblOld, lblNew, lblScope, lblInfo
		Dim As TextBox txtOld, txtNew
		Dim As ComboBoxEdit cboScope
		Dim As CheckBox chkText
		Dim As CommandButton cmdFind, cmdCheckAll, cmdUncheckAll, cmdRename, cmdCancel
		Dim As ListView lvResults
		Dim As TimerComponent tmrFind

		OldName As UString
		bMember As Boolean
		tbStart As TabWindow Ptr
		teProcedure As TypeElement Ptr
		teTarget As TypeElement Ptr
		AnalyzedCount As Integer
		NameOnlyCount As Integer
		UnknownCount As Integer 'Members in closed files whose type is not known
		SelStartLine As Integer
		SelEndLine As Integer
		SelStartChar As Integer
		SelEndChar As Integer
		ProcStartLine As Integer
		ProcEndLine As Integer
		Occs(Any) As RenameOccurrence
		FileLines(Any) As UString 'The lines of a closed file, ScanEditor reads them when it gets no editor
		OccCount As Integer
		ScopeFiles As WStringList 'The files of the scope "Project and included files", they are collected once
		BatchItems(Any) As RenameBatchItem
		BatchIndex As Integer
		bBatch As Boolean
		teBatch As TypeElement
		'Is the place one of the name BatchItems(iItem): 1 - yes, 0 - no, -1 - it is not known
		BatchMatch As Function(iItem As Integer, teAt As TypeElement Ptr, bLocal As Boolean, ByRef FileName As WString, iLine As Integer, iKind As Integer, bClosed As Boolean) As Integer
	End Type

	Common Shared As frmRenameSymbol Ptr pfRenameSymbol
'#End Region

Declare Sub RenameSymbol
Declare Function RenameIsIdentChar(c As Integer) As Boolean
Declare Function RenameIsValidName(ByRef sName As WString) As Boolean
Declare Function RenameIsCodeFile(ByRef FileName As WString) As Boolean
Declare Function RenameIsTypeName(te As TypeElement Ptr) As Boolean
Declare Function RenameFileKey(ByRef FileName As WString) As UString
Declare Function RenameIsProjectNode(tn As TreeNode Ptr) As Boolean
Declare Sub RenameAddFile(ByRef FileName As WString, ByRef Files As WStringList, ByRef Keys As WStringList)
Declare Sub RenameAddNodeFiles(tn As TreeNode Ptr, ByRef Files As WStringList, ByRef Keys As WStringList)
Declare Function RenameIncludePath(ByRef sPath As WString, ByRef FromFile As WString) As UString
Declare Sub RenameAddIncludes(ByRef Files As WStringList, ByRef Keys As WStringList, SkipIndex As Integer = -1)
Declare Sub RenameReloadFiles(ByRef DiskFiles As WStringList)

#ifndef __USE_MAKE__
	#include once "frmRenameSymbol.frm"
#endif
