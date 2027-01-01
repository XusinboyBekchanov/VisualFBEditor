'#########################################################
'#  frmReferences.frm                                    #
'#  This file is part of VisualFBEditor                  #
'#########################################################
'Project > Add COM Reference, as Project > References of VB6: the list of the registered type libraries (ActiveX, COM DLL,
'Office...) or a file of the user (.tlb, .olb, .ocx, .dll). mff/ComVB6Gen.bi makes of it a header file with the types and
'the constants of the library, the file is added to the project (#688)

#ifdef __USE_WINAPI__
#include once "mff/Form.bi"
#include once "mff/ListView.bi"
#include once "mff/CommandButton.bi"
#include once "mff/Label.bi"
#include once "mff/TextBox.bi"
#include once "mff/ComVB6Gen.bi"

Using My.Sys.Forms

'#Region "Form"
	Type frmReferences Extends Form
		Declare Static Sub _Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		Declare Static Sub _txtSearch_Change(ByRef Designer As My.Sys.Object, ByRef Sender As TextBox)
		Declare Static Sub _lvLibraries_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub _cmdBrowse_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdOK_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub _cmdCancel_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub FillLibraries
		Declare Sub SetLibrary(ByRef Path As WString)
		Declare Constructor
		
		Dim As Label lblSearch, lblFile, lblPrefix, lblTypes
		Dim As TextBox txtSearch, txtFile, txtPrefix, txtTypes
		Dim As ListView lvLibraries
		Dim As CommandButton cmdBrowse, cmdOK, cmdCancel
		Libraries(Any) As ComTypeLibEntry
		LibrariesCount As Integer
		Loaded As Boolean
	End Type
	
	Constructor frmReferences
		' frmReferences
		With This
			.Name = "frmReferences"
			.Text = ML("Add COM Reference")
			.Designer = @This
			.OnShow = @_Form_Show
			.BorderStyle = FormBorderStyle.FixedDialog
			.ControlBox = True
			.MinimizeBox = False
			.MaximizeBox = False
			.StartPosition = FormStartPosition.CenterParent
			.SetBounds 0, 0, 640, 440
		End With
		' lblSearch
		With lblSearch
			.Name = "lblSearch"
			.Text = ML("Search") & ":"
			.TabIndex = 0
			.SetBounds 12, 15, 130, 16
			.Designer = @This
			.Parent = @This
		End With
		' txtSearch
		With txtSearch
			.Name = "txtSearch"
			.TabIndex = 1
			.SetBounds 150, 12, 472, 20
			.Designer = @This
			.OnChange = @_txtSearch_Change
			.Parent = @This
		End With
		' lvLibraries
		With lvLibraries
			.Name = "lvLibraries"
			.TabIndex = 2
			.SetBounds 12, 40, 610, 240
			.Designer = @This
			.OnSelectedItemChanged = @_lvLibraries_SelectedItemChanged
			.Parent = @This
			.Columns.Add ML("Library"), , 250
			.Columns.Add ML("Version"), , 60
			.Columns.Add ML("File"), , 275
		End With
		' lblFile
		With lblFile
			.Name = "lblFile"
			.Text = ML("File") & ":"
			.TabIndex = 3
			.SetBounds 12, 293, 130, 16
			.Designer = @This
			.Parent = @This
		End With
		' txtFile
		With txtFile
			.Name = "txtFile"
			.TabIndex = 4
			.SetBounds 150, 290, 440, 20
			.Designer = @This
			.Parent = @This
		End With
		' cmdBrowse
		With cmdBrowse
			.Name = "cmdBrowse"
			.Text = "..."
			.TabIndex = 5
			.SetBounds 594, 289, 28, 22
			.Designer = @This
			.OnClick = @_cmdBrowse_Click
			.Parent = @This
		End With
		' lblPrefix
		With lblPrefix
			.Name = "lblPrefix"
			.Text = ML("Prefix") & ":"
			.TabIndex = 6
			.SetBounds 12, 321, 130, 16
			.Designer = @This
			.Parent = @This
		End With
		' txtPrefix
		With txtPrefix
			.Name = "txtPrefix"
			.TabIndex = 7
			.SetBounds 150, 318, 120, 20
			.Designer = @This
			.Parent = @This
		End With
		' lblTypes
		With lblTypes
			.Name = "lblTypes"
			.Text = ML("Types (empty: all)") & ":"
			.TabIndex = 8
			.SetBounds 12, 349, 134, 16
			.Designer = @This
			.Parent = @This
		End With
		' txtTypes
		With txtTypes
			.Name = "txtTypes"
			.Hint = "Application,Workbook,Worksheet,Range"
			.TabIndex = 9
			.SetBounds 150, 346, 472, 20
			.Designer = @This
			.Parent = @This
		End With
		' cmdOK
		With cmdOK
			.Name = "cmdOK"
			.Text = ML("Add")
			.TabIndex = 10
			.Default = True
			.SetBounds 432, 378, 92, 24
			.Designer = @This
			.OnClick = @_cmdOK_Click
			.Parent = @This
		End With
		' cmdCancel
		With cmdCancel
			.Name = "cmdCancel"
			.Text = ML("Cancel")
			.TabIndex = 11
			.SetBounds 530, 378, 92, 24
			.Designer = @This
			.OnClick = @_cmdCancel_Click
			.Parent = @This
		End With
		This.DefaultButton = @cmdOK
		This.CancelButton = @cmdCancel
	End Constructor
'#End Region

Private Sub frmReferences.FillLibraries
	Dim As UString sSearch = LCase(txtSearch.Text)
	lvLibraries.ListItems.Clear
	For i As Integer = 0 To LibrariesCount - 1
		With Libraries(i)
			If sSearch <> "" AndAlso InStr(LCase(.description & " " & .path & " " & .progId), sSearch) = 0 Then Continue For
			Dim As ListViewItem Ptr Item = lvLibraries.ListItems.Add(IIf(.description = "", *GetFileName(.path).vptr, WStr(.description)))
			Item->Text(1) = .version
			Item->Text(2) = .path
		End With
	Next
End Sub

'The prefix of the names of the library: the first letters of the name of its file
Private Sub frmReferences.SetLibrary(ByRef Path As WString)
	Dim As String sName = GetFileName(Path), sPrefix
	For i As Integer = 0 To Len(sName) - 1
		Select Case As Const sName[i]
		Case 65 To 90, 97 To 122: sPrefix &= UCase(Chr(sName[i]))
		Case Asc("."): Exit For
		End Select
		If Len(sPrefix) = 4 Then Exit For
	Next
	txtFile.Text = Path
	If sPrefix = "" Then sPrefix = "COM"
	txtPrefix.Text = sPrefix
	txtTypes.Text = ""
End Sub

Private Sub frmReferences._Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
	With *Cast(frmReferences Ptr, @Designer)
		If .Loaded Then Exit Sub
		.Loaded = True
		.LibrariesCount = ComEnumRegisteredTypeLibs(.Libraries())
		'In the order of the names
		For i As Integer = 1 To .LibrariesCount - 1
			Dim As Integer j = i
			Do While j > 0 AndAlso LCase(.Libraries(j - 1).description) > LCase(.Libraries(j).description)
				Swap .Libraries(j - 1), .Libraries(j)
				j -= 1
			Loop
		Next
		.FillLibraries
	End With
End Sub

Private Sub frmReferences._txtSearch_Change(ByRef Designer As My.Sys.Object, ByRef Sender As TextBox)
	Cast(frmReferences Ptr, @Designer)->FillLibraries
End Sub

Private Sub frmReferences._lvLibraries_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
	If ItemIndex < 0 OrElse ItemIndex >= Sender.ListItems.Count Then Exit Sub
	Cast(frmReferences Ptr, @Designer)->SetLibrary Sender.ListItems.Item(ItemIndex)->Text(2)
End Sub

Private Sub frmReferences._cmdBrowse_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	Dim As OpenFileDialog OpenD
	OpenD.Filter = ML("Type libraries") & " (*.tlb, *.olb, *.ocx, *.dll, *.exe)|*.tlb;*.olb;*.ocx;*.dll;*.exe|" & ML("All Files") & "|*.*|"
	If OpenD.Execute Then Cast(frmReferences Ptr, @Designer)->SetLibrary OpenD.FileName
End Sub

Private Sub frmReferences._cmdCancel_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	Cast(frmReferences Ptr, @Designer)->CloseForm
End Sub

Private Sub frmReferences._cmdOK_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	With *Cast(frmReferences Ptr, @Designer)
		Dim As UString sLibrary = Trim(.txtFile.Text), sPrefix = Trim(.txtPrefix.Text)
		If sLibrary = "" Then MsgBox ML("Select a library"), , mtWarning: Exit Sub
		If sPrefix = "" Then sPrefix = "COM"
		'The header file is next to the project
		Dim As TreeNode Ptr ptn
		Dim As ExplorerElement Ptr ee
		If tvExplorer.SelectedNode <> 0 Then ptn = GetParentNode(tvExplorer.SelectedNode)
		If ptn = 0 OrElse ptn->ImageKey <> "Project" Then ptn = MainNode
		If ptn <> 0 AndAlso ptn->ImageKey <> "Project" Then ptn = 0
		If ptn <> 0 Then ee = ptn->Tag
		Dim As SaveFileDialog SaveRef
		SaveRef.Caption = ML("Add COM Reference")
		SaveRef.Filter = ML("FreeBasic Include File") & " (*.bi)|*.bi|"
		SaveRef.DefaultExt = "bi"
		If ee <> 0 AndAlso InStr(Replace(WGet(ee->FileName), "\", "/"), "/") > 0 Then
			SaveRef.InitialDir = GetFolderName(WGet(ee->FileName))
		Else
			SaveRef.InitialDir = GetFullPath(*ProjectsPath)
		End If
		SaveRef.FileName = sPrefix & "_COM.bi"
		If Not SaveRef.Execute Then Exit Sub
		Dim As UString sFile = SaveRef.FileName
		If InStr(GetFileName(sFile), ".") = 0 Then sFile &= ".bi"
		'The generator writes with Open and a String: a folder with other letters is not possible, so first to the temporary folder
		Dim As String sTemp = Environ("TEMP") & "\VFBE_COM_" & GetCurrentProcessId() & ".bi"
		ComInit()
		Dim As Boolean bResult = ComVB6GenFromTypeLib(Str(sLibrary), sTemp, Str(sPrefix), Str(Trim(.txtTypes.Text)), COMVB6GEN_MAXTYPES)
		ComUninit()
		If bResult Then bResult = CopyFileW(sTemp, sFile, False) <> 0
		Kill sTemp
		If Not bResult Then
			MsgBox ML("The type library could not be read or it has no types for a program") & WChr(13, 10) & sLibrary, , mtError
			Exit Sub
		End If
		If ptn <> 0 Then
			Dim As TreeNode Ptr tn1 = GetTreeNodeChild(ptn, sFile)
			If Not ContainsFileName(tn1, sFile) Then
				Dim As String IconName = GetIconName(sFile)
				Dim As TreeNode Ptr tn3 = tn1->Nodes.Add(GetFileName(sFile), , sFile, IconName, IconName, True)
				ee = _New(ExplorerElement)
				WLet(ee->FileName, sFile)
				tn3->Tag = ee
				If Not EndsWith(ptn->Text, "*") Then ptn->Text = ptn->Text & "*"
				If Not tn1->IsExpanded Then tn1->Expand
			End If
		End If
		.CloseForm
		AddTab sFile
	End With
End Sub

Sub AddComReference
	'Not a shared variable: the code of the modules after App.Run is not executed
	Static As frmReferences Ptr pfReferences
	If pfReferences = 0 Then pfReferences = _New(frmReferences)
	pfReferences->ShowModal frmMain
End Sub
#endif
