'#########################################################
'#  frmSymbols.bi                                        #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#########################################################

#include once "frmRenameSymbol.bi"

Using My.Sys.Forms

'The kinds of the names, in the order of cboKind
Enum SymbolKinds
	skAll
	skTypes
	skEnums
	skProcedures
	skMembers
	skVariables
	skLocals
	skConstants
End Enum

'Strings with numbers: a list with a search is too slow for the names of a big project
Type SymbolHash
	Heads(65535) As Integer
	Keys(Any) As UString
	Values(Any) As Integer
	NextItems(Any) As Integer
	Count As Integer
	Declare Sub Clear
	Declare Function Find(ByRef sKey As WString) As Integer '-1: there is none
	Declare Sub Set(ByRef sKey As WString, Value As Integer)
	Private:
	Declare Function Bucket(ByRef sKey As WString) As Integer
End Type

'One name; all its declarations (Declare and the body, the overloaded procedures) are renamed together
Type SymbolRow
	Name As UString
	NameL As UString
	Owner As UString 'The type or the enum of a member
	ElementType As ElementTypes
	Kind As SymbolKinds
	bChecked As Boolean
	bLocal As Boolean
	iFile As Integer
	ProcStart As Integer 'The procedure of a local name
	ProcEnd As Integer
	FirstDecl As Integer
	LastDecl As Integer
	NextSame As Integer 'The next row with the same name
End Type

Type SymbolDecl
	iRow As Integer
	iFile As Integer
	iLine As Integer
	NextDecl As Integer
End Type

'#Region "Form"
	Type frmSymbols Extends Form
		Declare Static Sub _Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		Declare Static Sub _tmrLoad_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As TimerComponent)
		Declare Static Sub _tmrFilter_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As TimerComponent)
		Declare Static Sub _cboFilter_Selected(ByRef Designer As My.Sys.Object, ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		Declare Static Sub _txtFilter_Change(ByRef Designer As My.Sys.Object, ByRef Sender As TextBox)
		Declare Static Sub _lvNames_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub _cmdCheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdUncheckAll_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdRenameOne_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdRename_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdCancel_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub ClearData
		Declare Sub CollectNames
		Declare Sub CollectOpenFile(tb As TabWindow Ptr, iFile As Integer)
		Declare Sub CollectClosedFiles
		Declare Sub CollectOutside
		Declare Function FileIndex(ByRef FileName As WString) As Integer
		Declare Sub AddName(te As TypeElement Ptr, ByRef sOwner As WString, iFile As Integer, ProcStart As Integer = -1, ProcEnd As Integer = -1, bVariable As Boolean = False)
		Declare Sub AddMembers(te As TypeElement Ptr, ByRef sOwner As WString, iFile As Integer, iDepth As Integer = 0)
		Declare Sub AddLocals(te As TypeElement Ptr, iFile As Integer)
		Declare Function RowAt(ByRef sNameL As WString, iFile As Integer, iLine As Integer) As Integer
		Declare Function DeclInScope(iDecl As Integer) As Boolean
		Declare Sub SortNames
		Declare Sub TakeChecks
		Declare Sub FillList
		Declare Sub CheckAll(Value As Boolean)
		Declare Function NewNameOf(iRow As Integer) As UString
		Declare Function Collision(iRow As Integer) As UString
		Declare Function DeclText(iDecl As Integer) As UString
		Declare Function GotoName(iRow As Integer) As Boolean
		Declare Sub RenameNames
		Declare Constructor

		Dim As Label lblScope, lblKind, lblFilter, lblPrefix, lblSuffix, lblInfo
		Dim As ComboBoxEdit cboScope, cboKind
		Dim As TextBox txtFilter, txtPrefix, txtSuffix
		Dim As CommandButton cmdCheckAll, cmdUncheckAll, cmdRenameOne, cmdRename, cmdCancel
		Dim As ListView lvNames
		Dim As TimerComponent tmrLoad, tmrFilter

		tbStart As TabWindow Ptr
		SelStartLine As Integer
		SelEndLine As Integer
		bLoaded As Boolean
		bRenameOne As Boolean
		Files As WStringList 'All files where the names are looked for: the project and the files that it includes
		ProjectFiles As Integer 'The first ones of Files are of the project
		FileOpen(Any) As Boolean
		FileOfPath As SymbolHash
		LastPath As UString
		LastIndex As Integer
		Rows(Any) As SymbolRow
		RowCount As Integer
		Decls(Any) As SymbolDecl
		DeclCount As Integer
		RowOfKey As SymbolHash
		RowOfPlace As SymbolHash
		RowOfName As SymbolHash
		Outside As SymbolHash 'The names that are declared in other files (libraries, headers of the compiler)
		OutsideMembers As SymbolHash
		OutsideFiles As WStringList
		Order(Any) As Integer
		Shown(Any) As Integer 'The rows of lvNames
		ShownCount As Integer
		BatchRows(Any) As Integer 'The first row with the name of each item of the renaming
		BatchSure(Any) As Boolean 'There is no other declaration with this name
	End Type

	Common Shared As frmSymbols Ptr pfSymbols
'#End Region

Declare Sub ListOfNames

#ifndef __USE_MAKE__
	#include once "frmSymbols.frm"
#endif
