'#########################################################
'#  Main.bas                                             #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#           Liu XiaLin (LiuZiQi.HK@hotmail.com)         #
'#########################################################
'#define __USE_GTK__

#include once "Main.bi"
#include once "mff/Dialogs.bi"
#include once "crt/time.bi"
#include once "mff/Form.bi"
#include once "mff/SearchBox.bi"
#include once "mff/TextBox.bi"
#include once "mff/RichTextBox.bi"
#include once "mff/TabControl.bi"
#include once "mff/StatusBar.bi"
#include once "mff/Splitter.bi"
#include once "mff/HorizontalBox.bi"
#include once "mff/ToolBar.bi"
#include once "mff/ListControl.bi"
#include once "mff/CheckBox.bi"
#include once "mff/ComboBoxEdit.bi"
#include once "mff/ComboBoxEx.bi"
#include once "mff/RadioButton.bi"
#include once "mff/ProgressBar.bi"
#include once "mff/ScrollBarControl.bi"
#include once "mff/Label.bi"
#include once "mff/LinkLabel.bi"
#include once "mff/Panel.bi"
#include once "mff/TrackBar.bi"
#include once "mff/Clipboard.bi"
#include once "mff/TreeView.bi"
#include once "mff/TreeListView.bi"
#include once "mff/IniFile.bi"
#include once "mff/PointerList.bi"
#include once "mff/ReBar.bi"
#include once "mff/HTTP.bi"
#include once "fbthread.bi"
#include once "vbcompat.bi"

Using My.Sys.Forms
Using My.Sys.Drawing

Dim Shared As Boolean bQuitting

#ifndef __FB_WIN32__
	Extern "C"
		Declare Function ide_setenv Alias "setenv" (ByVal name_ As Const ZString Ptr, ByVal value As Const ZString Ptr, ByVal overwrite As Long) As Long
		Declare Function ide_unsetenv Alias "unsetenv" (ByVal name_ As Const ZString Ptr) As Long
	End Extern
#endif

Sub SetEnvVar(ByRef NameValue As String)
	#ifdef __FB_WIN32__
		'_putenv copies the string
		SetEnviron NameValue
	#else
		Dim As Integer Pos1 = InStr(NameValue, "=")
		If Pos1 = 0 Then Exit Sub
		'An empty string is a null pointer for setenv, it crashed (CLAUDE_CONFIG_DIR of the AI accounts): an empty
		'value removes the variable like _putenv on Windows
		If Pos1 = Len(NameValue) Then
			ide_unsetenv(Left(NameValue, Pos1 - 1))
		Else
			ide_setenv(Left(NameValue, Pos1 - 1), Mid(NameValue, Pos1 + 1), 1)
		End If
	#endif
End Sub

'The folder the IDE was started in: the relative names of the command line are in it
Dim Shared As UString CommandLineFolder
CommandLineFolder = CurDir

Private Function CommandLineFullPath(ByRef FileName As WString) As UString
	If FileName = "" Then Return ""
	If InStr(FileName, ":") = 0 Then
		If Not (StartsWith(FileName, "/") OrElse StartsWith(FileName, "\") OrElse StartsWith(FileName, "%")) Then
			Dim As UString InFolder = CommandLineFolder & Slash & FileName
			If FileExists(InFolder) OrElse FolderExists(InFolder) Then Return InFolder
		End If
	End If
	Return GetFullPath(FileName)
End Function

Private Sub CommandLineAdd(ByRef Files As UString, ByRef FileName As WString)
	If Files <> "" Then Files &= Chr(10)
	Files &= FileName
End Sub

'The files, folders, projects and sessions of the command line, separated by Chr(10). Each argument is one name;
'the arguments of a name with spaces given without quotes are joined while the name does not exist
Function CommandLineFiles() As UString
	Dim As UString Files, Name_, FullName, Arg
	Dim As Integer i = 1
	Do
		Arg = Command(i)
		If Arg = "" OrElse StartsWith(Arg, "2>CON") Then Exit Do
		i += 1
		If Name_ = "" Then
			Name_ = Arg
		Else
			FullName = CommandLineFullPath(Name_ & " " & Arg)
			If FileExists(FullName) OrElse FolderExists(FullName) Then
				Name_ = Name_ & " " & Arg
			Else
				FullName = CommandLineFullPath(Arg)
				If FileExists(FullName) OrElse FolderExists(FullName) Then
					'The name before it is a name of its own (a new file)
					CommandLineAdd Files, CommandLineFullPath(Name_)
					Name_ = Arg
				Else
					Name_ = Name_ & " " & Arg
				End If
			End If
		End If
		FullName = CommandLineFullPath(Name_)
		If FileExists(FullName) OrElse FolderExists(FullName) Then
			If Not EndsWith(LCase(FullName), ".exe") Then CommandLineAdd Files, FullName
			Name_ = ""
		End If
	Loop
	If Name_ <> "" AndAlso Not EndsWith(LCase(Name_), ".exe") Then CommandLineAdd Files, CommandLineFullPath(Name_)
	Return Files
End Function

'Opens the names of CommandLineFiles
Sub OpenCommandLineFiles(ByRef Files As WString)
	Dim As Integer Pos1 = 1, Pos2
	Do
		Pos2 = InStr(Pos1, Files, Chr(10))
		If Pos2 = 0 Then
			If Pos1 <= Len(Files) Then OpenFiles Mid(Files, Pos1)
			Exit Do
		End If
		If Pos2 > Pos1 Then OpenFiles Mid(Files, Pos1, Pos2 - Pos1)
		Pos1 = Pos2 + 1
	Loop
End Sub

#ifdef __USE_WINAPI__
	Function EnumWindowsProc(ByVal hWnd As HWND, ByVal lParam As LPARAM) As BOOL
		Dim As Any Ptr VisualFBEditorAppPtr = GetProp(hWnd, "VisualFBEditorApp")
		
		If VisualFBEditorAppPtr <> 0 Then
			Dim As ZString Ptr FileFromCmdLine = Cast(ZString Ptr, lParam)
			Dim cds As COPYDATASTRUCT
			cds.dwData = 0
			cds.cbData = Len(*FileFromCmdLine) + 1
			cds.lpData = FileFromCmdLine
			If SendMessage(hWnd, WM_COPYDATA, 0, Cast(lParam, @cds)) <> 0 Then
				bQuitting = True
				End
			End If
		End If
		
		Return True
	End Function
	
	If App.PrevInstance Then
		'The full names: the running IDE has another current folder
		Dim As String FileFromCommandLine = CommandLineFiles()
		If FileFromCommandLine <> "" Then
			EnumWindows(@EnumWindowsProc, Cast(LPARAM, StrPtr(FileFromCommandLine)))
		End If
	End If
	
	InitDarkMode
	'setDarkMode(True, True)
#endif

#include once "frmSplash.bi"
pfSplash->MainForm = False
pfSplash->Show
Scope
	Dim As UString sSplashVersion = "(" & ML("Version") & " " & pApp->Version & ", "
	#ifdef __FB_64BIT__
		sSplashVersion &= ML("64-bit")
	#else
		sSplashVersion &= ML("32-bit")
	#endif
	#ifdef __USE_GTK__
		'The version of the GTK library loaded at runtime (as in frmSplash, whose text is replaced here)
		#ifdef __USE_GTK2__
			sSplashVersion &= ", GTK " & gtk_major_version_ & "." & gtk_minor_version_ & "." & gtk_micro_version_
		#else
			sSplashVersion &= ", GTK " & gtk_get_major_version() & "." & gtk_get_minor_version() & "." & gtk_get_micro_version()
		#endif
	#endif
	pfSplash->lblSplash1.Text = sSplashVersion & ")"
End Scope
pApp->DoEvents

Dim Shared As VisualFBEditor.Application VisualFBEditorApp
Dim Shared As ComboBoxEdit cboBuildConfiguration, cboAIAgentModels
Dim Shared As IniFile iniSettings, iniTheme, iniInterfaceTheme
Dim Shared As SearchBox txtExplorer, txtForm, txtProperties, txtEvents
Dim Shared As ToolBar tbStandard, tbEdit, tbBuild, tbDebug, tbRun, tbProject, tbExplorer, tbForm, tbAIAgent, tbProperties, tbEvents, tbBottom, tbLeft, tbRight, tbFormat
Dim Shared As StatusBar stBar
Dim Shared As Splitter splLeft, splRight, splBottom, splAIAgent, splProperties, splEvents
Dim Shared As ListControl lstLeft
Dim Shared As CheckBox chkLeft
Dim Shared As RadioButton radButton
Dim Shared As ScrollBarControl scrLeft
Dim Shared As Label lblLeft
Dim Shared As Panel pnlLeft, pnlRight, pnlBottom, pnlBottomTab, pnlLeftPin, pnlRightPin, pnlBottomPin, pnlPropertyValue, pnlColor
Dim Shared As TrackBar trLeft
Dim Shared As MainMenu mnuMain
Dim Shared As MenuItem Ptr mnuStartWithCompile, mnuStart, mnuBreak, mnuEnd, mnuDetach, mnuRestart, mnuStandardToolBar, mnuEditToolBar, mnuProjectToolBar, mnuFormatToolBar, mnuBuildToolBar, mnuDebugToolBar, mnuRunToolBar, mnuSplit, mnuSplitHorizontally, mnuSplitVertically, mnuWindowSeparator, miRecentProjects, miRecentFiles, miRecentFolders, miRecentSessions, miSetAsMain, miClearStartUp, miTabSetAsMain, miTabReloadHistoryCode, miRemoveFiles, miToolBars
Dim Shared As MenuItem Ptr miRecentAIChat,  miFileAIChat
Dim Shared As MenuItem Ptr miSaveProject, miSaveProjectAs, miCloseProject, miCloseFolder, miSave, miSaveAs, miSaveAll, miClose, miCloseAll, miCloseSession, miPrint, miPrintPreview, miPageSetup, miOpenProjectFolder, miProjectProperties, miExplorerOpenProjectFolder, miExplorerRename, miExplorerDeleteFile, miExplorerProjectProperties, miExplorerCloseProject, miRename, miRemoveFileFromProject
Dim Shared As MenuItem Ptr miUndo, miRedo, miCutCurrentLine, miCut, miCopy, miPaste, miSingleComment, miBlockComment, miUncommentBlock, miDuplicate, miSelectAll, miIndent, miOutdent, miFormat, miUnformat, miFormatProject, miUnformatProject, miAddSpaces, miDeleteBlankLines, miSuggestions, miCompleteWord, miParameterInfo, miStepInto, miStepOver, miStepOut, miRunToCursor, miGDBCommand, miAddWatch, miToggleBreakpoint, miClearAllBreakpoints, miSetNextStatement, miShowNextStatement, miApplyCodeChanges
Dim Shared As MenuItem Ptr miNumbering, miMacroNumbering, miRemoveNumbering, miProcedureNumbering, miProcedureMacroNumbering, miRemoveProcedureNumbering, miProjectMacroNumbering, miProjectMacroNumberingStartsOfProcedures, miRemoveProjectNumbering, miModuleMacroNumbering, miModuleMacroNumberingStartsOfProcedures, miRemoveModuleNumbering, miPreprocessorNumbering, miRemovePreprocessorNumbering, miProjectPreprocessorNumbering, miRemoveProjectPreprocessorNumbering, miModulePreprocessorNumbering, miRemoveModulePreprocessorNumbering, miOnErrorResumeNext, miOnErrorGoto, miOnErrorGotoResumeNext, miOnLocalErrorGoto, miOnLocalErrorGotoResumeNext, miRemoveErrorHandling
Dim Shared As MenuItem Ptr dmiNumbering, dmiMacroNumbering, dmiRemoveNumbering, dmiProcedureNumbering, dmiProcedureMacroNumbering, dmiRemoveProcedureNumbering, dmiModuleMacroNumbering, dmiModuleMacroNumberingStartsOfProcedures, dmiRemoveModuleNumbering, dmiPreprocessorNumbering, dmiRemovePreprocessorNumbering, dmiModulePreprocessorNumbering, dmiRemoveModulePreprocessorNumbering, dmiOnErrorResumeNext, dmiOnErrorGoto, dmiOnErrorGotoResumeNext, dmiOnLocalErrorGoto, dmiOnLocalErrorGotoResumeNext, dmiRemoveErrorHandling, dmiMake, dmiMakeClean
Dim Shared As MenuItem Ptr miCode, miForm, miCodeAndForm, miGotoCodeForm, miCollapseCurrent, miCollapseAllProcedures, miCollapseAll, miUnCollapseCurrent, miUnCollapseAllProcedures, miUnCollapseAll, miImageManager, miAddProcedure, miAddType, miAddVariable, miAddTypeDeclares, miAddProcedureDeclares, miFind, miReplace, miFindNext, miFindPrevious, miGoto, miDefine, miRenameSymbol, miToggleBookmark, miNextBookmark, miPreviousBookmark, miClearAllBookmarks, miSyntaxCheck, miCompile, miCompileAll, miBuildBundle, miBuildAPK, miGenerateSignedBundle, miGenerateSignedAPK, miMake, miMakeClean, miListOfNames, miMoveProcedures
Dim Shared As MenuItem Ptr miAlignLefts, miAlignCenters, miAlignRights, miAlignTops, miAlignMiddles, miAlignBottoms, miAlignToGrid, miMakeSameSizeWidth, miMakeSameSizeHeight, miMakeSameSizeBoth, miSizeToGrid, miHorizontalSpacingMakeEqual, miHorizontalSpacingIncrease, miHorizontalSpacingDecrease, miHorizontalSpacingRemove, miVerticalSpacingMakeEqual, miVerticalSpacingIncrease, miVerticalSpacingDecrease, miVerticalSpacingRemove, miCenterInParentHorizontally, miCenterInParentVertically, miOrderBringToFront, miOrderSendToBack, miLockControls
Dim Shared As MenuItem Ptr miShowWithFolders, miShowWithoutFolders, miShowAsFolder
Dim Shared As ToolButton Ptr tbtAlignLefts, tbtAlignCenters, tbtAlignRights, tbtAlignTops, tbtAlignMiddles, tbtAlignBottoms, tbtAlignToGrid, tbtMakeSameSizeWidth, tbtMakeSameSizeHeight, tbtMakeSameSizeBoth, tbtSizeToGrid, tbtHorizontalSpacingMakeEqual, tbtHorizontalSpacingIncrease, tbtHorizontalSpacingDecrease, tbtHorizontalSpacingRemove, tbtVerticalSpacingMakeEqual, tbtVerticalSpacingIncrease, tbtVerticalSpacingDecrease, tbtVerticalSpacingRemove, tbtCenterInParentHorizontally, tbtCenterInParentVertically, tbtOrderBringToFront, tbtOrderSendToBack, tbtLockControls
Dim Shared As ToolButton Ptr tbtSave, tbtSaveAll, tbtSyntaxCheck, tbtSuggestions, tbtCompile, tbtUndo, tbtRedo, tbtCut, tbtCopy, tbtPaste, tbtBlockComment, tbtSingleComment, tbtUncommentBlock, tbtFormat, tbtUnformat, tbtCompleteWord, tbtParameterInfo, tbtFind, tbtUseDirect2D, tbtRemoveFileFromProject, tbtStartWithCompile, tbtStart, tbtBreak, tbtEnd, tbt32Bit, tbt64Bit, tbtUseDebugger, tbtNotSetted, tbtConsole, tbtGUI, tbtStepInto, tbtStepOver, tbtStepOut, tbtRunToCursor, tbtToggleBreakpoint, tbtSetNextStatement, tbtShowNextStatement
Dim Shared As SaveFileDialog SaveD
Dim Shared As ReBar MainReBar, rbLeft, rbRight, rbBottom
Dim Shared As ScrollBarControl scrTool
Dim Shared As PageSetupDialog PageSetupD
Dim Shared As PrintDialog PrintD
Dim Shared As PrintPreviewDialog PrintPreviewD
Dim Shared As My.Sys.ComponentModel.Printer pPrinter
Dim Shared As List Tools, TabPanels, ControlLibraries
Dim Shared As WStringOrStringList Comps, GlobalAsmFunctionsHelp, GlobalFunctionsHelp, Snippets, TypesInFunc, EnumsInFunc
'Dim Shared As WStringOrStringList GlobalNamespaces, GlobalTypes, GlobalEnums, GlobalDefines, GlobalFunctions, GlobalTypeProcedures, GlobalArgs
Dim Shared As WStringList AddIns, IncludeFiles, LoadPaths, IncludePaths, LibraryPaths, MRUAIChat, MRUFiles, MRUFolders, MRUProjects, MRUSessions, ProfilingFunctions ' add Sessions
Dim Shared As WString Ptr RecentFiles, RecentFile, RecentProject, RecentFolder, RecentSession, RecentAIChat
Dim Shared As Dictionary Helps, HotKeys, Compilers, MakeTools, Debuggers, Terminals, OtherEditors, BuildConfigurations, mlCompiler, mlTemplates, AIAgents, mpKeys, mcKeys
Dim Shared As ListView lvProblems, lvSuggestions, lvSearch, lvToDo, lvMemory
Dim Shared As ProgressBar prProgress
Dim Shared As CommandButton btnPropertyValue
Dim Shared As TextBox txtPropertyValue, txtExpand, txtAIRequest
Dim Shared As RichTextBox txtLabelProperty, txtLabelEvent, txtAIAgent
Dim Shared As ComboBoxEdit cboPropertyValue
Dim Shared As PopupMenu mnuForm, mnuVars, mnuWatch, mnuShowExpand, mnuMemory, mnuExplorer, mnuTabs, mnuProcedures, mnuProblems, mnuAIChat
Dim Shared As ImageList imgList, imgListD, imgListTools, imgListStates, imgList32, imgListAIProviders32, imgListAIModels32
Dim Shared As TreeListView lvProperties, lvEvents, lvLocals, lvGlobals, lvProcedures, lvThreads, lvWatches, lvProfiler
Dim Shared As ToolPalette tbToolBox
Dim Shared As Panel pnlToolBox, pnlAIAgent, pnlAIChat
Dim Shared As HTTPConnection HTTPAIAgent
Dim Shared As Boolean bInAIThread, bInThingk, bInNOTThingk, AIBold, AIPostDataFirstTime
Dim Shared As Dictionary AIMessages, AIContext
Dim Shared As WStringList AIIncludeFileNameList
Dim Shared As Any Ptr AIThread
Dim Shared As WString Ptr AISystem_PromoptPtr, AIPostDataPtr_1st, AIPostDataPtr_2nd, AIBodyWStringPtr, AIBodyWStringSavePtr, AIAssistantsAnswersPtr
Dim Shared As String AIPostData, AIPostDataInitStr, AIBodyStringBuff
Dim Shared As Integer AIPostDataSize
Dim Shared As TabControl tabLeft, tabRight, tabBottom ', tabDebug
Dim Shared As TreeView tvExplorer, tvVar, tvGlb, tvPrc, tvThd, tvWch
Dim Shared As TextBox txtOutput, txtImmediate
Dim Shared As TextBox txtChangeLog ' Add Change Log
Dim Shared As TabPage Ptr tpProject, tpToolbox, tpProperties, tpEvents, tpOutput, tpProblems, tpSuggestions, tpFind, tpToDo, tpChangeLog, tpImmediate, tpLocals, tpGlobals, tpProcedures, tpThreads, tpWatches, tpMemory, tpProfiler, tpAIAgent

'All lines of Problems and of Suggestions (MessageRow)
Dim Shared As List ProblemRows, SuggestionRows
Dim Shared As Any Ptr tlockProblems
tlockProblems = MutexCreate()

Private Function MessageKindShown(ByRef ImageKey As String) As Boolean
	Select Case ImageKey
	Case "Error": Return ShowErrors
	Case "Warning": Return ShowWarnings
	Case Else: Return ShowInfos
	End Select
End Function

Private Sub AddMessageRow(ByRef lv As ListView, Row As MessageRow Ptr, ColumnsCount As Integer)
	lv.ListItems.Add Row->Texts(0), Row->ImageKey
	With *lv.ListItems.Item(lv.ListItems.Count - 1)
		For i As Integer = 1 To ColumnsCount - 1
			.Text(i) = Row->Texts(i)
		Next
		.Tag = Row->Tag
	End With
End Sub

Private Sub ShowMessageRows(ByRef lv As ListView, ByRef Rows As List, ColumnsCount As Integer)
	#ifdef __USE_WINAPI__
		If lv.Handle Then SendMessage lv.Handle, WM_SETREDRAW, False, 0
	#endif
	lv.ListItems.Clear
	For i As Integer = 0 To Rows.Count - 1
		If MessageKindShown(Cast(MessageRow Ptr, Rows.Item(i))->ImageKey) Then AddMessageRow lv, Rows.Item(i), ColumnsCount
	Next
	#ifdef __USE_WINAPI__
		If lv.Handle Then SendMessage lv.Handle, WM_SETREDRAW, True, 0: RedrawWindow lv.Handle, 0, 0, RDW_INVALIDATE Or RDW_ERASE Or RDW_FRAME Or RDW_ALLCHILDREN
	#endif
End Sub

'Called by the thread of the compilation: the row is added to the ListView without the lock, the ListView waits for the
'main thread
Sub AddProblem(ByRef Text As WString, ByRef ImageKey As WString, ByRef LineNumber As WString, ByRef FileName As WString)
	Dim As MessageRow Ptr Row = _New(MessageRow)
	Row->Texts(0) = Text
	Row->Texts(1) = LineNumber
	Row->Texts(2) = FileName
	Row->ImageKey = ImageKey
	MutexLock tlockProblems
	ProblemRows.Add Row
	MutexUnlock tlockProblems
	If MessageKindShown(Row->ImageKey) Then AddMessageRow lvProblems, Row, 3
End Sub

Sub ClearProblems
	lvProblems.ListItems.Clear
	MutexLock tlockProblems
	For i As Integer = 0 To ProblemRows.Count - 1
		_Delete(Cast(MessageRow Ptr, ProblemRows.Item(i)))
	Next
	ProblemRows.Clear
	MutexUnlock tlockProblems
End Sub

Function ProblemsCount As Integer
	Return ProblemRows.Count
End Function

Function ProblemRow(Index As Integer) As MessageRow Ptr
	Return ProblemRows.Item(Index)
End Function

Sub ShowProblems
	Dim As List Rows
	MutexLock tlockProblems
	For i As Integer = 0 To ProblemRows.Count - 1
		Rows.Add ProblemRows.Item(i)
	Next
	MutexUnlock tlockProblems
	ShowMessageRows lvProblems, Rows, 3
End Sub

Sub ShowSuggestions
	ShowMessageRows lvSuggestions, SuggestionRows, 5
	Dim As UString sCaption = ML("Suggestions")
	If SuggestionRows.Count > 0 Then sCaption &= " (" & SuggestionRows.Count & " " & ML("Pos") & ")"
	If tpSuggestions->Caption <> sCaption Then tpSuggestions->Caption = sCaption
End Sub
Dim Shared As Form frmMain
Dim Shared As Integer tabItemHeight
'The top of pnlLeftPin and pnlRightPin with the tabs at the top: the row of the toolbars under the tabs
Dim Shared As Integer tabPinTop
#ifdef __USE_COCOA__
	'macOS: the pages are in the content of NSTabView (the margins of TabControl): the pin panel is 2 inside its right
	'edge (PinRightGap of pnlLeftPin.Left), the toolbars next to it end before it
	Const PinToolBarGap = 6
	#define PinRightGap(tc) ((tc).Margins.Right + 2)
	'Not pinned (the tabs at the side): the pin panel is in the row of the toolbars at the top of the page
	#define PinClosedTop(tc) ((tc).Margins.Top)
	#define PinClosedRightGap(tc) PinRightGap(tc)
#else
	Const PinToolBarGap = 0
	#define PinRightGap(tc) 4
	#define PinClosedTop(tc) 2
	#define PinClosedRightGap(tc) tabItemHeight
#endif
Dim Shared As Integer miRecentMax =20 'David Changed
Dim Shared As Boolean mLoadLog, mLoadToDo, mChangeLogEdited, mStartLoadSession = True, ManifestIcoCopy
Dim Shared As WString * MAX_PATH mChangelogName  'David Changed
pApp = @VisualFBEditorApp
pfrmMain = @frmMain
pSaveD = @SaveD
piniSettings = @iniSettings
piniTheme = @iniTheme
pAddIns = @AddIns
pTools = @Tools
pControlLibraries = @ControlLibraries
pCompilers = @Compilers
pMakeTools = @MakeTools
pDebuggers = @Debuggers
pTerminals = @Terminals
pOtherEditors = @OtherEditors
pHelps = @Helps
pAIAgents = @AIAgents
pHTTPAIAgent = @HTTPAIAgent
plvSearch = @lvSearch
plvToDo = @lvToDo '
ptbStandard = @tbStandard
pcboBuildConfiguration = @cboBuildConfiguration
plvProperties = @lvProperties
plvEvents = @lvEvents
pprProgress = @prProgress
pstBar = @stBar   'David Change
ptxtPropertyValue = @txtPropertyValue
pbtnPropertyValue = @btnPropertyValue
ptvExplorer = @tvExplorer
ptabLeft = @tabLeft
ptabBottom = @tabBottom
ptabRight = @tabRight
pimgList = @imgList
pimgListTools = @imgListTools
pimgListAIProviders32 = @imgListAIProviders32
pimgListAIModels32 = @imgListAIModels32
pIncludeFiles = @IncludeFiles
pLoadPaths = @LoadPaths
pIncludePaths = @IncludePaths
pLibraryPaths = @LibraryPaths
pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Settings"): pApp->DoEvents

'LoadLanguageTexts
LoadSettings

#include once "file.bi"
#include once "Designer.bi"
#include once "TabWindow.bi"
#include once "Debug.bi"
#include once "DebugView.bas"
#include once "frmFind.bi"
#include once "frmGoto.bi"
#include once "frmFindInFiles.bi"
#include once "frmAddIns.bi"
#include once "frmTools.bi"
#include once "frmAbout.bi"
#include once "frmImageManager.bi"
#include once "frmOptions.bi"
#include once "frmTemplates.bi"
#include once "frmParameters.bi"
#include once "frmProjectProperties.bi"
#include once "frmSave.bi"
#include once "frmTipOfDay.frm"
#include once "frmComponents.frm"
#include once "Debug.bi"

pComps = @Comps
pGlobalNamespaces = @Globals.Namespaces
pGlobalTypes = @Globals.Types
pGlobalEnums = @Globals.Enums
pGlobalDefines = @Globals.Defines
pGlobalFunctions = @Globals.Functions
pGlobalTypeProcedures = @Globals.TypeProcedures
pGlobalArgs = @Globals.Args
IncludePaths.Sorted = True
Comps.Sorted = True
Globals.Namespaces.Sorted = True
Globals.Types.Sorted = True
Globals.TypeProcedures.Sorted = True
Globals.Enums.Sorted = True
Globals.Defines.Sorted = True
Globals.Functions.Sorted = True
Globals.Args.Sorted = True
GlobalAsmFunctionsHelp.Sorted = True
GlobalFunctionsHelp.Sorted = True
WithFrame = Month(Now) = 12 OrElse Month(Now) = 1
Dim Shared As MarkdownStreamConverter Ptr AIMDtoRTFConverterPtr
Namespace VisualFBEditor
	Function Application.ReadProperty(ByRef PropertyName As String) As Any Ptr
		Select Case LCase(PropertyName)
		Case "mainprojectfile", "mainfile", "exefile"
			Dim As ProjectElement Ptr Project
			Dim As ExplorerElement Ptr ee
			Dim As TreeNode Ptr ProjectNode
			Dim As UString ProjectFile = ""
			Dim As UString CompileLine, MainFile = GetMainFile(, Project, ProjectNode)
			Dim As UString FirstLine = GetFirstCompileLine(MainFile, Project, CompileLine)
			Dim As UString ExeFile = GetExeFileName(MainFile, CompileLine & " " & FirstLine)
			If ProjectNode <> 0 Then ee = ProjectNode->Tag
			If ee <> 0 Then ProjectFile = *ee->FileName
			Select Case LCase(PropertyName)
			Case "mainprojectfile": Return ProjectFile.vptr
			Case "mainfile": Return MainFile.vptr
			Case "exefile": Return ExeFile.vptr
			End Select
		Case "currentword"
			Dim As UString CurrentWord = ""
			Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
			If tb <> 0 Then CurrentWord = tb->txtCode.GetWordAtCursor
			Return CurrentWord.vptr
		Case Else: Return Base.ReadProperty(PropertyName)
		End Select
		Return 0
	End Function
	
	Function Application.WriteProperty(ByRef PropertyName As String, Value As Any Ptr) As Boolean
		If Value = 0 Then
			Select Case LCase(PropertyName)
			Case Else: Return Base.WriteProperty(PropertyName, Value)
			End Select
		Else
			Select Case LCase(PropertyName)
			Case Else: Return Base.WriteProperty(PropertyName, Value)
			End Select
			
		End If
		Return True
	End Function
End Namespace

Function MS cdecl(ByRef V As WString, ...) As UString
	Dim As UString Result
	Dim As Boolean bFind
	If LCase(App.CurLanguage) <> "english" Then
		Dim As Integer tIndex = mlKeys.IndexOfKey(V)
		If tIndex >= 0 Then
			Result = mlKeys.Item(tIndex)->Text
			bFind = True
		End If
	End If
	If Not bFind Then Result = V
	Dim args As Cva_List
	Cva_Start(args, V)
	For i As Integer = 1 To min(InStrCount(V, "$"), InStrCount(Result, "$"))
		Result = Replace(Result, "$" & Trim(Str(i)), * (Cva_Arg(args, WString Ptr)))
	Next
	MS = Result
	Cva_End(args)
End Function

Function MLCompilerFun(ByRef V As WString) ByRef As WString
	If LCase(App.CurLanguage) = "english" Then Return V
	Dim As Integer tIndex = mlCompiler.IndexOfKey(V) ' For improve the speed
	If tIndex >= 0 Then Return mlCompiler.Item(tIndex)->Text Else Return V
End Function

'David Change For the comment of control's Properties
Function MC(ByRef V As WString) ByRef As WString
	If (Not gLocalProperties) Then Return V
	Dim As WString * 2048 TempV = ""
	Dim As Integer Posi = InStrRev(V, ".")
	TempV = IIf(Posi > 0, Mid(V, Posi + 1), V)
	Dim As Integer tIndex = mcKeys.IndexOfKey(TempV) 'David Changed
	If tIndex >= 0 Then Return mcKeys.Item(tIndex)->Text
	Return V
End Function

'Block comments become spaces, so the positions of the code stay the same, and the line ends before a comment.
'sComment gets the comment at the end of the line, unless the line goes on with " _".
Function GetLineWithoutComments(ByRef sLine As WString, ByRef sComment As UString) As UString
	'Characters are compared as numbers: Mid made a new string for each of them
	If InStr(sLine, "'") = 0 Then Return sLine
	Dim As UString sText = sLine
	Dim As WString Ptr pText = sText.vptr
	Dim As Boolean bString
	Dim As Integer j = 1, iEnd, iLen = Len(sText)
	Do While j <= iLen
		Select Case (*pText)[j - 1]
		Case 34
			bString = Not bString
		Case Asc("/")
			If (Not bString) AndAlso (*pText)[j] = Asc("'") Then
				iEnd = InStr(j + 2, *pText, "'/")
				If iEnd = 0 Then Return ..Left(*pText, j - 1)
				For i As Integer = j - 1 To iEnd
					(*pText)[i] = 32
				Next
				j = iEnd + 2
				Continue Do
			End If
		Case Asc("'")
			If Not bString Then
				If Not EndsWith(RTrim(..Left(*pText, j - 1)), " _") Then sComment = Trim(Mid(*pText, j + 1))
				Return ..Left(*pText, j - 1)
			End If
		End Select
		j += 1
	Loop
	Return sText
End Function

'The comments beside the parameters as "Name - comment" lines: Name /'comment'/ or Name, _ 'comment
'sText holds the lines of the procedure with their comments, separated by Chr(10)
Function GetParametersComments(ByRef sText As WString) As UString
	Dim As UString sResult, sChar, sCurrent, sCurrentComment, sLastName, sWord
	Dim As Integer iDepth, j = 1, iEnd
	Dim As Boolean bString, bAddLast
	Do While j <= Len(sText)
		sChar = Mid(sText, j, 1)
		bAddLast = False
		If sChar = Chr(10) Then
			'Only the sign of the line continuation is left of the line
			If Trim(sCurrent, Any !"\t _") = "" Then sCurrent = ""
		ElseIf sChar = Chr(34) Then
			bString = Not bString
			If iDepth > 0 Then sCurrent &= sChar
		ElseIf bString Then
			If iDepth > 0 Then sCurrent &= sChar
		ElseIf Mid(sText, j, 2) = "/'" OrElse sChar = "'" Then
			If sChar = "/" Then
				iEnd = InStr(j + 2, sText, "'/")
				If iEnd = 0 Then Exit Do
				sWord = Trim(Mid(sText, j + 2, iEnd - j - 2))
				j = iEnd + 1
			Else
				iEnd = InStr(j, sText, Chr(10))
				If iEnd = 0 Then iEnd = Len(sText) + 1
				sWord = Trim(Mid(sText, j + 1, iEnd - j - 1))
				j = iEnd - 1
			End If
			'After a comma the comment belongs to the parameter before it
			If iDepth > 0 Then
				If Trim(sCurrent, Any !"\t _") <> "" Then
					sCurrentComment = sWord
				ElseIf sLastName <> "" AndAlso sWord <> "" Then
					If sResult <> "" Then sResult &= !"\r"
					sResult &= sLastName & " - " & sWord
				End If
			End If
		ElseIf sChar = "(" Then
			iDepth += 1
			If iDepth > 1 Then sCurrent &= sChar
		ElseIf sChar = ")" OrElse (sChar = "," AndAlso iDepth = 1) Then
			If sChar = ")" Then iDepth -= 1
			If iDepth > 0 AndAlso sChar = ")" Then
				sCurrent &= sChar
			ElseIf iDepth >= 0 Then
				sWord = Trim(Replace(sCurrent, !"\t", " "))
				If StartsWith(LCase(sWord), "byval ") OrElse StartsWith(LCase(sWord), "byref ") Then sWord = LTrim(Mid(sWord, 7))
				If InStr(sWord, " ") > 0 Then sWord = ..Left(sWord, InStr(sWord, " ") - 1)
				If InStr(sWord, "(") > 0 Then sWord = ..Left(sWord, InStr(sWord, "(") - 1)
				sLastName = sWord
				If sCurrentComment <> "" AndAlso sWord <> "" Then
					If sResult <> "" Then sResult &= !"\r"
					sResult &= sWord & " - " & sCurrentComment
				End If
				sCurrent = ""
				sCurrentComment = ""
				If sChar = ")" Then Exit Do
			End If
		ElseIf iDepth > 0 Then
			sCurrent &= sChar
		End If
		j += 1
	Loop
	Return sResult
End Function

Function GetVariableParameters(ByRef sName As WString, ByRef sTypeName As WString, ByRef sValue As WString, bConstant As Boolean) As UString
	'Const and Var can be without a type, then the value tells more than an empty As
	Dim As UString sParameters = sName
	If sTypeName <> "" Then sParameters &= " As " & sTypeName
	If sValue <> "" AndAlso (bConstant OrElse sTypeName = "") Then sParameters &= " = " & sValue
	Return sParameters
End Function

Function MP(ByRef V As WString) ByRef As WString
	If (Not gLocalProperties) OrElse LCase(App.CurLanguage) = "english" Then Return V
	Dim As Integer tIndex = -1, tIndex2 = -1
	If InStr(V,".") Then
		Static As WString * 2048 TempWstr = ""
		Dim As WString Ptr LineParts(Any)
		Split(V, ".", LineParts())
		For k As Integer = 0 To UBound(LineParts)
			tIndex = mpKeys.IndexOfKey(*LineParts(k))
			If tIndex >=0 Then
				If k = 0 Then
					TempWstr = mpKeys.Item(tIndex)->Text
				Else
					TempWstr &= "." & mpKeys.Item(tIndex)->Text
				End If
			Else
				If k=0 Then
					TempWstr = *LineParts(k)
				Else
					TempWstr &= "." & *LineParts(k)
				End If
			End If
			_Deallocate(LineParts(k))
		Next
		Erase LineParts
		If TempWstr = "" Then
			Return V
		Else
			Return TempWstr
		End If
	Else
		tIndex = mpKeys.IndexOfKey(V)
		If tIndex >= 0 Then
			If mpKeys.Item(tIndex)->Text = "" Then
				Return V
			Else
				Return mpKeys.Item(tIndex)->Text
			End If
		Else
			Return V
		End If
	End If
	Return V
End Function

Sub ToolGroupsToCursor()
	tbToolBox.Groups.Item(0)->Buttons.Item(0)->Checked = True
	tbToolBox.Groups.Item(1)->Buttons.Item(0)->Checked = True
	tbToolBox.Groups.Item(2)->Buttons.Item(0)->Checked = True
	tbToolBox.Groups.Item(3)->Buttons.Item(0)->Checked = True
	tbToolBox.Groups.Item(4)->Buttons.Item(0)->Checked = True
End Sub

Sub ClearMessages()
	txtOutput.Text = ""
	txtOutput.Update
End Sub

Sub SetCodeVisible(tb As TabWindow Ptr)
	If tb->tbrTop.Buttons.Item("Form")->Checked = True Then tb->tbrTop.Buttons.Item("Code")->Checked = True: tbrTop_ButtonClick *tb->tbrTop.Designer, tb->tbrTop, *tb->tbrTop.Buttons.Item("Code")
End Sub

Sub SelectError(ByRef FileName As WString, iLine As Integer, tabw As TabWindow Ptr = 0)
	Dim tb As TabWindow Ptr
	If tabw <> 0 AndAlso ptabCode->IndexOfTab(tabw) <> -1 Then
		tb = tabw
		tb->SelectTab
	Else
		If FileName = "" OrElse EndsWith(LCase(FileName), ".exe") OrElse Dir(FileName) = ""  Then Exit Sub
		tb = AddTab(FileName)
	End If
	tb->txtCode.SetSelection iLine - 1, iLine - 1, 0, tb->txtCode.LineLength(iLine - 1)
	SetCodeVisible tb
End Sub

Sub lvProperties_CellEditing(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr, ByVal SubItemIndex As Integer, CellEditor As Control Ptr, ByRef Cancel As Boolean)
	'CellEditor = @cboPropertyValue
End Sub

Sub lvProperties_CellEdited(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr, ByVal SubItemIndex As Integer, ByRef NewText As WString, ByRef Cancel As Boolean)
	PropertyChanged Sender, NewText, False
End Sub

Sub txtPropertyValue_LostFocus(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	PropertyChanged Sender, txtPropertyValue.Text, False
End Sub

Dim Shared bNotChange As Boolean
Sub cboPropertyValue_Change(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	If Trim(cboPropertyValue.Text) = "" Then
		Exit Sub
	End If
	#ifdef __USE_GTK__
		If bNotChange Then
			bNotChange = False
			Exit Sub
		End If
	#endif
	PropertyChanged Sender, cboPropertyValue.Text, True
End Sub

Function GetShortFileName(ByRef FileName As WString, ByRef FilePath As WString) As UString
	If StartsWith(FileName, GetFolderName(FilePath)) Then
		Return Mid(FileName, Len(GetFolderName(FilePath)) + 1)
	Else
		Return FileName
	End If
End Function

Function GetFullPathInSystem(ByRef Path As WString) As UString
	If InStr(Path, ":") > 0 OrElse Path = "" Then
		Return Path
	Else
		Dim As WString * MAX_PATH fullPath
		#ifdef __USE_GTK__
			If FileExists(ExePath & Slash & Path) Then
				fullPath = ExePath & Slash & Path
			Else
				fullPath = WStr(*g_find_program_in_path(Path))
			End If
		#else
			Dim As WString Ptr lpFilePart
			If SearchPath(NULL, Path, ".exe", MAX_PATH - 1, @fullPath, 0) = 0 Then
				
			End If
		#endif
		Return fullPath
	End If
End Function

Function GetFullPath(ByRef Path As WString, ByRef FromFile As WString = "") As UString
	If StartsWith(Path, "%") AndAlso InStr(2, Path, "%") > 0 Then
		Return GetFilePath(Path)
	ElseIf CInt(InStr(Path, ":") > 0) OrElse CInt(StartsWith(Path, "/")) OrElse CInt(StartsWith(Path, "\")) Then
		If EndsWith(Path, "\..") OrElse EndsWith(Path, "/..") Then
			Return GetFolderName(GetFolderName(Path))
		Else
			Return Path
		End If
	ElseIf StartsWith(Path, "./") OrElse StartsWith(Path, ".\") Then
		If FromFile = "" Then
			If EndsWith(ExePath, "\..") OrElse EndsWith(ExePath, "/..") Then
				Return GetFolderName(GetFolderName(ExePath)) & Mid(Path, 3)
			Else
				Return ExePath & Slash & Mid(Path, 3)
			End If
		Else
			Return GetFolderName(FromFile) & Mid(Path, 3)
		End If
	ElseIf StartsWith(Path, "../") OrElse StartsWith(Path, "..\") Then
		If FromFile = "" Then
			Return GetFolderName(ExePath) & Mid(Path, 4)
		Else
			Return GetFolderName(GetFolderName(FromFile)) & Mid(Path, 4)
		End If
	Else
		If FromFile = "" Then
			Dim As UString Path_ = GetFullPathInSystem(Path)
			If Path_ <> "" Then
				Return Path_
			Else
				Return ExePath & Slash & Path
			End If
		Else
			Return GetFolderName(FromFile) & Path
		End If
	End If
End Function

Function GetFolderName(ByRef FileName As WString, WithSlash As Boolean = True) As UString
	Dim Posi As Long = InStrRev(FileName, Any "\/", Len((FileName)) - 1)
	If Posi <= 0 Then Return ""
	If Not WithSlash Then Posi -= 1
	Return Left(FileName, Posi)
End Function

Function GetFileName(ByRef FileName As WString, WithExtension As Boolean = True) As UString
	Dim As Long nPos, Posi = InStrRev(FileName, Any "\/:")
	nPos = InStrRev(FileName, ".")
	If nPos < 1 OrElse nPos < Posi Then nPos = Len((FileName))
	If Posi > 0 Then
		Return IIf(WithExtension, Mid(FileName, Posi + 1), Mid(FileName, Posi + 1, nPos - Posi - 1))
	Else
		Return IIf(WithExtension, FileName, Mid(FileName, 1, nPos - 1))
	End If
End Function

#ifdef __USE_GTK__
Private Function GetGtkUserDirectory(ByVal Directory As GUserDirectory, ByRef FallbackName As WString) As UString
	Dim As ZString Ptr SpecialDirectory = Cast(ZString Ptr, g_get_user_special_dir(Directory))
	If SpecialDirectory Then Return GetOSPath(WStr(*SpecialDirectory)) & "/"
	Return GetOSPath(Environ("HOME")) & "/" & FallbackName & "/"
End Function
#endif

'Based on Berkeley code: https://www.freebasic.net/forum/viewtopic.php?p=305321#p305321
#ifdef __USE_COCOA__
	Declare Function realpath_ Alias "realpath" (ByVal path As Const ZString Ptr, ByVal resolved As ZString Ptr) As ZString Ptr
#endif

Function GetSpecialPath(ByRef key As WString) As UString
	Dim As WString * MAX_PATH path
	#ifdef __FB_WIN32__
		Dim As WString * MAX_PATH userHome = Environ("HOMEDRIVE") + Environ("HOMEPATH")
	#endif

	Select Case key
	Case "USERHOME"
		#ifdef __FB_WIN32__
			path = userHome
		#else
			path = Environ("HOME")
		#endif
		If path <> "" Then path = GetOSPath(path) & "/"

	Case "USERTEMP"
		#ifdef __FB_WIN32__
			path = Environ("TEMP")
			If path = "" Then path = Environ("TMP")
		#elseif defined(__USE_GTK__)
			path = WStr(*g_get_tmp_dir())
		#else
			path = Environ("TMPDIR")
			If path = "" Then path = "/tmp"
			#ifdef __USE_COCOA__
				'macOS: /var/folders/... is /private/var/folders/... (a link). fbc writes the folder of a source compiled in it
				'as getcwd gives it (.dbgstr): the real path, so that the debuggers find the files of the IDE (Untitled.bas)
				Dim As ZString * 1025 sReal
				Dim As String sTmp = ToUtf8(path)
				If realpath_(StrPtr(sTmp), @sReal) <> 0 Then
					Dim As WString Ptr pReal = FromUtf8(@sReal)
					If pReal Then path = *pReal: WDeAllocate(pReal)
				End If
			#endif
		#endif
		If path <> "" Then path = GetOSPath(path) & "/"

	Case "SHAREDHOME"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
		#else
			path = "/home/group/public"
		#endif
		If path <> "" Then path = GetOSPath(path) & "/"

	Case "USERSETTINGS"
		#ifdef __FB_WIN32__
			If SHGetFolderPathW(NULL, CSIDL_LOCAL_APPDATA, NULL, SHGFP_TYPE_CURRENT, @path) <> 0 Then path = Environ("LOCALAPPDATA")
			If path <> "" Then path = GetOSPath(path) & "/"
		#elseif defined(__USE_GTK__)
			path = WStr(*g_get_user_config_dir()) & "/"
		#else
			path = GetOSPath(Environ("HOME")) & "/.config/"
		#endif

	Case "SHAREDSETTINGS"
		#ifdef __FB_WIN32__
			path = Environ("ProgramData")
			If path <> "" Then path = GetOSPath(path) & "/"
		#else
			path = "/home/group/public/.config/"
		#endif

	Case "USERDOCUMENTS"
		#ifdef __FB_WIN32__
			If SHGetFolderPathW(NULL, CSIDL_PERSONAL, NULL, SHGFP_TYPE_CURRENT, @path) <> 0 Then path = userHome
			If path <> "" Then path = GetOSPath(path) & "/"
		#elseif defined(__USE_GTK__)
			path = GetGtkUserDirectory(G_USER_DIRECTORY_DOCUMENTS, "Documents")
		#elseif defined(__USE_JNI__)
			'Android: the folder Documents of the app on the shared storage (mffActivity.prepareAppFiles)
			path = Environ("MFF_DOCUMENTS")
			If path = "" Then path = Environ("HOME") & "/Documents"
			path = GetOSPath(path) & "/"
		#else
			path = GetOSPath(Environ("HOME")) & "/Documents/"
		#endif

	Case "SHAREDDOCUMENTS"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
			If path <> "" Then path = GetOSPath(path) & "/Documents/"
		#else
			path = "/home/group/public/Documents/"
		#endif

	Case "USERDESKTOP"
		#ifdef __FB_WIN32__
			path = userHome
			If path <> "" Then path = GetOSPath(path) & "/Desktop/"
		#elseif defined(__USE_GTK__)
			path = GetGtkUserDirectory(G_USER_DIRECTORY_DESKTOP, "Desktop")
		#else
			path = GetOSPath(Environ("HOME")) & "/Desktop/"
		#endif

	Case "SHAREDDESKTOP"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
			If path <> "" Then path = GetOSPath(path) & "/Desktop/"
		#else
			path = "/home/group/public/Desktop/"
		#endif

	Case "USERDOWNLOADS"
		#ifdef __FB_WIN32__
			path = userHome
			If path <> "" Then path = GetOSPath(path) & "/Downloads/"
		#elseif defined(__USE_GTK__)
			path = GetGtkUserDirectory(G_USER_DIRECTORY_DOWNLOAD, "Downloads")
		#else
			path = GetOSPath(Environ("HOME")) & "/Downloads/"
		#endif

	Case "SHAREDDOWNLOADS"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
			If path <> "" Then path = GetOSPath(path) & "/Downloads/"
		#else
			path = "/home/group/public/Downloads/"
		#endif

	Case "USERGRAPHICS"
		#ifdef __FB_WIN32__
			path = userHome
			If path <> "" Then path = GetOSPath(path) & "/Pictures/"
		#elseif defined(__USE_GTK__)
			path = GetGtkUserDirectory(G_USER_DIRECTORY_PICTURES, "Pictures")
		#else
			path = GetOSPath(Environ("HOME")) & "/Pictures/"
		#endif

	Case "SHAREDGRAPHICS"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
			If path <> "" Then path = GetOSPath(path) & "/Pictures/"
		#else
			path = "/home/group/public/Pictures/"
		#endif

	Case "USERAUDIOS"
		#ifdef __FB_WIN32__
			path = userHome
			If path <> "" Then path = GetOSPath(path) & "/Music/"
		#elseif defined(__USE_GTK__)
			path = GetGtkUserDirectory(G_USER_DIRECTORY_MUSIC, "Music")
		#else
			path = GetOSPath(Environ("HOME")) & "/Music/"
		#endif

	Case "SHAREDAUDIOS"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
			If path <> "" Then path = GetOSPath(path) & "/Music/"
		#else
			path = "/home/group/public/Music/"
		#endif

	Case "USERMEDIA"
		#ifdef __FB_WIN32__
			path = userHome
			If path <> "" Then path = GetOSPath(path) & "/Videos/"
		#elseif defined(__USE_GTK__)
			path = GetGtkUserDirectory(G_USER_DIRECTORY_VIDEOS, "Videos")
		#else
			path = GetOSPath(Environ("HOME")) & "/Videos/"
		#endif

	Case "SHAREDMEDIA"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
			If path <> "" Then path = GetOSPath(path) & "/Videos/"
		#else
			path = "/home/group/public/Videos/"
		#endif

	Case "USERSAVEGAMES"
		#ifdef __FB_WIN32__
			path = userHome
			If path <> "" Then path = GetOSPath(path) & "/Saved Games/"
		#else
			path = GetOSPath(Environ("HOME")) & "/Savegames/"
		#endif

	Case "SHAREDSAVEGAMES"
		#ifdef __FB_WIN32__
			path = Environ("PUBLIC")
			If path <> "" Then path = GetOSPath(path) & "/Saved Games/"
		#else
			path = "/home/group/public/Savegames/"
		#endif

	Case "APPDATA"
		path = APP_TITLE
		If Dir(path, 255) = "" Then
			path += ".rsc"
			If Dir(path, 255) = "" Then path = "" Else path += ":"
		Else
			path += "/"
		End If
		If path = "" Then
			#ifdef __FB_WIN32__
				path = Environ("LOCALAPPDATA")
				If path <> "" Then path += "/" + APP_TITLE
			#else
				path = "/usr/share/" + APP_TITLE
			#endif
			If path <> "" Then
				If Dir(path, 255) = "" Then
					path += ".rsc"
					If Dir(path, 255) = "" Then path = "" Else path += ":"
				Else
					path += "/"
				End If
			End If
		End If
		#ifdef __FB_WIN32__
			If path = "" Then
				path = Environ("ALLUSERSPROFILE")
				If path <> "" Then
					path += "/" + APP_TITLE
					If Dir(path, 255) = "" Then
						path += ".rsc"
						If Dir(path, 255) = "" Then path = "" Else path += ":"
					Else
						path += "/"
					End If
				End If
			End If
		#endif
		path = GetOSPath(path)

	Case "FBDATA"
		path = "FreeBASIC.rsc"
		If Dir(path, 255) = "" Then path = "" Else path += ":"
		If path = "" Then
			#ifdef __FB_WIN32__
				path = Environ("LOCALAPPDATA")
				If path <> "" Then path += "/FreeBASIC.rsc"
				If path <> "" AndAlso Dir(path, 255) = "" Then path = ""
				If path <> "" Then path += ":"
				If path = "" Then
					path = Environ("ALLUSERSPROFILE")
					If path <> "" Then path += "/FreeBASIC.rsc"
					If path <> "" AndAlso Dir(path, 255) = "" Then path = ""
					If path <> "" Then path += ":"
				End If
			#else
				path = "/usr/share/FreeBASIC.rsc"
				If Dir(path, 255) = "" Then path = "" Else path += ":"
			#endif
		End If
		path = GetOSPath(path)

	Case Else
		Return ""
	End Select
	
	Return path
End Function

Function EnsureFolderExists(ByRef FolderName As WString) As Boolean
	Dim As UString NormalizedPath = GetOSPath(FolderName)
	While Len(NormalizedPath) > 3 AndAlso (EndsWith(NormalizedPath, "/") OrElse EndsWith(NormalizedPath, "\"))
		NormalizedPath = Left(NormalizedPath, Len(NormalizedPath) - 1)
	Wend
	If NormalizedPath = "" Then Return False
	If FolderExists(NormalizedPath) Then Return True
	Dim As UString ParentFolder = GetFolderName(NormalizedPath, False)
	If ParentFolder = "" OrElse ParentFolder = NormalizedPath Then Return False
	If Not EnsureFolderExists(ParentFolder) Then Return False
	If MkDir(NormalizedPath) <> 0 AndAlso Not FolderExists(NormalizedPath) Then Return False
	Return True
End Function

Function CopyFileToPath(ByRef SourcePath As WString, ByRef DestinationPath As WString, ByVal Overwrite As Boolean = False) As Boolean
	#ifdef __USE_GTK__
		If (Not Overwrite) AndAlso FileExists(DestinationPath) Then Return False
		Return FileCopy(SourcePath, DestinationPath) = 0
	#else
		Return CopyFileW(SourcePath, DestinationPath, Not Overwrite) <> 0
	#endif
End Function

Function DeleteFileFromPath(ByRef FilePath As WString) As Boolean
	#if defined(__USE_GTK__) OrElse Not defined(__FB_WIN32__)
		Return Kill(FilePath) = 0
	#else
		Return DeleteFileW(FilePath) <> 0
	#endif
End Function

Function GetUserDataPath(ByRef RelativePath As WString = "") As UString
	Dim As UString BasePath = GetSpecialPath("USERSETTINGS")
	If BasePath = "" Then
		MsgBox "Unable to locate the user settings folder."
		Return ""
	End If
	BasePath = GetOSPath(BasePath & APP_TITLE & "/")
	If Not EnsureFolderExists(BasePath) Then
		MsgBox "Unable to create user settings folder: " & BasePath
		Return ""
	End If
	Dim As UString FullPath = BasePath & Replace(RelativePath, "\", "/")
	If RelativePath <> "" Then
		Dim As UString ParentFolder = IIf(EndsWith(RelativePath, "/") OrElse EndsWith(RelativePath, "\"), FullPath, GetFolderName(FullPath))
		If ParentFolder <> "" AndAlso Not EnsureFolderExists(ParentFolder) Then
			MsgBox "Unable to create user settings folder: " & ParentFolder
			Return ""
		End If
	End If
	Return GetOSPath(FullPath)
End Function

Function GetUserDocumentsPath(ByRef RelativePath As WString = "") As UString
	Dim As UString BasePath = GetSpecialPath("USERDOCUMENTS")
	If BasePath = "" Then
		MsgBox "Unable to locate the user documents folder."
		Return ""
	End If
	BasePath = GetOSPath(BasePath & APP_TITLE & "/")
	If Not EnsureFolderExists(BasePath) Then
		MsgBox "Unable to create user documents folder: " & BasePath
		Return ""
	End If
	Dim As UString FullPath = BasePath & Replace(RelativePath, "\", "/")
	If RelativePath <> "" Then
		Dim As UString ParentFolder = IIf(EndsWith(RelativePath, "/") OrElse EndsWith(RelativePath, "\"), FullPath, GetFolderName(FullPath))
		If ParentFolder <> "" AndAlso Not EnsureFolderExists(ParentFolder) Then
			MsgBox "Unable to create user documents folder: " & ParentFolder
			Return ""
		End If
	End If
	Return GetOSPath(FullPath)
End Function

Function GetUserTempPath(ByRef RelativePath As WString = "") As UString
	Dim As UString BasePath = GetSpecialPath("USERTEMP")
	If BasePath = "" Then
		MsgBox "Unable to locate the temporary folder."
		Return ""
	End If
	If Not EndsWith(BasePath, "/") AndAlso Not EndsWith(BasePath, "\") Then BasePath &= Slash
	#ifdef __FB_WIN32__
		BasePath = GetOSPath(BasePath & APP_TITLE & "/")
	#else
		'/tmp is shared by all the users: a folder created there by another user cannot be written, so the name has the user in it
		Dim As UString UserName
		#ifdef __USE_GTK__
			UserName = WStr(*g_get_user_name())
		#else
			UserName = Environ("USER")
			If UserName = "" Then UserName = Environ("LOGNAME")
		#endif
		BasePath = GetOSPath(BasePath & APP_TITLE & IIf(UserName = "", "", "-" & UserName) & "/")
	#endif
	If Not EnsureFolderExists(BasePath) Then
		MsgBox "Unable to create temporary folder: " & BasePath
		Return ""
	End If
	Dim As UString FullPath = BasePath & Replace(RelativePath, "\", "/")
	If RelativePath <> "" Then
		Dim As UString ParentFolder = IIf(EndsWith(RelativePath, "/") OrElse EndsWith(RelativePath, "\"), FullPath, GetFolderName(FullPath))
		If ParentFolder <> "" AndAlso Not EnsureFolderExists(ParentFolder) Then
			MsgBox "Unable to create temporary folder: " & ParentFolder
			Return ""
		End If
	End If
	Return GetOSPath(FullPath)
End Function

Function GetAIChatDirectory() As UString
	Dim As UString Directory = GetUserDocumentsPath("AIChat/")
	If Directory = "" Then Return ""
	Dim As UString LegacyDirectory = GetOSPath(ExePath & "/AIChat/")
	If FolderExists(LegacyDirectory) Then
		Dim As String FileName = Dir(LegacyDirectory & "*.md")
		While FileName <> ""
			If Not FileExists(Directory & FileName) Then
				If Not CopyFileToPath(LegacyDirectory & FileName, Directory & FileName) Then
					MsgBox "Unable to move saved AI chat: " & FileName
				End If
			End If
			FileName = Dir()
		Wend
	End If
	Return Directory
End Function

Function GetUserChangeLogPath(ByRef FileName As WString) As UString
	Dim As UString UserPath = GetUserDocumentsPath("ChangeLogs/" & FileName)
	If UserPath = "" Then Return ""
	Dim As UString LegacyPath = GetOSPath(ExePath & Slash & FileName)
	If Not FileExists(UserPath) AndAlso FileExists(LegacyPath) Then
		If Not CopyFileToPath(LegacyPath, UserPath) Then
			MsgBox "Unable to migrate change log to: " & UserPath
			Return ""
		End If
	End If
	Return UserPath
End Function

Function GetUserThemePath(ByRef ThemeName As WString, IsInterfaceTheme As Boolean = False) As UString
	Dim As UString ThemeFolder
	Dim As UString RelativePath
	If IsInterfaceTheme Then
		ThemeFolder = "Settings/Themes/Interface/"
	Else
		ThemeFolder = "Settings/Themes/"
	End If
	RelativePath = ThemeFolder & ThemeName & ".ini"
	Dim As UString UserPath = GetUserDataPath(RelativePath)
	If UserPath = "" Then Return ""
	If Not FileExists(UserPath) Then
		Dim As UString SourcePath = GetOSPath(ExePath & "/" & RelativePath)
		If FileExists(SourcePath) Then
			Dim As Boolean CopySucceeded = CopyFileToPath(SourcePath, UserPath)
			If Not CopySucceeded AndAlso FileExists(UserPath) Then CopySucceeded = True
			If Not CopySucceeded Then
				MsgBox "Unable to copy default theme to user settings: " & UserPath
				Return ""
			End If
		End If
	End If
	Return UserPath
End Function

Private Function CollapseSlashes(ByRef p As WString) As UString
	Dim As WString * 2 prefix = ""
	Dim As WString * MAX_PATH rest = p
	
	' Boshidagi ikkita slash (masalan UNC yo'l \\server\share yoki //server/share)
	' qasddan saqlanib qoladi, faqat bittasi emas, ikkitasi ham bo'lishi kerak.
	If Left(rest, 2) = Slash & Slash Then
		prefix = Slash & Slash
		rest = Mid(rest, 3)
	End If
	
	' Qolgan qismidagi barcha ketma-ket slashlar (3, 4 tasi bo'lsa ham) bittagacha
	' siqiladi. Bitta Replace chaqiruvi buni to'liq bajarolmasligi mumkin edi,
	' shuning uchun hech narsa o'zgarmay qolguncha takrorlanadi.
	Do While InStr(rest, Slash & Slash) <> 0
		rest = Replace(rest, Slash & Slash, Slash)
	Loop
	
	Return prefix & rest
End Function

'Based on Berkeley code: https://www.freebasic.net/forum/viewtopic.php?p=305321#p305321
Function GetFilePath(ByRef source As WString) As UString
	Dim As Integer i
	Dim As WString * MAX_PATH path
	
	If source = "" Then Return ""
	
	If source[0] = 37 Then
		i = InStr(2, source, "%")
		If i <> 0 Then
			path = Mid(source, 2, i - 2)
			path = GetSpecialPath(path) + Mid(source, i + 1)
			path = CollapseSlashes(GetOSPath(path))
		End If
	Else
		path = CollapseSlashes(GetOSPath(source))
	End If
	
	Return path
End Function

Function GetBakFileName(ByRef FileName As WString) As UString
	Dim As String BakDate = Format(Now, "yyyymmdd_hhmm") 'David Change ReplaceAny(__DATE_ISO__ & "_" & Time,":/\-","")
	If FileName = "" Then
		Dim As String TempFolder = GetUserTempPath()
		If TempFolder = "" Then Return ""
		Return TempFolder + "Temp_" & BakDate & ".bak"
	End If
	Dim Pos1 As Long = InStrRev(FileName, ".")
	If Pos1 = 0 Then Pos1 = Len((FileName))
	Dim As WString * MAX_PATH iFileName
	Dim As WString * MAX_PATH UserProjectsPath = GetSpecialPath("USERDOCUMENTS") + APP_TITLE + " Projects"
	Dim As WString * MAX_PATH Path = UserProjectsPath + "/Backups"
	If Not FolderExists(UserProjectsPath) Then
		MkDir UserProjectsPath
	End If
	If Not FolderExists(Path) Then
		MkDir Path
	End If
	If Pos1 > 0 Then
		Return Path + "/" + GetFileName(FileName) + "_" & BakDate & ".bak"
	Else
		Return Path + "/" + BakDate & ".bak"
	End If
End Function

'The bitness of an executable from its header (PE: Machine, ELF: EI_CLASS): 32, 64 or 0 if it is not known
Function GetExecutableBitness(ByRef FileName As WString) As Integer
	If FileName = "" OrElse Not FileExists(FileName) Then Return 0
	Dim As Integer Fn = FreeFile_, Result
	If Open(FileName For Binary Access Read As #Fn) <> 0 Then Return 0
	Dim As ULong Magic, PeOffset, PeSignature
	Dim As UShort Machine
	Dim As UByte ElfClass
	If LOF(Fn) >= 64 Then
		Get #Fn, 1, Magic
		If Magic = &h464C457F Then '\x7FELF
			Get #Fn, 5, ElfClass
			Select Case ElfClass
			Case 1: Result = 32
			Case 2: Result = 64
			End Select
		ElseIf (Magic And &hFFFF) = &h5A4D Then 'MZ
			Get #Fn, 61, PeOffset
			If PeOffset > 0 AndAlso PeOffset + 6 <= LOF(Fn) Then
				Get #Fn, PeOffset + 1, PeSignature
				Get #Fn, PeOffset + 5, Machine
				If PeSignature = &h00004550 Then 'PE\0\0
					Select Case Machine
					Case &h014C: Result = 32 'I386
					Case &h8664, &hAA64: Result = 64 'AMD64, ARM64
					End Select
				End If
			End If
		End If
	End If
	CloseFile_(Fn)
	Return Result
End Function

'The compiler of Settings > Compilers may be of the other bitness than the one selected in the IDE (32/64 of the toolbar):
'then fbc gets -arch 32 or -arch 64, if the arguments have no -arch or -target
Function GetFbcArchOption(ByRef FbcExe As WString, ByRef Arguments As WString, Bit32 As Boolean) As String
	#ifdef __USE_APPLE__
		Return ""
	#else
		If InStr(Arguments, "-arch ") > 0 OrElse InStr(Arguments, "-target ") > 0 Then Return ""
		Select Case GetExecutableBitness(FbcExe)
		Case 64: If Bit32 Then Return " -arch 32"
		Case 32: If Not Bit32 Then Return " -arch 64"
		End Select
		Return ""
	#endif
End Function

Function GetExeFileName(ByRef FileName As WString, ByRef sLine As WString) As UString
	Dim As UString CompileWith = " " & Replace(LTrim(sLine), BackSlash, Slash)
	Dim As UString pFileName = Replace(FileName, BackSlash, Slash)
	Dim As UString ExeFileName
	Dim As String SearchChar
	Dim As Long Pos1, Pos2
	#ifdef __USE_APPLE__
		'iOS (Use > UIKit): the bundle is next to the main file whatever -x is (Compile: mff/UIKit/build.sh)
		If InStr(CompileWith, "__USE_UIKIT__") Then
			Pos1 = InStrRev(pFileName, ".")
			If Pos1 <= InStrRev(pFileName, Slash) Then Pos1 = Len(pFileName) + 1
			Return Left(pFileName, Pos1 - 1) & ".app/" & GetFileName(Left(pFileName, Pos1 - 1))
		End If
	#endif
	Pos1 = InStr(CompileWith, " -x ")
	If Pos1 > 0 Then
		If Mid(CompileWith, Pos1 + 4, 1) = """" Then
			SearchChar = """"
		Else
			SearchChar = " "
			Pos1 -= 1
		End If
		Pos2 = InStr(Pos1 + 5, CompileWith, SearchChar)
		If Pos2 > 0 Then
			ExeFileName = Mid(CompileWith, Pos1 + 5, Pos2 - Pos1 - 5)
		Else
			ExeFileName = Mid(CompileWith, Pos1 + 5)
		End If
		If CInt(InStr(ExeFileName, ":") = 0) AndAlso CInt(Not StartsWith(ExeFileName, Slash)) Then
			Return GetFolderName(pFileName) + ExeFileName
		Else
			Return ExeFileName
		End If
	End If
	Pos1 = InStrRev(pFileName, ".")
	If Pos1 = 0 Then Pos1 = Len(pFileName) + 1
	If Pos1 > 0 Then
		#ifdef __USE_APPLE__
			Return Left(pFileName, Pos1 - 1)
		#endif
		'The target of -target decides the name of the output, not the system of the IDE:
		'win32, win64, *-mingw*, *-windows*, cygwin and dos make .exe/.dll, js-asmjs makes .html, the others (linux, android...) make Unix names
		Dim As String TargetName = GetCompileTarget(CompileWith)
		If StartsWith(TargetName, "js-") Then
			Return Left(pFileName, Pos1 - 1) & ".html"
		End If
		Dim As Boolean ExeTarget
		If TargetName = "" Then
			#ifdef __USE_GTK__
				ExeTarget = False
			#else
				ExeTarget = True
			#endif
		Else
			ExeTarget = IsExeTarget(TargetName)
		End If
		If ExeTarget Then
			Return Left(pFileName, Pos1 - 1) & IIf(InStr(CompileWith, "-dll"), ".dll", ".exe")
		Else
			Pos2 = InStrRev(pFileName, Slash)
			If Pos2 > 0 AndAlso InStr(CompileWith, "-dll") > 0 Then
				Return Left(pFileName, Pos2) & "lib" & Mid(pFileName, Pos2 + 1, Pos1 - Pos2 - 1) & ".so"
			Else
				Return IIf(InStr(CompileWith, "-dll") + InStr(CompileWith, "-lib") > 0, "lib", "") & Left(pFileName, Pos1 - 1) & IIf(InStr(CompileWith, "-dll"), ".so", IIf(InStr(CompileWith, "-lib"), ".o", ""))
			End If
		End If
	End If
End Function

'The value of -target of the arguments of fbc in lower case, "" without -target
Function GetCompileTarget(ByRef CompileWith As WString) As String
	Dim As String Args = LCase(" " & CompileWith & " ")
	Dim As Long Pos1 = InStrRev(Args, " -target ")
	If Pos1 = 0 Then Return ""
	Dim As String TargetName = LTrim(Mid(Args, Pos1 + 9))
	If StartsWith(TargetName, """") Then
		TargetName = Mid(TargetName, 2)
		Pos1 = InStr(TargetName, """")
	Else
		Pos1 = InStr(TargetName, " ")
	End If
	If Pos1 > 0 Then TargetName = Left(TargetName, Pos1 - 1)
	Return Trim(TargetName)
End Function

'The values of an option of fbc (-l, -p...) in the arguments, quoted or not, to Values
Sub GetOptionValues(ByRef Args As WString, ByRef OptionName As String, Values As WStringList)
	Dim As UString sArgs = " " & Args & " "
	Dim As String sOption = " " & OptionName & " "
	Dim As Long Pos1 = InStr(sArgs, sOption), Pos2
	Do While Pos1 > 0
		Pos1 += Len(sOption)
		Do While Mid(sArgs, Pos1, 1) = " "
			Pos1 += 1
		Loop
		If Mid(sArgs, Pos1, 1) = """" Then
			Pos1 += 1
			Pos2 = InStr(Pos1, sArgs, """")
		Else
			Pos2 = InStr(Pos1, sArgs, " ")
		End If
		If Pos2 = 0 Then Pos2 = Len(sArgs) + 1
		If Pos2 > Pos1 Then Values.Add Mid(sArgs, Pos1, Pos2 - Pos1)
		Pos1 = InStr(Pos2, sArgs, sOption)
	Loop
End Sub

'The command of ld of the compiler which links the object files of fbc -c (ObjectFiles, quoted) into a program of the NT
'native subsystem of Windows. fbc can not link it itself: it always links crt2.o or dllcrt2.o, the startup code of the C
'runtime of user mode, and the runtime of FreeBASIC. The program has neither of them: a driver imports ntoskrnl.exe, a
'native application ntdll.dll. The -l and -p options of fbc go to ld. ErrorText: why there is no command ("")
Function GetNativeLinkCommand(ByRef FbcExe As WString, ByRef CompileWith As WString, ByVal Bit32 As Boolean, NativeKind As NativeSubsystems, ByRef ExeName As WString, ByRef ObjectFiles As WString, ByRef ErrorText As UString) As UString
	ErrorText = ""
	Dim As String TargetName = GetCompileTarget(CompileWith)
	If TargetName <> "" Then
		If CBool(Not StartsWith(TargetName, "win")) AndAlso CBool(InStr(TargetName, "mingw") = 0) AndAlso CBool(InStr(TargetName, "windows") = 0) Then
			ErrorText = ML("The native subsystem is only for Windows") & ": -target " & TargetName
			Return ""
		End If
		Bit32 = InStr(TargetName, "64") = 0
	End If
	Dim As String Arch = IIf(Bit32, "win32", "win64")
	Dim As UString FbcFolder = GetFolderName(FbcExe)
	'The standalone compiler (bin\win64\ld.exe, lib\win64), the other one (ld.exe next to fbc, lib\freebasic\win64)
	Dim As UString LdExe = FbcFolder & "bin" & Slash & Arch & Slash & "ld.exe"
	If Not FileExists(LdExe) Then LdExe = FbcFolder & "ld.exe"
	If Not FileExists(LdExe) Then
		ErrorText = ML("File not found") & ": " & FbcFolder & "bin" & Slash & Arch & Slash & "ld.exe"
		Return ""
	End If
	Dim As String SystemLibrary = IIf(NativeKind = NativeDriver, "ntoskrnl", "ntdll")
	Dim As UString LibFolder = FbcFolder & "lib" & Slash & Arch
	If Not FileExists(LibFolder & Slash & "lib" & SystemLibrary & ".dll.a") Then LibFolder = FbcFolder & ".." & Slash & "lib" & Slash & "freebasic" & Slash & Arch
	If Not FileExists(LibFolder & Slash & "lib" & SystemLibrary & ".dll.a") Then
		ErrorText = ML("File not found") & ": " & FbcFolder & "lib" & Slash & Arch & Slash & "lib" & SystemLibrary & ".dll.a"
		Return ""
	End If
	'The entry point: stdcall, its name is decorated on 32-bit (DriverEntry has 2 parameters, NtProcessStartup 1)
	Dim As String EntryPoint
	If NativeKind = NativeDriver Then
		EntryPoint = IIf(Bit32, "_DriverEntry@8", "DriverEntry")
	Else
		EntryPoint = IIf(Bit32, "_NtProcessStartup@4", "NtProcessStartup")
	End If
	Dim As WStringList Values
	Dim As UString LibraryFolders, Libraries
	GetOptionValues CompileWith, "-p", Values
	For i As Integer = 0 To Values.Count - 1
		LibraryFolders &= " -L """ & Values.Item(i) & """"
	Next
	Values.Clear
	GetOptionValues CompileWith, "-l", Values
	For i As Integer = 0 To Values.Count - 1
		Libraries &= " -l""" & Values.Item(i) & """"
	Next
	'A driver is loaded at any address of the kernel: -shared keeps its relocations (as the drivers of MinGW-w64)
	Return """" & LdExe & """ -m " & IIf(Bit32, "i386pe", "i386pep") & " --subsystem native --image-base 0x10000 --entry " & EntryPoint & _
		IIf(NativeKind = NativeDriver, " -shared", "") & " -nostdlib" & IIf(InStr(" " & CompileWith & " ", " -g ") > 0, "", " -s") & _
		" -L """ & LibFolder & """" & LibraryFolders & " " & ObjectFiles & Libraries & " -l" & SystemLibrary & " -o """ & ExeName & """"
End Function

'Targets of fbc whose programs are .exe (and .dll): Windows (win32, win64, x86_64-w64-mingw32, windows-*...), Cygwin and DOS
Function IsExeTarget(ByRef TargetName As String) As Boolean
	Return CBool(StartsWith(TargetName, "win")) OrElse CBool(InStr(TargetName, "mingw") > 0) OrElse CBool(InStr(TargetName, "windows") > 0) OrElse _
		CBool(InStr(TargetName, "cygwin") > 0) OrElse CBool(StartsWith(TargetName, "dos")) OrElse CBool(InStr(TargetName, "djgpp") > 0)
End Function

#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
	'The answer of the server (WebCompile of TabWindow.bas) in Messages and Problems: the lines "Name=Value", an empty
	'line, the output of the compilation, "[problems]" and the problems. Returns the result of the compilation
	Function ShowWebCompileAnswer(ByRef Parameter As String, ByRef Answer As UString) As Boolean
		Dim As UString sLine
		Dim As Boolean Result, InHead = True, InProblems
		Dim As Integer Position = 1, PosEnd
		Do While Position <= Len(Answer)
			PosEnd = InStr(Position, Answer, WChr(10))
			If PosEnd = 0 Then PosEnd = Len(Answer) + 1
			sLine = Mid(Answer, Position, PosEnd - Position)
			Position = PosEnd + 1
			If InHead Then
				If sLine = "" Then
					InHead = False
				ElseIf StartsWith(sLine, "result=") Then
					Result = Mid(sLine, 8) = "1"
				ElseIf StartsWith(sLine, "page=") Then
					If Parameter = "Run" Then ShowMessages(Str(Time) & ": " & ML("Run") & ": " & Mid(sLine, 6), False)
				ElseIf StartsWith(sLine, "error=") Then
					ShowMessages(Str(Time) & ": " & ML("Error") & ": " & Mid(sLine, 7), False)
				End If
			ElseIf sLine = "[problems]" Then
				InProblems = True
			ElseIf InProblems Then
				'Error|Warning|Info, line, file, text
				Dim As Integer Tab1 = InStr(sLine, WChr(9)), Tab2 = InStr(Tab1 + 1, sLine, WChr(9)), Tab3 = InStr(Tab2 + 1, sLine, WChr(9))
				If Tab1 > 0 AndAlso Tab2 > 0 AndAlso Tab3 > 0 Then
					Dim As UString ProblemText = Mid(sLine, Tab3 + 1), ProblemKind = Left(sLine, Tab1 - 1)
					Dim As UString ProblemLine = Mid(sLine, Tab1 + 1, Tab2 - Tab1 - 1), ProblemFile = Replace(Mid(sLine, Tab2 + 1, Tab3 - Tab2 - 1), "\", "/")
					AddProblem ProblemText, ProblemKind, ProblemLine, ProblemFile
				End If
			ElseIf sLine <> "" Then
				ShowMessages(sLine, False)
			End If
		Loop
		If ProblemsCount() > 0 Then
			tpProblems->Caption = ML("Problems") & " (" & WStr(ProblemsCount()) & " " & ML("Pos") & ")"
			If Not Result Then tpProblems->SelectTab
		End If
		Return Result
	End Function
#endif

#ifdef __USE_WASM__
	'Sends the files of the folder Root (the folder of the project) to the server, which compiles them for the Web
	'(WebIDEServer of the desktop IDE, TabWindow.bas). Waits (ASYNCIFY) for the answer, RunPage opens the page of the
	'program in a new tab. Returns 0 when another wait runs. WebIDE_lib.js
	Declare Function CompileOnServer_ Alias "COMPILEONSERVER"(Root As String, MainFile As String, Options As String, ByVal RunPage As Long) As ZString Ptr

	Function CompileOnWebServer(ByRef Parameter As String, ByRef MainFile As WString, ByRef ProjectPath As WString, ByRef Options As WString) As Boolean
		Dim As UString Root = Replace(ProjectPath, "\", "/")
		If Not EndsWith(Root, "/") Then Root &= "/"
		If Not StartsWith(Replace(MainFile, "\", "/"), Root) Then Root = Replace(GetFolderName(MainFile), "\", "/")
		ThreadsEnter()
		ShowMessages(Str(Time) & ": " & ML("Compilation on the server") & ": " & MainFile)
		ThreadsLeave()
		Dim As ZString Ptr pAnswer = CompileOnServer_(ToUtf8(Root), ToUtf8(MainFile), ToUtf8(Options), IIf(Parameter = "Run", 1, 0))
		ThreadsEnter()
		If pAnswer = 0 Then
			ShowMessages(Str(Time) & ": " & ML("The compilation is already running"))
			StopProgress
			ThreadsLeave()
			Return False
		End If
		Dim As WString Ptr pText = FromUtf8(pAnswer)
		FreePtr pAnswer
		Dim As UString Answer = WGet(pText)
		WDeAllocate(pText)
		Dim As Boolean Result = ShowWebCompileAnswer(Parameter, Answer)
		StopProgress
		ThreadsLeave()
		Return Result
	End Function
#endif

#if defined(__USE_JNI__) OrElse defined(__USE_UIKIT__)
	'iOS: the same through the server of the IDE on the Mac, with "target ios": the Simulator shares localhost with it
	'Android: the IDE can not start the compiler. The files of the project are sent with POST /compile to the Web IDE
	'Server of the desktop IDE (Service > Web IDE Server, WebCompile of TabWindow.bas) like from the Web IDE
	'(WebIDE_lib.js), with the line "target android": the server compiles them with Use > JNI and Gradle, and Run
	'installs the APK on the device with adb and starts it. The device reaches the port of the computer with
	'adb reverse tcp:8001 tcp:8001, which the server runs for the connected devices when it starts
	Extern "C"
		Declare Function AndroidCompile_opendir Alias "opendir"(ByVal DirName As ZString Ptr) As Any Ptr
		Declare Function AndroidCompile_readdir Alias "readdir"(ByVal DirPtr As Any Ptr) As UByte Ptr
		Declare Function AndroidCompile_closedir Alias "closedir"(ByVal DirPtr As Any Ptr) As Long
		Declare Function AndroidCompile_socket Alias "socket"(ByVal Domain As Long, ByVal SocketType As Long, ByVal Protocol As Long) As Long
		Declare Function AndroidCompile_connect Alias "connect"(ByVal Fd As Long, ByVal Address As Any Ptr, ByVal AddressLength As ULong) As Long
		Declare Function AndroidCompile_send Alias "send"(ByVal Fd As Long, ByVal Buffer As Any Ptr, ByVal Length As UInteger, ByVal Flags As Long) As Integer
		Declare Function AndroidCompile_recv Alias "recv"(ByVal Fd As Long, ByVal Buffer As Any Ptr, ByVal Length As UInteger, ByVal Flags As Long) As Integer
		Declare Function AndroidCompile_close Alias "close"(ByVal Fd As Long) As Long
	End Extern

	'struct sockaddr_in (the port and the address in the network order)
	Type AndroidCompileAddress
		Family As UShort
		Port As UShort
		Address As ULong
		Zero(7) As UByte
	End Type

	Const AndroidCompileServerPort = 8001
	'struct dirent of bionic on all the ABIs: d_ino (8 bytes), d_off (8 bytes), d_reclen (2 bytes), d_type (1 byte), d_name
	#ifdef __USE_UIKIT__
		'struct dirent of Darwin: d_ino, d_seekoff (8 bytes each), d_reclen, d_namlen (2 bytes each), d_type, d_name
		Const AndroidCompile_DTypeOffset = 20, AndroidCompile_DNameOffset = 21
	#else
		Const AndroidCompile_DTypeOffset = 18, AndroidCompile_DNameOffset = 19
	#endif
	Const AndroidCompile_DT_UNKNOWN = 0, AndroidCompile_DT_DIR = 4

	'A line of the body of the request. The literals of the IDE are wide strings and an expression with them is one too:
	'only String parameters are added, so the bytes of the files in the body and the UTF-8 of the paths stay as they are
	Private Sub AndroidCompileAddLine(ByRef Body As String, ByRef Text As String, ByRef Value As String = "", ByRef Value2 As String = "")
		Body += Text
		Body += Value
		Body += Value2
		Body += Chr(10)
	End Sub

	'The files of the folder (UTF-8, with a slash at the end) and its subfolders in the body of the request: the files
	'which the compilation makes are not sent (the ones of the program, of fbc and of Gradle)
	Private Sub AndroidCompileAddFiles(ByRef Body As String, ByRef Folder As String, ByRef RelativeFolder As String, ByRef MainName As String, ByVal Depth As Integer, ByVal MaxDepth As Integer, ByRef Total As LongInt)
		Dim As Any Ptr DirPtr = AndroidCompile_opendir(StrPtr(Folder))
		If DirPtr = 0 Then Exit Sub
		Dim As Boolean GradleFolder = FileExists(Folder & "build.gradle")
		Do
			Dim As UByte Ptr Entry = AndroidCompile_readdir(DirPtr)
			If Entry = 0 Then Exit Do
			Dim As String EntryName = *Cast(ZString Ptr, Entry + AndroidCompile_DNameOffset)
			If EntryName = "." OrElse EntryName = ".." Then Continue Do
			Dim As String FullName = Folder & EntryName
			Dim As Boolean IsFolder = Entry[AndroidCompile_DTypeOffset] = AndroidCompile_DT_DIR
			If Entry[AndroidCompile_DTypeOffset] = AndroidCompile_DT_UNKNOWN Then
				Dim As Any Ptr FolderPtr = AndroidCompile_opendir(StrPtr(FullName))
				IsFolder = FolderPtr <> 0
				If FolderPtr Then AndroidCompile_closedir FolderPtr
			End If
			If IsFolder Then
				'.gradle, .idea and the build folders of Gradle
				If Depth < MaxDepth AndAlso EntryName[0] <> Asc(".") AndAlso Not (GradleFolder AndAlso EntryName = "build") Then
					AndroidCompileAddFiles Body, FullName & "/", RelativeFolder & EntryName & "/", MainName, Depth + 1, MaxDepth, Total
				End If
				Continue Do
			End If
			Dim As String LowerName = LCase(EntryName), Extension
			Dim As Integer PosDot = InStrRev(LowerName, ".")
			If PosDot > 0 Then Extension = Mid(LowerName, PosDot)
			Select Case Extension
			Case ".exe", ".dll", ".so", ".o", ".obj", ".a", ".apk", ".aab", ".wasm", ".data", ".pdb", ".zip", ".7z", ".rar", ".log": Continue Do
			Case ".c", ".asm", ".html", ".js"
				If Left(LowerName, PosDot - 1) = MainName Then Continue Do
			End Select
			Dim As Integer Fn = FreeFile_
			If Open(FullName For Binary Access Read As #Fn) <> 0 Then Continue Do
			Dim As LongInt FileSize = LOF(Fn)
			If FileSize > (16 Shl 20) OrElse Total + FileSize > (64 Shl 20) Then
				CloseFile_(Fn)
				Continue Do
			End If
			Dim As String FileData = Space(FileSize)
			If FileSize > 0 Then Get #Fn, , FileData
			CloseFile_(Fn)
			Total += FileSize
			AndroidCompileAddLine Body, "file " & FileSize & " ", RelativeFolder, EntryName
			Body += FileData
			Body += Chr(10)
		Loop
		AndroidCompile_closedir DirPtr
	End Sub

	'POST /compile to the server at localhost:AndroidCompileServerPort of the device, the answer of the server or the
	'lines of an error in its format
	Private Function AndroidCompilePost(ByRef Body As String) As String
		Dim As String ServerName = "localhost:" & AndroidCompileServerPort
		Dim As Long Fd = AndroidCompile_socket(2, 1, 0) 'AF_INET, SOCK_STREAM
		If Fd < 0 Then Return "result=0" & Chr(10) & "error=" & ToUtf8(ML("Unable to create socket"))
		Dim As AndroidCompileAddress Address
		#ifdef __USE_UIKIT__
			'sin_len and sin_family of Darwin
			Address.Family = (2 Shl 8) Or 16
		#else
			Address.Family = 2
		#endif
		Address.Port = (AndroidCompileServerPort Shr 8) Or ((AndroidCompileServerPort And &hFF) Shl 8)
		Address.Address = &h0100007F '127.0.0.1
		If AndroidCompile_connect(Fd, @Address, SizeOf(Address)) <> 0 Then
			AndroidCompile_close Fd
			Return "result=0" & Chr(10) & "error=" & ToUtf8(ML("Unable to connect to the server") & " http://" & ServerName & "/ (" & ML("start Service > Web IDE Server of the IDE on the computer, which is connected to this device with adb") & ")")
		End If
		Dim As String Request = "POST /compile HTTP/1.1" + Chr(13, 10) + "Host: " + ServerName + Chr(13, 10) + "Content-Type: application/octet-stream" + Chr(13, 10) + _
		"Content-Length: " + Str(Len(Body)) + Chr(13, 10) + "Connection: close" + Chr(13, 10, 13, 10)
		Request += Body
		Dim As Integer Sent, Count
		Do While Sent < Len(Request)
			'MSG_NOSIGNAL: a closed connection is an error, not the signal SIGPIPE
			#ifdef __USE_UIKIT__
				Count = AndroidCompile_send(Fd, StrPtr(Request) + Sent, Len(Request) - Sent, 0)
			#else
				Count = AndroidCompile_send(Fd, StrPtr(Request) + Sent, Len(Request) - Sent, &h4000)
			#endif
			If Count <= 0 Then Exit Do
			Sent += Count
		Loop
		'The answer is read to its Content-Length: the server does not always close the connection after it
		Dim As String Responce, Buffer = Space(65536)
		Dim As Integer PosBody, ContentLength = -1
		Do
			Count = AndroidCompile_recv(Fd, StrPtr(Buffer), Len(Buffer), 0)
			If Count <= 0 Then Exit Do
			Responce += Left(Buffer, Count)
			If PosBody = 0 Then
				PosBody = InStr(Responce, Chr(13, 10, 13, 10))
				If PosBody > 0 Then
					Dim As String LowerHeaders = LCase(Left(Responce, PosBody - 1))
					Dim As Integer PosLength = InStr(LowerHeaders, "content-length:")
					If PosLength > 0 Then ContentLength = ValInt(Mid(LowerHeaders, PosLength + 15))
				End If
			End If
			If PosBody > 0 AndAlso ContentLength >= 0 AndAlso Len(Responce) >= PosBody + 3 + ContentLength Then Exit Do
		Loop
		AndroidCompile_close Fd
		PosBody = InStr(Responce, Chr(13, 10, 13, 10))
		If PosBody > 0 AndAlso StartsWith(Mid(Responce, PosBody + 4), "result=") Then Return Mid(Responce, PosBody + 4)
		Return "result=0" & Chr(10) & "error=http://" & ServerName & "/compile: " & IIf(Responce = "", ToUtf8(ML("No answer")), Left(Responce, InStr(Responce & Chr(13), Chr(13)) - 1))
	End Function

	'WithSubfolders: the files of the subfolders too (a project); a file without a project is sent with the files next
	'to it only (the folder of the projects has all the projects in it)
	Function CompileOnAndroidServer(ByRef Parameter As String, ByRef MainFile As WString, ByRef ProjectPath As WString, ByRef Options As WString, WithSubfolders As Boolean) As Boolean
		'The folder of the compilations of this IDE on the server
		Static As String Id
		If Id = "" Then
			Randomize
			Id = "android" & Hex(CLng(Rnd * &h7FFFFFFF), 8)
		End If
		Dim As UString Root = Replace(ProjectPath, "\", "/"), Main = Replace(MainFile, "\", "/")
		If Not EndsWith(Root, "/") Then Root &= "/"
		If Not StartsWith(Main, Root) Then Root = Replace(GetFolderName(MainFile), "\", "/")
		ThreadsEnter()
		ShowMessages(Str(Time) & ": " & ML("Compilation on the server") & ": " & MainFile)
		ThreadsLeave()
		Dim As String RootUtf8 = ToUtf8(Root), MainUtf8 = ToUtf8(Main), OptionsUtf8 = ToUtf8(Replace(Replace(Options, WChr(13), " "), WChr(10), " ")), Body
		AndroidCompileAddLine Body, "VFBE-WEBCOMPILE 1"
		AndroidCompileAddLine Body, "id ", Id
		AndroidCompileAddLine Body, "root ", RootUtf8
		AndroidCompileAddLine Body, "main ", Mid(MainUtf8, Len(RootUtf8) + 1)
		AndroidCompileAddLine Body, "options ", OptionsUtf8
		#ifdef __USE_UIKIT__
			AndroidCompileAddLine Body, "target ios"
		#else
			AndroidCompileAddLine Body, "target android"
		#endif
		'Run: the server installs the program on the device and starts it, Bundle and APK: the release ones of Gradle
		If Parameter = "Run" OrElse Parameter = "Bundle" OrElse Parameter = "APK" Then AndroidCompileAddLine Body, "parameter ", Parameter
		Dim As LongInt Total
		AndroidCompileAddFiles Body, RootUtf8, "", LCase(ToUtf8(GetFileName(MainFile, False))), 0, IIf(WithSubfolders, 8, 0), Total
		AndroidCompileAddLine Body, "end"
		Dim As String AnswerUtf8 = AndroidCompilePost(Body)
		Dim As WString Ptr pText = FromUtf8(StrPtr(AnswerUtf8))
		Dim As UString Answer = WGet(pText)
		WDeAllocate(pText)
		ThreadsEnter()
		Dim As Boolean Result = ShowWebCompileAnswer(Parameter, Answer)
		StopProgress
		ThreadsLeave()
		Return Result
	End Function
#endif

#ifdef __USE_JNI__
	'The compiler of the APK (Android/build-compiler.bat): a console program is compiled and run on the device itself,
	'without the server. libfbc.so (fbc) writes the C code of the program, libfbrun.so (Android/Compiler/fbrun.c: TinyCC
	'and the runtime of FreeBASIC) compiles it in its memory and runs it in the console of ConsoleActivity.java. They are
	'programs in the folder of the native libraries: an app can not start the files which it wrote itself.
	'A program with forms (MyFbFramework) is run by libfbform.so (the same fbrun.c as a library) in ProgramActivity.java,
	'an activity in a process of its own
	Extern "C"
		Declare Function AndroidCompile_dladdr Alias "dladdr"(ByVal Address As Any Ptr, ByVal Info As Any Ptr) As Long
		Declare Function AndroidCompile_open Alias "open"(ByVal FileName As ZString Ptr, ByVal Flags As Long) As Long
		Declare Function AndroidCompile_read Alias "read"(ByVal Fd As Long, ByVal Buffer As Any Ptr, ByVal Size As UInteger) As Integer
		Declare Function AndroidCompile_flock Alias "flock"(ByVal Fd As Long, ByVal Operation As Long) As Long
	End Extern

	'Dl_info of dlfcn.h
	Type AndroidCompileDlInfo
		FileName As ZString Ptr
		BaseAddress As Any Ptr
		SymbolName As ZString Ptr
		SymbolAddress As Any Ptr
	End Type

	'The folder of libmff-app.so, with a slash at the end
	Private Function AndroidNativeLibraryFolder() As String
		Dim As AndroidCompileDlInfo Info
		If AndroidCompile_dladdr(@AndroidNativeLibraryFolder, @Info) = 0 OrElse Info.FileName = 0 Then Return ""
		Dim As String LibraryFile = *Info.FileName
		Return Left(LibraryFile, InStrRev(LibraryFile, "/"))
	End Function

	'A word of a command of the shell in quotes. Like in AndroidCompileAddLine only String variables are added: the UTF-8
	'of the paths stays as it is
	Private Sub AndroidAddQuoted(ByRef Command_ As String, ByRef Text As String)
		Dim As String Quote = "'", QuoteInside = "'\''", Char = " "
		Command_ += Char
		Command_ += Quote
		For i As Integer = 0 To Len(Text) - 1
			If Text[i] = Asc("'") Then
				Command_ += QuoteInside
			Else
				Char[0] = Text[i]
				Command_ += Char
			End If
		Next
		Command_ += Quote
	End Sub

	'The words of a command line, without their quotes
	Private Sub AndroidSplitArguments(ByRef Text As String, Words(Any) As String)
		Dim As String AWord, Char = " "
		Dim As Boolean InWord, InQuotes
		For i As Integer = 0 To Len(Text)
			Dim As UByte c = IIf(i < Len(Text), Text[i], 32)
			If c = 34 Then
				InQuotes = Not InQuotes
				InWord = True
			ElseIf c > 32 OrElse (InQuotes AndAlso i < Len(Text)) Then
				Char[0] = c
				AWord += Char
				InWord = True
			ElseIf InWord Then
				ReDim Preserve Words(UBound(Words) + 1)
				Words(UBound(Words)) = AWord
				AWord = ""
				InWord = False
			End If
		Next
	End Sub

	'A program with forms: the main file includes a file of MyFbFramework or a form
	Private Function AndroidUsesForms(ByRef MainFile As WString) As Boolean
		Dim As Integer Fn = FreeFile_
		If Open(MainFile For Binary Access Read As #Fn) <> 0 Then Return False
		Dim As String Text = Space(LOF(Fn))
		If Len(Text) > 0 Then Get #Fn, , Text
		CloseFile_(Fn)
		Text = LCase(Text)
		Return InStr(Text, """mff/") > 0 OrElse InStr(Text, """mff\") > 0 OrElse InStr(Text, ".frm""") > 0
	End Function

	'A program without an Android project, not a library
	Function CanCompileOnDevice(ByRef Parameter As String, ByRef MainFile As WString, ByRef ProjectPath As WString, ByRef Options As WString) As Boolean
		If Parameter = "Bundle" OrElse Parameter = "APK" Then Return False
		If InStr(" " & Options & " ", " -dll ") > 0 OrElse InStr(" " & Options & " ", " -lib ") > 0 Then Return False
		If FileExists(ProjectPath & "/app/build.gradle") OrElse FileExists(ProjectPath & "/Android/app/build.gradle") Then Return False
		If Not (FileExists(AndroidNativeLibraryFolder() & "libfbc.so") AndAlso FileExists(AndroidNativeLibraryFolder() & "libfbrun.so") AndAlso FolderExists(ExePath & "/Compiler/inc")) Then Return False
		If Not AndroidUsesForms(MainFile) Then Return True
		Return FileExists(AndroidNativeLibraryFolder() & "libfbform.so") AndAlso FileExists(ExePath & "/Controls/MyFbFramework/mff/Form.bi")
	End Function

	'Runs the command, its output goes to Output and Problems. Returns its exit code
	Private Function AndroidRunTool(ByRef Command_ As String, ByRef MainFile As WString) As Integer
		Dim As Integer Fn = FreeFile_, ExitCode = -1
		Dim As String sLine, ExitMark = "[exit] ", CommandLine = Command_, CommandEnd = " 2>&1; echo ""[exit] $?"""
		CommandLine += CommandEnd
		If Open Pipe(CommandLine For Input As #Fn) <> 0 Then Return -1
		Dim As WString Ptr ErrFileName, ErrTitle
		Dim As Integer iLine
		Do Until EOF(Fn)
			Line Input #Fn, sLine
			If Left(sLine, Len(ExitMark)) = ExitMark Then
				ExitCode = ValInt(Mid(sLine, Len(ExitMark) + 1))
				Continue Do
			End If
			If Trim(sLine) = "" Then Continue Do
			Dim As WString Ptr pText = FromUtf8(StrPtr(sLine))
			SplitError(*pText, ErrFileName, ErrTitle, iLine)
			'An error of TinyCC (a function which is not in the runtime) has no line of the source
			Dim As Boolean IsLinkError = StartsWith(*pText, "tcc: ")
			If IsLinkError Then
				WLet(ErrTitle, Mid(*pText, 6))
				WLet(ErrFileName, MainFile)
				iLine = 0
			ElseIf WGet(ErrFileName) <> "" AndAlso InStr(*ErrFileName, "/") = 0 Then
				WLetEx(ErrFileName, GetFolderName(MainFile) & *ErrFileName)
			End If
			ThreadsEnter()
			AddProblem WGet(ErrTitle), IIf(InStr(WGet(ErrTitle), "warning"), "Warning", IIf(InStr(LCase(WGet(ErrTitle)), "error"), "Error", "Info")), WStr(iLine), WGet(ErrFileName)
			ShowMessages(*pText, False)
			ThreadsLeave()
			WDeAllocate(pText)
		Loop
		CloseFile_(Fn)
		WDeAllocate(ErrFileName)
		WDeAllocate(ErrTitle)
		Return ExitCode
	End Function

	'Opens the console: the C files and the arguments of the program, a line for each
	Private Sub AndroidStartConsole(ByRef Title As String, ByRef Files As String, ByRef Arguments As String)
		Dim As jclass IntentClass = (*env)->FindClass(env, "android/content/Intent")
		Dim As jobject Intent = (*env)->NewObject(env, IntentClass, (*env)->GetMethodID(env, IntentClass, "<init>", "()V"))
		Dim As jstring ClassName_ = (*env)->NewStringUTF(env, "com.visualfbeditor.ide.ConsoleActivity")
		(*env)->CallObjectMethod(env, Intent, (*env)->GetMethodID(env, IntentClass, "setClassName", "(Landroid/content/Context;Ljava/lang/String;)Landroid/content/Intent;"), Activity, ClassName_)
		Dim As jmethodID PutExtra = (*env)->GetMethodID(env, IntentClass, "putExtra", "(Ljava/lang/String;Ljava/lang/String;)Landroid/content/Intent;")
		(*env)->CallObjectMethod(env, Intent, PutExtra, (*env)->NewStringUTF(env, "title"), (*env)->NewStringUTF(env, StrPtr(Title)))
		(*env)->CallObjectMethod(env, Intent, PutExtra, (*env)->NewStringUTF(env, "files"), (*env)->NewStringUTF(env, StrPtr(Files)))
		If Arguments <> "" Then (*env)->CallObjectMethod(env, Intent, PutExtra, (*env)->NewStringUTF(env, "arguments"), (*env)->NewStringUTF(env, StrPtr(Arguments)))
		(*env)->CallVoidMethod(env, Activity, ActivityMethodID("startActivity", "(Landroid/content/Intent;)V"), Intent)
	End Sub

	'The folder of the app for the files which the IDE and ProgramActivity give to each other (getCacheDir)
	Private Function AndroidCacheFile(ByRef FileName As String) As String
		Dim As String Result = Environ("TMPDIR"), Slash_ = "/"
		Result += Slash_
		Result += FileName
		Return Result
	End Function

	'The output of the started program with forms (Print, the messages of run-time errors): libfbform.so writes it to
	'program.out, which is locked while the program runs. A timer shows it in Output: ThreadCreate_ does not make a
	'thread on Android
	Dim Shared As My.Sys.Forms.TimerComponent tmrAndroidProgram
	Dim Shared As Long AndroidProgramFile = -1
	Dim Shared As Integer AndroidProgramWait

	Private Sub tmrAndroidProgram_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Forms.TimerComponent)
		Static As String Text
		If AndroidProgramFile < 0 Then
			'The program makes the file when it starts
			Dim As String OutputFile = AndroidCacheFile("program.out")
			AndroidProgramFile = AndroidCompile_open(StrPtr(OutputFile), 0) 'O_RDONLY
			AndroidProgramWait += 1
			If AndroidProgramFile < 0 Then
				If AndroidProgramWait > 100 Then tmrAndroidProgram.Enabled = False
				Exit Sub
			End If
			Text = ""
		End If
		'LOCK_SH Or LOCK_NB: the lock is free when the process of the program has ended, the file is whole then
		Dim As Boolean Ended = AndroidCompile_flock(AndroidProgramFile, 5) = 0
		Dim As String Part, LineEnd = Chr(10)
		Dim As ZString * 16385 Buffer
		Dim As Integer Count, Position
		Do
			Count = AndroidCompile_read(AndroidProgramFile, @Buffer, 16384)
			If Count <= 0 Then Exit Do
			Part = Space(Count)
			For i As Integer = 0 To Count - 1
				Part[i] = Buffer[i]
			Next
			Text += Part
		Loop
		'Output keeps only the last 64000 characters
		If Len(Text) > 64000 Then Text = Mid(Text, InStr(Len(Text) - 64000, Text, LineEnd) + 1)
		'Whole lines, the rest at the end of the program
		Position = InStrRev(Text, LineEnd)
		If Position = 0 AndAlso Ended AndAlso Text <> "" Then Position = Len(Text) + 1
		If Position > 0 Then
			Part = Left(Text, Position - 1)
			Text = Mid(Text, Position + 1)
			If Ended AndAlso Text <> "" Then
				Part += LineEnd
				Part += Text
			End If
			Dim As WString Ptr pText = FromUtf8(StrPtr(Part))
			ShowMessages(*pText, False)
			WDeAllocate(pText)
		End If
		If Ended Then
			tmrAndroidProgram.Enabled = False
			AndroidCompile_close AndroidProgramFile
			AndroidProgramFile = -1
		End If
	End Sub

	'Opens a program with forms: ProgramActivity reads the names of its C files from program.txt
	Private Sub AndroidStartProgram(ByRef Files As String)
		Dim As String ListFile = AndroidCacheFile("program.txt"), OutputFile = AndroidCacheFile("program.out")
		If FileExists(ListFile) Then Kill ListFile
		If FileExists(OutputFile) Then Kill OutputFile
		Dim As Integer Fn = FreeFile_
		If Open(ListFile For Binary Access Write As #Fn) <> 0 Then Exit Sub
		Put #Fn, , Files
		CloseFile_(Fn)
		If AndroidProgramFile >= 0 Then AndroidCompile_close AndroidProgramFile
		AndroidProgramFile = -1
		AndroidProgramWait = 0
		tmrAndroidProgram.OnTimer = @tmrAndroidProgram_Timer
		tmrAndroidProgram.Interval = 300
		tmrAndroidProgram.Enabled = True
		Dim As jclass IntentClass = (*env)->FindClass(env, "android/content/Intent")
		Dim As jobject Intent = (*env)->NewObject(env, IntentClass, (*env)->GetMethodID(env, IntentClass, "<init>", "()V"))
		(*env)->CallObjectMethod(env, Intent, (*env)->GetMethodID(env, IntentClass, "setClassName", "(Landroid/content/Context;Ljava/lang/String;)Landroid/content/Intent;"), Activity, (*env)->NewStringUTF(env, "com.visualfbeditor.ide.ProgramActivity"))
		(*env)->CallVoidMethod(env, Activity, ActivityMethodID("startActivity", "(Landroid/content/Intent;)V"), Intent)
	End Sub

	Function CompileOnDevice(ByRef Parameter As String, ByRef MainFile As WString, ByRef Options As WString, ByRef ProgramArguments As WString) As Boolean
		Dim As Double StartTime = Timer
		ThreadsEnter()
		ShowMessages(Str(Time) & ": " & ML("Compilation") & ": " & MainFile)
		ThreadsLeave()
		Dim As String Main = ToUtf8(Replace(MainFile, "\", "/")), OptionsUtf8 = ToUtf8(Replace(Replace(Options, WChr(13), " "), WChr(10), " ")), NewLine = Chr(10)
		Dim As String Folder = Left(Main, InStrRev(Main, "/")), MainName = Mid(Main, Len(Folder) + 1), ModuleName = MainName
		If InStrRev(ModuleName, ".") > 0 Then ModuleName = Left(ModuleName, InStrRev(ModuleName, ".") - 1)
		Dim As String Tools = AndroidNativeLibraryFolder(), Tool, Modules(Any), Words(Any)
		Dim As String Command_ = "cd"
		AndroidAddQuoted Command_, Folder
		Tool = " &&"
		Command_ += Tool
		Tool = Tools
		Dim As String ToolName = "libfbc.so"
		Tool += ToolName
		AndroidAddQuoted Command_, Tool
		Tool = " -gen gcc -r -prefix"
		Command_ += Tool
		Dim As String Prefix = ExePath
		ToolName = "/Compiler"
		Prefix += ToolName
		AndroidAddQuoted Command_, Prefix
		Tool = " -m"
		Command_ += Tool
		AndroidAddQuoted Command_, ModuleName
		'-b: also a main file with another extension (.frm)
		Tool = " -b"
		Command_ += Tool
		AndroidAddQuoted Command_, MainName
		Dim As Boolean UsesForms = AndroidUsesForms(MainFile)
		If UsesForms Then
			'SysUtils.bi: Package is the one of this APK, also when the program has another one
			Tool = " -dll -d __MFF_ANDROID_IDE__ -i"
			Command_ += Tool
			Prefix = ExePath
			ToolName = "/Controls/MyFbFramework"
			Prefix += ToolName
			AndroidAddQuoted Command_, Prefix
		End If
		'Only the options of the language: the ones of the target, the backend and the linker are not for this compiler
		AndroidSplitArguments OptionsUtf8, Words()
		Dim As Integer i = 0
		Do While i <= UBound(Words)
			Dim As String Option_ = Words(i), Value
			Select Case Option_
			Case "-d", "-i", "-include", "-lang", "-w", "-maxerr", "-b"
				If i = UBound(Words) Then Exit Do
				i += 1
				Value = Words(i)
				If Option_ = "-b" Then
					If LCase(Right(Value, 4)) = ".bas" OrElse LCase(Right(Value, 4)) = ".frm" Then
						ReDim Preserve Modules(UBound(Modules) + 1)
						Modules(UBound(Modules)) = Value
						AndroidAddQuoted Command_, Option_
						AndroidAddQuoted Command_, Value
					End If
				Else
					AndroidAddQuoted Command_, Option_
					AndroidAddQuoted Command_, Value
				End If
			Case "-target", "-x", "-o", "-gen", "-s", "-arch", "-sysroot", "-Wl", "-Wc", "-Wa", "-p", "-l", "-a", "-t", "-prefix", "-buildprefix", "-z", "-fpu", "-fpmode", "-vec", "-O", "-asm", "-profgen", "-entry", "-m"
				i += 1
			Case "-e", "-ex", "-exx", "-eassert", "-earray", "-enullptr", "-edebug", "-edebuginfo", "-elocation", "-eunwind"
				AndroidAddQuoted Command_, Option_
			End Select
			i += 1
		Loop
		Dim As Boolean Result = AndroidRunTool(Command_, MainFile) = 0
		If Result Then
			'The C files are next to the sources
			Dim As String Files, CFile, Extension = ".c"
			CFile = Folder
			CFile += ModuleName
			CFile += Extension
			Files = CFile
			ToolName = "libfbrun.so"
			Tool = Tools
			Tool += ToolName
			Command_ = ""
			AndroidAddQuoted Command_, Tool
			Tool = IIf(Parameter = "Run", " -check", " -check -delete")
			Command_ += Tool
			AndroidAddQuoted Command_, CFile
			For j As Integer = 0 To UBound(Modules)
				CFile = ""
				If Left(Modules(j), 1) <> "/" Then CFile = Folder
				Modules(j) = Left(Modules(j), Len(Modules(j)) - 4)
				CFile += Modules(j)
				CFile += Extension
				Files += NewLine
				Files += CFile
				AndroidAddQuoted Command_, CFile
			Next
			Result = AndroidRunTool(Command_, MainFile) = 0
			If Result AndAlso Parameter = "Run" Then
				Dim As String Arguments
				Erase Words
				AndroidSplitArguments ToUtf8(ProgramArguments), Words()
				For j As Integer = 0 To UBound(Words)
					If j > 0 Then Arguments += NewLine
					Arguments += Words(j)
				Next
				ThreadsEnter()
				If UsesForms Then AndroidStartProgram(Files) Else AndroidStartConsole(ModuleName, Files, Arguments)
				ThreadsLeave()
			End If
		End If
		If Not Result Then
			'The C files which fbc began before an error, or which are not run
			Dim As String CFile = Folder, Extension = ".c"
			CFile += ModuleName
			CFile += Extension
			If FileExists(CFile) Then Kill CFile
			For j As Integer = 0 To UBound(Modules)
				CFile = ""
				If Left(Modules(j), 1) <> "/" Then CFile = Folder
				If LCase(Right(Modules(j), 4)) = ".bas" OrElse LCase(Right(Modules(j), 4)) = ".frm" Then Modules(j) = Left(Modules(j), Len(Modules(j)) - 4)
				CFile += Modules(j)
				CFile += Extension
				If FileExists(CFile) Then Kill CFile
			Next
		End If
		ThreadsEnter()
		If ProblemsCount() > 0 Then
			tpProblems->Caption = ML("Problems") & " (" & WStr(ProblemsCount()) & " " & ML("Pos") & ")"
		End If
		ShowMessages(Str(Time) & ": " & IIf(Result, ML("Layout succeeded!"), ML("Do not build file.")) & " " & ML("Elapsed Time") & ": " & Format(Timer - StartTime, "#0.00") & " " & ML("Seconds"))
		If CBool(ProblemsCount() > 0) AndAlso Not Result Then tpProblems->SelectTab
		StopProgress
		ThreadsLeave()
		Return Result
	End Function
#endif

#ifdef __USE_WINAPI__
	'A standalone fbc takes llc (-gen llvm) and clang (-gen clang) from its folder bin only and does not look in PATH, but
	'it reads the variables LLC and CLANG first. A tool that is not in the folder of fbc is found in PATH and given in its
	'variable. The variables set by the user are not changed (#248)
	Sub FindLLVMTools(ByRef FbcExe As WString, Bit32 As Boolean)
		Static As Boolean SetByIDE(1)
		Dim As String Names(1) = {"LLC", "CLANG"}, Tools(1) = {"llc.exe", "clang.exe"}
		For i As Integer = 0 To 1
			If Environ(Names(i)) <> "" AndAlso Not SetByIDE(i) Then Continue For
			Dim As UString ToolPath
			If Not FileExists(GetFolderName(FbcExe) & "bin\" & IIf(Bit32, "win32", "win64") & "\" & Tools(i)) Then
				'PATH is given: without it the current folder (of the project) is searched too
				Dim As WString Ptr PathList = _CAllocate(32768 * SizeOf(WString))
				Dim As WString * MAX_PATH Found
				Dim As WString * 20 ToolName = Tools(i)
				If GetEnvironmentVariableW("PATH", PathList, 32767) > 0 Then
					Dim As DWORD n = SearchPathW(PathList, @ToolName, NULL, MAX_PATH, @Found, NULL)
					If n > 0 AndAlso n < MAX_PATH Then ToolPath = Found
				End If
				_Deallocate(PathList)
			End If
			If ToolPath <> "" OrElse SetByIDE(i) Then SetEnvVar Names(i) & "=" & ToolPath
			SetByIDE(i) = ToolPath <> ""
		Next
	End Sub
#endif

Function Compile(Parameter As String = "", bAll As Boolean = False) As Integer
	#ifndef __FB_JS__ 'WebAssembly has no computed gotos (fb_ErrorSetHandler)
		On Error Goto ErrorHandler
	#endif
	Dim As WString Ptr MainFileNameOnly, MainFile, LogFileName, LogFileName2, LogText, BatFileName, fbcCommand, PipeApplicationName, PipeCommand, fbcCommand1, PipeCommand1
	Dim As WString Ptr CompileWith, MFFPathC, ErrFileName, ErrTitle, ExeName, FirstLine, ProjectPath
	Dim As Integer NumberErr, NumberWarning, NumberInfo, NodesCount, CompileResult = 1
	Dim As UString CompileLine
	Dim As ProjectElement Ptr Project
	Dim As TreeNode Ptr ProjectNode
	Dim As Boolean Bit32 = tbt32Bit->Checked
	'Web IDE server: the compiler which has the library of the Web (lib/js-asmjs)
	#ifndef __USE_APPLE__
	If CBool(WGet(WebCompileMainFile) <> "") AndAlso CBool(WGet(WebCompileAndroidFolder) = "") AndAlso Not FolderExists(GetFolderName(GetFullPath(WGet(IIf(Bit32, Compiler32Path, Compiler64Path)))) & "lib/js-asmjs") Then Bit32 = Not Bit32
	#endif
	Dim As WString Ptr FbcExe, CurrentCompiler = IIf(Bit32, CurrentCompiler32, CurrentCompiler64)
	ThreadsEnter()
	ClearMessages
	NodesCount = IIf(bAll, tvExplorer.Nodes.Count, 1)
	ClearProblems
	tpProblems->Caption = ML("Problems") '    'Inits
	ThreadsLeave()
	For k As Integer = 0 To NodesCount - 1
		If bAll AndAlso IsDebuggerNode(tvExplorer.Nodes.Item(k)) Then Continue For
		ThreadsEnter()
		StartProgress
		If bAll Then ProjectNode = tvExplorer.Nodes.Item(k) Else ProjectNode = 0
		If WGet(WebCompileMainFile) <> "" Then
			'Web IDE server (WebCompile of TabWindow.bas): the main file is one of the files of the Web IDE, without a project
			WLet(MainFile, *WebCompileMainFile)
			Project = 0
		Else
			WLet(MainFile, GetMainFile(AutoSaveBeforeCompiling, Project, ProjectNode))
		End If
		If Project Then
			If EndsWith(LCase(*Project->FileName), ".vfp") Then
				WLet(ProjectPath, GetFolderName(*Project->FileName))
			Else
				WLet(ProjectPath, *Project->FileName)
			End If
		Else
			WLet(ProjectPath, GetFolderName(*MainFile))
		End If
		ThreadsLeave()
		If Len(*MainFile) <= 0 Then
			ThreadsEnter()
			ShowMessages ML("No Main file specified for the project.") & "!"
			ThreadsLeave()
			CompileResult = 0
			Continue For
		End If
		If WGet(WebCompileMainFile) <> "" Then
			'The options are the ones of the Web IDE (its GetFirstCompileLine)
			WLet(FirstLine, WGet(WebCompileOptions))
			CompileLine = ""
		Else
			#ifdef __USE_WASM__
				'Web: the program is compiled for the Web, the lines of '#Compile for __USE_WASM__ are the ones of it
				Dim As String OldUseDefine = UseDefine
				If InStr(UseDefine, "__USE_WASM__") = 0 Then UseDefine = "__USE_WASM__ -target js-asmjs -r"
			#endif
			WLet(FirstLine, GetFirstCompileLine(*MainFile, Project, CompileLine))
			#ifdef __USE_WASM__
				UseDefine = OldUseDefine
			#endif
		End If
		Versioning *MainFile, *FirstLine & CompileLine, Project, ProjectNode
		Dim FileOut As Integer
		WLet(ExeName, GetExeFileName(*MainFile, CompileLine & " " & *FirstLine))
		'Windows, Project Properties > Subsystem > Native: fbc -c compiles the modules, ld links them (GetNativeLinkCommand).
		'Make, a batch compilation file, the Web and Android build the program their own way
		Dim As NativeSubsystems NativeKind = GetNativeSubsystem(Project)
		If Parameter = "Make" OrElse Parameter = "MakeClean" OrElse InStr(*FirstLine & CompileLine, "__USE_JNI__") > 0 OrElse InStr(*FirstLine & CompileLine, "__USE_WASM__") > 0 Then NativeKind = NativeNone
		#ifdef __FB_WIN32__
			If Project <> 0 AndAlso WGet(Project->BatchCompilationFileNameWindows) <> "" Then NativeKind = NativeNone
		#else
			If Project <> 0 AndAlso WGet(Project->BatchCompilationFileNameLinux) <> "" Then NativeKind = NativeNone
		#endif
		#if defined(__USE_COCOA__) OrElse defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_UIKIT__)
			If NativeKind <> NativeNone Then
				ThreadsEnter()
				ShowMessages(Str(Time) & ": " & ML("The native subsystem is only for Windows"))
				ThreadsLeave()
				CompileResult = 0
				Continue For
			End If
		#endif
		#ifdef __USE_WASM__
			'Web: the browser can not start the compiler, the server compiles the files of the project
			If Not CompileOnWebServer(Parameter, *MainFile, *ProjectPath, *FirstLine & CompileLine) Then CompileResult = 0
			Continue For
		#elseif defined(__USE_JNI__) OrElse defined(__USE_UIKIT__)
			#ifdef __USE_JNI__
				If CanCompileOnDevice(Parameter, *MainFile, *ProjectPath, *FirstLine & CompileLine) Then
					Dim As UString ProgramArguments = *RunArguments
					If Project Then ProgramArguments &= " " & WGet(Project->CommandLineArguments)
					If Not CompileOnDevice(Parameter, *MainFile, *FirstLine & CompileLine, ProgramArguments) Then CompileResult = 0
					Continue For
				End If
			#endif
			'Android: the server compiles the files of the project with Use > JNI
			If Not CompileOnAndroidServer(Parameter, *MainFile, *ProjectPath, *FirstLine & CompileLine, Project <> 0 OrElse FileExists(*ProjectPath & "/Android/app/build.gradle")) Then CompileResult = 0
			Continue For
		#endif
		'Use > JNI: fbc compiles the program as libmff-app.so for each ABI of the Android project (the Android folder next
		'to the project) and Gradle makes the APK of them. A batch compilation file (gradlew.bat of the Android projects
		'which compiles itself) is used as before
		Dim As Boolean UseJNI
		Dim As UString AndroidFolder
		If InStr(*FirstLine & CompileLine, "__USE_JNI__") > 0 AndAlso Parameter <> "Check" AndAlso Parameter <> "Make" AndAlso Parameter <> "MakeClean" Then
			Dim As WString Ptr BatchFile
			If Project Then
				#ifdef __FB_WIN32__
					BatchFile = Project->BatchCompilationFileNameWindows
				#else
					BatchFile = Project->BatchCompilationFileNameLinux
				#endif
			End If
			If WGet(BatchFile) = "" Then
				If WGet(WebCompileAndroidFolder) <> "" Then
					'Web IDE server: the Gradle project of the files of the Android IDE
					AndroidFolder = *WebCompileAndroidFolder
				ElseIf Project Then
					AndroidFolder = GetAndroidProjectFolder(*Project->FileName, *MainFile)
				Else
					AndroidFolder = GetAndroidProjectFolder("", *MainFile)
				End If
				If AndroidFolder = "" Then
					ThreadsEnter()
					ShowMessages ML("Android project not found") & ": " & ML("the folder Android with app/build.gradle next to the project is needed")
					ThreadsLeave()
					CompileResult = 0
					Continue For
				End If
				UseJNI = True
				If Parameter = "Bundle" Then
					WLet(ExeName, AndroidFolder & "/app/build/outputs/bundle/release/app-release.aab")
				ElseIf Parameter = "APK" Then
					WLet(ExeName, AndroidFolder & "/app/build/outputs/apk/release/app-release-unsigned.apk")
				Else
					WLet(ExeName, AndroidFolder & "/app/build/outputs/apk/debug/app-debug.apk")
				End If
			End If
		End If
		If WGet(WebCompileAndroidFolder) <> "" Then
			'Web IDE server, Android IDE: the compiler which has the libraries of Android
			WLet(FbcExe, FindAndroidCompiler())
			If *FbcExe = "" Then
				ThreadsEnter()
				ShowMessages ML("No compiler with the libraries of Android (lib/freebasic/android-aarch64) was found in Settings > Compilers or in the template Android Project")
				ThreadsLeave()
				CompileResult = 0
				Continue For
			End If
		ElseIf Project AndAlso Trim(*Project->CompilerPath) <> "" Then
			WLet(FbcExe, GetFullPath(*Project->CompilerPath))
		Else
			WLet(FbcExe, GetFullPath(IIf(Bit32, *Compiler32Path, *Compiler64Path)))
		End If
		#ifdef __USE_COCOA__
			'macOS: the compiler next to the IDE (the package of the IDE) when Settings > Compilers has none
			If *FbcExe = "" OrElse Not FileExists(*FbcExe) Then
				If FileExists(ExePath & "/Compilers/fbc/bin/fbc") Then WLet(FbcExe, ExePath & "/Compilers/fbc/bin/fbc")
			End If
		#endif
		If *FbcExe = "" Then
			ThreadsEnter()
			ShowMessages ML("Invalid defined compiler path.")
			ThreadsLeave()
			CompileResult = 0
			Continue For
			'ElseIf InStr(GetFolderName(GetFullPathInSystem(*FbcExe)), " ") > 0 Then
			'	ThreadsEnter()
			'	ShowMessages ML("It is impossible to use a compiler that has a space in the paths.")
			'	ThreadsLeave()
			'	CompileResult = 0
			'	Continue For
		Else
			ChDir(ExePath)
			#ifdef __USE_GTK__
				If g_find_program_in_path(ToUtf8(*FbcExe)) = NULL Then
			#else
				If Not FileExists(*FbcExe) Then
			#endif
				ThreadsEnter()
				ShowMessages ML("File") & " """ & *FbcExe & """ " & ML("not found") & "!"
				ThreadsLeave()
				CompileResult = 0
				Continue For
			End If
		End If
		Dim As Integer iLine
		WLet(MFFPathC, *MFFPath)
		If CInt(InStr(*MFFPathC, ":") = 0) AndAlso CInt(Not StartsWith(*MFFPathC, "/")) Then WLet(MFFPathC, ExePath & "/" & *MFFPath)
		WLet(BatFileName, ExePath + "/debug.bat")
		Dim As Boolean Band, Yaratilmadi
		Dim As UserToolType Ptr Tool
		For i As Integer = 0 To Tools.Count - 1
			Tool = Tools.Item(i)
			If Tool->LoadType = LoadTypes.BeforeCompile Then Tool->Execute
		Next
		Dim As Any Ptr AddInDll
		Dim As Sub(VisualFBEditorApp As Any Ptr, ByRef CompilingProgramPath As WString) OnBeforeCompile
		For i As Integer = 0 To AddIns.Count - 1
			AddInDll = AddIns.Object(i)
			If AddInDll <> 0 Then
				OnBeforeCompile = DyLibSymbol(AddInDll, "OnBeforeCompile")
				If OnBeforeCompile Then
					OnBeforeCompile(@VisualFBEditorApp, *ExeName)
				End If
			End If
		Next
		ChDir(GetFolderName(*MainFile))
		If Parameter <> "Check" Then
			If Dir(*ExeName) <> "" Then 'delete exe if exist
				If *ExeName = ExePath OrElse Kill(*ExeName) <> 0 Then
					ThreadsEnter()
					ShowMessages(Str(Time) & ": " &  ML("Cannot compile - the program is now running") & " " & *ExeName) '
					ThreadsLeave()
					Band = True
					CompileResult = 0
					Continue For
				End If
			End If
		End If
		#ifdef __USE_WINAPI__
			FindLLVMTools *FbcExe, Bit32
		#endif
		Dim As Integer Idx
		Dim As ToolType Ptr CompilerTool
		If Parameter = "Make" Then
			Idx = pMakeTools->IndexOfKey(*CurrentMakeTool1)
			If Idx <> -1 Then CompilerTool = pMakeTools->Item(Idx)->Object
		ElseIf Parameter = "MakeClean" Then
			Idx = pMakeTools->IndexOfKey(*CurrentMakeTool2)
			If Idx <> -1 Then CompilerTool = pMakeTools->Item(Idx)->Object
		Else
			Idx = pCompilers->IndexOfKey(*CurrentCompiler)
			If Idx <> -1 Then CompilerTool = pCompilers->Item(Idx)->Object
		End If
		If CompilerTool <> 0 Then
			WLet(CompileWith, CompilerTool->GetCommand(, True))
		End If
		If Parameter = "Check" OrElse NativeKind <> NativeNone Then WAdd(CompileWith, " -c")
		WAdd(CompileWith, " " & *FirstLine)
		If CBool(Parameter <> "Make") AndAlso CBool(Parameter <> "MakeClean") AndAlso CBool(Not UseJNI) Then WAdd(CompileWith, GetFbcArchOption(*FbcExe, *CompileWith & " " & CompileLine, Bit32))
		WLet(MainFileNameOnly, GetFileName(*MainFile))
		'#ifdef __USE_WINAPI__
		'	If InStr(LCase(*CompileWith), ".rc") < 1 AndAlso FileExists(Left(*MainFile, Len(*MainFile) - 4) & ".rc") Then WAdd(CompileWith, " """  & GetFileName(Left(*MainFile, Len(*MainFile) - 4) & ".rc"""))
		'#endif
		'If IncludeMFFPath Then WAdd CompileWith, " -i """ & *MFFPathC & """"
		Dim As Boolean UseWasm = InStr(*FirstLine & CompileLine, "__USE_WASM__") > 0
		'If UseWasm Then
		'	WAdd CompileWith, " -Wl ""--post-js " & *MFFPathC & "\mff\Web\mff.js"""
		'End If
		If Project Then
			'GetFirstCompileLine already added the -gen option for UseGen / Project->CompileTo (together with
			'the optimization and warning options of gcc/clang), so do not add it a second time here
			For i As Integer = 0 To Project->Components.Count - 1
				If EndsWith(Project->Components.Item(i), Slash) Then
					WAdd(CompileWith, " -i """ & ResolvePath(Left(Project->Components.Item(i), Len(Project->Components.Item(i)) - 1), *ProjectPath & Slash) & """")
				Else
					WAdd(CompileWith, " -i """ & ResolvePath(Project->Components.Item(i), *ProjectPath & Slash) & """")
				End If
			Next
		End If
		Dim CtlLibrary As Library Ptr
		For i As Integer = 0 To ControlLibraries.Count - 1
			CtlLibrary = ControlLibraries.Item(i)
			If CtlLibrary <> 0 AndAlso CtlLibrary->Enabled Then
				If EndsWith(CtlLibrary->IncludeFolder, Slash) Then
					WAdd(CompileWith, " -i """ & Left(CtlLibrary->IncludeFolder, Len(CtlLibrary->IncludeFolder) - 1) & """")
				Else
					WAdd(CompileWith, " -i """ & CtlLibrary->IncludeFolder & """")
				End If
				Dim As UString LibFolder
				#ifdef __FB_WIN32__
					#ifdef __FB_ARM__
						LibFolder = CtlLibrary->Lib64ArmFolder
					#else
						If Bit32 Then
							LibFolder = CtlLibrary->Lib32Folder
						Else
							LibFolder = CtlLibrary->Lib64Folder
						End If
					#endif
				#else
					If Bit32 Then
						LibFolder = CtlLibrary->LibX32Folder
					Else
						LibFolder = CtlLibrary->LibX64Folder
					End If
				#endif
				If LibFolder <> "" Then
					If EndsWith(LibFolder, Slash) Then
						WAdd(CompileWith, " -p """ & Left(LibFolder, Len(LibFolder) - 1) & """")
					Else
						WAdd(CompileWith, " -p """ & LibFolder & """")
					End If
				End If
			End If
		Next
		
		For i As Integer = 0 To pIncludePaths->Count - 1
			WAdd(CompileWith, " -i """ & pIncludePaths->Item(i) & """")
		Next
		For i As Integer = 0 To pLibraryPaths->Count - 1
			WAdd(CompileWith, " -p """ & pLibraryPaths->Item(i) & """")
		Next
		WAdd(CompileWith, " -d _DebugWindow_=" & Str(txtImmediate.Handle))
		'WLet LogFileName, ExePath & "/Temp/debug_compil.log"
		WLet(LogFileName2, GetUserTempPath("Compile.log"))
		Dim As UString OtherModuleFiles, ModuleFile
		'The native subsystem: fbc -c puts the object file of each module next to it (main.bas: main.o), ld links them
		Dim As UString NativeObjectFiles
		If NativeKind <> NativeNone Then
			Var PosDot = InStrRev(*MainFileNameOnly, ".")
			NativeObjectFiles = """" & IIf(PosDot > 0, Left(*MainFileNameOnly, PosDot - 1), *MainFileNameOnly) & ".o"""
		End If
		If CInt(ProjectNode <> 0) AndAlso CInt(Project <> 0) AndAlso CInt(Project->PassAllModuleFilesToCompiler) Then
			For i As Integer = 0 To ProjectNode->Nodes.Count - 1
				If EndsWith(LCase(ProjectNode->Nodes.Item(i)->Text), ".bas") Then
					If LCase(*MainFileNameOnly) <> LCase(ProjectNode->Nodes.Item(i)->Text) Then
						ModuleFile = MakeRelativePath(*Cast(ExplorerElement Ptr, ProjectNode->Nodes.Item(i)->Tag)->FileName, GetFolderName(*Project->MainFileName))
						OtherModuleFiles &= " """ & ModuleFile & """"
						NativeObjectFiles &= " """ & Left(ModuleFile, Len(ModuleFile) - 4) & ".o"""
					End If
				Else
					For j As Integer = 0 To ProjectNode->Nodes.Item(i)->Nodes.Count - 1
						If EndsWith(LCase(ProjectNode->Nodes.Item(i)->Nodes.Item(j)->Text), ".bas") Then
							If LCase(*MainFileNameOnly) <> LCase(ProjectNode->Nodes.Item(i)->Nodes.Item(j)->Text) Then
								ModuleFile = MakeRelativePath(*Cast(ExplorerElement Ptr, ProjectNode->Nodes.Item(i)->Nodes.Item(j)->Tag)->FileName, GetFolderName(*Project->MainFileName))
								OtherModuleFiles &= " """ & ModuleFile & """"
								NativeObjectFiles &= " """ & Left(ModuleFile, Len(ModuleFile) - 4) & ".o"""
							End If
						End If
					Next
				End If
			Next
		End If
		If InStr(*CompileWith, "{S}") > 0 Then
			WLet(fbcCommand, Replace(*CompileWith, "{S}", """" & *MainFileNameOnly & """" & OtherModuleFiles))
		Else
			WLet(fbcCommand, """" & *MainFileNameOnly & """" & OtherModuleFiles & " " & *CompileWith)
		End If
		If Parameter <> "" AndAlso Parameter <> "Make" AndAlso Parameter <> "MakeClean" Then
			If Parameter = "Check" Then WAdd(fbcCommand, " -x """ & *ExeName & """")
		End If
		If CInt(Parameter = "Make") OrElse CInt(CInt(Parameter = "Run" OrElse Parameter = "RunWithDebug") AndAlso CInt(UseMakeOnStartWithCompile) AndAlso CInt(FileExists(GetFolderName(*MainFile) & "/makefile") OrElse FileExists(*ProjectPath & "/makefile"))) Then
			Dim As String Colon = ""
			#ifdef __USE_GTK__
				Colon = ":"
			#endif
			WLet(PipeCommand, """" & *MakeToolPath1 & """ FBC" & Colon & "=""""""" & *FbcExe & """"""" XFLAG" & Colon & "=""-x """"" & *ExeName & """""""" & IIf(UseDebugger, " GFLAG" & Colon & "=-g", "") & " " & *Make1Arguments)
		ElseIf Parameter = "MakeClean" Then
			WLet(PipeCommand, """" & *MakeToolPath2 & """ " & *Make2Arguments)
		Else
			WLet(PipeCommand, """" & *FbcExe & """ " & *fbcCommand)
		End If
		'	' for better showing
		'	#ifdef __USE_GTK__
		'		*PipeCommand=Replace(Replace(*PipeCommand,"\","/"),"/./","/")
		'	#else
		'		*PipeCommand=Replace(Replace(*PipeCommand,"/","\"),"\.\","\")
		'	#endif
		'OPEN *BatFileName For Output As #FileOut
		'Print #FileOut, *fbcCommand  + " > """ + *LogFileName + """" + " 2>""" + *LogFileName2 + """"
		'Close #FileOut
		'Shell("""" + BatFileName + """")
		Dim As WString Ptr BatchCompilationFileName
		#ifdef __FB_WIN32__
			If Project Then BatchCompilationFileName = Project->BatchCompilationFileNameWindows
		#else
			If Project Then BatchCompilationFileName = Project->BatchCompilationFileNameLinux
		#endif
		If WGet(BatchCompilationFileName) <> "" AndAlso Parameter <> "Make" AndAlso Parameter <> "MakeClean" Then 'CBool(Project <> 0) AndAlso (Not EndsWith(*Project->FileName, ".vfp")) AndAlso FileExists(*Project->FileName & "/gradlew") Then
			If EndsWith(LCase(*BatchCompilationFileName), "gradlew.bat") OrElse EndsWith(LCase(*BatchCompilationFileName), "/gradlew") Then
				Dim As String gradlewFile, gradlewCommand
				If Parameter = "Bundle" Then
					gradlewCommand = "bundleRelease"
				ElseIf Parameter = "APK" Then
					gradlewCommand = "assembleRelease"
				Else
					gradlewCommand = "assembleDebug"
				End If
				#ifdef __FB_WIN32__
					gradlewFile = "gradlew.bat"
				#else
					gradlewFile = "./gradlew"
				#endif
				WLet(PipeCommand, gradlewFile & " " & gradlewCommand)
			ElseIf LCase(GetFileName(*BatchCompilationFileName)) = "makefile" Then
				'Use the make tool, compiler and "make 1" arguments from Parameters, as for Build > Make
				Dim As String Colon = ""
				#ifdef __USE_GTK__
					Colon = ":"
				#endif
				WLet(PipeCommand, """" & *MakeToolPath1 & """ FBC" & Colon & "=""""""" & *FbcExe & """"""" " & *Make1Arguments)
			Else
				WLet(PipeCommand, *BatchCompilationFileName)
			End If
			ChDir(GetFolderName(*BatchCompilationFileName))
			Dim As Integer Fn1 = FreeFile_
			Open *BatchCompilationFileName For Input As #Fn1
			Dim pBuff As WString Ptr
			Dim As Integer FileSize
			Dim As WStringList Lines
			FileSize = LOF(Fn1)
			WReAllocate(pBuff, FileSize)
			Do Until EOF(Fn1)
				LineInputWstr Fn1, pBuff, FileSize
				Lines.Add *pBuff
			Loop
			CloseFile_(Fn1)
			WDeAllocate(pBuff)
			Dim As Integer Fn2 = FreeFile_
			Open *BatchCompilationFileName For Output As #Fn2
			For i As Integer = 0 To Lines.Count - 1
				If StartsWith(Lines.Item(i), "set FBC=") Then
					Print #Fn2, "set FBC=" & *FbcExe
				ElseIf StartsWith(Lines.Item(i), "set MFF=") Then
					Print #Fn2, "set MFF=" & *MFFPathC
				ElseIf StartsWith(Lines.Item(i), "set NDK=") Then
					Print #Fn2, "set NDK=" & *Project->AndroidNDKLocation
				Else
					Print #Fn2, Lines.Item(i)
				End If
			Next i
			CloseFile_(Fn2)
		Else
			If CInt(Parameter = "Make") OrElse CInt(Parameter = "MakeClean") OrElse CInt(CInt(Parameter = "Run" OrElse Parameter = "RunWithDebug") AndAlso CInt(UseMakeOnStartWithCompile) AndAlso CInt(FileExists(GetFolderName(*MainFile) & "/makefile") OrElse FileExists(*ProjectPath & "/makefile"))) Then
				If FileExists(GetFolderName(*MainFile) & "/makefile") Then
					ChDir(GetFolderName(*MainFile))
				Else
					ChDir(*ProjectPath)
				End If
			Else
				ChDir(GetFolderName(*MainFile))
			End If
		End If
		'Edit and Continue (DebugEnc.bas): the command of fbc and its folder, to compile a module again
		If Parameter <> "Make" AndAlso Parameter <> "MakeClean" AndAlso Parameter <> "Check" Then
			WLet(EncFbcCommand, *PipeCommand)
			WLet(EncFbcFolder, CurDir)
		End If
		'Shell(*fbcCommand  + "> """ + *LogFileName + """" + " 2> """ + *LogFileName2 + """")
		'Open Pipe *fbcCommand  + "> """ + *LogFileName + """" + " 2> """ + *LogFileName2 + """" For Input As #Fn
		'Close #Fn
		'PipeCmd "", *PipeCommand & " > """ + *LogFileName + """" + " 2> """ + *LogFileName2 + """"
		
		Dim As Long nLen, nLen2
		Dim As Boolean Log2_, ERRGoRc
		Dim As Integer Result = -1
		Dim Buff As ZString * 2048 ' for V1.07 Line Input not working fine
		Dim As WString Ptr ErrLinePtr
		#if defined(__USE_GTK__) OrElse defined(__USE_COCOA__)
			WAdd(PipeCommand, " 2> """ + *LogFileName2 + """")
		#else
			'WLetEx PipeCommand, """" & *PipeCommand & " 2> """ + *LogFileName2 + """" & """", True
		#endif
		'If Parameter <> "Check" Then
		#ifndef __USE_COCOA__
			ThreadsEnter()
			ShowMessages(Str(Time) + ": " + IIf(Parameter = "MakeClean", ML("Clean"), ML("Compilation")) & ": " & *PipeCommand + WChr(13) + WChr(10))
			ThreadsLeave()
		#endif
		'End If
		Dim As Dictionary CompileCommands
		'Use > JNI: the gcc, as and ld of the NDK (their beginning) for each command of fbc, Gradle is the last command
		Dim As WStringList JNIToolPrefixes
		#ifdef __USE_COCOA__
			'fbc makes the C code of the program, then clang builds it with the host of AppKit or UIKit (mff/Cocoa/build.sh).
			'With -gen gas64 (a fast compilation on a Mac with Intel) fbc links the program itself with libmffCocoa.a
			'(mff/Cocoa/build-lib.sh).
			'The compiler is in <folder>/bin, the runtime of FreeBASIC in <folder>/lib/freebasic/darwin-*
			Dim As UString MainNoExt = *MainFileNameOnly
			Scope
				Var PosDot = InStrRev(MainNoExt, ".")
				If PosDot > 0 Then MainNoExt = Left(MainNoExt, PosDot - 1)
			End Scope
			Dim As UString PipeNoLog = *PipeCommand
			WAdd(PipeCommand, "")
			Dim As Long PosLog = InStrRev(*PipeCommand, " 2> ")
			Dim As UString LogPart = IIf(PosLog > 0, Mid(*PipeCommand, PosLog), "")
			If PosLog > 0 Then PipeNoLog = Left(*PipeCommand, PosLog - 1)
			'A program of the server for the iOS Simulator (WebCompile): UIKit and its runtime in lib/freebasic/iossim-<cpu> of the compiler
			Dim As Boolean ForIOS = InStr(PipeNoLog, "__USE_UIKIT__") > 0
			Dim As Boolean UseGas64 = InStr(PipeNoLog, " -gen gas64") > 0
			'The trailing space lets " -g " match an option at the end of the command too; compute it once
			Dim As UString PaddedOptions = PipeNoLog & " "
			Dim As Boolean HasDebugInfo = InStr(PaddedOptions, " -g ") > 0
			'Integrated IDE Debugger (Debug.bas, DebugMac.bi) reads .dbgdat and .dbgstr of gas64 (-g) or the DWARF of
			'-gen gcc in Program.dSYM (DebugDwarf.bas, made by mff/Cocoa/build.sh): the backend of the options is kept
			'(arm64: gas64 writes no code of arm64, the Integrated IDE Debugger reads the DWARF of -gen gcc)
			Dim As Boolean ForIDEDebugger
			#ifndef __FB_ARM__
				ForIDEDebugger = (Not ForIOS) AndAlso HasDebugInfo AndAlso _
					IIf(tbt32Bit->Checked, CurrentDebuggerType32, CurrentDebuggerType64) = IntegratedIDEDebugger
			#endif
			'gas64 of macOS writes no information for lldb (-g): the program for lldb is compiled with -gen gcc
			If UseGas64 AndAlso HasDebugInfo AndAlso Not ForIDEDebugger Then
				PipeNoLog = Replace(PipeNoLog, " -gen gas64", " -gen gcc")
				UseGas64 = False
				ShowMessages(Str(Time) & ": " & ML("Use Debugger") & ": -gen gas64 -> -gen gcc")
			End If
			'-e, -ex and -exx generate computed gotos, which clang does not accept in the C code of fbc
			If Not UseGas64 Then
				For iOpt As Integer = 0 To 2
					Dim As String ErrorOption = IIf(iOpt = 0, " -exx ", IIf(iOpt = 1, " -ex ", " -e "))
					PaddedOptions = PipeNoLog & " "
					If InStr(PaddedOptions, ErrorOption) > 0 Then
						PipeNoLog = RTrim(Replace(PaddedOptions, ErrorOption, " "))
						ShowMessages(Str(Time) & ": " & ML("Option") & " " & Trim(ErrorOption) & " " & ML("is not supported on macOS and was removed"))
					End If
				Next
			End If
			If (Not ForIOS) AndAlso InStr(PipeNoLog, "__USE_COCOA__") = 0 Then PipeNoLog &= " -d __USE_COCOA__"
			#ifdef __FB_ARM__
				If InStr(PipeNoLog, " -target ") = 0 Then PipeNoLog &= " -target darwin-aarch64"
			#else
				If InStr(PipeNoLog, " -target ") = 0 Then PipeNoLog &= " -target darwin-x86_64"
			#endif
			If UseGas64 AndAlso ForIOS Then
				'iOS: fbc writes the assembler of the program, the clang of the Simulator builds it (mff/UIKit/build.sh)
				If InStr(PipeNoLog, " -r ") = 0 Then PipeNoLog &= " -r"
			ElseIf UseGas64 Then
				If InStr(PipeNoLog, " -mt") = 0 Then PipeNoLog &= " -mt"
			Else
				If InStr(PipeNoLog, " -gen ") = 0 Then PipeNoLog &= " -gen gcc"
				If InStr(PipeNoLog, " -r ") = 0 Then PipeNoLog &= " -r"
			End If
			If InStr(PipeNoLog, " -m ") = 0 Then PipeNoLog &= " -m """ & MainNoExt & """"
			'MyFbFramework of the IDE: the compilation runs in the folder of the program
			PipeNoLog &= " -i """ & *MFFPathC & """"
			'The settings of the IDE can have the paths of Windows; \" would hide the end of a path from the shell
			PipeNoLog = Replace(PipeNoLog, "\", "/")
			WLet(PipeCommand, PipeNoLog & LogPart)
			ThreadsEnter()
			ShowMessages(Str(Time) + ": " + IIf(Parameter = "MakeClean", ML("Clean"), ML("Compilation")) & ": " & *PipeCommand + WChr(13) + WChr(10))
			ThreadsLeave()
			CompileCommands.Add "", *PipeCommand
			Dim As UString FbcRoot = *FbcExe
			Scope
				Var PosBin = InStrRev(FbcRoot, "/bin/")
				If PosBin > 0 Then FbcRoot = Mid(FbcRoot, 1, PosBin - 1)
			End Scope
			'The program is next to its main file (the compilation runs in that folder); of the Simulator: in its bundle
			'(the folder of the main file and not CurDir: the other threads of the IDE change the current folder)
			Dim As UString ExeBase = Replace(GetFolderName(*MainFile), "\", "/") & MainNoExt
			If InStr(ExeBase, "/") = 0 Then ExeBase = CurDir & "/" & MainNoExt
			WLet(ExeName, ExeBase & IIf(ForIOS, ".app/" & MainNoExt, ""))
			Dim As UString BuildScript = Replace(*MFFPathC, "\", "/") & IIf(ForIOS, "/mff/UIKit/build.sh", "/mff/Cocoa/build.sh")
			'With -g (Use Debugger) the program keeps the information for lldb in Program.dSYM (DebugLLDB.bas)
			Dim As String BuildDebug = IIf((Not ForIOS) AndAlso InStr(PipeNoLog & " ", " -g ") > 0, "MFF_DEBUG=1 ", "")
			'The runtime of FreeBASIC for the Simulator (mff/UIKit/build-rtlib.sh) is in lib/freebasic/iossim-<cpu> of the
			'compiler, next to darwin-<cpu> of macOS
			If Parameter <> "Check" AndAlso (ForIOS OrElse Not UseGas64) Then CompileCommands.Add "linking :      ", BuildDebug & "sh """ & BuildScript & """ """ & ExeBase & IIf(UseGas64, ".asm", ".c") & """ """ & ExeBase & """ """ & FbcRoot & """"
		#else
		If UseWasm Then
			Dim FbcFolder As UString = GetFolderName(*FbcExe)
			Var Pos1 = InStrRev(*MainFileNameOnly, ".")
			If Pos1 > 0 Then
				*MainFileNameOnly = Left(*MainFileNameOnly, Pos1 - 1)
			End If
			'fbc64_js.exe is fbc built with a 32-bit WString for the js target, matching wchar_t of emscripten and libfb
			If FileExists(FbcFolder & "fbc64_js.exe") Then
				WLet(PipeCommand, Replace(*PipeCommand, """" & *FbcExe & """", """" & FbcFolder & "fbc64_js.exe"""))
			End If
			'Without -m the module-level code becomes a C constructor that runs before the constructors of shared objects
			If InStr(*PipeCommand, " -m ") = 0 Then WAdd(PipeCommand, " -m """ & *MainFileNameOnly & """")
			'-e, -ex and -exx generate computed gotos (goto *label), which WebAssembly does not support
			For iOpt As Integer = 0 To 2
				Dim As String ErrorOption = IIf(iOpt = 0, " -exx ", IIf(iOpt = 1, " -ex ", " -e "))
				If InStr(*PipeCommand & " ", ErrorOption) > 0 Then
					WLet(PipeCommand, RTrim(Replace(*PipeCommand & " ", ErrorOption, " ")))
					ShowMessages(Str(Time) & ": " & ML("Option") & " " & Trim(ErrorOption) & " " & ML("is not supported for WebAssembly and was ignored"))
				End If
			Next
			CompileCommands.Add "", *PipeCommand
			'-O1: at -O0 a big procedure (Chart.Draw) has more locals than WebAssembly allows ("local count too large")
			'The unused warnings like -gen gcc/clang (Advanced Options of the project, off by default); the warnings of clang
			'about the C that fbc generates (its declarations of malloc, memcpy..., va_start, abs of an unsigned) are always off
			'(If and not IIf: a chain of IIf of string literals gave "-Wno-unused-label????????????")
			Dim As String WarningOptions
			If Project = 0 OrElse Not Project->ShowUnusedLabelWarnings Then WarningOptions &= " -Wno-unused-label"
			If Project = 0 OrElse Not Project->ShowUnusedFunctionWarnings Then WarningOptions &= " -Wno-unused-function"
			If Project = 0 OrElse Not Project->ShowUnusedVariableWarnings Then WarningOptions &= " -Wno-unused-variable"
			If Project = 0 OrElse Not Project->ShowUnusedButSetVariableWarnings Then WarningOptions &= " -Wno-unused-but-set-variable"
			If Project = 0 OrElse Not Project->ShowMainWarnings Then WarningOptions &= " -Wno-main"
			WarningOptions &= " -Wno-incompatible-library-redeclaration -Wno-varargs -Wno-absolute-value"
			CompileCommands.Add "compiling C :  ", GetFullPath("emcc") & " -c -O1 -nostdlib -nostdinc -Wall" & WarningOptions & " -Wno-warn-absolute-paths -Werror-implicit-function-declaration -fno-strict-aliasing -fno-math-errno -fwrapv -fno-exceptions -fno-asynchronous-unwind-tables -funwind-tables -Wno-format """ & *MainFileNameOnly & ".c"" -o """ & *MainFileNameOnly & ".o"""
			'CompileCommands.Add "linking :      ", GetFullPath("emcc") & " -o """ & *MainFileNameOnly & ".html"" -O0 -Wno-warn-absolute-paths -s CASE_INSENSITIVE_FS=1 -s TOTAL_MEMORY=67108864 -s ALLOW_MEMORY_GROWTH=1 -s RETAIN_COMPILER_SETTINGS=1 --shell-file """ & FbcFolder & "lib\js-asmjs\fb_shell.html"" --post-js """ & FbcFolder & "lib\js-asmjs\fb_rtlib.js"" --post-js """ & FbcFolder & "lib\js-asmjs\termlib_min.js"" -L""" & FbcFolder & "lib\js-asmjs"" -L""."" """ & *MainFileNameOnly & ".o"" -lfb -lfb  -s ASYNCIFY=1 -s ERROR_ON_UNDEFINED_SYMBOLS=0 -s WASM=1 -s EXPORTED_FUNCTIONS=""['_ONLOAD']"" --post-js " & *MFFPathC & "\mff\Web\mff.js"
			'The options of -Wl (comma separated, like for ld) go to emcc: fbc does not link with -r
			Dim As UString LinkOptions, AllOptions = " " & *FirstLine & " " & CompileLine & " "
			Dim As Long PosWl = InStr(AllOptions, " -Wl ")
			Do While PosWl > 0
				Dim As Long PosStart = PosWl + 5, PosEnd
				If Mid(AllOptions, PosStart, 1) = """" Then
					PosStart += 1
					PosEnd = InStr(PosStart, AllOptions, """")
				Else
					PosEnd = InStr(PosStart, AllOptions, " ")
				End If
				If PosEnd = 0 Then PosEnd = Len(AllOptions) + 1
				LinkOptions &= " " & Replace(Mid(AllOptions, PosStart, PosEnd - PosStart), ",", " ")
				PosWl = InStr(PosEnd, AllOptions, " -Wl ")
			Loop
			'The page is the output of -x (GetExeFileName), next to it emcc puts the .js, .wasm and .data files
			Dim As UString HtmlFile = IIf(*ExeName <> "", *ExeName, *MainFileNameOnly & ".html")
			'The .rc files next to the main file are in the files of the page, in the folder of the main file relative to the
			'page (src/ of the IDE): Form.Icon finds its ICON there, its file is relative to the page (FindIconFile)
			Dim As UString MainFolder = Replace(GetFolderName(*MainFile), "\", "/")
			Dim As UString PageFolder = Replace(GetFolderName(GetFullPath(HtmlFile, *MainFile)), "\", "/")
			Dim As UString RcFolder = "/"
			If PageFolder <> "" AndAlso StartsWith(LCase(MainFolder), LCase(PageFolder)) Then RcFolder = "/" & Mid(MainFolder, Len(PageFolder) + 1)
			Dim As String RcFile = Dir(GetFolderName(*MainFile) & "*.rc")
			Do While RcFile <> ""
				LinkOptions &= " --preload-file """ & GetFolderName(*MainFile) & RcFile & "@" & RcFolder & RcFile & """"
				RcFile = Dir()
			Loop
			Dim As String EXPORTED_FUNCTIONS = "'_main', '_ONSTART', '_ONLOAD', '_ONCHANGE', '_ONCLICK', '_ONCLOSE', '_ONDBLCLICK', '_ONGOTFOCUS', '_ONLOSTFOCUS', '_ONKEYDOWN', '_ONKEYPRESS', '_ONKEYUP', '_ONMOUSEENTER', '_ONMOUSEDOWN', '_ONMOUSEMOVE', '_ONMOUSEUP', '_ONMOUSELEAVE', '_ONMOUSEWHEEL', '_ONUNLOAD', '_ONTIMER', '_ONPAINT', '_ONRESIZE', '_ONMAINMENU', '_ONSHORTCUT', '_ONSHORTCUTCLICK', '_ONDIALOGKEY', '_ONMOUSEHOVER', '_ONCONTEXTMENU', '_ONCONTEXTMENUPOPUP', '_ONCAPTIONBUTTON'"
			'For i As Integer = 0 To Globals.Functions.Count - 1
			'
			'Next
			'-O2: binaryen optimizes the code after ASYNCIFY. With -O0 the instrumented functions are so big that the browser
			'(V8, the optimizing compiler of a hot function) takes gigabytes of memory and the page crashes
			CompileCommands.Add "linking :      ", GetFullPath("emcc") & " -o """ & HtmlFile & """ -O2 -Wno-warn-absolute-paths" & LinkOptions & " -s CASE_INSENSITIVE_FS=1 -s TOTAL_MEMORY=67108864 -s ALLOW_MEMORY_GROWTH=1 -s DEFAULT_LIBRARY_FUNCS_TO_INCLUDE=$stringToNewUTF8 -s RETAIN_COMPILER_SETTINGS=1 --shell-file """ & *MFFPathC & "\mff\Web\mff.html"" --post-js """ & FbcFolder & "lib\js-asmjs\fb_rtlib.js"" --post-js """ & FbcFolder & "lib\js-asmjs\termlib_min.js"" -L""" & FbcFolder & "lib\js-asmjs"" -L""."" """ & *MainFileNameOnly & ".o"" -lfb -lfb  -s ASYNCIFY=1 -s ASYNCIFY_STACK_SIZE=1048576 -s STACK_SIZE=8388608 -s ERROR_ON_UNDEFINED_SYMBOLS=0 -s WASM=1 -s EXPORTED_FUNCTIONS=""[" & EXPORTED_FUNCTIONS & "]"" --js-library """ & *MFFPathC & "\mff\Web\mff_lib.js"" --post-js """ & *MFFPathC & "\mff\Web\mff.js"""
		ElseIf UseJNI Then
			'The ABIs are abiFilters of app/build.gradle (else the folders of app/src/main/jniLibs), the API level of the
			'sysroot is minSdkVersion (or the nearest lower one of the NDK)
			Dim As WStringList Abis
			Dim As Integer MinSdk = 21
			Dim As Integer Fn = FreeFile_
			If Open(AndroidFolder & "/app/build.gradle" For Input As #Fn) = 0 Then
				Dim As String GradleLine
				Do Until EOF(Fn)
					Line Input #Fn, GradleLine
					GradleLine = Trim(GradleLine, Any !"\t ")
					If StartsWith(GradleLine, "minSdkVersion ") Then
						MinSdk = Val(Mid(GradleLine, 15))
					ElseIf StartsWith(GradleLine, "abiFilters ") Then
						Dim As Integer PosQ1 = InStr(GradleLine, "'"), PosQ2
						If PosQ1 = 0 Then GradleLine = Replace(GradleLine, """", "'"): PosQ1 = InStr(GradleLine, "'")
						Do While PosQ1 > 0
							PosQ2 = InStr(PosQ1 + 1, GradleLine, "'")
							If PosQ2 = 0 Then Exit Do
							Abis.Add Mid(GradleLine, PosQ1 + 1, PosQ2 - PosQ1 - 1)
							PosQ1 = InStr(PosQ2 + 1, GradleLine, "'")
						Loop
					End If
				Loop
				CloseFile_(Fn)
			End If
			If Abis.Count = 0 Then
				Dim As String AbiFolder = Dir(AndroidFolder & "/app/src/main/jniLibs/*", fbDirectory)
				Do While AbiFolder <> ""
					If AbiFolder <> "." AndAlso AbiFolder <> ".." Then Abis.Add AbiFolder
					AbiFolder = Dir()
				Loop
			End If
			If Abis.Count = 0 Then Abis.Add "arm64-v8a": Abis.Add "x86"
			'Start With Compile: only the ABI of the connected device (the first one of its list which the project has),
			'like Run of Android Studio. Without a device all the ABIs are compiled
			If Parameter = "Run" OrElse Parameter = "RunWithDebug" Then
				Dim As String DeviceAbis = GetAndroidDeviceAbis(AndroidFolder), DeviceAbi
				Dim As Integer PosComma
				Do While DeviceAbis <> ""
					PosComma = InStr(DeviceAbis, ",")
					If PosComma = 0 Then PosComma = Len(DeviceAbis) + 1
					DeviceAbi = Left(DeviceAbis, PosComma - 1)
					DeviceAbis = Mid(DeviceAbis, PosComma + 1)
					If Abis.IndexOf(DeviceAbi, True) > -1 Then
						Abis.Clear
						Abis.Add DeviceAbi
						ThreadsEnter()
						ShowMessages(Str(Time) & ": " & ML("The ABI of the device") & ": " & DeviceAbi)
						ThreadsLeave()
						Exit Do
					End If
				Loop
			End If
			Dim As UString NDKDir = GetPropertiesValue(AndroidFolder & "/local.properties", "ndk.dir")
			If NDKDir = "" AndAlso Project <> 0 Then NDKDir = *Project->AndroidNDKLocation
			Dim As UString FbcFolder = GetFolderName(*FbcExe), JNIError
			#ifdef __FB_WIN32__
				Dim As String ToolExt = ".exe"
			#else
				Dim As String ToolExt = ""
			#endif
			'gas64 is only for x86_64 and not on Android
			Dim As UString JNICommand = Replace(Replace(*PipeCommand & " ", " -gen gas64 ", " "), " -gen gas ", " ")
			'The constructors of the shared objects run before the main code of the library without it
			If FileExists(AndroidFolder & "/fbinitorder.h") Then JNICommand &= " -Wc -include,""" & AndroidFolder & "/fbinitorder.h"""
			If NDKDir = "" Then JNIError = ML("ndk.dir not specified in file local.properties!") & " (" & AndroidFolder & "/local.properties)"
			For i As Integer = 0 To Abis.Count - 1
				If JNIError <> "" Then Exit For
				Dim As String Abi = Abis.Item(i), Triple, Arch, ToolChain, FbcTarget
				'The libraries of the sysroot (x86_64 has the 32-bit ones in usr/lib)
				Dim As String SysRootLib = "/usr/lib"
				Select Case Abi
				Case "x86": Triple = "i686-linux-android": Arch = "x86": ToolChain = "x86-4.9": FbcTarget = "android-x86"
				Case "x86_64": Triple = "x86_64-linux-android": Arch = "x86_64": ToolChain = "x86_64-4.9": FbcTarget = "android-x86_64": SysRootLib = "/usr/lib64"
				Case "arm64-v8a": Triple = "aarch64-linux-android": Arch = "arm64": ToolChain = "aarch64-linux-android-4.9": FbcTarget = "android-aarch64"
				Case "armeabi-v7a", "armeabi": Triple = "arm-linux-androideabi": Arch = "arm": ToolChain = "arm-linux-androideabi-4.9": FbcTarget = "android-arm"
				Case "mips", "mips64"
					JNIError = ML("FreeBASIC has no MIPS target") & ": " & Abi
					Exit For
				Case Else
					JNIError = ML("Unknown ABI") & ": " & Abi
					Exit For
				End Select
				'lib/<target> of a standalone compiler, lib/freebasic/<target> next to bin of the other ones
				If Dir(FbcFolder & "lib/freebasic/" & FbcTarget, fbDirectory) = "" AndAlso Dir(FbcFolder & "lib/" & FbcTarget, fbDirectory) = "" AndAlso Dir(GetFolderName(FbcFolder) & "lib/freebasic/" & FbcTarget, fbDirectory) = "" Then
					JNIError = ML("The compiler has no library for") & " " & FbcTarget & ": " & *FbcExe
					Exit For
				End If
				'The gcc toolchain of the NDK (r12b, up to r17)
				Dim As String ToolBin = NDKDir & "/toolchains/" & ToolChain & "/prebuilt/"
				Dim As String HostFolder = Dir(ToolBin & "*", fbDirectory)
				Do While HostFolder = "." OrElse HostFolder = ".."
					HostFolder = Dir()
				Loop
				ToolBin &= HostFolder & "/bin/" & Triple & "-"
				If HostFolder = "" OrElse Not FileExists(ToolBin & "gcc" & ToolExt) Then
					JNIError = ML("File not found") & ": " & ToolBin & "gcc" & ToolExt
					Exit For
				End If
				'64-bit ABIs are from API 21
				Dim As Integer Api = IIf(MinSdk < 21 AndAlso (Arch = "arm64" OrElse Arch = "x86_64"), 21, MinSdk)
				Do While Api > 9 AndAlso Dir(NDKDir & "/platforms/android-" & Api & "/arch-" & Arch, fbDirectory) = ""
					Api -= 1
				Loop
				Dim As String SysRoot = NDKDir & "/platforms/android-" & Api & "/arch-" & Arch
				JNIToolPrefixes.Add ToolBin
				'The linker does not make the folder of the library (a new project of the Android IDE has no jniLibs)
				EnsureFolderExists GetOSPath(AndroidFolder & "/app/src/main/jniLibs/" & Abi)
				If WebCompileAndroidConsole Then
					'Web IDE server, a console program of the Android IDE: an executable (PIE, the only one Android runs) with
					'the name of a library, so that it is in the folder of the native libraries of the console (ConsoleHost)
					CompileCommands.Add Abi & ":  ", JNICommand & " """ & AndroidFolder & "/console.bas"" -x """ & AndroidFolder & "/app/src/main/jniLibs/" & Abi & "/libconsole-app.so"" -target " & Triple & " -sysroot """ & SysRoot & """ -p """ & SysRoot & SysRootLib & """ -Wc -fPIE -Wl -pie"
				Else
					CompileCommands.Add Abi & ":  ", JNICommand & " -dll -x """ & AndroidFolder & "/app/src/main/jniLibs/" & Abi & "/libmff-app.so"" -target " & Triple & " -sysroot """ & SysRoot & """ -p """ & SysRoot & SysRootLib & """"
				End If
			Next
			If JNIError <> "" Then
				ThreadsEnter()
				ShowMessages(Str(Time) & ": " & JNIError)
				ThreadsLeave()
				CompileResult = 0
				Continue For
			End If
			#ifdef __FB_WIN32__
				Dim As String GradlewFile = "gradlew.bat"
			#else
				Dim As String GradlewFile = "./gradlew"
			#endif
			Dim As String GradleTask = "assembleDebug"
			If Parameter = "Bundle" Then
				GradleTask = "bundleRelease"
			ElseIf Parameter = "APK" Then
				GradleTask = "assembleRelease"
			End If
			CompileCommands.Add "Gradle:  ", GradlewFile & " " & GradleTask
		ElseIf NativeKind <> NativeNone AndAlso Parameter <> "Check" Then
			'The native subsystem: fbc -c, then ld of the compiler (GetNativeLinkCommand)
			Dim As UString NativeError
			Dim As UString LinkCommand = GetNativeLinkCommand(*FbcExe, *CompileWith & " " & CompileLine, Bit32, NativeKind, *ExeName, NativeObjectFiles, NativeError)
			If LinkCommand = "" Then
				ThreadsEnter()
				ShowMessages(Str(Time) & ": " & NativeError)
				ThreadsLeave()
				CompileResult = 0
				Continue For
			End If
			CompileCommands.Add "", *PipeCommand
			CompileCommands.Add "linking :      ", LinkCommand
		Else
			CompileCommands.Add "", *PipeCommand
		End If
		#endif
		Dim As UShort bFlagErr
		Dim As Double CompileElapsedTime = Timer
		'Success is decided by the exit code of the compiler/build tools on every platform (fbc returns 0 on
		'success and 1 on error). BatchExitCode is the code of the command currently running, valid only when
		'BatchExitCodeKnown is True: a code of Windows such as &hC0000005 (crash) or &hFFFFFFFF is negative as Long,
		'so every code other than 0 is a failure. CompileFailed collects a failure of any command, HaveExitCode
		'says whether a code was obtained at all.
		Dim As Long BatchExitCode
		Dim As Boolean BatchExitCodeKnown
		Dim As Boolean CompileFailed = False
		Dim As Boolean HaveExitCode = False
		'First words of the fbc output lines which are information (version, target, backend, actions of the
		'build), not problems. Lower case already: no need to convert it again for every output line.
		Const InfoLineKeys As String = "@freebasic compiler@copyright@standalone@target@backend@compiling@compiling rc@compiling rc failed@compiling c@assembling@linking@obj@creating@restarting@creating import library@archiving@"
		Dim As String OldJavaHome = Environ("JAVA_HOME")
		'End stops the compilation while it runs (Case "End" of VisualFBEditor.bas)
		ThreadsEnter()
		Dim As Boolean bOldEndEnabled = tbtEnd->Enabled
		tbtEnd->Enabled = True
		mnuEnd->Enabled = True
		ThreadsLeave()
		CompileStopped = False
		CompileRunning = True
		For cc As Integer = 0 To CompileCommands.Count - 1
			If CompileStopped Then Exit For
			'The code of the previous command is not the code of this one
			BatchExitCode = 0
			BatchExitCodeKnown = False
			WLet(PipeCommand, CompileCommands.Item(cc)->Text)
			If UseJNI Then
				#ifdef __FB_WIN32__
					Dim As String ToolExt = ".exe"
				#else
					Dim As String ToolExt = ""
				#endif
				If cc < JNIToolPrefixes.Count Then
					'fbc takes the tools of the target from these variables, the process of fbc gets them
					SetEnvVar "GCC=" & JNIToolPrefixes.Item(cc) & "gcc" & ToolExt
					SetEnvVar "AS=" & JNIToolPrefixes.Item(cc) & "as" & ToolExt
					SetEnvVar "LD=" & JNIToolPrefixes.Item(cc) & "ld" & ToolExt
				Else
					'gradlew runs in the folder of the Android project, with the JDK of org.gradle.java.home
					SetEnvVar "GCC=": SetEnvVar "AS=": SetEnvVar "LD="
					ChDir(AndroidFolder)
					If OldJavaHome = "" Then
						Dim As UString JavaHome = GetPropertiesValue(AndroidFolder & "/gradle.properties", "org.gradle.java.home")
						If JavaHome = "" AndAlso Project <> 0 Then JavaHome = *Project->JDKLocation
						If JavaHome <> "" Then SetEnvVar "JAVA_HOME=" & JavaHome
					End If
				End If
			End If
			If cc > 0 OrElse UseJNI Then
				If UseWasm AndAlso CBool(cc = 1) Then
					'Var Fn = FreeFile_
					'If Open(*MainFileNameOnly & ".c" For Input As #Fn) = 0 Then
					'	Dim As String Buffer
					'	Dim As WStringList Lines
					'	Lines.Add "typedef void fn(void); fn *volatile fp;"
					'	Do Until EOF(Fn)
					'		Line Input #Fn, Buffer
					'		If StartsWith(Trim(Buffer, Any !"\t "), "goto *") Then
					'			Var n = Len(Buffer) - Len(Trim(Buffer, Any !"\t "))
					'			Lines.Add Left(Buffer, n) & "fp = (fn*)" & Mid(Buffer, n + 7) & " fp();"
					'		'ElseIf InStr(Buffer, " goto ") > 0 Then
					'		'	Lines.Add Buffer
					'		'ElseIf InStr(Buffer, "goto ") > 0 Then
					'		'	Lines.Add Buffer
					'		Else
					'			Lines.Add Buffer
					'		End If
					'	Loop
					'	Close #Fn
					'	Fn = FreeFile_
					'	Open *MainFileNameOnly & ".c" For Output As #Fn
					'	For ii As Integer = 0 To Lines.Count - 1
					'		Print #Fn, Lines.Item(ii)
					'	Next
					'	Close #Fn
					'End If
					'WebAssembly has no common symbols (Common Shared): clang stops with them. The program is one C file,
					'so the variables are ordinary definitions without the attribute
					Dim As Integer FnC = FreeFile_
					If Open(*MainFileNameOnly & ".c" For Binary Access Read As #FnC) = 0 Then
						Dim As String CSource = Space(LOF(FnC)), CResult
						If Len(CSource) Then Get #FnC, , CSource
						CloseFile_(FnC)
						Const CommonAttribute = " __attribute__((common))"
						Dim As Integer PosStart = 1, PosFound = InStr(CSource, CommonAttribute)
						If PosFound > 0 Then
							Do While PosFound > 0
								CResult &= Mid(CSource, PosStart, PosFound - PosStart)
								PosStart = PosFound + Len(CommonAttribute)
								PosFound = InStr(PosStart, CSource, CommonAttribute)
							Loop
							CResult &= Mid(CSource, PosStart)
							'Binary writing does not shorten a file: the old one is deleted first
							Kill *MainFileNameOnly & ".c"
							FnC = FreeFile_
							If Open(*MainFileNameOnly & ".c" For Binary Access Write As #FnC) = 0 Then
								Put #FnC, , CResult
								CloseFile_(FnC)
							End If
						End If
					End If
				End If
				ThreadsEnter()
				ShowMessages(Str(Time) + ": " + CompileCommands.Item(cc)->Key & *PipeCommand)
				ThreadsLeave()
			End If
			Dim As WString * 2048 TmpStr
			#if defined(__USE_GTK__) OrElse defined(__USE_COCOA__)
				Dim As Integer Fn = FreeFile_
				#if defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__) AndAlso Not defined(__USE_COCOA__)
					'The command runs in its own process group (setsid) whose id it writes first: End terminates the
					'group with all the processes of the command (fbc -> gcc, emcc -> python -> clang). The last line
					'reports the exit code, so success does not depend on the existence of the output file.
					Dim As UString Script = "echo __VFBE_PID__$$; " & *PipeCommand & "; echo __VFBE_EXITCODE__$?"
					WLet(PipeCommand, "if command -v setsid >/dev/null; then exec setsid sh -c '" & Replace(Script, "'", "'\''") & "'; else " & Script & "; fi")
				#endif
				#ifdef __USE_COCOA__
					'The messages of clang and of the linker (mff/Cocoa/build.sh) are the last lines of the Output
					WAdd(PipeCommand, " 2>&1")
					'The command runs in its own process group (set -m) whose id it writes first: End terminates the group with
					'all the processes of the command (fbc -> clang -> ld); the notes of the jobs of the shell go to /dev/null
					WLet(PipeCommand, "exec 2>/dev/null; set -m; (" & *PipeCommand & ") & echo __VFBE_PID__$!; wait $!")
					'popen and fgets of the C library: EOF and Line Input of FreeBASIC keep the lock of all the files of the program
					'while they wait for the output, the main thread (FindResourceFile of a toolbar) and the other threads would wait
					'for the end of the compilation
					Dim As FILE Ptr PipeFile = popen(ToUtf8(*PipeCommand), "r")
					If PipeFile <> 0 Then
						While fgets(@Buff, SizeOf(Buff), PipeFile) <> 0
							Buff = RTrim(Buff, Any !"\r\n")
				#else
				If Open Pipe(*PipeCommand For Input As #Fn) = 0 Then
					While Not EOF(Fn)
						Line Input #Fn, Buff
				#endif
						#if (defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__)) OrElse defined(__USE_COCOA__)
							'Lines starting with __VFBE_ are internal markers of this function, never compiler output
							If StartsWith(Buff, "__VFBE_PID__") Then
								CompilePid = Val(Mid(Buff, Len("__VFBE_PID__") + 1))
								'End was pressed before the group was known
								If CompileStopped AndAlso CompilePid > 0 Then kill_(-CompilePid, 15)
								Continue While
							End If
							#if defined(__FB_LINUX__) AndAlso Not defined(__USE_COCOA__)
								If StartsWith(Buff, "__VFBE_EXITCODE__") Then
									BatchExitCode = Val(Mid(Buff, Len("__VFBE_EXITCODE__") + 1))
									BatchExitCodeKnown = True
									Continue While
								End If
						#endif
						#endif
						If Len(Trim(Buff)) <= 1 OrElse StartsWith(Trim(Buff), "|") Then Continue While
						Dim As Integer nPos = InStr(Buff, ":")
						If nPos < 1 Then nPos = InStr(Buff, " ")
						If StartsWith(LCase(Trim(Buff)), "freebasic compiler") Then
							'"FreeBASIC Compiler - Version ...": no ":" in the line, its first word only was not in InfoLineKeys and the
							'line was a problem. It is the information of the compiler (in Output only, as on Windows)
							TmpStr = "FreeBASIC Compiler"
							nPos = InStr(LCase(Buff), "freebasic compiler") + Len(TmpStr)
						ElseIf nPos < 1 Then
							nPos = Len(Buff) + 1
							TmpStr = Trim(Buff)
						Else
							TmpStr = Trim(Left(Buff, nPos - 1))
						End If
						Dim As Boolean bErrorInfo = InStr(InfoLineKeys, "@" & LCase(TmpStr) & "@") OrElse InStr(LCase(Buff), "ld.exe") > 0
						If Not bErrorInfo Then
							ThreadsEnter()
							ShowMessages(Buff, False)
							ThreadsLeave()
							ErrLinePtr = FromUtf8(Buff)
							If ErrLinePtr <> 0 Then
								bFlagErr = SplitError(*ErrLinePtr, ErrFileName, ErrTitle, iLine)
								If iLine > 0 OrElse InStr(LCase(*ErrTitle), "runtime error") > 0 Then
									If bFlagErr = 2 Then
										NumberErr += 1
									ElseIf bFlagErr = 1 Then
										NumberWarning += 1
									Else
										NumberInfo += 1
									End If
								End If
								_Deallocate(ErrLinePtr)
							End If
							If 	bFlagErr >= 0 Then
								ThreadsEnter()
								If *ErrFileName <> "" AndAlso InStr(*ErrFileName, "/") = 0 AndAlso InStr(*ErrFileName, "\") = 0 Then WLetEx(ErrFileName, GetFolderName(*MainFile) & *ErrFileName)
								AddProblem *ErrTitle, IIf(bFlagErr = 1, "Warning", IIf(bFlagErr = 2, "Error", "Info")), WStr(iLine), *ErrFileName
								'ShowMessages(Buff, False)
								ThreadsLeave()
							End If
						Else
							ThreadsEnter()
							ShowMessages Str(Time) & ": " & ML(TmpStr) & " " & Trim(Mid(Buff, nPos))
							ThreadsLeave()
						End If
					Wend
					#ifdef __USE_COCOA__
						'pclose returns the wait status; a non-zero exit code or a signal means failure
						Dim As Long PipeStatus = pclose(PipeFile)
						If PipeStatus <> -1 Then
							BatchExitCode = IIf((PipeStatus And &h7F) = 0, (PipeStatus Shr 8) And &hFF, 1)
							BatchExitCodeKnown = True
						End If
					#endif
				End If
				CloseFile_(Fn)
				CompilePid = 0
			#else
				Dim As Integer BufferSize = 2048
				Dim si As STARTUPINFO
				Dim pi As PROCESS_INFORMATION
				Dim sa As SECURITY_ATTRIBUTES
				Dim hReadPipe As HANDLE
				Dim hWritePipe As HANDLE
				Dim sBuffer As ZString * 4096
				Dim sOutput As String  'dynamic: a line longer than a fixed buffer must not be truncated
				Dim bytesRead As DWORD
				Dim result_ As Integer
				Dim As Boolean PipeEnd 'one extra pass flushes the last line which has no trailing newline
				
				sa.nLength = SizeOf(SECURITY_ATTRIBUTES)
				sa.lpSecurityDescriptor = NULL
				sa.bInheritHandle = True
				
				If CreatePipe(@hReadPipe, @hWritePipe, @sa, ByVal 0) = 0 Then
					ShowMessages(ML("Error: Couldn't Create Pipe"), False)
					CompileResult = 0
					Continue For
				End If
				
				'Only the write end goes to the child. With the read end as its stdin, a child that reads stdin
				'(emcc.exe -> python) takes its own output from the pipe and the compilation never finishes.
				SetHandleInformation(hReadPipe, HANDLE_FLAG_INHERIT, 0)
				Dim As HANDLE hNulInput = CreateFile("NUL", GENERIC_READ, FILE_SHARE_READ Or FILE_SHARE_WRITE, @sa, OPEN_EXISTING, 0, NULL)
				
				si.cb = Len(STARTUPINFO)
				si.dwFlags = STARTF_USESTDHANDLES Or STARTF_USESHOWWINDOW
				si.hStdOutput = hWritePipe
				si.hStdError = hWritePipe
				si.hStdInput  = hNulInput
				si.wShowWindow = 0
				
				'The process starts suspended to be in the job before it starts its own processes (emcc -> python ->
				'clang, fbc -> gcc): End terminates them all with the job
				If CreateProcess(PipeApplicationName, PipeCommand, @sa, @sa, 1, NORMAL_PRIORITY_CLASS Or CREATE_NEW_CONSOLE Or CREATE_SUSPENDED, ByVal 0, ByVal 0, @si, @pi) = 0 Then
					ShowMessages(ML("Error: Couldn't Create Process") & ": " & GetErrorString(GetLastError), False)
					If hNulInput <> INVALID_HANDLE_VALUE Then CloseHandle hNulInput
					CloseHandle hWritePipe
					CloseHandle hReadPipe
					CompileResult = 0
					Continue For
				End If
				
				If hNulInput <> INVALID_HANDLE_VALUE Then CloseHandle hNulInput
				CloseHandle hWritePipe
				Dim As HANDLE hJob = CreateJobObject(NULL, NULL)
				If hJob <> NULL AndAlso AssignProcessToJobObject(hJob, pi.hProcess) = 0 Then CloseHandle hJob: hJob = NULL
				CompileJob = hJob
				ResumeThread(pi.hThread)
				'End was pressed before the job was there
				If CompileStopped AndAlso hJob <> NULL Then TerminateJobObject(hJob, 1)
				Dim As Integer Pos1, PosFirstErr, FirstErrFlag
				PipeEnd = False
				Do
					result_ = ReadFile(hReadPipe, @sBuffer, BufferSize, @bytesRead, ByVal 0)
					sBuffer = Left(sBuffer, bytesRead)
					If CBool(FirstErrFlag < 2) AndAlso CBool(InStr(sBuffer, "compiling:")) Then sBuffer += Chr(10) : FirstErrFlag += 1
					If result_ = 0 Then PipeEnd = True 'the pipe is exhausted: the pending text is the last line
					Pos1 = InStrRev(sBuffer, Chr(10))
					If Pos1 > 0 OrElse PipeEnd Then
						'At the end of the pipe there is no newline: process the pending text as the last line
						If Not PipeEnd Then sOutput += Left(sBuffer, Pos1 - 1)
						Dim res() As WString Ptr
						If CBool(InStr(sOutput, "GoRC.exe' terminated with exit code") > 0) OrElse CBool(InStr(sOutput, "of Resource Script ") > 0) Then
							sOutput = Replace(sOutput, Chr(13, 10), " ")
							ERRGoRc = True
						End If
						Dim As WString Ptr ErrLinePtr = FromUtf8(StrPtr(sOutput))
						If ErrLinePtr <> 0 Then
							Split *ErrLinePtr, Chr(10), res()
						For i As Integer = 0 To UBound(res) 'Copyright
							*res(i) = Trim(*res(i), Any !"\t\n\r ")
							If Len(*res(i)) < 10 OrElse StartsWith(Trim(*res(i)), "|") Then Continue For
							Dim As Integer nPos = InStr(*res(i), ":")
							If nPos < 1 Then nPos = InStr(*res(i), " ")
							If nPos < 1 Then
								nPos = Len(*res(i)) + 1
								TmpStr = Trim(*res(i))
							Else
								TmpStr = Trim(Left(*res(i), nPos - 1))
							End If
								Dim As Boolean bErrorInfo = InStr(InfoLineKeys, "@" & LCase(TmpStr) & "@") OrElse InStr(LCase(*res(i)), "ld.exe") > 0
							If Not bErrorInfo Then
								bFlagErr = SplitError(*res(i), ErrFileName, ErrTitle, iLine)
								If iLine > 0 OrElse InStr(LCase(*ErrTitle), "runtime error") > 0 Then
									If bFlagErr = 2 Then
										NumberErr += 1
									ElseIf bFlagErr = 1 Then
										NumberWarning += 1
									Else
										NumberInfo += 1
									End If
									
								End If
								If bFlagErr >= 0 AndAlso *ErrFileName <> "" AndAlso iLine> 0 Then
									If InStr(*ErrFileName, "/") = 0 AndAlso InStr(*ErrFileName, "\") = 0 Then WLetEx(ErrFileName, GetFolderName(*MainFile) & *ErrFileName)
									AddProblem *ErrTitle, IIf(bFlagErr = 1, "Warning", IIf(bFlagErr = 2, "Error", "Info")), WStr(iLine), *ErrFileName
									FirstErrFlag += 1
									ShowMessages(*res(i), False)
								Else
									ShowMessages(Str(Time) & ": " & *res(i), False)
								End If
							Else
								If StartsWith(TmpStr, "FreeBASIC") Then
									nPos = Len(*res(i)) + 1
									TmpStr = Replace(Replace(*res(i), "FreeBASIC Compiler", ML("FreeBASIC Compiler")), "Version", ML("Version"))
									Var Pos1 = InStr(TmpStr, "built for ")
									If Pos1 > 0 Then
										TmpStr = Left(TmpStr, Pos1 - 1) & MS("built for $1", Mid(TmpStr, Pos1 + 10))
									End If
								ElseIf StartsWith(TmpStr, "Copyright") Then
									nPos = Len(*res(i)) + 1
									TmpStr = Replace(Replace(*res(i), "Copyright", ML("Copyright")), "The FreeBASIC development team.", ML("The FreeBASIC development team."))
								End If
								#if 0
									ML("standalone")
									ML("target")
									ML("backend")
									ML("compiling")
									ML("compiling C")
									ML("assembling")
									ML("compiling rc")
									ML("linking")
									ML("OBJ file not made")
									ML("creating import library")
									ML("compiling rc failed")
									ML("Restarting fbc")
									ML("creating")
									ML("archiving")
									ML("Error")
									ML("Warning")
								#endif
								ThreadsEnter()
								ShowMessages Str(Time) & ": " & ML(TmpStr) & " " & Trim(Mid(*res(i), nPos))
								ThreadsLeave()
							End If
							_Deallocate(res(i)): res(i) = 0
							sOutput = ""
						Next i
						Erase res
							_Deallocate(ErrLinePtr)
					End If
						
						If Not PipeEnd AndAlso sBuffer <> "" Then sOutput = Mid(sBuffer, Pos1 + 1)
					Else
						sOutput += sBuffer
					End If
					If PipeEnd Then Exit Do
				Loop While result_
				
				Dim As DWORD ProcessExitCode
				WaitForSingleObject(pi.hProcess, INFINITE)
				If GetExitCodeProcess(pi.hProcess, @ProcessExitCode) Then
					BatchExitCode = ProcessExitCode
					BatchExitCodeKnown = True
				End If
				CompileJob = 0
				If hJob <> NULL Then CloseHandle hJob
				CloseHandle pi.hProcess
				CloseHandle pi.hThread
				CloseHandle hReadPipe
			#endif
			'Keep the failure of any command (linker, emcc, Gradle, ...) and do not run the next one after it
			If BatchExitCodeKnown Then
				HaveExitCode = True
				If BatchExitCode <> 0 Then CompileFailed = True
			End If
			If NumberErr > 0 OrElse (BatchExitCodeKnown AndAlso BatchExitCode <> 0) Then Exit For
		Next cc
		If UseJNI Then
			'The variables are not for the next compilations of other targets
			SetEnvVar "GCC=": SetEnvVar "AS=": SetEnvVar "LD="
			If OldJavaHome = "" Then SetEnvVar "JAVA_HOME="
		End If
		CompileRunning = False
		ThreadsEnter()
		tbtEnd->Enabled = bOldEndEnabled
		mnuEnd->Enabled = bOldEndEnabled
		If CompileStopped Then ShowMessages(Str(Time) & ": " & ML("Compilation stopped"))
		ThreadsLeave()
		'Use the process exit code on every platform, not the existence of the output file: an old exe or a
		'file made by another tool would hide a failed compilation. The output file is only a fallback for
		'the case where no exit code could be obtained (pipe/process could not be started).
		If CompileFailed OrElse NumberErr > 0 Then
			Yaratilmadi = True
		ElseIf HaveExitCode Then
			Yaratilmadi = False
		Else
			#ifdef __USE_GTK__
				If UseJNI Then
					Yaratilmadi = Not FileExists(*ExeName)
				Else
					Yaratilmadi = g_find_program_in_path(ToUtf8(*ExeName)) = NULL
				End If
			#else
				Yaratilmadi = Dir(*ExeName) = ""
			#endif
		End If
		'Use > JNI: Gradle made the package (an exit code of 0 is not enough without it)
		If UseJNI AndAlso Dir(*ExeName) = "" Then Yaratilmadi = True
		'The old executable is not the result of a stopped compilation
		If CompileStopped Then Yaratilmadi = True
		'Delete the default ManifestFile And IcoFile
		'If ManifestIcoCopy Then Kill GetFolderName(*MainFile) & "Manifest.xml": Kill GetFolderName(*MainFile) & "Form1.rc": Kill GetFolderName(*MainFile) & "Form1.ico"
		#if defined(__USE_GTK__) OrElse defined(__USE_COCOA__)
			Dim Fn As Integer = FreeFile_
			Result = -1
			Result = Open(*LogFileName2 For Input Encoding "utf-8" As #Fn)
			If Result <> 0 Then Result = Open(*LogFileName2 For Input Encoding "utf-16" As #Fn)
			If Result <> 0 Then Result = Open(*LogFileName2 For Input Encoding "utf-32" As #Fn)
			If Result <> 0 Then Result = Open(*LogFileName2 For Input As #Fn)
			If Result = 0 Then
				While Not EOF(Fn)
					Line Input #Fn, Buff
					'If Trim(*Buff) <> "" Then lvErrors.ListItems.Add *Buff
					'The information of the compiler (as on Windows): only in Output, not a problem
					If CBool(Trim(Buff) = "") OrElse StartsWith(Trim(Buff), "FreeBASIC Compiler") OrElse StartsWith(Trim(Buff), "Copyright ") Then
						If Trim(Buff) <> "" Then ThreadsEnter(): ShowMessages(Buff, False): ThreadsLeave()
						Continue While
					End If
					bFlagErr = SplitError(Buff, ErrFileName, ErrTitle, iLine)
					If bFlagErr = 2 Then
						NumberErr += 1
					ElseIf bFlagErr = 1 Then
						NumberWarning += 1
					Else
						NumberInfo += 1
					End If
					ThreadsEnter()
					If *ErrFileName <> "" AndAlso InStr(*ErrFileName, "/") = 0 AndAlso InStr(*ErrFileName, "\") = 0 Then WLetEx(ErrFileName, GetFolderName(*MainFile) & *ErrFileName)
					AddProblem *ErrTitle, IIf(InStr(*ErrTitle, "warning"), "Warning", IIf(InStr(LCase(*ErrTitle), "error"), "Error", "Info")), WStr(iLine), *ErrFileName
					ShowMessages(Buff, False)
					ThreadsLeave()
					'*LogText = *LogText & *Buff & WChr(13) & WChr(10)
					Log2_ = True
				Wend
			End If
			CloseFile_(Fn)
		#endif
		ThreadsEnter()
		ShowMessages("")
		If ProblemsCount() <> 0 Then
			tpProblems->Caption = ML("Problems") & IIf(NumberErr + NumberWarning + NumberInfo > 0, " (" & WStr(NumberErr + NumberWarning + NumberInfo) & " " & ML("Pos") & ")", "")
			Dim As UString Problems
			Problems = IIf(NumberErr > 0, ML("Errors") & " (" & WStr(NumberErr) & " " & ML("Pos") & ")", "")
			Problems &= IIf(NumberWarning > 0, IIf(Problems = "", "", ", ") & ML("Warnings") & " (" & WStr(NumberWarning) & " " & ML("Pos") & ")", "")
			Problems &= IIf(NumberInfo > 0, IIf(Problems = "", "", ", ") & ML("Messages") & " (" & WStr(NumberInfo) & " " & ML("Pos") & ")", "")
			'Lines of the list that are no error, warning or message (e.g. NOTE of ld) left only "Found ."
			If Problems <> "" Then ShowMessages(Str(Time) & ": " & MS("Found $1.", *Problems.vptr), False)
		Else
			tpProblems->Caption = ML("Problems")
		End If
		ThreadsLeave()
		For i As Integer = 0 To Tools.Count - 1
			Tool = Tools.Item(i)
			If Tool->LoadType = LoadTypes.AfterCompile Then Tool->Execute
		Next
		If Yaratilmadi Or Band Then
			ThreadsEnter()
			If Parameter <> "Check" Then
				'Sometimes information is missed when compiling too quickly in less than 1 second.
				If ProblemsCount() < 1 Then ShowMessages(Str(Time) & ": " & MS("Found $1.",  ML("Errors") & " (1) " & ML("Pos")), False)
				ShowMessages(Str(Time) & ": " & ML("Do not build file.")) & " "  & ML("Elapsed Time") & ": " & Format(Timer - CompileElapsedTime, "#0.00") & " " & ML("Seconds")
				If (Not Log2_) AndAlso ProblemsCount() <> 0 Then tpProblems->SelectTab
			ElseIf ProblemsCount() <> 0 Then
				ShowMessages(Str(Time) & ": " & ML("Checking ended.")) & " " & ML("Elapsed Time") & ": " & Format(Timer - CompileElapsedTime, "#0.00") & " " & ML("Seconds")
				tpProblems->SelectTab
			Else
				ShowMessages(Str(Time) & ": " & ML("No errors or warnings were found.")) & " "  & ML("Elapsed Time") & ": " & Format(Timer - CompileElapsedTime, "#0.00") & " " & ML("Seconds")
			End If
			StopProgress
			ThreadsLeave()
			CompileResult = 0
		Else
			ThreadsEnter()
			If InStr(*LogText, "warning") > 0 Then
				If Parameter <> "Check" Then
					ShowMessages(Str(Time) & ": " & ML("Layout has been successfully completed, but there are warnings.")) & " "  & ML("Elapsed Time") & ": " & Format(Timer - CompileElapsedTime, "#0.00") & " " & ML("Seconds")
				End If
			Else
				If Parameter <> "Check" Then
					ShowMessages(Str(Time) & ": " & ML("Layout succeeded!")) & " "  & ML("Elapsed Time") & ": " & Format(Timer - CompileElapsedTime, "#0.00") & " " & ML("Seconds")
				Else
					ShowMessages(Str(Time) & ": " & ML("Syntax errors not found!")) & " "  & ML("Elapsed Time") & ": " & Format(Timer - CompileElapsedTime, "#0.00") & " " & ML("Seconds")
				End If
			End If
			StopProgress
			ThreadsLeave()
			If NativeKind <> NativeNone AndAlso (Parameter = "Run" OrElse Parameter = "RunWithDebug") Then
				'Windows starts a driver as a service (sc create/start) and a native application at boot (BootExecute)
				ThreadsEnter()
				ShowMessages(Str(Time) & ": " & ML("A program of the native subsystem can not be started from the IDE") & ": " & *ExeName)
				ThreadsLeave()
				'The callers of RunWithDebug make the buttons of the debugger enabled again when there is no program
				If Parameter = "RunWithDebug" Then CompileResult = 0
			ElseIf Parameter = "Run" Then
				If Project <> 0 Then
					RunPr , *Project->FileName, *Project->CommandLineArguments, *MainFile, CompileLine, *FirstLine
				Else
					RunPr , "", "", *MainFile, CompileLine, *FirstLine
				End If
			ElseIf Parameter = "RunWithDebug" Then
				If Project <> 0 Then
					RunWithDebug , *Project->FileName, *Project->CommandLineArguments, *MainFile, CompileLine, *FirstLine
				Else
					RunWithDebug , "", "", *MainFile, CompileLine, *FirstLine
				End If
			End If
		End If
		If CompileStopped Then Exit For
	Next k
	ThreadsEnter()
	StopProgress
	ThreadsLeave()
	WDeAllocate(FbcExe)
	WDeAllocate(PipeApplicationName)
	WDeAllocate(PipeCommand)
	WDeAllocate(ExeName)
	WDeAllocate(LogText)
	WDeAllocate(fbcCommand)
	WDeAllocate(CompileWith)
	WDeAllocate(MFFPathC)
	WDeAllocate(FirstLine)
	WDeAllocate(ErrTitle)
	WDeAllocate(ErrFileName)
	WDeAllocate(LogFileName)
	WDeAllocate(LogFileName2)
	WDeAllocate(BatFileName)
	WDeAllocate(MainFile)
	WDeAllocate(MainFileNameOnly)
	WDeAllocate(ProjectPath)
	Return CompileResult
	Exit Function
	ErrorHandler:
	ThreadsEnter()
	MsgBox ErrDescription(Err) & " (" & Err & ") " & _
	"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
	"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
	"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
	ThreadsLeave()
End Function

Sub CreateKeyStore
	#ifndef __USE_GTK__
		Dim As WString Ptr Workdir, CmdL
		Dim As ProjectElement Ptr Project
		Dim As TreeNode Ptr ProjectNode
		Dim MainFile As UString = GetMainFile(, Project, ProjectNode)
		If Project = 0 Then
			ShowMessages ML("Project not found!")
			Exit Sub
		End If
		If Not FileExists(*Project->FileName & "/gradle.properties") Then
			ShowMessages ML("File") & " " & *Project->FileName & "/gradle.properties " & ML("not found!")
			Exit Sub
		End If
		Dim As Integer Fn = FreeFile_
		Dim pBuff As WString Ptr
		Dim As Integer FileSize
		Open *Project->FileName & "/gradle.properties" For Input As #Fn
		Dim As UString JavaHome
		FileSize = LOF(Fn)
		WReAllocate(pBuff, FileSize)
		Do Until EOF(Fn)
			LineInputWstr Fn, pBuff, FileSize
			If StartsWith(Trim(*pBuff), "org.gradle.java.home=") Then
				JavaHome = Replace(Replace(Mid(Trim(*pBuff), 22), "\\", "\"), "\:", ":")
				Exit Do
			End If
		Loop
		CloseFile_(Fn)
		If JavaHome = "" Then
			ShowMessages ML("org.gradle.java.home not specified in file gradle.properties!")
			Exit Sub
		End If
		If Not FileExists(JavaHome & "/bin/keytool.exe") Then
			ShowMessages ML("File") & " " & JavaHome & "/bin/keytool.exe " & ML("not found") & "!"
			Exit Sub
		End If
		Dim As Integer pClass, Result
		Dim As Unsigned Long ExitCode
		Dim As SaveFileDialog SaveD
		SaveD.InitialDir = GetFullPath(*ProjectsPath)
		SaveD.Caption = ML("Save key")
		SaveD.Filter = ML("Key files") & " (*.jks)|*.jks|" & ML("All Files") & "|*.*|"
		If Not SaveD.Execute Then Exit Sub
		WLet(CmdL, Environ("COMSPEC") & " /K cd /D """ & GetFolderName(SaveD.FileName) & """ & """ & JavaHome & "/bin/keytool"" -genkey -v -keystore " & SaveD.FileName & " -keyalg RSA -keysize 2048 -validity 10000 -alias my-alias")
		Dim SInfo As STARTUPINFO
		Dim PInfo As PROCESS_INFORMATION
		SInfo.cb = Len(SInfo)
		SInfo.dwFlags = STARTF_USESHOWWINDOW
		SInfo.wShowWindow = SW_NORMAL
		pClass = CREATE_UNICODE_ENVIRONMENT Or CREATE_NEW_CONSOLE
		If CreateProcessW(Null, CmdL, ByVal Null, ByVal Null, False, pClass, Null, Workdir, @SInfo, @PInfo) Then
			WaitForSingleObject pinfo.hProcess, INFINITE
			GetExitCodeProcess(pinfo.hProcess, @ExitCode)
			CloseHandle(pinfo.hProcess)
			CloseHandle(pinfo.hThread)
			Result = ExitCode
			ShowMessages(ML("Key store created!"))
			'Result = Shell(Debugger & """" & *ExeFileName + """")
		Else
			Result = GetLastError()
			ShowMessages(ML("keytool do not run. Error code") & ": " & Result & " - " & GetErrorString(Result))
			Exit Sub
		End If
		WDeallocate(CmdL)
	#endif
End Sub

Sub GenerateSignedBundleAPK(Parameter As String)
	#ifndef __USE_GTK__
		Dim Result As Integer
		Dim As ProjectElement Ptr Project
		Dim As TreeNode Ptr ProjectNode
		Dim MainFile As UString = GetMainFile(, Project, ProjectNode)
		If CBool(Project <> 0) AndAlso (Not EndsWith(LCase(*Project->FileName), ".vfp")) AndAlso FileExists(*Project->FileName & "/local.properties") Then
		Else
			ShowMessages ML("File") & " local.properties " & ML("not found") & "!"
			Exit Sub
		End If
		Dim As Integer Fn = FreeFile_
		Open *Project->FileName & "/local.properties" For Input As #Fn
		Dim SDKDir As UString
		Dim pBuff As WString Ptr
		Dim As Integer FileSize
		FileSize = LOF(Fn)
		WReAllocate(pBuff, FileSize)
		Do Until EOF(Fn)
			LineInputWstr Fn, pBuff, FileSize
			If StartsWith(*pBuff, "sdk.dir=") Then
				SDKDir = Replace(Replace(Mid(*pBuff, 9), "\\", "\"), "\:", ":")
				Exit Do
			End If
		Loop
		CloseFile_(Fn)
		If SDKDir = "" Then
			ShowMessages ML("Sdk.dir not specified in file local.properties!")
			Exit Sub
		End If
		If Not FileExists(*Project->FileName & "/app/build.gradle") Then
			Dim As UString sNotFound = *Project->FileName & "/app/build.gradle"
			ShowMessages MS("File $1 not found!", *sNotFound.vptr)
			Exit Sub
		End If
		Fn = FreeFile_
		Open *Project->FileName & "/app/build.gradle" For Input As #Fn
		Dim buildToolsVersion As String
		FileSize = LOF(Fn)
		WReAllocate(pBuff, FileSize)
		Do Until EOF(Fn)
			LineInputWstr Fn, pBuff, FileSize
			If StartsWith(Trim(*pBuff), "buildToolsVersion ") Then
				buildToolsVersion = Left(Mid(Trim(*pBuff), 20), Len(Mid(Trim(*pBuff), 20)) - 1)
				Exit Do
			End If
		Loop
		CloseFile_(Fn)
		If buildToolsVersion = "" Then
			ShowMessages ML("buildToolsVersion not found in file app/build.gradle!")
			Exit Sub
		End If
		If Parameter = "apk" Then
			If Not FileExists(*Project->FileName & "/app/build/outputs/apk/release/app-release-unsigned.apk") Then
				Dim As UString sNotFound = *Project->FileName & "/app/build/outputs/apk/release/app-release-unsigned.apk"
				ShowMessages MS("File $1 not found!", *sNotFound.vptr) & " " & ML("You need to compile without debug.")
				Exit Sub
			End If
			ChDir(*Project->FileName & "/app/build/outputs/apk/release")
			Dim As WString Ptr Workdir, CmdL
			Dim As Integer pClass
			Dim As Unsigned Long ExitCode
			WLet(CmdL, SDKDir & "/build-tools/" & buildToolsVersion & "/zipalign -v -p 4 app-release-unsigned.apk app-release-unsigned-aligned.apk")
			Dim SInfo As STARTUPINFO
			Dim PInfo As PROCESS_INFORMATION
			SInfo.cb = Len(SInfo)
			SInfo.dwFlags = STARTF_USESHOWWINDOW
			SInfo.wShowWindow = SW_NORMAL
			pClass = CREATE_UNICODE_ENVIRONMENT Or CREATE_NEW_CONSOLE
			If CreateProcessW(NULL, CmdL, ByVal NULL, ByVal NULL, False, pClass, NULL, Workdir, @SInfo, @PInfo) Then
				WaitForSingleObject PInfo.hProcess, INFINITE
				GetExitCodeProcess(PInfo.hProcess, @ExitCode)
				CloseHandle(PInfo.hProcess)
				CloseHandle(PInfo.hThread)
				Result = ExitCode
				'Result = Shell(Debugger & """" & *ExeFileName + """")
			Else
				Result = GetLastError()
				ShowMessages(ML("zipalign do not run. Error code") & ": " & Result & " - " & GetErrorString(Result))
				Exit Sub
			End If
			Dim As OpenFileDialog OpenD
			OpenD.InitialDir = GetFullPath(*ProjectsPath)
			OpenD.Caption = ML("Select key")
			OpenD.Filter = ML("Key files") & " (*.jks)|*.jks|" & ML("All Files") & "|*.*|"
			If Not OpenD.Execute Then Exit Sub
			WLet(CmdL, Environ("COMSPEC") & " /K cd /D """ & *Project->FileName & "/app/build/outputs/apk/release"" & " & SDKDir & "/build-tools/" & buildToolsVersion & "/apksigner sign --ks " & OpenD.FileName & " --out ../../../../release/app-release.apk app-release-unsigned-aligned.apk")
			If CreateProcessW(NULL, CmdL, ByVal NULL, ByVal NULL, False, pClass, NULL, Workdir, @SInfo, @PInfo) Then
				WaitForSingleObject PInfo.hProcess, INFINITE
				GetExitCodeProcess(PInfo.hProcess, @ExitCode)
				CloseHandle(PInfo.hProcess)
				CloseHandle(PInfo.hThread)
				Result = ExitCode
				'Result = Shell(Debugger & """" & *ExeFileName + """")
				ShowMessages(Time & ": " & ML("Signed APK file generated") & "!")
			Else
				Result = GetLastError()
				ShowMessages(Time & ": " & ML("APK signer do not run. Error code") & ": " & Result & " - " & GetErrorString(Result))
			End If
			WDeAllocate(CmdL)
		Else
			
		End If
	#endif
End Sub

Sub SelectSearchResult(ByRef FileName As WString, iLine As Integer, ByVal iSelStart As Integer =-1, ByVal iSelLength As Integer =-1, tabw As TabWindow Ptr = 0, ByRef SearchText As WString = "")
	Dim tb As TabWindow Ptr
	'A copy: SearchText can be *gSearchSave, which tabCode_SelChange clears
	Dim As UString sSearch = SearchText
	If tabw <> 0 AndAlso ptabCode->IndexOfTab(tabw) <> -1 Then
		tb = tabw
		'Not for the tab already selected: its selection would clear the search of the Find window
		If Cast(TabWindow Ptr, ptabCode->SelectedTab) <> tb Then tb->SelectTab
	Else
		If FileName = "" Then Exit Sub
		tb = AddTab(FileName)
	End If
	If sSearch <> "" Then
		If iSelStart = -1 AndAlso tb->txtCode.LinesCount > iLine - 1 Then iSelStart = InStr(LCase(tb->txtCode.Lines(iLine - 1)), LCase(sSearch))
		If iSelLength = -1 Then iSelLength = Len(sSearch)
	End If
	#ifdef __USE_GTK__
		pApp->DoEvents
	#endif
	tb->txtCode.TopLine = iLine - tb->txtCode.VisibleLinesCount / 2
	tb->txtCode.SetSelection iLine - 1, iLine - 1, iSelStart - 1, iSelStart + iSelLength - 1
End Sub

Sub txtOutput_DblClick(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	Dim Buff As WString Ptr = @txtOutput.Lines(txtOutput.GetLineFromCharIndex)
	If Buff > 0 AndAlso InStr(LCase(*Buff), ML("debugprint")) > 1 Then Exit Sub
	Dim As WString Ptr ErrFileName, ErrTitle
	Dim As ProjectElement Ptr Project
	Dim As TreeNode Ptr ProjectNode
	Dim As Integer iLine
	Dim As WString Ptr Temp
	SplitError(*Buff, ErrFileName, ErrTitle, iLine)
	Dim MainFile As WString Ptr: WLet(MainFile, GetMainFile(False, Project, ProjectNode))
	If *ErrFileName <> "" AndAlso InStr(*ErrFileName, "/") = 0 AndAlso InStr(*ErrFileName, "\") = 0 Then WLetEx(ErrFileName, GetFolderName(*MainFile) & *ErrFileName)
	WDeAllocate(Temp)
	WDeAllocate(MainFile)
	SelectError(*ErrFileName, iLine)
End Sub

Function GetTreeNodeChild(tn As TreeNode Ptr, ByRef FileName As WString) As TreeNode Ptr
	If tn->Tag AndAlso *Cast(ExplorerElement Ptr, tn->Tag) Is ProjectElement AndAlso Cast(ProjectElement Ptr, tn->Tag)->ProjectFolderType = ProjectFolderTypes.ShowWithFolders Then
		If EndsWith(LCase(FileName), ".bi") Then
			Return tn->Nodes.Item(0)
		ElseIf (EndsWith(LCase(FileName), ".frm") OrElse EndsWith(LCase(FileName), ".rpt")) Then
			Return tn->Nodes.Item(1)
		ElseIf EndsWith(LCase(FileName), ".bas") OrElse EndsWith(LCase(FileName), ".inc") Then
			Return tn->Nodes.Item(2)
		ElseIf EndsWith(LCase(FileName), ".rc") Then
			Return tn->Nodes.Item(3)
		Else
			Return tn->Nodes.Item(4)
		End If
	Else
		Return tn
	End If
End Function

Sub ClearTreeNode(ByRef tn As TreeNode Ptr)
	If tn = 0 Then Exit Sub
	Dim As TabWindow Ptr tb
	Dim As TreeNode Ptr childNode
	Dim As ExplorerElement Ptr elemPtr
	For i As Integer = tn->Nodes.Count - 1 To 0 Step -1
		childNode = tn->Nodes.Item(i)
		If childNode = 0 Then Continue For
		ClearTreeNode(childNode)
		For jj As Integer = 0 To TabPanels.Count - 1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
			For j As Integer = 0 To ptabCode->TabCount - 1
				tb = Cast(TabWindow Ptr, ptabCode->Tab(j))
				If tb->tn = childNode Then
					tb->tn = 0
					Exit For
				End If
			Next j
		Next jj
		If childNode->Tag <> 0 Then
			elemPtr = Cast(ExplorerElement Ptr, childNode->Tag)
			childNode->Tag = 0
			If elemPtr = 0 Then Continue For
			_Delete(elemPtr)
		End If
	Next i
	tn->Nodes.Clear
End Sub

Function GetIconName(ByRef FileName As WString, ppe As ProjectElement Ptr = 0) As String
	Dim As String sMain = ""
	If ppe <> 0 Then
		If FileName = WGet(ppe->MainFileName) OrElse FileName = WGet(ppe->ResourceFileName) OrElse FileName = WGet(ppe->IconResourceFileName) OrElse FileName = WGet(ppe->BatchCompilationFileNameWindows) OrElse FileName = WGet(ppe->BatchCompilationFileNameLinux) Then
			sMain = "Main"
		End If
	End If
	If EndsWith(LCase(FileName), ".rc") OrElse EndsWith(LCase(FileName), ".res") OrElse EndsWith(LCase(FileName), ".xpm") Then
		Return sMain & "Resource"
	ElseIf EndsWith(LCase(FileName), ".vfs") Then
		Return sMain & "Session"
	ElseIf EndsWith(LCase(FileName), ".vfp") Then
		Return sMain & "Project"
	ElseIf EndsWith(LCase(FileName), ".rpt") Then
		Return sMain & "Report"
	ElseIf EndsWith(LCase(FileName), ".frm") Then
		Return sMain & "Form"
	ElseIf EndsWith(LCase(FileName), ".bas") Then
		Return sMain & "Module"
	ElseIf CBool(InStr(FileName, ".") = 0) AndAlso CBool(FileName <> "") AndAlso FolderExists(FileName) Then
		Return sMain & "Folder"
	Else
		Return sMain & "File"
	End If
End Function

Sub ExpandFolder(ByRef tn As TreeNode Ptr)
	If tn = 0 Then Exit Sub
	Dim As ExplorerElement Ptr ee = tn->Tag, ee1
	If ee = 0 OrElse ee->FileName = 0 Then Exit Sub
	ClearTreeNode tn
	Dim As TreeNode Ptr tn1, tnP = GetParentNode(tn)
	Dim As String f, IconName
	Dim As UInteger Attr
	Dim As WStringList Files
	f = Dir(*ee->FileName & "/*", fbReadOnly Or fbHidden Or fbSystem Or fbDirectory Or fbArchive, Attr)
	While f <> ""
		If (Attr And fbDirectory) <> 0 Then
			If f <> "." AndAlso f <> ".." Then
				If FileExists(f & Slash & f & ".vfp") Then
					IconName = "Project"
					tn1 = tn->Nodes.Add(GetFileName(f), , f, IconName, IconName)
					AddProject f & Slash & f & ".vfp", , tn1
					WLet(Cast(ExplorerElement Ptr, tn1->Tag)->FileName, *ee->FileName & Slash & f)
				Else
					IconName = "Opened"
					tn1 = tn->Nodes.Add(GetFileName(f), , f, IconName, IconName)
					ee1 = _New( ExplorerElement)
					WLet(ee1->FileName, *ee->FileName & Slash & f)
					tn1->Tag = ee1
				End If
				tn1->Nodes.Add ""
			End If
		Else
			Files.Add *ee->FileName & Slash & f
		End If
		f = Dir(Attr)
	Wend
	For i As Integer = 0 To Files.Count - 1
		If tnP->Tag <> 0 AndAlso *Cast(ExplorerElement Ptr, tnP->Tag) Is ProjectElement Then
			IconName = GetIconName(Files.Item(i), tnP->Tag)
		Else
			IconName = GetIconName(Files.Item(i))
		End If
		'		If EndsWith(LCase(Files.Item(i)), ".vfp") Then
		'			IconName = "Project"
		'		ElseIf EndsWith(LCase(Files.Item(i)), ".rc") OrElse EndsWith(LCase(Files.Item(i)), ".res") OrElse EndsWith(LCase(Files.Item(i)), ".xpm") Then
		'			IconName = "Resource"
		'		Else
		'			IconName = "File"
		'		End If
		tn1 = tn->Nodes.Add(GetFileName(*ee->FileName & "/" & Files.Item(i)), , Files.Item(i), IconName, IconName)
		ee1 = _New( ExplorerElement)
		WLet(ee1->FileName, Files.Item(i))
		tn1->Tag = ee1
		Dim As TabWindow Ptr tb
		For jj As Integer = 0 To TabPanels.Count - 1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
			For j As Integer = 0 To ptabCode->TabCount - 1
				tb = Cast(TabWindow Ptr, ptabCode->Tab(j))
				If tb->FileName = Files.Item(i) Then
					tb->tn = tn1
					Exit For
				End If
			Next j
		Next jj
	Next i
End Sub

Sub CloseFolder(ByRef tn As TreeNode Ptr)
	Dim As TabWindow Ptr tb
	For jj As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
			If tb->ptn = tn Then
				If Not CloseTab(tb, True) Then Return
				Exit For
			End If
		Next i
	Next jj
	ClearTreeNode tn
	'miSaveProject->Enabled = False
	'miSaveProjectAs->Enabled = False
	'miCloseProject->Enabled = False
	'miCloseFolder->Enabled = False
	'miExplorerCloseProject->Enabled = False
	'miProjectProperties->Enabled = False
	'miExplorerProjectProperties->Enabled = False
	Var Index = tvExplorer.Nodes.IndexOf(tn)
	If Index <> -1 Then tvExplorer.Nodes.Remove Index
	ChangeMenuItemsEnabled
	'Delete tn
End Sub

Function AddFolder(ByRef FolderName As WString) As TreeNode Ptr
	Dim As TreeNode Ptr tn
	If FolderName <> "" Then
		AddMRUFolder FolderName
		Dim As Integer Pos1
		For i As Integer = 0 To tvExplorer.Nodes.Count - 1
			If tvExplorer.Nodes.Item(i)->Tag <> 0 AndAlso EqualPaths(*Cast(ExplorerElement Ptr, tvExplorer.Nodes.Item(i)->Tag)->FileName, FolderName) Then
				tvExplorer.Nodes.Item(i)->SelectItem
				Return tvExplorer.Nodes.Item(i)
			End If
		Next
		Dim As String IconName
		If FileExists(FolderName & Slash & GetFileName(FolderName) & ".vfp") Then
			IconName = "Opened"
			tn = tvExplorer.Nodes.Add(GetFileName(FolderName), , FolderName, IconName, IconName)
			AddProject FolderName & Slash & GetFileName(FolderName) & ".vfp", , tn
			WLet(Cast(ExplorerElement Ptr, tn->Tag)->FileName, FolderName)
			If MainNode = 0 Then SetMainNode tn
		Else
			IconName = "Opened"
			tn = tvExplorer.Nodes.Add(GetFileName(FolderName), , FolderName, IconName, IconName)
			Dim As ExplorerElement Ptr ee
			ee = _New( ExplorerElement)
			WLet(ee->FileName, FolderName)
			tn->Tag = ee
		End If
		ExpandFolder tn
		tn->Expand
	End If
	Return tn
End Function

Function IfNegative(Value As Integer, NonNegative As Integer) As Integer
	If Value < 0 Then
		Return NonNegative
	Else
		Return Value
	End If
End Function

Dim Shared As PointerList Threads
Sub ThreadCounter(Id As Any Ptr)
	#ifdef __USE_WINAPI__
		Threads.Add Id 'OnProgramQuit waits for them
	#else
		'Nobody waits for the thread: without this its stack (LoadThreadStack: 16 MB of the address space) stays reserved after its end
		If Id Then ThreadDetach Id
	#endif
End Sub

Function AddProject(ByRef FileName As WString = "", pFilesList As WStringList Ptr = 0, tn1 As TreeNode Ptr = 0, bNew As Boolean = False) As TreeNode Ptr
	Dim As ExplorerElement Ptr ee
	Dim As TreeNode Ptr tn, tn3
	Dim As Boolean inFolder = tn1 <> 0
	If inFolder Then
		tn = tn1
	Else
		If FileName <> "" AndAlso Not bNew Then
			If Not FileExists(FileName) Then
				MsgBox ML("File not found") & ": " & FileName
				Return tn
			End If
			AddMRUProject FileName
			'Dim As WString Ptr buff '
			Dim As Integer Pos1
			For i As Integer = 0 To tvExplorer.Nodes.Count - 1
				If tvExplorer.Nodes.Item(i)->Tag <> 0 AndAlso EqualPaths(*Cast(ExplorerElement Ptr, tvExplorer.Nodes.Item(i)->Tag)->FileName, FileName) Then
					tvExplorer.Nodes.Item(i)->SelectItem
					Return tvExplorer.Nodes.Item(i)
				End If
			Next
			Dim Buff As WString * 1024 ' for V1.07 Line Input not working fine
			Dim As Integer Fn = FreeFile_
			Dim Result As Integer = -1
			Result = Open(FileName For Input Encoding "utf-8" As #Fn)
			If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-16" As #Fn)
			If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-32" As #Fn)
			If Result <> 0 Then Result = Open(FileName For Input As #Fn)
			If Result = 0 Then
				Do Until EOF(Fn)
					Line Input #Fn, Buff
					If InStr(LCase(Buff), "openprojectasfolder") > 0 AndAlso InStr(LCase(Buff), "true") > 0 Then
						Return AddFolder(GetFolderName(FileName, False))
					End If
				Loop
			End If
			CloseFile_(Fn)
			tn = tvExplorer.Nodes.Add(GetFileName(FileName), , FileName, "Project", "Project")
		Else
			Var n = 0
			Dim As String ProjectName = "Project"
			Dim NewName As String
			Do
				n = n + 1
				NewName = ProjectName & Str(n)
			Loop While tvExplorer.Nodes.Contains(NewName) OrElse tvExplorer.Nodes.Contains(NewName & "*")
			tn = tvExplorer.Nodes.Add(NewName & "*", , , "Project", "Project")
		End If
		'If tn <> 0 Then
		If ShowProjectFolders Then
			tn->Nodes.Add ML("Includes"), "Includes", , "Opened", "Opened"
			tn->Nodes.Add ML("Forms"), "Forms", , "Opened", "Opened"
			tn->Nodes.Add ML("Modules"), "Modules", , "Opened", "Opened"  '.  Using "Modules" is better than "Sources"
			tn->Nodes.Add ML("Resources"), "Resources", , "Opened", "Opened"
			tn->Nodes.Add ML("Others"), "Others", , "Opened", "Opened"
			'End if
		End If
	End If
	If FileName <> "" Then
		Dim As TreeNode Ptr tn1, tn2
		'Dim buff As WString Ptr '
		Dim Pos1 As Integer
		Dim bMain As Boolean
		Dim As ProjectElement Ptr ppe
		Dim As WStringList Files
		Dim As WStringList Ptr pFiles
		ppe = _New( ProjectElement)
		If bNew Then
			WLet(ppe->FileName, Left(tn->Text, Len(tn->Text) - 1))
			WLet(ppe->TemplateFileName, FileName)
		Else
			WLet(ppe->FileName, FileName)
		End If
		If inFolder Then ppe->ProjectFolderType = ProjectFolderTypes.ShowAsFolder Else ppe->ProjectFolderType = IIf(ShowProjectFolders, 0, 1)
		tn->Tag = ppe
		If pFilesList = 0 Then pFiles = @Files Else pFiles = pFilesList
		Dim As String Parameter
		Dim As String IconName
		Dim As String ZvFile
		If bNew Then ZvFile = "*" Else ZvFile = ""
		Dim Buff As WString * 1024 ' for V1.07 Line Input not working fine
		Dim As Integer Fn = FreeFile_
		Dim Result As Integer = -1
		Result = Open(FileName For Input Encoding "utf-8" As #Fn)
		If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-16" As #Fn)
		If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-32" As #Fn)
		If Result <> 0 Then Result = Open(FileName For Input As #Fn)
		If Result = 0 Then
			Do Until EOF(Fn)
				Line Input #Fn, Buff
				Pos1 = InStr(Buff, "=")
				If Pos1 <> 0 Then
					Parameter = Left(Buff, Pos1 - 1)
				Else
					Parameter = ""
				End If
				If Parameter = "File" OrElse Parameter = "*File" Then
					bMain = StartsWith(Buff, "*")
					Buff = Trim(Mid(Buff, Pos1+1 ))
					ee = _New( ExplorerElement)
					If CInt(InStr(Buff, ":") = 0) OrElse CInt(StartsWith(Buff, "/")) Then
						#if defined(__USE_GTK__) OrElse Not defined(__FB_WIN32__)
							'Not Windows (Android, Web): the paths have slashes like the ones of the nodes of the project, with
							'backslashes the main file would not be found among them (and would lose its * when it is saved)
							WLet(ee->FileName, GetFolderName(FileName) & Buff)
						#else
							WLet(ee->FileName, GetFolderName(FileName) & Replace(Buff, "/", "\"))
						#endif
					Else
						WLet(ee->FileName, Buff)
					End If
					If bNew Then
						WLet(ee->TemplateFileName, WGet(ee->FileName))
						WLet(ee->FileName, GetFileName(Buff))
					End If
					If Not inFolder Then
						tn1 = GetTreeNodeChild(tn, Buff)
					End If
					Dim As Boolean FileEx = CInt(FileExists(*ee->FileName)) OrElse CInt(bNew)
					If bMain Then
						If EndsWith(LCase(*ee->FileName), ".rc") OrElse EndsWith(LCase(*ee->FileName), ".res") Then  ' Then
							WLet(ppe->ResourceFileName, *ee->FileName)
						ElseIf EndsWith(LCase(*ee->FileName), ".xpm") Then
							WLet(ppe->IconResourceFileName, *ee->FileName)
						ElseIf LCase(GetFileName(*ee->FileName)) = "makefile" Then
							If WGet(ppe->BatchCompilationFileNameWindows) = "" Then WLet(ppe->BatchCompilationFileNameWindows, *ee->FileName)
							If WGet(ppe->BatchCompilationFileNameLinux) = "" Then WLet(ppe->BatchCompilationFileNameLinux, *ee->FileName)
						ElseIf EndsWith(LCase(*ee->FileName), ".bat") Then
							WLet(ppe->BatchCompilationFileNameWindows, *ee->FileName)
						ElseIf EndsWith(LCase(*ee->FileName), ".sh") OrElse InStr(GetFileName(*ee->FileName), ".") = 0 Then
							'A name without an extension (gradlew); a dot of a folder (com.visualfbeditor.ide on Android) does not count
							WLet(ppe->BatchCompilationFileNameLinux, *ee->FileName)
						Else
							WLet(ppe->MainFileName, *ee->FileName)
						End If
					End If
					IconName = GetIconName(*ee->FileName, ppe)
					If Not FileEx Then IconName = "New"
					If Not inFolder Then
						tn2 = tn1->Nodes.Add(GetFileName(*ee->FileName) & ZvFile,, *ee->FileName, IconName, IconName, True)
						If bMain Then
							If MainNode = 0 Then SetMainNode GetParentNode(tn1)
							If bNew AndAlso IconName <> "MainRes" Then AddTab *ee->TemplateFileName, bNew, tn2
						End If
					End If
					If EndsWith(LCase(*ee->FileName), ".bas") OrElse (EndsWith(LCase(*ee->FileName), ".frm") OrElse EndsWith(LCase(*ee->FileName), ".rpt")) OrElse EndsWith(LCase(*ee->FileName), ".bi") OrElse EndsWith(LCase(*ee->FileName), ".inc") Then
						pFiles->Add *ee->FileName, ppe
						ThreadCounter(ThreadCreate_(@LoadOnlyFilePath, AddLoadPath(*ee->FileName), LoadThreadStack))
					End If
					ppe->Files_.Add *ee->FileName
					If inFolder Then
						ppe->Files.Add *ee->FileName
						_Delete( ee)
					Else
						tn2->Tag = ee
					End If
					If bNew Then tn1->Expand
				ElseIf Parameter = "ProjectType" Then
					ppe->ProjectType = Val(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "Subsystem" Then
					ppe->Subsystem = Val(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "ProjectName" Then
					WLet(ppe->ProjectName, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "HelpFileName" Then
					WLet(ppe->HelpFileName, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "ProjectDescription" Then
					WLet(ppe->ProjectDescription, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "PassAllModuleFilesToCompiler" Then
					ppe->PassAllModuleFilesToCompiler = CBool(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "OpenProjectAsFolder" Then
					ppe->OpenProjectAsFolder = CBool(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "MajorVersion" Then
					ppe->MajorVersion = Val(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "MinorVersion" Then
					ppe->MinorVersion = Val(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "RevisionVersion" Then
					ppe->RevisionVersion = Val(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "BuildVersion" Then
					ppe->BuildVersion = Val(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "AutoIncrementVersion" Then
					ppe->AutoIncrementVersion = IIf(bNew, AutoIncrement, CBool(Mid(Buff, Pos1 + 1)))
				ElseIf Parameter = "ApplicationTitle" Then
					WLet(ppe->ApplicationTitle, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "ApplicationIcon" Then
					WLet(ppe->ApplicationIcon, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "Manifest" Then
					ppe->Manifest = CBool(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "RunAsAdministrator" Then
					ppe->RunAsAdministrator = CBool(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "CompanyName" Then
					WLet(ppe->CompanyName, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "FileDescription" Then
					WLet(ppe->FileDescription, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "InternalName" Then
					WLet(ppe->InternalName, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "LegalCopyright" Then
					WLet(ppe->LegalCopyright, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "LegalTrademarks" Then
					WLet(ppe->LegalTrademarks, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "OriginalFilename" Then
					WLet(ppe->OriginalFilename, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "ProductName" Then
					WLet(ppe->ProductName, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "CompileTo" Then
					ppe->CompileTo = Cast(CompileToVariants, Val(Mid(Buff, Pos1 + 1)))
				ElseIf Parameter = "OptimizationLevel" Then
					ppe->OptimizationLevel = Val(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "OptimizationFastCode" Then
					ppe->OptimizationFastCode = CBool(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "OptimizationSmallCode" Then
					ppe->OptimizationFastCode = CBool(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "CompilationArguments32Windows" Then
					WLet(ppe->CompilationArguments32Windows, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "CompilationArguments64Windows" Then
					WLet(ppe->CompilationArguments64Windows, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "CompilationArguments32Linux" Then
					WLet(ppe->CompilationArguments32Linux, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "CompilationArguments64Linux" Then
					WLet(ppe->CompilationArguments64Linux, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "CompilerPath" Then
					WLet(ppe->CompilerPath, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "CommandLineArguments" Then
					WLet(ppe->CommandLineArguments, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "CreateDebugInfo" Then
					ppe->CreateDebugInfo = CBool(Mid(Buff, Pos1 + 1))
				ElseIf Parameter = "AndroidSDKLocation" Then
					WLet(ppe->AndroidSDKLocation, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "AndroidNDKLocation" Then
					WLet(ppe->AndroidNDKLocation, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "JDKLocation" Then
					WLet(ppe->JDKLocation, Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2))
				ElseIf Parameter = "IncludePath" Then
					ppe->IncludePaths.Add Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2)
				ElseIf Parameter = "LibraryPath" Then
					ppe->LibraryPaths.Add Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2)
				ElseIf Parameter = "ControlLibrary" Then
					Dim As Library Ptr CtlLibrary
					Dim As Boolean bFinded, bChanged
					Dim As UString LibraryPath = Mid(Buff, Pos1 + 2, Len(Buff) - Pos1 - 2)
					ppe->Components.Add LibraryPath
					For i As Integer = 0 To ControlLibraries.Count - 1
						CtlLibrary = ControlLibraries.Item(i)
						If Replace(GetFolderName(CtlLibrary->Path, False), "\", "/") = LibraryPath Then
							bFinded = True
							Exit For
						End If
					Next
					If bFinded Then
						If Not CtlLibrary->Enabled Then
							CtlLibrary->Enabled = True
							LoadToolBox CtlLibrary
							bChanged = True
						End If
					Else
						If LibraryPath <> "" Then
							Dim LibKey As String = GetLibKey
							Dim As IniFile ini
							ini.Load ResolvePath(LibraryPath) & Slash & "Settings.ini"
							Var CtlLibrary = _New(Library)
							CtlLibrary->Name = ini.ReadString("Setup", "Name")
							CtlLibrary->Tips = ini.ReadString("Setup", "Tips")
							CtlLibrary->Path = LibraryPath & Slash & ini.ReadString("Setup", LibKey, " ")
							CtlLibrary->HeadersFolder = ini.ReadString("Setup", "HeadersFolder")
							CtlLibrary->SourcesFolder = ini.ReadString("Setup", "SourcesFolder")
							CtlLibrary->IncludeFolder = GetFullPath(GetFullPath(ini.ReadString("Setup", "IncludeFolder"), CtlLibrary->Path))
							CtlLibrary->Enabled = True
							ControlLibraries.Add CtlLibrary
							LoadToolBox CtlLibrary
							bChanged = True
						End If
					End If
					If bChanged Then
						pnlToolBox.RequestAlign
						pnlToolBox_Resize *pnlToolBox.Designer, pnlToolBox, pnlToolBox.Width, pnlToolBox.Height
						pnlToolBox.RequestAlign
					End If
				End If
			Loop
		End If
		CloseFile_(Fn)
		If pFilesList = 0 Then
			For i As Integer = 0 To pFiles->Count - 1
				ThreadCounter(ThreadCreate_(@LoadOnlyIncludeFiles, AddLoadPath(pFiles->Item(i)), LoadThreadStack))
			Next
			If ProjectAutoSuggestions Then
				For i As Integer = 0 To pFiles->Count - 1
					Var ecc = _New(EditControlContent)
					ecc->FileName = pFiles->Item(i)
					ecc->Globals = @Cast(ProjectElement Ptr, pFiles->Object(i))->Globals
					ecc->Tag = pFiles->Object(i)
					Cast(ProjectElement Ptr, pFiles->Object(i))->Contents.Add ecc
					ThreadCounter(ThreadCreate_(@LoadOnlyFilePathOverwriteWithContent, ecc, LoadThreadStack))
				Next
			End If
		End If
	End If
	If Not inFolder Then
		tn->Expand
	End If
	'pfProjectProperties->RefreshProperties
	tn->SelectItem
	Return tn
End Function

Sub OpenFolder()
	Dim As FolderBrowserDialog BrowseD
	BrowseD.InitialDir = GetFullPath(*ProjectsPath)
	If Not BrowseD.Execute Then Exit Sub
	AddFolder BrowseD.Directory
	WLet(RecentFolder, BrowseD.Directory)
	tpProject->SelectTab
End Sub

Sub OpenProject()
	Dim As OpenFileDialog OpenD
	OpenD.InitialDir = GetFullPath(*ProjectsPath)
	OpenD.Filter = ML("VisualFBEditor Project") & " (*.vfp)|*.vfp|" & ML("All Files") & "|*.*|"
	If Not OpenD.Execute Then Exit Sub
	AddProject OpenD.FileName
	WLet(RecentProject, OpenD.FileName)
	tpProject->SelectTab
End Sub

#if Not defined(__USE_WASM__) AndAlso Not defined(__USE_JNI__)
	Sub OpenUrl(ByVal url As String)
		Dim As String cmd
		#ifdef __USE_GTK__
			'PipeCmd waits for the end of the command: xdg-open of WSL (there is no browser of Linux) runs the console
			'browser www-browser (w3m) in the terminal of the IDE and the IDE hangs until w3m is closed. Therefore the
			'command runs in the background and the browser of Windows opens the page in WSL.
			Dim As String u = "'" & Replace(url, "'", "'\''") & "'"
			cmd = "( if grep -qi microsoft /proc/version 2>/dev/null; then" & _
				" if command -v wslview >/dev/null 2>&1; then wslview " & u & ";" & _
				" elif command -v explorer.exe >/dev/null 2>&1; then explorer.exe " & u & ";" & _
				" elif [ -x /mnt/c/Windows/explorer.exe ]; then /mnt/c/Windows/explorer.exe " & u & ";" & _
				" else xdg-open " & u & "; fi;" & _
				" else xdg-open " & u & "; fi ) </dev/null >/dev/null 2>&1 &"
			Shell cmd
		#else
			cmd =  "start /b " & url
			PipeCmd "", cmd
		#endif
	End Sub
#endif

Function AddSession(ByRef FileName As WString) As Boolean
	'Dim As ExplorerElement Ptr ee
	If Not FileExists(FileName) Then
		MsgBox ML("File not found") & ": " & FileName
		Return False
	End If
	SessionOpened = True
	Dim As TreeNode Ptr tn
	AddMRUSession FileName
	Dim Buff As WString * 2048 ' for V1.07 Line Input not working fine
	Dim As WStringList Files
	Dim As Integer Fn = FreeFile_
	Dim Result As Integer = -1 '
	Result = Open(FileName For Input Encoding "utf-8" As #Fn)
	If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-16" As #Fn)
	If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-32" As #Fn)
	If Result <> 0 Then Result = Open(FileName For Input As #Fn)
	If Result = 0 Then
		Dim As WString Ptr filn
		Dim As Boolean bMain, bTabs
		Dim As Integer Pos1, n = 0
		MainNode = 0 '
		Dim CurrentPath As WString * 255
		CurrentPath = GetFolderName(FileName)
		Do Until EOF(Fn)
			Line Input #Fn, Buff
			If StartsWith(LCase(Buff), "[tabs]") Then
				bTabs = True
				n = 0
			ElseIf StartsWith(LCase(Buff), "file=") OrElse StartsWith(LCase(Buff), "*file=") Then
				Pos1 = InStr(Buff, "=")
				If Pos1 <> 0 Then
					n += 1
					bMain = StartsWith(Buff, "*")
					WLet(filn, Replace(Mid(Buff, Pos1 + 1), BackSlash, Slash))
					If CInt(InStr(*filn, ":") = 0) OrElse CInt(StartsWith(*filn, Slash)) Then
						WLetEx(filn, CurrentPath & *filn)
						If EndsWith(*filn, Slash) Then WLetEx(filn, Left(*filn, Len(*filn) - 1))
					End If
					Dim tn As TreeNode Ptr
					If bTabs Then
						Var tb = AddTab(*filn, , , Not bMain)
						If tb AndAlso tb->Index <> n - 1 Then ptabCode->ReorderTab(tb, n - 1, True)
					Else
						If EndsWith(LCase(*filn), ".vfp") Then
							tn = AddProject(*filn, @Files)
							If tn = 0 Then Continue Do
						ElseIf Len(Dir(*filn, fbDirectory)) Then
							tn = AddFolder(*filn)
							If tn = 0 Then Continue Do
						Else
							Var tb = AddTab(*filn)
							If tb Then tn = tb->tn
						End If
						If bMain Then
							SetMainNode tn
						End If
					End If
				End If
			End If
		Loop
		WDeAllocate(filn)
		If MainNode = 0 AndAlso tn > 0 Then SetMainNode tn ' For No MainFIle
		For i As Integer = 0 To Files.Count - 1
			ThreadCounter(ThreadCreate_(@LoadOnlyIncludeFiles, AddLoadPath(Files.Item(i)), LoadThreadStack))
		Next
		If ProjectAutoSuggestions Then
			For i As Integer = 0 To Files.Count - 1
				Var ecc = _New(EditControlContent)
				ecc->FileName = Files.Item(i)
				ecc->Globals = @Cast(ProjectElement Ptr, Files.Object(i))->Globals
				ecc->Tag = Files.Object(i)
				Cast(ProjectElement Ptr, Files.Object(i))->Contents.Add ecc
				ThreadCounter(ThreadCreate_(@LoadOnlyFilePathOverwriteWithContent, ecc, LoadThreadStack))
			Next
		End If
		CloseFile_(Fn)
		Return True
	End If
	CloseFile_(Fn)
	Return False
End Function

Sub OpenSession()
	Dim As OpenFileDialog OpenD
	OpenD.Filter = ML("VisualFBEditor Session") & " (*.vfs)|*.vfs|" & ML("All Files") & "|*.*|"
	If WGet(LastOpenPath) <> "" Then
		OpenD.InitialDir = *LastOpenPath
	Else
		OpenD.InitialDir = GetFullPath(*ProjectsPath)
	End If
	If Not OpenD.Execute Then Exit Sub
	'David Chang It is not allowed load two Sessions.
	For i As Integer = tvExplorer.Nodes.Count - 1 To 0 Step -1
		If tvExplorer.Nodes.Item(i)->ImageKey = "Project" Then
			CloseProject(tvExplorer.Nodes.Item(i))
		End If
	Next i
	WLet(LastOpenPath, GetFolderName(OpenD.FileName))
	AddSession OpenD.FileName
	WLet(RecentSession, OpenD.FileName)
	tpProject->SelectTab
	tpProject->Repaint
End Sub

Sub AddMRU(ByRef FileFolderName As WString, ByRef MRUFilesFolders As WStringList, miRecentFilesFolders As MenuItem Ptr, ByRef MRUType As String)
	Dim As UString FileFolderName_
	If AddRelativePathsToRecent Then
		FileFolderName_ = GetShortFileName(FileFolderName, ExePath & Slash & Slash)
	Else
		FileFolderName_ = FileFolderName
	End If
	Dim As Integer i = MRUFilesFolders.IndexOf(FileFolderName_)
	If i <> -1 Then MRUFilesFolders.Remove i
	MRUFilesFolders.Add FileFolderName_
	miRecentFilesFolders->Clear
	For i = 0 To MRUFilesFolders.Count - 1
		miRecentFilesFolders->Add(MRUFilesFolders.Item(i), "", MRUFilesFolders.Item(i), @mClickMRU, , i)
	Next
	miRecentFilesFolders->Add("-")
	miRecentFilesFolders->Add(ML("Clear Recently Opened"), "", "Clear" & MRUType, @mClickMRU)
	If miRecentFilesFolders->Enabled = False Then miRecentFilesFolders->Enabled = True
	
End Sub

Sub AddMRUAIChat(ByRef FileName As WString)
	Dim As UString FileName_
	If AddRelativePathsToRecent Then
		FileName_ = GetShortFileName(FileName, ExePath & Slash & Slash)
	Else
		FileName_ = FileName
	End If
	Dim As Integer i = MRUAIChat.IndexOf(FileName_)
	If i <> -1 Then MRUAIChat.Remove i
	MRUAIChat.Add FileName_
	miRecentAIChat->Clear
	For i = 0 To MRUAIChat.Count - 1
		miRecentAIChat->Add(MRUAIChat.Item(i), "", MRUAIChat.Item(i), @mClickAIChat, , i)
	Next
	miRecentAIChat->Add("-")
	miRecentAIChat->Add(ML("Clear Recently Opened"), "", "ClearAIChat", @mClickAIChat)
	If miRecentAIChat->Enabled = False Then miRecentAIChat->Enabled = True
End Sub

Sub AddMRUFile(ByRef FileName As WString)
	AddMRU FileName, MRUFiles, miRecentFiles, "Files"
End Sub

Sub AddMRUProject(ByRef FileName As WString)
	AddMRU FileName, MRUProjects, miRecentProjects, "Projects"
End Sub

Sub AddMRUFolder(ByRef FolderName As WString)
	AddMRU FolderName, MRUFolders, miRecentFolders, "Folders"
End Sub

Sub AddMRUSession(ByRef FileName As WString)
	AddMRU FileName, MRUSessions, miRecentSessions, "Sessions"
End Sub

Function FolderCopy(FromDir As UString, ToDir As UString) As Integer
	Dim As WString * 1024 f, fsrc, fdest
	Dim As UInteger Attr
	Dim As WStringList Folders
	MkDir ToDir
	f = Dir(FromDir & Slash & "*", fbReadOnly Or fbHidden Or fbSystem Or fbDirectory Or fbArchive, Attr)
	While f <> ""
		If (Attr And fbDirectory) <> 0 Then
			If f <> "." AndAlso f <> ".." Then Folders.Add FromDir & IIf(EndsWith(FromDir, Slash), "", Slash) & f
		Else
			#ifdef __USE_GTK__
				FileCopy FromDir & Slash & f, ToDir & Slash & f
			#else
				fsrc = FromDir & Slash & f
				fdest = ToDir & Slash & f
				CopyFileW @fsrc, @fdest, False
			#endif
		End If
		f = Dir(Attr)
	Wend
	For i As Integer = 0 To Folders.Count - 1
		FolderCopy Folders.Item(i), ToDir & Slash & GetFileName(Folders.Item(i))
	Next
	Folders.Clear
	Return 0
End Function

#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
	'Web and Android: Dir of the runtime finds no folders, the folder is opened with the C library
	Extern "C"
		Declare Function opendir_ Alias "opendir"(ByVal DirName As ZString Ptr) As Any Ptr
		Declare Function closedir_ Alias "closedir"(ByVal DirPtr As Any Ptr) As Long
	End Extern
#endif

Function FolderExists(ByRef FolderName As WString) As Boolean
	If Trim(FolderName)="" Then Return False
	#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
		Dim As String sFolderName = ToUtf8(FolderName)
		Dim As Any Ptr DirPtr = opendir_(StrPtr(sFolderName))
		If DirPtr = 0 Then Return False
		closedir_ DirPtr
		Return True
	#else
		'Linux: Dir marks the folders of other users as read-only and the ones starting with a dot as hidden, they are skipped without these bits in the mask
		Dim AttrTester As Integer, DirString As String
		DirString = Dir(FolderName, fbDirectory Or fbReadOnly Or fbHidden Or fbSystem, AttrTester)
		Return (AttrTester And fbDirectory) <> 0
	#endif
End Function

Sub AddNew(ByRef Template As WString = "")
	If EndsWith(LCase(Template), ".vfp") Then
		AddProject Template, , , True
	Else
		AddTab Template, True
	End If
End Sub

Sub OpenFiles(ByRef FileName As WString)
	If EndsWith(LCase(FileName), ".vfs") Then
		AddSession FileName
		WLet(RecentSession, FileName)
	ElseIf EndsWith(LCase(FileName), ".vfp") Then
		AddProject FileName
		WLet(RecentProject, FileName)
	ElseIf FolderExists(FileName) Then
		AddFolder FileName
		WLet(RecentFolder, FileName)
	ElseIf Trim(FileName)<>"" Then '
		If FileExists(FileName) Then AddMRUFile FileName
		AddTab FileName
		WLet(RecentFile, FileName)
	End If
	WLet(RecentFiles, FileName)
End Sub

Sub OpenProgram()
	Dim As OpenFileDialog OpenD
	If WGet(LastOpenPath) <> "" Then
		OpenD.InitialDir = *LastOpenPath
	Else
		OpenD.InitialDir = GetFullPath(*ProjectsPath)
	End If
	'  Add *.inc
	OpenD.Filter = ML("FreeBasic Files") & " (*.vfs, *.vfp, *.bas, *.frm, *.rpt, *.bi, *.inc, *.rc)|*.vfs;*.vfp;*.bas;*.frm;*.rpt;*.bi;*.inc;*.rc|" & ML("VisualFBEditor Project Group") & " (*.vfs)|*.vfs|" & ML("VisualFBEditor Project") & " (*.vfp)|*.vfp|" & ML("FreeBasic Module") & " (*.bas)|*.bas|" & ML("FreeBasic Form Module") & " (*.frm)|*.frm|" & ML("Report Module") & " (*.rpt)|*.rpt|" & ML("FreeBasic Include File") & " (*.bi)|*.bi|" & ML("Other Include File") & " (*.inc)|*.inc|" & ML("Resource File") & " (*.rc)|*.rc|" & ML("All Files") & "|*.*|"
	If OpenD.Execute Then
		WLet(LastOpenPath, GetFolderName(OpenD.FileName))
		OpenFiles(GetFullPath(OpenD.FileName))
	End If
	tpProject->SelectTab
End Sub

Function SaveSession(WithoutQuestion As Boolean = False) As Boolean
	Dim As ExplorerElement Ptr ee
	Dim As WString Ptr Temp, Temp2
	If WithoutQuestion Then
		SaveD.FileName = *RecentSession
	Else
		SaveD.Caption = ML("Save Session As")
		SaveD.Filter = ML("VisualFBEditor Session") & " (*.vfs)|*.vfs|"
		If WGet(LastOpenPath) <> "" Then
			SaveD.InitialDir = *LastOpenPath
		Else
			SaveD.InitialDir = GetFullPath(*ProjectsPath)
		End If
		If Not SaveD.Execute Then Return False
		WLet(LastOpenPath, GetFolderName(SaveD.FileName))
		WLet(RecentSession, *LastOpenPath)
		If FileExists(SaveD.FileName) AndAlso Not SaveDialogAsksOverwrite Then
			Select Case MsgBox(ML("Are you sure you want to overwrite the session") & "?" & WChr(13,10) & SaveD.FileName, "Visual FB Editor", mtWarning, btYesNo)
			Case mrYes:
			Case mrNo: Return SaveSession()
			End Select
		End If
	End If
	Dim As TreeNode Ptr tn1
	Dim As Integer p
	Dim As String Zv
	Dim As Integer Fn = FreeFile_
	Dim As TabWindow Ptr tb
	If Open(SaveD.FileName For Output Encoding "utf-8" As #Fn) = 0 Then
		For i As Integer = 0 To tvExplorer.Nodes.Count - 1
			tn1 = tvExplorer.Nodes.Item(i)
			ee = tn1->Tag
			If ee = 0 Then
				For j As Integer = 0 To TabPanels.Count - 1
					Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
					For i As Integer = 0 To ptabCode->TabCount - 1
						tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
						If tb AndAlso tb->tn = tn1 Then
							If tb->Modified Then
								'A new file without a name: on the automatic save of the session (closing) it is not asked here,
								'CloseSession asks it once
								If WithoutQuestion AndAlso InStr(tb->FileName, "/") = 0 AndAlso InStr(tb->FileName, "\") = 0 Then Continue For
								If (Not tb->Save) AndAlso Not FileExists(tb->FileName) Then
									Continue For
								End If
							End If
							Zv = IIf(tn1 = MainNode, "*", "")
							If StartsWith(tb->FileName & Slash, GetFolderName(SaveD.FileName)) Then
								Print #Fn, Zv & "File=" & Replace(Mid(tb->FileName, Len(GetFolderName(SaveD.FileName)) + 1), "\", "/")
							Else
								Print #Fn, Zv & "File=" & Replace(tb->FileName, "\", "/")
							End If
						End If
					Next i
				Next j
			Else
				Zv = IIf(tn1 = MainNode, "*", "")
				If StartsWith(*ee->FileName & Slash, GetFolderName(SaveD.FileName)) Then
					Print #Fn, Zv & "File=" & Replace(Mid(*ee->FileName, Len(GetFolderName(SaveD.FileName)) + 1), "\", "/")
				Else
					Print #Fn, Zv & "File=" & Replace(*ee->FileName, "\", "/")
				End If
			End If
		Next
		Print #Fn, "[Tabs]"
		For j As Integer = 0 To TabPanels.Count - 1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
			For i As Integer = 0 To ptabCode->TabCount - 1
				tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
				If tb Then
					If Not FileExists(tb->FileName) Then
						Continue For
					End If
					Zv = IIf(tb->IsSelected, "*", "")
					If StartsWith(tb->FileName & Slash, GetFolderName(SaveD.FileName)) Then
						Print #Fn, Zv & "File=" & Replace(Mid(tb->FileName, Len(GetFolderName(SaveD.FileName)) + 1), "\", "/")
					Else
						Print #Fn, Zv & "File=" & Replace(tb->FileName, "\", "/")
					End If
				End If
			Next i
		Next j
	End If
	CloseFile_(Fn)
	WDeAllocate(Temp)
	WDeAllocate(Temp2)
	Return True
End Function

Sub SetSaveDialogParameters(ByRef FileName As WString)
	pSaveD->Caption = ML("Save File As")
	pSaveD->Filter = ML("FreeBasic Module") & " (*.bas)|*.bas|" & ML("FreeBasic Include File") & " (*.bi)|*.bi|" & ML("Other Include File") & " (*.inc)|*.inc|" & ML("Form Module") & " (*.frm)|*.frm|" & ML("Report Module") & " (*.rpt)|*.rpt|" & ML("Resource File") & " (*.rc)|*.rc|" & ML("All Files") & "|*.*|"
	'GetFullPath: "./Projects" is in the folder of the IDE, not in the current directory
	Dim As WString * MAX_PATH Path = GetOSPath(GetFullPath(*ProjectsPath))
	If Not EnsureFolderExists(Path) Then
		MsgBox "Unable to create projects folder: " & Path
		Exit Sub
	End If
	If InStr(FileName, "/") = 0 AndAlso InStr(FileName, "\") = 0 Then
		If *LastOpenPath = "" Then
			pSaveD->InitialDir = Path
		Else
			pSaveD->InitialDir = *LastOpenPath
		End If
	Else
		pSaveD->InitialDir = GetFolderName(FileName)
	End If
	pSaveD->FileName = FileName
	If FileName = ML("Untitled") Then
		'pSaveD->FileName = FileName & ".bas"
		pSaveD->InitialDir = Path
		pSaveD->FilterIndex = 1
	ElseIf EndsWith(LCase(FileName), ".bas") Then
		pSaveD->FilterIndex = 1
	ElseIf EndsWith(LCase(FileName), ".bi") Then
		pSaveD->FilterIndex = 2
	ElseIf EndsWith(LCase(FileName), ".inc") Then
		pSaveD->FilterIndex = 3
	ElseIf (EndsWith(LCase(FileName), ".frm") OrElse EndsWith(LCase(FileName), ".rpt")) Then
		pSaveD->FilterIndex = 4
	ElseIf EndsWith(LCase(FileName), ".rc") Then
		pSaveD->FilterIndex = 5
	Else
		pSaveD->FileName = FileName
		pSaveD->FilterIndex = 6
	End If
End Sub

Function SaveProjectFile(ppe As ProjectElement Ptr, ee As ExplorerElement Ptr, tn As TreeNode Ptr) As Boolean
	If ppe = 0 OrElse ee = 0 OrElse tn = 0 Then Return False
	Dim As TabWindow Ptr tb = GetTabFromTn(tn)
	If tb <> 0 Then
		If tb->Modified Then Return tb->Save
	ElseIf InStr(WGet(ee->FileName), "\") = 0 AndAlso InStr(WGet(ee->FileName), "/") = 0 Then
		SetSaveDialogParameters(WGet(ee->FileName))
		Do
			If pSaveD->Execute Then
				WLet(LastOpenPath, GetFolderName(pSaveD->FileName))
				If FileExists(pSaveD->FileName) AndAlso Not SaveDialogAsksOverwrite Then
					Select Case MsgBox(ML("Want to replace the file") & " """ & pSaveD->FileName & """?", App.Title, mtWarning, btYesNoCancel)
					Case mrYes: Exit Do
					Case mrCancel: Return False
					Case mrNo:
					End Select
				Else
					Exit Do
				End If
			Else
				Return False
			End If
		Loop
		If WGet(ppe->MainFileName) = WGet(ee->FileName) Then WLet(ppe->MainFileName, pSaveD->FileName)
		If WGet(ppe->ResourceFileName) = WGet(ee->FileName) Then WLet(ppe->ResourceFileName, pSaveD->FileName)
		If WGet(ppe->IconResourceFileName) = WGet(ee->FileName) Then WLet(ppe->IconResourceFileName, pSaveD->FileName)
		If WGet(ppe->BatchCompilationFileNameWindows) = WGet(ee->FileName) Then WLet(ppe->BatchCompilationFileNameWindows, pSaveD->FileName)
		If WGet(ppe->BatchCompilationFileNameLinux) = WGet(ee->FileName) Then WLet(ppe->BatchCompilationFileNameLinux, pSaveD->FileName)
		WLet(ee->FileName, pSaveD->FileName)
		tn->Text = GetFileName(*ee->FileName)
		If WGet(ee->TemplateFileName) <> "" Then FileCopy WGet(ee->TemplateFileName), WGet(ee->FileName)
	End If
	Return True
End Function

Function SaveProject(ByRef tnP As TreeNode Ptr, bWithQuestion As Boolean = False) As Boolean
	If tnP = 0 Then MsgBox(ML("Project not selected!")): Return True
	Dim As TreeNode Ptr tnPr = GetParentNode(tnP)
	If tnPr = 0 Then Return True
	Dim As ExplorerElement Ptr ee
	Dim As ProjectElement Ptr ppe
	ppe = tnPr->Tag
	If tnPr->ImageKey <> "Project" AndAlso tnPr->ImageKey <> "Opened" Then MsgBox(ML("Project not selected!")): Return True
	If CInt(ppe = 0) OrElse CInt(InStr(WGet(ppe->FileName), "\") = 0 AndAlso InStr(WGet(ppe->FileName), "/") = 0) OrElse CInt(bWithQuestion) Then
		SaveD.Caption = ML("Save Project As")
		SaveD.InitialDir = GetFullPath(*ProjectsPath)
		If ppe <> 0 Then
			SaveD.FileName = WGet(ppe->FileName)
			'			If InStr(WGet(ppe->FileName), "\") = 0 AndAlso InStr(WGet(ppe->FileName), "\") = 0 Then
			'				SaveD.FileName = WGet(ppe->FileName) & ".vfp"
			'			Else
			'				SaveD.FileName = WGet(ppe->FileName)
			'			End If
		End If
		SaveD.Filter = ML("VisualFBEditor Project") & " (*.vfp)|*.vfp|"
		If Not SaveD.Execute Then Return False
		WLet(LastOpenPath, GetFolderName(SaveD.FileName))
		If FileExists(SaveD.FileName) AndAlso Not SaveDialogAsksOverwrite Then
			Select Case MsgBox(ML("Are you sure you want to overwrite the project") & "?" & WChr(13,10) & SaveD.FileName, "Visual FB Editor", mtWarning, btYesNo)
			Case mrYes:
			Case mrNo: Return SaveProject(tnPr, bWithQuestion)
			End Select
		End If
		If ppe = 0 Then ppe = _New( ProjectElement)
		WLet(ppe->FileName, SaveD.FileName)
		AddMRUProject SaveD.FileName
	End If
	Dim As TreeNode Ptr tn1, tn2
	Dim As String Zv = "*"
	For i As Integer = 0 To tnPr->Nodes.Count - 1
		tn1 = tnPr->Nodes.Item(i)
		ee = tn1->Tag
		If ee <> 0 Then
			If Not SaveProjectFile(ppe, ee, tn1) Then Return False
		ElseIf tn1->Nodes.Count > 0 Then
			For j As Integer = 0 To tn1->Nodes.Count - 1
				tn2 = tn1->Nodes.Item(j)
				ee = tn2->Tag
				If ee <> 0 Then
					If Not SaveProjectFile(ppe, ee, tn2) Then Return False
				End If
			Next
		End If
	Next
	Dim As Integer Fn = FreeFile_
	If Not EndsWith(LCase(*ppe->FileName), ".vfp") Then
		Open *ppe->FileName & "/" & GetFileName(*ppe->FileName) & ".vfp" For Output Encoding "utf-8" As #Fn
		For i As Integer = 0 To ppe->Files.Count - 1
			Zv = IIf(ppe AndAlso (ppe->Files.Item(i) = *ppe->MainFileName OrElse ppe->Files.Item(i) = *ppe->ResourceFileName OrElse ppe->Files.Item(i) = *ppe->IconResourceFileName OrElse ppe->Files.Item(i) = *ppe->BatchCompilationFileNameWindows OrElse ppe->Files.Item(i) = *ppe->BatchCompilationFileNameLinux), "*", "")
			If StartsWith(ppe->Files.Item(i), *ppe->FileName & "\") Then
				Print #Fn, Zv & "File=" & Replace(Mid(ppe->Files.Item(i), Len(*ppe->FileName & "\") + 1), "\", "/")
			Else
				Print #Fn, Zv & "File=" & ppe->Files.Item(i)
			End If
		Next
	Else
		Open *ppe->FileName For Output Encoding "utf-8" As #Fn
		For i As Integer = 0 To tnPr->Nodes.Count - 1
			tn1 = tnPr->Nodes.Item(i)
			ee = tn1->Tag
			If ee <> 0 Then
				Zv = IIf(ppe AndAlso (*ee->FileName = *ppe->MainFileName OrElse *ee->FileName = *ppe->ResourceFileName OrElse *ee->FileName = *ppe->IconResourceFileName OrElse *ee->FileName = *ppe->BatchCompilationFileNameWindows OrElse *ee->FileName = *ppe->BatchCompilationFileNameLinux), "*", "")
				If StartsWith(*ee->FileName, GetFolderName(*ppe->FileName)) Then
					Print #Fn, Zv & "File=" & Replace(Mid(*ee->FileName, Len(GetFolderName(*ppe->FileName)) + 1), "\", "/")
				Else
					Print #Fn, Zv & "File=" & *ee->FileName
				End If
			ElseIf tn1->Nodes.Count > 0 Then
				For j As Integer = 0 To tn1->Nodes.Count - 1
					tn2 = tn1->Nodes.Item(j)
					ee = tn2->Tag
					If ee <> 0 Then
						Zv = IIf(ppe AndAlso (*ee->FileName = *ppe->MainFileName OrElse *ee->FileName = *ppe->ResourceFileName OrElse *ee->FileName = *ppe->IconResourceFileName OrElse *ee->FileName = *ppe->BatchCompilationFileNameWindows OrElse *ee->FileName = *ppe->BatchCompilationFileNameLinux), "*", "")
						If StartsWith(Replace(*ee->FileName, "\", "/"), Replace(GetFolderName(*ppe->FileName), "\", "/")) Then
							Print #Fn, Zv & "File=" & Replace(Mid(*ee->FileName, Len(GetFolderName(*ppe->FileName)) + 1), "\", "/")
						Else
							Print #Fn, Zv & "File=" & *ee->FileName
						End If
					End If
				Next
			End If
		Next
	End If
	Print #Fn, "ProjectType=" & ppe->ProjectType
	Print #Fn, "Subsystem=" & ppe->Subsystem
	Print #Fn, "ProjectName=""" & *ppe->ProjectName & """"
	Print #Fn, "HelpFileName=""" & *ppe->HelpFileName & """"
	Print #Fn, "ProjectDescription=""" & *ppe->ProjectDescription & """"
	Print #Fn, "PassAllModuleFilesToCompiler=" & ppe->PassAllModuleFilesToCompiler
	Print #Fn, "OpenProjectAsFolder=" & ppe->OpenProjectAsFolder
	Print #Fn, "MajorVersion=" & ppe->MajorVersion
	Print #Fn, "MinorVersion=" & ppe->MinorVersion
	Print #Fn, "RevisionVersion=" & ppe->RevisionVersion
	Print #Fn, "BuildVersion=" & ppe->BuildVersion
	Print #Fn, "AutoIncrementVersion=" & ppe->AutoIncrementVersion
	Print #Fn, "ApplicationTitle=""" & *ppe->ApplicationTitle & """"
	Print #Fn, "ApplicationIcon=""" & *ppe->ApplicationIcon & """"
	Print #Fn, "Manifest=" & ppe->Manifest
	Print #Fn, "RunAsAdministrator=" & ppe->RunAsAdministrator
	Print #Fn, "CompanyName=""" & *ppe->CompanyName & """"
	Print #Fn, "FileDescription=""" & *ppe->FileDescription & """"
	Print #Fn, "InternalName=""" & *ppe->InternalName & """"
	Print #Fn, "LegalCopyright=""" & *ppe->LegalCopyright & """"
	Print #Fn, "LegalTrademarks=""" & *ppe->LegalTrademarks & """"
	Print #Fn, "OriginalFilename=""" & *ppe->OriginalFilename & """"
	Print #Fn, "ProductName=""" & *ppe->ProductName & """"
	Print #Fn, "CompileTo=" & ppe->CompileTo
	Print #Fn, "OptimizationLevel=" & ppe->OptimizationLevel
	Print #Fn, "OptimizationFastCode=" & ppe->OptimizationFastCode
	Print #Fn, "OptimizationSmallCode=" & ppe->OptimizationSmallCode
	Print #Fn, "CompilationArguments32Windows=""" & *ppe->CompilationArguments32Windows & """"
	Print #Fn, "CompilationArguments64Windows=""" & *ppe->CompilationArguments64Windows & """"
	Print #Fn, "CompilationArguments32Linux=""" & *ppe->CompilationArguments32Linux & """"
	Print #Fn, "CompilationArguments64Linux=""" & *ppe->CompilationArguments64Linux & """"
	Print #Fn, "CompilerPath=""" & *ppe->CompilerPath & """"
	Print #Fn, "CommandLineArguments=""" & *ppe->CommandLineArguments & """"
	Print #Fn, "CreateDebugInfo=" & ppe->CreateDebugInfo
	Print #Fn, "AndroidSDKLocation=""" & *ppe->AndroidSDKLocation & """"
	Print #Fn, "AndroidNDKLocation=""" & *ppe->AndroidNDKLocation & """"
	Print #Fn, "JDKLocation=""" & *ppe->JDKLocation & """"
	For i As Integer = 0 To ppe->Components.Count - 1
		Print #Fn, "ControlLibrary=""" & Replace(ppe->Components.Item(i), "\", "/") & """"
	Next
	For i As Integer = 0 To ppe->IncludePaths.Count - 1
		Print #Fn, "IncludePath=""" & Replace(ppe->IncludePaths.Item(i), "\", "/") & """"
	Next
	For i As Integer = 0 To ppe->LibraryPaths.Count - 1
		Print #Fn, "LibraryPath=""" & Replace(ppe->LibraryPaths.Item(i), "\", "/") & """"
	Next
	'Dim As Library Ptr CtlLibrary
	'For i As Integer = 0 To ControlLibraries.Count - 1
	'	CtlLibrary = ControlLibraries.Item(i)
	'	If CtlLibrary->Enabled Then
	'		Print #Fn, "ControlLibrary=""" & Replace(GetFolderName(CtlLibrary->Path, False), "\", "/") & """"
	'	End If
	'Next
	CloseFile_(Fn)
	'Else
	'	MsgBox ML("Save file failure!") & Chr(13,10) & *ppe->FileName
	'End If
	If tnPr->Text <> GetFileName(WGet(ppe->FileName)) Then tnPr->Text = GetFileName(WGet(ppe->FileName))
	If tnPr = MainNode Then lblLeft.Text = ML("Main Project") & ": " & MainNode->Text
	tnPr->Tag = ppe
	Return True
End Function

Sub SaveAll()
	Dim tb As TabWindow Ptr
	For j As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If tb->Modified Then tb->Save
		Next i
	Next j
	For i As Integer = 0 To tvExplorer.Nodes.Count - 1
		If tvExplorer.Nodes.Item(i)->ImageKey = "Project" Then
			SaveProject tvExplorer.Nodes.Item(i)
		End If
	Next i
End Sub

Function SaveAllBeforeCompile() As Boolean
	If AutoSaveBeforeCompiling = 1 Then
		Dim As ProjectElement Ptr Project
		Dim As TreeNode Ptr ProjectNode
		GetMainFile(AutoSaveBeforeCompiling, Project, ProjectNode)
		If MainFileSaveCancelled Then Return False 'Cancel in Save As: not asked again by Compile
		If ProjectNode <> 0 Then SaveProject(ProjectNode)
	ElseIf AutoSaveBeforeCompiling = 2 Then
		'the main file first: Cancel in its Save As stops (else Compile asks it again)
		GetMainFile(True)
		If MainFileSaveCancelled Then Return False
		SaveAll
	ElseIf AutoSaveBeforeCompiling = 3 Then
		Dim tnP As TreeNode Ptr
		Dim As TreeNode Ptr tn
		Dim As TabWindow Ptr tb
		Dim Index As Integer
		With *pfSave
			.lstFiles.Clear
			For i As Integer = tvExplorer.Nodes.Count - 1 To 0 Step -1
				tn = tvExplorer.Nodes.Item(i)
				If CInt(tn->ImageKey = "Project") AndAlso EndsWith(tn->Text, "*") Then
					.lstFiles.AddItem tn->Text, tn
				End If
			Next i
			For j As Integer = TabPanels.Count - 1 To 0 Step - 1
				Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
				For i As Integer = ptabCode->TabCount - 1 To 0 Step -1
					tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
					If tb->Modified Then
						tnP = tb->ptn
						Index = .lstFiles.IndexOfData(tnP)
						If Index <> -1 Then
							.lstFiles.InsertItem Index + 1, WSpace(2) & tb->Caption, tb
						Else
							.lstFiles.AddItem tb->Caption, tb
						End If
					End If
				Next i
			Next j
			If .lstFiles.ItemCount > 0 Then
				.lstFiles.SelectAll
				Select Case .ShowModal(*pfrmMain)
				Case ModalResults.Yes
					For i As Integer = .lstFiles.ItemCount - 1 To 0 Step -1
						If .lstFiles.Selected(i) Then
							If tvExplorer.Nodes.Contains(.lstFiles.ItemData(i)) Then
								If Not SaveProject(.lstFiles.ItemData(i)) Then Return False
							Else
								If Not Cast(TabWindow Ptr, .lstFiles.ItemData(i))->Save Then Return False
							End If
						End If
					Next
				Case ModalResults.No
				Case ModalResults.Cancel: Return False
				End Select
			End If
		End With
	End If
	Return True
End Function

Sub PrintThis()
	#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
		'Web: the pages of the code (Document_PrintPage) are printed by the print dialog of the browser (Android: of the system)
		Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb = 0 Then Exit Sub
		With *PrintPreviewD.Document
			.DocumentName = GetFileName(tb->FileName)
			.Repaint
			.Print
		End With
	#else
		PrintD.Execute
	#endif
End Sub

Sub PrintPreview()
	PrintPreviewD.Execute
End Sub

Sub PageSetup()
	#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
		'Web and Android: the paper and the orientation of Page Setup are the ones of the pages of Print and Print Preview
		If PageSetupD.Execute Then
			PrintPreviewD.Document->PrinterSettings.PageSize = PageSetupD.PaperSize
			PrintPreviewD.Document->PrinterSettings.Orientation = PageSetupD.Orientation
		End If
	#else
		PageSetupD.Execute
	#endif
End Sub

Sub CloseAllTabs(WithoutCurrent As Boolean = False)
	Dim tb As TabWindow Ptr
	Dim j As Integer = ptabCode->SelectedTabIndex
	For jj As Integer = TabPanels.Count - 1 To 0 Step -1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
		For i As Long = ptabCode->TabCount - 1 To 0 Step -1
			If WithoutCurrent Then
				If i = j Then Continue For
			End If
			tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
			CloseTab(tb)
		Next i
	Next jj
End Sub

Function CloseSession() As Boolean
	#ifndef __USE_GTK__
		If prun AndAlso kill_process(ML("Trying to launch but debuggee still running")) = False Then
			Return False
		End If
	#endif
	Dim tb As TabWindow Ptr
	Dim tn As TreeNode Ptr
	Dim tnP As TreeNode Ptr
	Dim Index As Integer
	#ifdef __USE_EXTERNAL_DEBUGGERS__
		If DbgActive Then DbgEnd
	#endif
	#if Not (defined(__FB_WIN32__) AndAlso defined(__USE_GTK__))
		If iFlagStartDebug = 1 Then
			NewCommand = !"q\n"
			MutexUnlock tlockGDB
		End If
	#endif
	With *pfSave
		.lstFiles.Clear
		For i As Integer = tvExplorer.Nodes.Count - 1 To 0 Step -1
			tn = tvExplorer.Nodes.Item(i)
			If CInt(tn->ImageKey = "Project") AndAlso EndsWith(tn->Text, "*") Then
				.lstFiles.AddItem tn->Text, tn
			End If
			'If CInt(tn->ImageKey = "Project") AndAlso CInt(Not CloseProject(tn)) Then Action = 0: Return
		Next i
		For j As Integer = TabPanels.Count - 1 To 0 Step -1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
			For i As Integer = ptabCode->TabCount - 1 To 0 Step -1
				tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
				If tb->Modified Then
					tnP = tb->ptn
					Index = .lstFiles.IndexOfData(tnP)
					If Index <> -1 Then
						.lstFiles.InsertItem Index + 1, WSpace(2) & tb->Caption, tb
					Else
						.lstFiles.AddItem tb->Caption, tb
					End If
				End If
			Next i
		Next j
		If .lstFiles.ItemCount > 0 Then
			.lstFiles.SelectAll
			Select Case .ShowModal(*pfrmMain)
			Case ModalResults.Yes
				For i As Integer = .SelectedItems.Count - 1 To 0 Step -1
					If tvExplorer.Nodes.Contains(.SelectedItems.Item(i)) Then
						If Not SaveProject(.SelectedItems.Item(i)) Then Return False
					Else
						If Not Cast(TabWindow Ptr, .SelectedItems.Item(i))->Save Then Return False
					End If
				Next
			Case ModalResults.No
			Case ModalResults.Cancel: Return False
			End Select
		End If
	End With
	For j As Integer = TabPanels.Count - 1 To 0 Step -1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = ptabCode->TabCount - 1 To 0 Step -1
			tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
			CloseTab(tb, True)
		Next i
	Next j
	For i As Integer = tvExplorer.Nodes.Count - 1 To 0 Step -1
		tn = tvExplorer.Nodes.Item(i)
		If CInt(tn->ImageKey = "Project") Then CloseProject(tn, True)
	Next i
	Return True
End Function

Sub RunHelp(Param As Any Ptr)
	Type HH_AKLINK
		cbStruct     As Long         ' int       cbStruct;     // sizeof this structure
		fReserved    As Boolean      ' BOOL      fReserved;    // must be FALSE (really!)
		pszKeywords  As WString Ptr  ' LPCTSTR   pszKeywords;  // semi-colon separated keywords
		pszUrl       As WString Ptr  ' LPCTSTR   pszUrl;       // URL to jump to if no keywords found (may be NULL)
		pszMsgText   As WString Ptr  ' LPCTSTR   pszMsgText;   // Message text to display in MessageBox if pszUrl is NULL and no keyword match
		pszMsgTitle  As WString Ptr  ' LPCTSTR   pszMsgTitle;  // Message text to display in MessageBox if pszUrl is NULL and no keyword match
		pszWindow    As WString Ptr  ' LPCTSTR   pszWindow;    // Window to display URL in
		fIndexOnFail As Boolean      ' BOOL      fIndexOnFail; // Displays index if keyword lookup fails.
	End Type
	#define HH_DISPLAY_TOPIC   0000
	#define HH_DISPLAY_TOC     0001
	#define HH_KEYWORD_LOOKUP  0013
	#define HH_HELP_CONTEXT    0015
	Dim As UString CurrentHelpPath
	Dim As Integer IndexDefault
	Var tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If Param <> 0 Then CurrentHelpPath = Cast(HelpOptions Ptr, Param)->CurrentPath
	If CurrentHelpPath = "" Then
		IndexDefault = Helps.IndexOfKey(*DefaultHelp)
		CurrentHelpPath = *HelpPath
	End If
	CurrentHelpPath = GetFullPath(CurrentHelpPath)
	If Not FileExists(CurrentHelpPath) Then
		ThreadsEnter()
		ShowMessages ML("File") & " " & CurrentHelpPath & " " & ML("not found")
		ThreadsLeave()
	Else
		#ifdef __USE_GTK__
			Dim As WString * MAX_PATH wszKeyword
			If Param <> 0 Then wszKeyword = Cast(HelpOptions Ptr, Param)->CurrentWord
			If wszKeyword = "" AndAlso Param = 0 AndAlso tb <> 0 Then wszKeyword = tb->txtCode.GetWordAtCursor
			If wszKeyword = "" Then
				PipeCmd "", ExePath & "/CHMVIEW " & CurrentHelpPath, False
			Else
				PipeCmd "", ExePath & "/CHMVIEW " & CurrentHelpPath & " -k " & wszKeyword, False
			End If
		#endif
	End If
	#ifndef __USE_GTK__
		Dim As WString * MAX_PATH wszKeyword, wszKeywordUpper
		Dim As Boolean bFind
		Dim As Any Ptr gpHelpLib
		Dim HtmlHelpW As Function (ByVal hwndCaller As HWND, _
		ByVal pswzFile As WString Ptr, _
		ByVal uCommand As UINT, _
		ByVal dwData As DWORD_PTR _
		) As HWND
		gpHelpLib = DyLibLoad( "hhctrl.ocx" )
		HtmlHelpW = DyLibSymbol( gpHelpLib, "HtmlHelpW")
		If HtmlHelpW <> 0 Then
			If Param <> 0 Then wszKeyword = Cast(HelpOptions Ptr, Param)->CurrentWord
			If wszKeyword = "" AndAlso Param = 0 AndAlso tb <> 0 Then wszKeyword = tb->txtCode.GetWordAtCursor
			If wszKeyword = "" Then
				HtmlHelpW(0, CurrentHelpPath, HH_DISPLAY_TOC, NULL)
			Else
				wszKeywordUpper = UCase(wszKeyword)
				For i As Integer = -1 To Helps.Count - 1
					If i = IndexDefault Then Continue For
					If i = -1 Then
						CurrentHelpPath = GetFullPath(*HelpPath)
					Else
						CurrentHelpPath = GetFullPath(Helps.Item(i)->Text)
					End If
					If FileExists(CurrentHelpPath) Then
						Dim li As HH_AKLINK
						For j As Integer = 1 To 2
							With li
								.cbStruct     = SizeOf(HH_AKLINK)
								.fReserved    = False
								If j = 1 Then
									.pszKeywords  = @wszKeyword
								Else
									.pszKeywords  = @wszKeywordUpper
								End If
								.pszUrl       = NULL
								.pszMsgText   = NULL
								.pszMsgTitle  = NULL
								.pszWindow    = NULL
								.fIndexOnFail = False
							End With
							If HtmlHelpW(0, CurrentHelpPath, HH_KEYWORD_LOOKUP, Cast(DWORD_PTR, @li)) <> 0 Then
								bFind = True
								Exit For, For
							End If
						Next
					End If
				Next
				If Not bFind Then HtmlHelpW(0, *HelpPath, HH_DISPLAY_TOC, NULL) 'MsgBox ML("Keyword") & " """ & wszKeyword & """ " & ML("not found in Help") & "!"
			End If
			'DyLibFree(gpHelpLib)
		End If
	#endif
End Sub

Sub NewProject()
	If pfTemplates->ShowModal(frmMain) = ModalResults.OK Then
		If pfTemplates->SelectedFolder <> "" Then
			AddFolder pfTemplates->SelectedFolder
		ElseIf pfTemplates->SelectedTemplate <> "" Then
			AddNew pfTemplates->SelectedTemplate
		ElseIf pfTemplates->SelectedFile <> "" Then
			OpenFiles pfTemplates->SelectedFile
		End If
	End If
End Sub

Function ContainsFileName(tn As TreeNode Ptr, ByRef FileName As WString) As Boolean
	Dim As ExplorerElement Ptr ee
	For i As Integer = 0 To tn->Nodes.Count - 1
		ee = tn->Nodes.Item(i)->Tag
		If ee <> 0 Then
			'
			If LCase(*ee->FileName) = LCase(Replace(FileName,"\","/")) OrElse LCase(*ee->FileName) = LCase(Replace(FileName,"/","\")) Then
				Return True
			End If
		End If
	Next
	Return False
End Function

Sub AddFromTemplate(ByRef Template As WString)
	Dim As TreeNode Ptr ptn, tn1, tn3, tnSelecte
	tnSelecte = tvExplorer.SelectedNode
	If tnSelecte <> 0 Then
		ptn = GetParentNode(tnSelecte)
		If ptn->ImageKey = "Project" OrElse ptn->ImageKey = "Opened" Then
			If ptn->ImageKey = "Opened" Then
				Dim As String tmpKeyStr = " @Sub @StandartTypes @Property @Enum @EnumItem @Type @Function @Opened "
				If InStr(tmpKeyStr, " @" & tnSelecte->ImageKey & " ") Then
					tn1 = IIf(tnSelecte->ParentNode->ImageKey = tnSelecte->ImageKey, tnSelecte->ParentNode->ParentNode , tnSelecte->ParentNode)
				Else
					tn1 = tnSelecte
				End If
				If tnSelecte->ImageKey <> "Opened" Then tn1 = tn1->ParentNode
			Else
				tn1 = GetTreeNodeChild(ptn, Template)
			End If
			Dim As String IconName = GetIconName(Template)
			Dim As UString FileName = Replace(GetFileName(Template), " ", "")
			Dim As UString FileExt
			Dim As ExplorerElement Ptr ee
			Dim Pos1 As Integer = InStrRev(FileName, ".")
			If Pos1 > 0 Then
				FileExt = Mid(FileName, Pos1)
				FileName = Left(FileName, Pos1 - 1)
			End If
			Dim NewName As UString
			Dim As Integer n = 0
			Do
				n = n + 1
				NewName = FileName & Str(n) & FileExt
			Loop While tn1->Nodes.Contains(*NewName.vptr) OrElse tn1->Nodes.Contains(WStr(NewName & "*"))
			tn3 = tn1->Nodes.Add(NewName & "*", , , IconName, IconName, True)
			ee = _New( ExplorerElement)
			WLet(ee->FileName, NewName)
			WLet(ee->TemplateFileName, Template)
			tn3->Tag = ee
			If Not EndsWith(ptn->Text, "*") Then ptn->Text = ptn->Text & "*"
			If Not ptn->IsExpanded Then ptn->Expand
			If Not tn1->IsExpanded Then tn1->Expand
			tn3->SelectItem
			AddTab *ee->TemplateFileName, True, tn3
		End If
	End If
	If tn3 = 0 Then AddNew Template
End Sub

Sub AddFromTemplates
	pfTemplates->OnlyFiles = True
	If pfTemplates->ShowModal(frmMain) = ModalResults.OK Then
		AddFromTemplate pfTemplates->SelectedTemplate
	End If
End Sub

Sub AddFilesToProject
	Dim As TreeNode Ptr ptn, tn3
	Dim As ExplorerElement Ptr ee
	If tvExplorer.SelectedNode <> 0 Then
		ptn = GetParentNode(tvExplorer.SelectedNode)
		If ptn->ImageKey <> "Project" Then ptn = 0
	End If
	Dim OpenD As OpenFileDialog
	OpenD.Options.Include ofOldStyleDialog
	OpenD.MultiSelect = True
	OpenD.Filter = ML("FreeBasic Files") & " (*.vfp, *.bas, *.frm, *.rpt, *.bi, *.inc; *.rc)|*.vfp;*.bas;*.frm;*.rpt;*.bi;*.inc;*.rc|" & ML("VisualFBEditor Project") & " (*.vfp)|*.vfp|" & ML("FreeBasic Module") & " (*.bas)|*.bas|" & ML("FreeBasic Include File") & " (*.bi)|*.bi|" & ML("Other Include File") & " (*.inc)|*.inc|" & ML("Form Module") & " (*.frm)|*.frm|" & ML("Report Module") & " (*.rpt)|*.rpt|" & ML("Resource File") & " (*.rc)|*.rc|" & ML("All Files") & "|*.*|"
	If OpenD.Execute Then
		Dim tn1 As TreeNode Ptr
		For i As Integer = 0 To OpenD.FileNames.Count - 1
			If ptn <> 0 Then
				tn1 = GetTreeNodeChild(ptn, OpenD.FileNames.Item(i))
				If ContainsFileName(tn1, OpenD.FileNames.Item(i)) Then Continue For
				Dim As String IconName = GetIconName(OpenD.FileNames.Item(i))
				tn3 = tn1->Nodes.Add(GetFileName(OpenD.FileNames.Item(i)), , , IconName, IconName, True)
				ee = _New( ExplorerElement)
				WLet(ee->FileName, OpenD.FileNames.Item(i))
				tn3->Tag = ee
				'tn1->Expand
			Else
				OpenFiles OpenD.FileNames.Item(i)
			End If
		Next
		If ptn <> 0 Then
			If Not EndsWith(ptn->Text, "*") Then ptn->Text = ptn->Text & "*"
			If ptn->Nodes.Count > 0 Then
				If Not ptn->IsExpanded Then ptn->Expand
				For i As Integer = 0 To ptn->Nodes.Count - 1
					If CInt(ptn->Nodes.Item(i)->Nodes.Count > 0) Then ptn->Nodes.Item(i)->Expand
				Next
				'pfProjectProperties->RefreshProperties
			End If
		End If
	End If
End Sub

Dim Shared g_bAllowLabelEdit As Boolean
Sub RenameFile
	If tvExplorer.SelectedNode = 0 Then Exit Sub
	g_bAllowLabelEdit = True
	tvExplorer.SelectedNode->EditLabel
End Sub

'The path of the file of the node in the project tree, "" for the other nodes (project, folder, Sub) and for a file which is not saved yet
Function GetNodeFile(tn As TreeNode Ptr) As UString
	If tn = 0 OrElse tn->Tag = 0 Then Return ""
	Dim As ExplorerElement Ptr ee = tn->Tag
	If *ee Is ProjectElement OrElse InStr(" Sub StandartTypes Property Enum EnumItem Type Function Opened ", " " & tn->ImageKey & " ") > 0 Then Return ""
	If InStr(WGet(ee->FileName), Any "\/") = 0 Then Return ""
	Dim As UString sFile = GetFullPath(*ee->FileName)
	If FolderExists(sFile) OrElse Not FileExists(sFile) Then Return ""
	Return sFile
End Function

'Deletes the file of the selected node from the disk and removes the node. A copy is kept in the temporary folder
Sub DeleteFileFromDisk
	Dim As TreeNode Ptr tn = tvExplorer.SelectedNode
	Dim As UString sFile = GetNodeFile(tn)
	If sFile = "" Then Exit Sub
	If MsgBox(ML("Are you sure you want to delete the file from the disk?") & WChr(13, 10) & sFile & WChr(13, 10, 13, 10) & ML("A copy of the file is kept in the temporary folder."), "Visual FB Editor", mtWarning, btYesNo) <> mrYes Then Exit Sub
	Dim As TreeNode Ptr ptn = GetParentNode(tn)
	Dim As Boolean bRoot = tn->ParentNode = 0
	Dim As TabWindow Ptr tb = GetTabFromTn(tn)
	If tb <> 0 AndAlso Not CloseTab(tb) Then Exit Sub
	Dim As UString TempFile = GetUserTempPath(GetFileName(sFile))
	If TempFile = "" Then Exit Sub
	If Not CopyFileToPath(sFile, TempFile, True) Then
		MsgBox "Unable to move file to temporary storage: " & TempFile
		Exit Sub
	End If
	If Not DeleteFileFromPath(sFile) Then
		MsgBox ML("Unable to delete the file") & ": " & sFile, , mtError
		Exit Sub
	End If
	If bRoot Then
		'The node of a separate file is removed with its tab
		If tvExplorer.Nodes.IndexOf(tn) <> -1 Then
			If MainNode = tn Then MainNode = 0
			tvExplorer.Nodes.Remove tvExplorer.Nodes.IndexOf(tn)
		End If
	Else
		If ptn->ImageKey = "Project" AndAlso Not EndsWith(ptn->Text, "*") Then ptn->Text = ptn->Text & "*"
		tn->ParentNode->Nodes.Remove tn->ParentNode->Nodes.IndexOf(tn)
	End If
End Sub

Sub RemoveFileFromProject
	If tvExplorer.SelectedNode = 0 Then Exit Sub
	'	If tvExplorer.SelectedNode->Tag = 0 Then Exit Sub
	'	If tvExplorer.SelectedNode->ParentNode = 0 Then Exit Sub
	Dim tn As TreeNode Ptr = tvExplorer.SelectedNode
	Dim As TreeNode Ptr ptn
	ptn = GetParentNode(tn)
	If ptn->ImageKey <> "Project" Then
		'The files of an opened folder are shown from the disk: they are removed only with the file
		If ptn->ImageKey = "Opened" AndAlso GetNodeFile(tn) <> "" Then
			DeleteFileFromDisk
			Exit Sub
		End If
		ptn = 0
	End If
	Dim tb As TabWindow Ptr
	For j As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If tb->ptn = ptn Then
				If Not CloseTab(tb) Then Exit Sub
				Exit For
			End If
		Next i
	Next j
	For j As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If tb->tn = tn Then
				If Not CloseTab(tb) Then Exit Sub
				Exit For
			End If
		Next i
	Next j
	If ptn <> 0 Then
		If Not EndsWith(ptn->Text, "*") Then ptn->Text = ptn->Text & "*"
	End If
	If tn->ParentNode <> 0 Then
		If tn->ParentNode->Nodes.IndexOf(tn) <> -1 Then tn->ParentNode->Nodes.Remove tn->ParentNode->Nodes.IndexOf(tn)
	ElseIf tn->ImageKey = "Project" Then
		CloseProject tn
	End If
	'pfProjectProperties->RefreshProperties
End Sub

Sub OpenProjectFolder
	Dim As TreeNode Ptr ptn, tnSelect = tvExplorer.SelectedNode
	If tnSelect = 0 Then Exit Sub
	ptn = GetParentNode(tnSelect)
	If ptn = 0 Then Exit Sub
	If ptn->ImageKey = "Opened" Then
		Dim As String tmpKeyStr = "@Sub@StandartTypes@Property@Enum@EnumItem@Type@Function@"
		If InStr(tmpKeyStr, " @" & tnSelect->ImageKey & "@") AndAlso tnSelect->ParentNode Then
			If tnSelect->ParentNode Then ptn = IIf(tnSelect->ParentNode->ImageKey = tnSelect->ImageKey, tnSelect->ParentNode->ParentNode , tnSelect->ParentNode)
		Else
			ptn = tnSelect
		End If
	End If
	Dim As ExplorerElement Ptr ee = ptn->Tag
	If ee = 0 Then Exit Sub
	If WGet(ee->FileName) <> "" Then
		#ifdef __USE_GTK__
			Shell "xdg-open """ & GetFolderName(*ee->FileName) & """"
		#else
			PipeCmd "", "explorer """ & Replace(GetFolderName(*ee->FileName), "/", "\") & """"
			'Shell "explorer """ & Replace(GetFolderName(*ee->FileName), "/", "\") & """"
		#endif
	End If
End Sub

Sub SetMainNode(tn As TreeNode Ptr)
	If MainNode <> 0 Then MainNode->Bold = False
	MainNode = tn
	If tn = 0 Then
		lblLeft.Text = ML("Main Project") & ": " & ML("Automatic")
	Else
		MainNode->Bold = True
		lblLeft.Text = ML("Main Project") & ": " & MainNode->Text
	End If
End Sub

Sub SetAsMain(IsTab As Boolean)
	Dim As TreeNode Ptr tn, ptn
	If IsTab AndAlso ptabCode->SelectedTab <> 0 Then
		tn = Cast(TabWindow Ptr, ptabCode->SelectedTab)->tn
	Else
		tn = tvExplorer.SelectedNode
	End If
	If CInt(ptabCode->Focused) AndAlso CInt(ptabCode->SelectedTab <> 0) Then tn = Cast(TabWindow Ptr, ptabCode->SelectedTab)->tn
	If tn = 0 Then Exit Sub Else ptn = GetParentNode(tn)
	If tn->ParentNode = 0 OrElse (ptn <> 0 AndAlso ptn->ImageKey = "Opened") OrElse (tn->Tag <> 0 AndAlso *Cast(ExplorerElement Ptr, tn->Tag) Is ProjectElement) Then
		SetMainNode tn
		lblLeft.Text = ML("Main Project") & ": " & MainNode->Text
	Else
		Dim As ExplorerElement Ptr ee = tn->Tag
		Dim As ProjectElement Ptr ppe
		Dim As WString * MAX_PATH tMainNode
		If ptn <> 0 Then
			ppe = ptn->Tag
			If ppe = 0 Then
				ppe = _New(ProjectElement)
				WLet(ppe->FileName, "")
				ptn->Tag = ppe
			ElseIf Not *Cast(ExplorerElement Ptr, ptn->Tag) Is ProjectElement Then
				Dim As UString FileName = *Cast(ExplorerElement Ptr, ppe)->FileName
				_Delete(Cast(ExplorerElement Ptr, ppe))
				ppe = _New(ProjectElement)
				WLet(ppe->FileName, FileName)
				ptn->Tag = ppe
				ptn->ImageKey = "Project"
				ptn->SelectedImageKey = "Project"
				ppe->ProjectFolderType = ProjectFolderTypes.ShowAsFolder
				ChangeMenuItemsEnabled
			End If
			If ee <> 0 AndAlso ppe <> 0 Then
				'David Change
				'If *ee->FileName = *pee->Project->MainFileName OrElse *ee->FileName = *pee->Project->ResourceFileName Then Exit Sub
				If EndsWith(LCase(*ee->FileName), ".rc") OrElse EndsWith(LCase(*ee->FileName), ".xpm") OrElse EndsWith(LCase(*ee->FileName), ".bas") OrElse EndsWith(LCase(*ee->FileName), ".bi") OrElse (EndsWith(LCase(*ee->FileName), ".frm") OrElse EndsWith(LCase(*ee->FileName), ".rpt")) _
					OrElse EndsWith(LCase(*ee->FileName), ".inc") OrElse EndsWith(LCase(*ee->FileName), ".bat") OrElse CBool(LCase(GetFileName(*ee->FileName)) = "makefile") OrElse EndsWith(LCase(*ee->FileName), ".sh") OrElse InStr(GetFileName(*ee->FileName), ".") = 0 Then
					Dim As TreeNode Ptr tn1, tn2
					Dim As Integer tIndex
					Dim As String IconName
					If Not EndsWith(ptn->Text, "*") Then ptn->Text = ptn->Text & "*"
					If EndsWith(LCase(*ee->FileName), ".rc") Then
						WLet(ppe->ResourceFileName, *ee->FileName)
					ElseIf EndsWith(LCase(*ee->FileName), ".xpm") Then
						WLet(ppe->IconResourceFileName, *ee->FileName)
					ElseIf LCase(GetFileName(*ee->FileName)) = "makefile" Then
						WLet(ppe->BatchCompilationFileNameWindows, *ee->FileName)
						WLet(ppe->BatchCompilationFileNameLinux, *ee->FileName)
					ElseIf EndsWith(LCase(*ee->FileName), ".bat") Then
						WLet(ppe->BatchCompilationFileNameWindows, *ee->FileName)
					ElseIf EndsWith(LCase(*ee->FileName), ".sh") OrElse InStr(GetFileName(*ee->FileName), ".") = 0 Then
						WLet(ppe->BatchCompilationFileNameLinux, *ee->FileName)
					Else
						WLet(ppe->MainFileName, *ee->FileName)
					End If
					If Not ppe->Files.Contains(*ee->FileName) Then
						ppe->Files.Add *ee->FileName
					End If
					IconName = GetIconName(WGet(ee->FileName), ppe)
					If MainNode <> 0 Then MainNode->Bold = False
					MainNode = ptn 'MainNode must be root node
					MainNode->Bold = True
					tn->ImageKey = IconName
					tn->SelectedImageKey = IconName
					tMainNode = *ee->FileName
					For i As Integer = 0 To ptn->Nodes.Count - 1
						tn1 = ptn->Nodes.Item(i)
						If tn1->Nodes.Count = 0 Then
							If StartsWith(tn1->ImageKey, "Main") Then
								ee = tn1->Tag
								If ee <> 0 Then
									tn1->ImageKey = GetIconName(WGet(ee->FileName), ppe)
									tn1->SelectedImageKey = tn1->ImageKey
								End If
							End If
						Else
							For j As Integer = tn1->Nodes.Count - 1 To 0 Step -1
								tn2 = tn1->Nodes.Item(j)
								If StartsWith(tn2->ImageKey, "Main") Then
									ee = tn2->Tag
									If ee <> 0 Then
										tn2->ImageKey = GetIconName(WGet(ee->FileName), ppe)
										tn2->SelectedImageKey = tn2->ImageKey
									End If
								End If
							Next
						End If
					Next
					'					If tn1->Nodes.Count=1 Then 'Only one file
					'						tn1->Nodes.Remove(0)
					'						tn = tn1->Nodes.Add(GetFileName(*ee->FileName),, *ee->FileName, IconName, IconName, True)
					'						tn->Tag = ee
					'					End If
				End If
			End If
		End If
		'SaveProject ptn
	End If
End Sub

Sub Save()
	If tvExplorer.Focused Then
		Dim tn As TreeNode Ptr = GetParentNode(tvExplorer.SelectedNode)
		If tn = 0 Then Exit Sub
		If tn->ImageKey = "Project" Then
			SaveProject tn
			'		Else
			'			Dim tb As TabWindow Ptr
			'			If tn = 0 Then Exit Sub
			'			For i As Integer = 0 To ptabCode->TabCount - 1
			'				tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			'				If tb->tn = tn Then
			'					tb->Save
			'					Exit For
			'				End If
			'			Next i
		End If
	Else
		Dim tb As TabWindow Ptr = Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb = 0 Then Exit Sub
		If SaveNewFileWithProject(tb) Then Exit Sub
		tb->Save
	End If
End Sub

Function CloseProject(tn As TreeNode Ptr, WithoutMessage As Boolean = False) As Boolean
	If tn = 0 Then Return True
	If tn->ImageKey <> "Project" AndAlso tn->ImageKey <> "MainProject" AndAlso tn->ImageKey <> "Opened" Then Return True
	Dim tb As TabWindow Ptr
	Dim As Boolean bProjectModified = EndsWith(tn->Text, "*")
	If Not WithoutMessage Then
		Dim tnP As TreeNode Ptr
		Dim Index As Integer
		With *pfSave
			.lstFiles.Clear
			If bProjectModified Then .lstFiles.AddItem tn->Text, tn
			For j As Integer = TabPanels.Count - 1 To 0 Step -1
				Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
				For i As Integer = ptabCode->TabCount - 1 To 0 Step -1
					tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
					If tb->Modified Then
						tnP = tb->ptn
						If tnP = tn Then
							.lstFiles.AddItem IIf(bProjectModified, WSpace(2), "") & tb->Caption, tb
						End If
					End If
				Next i
			Next j
			If .lstFiles.ItemCount > 0 Then
				Select Case .ShowModal(*pfrmMain)
				Case ModalResults.Yes
					For i As Integer = .lstFiles.ItemCount - 1 To 0 Step -1
						If .lstFiles.Selected(i) Then
							If tvExplorer.Nodes.Contains(.lstFiles.ItemData(i)) Then
								If Not SaveProject(.lstFiles.ItemData(i)) Then Return False
							Else
								If Not Cast(TabWindow Ptr, .lstFiles.ItemData(i))->Save Then Return False
							End If
						End If
					Next
				Case ModalResults.No
				Case ModalResults.Cancel: Return False
				End Select
			End If
		End With
	End If
	'Before the project is deleted: its analysis can run also without open tabs
	If tn->Tag <> 0 AndAlso *Cast(ExplorerElement Ptr, tn->Tag) Is ProjectElement Then CancelSuggestions Cast(ProjectElement Ptr, tn->Tag)
	For jj As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
			If tb->ptn = tn Then
				If Not CloseTab(tb, True) Then Return False
				Exit For
			End If
		Next i
	Next jj
	'Tag is set to 0: GTK selects the next node when the selected one is removed, and tvExplorer_SelChange reads the Tag of it
	For j As Integer = tn->Nodes.Count - 1 To 0 Step -1
		If tn->Nodes.Item(j)->Nodes.Count = 0 Then
			'For jj As Integer = 0 To TabPanels.Count - 1
			'	Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
			'	For i As Integer = 0 To ptabCode->TabCount - 1
			'		tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
			'		If tn->Nodes.Item(j) = tb->tn Then
			'			If Not CloseTab(tb, True) Then Return False
			'			Exit For
			'		End If
			'	Next i
			'Next jj
			If tn->Nodes.Item(j)->Tag <> 0 Then _Delete(Cast(ExplorerElement Ptr, tn->Nodes.Item(j)->Tag)): tn->Nodes.Item(j)->Tag = 0
		Else
			For k As Integer = tn->Nodes.Item(j)->Nodes.Count - 1 To 0 Step - 1 '
				'For jj As Integer = 0 To TabPanels.Count - 1
				'	Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
				'	For i As Integer = 0 To ptabCode->TabCount - 1
				'		tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
				'		If tn->Nodes.Item(j)->Nodes.Item(k) = tb->tn Then
				'			If Not CloseTab(tb, True) Then Return False
				'			Exit For
				'		End If
				'	Next i
				'Next jj
				If tn->Nodes.Item(j)->Nodes.Item(k)->Tag <> 0 Then _Delete(Cast(ExplorerElement Ptr, tn->Nodes.Item(j)->Nodes.Item(k)->Tag)): tn->Nodes.Item(j)->Nodes.Item(k)->Tag = 0
			Next k
		End If
	Next
	'	If bProjectModified AndAlso Not WithoutMessage Then
	'		Select Case MsgBox(ML("Want to save the project") & " """ & tn->Text & """?", "Visual FB Editor", mtWarning, btYesNoCancel)
	'		Case mrYES: If Not SaveProject(tn) Then Return False
	'		Case mrNO:
	'		Case mrCANCEL: Return False
	'		End Select
	'	End If
	If tn = MainNode Then SetMainNode 0
	If tn->Tag <> 0 Then _Delete(Cast(ProjectElement Ptr, tn->Tag)): tn->Tag = 0
	'miSaveProject->Enabled = False
	'miSaveProjectAs->Enabled = False
	'miCloseProject->Enabled = False
	'miCloseFolder->Enabled = False
	'miExplorerCloseProject->Enabled = False
	'miProjectProperties->Enabled = False
	'miExplorerProjectProperties->Enabled = False
	If tvExplorer.Nodes.IndexOf(tn) <> -1 Then tvExplorer.Nodes.Remove tvExplorer.Nodes.IndexOf(tn)
	ChangeMenuItemsEnabled
	Return True
End Function

Sub NextBookmark(iTo As Integer = 1)
	If ptabCode->SelectedTab = 0 Then Exit Sub
	Dim As Integer i, j, k, n, iStart, iEnd, iStartLine, iEndLine
	Dim As EditControl Ptr txt
	Dim As EditControlLine Ptr FECLine
	Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
	Dim As Integer CurTabIndex = ptabCode->SelectedTab->Index
	If iTo = 1 Then
		iStart = 0
		iEnd = ptabCode->TabCount - 1
	Else
		iStart = ptabCode->TabCount - 1
		iEnd = 0
	End If
	For k = 1 To 2
		For j = IIf(k = 1, CurTabIndex, iStart) To IIf(k = 1, iEnd, CurTabIndex) Step iTo
			txt = @Cast(TabWindow Ptr, ptabCode->Tabs[j])->txtCode
			If iTo = 1 Then
				iStartLine = 0
				iEndLine = txt->Content.Lines.Count - 1
			Else
				iStartLine = txt->Content.Lines.Count - 1
				iEndLine = 0
			End If
			If k = 1 AndAlso j = CurTabIndex Then
				txt->GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
				n = iSelEndLine + iTo
			Else
				n = iStartLine
			End If
			For i = n To iEndLine Step iTo
				FECLine = txt->Content.Lines.Items[i]
				If FECLine->Bookmark Then
					ptabCode->Tabs[j]->SelectTab
					txt->SetSelection i, i, 0, 0
					Exit Sub
				End If
			Next
		Next j
	Next k
End Sub

Sub ClearAllBookmarks
	For j As Integer = 0 To TabPanels.Count - 1
		
		For i As Integer = 0 To ptabCode->TabCount -1
			Cast(TabWindow Ptr, ptabCode->Tabs[i])->txtCode.ClearAllBookmarks
		Next
	Next
End Sub

Sub ChangeUseDebugger(bUseDebugger As Boolean, ChangeObject As Integer = -1)
	UseDebugger = bUseDebugger
	If ChangeObject <> 0 Then tbtUseDebugger->Checked = bUseDebugger
	If ChangeObject <> 1 AndAlso mnuUseDebugger->Checked <> UseDebugger Then mnuUseDebugger->Checked = bUseDebugger
End Sub

Sub ChangeLockControls(bLockControls As Boolean, ChangeObject As Integer = -1)
	LockControls = bLockControls
	If ChangeObject <> 0 Then tbtLockControls->Checked = bLockControls
	If ChangeObject <> 1 AndAlso miLockControls->Checked <> LockControls Then miLockControls->Checked = bLockControls: mnuDesigner.Item("LockControls")->Checked = bLockControls
End Sub

Sub ChangeFileEncoding(FileEncoding As FileEncodings)
	If miPlainText <> 0 Then miPlainText->Checked = FileEncoding = FileEncodings.PlainText
	If miUtf8 <> 0 Then miUtf8->Checked = FileEncoding = FileEncodings.Utf8
	If miUtf8BOM <> 0 Then miUtf8BOM->Checked = FileEncoding = FileEncodings.Utf8BOM
	If miUtf16BOM <> 0 Then miUtf16BOM->Checked = FileEncoding = FileEncodings.Utf16BOM
	If miUtf32BOM <> 0 Then miUtf32BOM->Checked = FileEncoding = FileEncodings.Utf32BOM
	If stBar.Count > 3 Then
		With *stBar.Panels[3]
			Select Case FileEncoding
			Case FileEncodings.PlainText: .Caption = "ASCII"
			Case FileEncodings.Utf8: .Caption = "UTF-8"
			Case FileEncodings.Utf8BOM: .Caption = "UTF-8 (BOM)"
			Case FileEncodings.Utf16BOM: .Caption = "UTF-16 (BOM)"
			Case FileEncodings.Utf32BOM: .Caption = "UTF-32 (BOM)"
			End Select
		End With
	End If
End Sub

Sub ChangeNewLineType(NewLineType As NewLineTypes)
	If miWindowsCRLF <> 0 Then miWindowsCRLF->Checked = NewLineType = NewLineTypes.WindowsCRLF
	If miLinuxLF <> 0 Then miLinuxLF->Checked = NewLineType = NewLineTypes.LinuxLF
	If miMacOSCR <> 0 Then miMacOSCR->Checked = NewLineType = NewLineTypes.MacOSCR
	If stBar.Count > 4 Then
		With *stBar.Panels[4]
			Select Case NewLineType
			Case NewLineTypes.WindowsCRLF: .Caption = "CR+LF"
			Case NewLineTypes.LinuxLF: .Caption = "LF"
			Case NewLineTypes.MacOSCR: .Caption = "CR"
			End Select
		End With
	End If
End Sub

Sub ChangeEnabledDebug(bStart As Boolean, bBreak As Boolean, bEnd As Boolean)
	tbtStartWithCompile->Enabled = bStart
	tbtStart->Enabled = bStart
	tbtBreak->Enabled = bBreak
	tbtEnd->Enabled = bEnd
	mnuStartWithCompile->Enabled = bStart
	mnuStart->Enabled = bStart
	mnuBreak->Enabled = bBreak
	mnuEnd->Enabled = bEnd
	mnuDetach->Enabled = bEnd
	mnuRestart->Enabled = bStart
	miGDBCommand->Enabled = bEnd
	miAddWatch->Enabled = bEnd
	miStepOut->Enabled = bEnd
	miShowNextStatement->Enabled = bEnd
	miApplyCodeChanges->Enabled = bEnd AndAlso Not bBreak
	DbgViewInvalidate
End Sub

'The current line of the debugger: when it was not on the screen, it is shown in the middle of the editor
'(SetSelection shows it at the bottom, without the lines after it)
Sub ShowExecutedLine(pEC As Any Ptr, iLine As Integer)
	Dim As EditControl Ptr ec = pEC
	If ec = 0 Then Exit Sub
	Dim As Integer OldTop = ec->TopLine
	ec->CurExecutedLine = iLine
	ec->SetSelection iLine, iLine, 0, 0
	If ec->TopLine <> OldTop Then
		Dim As Integer n = ec->VisibleLinesCount \ 2, t = iLine
		While t > 0 AndAlso ec->GetCaretPosY(iLine) - ec->GetCaretPosY(t - 1) <= n
			t -= 1
		Wend
		ec->TopLine = t
	End If
	ec->PaintControl
End Sub

'The open tab of a file of the program being debugged: the tab with this file, or for Untitled.bas of the temporary
'folder the tab which was compiled as it (UntitledCompiledTab, if it is still open)
Function TabOfSourceFile(ByRef FileName As WString) As Any Ptr
	Dim As TabWindow Ptr tb, tbUntitled
	Dim As Boolean bUntitled = UntitledCompiledTab <> 0 AndAlso EqualPaths(FileName, GetUserTempPath("Untitled.bas"))
	For jj As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If tb = 0 Then Continue For
			If EqualPaths(tb->FileName, FileName) Then Return tb
			If bUntitled AndAlso tb = UntitledCompiledTab Then tbUntitled = tb
		Next
	Next
	Return tbUntitled
End Function

Dim Shared As My.Sys.Forms.TimerComponent tmrDebuggerTabs
Dim Shared As Integer DebuggerTabsIdle

'The next tab opened by the debugger which can be closed: not the start up file, without breakpoints and bookmarks
Private Function DebuggerTabToClose() As TabWindow Ptr
	For j As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If CBool(tb = 0) OrElse Not tb->OpenedByDebugger OrElse tb->Modified OrElse CBool(tb->tn = MainNode) Then Continue For
			Dim As Boolean bUsed
			For k As Integer = 0 To tb->txtCode.Content.Lines.Count - 1
				Dim As EditControlLine Ptr ECLine = tb->txtCode.Content.Lines.Items[k]
				If ECLine->Breakpoint OrElse ECLine->Bookmark Then bUsed = True: Exit For
			Next
			If Not bUsed Then Return tb
		Next
	Next
	Return 0
End Function

Private Function IsOpenTab(tb As Any Ptr) As Boolean
	If tb = 0 Then Return False
	For j As Integer = 0 To TabPanels.Count - 1
		If Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode.IndexOfTab(Cast(TabWindow Ptr, tb)) <> -1 Then Return True
	Next
	Return False
End Function

Private Sub CloseDebuggerTabs()
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	Dim As Boolean bSelectStartTab = tb <> 0 AndAlso tb->OpenedByDebugger
	Do
		tb = DebuggerTabToClose()
		If tb = 0 Then Exit Do
		If CurEC = @tb->txtCode Then CurEC = 0
		tb->OpenedByDebugger = False 'not found again if it is not closed
		If bSelectStartTab AndAlso IsOpenTab(DebugStartTab) Then Cast(TabWindow Ptr, DebugStartTab)->SelectTab
		bSelectStartTab = False
		CloseTab(tb, True)
	Loop
End Sub

'All debuggers: runs from the first tab opened or selected by the debugger to the end of the debugging. The end is waited
'for here, the debuggers end in different threads (the tabs are closed only in the thread of the windows), and Restart
'ends the program and starts it again
Private Sub tmrDebuggerTabs_Timer(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Forms.TimerComponent)
	If FormClosing Then Sender.Enabled = False: Exit Sub
	If mnuEnd->Enabled OrElse InDebug OrElse Restarting OrElse CompileRunning Then DebuggerTabsIdle = 0: Exit Sub
	DebuggerTabsIdle += 1
	If DebuggerTabsIdle < 2 Then Exit Sub
	Sender.Enabled = False
	If Not CloseTabsOpenedByDebugger Then Exit Sub
	ThreadsEnter
	CloseDebuggerTabs
	ThreadsLeave
End Sub

'The line of the stop: the tab of the file (Untitled.bas of the temporary folder: the tab which was compiled) is selected,
'otherwise the file is opened as a tab of the debugger
Function SelectDebuggerTab(ByRef FileName As WString) As Any Ptr
	Dim As TabWindow Ptr tb = TabOfSourceFile(FileName), tbSelected = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If Not tmrDebuggerTabs.Enabled Then
		If CBool(tbSelected <> 0) AndAlso Not tbSelected->OpenedByDebugger Then DebugStartTab = tbSelected
		DebuggerTabsIdle = 0
		tmrDebuggerTabs.OnTimer = @tmrDebuggerTabs_Timer
		tmrDebuggerTabs.Interval = 300
		tmrDebuggerTabs.Enabled = True
	End If
	If tb <> 0 Then
		If tbSelected <> tb Then tb->SelectTab
	Else
		tb = AddTab(FileName)
		If tb <> 0 Then tb->OpenedByDebugger = True
	End If
	Return tb
End Function

'Main Project: Automatic: the selected tab is compiled, for a tab opened by the debugger the tab which was debugged
Function TabToCompile() As Any Ptr
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If CBool(tb <> 0) AndAlso tb->OpenedByDebugger AndAlso IsOpenTab(DebugStartTab) Then Return DebugStartTab
	Return tb
End Function

'Compile All: the node of a file opened by the debugger
Function IsDebuggerNode(tn As TreeNode Ptr) As Boolean
	If tn = 0 OrElse tn = MainNode Then Return False
	For j As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If CBool(tb <> 0) AndAlso tb->OpenedByDebugger AndAlso CBool(tb->tn = tn) Then Return True
		Next
	Next
	Return False
End Function

#ifdef __FB_WIN32__
	Sub TimerProc(hwnd As HWND, uMsg As UINT, idEvent As UINT_PTR, dwTime As DWORD)
#else
	Sub TimerProc()
#endif
	'A tab opened or selected now has its size after the loop of the events (macOS): the line is shown again at the
	'next calls of the timer, then the stop is finished
	Static As Integer iShowAgain
	If fntab < 0 Or fcurlig < 1 Then Exit Sub
	If source(fntab) = "" Then Exit Sub
	shwtab = fntab
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	'The path as it is (source() of the Integrated IDE Debugger is in lower case on Windows)
	Dim As String sFile = source(fntab)
	If srcpath(fntab) <> "" AndAlso LCase(srcpath(fntab)) = LCase(sFile) Then sFile = srcpath(fntab)
	If tb = 0 OrElse Not EqualPaths(tb->FileName, sFile) Then
		tb = SelectDebuggerTab(sFile)
		iShowAgain = 5
	End If
	If tb = 0 Then Exit Sub
	CurEC = @tb->txtCode
	ShowExecutedLine @tb->txtCode, fcurlig - 1
	If iShowAgain > 0 Then iShowAgain -= 1: Exit Sub
	#ifndef __USE_GTK__
		SetForegroundWindow frmMain.Handle
	#endif
	'stopped: Continue, Apply Code Changes (also GTK: the timer runs in the thread of the windows)
	ChangeEnabledDebug True, False, True
	fntab = 0
	fcurlig = -1
End Sub

#if Not (defined(__FB_WIN32__) AndAlso defined(__USE_GTK__))
	Function TimerProcGDB() As Integer
		If fcurlig < 1 AndAlso fcurlig <> -2 Then Return 1
		ChangeEnabledDebug True, False, True
		If fcurlig <> -2 Then
			Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
			If tb = 0 OrElse Not EqualPaths(tb->FileName, CurrentFile) Then
				tb = SelectDebuggerTab(CurrentFile)
			End If
			If tb Then
				CurEC = @tb->txtCode
				ShowExecutedLine @tb->txtCode, fcurlig - 1
			End If
		Else
			tpOutput->SelectTab
			txtOutput.SetSel txtOutput.GetTextLength, txtOutput.GetTextLength
			txtOutput.ScrollToCaret
		End If
		'info_all_variables_debug()
		#ifdef __USE_WINAPI__
			SetForegroundWindow pApp->MainForm->Handle
		#endif
		fcurlig = -1
		Return 1
	End Function
#endif

Function EqualPaths(ByRef a As WString, ByRef b As WString) As Boolean
	Dim FileNameLeft As WString Ptr
	Dim FileNameRight As WString Ptr
	WLet(FileNameLeft, Replace(a, "\", "/"))
	If EndsWith(*FileNameLeft, ":") Then *FileNameLeft = Left(*FileNameLeft, Len(*FileNameLeft) - 1)
	WLet(FileNameRight, Replace(b, "\", "/"))
	EqualPaths = LCase(*FileNameLeft) = LCase(*FileNameRight)
	WDeAllocate(FileNameLeft)
	WDeAllocate(FileNameRight)
End Function

Sub ChangeTabsTn(TnPrev As TreeNode Ptr, Tn As TreeNode Ptr)
	Dim tb As TabWindow Ptr
	For j As Integer = 0 To TabPanels.Count - 1
		Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If tb->tn = TnPrev Then
				tb->tn = Tn
				If ptabCode->SelectedTab = ptabCode->Tabs[i] Then Tn->SelectItem
				Exit For
			End If
		Next
	Next
End Sub

Declare Sub tvExplorer_NodeExpanding(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Item As TreeNode, ByRef Cancel As Boolean)

Dim Shared bNotExpand As Boolean
Sub ChangeFolderType(Value As ProjectFolderTypes)
	Dim As TreeNode Ptr tn = tvExplorer.SelectedNode
	Select Case Value
	Case ProjectFolderTypes.ShowWithFolders: miShowWithFolders->RadioItem = True: ShowProjectFolders = True
	Case ProjectFolderTypes.ShowWithoutFolders: miShowWithoutFolders->RadioItem = True: ShowProjectFolders = False
	Case ProjectFolderTypes.ShowAsFolder: miShowAsFolder->RadioItem = True
	End Select
	If tn = 0 Then Exit Sub
	tn = GetParentNode(tn)
	If tn = 0 OrElse tn->Tag = 0 Then Exit Sub
	If tn->ImageKey <> "Project" Then Exit Sub
	Dim As ProjectElement Ptr ppe = Cast(ProjectElement Ptr, tn->Tag)
	Dim As ExplorerElement Ptr ee
	If ppe->ProjectFolderType <> Value Then
		If ppe->ProjectFolderType = ProjectFolderTypes.ShowAsFolder Then
			bNotExpand = True
			ClearTreeNode tn
			bNotExpand = False
		End If
		Dim As TreeNode Ptr tnF, tnI, tnS, tnR, tnO
		Dim As TreeNode Ptr tn1, tn2
		If Value = ProjectFolderTypes.ShowWithFolders Then
			tnI = tn->Nodes.Add(ML("Includes"), "Includes", , "Opened", "Opened")
			tnF = tn->Nodes.Add(ML("Forms"), "Forms", , "Opened", "Opened")
			tnS = tn->Nodes.Add(ML("Modules"), "Modules",, "Opened", "Opened") ' "Modules" is better than "Sources"
			tnR = tn->Nodes.Add(ML("Resources"), "Resources", , "Opened", "Opened")
			tnO = tn->Nodes.Add(ML("Others"), "Others", , "Opened", "Opened")
		End If
		If ppe->ProjectFolderType = ProjectFolderTypes.ShowAsFolder Then
			tn->Text = tn->Text & ".vfp"
			WLetEx(ppe->FileName, *ppe->FileName & Slash & GetFileName(*ppe->FileName) & ".vfp")
			Dim As String IconName
			For j As Integer = 0 To ppe->Files.Count - 1
				ee = _New(ExplorerElement)
				WLet(ee->FileName, ppe->Files.Item(j))
				IconName = GetIconName(*ee->FileName, ppe)
				If Value = ProjectFolderTypes.ShowWithFolders Then
					If EndsWith(LCase(*ee->FileName), ".bi") Then
						tn1 = tnI
					ElseIf EndsWith(LCase(*ee->FileName), ".bas") Then
						tn1 = tnS
					ElseIf (EndsWith(LCase(*ee->FileName), ".frm") OrElse EndsWith(LCase(*ee->FileName), ".rpt")) Then
						tn1 = tnF
					ElseIf EndsWith(LCase(*ee->FileName), ".rc") Then
						tn1 = tnR
					Else
						tn1 = tnO
					End If
					tn2 = tn1->Nodes.Add(GetFileName(*ee->FileName), , , IconName, IconName, True)
					tn2->Tag = ee
				ElseIf Value = ProjectFolderTypes.ShowWithoutFolders Then
					tn2 = tn->Nodes.Add(GetFileName(*ee->FileName), , , IconName, IconName, True)
					tn2->Tag = ee
				End If
			Next
			ppe->Files.Clear
		Else
			For j As Integer = tn->Nodes.Count - 1 To 0 Step -1
				If ppe->ProjectFolderType = ProjectFolderTypes.ShowWithoutFolders Then
					If tn->Nodes.Item(j)->Tag <> 0 Then
						If Value = ProjectFolderTypes.ShowWithFolders Then
							If EndsWith(LCase(tn->Nodes.Item(j)->Text), ".bi") Then
								tn1 = tnI
							ElseIf EndsWith(LCase(tn->Nodes.Item(j)->Text), ".bas") Then
								tn1 = tnS
							ElseIf EndsWith(LCase(tn->Nodes.Item(j)->Text), ".frm") Then
								tn1 = tnF
							ElseIf EndsWith(LCase(tn->Nodes.Item(j)->Text), ".rc") Then
								tn1 = tnR
							Else
								tn1 = tnO
							End If
							tn2 = tn1->Nodes.Add(tn->Nodes.Item(j)->Text, , , tn->Nodes.Item(j)->ImageKey, tn->Nodes.Item(j)->ImageKey, True)
							tn2->Tag = tn->Nodes.Item(j)->Tag
							ChangeTabsTn tn->Nodes.Item(j), tn2
							'                        If tn->Expanded Then
							'
							'                        End If
							'tn1->Expand
							tn->Nodes.Remove j
						ElseIf Value = ProjectFolderTypes.ShowAsFolder Then
							ppe->Files.Add *Cast(ExplorerElement Ptr, tn->Nodes.Item(j)->Tag)->FileName
						End If
					End If
				ElseIf ppe->ProjectFolderType = ProjectFolderTypes.ShowWithFolders Then
					For k As Integer = 0 To tn->Nodes.Item(j)->Nodes.Count - 1
						If Value = ProjectFolderTypes.ShowWithoutFolders Then
							Dim iIndex As Integer = -1
							For i As Integer = j + 1 To tn->Nodes.Count - 1
								If LCase(tn->Nodes.Item(i)->Text) > LCase(tn->Nodes.Item(j)->Nodes.Item(k)->Text) Then
									iIndex = i
									Exit For
								End If
							Next
							tn2 = tn->Nodes.Insert(iIndex, tn->Nodes.Item(j)->Nodes.Item(k)->Text, , , tn->Nodes.Item(j)->Nodes.Item(k)->ImageKey, tn->Nodes.Item(j)->Nodes.Item(k)->ImageKey)
							tn2->Tag = tn->Nodes.Item(j)->Nodes.Item(k)->Tag
							ChangeTabsTn tn->Nodes.Item(j)->Nodes.Item(k), tn2
						ElseIf Value = ProjectFolderTypes.ShowAsFolder Then
							ppe->Files.Add *Cast(ExplorerElement Ptr, tn->Nodes.Item(j)->Nodes.Item(k)->Tag)->FileName
						End If
					Next k
					If Value = ProjectFolderTypes.ShowWithoutFolders Then
						tn->Nodes.Remove j
					End If
				End If
			Next
			If Value = ProjectFolderTypes.ShowAsFolder Then
				tn->Text = GetFileName(GetFolderName(*ppe->FileName, False))
				WLet(ppe->FileName, GetFolderName(*ppe->FileName, False))
				tvExplorer_NodeExpanding(*tvExplorer.Designer, tvExplorer, *tn, False)
			End If
		End If
	End If
	ppe->ProjectFolderType = Value
End Sub

Sub CompileProgram(Param As Any Ptr)
	'If Compile Then RunProgram(0) ', Run Program after compiled with FBC.exe only here.
	Compile
End Sub

Sub CompileAll(Param As Any Ptr)
	'If Compile Then RunProgram(0) ', Run Program after compiled with FBC.exe only here.
	Compile(, True)
End Sub

Sub CompileBundle(Param As Any Ptr)
	Compile("Bundle")
End Sub

Sub CompileAPK(Param As Any Ptr)
	Compile("APK")
End Sub

Sub CompileAndRun(Param As Any Ptr)
	Compile("Run")
	ThreadsEnter
	ChangeEnabledDebug True, False, False
	ThreadsLeave
End Sub

Sub MakeExecute(Param As Any Ptr)
	Compile("Make")
End Sub

Sub MakeClean(Param As Any Ptr)
	Compile("MakeClean")
End Sub

Sub SyntaxCheck(Param As Any Ptr)
	Compile("Check")
End Sub

Sub ToolBoxClick(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Object)
	With *Cast(ToolButton Ptr, @Sender)
		If .Style = tbsCheck Then
			Var flag = .Checked
			tbToolBox.UpdateLock
			'For i As Integer = tbToolBox.Buttons.IndexOf(Cast(ToolButton Ptr, @Sender)) + 2 To tbToolBox.Buttons.Count - 1
			'   If tbToolBox.Buttons.Item(i)->Style = tbsCheck Then
			'       Exit For
			'   End If
			'   tbToolBox.Buttons.Item(i)->Visible = Flag
			'Next
			Var c = 0
			'For i As Integer = 0 To tbToolBox.Buttons.Count - 1
			'    If tbToolBox.Buttons.Item(i)->Visible Then c = c + 1
			'Next
			#ifndef __USE_GTK__
				scrTool.MaxValue = c
			#endif
			tbToolBox.UpdateUnLock
		ElseIf .Name = "Cursor" Then
			SelectedClass = ""
			SelectedTool = 0
			SelectedType = 0
		Else
			'If .Checked Then
			SelectedClass = Sender.ToString
			SelectedTool = Cast(ToolButton Ptr, @Sender)
			SelectedType = Cast(TypeElement Ptr, SelectedTool->Tag)->ControlType
			'End If
		End If
	End With
End Sub

Function GetTypeControl(ControlType As String) As Integer
	If Comps.Contains(ControlType) Then
		Var tbi = Cast(TypeElement Ptr, Comps.Object(Comps.IndexOf(ControlType))) 'Breakpoint
		Select Case LCase(tbi->TypeName)
		Case "control": Return 1
		Case "containercontrol": Return 2
		Case "component", "my.sys.componentmodel.component": Return 3
		Case "dialog": Return 4
		Case "reportcontrol": Return 5
		Case "": Return 0
		Case Else
			If ControlType = tbi->TypeName Then Return 0 Else Return GetTypeControl(tbi->TypeName)
		End Select
	Else
		Return 0
	End If
End Function

Sub pnlToolBox_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer = -1, NewHeight As Integer = -1)
	#ifdef __USE_GTK__
		tbToolBox.SetBounds 0, 0, NewWidth, NewHeight
	#elseif defined(__USE_WASM__)
		'Web: the palette scrolls itself (SETBUTTONS), the second scroll bar is not shown
		scrTool.MaxValue = 0
		scrTool.Visible = False
		tbToolBox.SetBounds 0, 0, NewWidth, NewHeight
	#else
		scrTool.MaxValue = Max(0, tbToolBox.Height - NewHeight)
		scrTool.Visible = scrTool.MaxValue <> 0
		tbToolBox.SetBounds 0, 0, NewWidth - IIf(scrTool.MaxValue <> 0, scrTool.Width, 0), NewHeight
	#endif
End Sub

#ifndef __USE_GTK__
	Sub tbToolBox_MouseWheel(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Direction As Integer, x As Integer, y As Integer, Shift As Integer)
		scrTool.Position = min(scrTool.MaxValue, Max(scrTool.MinValue, scrTool.Position + -Direction * scrTool.ArrowChangeSize))
	End Sub
	
	Sub scrTool_MouseWheel(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Direction As Integer, x As Integer, y As Integer, Shift As Integer)
		scrTool.Position = min(scrTool.MaxValue, Max(scrTool.MinValue, scrTool.Position + -Direction * scrTool.ArrowChangeSize))
	End Sub
#endif

Function DirExists(ByRef DirPath As WString) As Integer
	Const InAttr = fbReadOnly Or fbHidden Or fbSystem Or fbDirectory Or fbArchive
	Dim AttrTester As Integer, DirString As String
	DirString = Dir(DirPath, InAttr, AttrTester)
	If (AttrTester And fbDirectory) Then
		Return (-1)
	End If
	Return (0)
End Function

Function GetOSPath(ByRef Path As WString) As UString
	Return Replace(Path, BackSlash, Slash)
End Function

Function ResolvePath(ByRef Path As WString, ByRef FromFile As WString = "") As UString
	If CInt(InStr(Path, ":") > 0) OrElse CInt(StartsWith(Path, "/")) OrElse CInt(StartsWith(Path, "\")) Then
		Return GetOSPath(Path)
	ElseIf StartsWith(Path, "./") OrElse StartsWith(Path, ".\") Then
		If FromFile = "" Then
			Return GetOSPath(ExePath & "\" & Mid(Path, 3))
		Else
			Return GetOSPath(GetFolderName(FromFile) & Mid(Path, 3))
		End If
	ElseIf StartsWith(Path, "../") OrElse StartsWith(Path, "..\") Then
		Return GetOSPath(GetFolderName(GetFolderName(FromFile)) & Mid(Path, 4))
	End If
	Dim Result As UString = GetOSPath(GetFolderName(FromFile) & Path)
	If GetFolderName(FromFile) <> "" AndAlso FileExists(Result) Then
		Return Result
	Else
		Dim Result As UString = GetOSPath(ExePath & Slash & Path)
		If FileExists(Result) Then
			Return Result
		Else
			Dim As Library Ptr CtlLibrary
			For i As Integer = 0 To ControlLibraries.Count - 1
				CtlLibrary = ControlLibraries.Item(i)
				If Not CtlLibrary->Enabled Then Continue For
				Result = GetOSPath(GetFullPath(GetFullPath(CtlLibrary->IncludeFolder, CtlLibrary->Path)) & IIf(EndsWith(CtlLibrary->IncludeFolder, "\") OrElse EndsWith(CtlLibrary->IncludeFolder, "/"), "", Slash) & Path)
				If FileExists(Result) Then Return Result
			Next
			#ifdef __USE_GTK__
				Result = GetOSPath(GetFolderName(GetFolderName(GetFullPath(*Compiler32Path))) & "include/freebasic/" & Path)
			#else
				#ifdef __USE_APPLE__
					Result = GetOSPath(GetFolderName(GetFolderName(GetFullPath(*Compiler32Path))) & "include/freebasic/" & Path)
					If Not FileExists(Result) Then Result = GetOSPath(ExePath & "/Compilers/fbc/include/freebasic/" & Path)
				#else
					Result = GetOSPath(GetFolderName(GetFullPath(*Compiler32Path)) & "inc\" & Path)
				#endif
			#endif
			If FileExists(Result) Then
				Return Result
			Else
				#ifdef __USE_GTK__
					Result = GetOSPath(GetFolderName(GetFolderName(GetFullPath(*Compiler64Path))) & "include/freebasic/" & Path)
				#else
					#ifdef __USE_APPLE__
						Result = GetOSPath(GetFolderName(GetFolderName(GetFullPath(*Compiler64Path))) & "include/freebasic/" & Path)
					#else
						Result = GetOSPath(GetFolderName(GetFullPath(*Compiler64Path)) & "inc\" & Path)
					#endif
				#endif
				If FileExists(Result) Then
					Return Result
				Else
					For i As Integer = 0 To pIncludePaths->Count - 1
						Result = GetOSPath(pIncludePaths->Item(i) & IIf(EndsWith(pIncludePaths->Item(i), "\") OrElse EndsWith(pIncludePaths->Item(i), "/"), "", Slash) & Path)
						If FileExists(Result) Then Return Result
					Next
					Return GetOSPath(Path)
				End If
			End If
		End If
	End If
End Function

Function GetXY(XorY As Integer) As Integer
	Return IIf(XorY > 60000, XorY - 65535, XorY)
End Function

Function WithoutPointers(ByRef e As String) As String
	If Len(e) = 0 OrElse (e[Len(e) - 1] Or 32) <> Asc("r") Then Return e
	If EndsWith(LCase(e), " ptr") Then
		Return WithoutPointers(Trim(Left(e, Len(e) - 4)))
	ElseIf EndsWith(LCase(e), " pointer") Then
		Return WithoutPointers(Trim(Left(e, Len(e) - 8)))
	Else
		Return e
	End If
End Function

Function WithoutQuotes(ByRef e As UString) As UString
	Dim As UString s = e
	If StartsWith(s, """") Then s = Mid(s, 2)
	If EndsWith(s, """") Then s = Left(s, Len(s) - 1)
	Return Replace(s, """""", """")
End Function

Function DeleteSpaces(b As String) As String
	Dim iCount As Integer
	Dim bNew As String = b
	'	Do
	'		?bNew
	'		bNew = Replace(bNew, "  ", " ", , iCount)
	'		?bNew
	'		?iCount
	'	Loop While iCount > 0
	Return bNew
End Function

'Returns FileName relative to the folder FromFolder if FileName lies inside it, otherwise returns FileName unchanged.
Function MakeRelativePath(ByRef FileName As WString, ByRef FromFolder As WString) As UString
	'The folders may be separated by "\" in one path and by "/" in the other (Web: the paths of the settings of Windows)
	Dim As UString sFile = Replace(FileName, "\", "/"), sFolder = Replace(FromFolder, "\", "/")
	If sFolder = "" Then Return FileName
	If Not EndsWith(sFolder, "/") Then sFolder &= "/"
	#ifdef __FB_WIN32__
		'Windows paths are case-insensitive
		sFile = LCase(sFile)
		sFolder = LCase(sFolder)
	#endif
	If sFile & "/" = sFolder Then Return ""
	'Compare whole folder names only: "C:/Foo/" must not match "C:/FooBar/a.bas"
	If StartsWith(sFile, sFolder) Then Return Mid(FileName, Len(sFolder) + 1)
	Return FileName
End Function

'"C:\app\..\shared\b.bi" -> "C:/shared/b.bi"
Private Function RemoveParentFolders(ByRef FileName As WString) As UString
	Dim As UString sFile = Replace(FileName, "\", "/")
	Dim As Integer Posi = InStr(sFile, "/../"), PosiFolder
	Do While Posi > 1
		PosiFolder = InStrRev(sFile, "/", Posi - 1)
		If PosiFolder = 0 OrElse Mid(sFile, PosiFolder + 1, Posi - PosiFolder - 1) = ".." Then Exit Do
		sFile = Left(sFile, PosiFolder) & Mid(sFile, Posi + 4)
		Posi = InStr(sFile, "/../")
	Loop
	Return sFile
End Function

'The line with #include for the file FileName in the code of FromFile, "" for the file itself
Function GetIncludeLine(ByRef FileName As WString, ByRef FromFile As WString) As UString
	Dim As UString sFile = RemoveParentFolders(FileName), sFromCase = RemoveParentFolders(FromFile)
	Dim As UString sFolder = GetFolderName(sFromCase)
	Dim As UString sFileCase = sFile, sFolderCase = sFolder
	#ifdef __FB_WIN32__
		'Windows paths are case-insensitive
		sFileCase = LCase(sFile)
		sFolderCase = LCase(sFolder)
		sFromCase = LCase(sFromCase)
	#endif
	If sFileCase = sFromCase Then Return ""
	Dim As UString Up
	Dim As Integer Posi
	Do While Len(sFolderCase) > 0
		If StartsWith(sFileCase, sFolderCase) Then
			sFile = Up & Mid(sFile, Len(sFolderCase) + 1)
			Exit Do
		End If
		'Up to the parent folder, not above the drive, the share or the root
		Posi = InStrRev(sFolderCase, "/", Len(sFolderCase) - 1)
		If Posi <= 1 OrElse (Posi = 2 AndAlso StartsWith(sFolderCase, "//")) Then Exit Do
		sFolderCase = Left(sFolderCase, Posi)
		Up &= "../"
	Loop
	Return "#include once " & Chr(34) & sFile & Chr(34)
End Function

Private Function IsIdentifierChar(ByRef s As WString) As Boolean
	If s = "" Then Return False
	Dim As Integer c = Asc(s)
	'AndAlso and OrElse have the same precedence: without the brackets a letter was not a character of a name
	Return (c >= Asc("A") AndAlso c <= Asc("Z")) OrElse (c >= Asc("a") AndAlso c <= Asc("z")) OrElse (c >= Asc("0") AndAlso c <= Asc("9")) OrElse c = Asc("_")
End Function

'The type of a name with a suffix (a$, i%), "" - no suffix. The name loses %, & and !: they are not characters of a word in the editor
Function TakeTypeSuffix(ByRef sName As WString) As String
	Dim As Integer n = Len(sName)
	If CBool(n < 2) OrElse Not IsIdentifierChar(Mid(sName, n - 1, 1)) Then Return ""
	Select Case sName[n - 1]
	Case Asc("$"): Return "String"
	Case Asc("#"): Return "Double"
	Case Asc("%"): sName[n - 1] = 0: Return "Integer"
	Case Asc("&"): sName[n - 1] = 0: Return "Long"
	Case Asc("!"): sName[n - 1] = 0: Return "Single"
	End Select
	Return ""
End Function

'Dim a$, i%: a declaration without As that has a name with a suffix. s: in lower case, without the text of strings
Function IsSuffixDeclaration(ByRef s As String) As Boolean
	If Not (StartsWith(s, "dim ") OrElse StartsWith(s, "redim ") OrElse StartsWith(s, "static ")) Then Return False
	If StartsWith(s, "static sub ") OrElse StartsWith(s, "static function ") Then Return False
	Dim As Integer iDepth
	Dim As Boolean bValue
	For i As Integer = 4 To Len(s) - 1
		Select Case s[i]
		Case Asc("("): iDepth += 1
		Case Asc(")"): iDepth -= 1
		Case Asc("="): If iDepth = 0 Then bValue = True
		Case Asc(","): If iDepth = 0 Then bValue = False
		Case Asc("$"), Asc("%"), Asc("&"), Asc("!"), Asc("#")
			If CBool(iDepth = 0) AndAlso (Not bValue) AndAlso IsIdentifierChar(Mid(s, i, 1)) AndAlso (Not IsIdentifierChar(Mid(s, i + 2, 1))) Then Return True
		End Select
	Next
	Return False
End Function

'Returns the 1-based column of the element name in the line (whole word, case-insensitive), or the first non-blank column if not found
Private Function GetElementStartChar(ByRef sLine As WString, ByRef sName As WString) As Integer
	Dim As UString sLineLCase = LCase(sLine), sNameLCase = LCase(Trim(sName))
	Dim As Integer iLen = Len(sNameLCase), iPos
	If iLen > 0 Then
		iPos = InStr(sLineLCase, sNameLCase)
		Do While iPos > 0
			If CInt(iPos = 1 OrElse Not IsIdentifierChar(Mid(sLineLCase, iPos - 1, 1))) AndAlso CInt(Not IsIdentifierChar(Mid(sLineLCase, iPos + iLen, 1))) Then Return iPos
			iPos = InStr(iPos + 1, sLineLCase, sNameLCase)
		Loop
	End If
	Return Len(sLine) - Len(LTrim(sLine, Any !"\t ")) + 1
End Function

'The files with macros for AddMacroMembers, with tlockMacroFiles
Dim Shared As WStringList MacroFiles

'The position of the bracket that closes the one at iOpen, 0 - none
Private Function ClosingBracket(ByRef sText As WString, iOpen As Integer) As Integer
	Dim As Integer iDepth
	Dim As Boolean bString
	For i As Integer = iOpen To Len(sText)
		Select Case sText[i - 1]
		Case 34: bString = Not bString
		Case Asc("("): If Not bString Then iDepth += 1
		Case Asc(")"): If Not bString Then iDepth -= 1: If iDepth = 0 Then Return i
		End Select
	Next
	Return 0
End Function

'The statement of a type is a call of a macro or of a #define: Name(...) or Name
Function IsMacroCall(ByRef sStatement As WString) As Boolean
	Dim As Integer i = 1
	Do While IsIdentifierChar(Mid(sStatement, i, 1))
		i += 1
	Loop
	If i = 1 Then Return False
	Dim As UString sRest = LTrim(Mid(sStatement, i), Any !"\t ")
	If sRest = "" Then
		Select Case LCase(..Left(sStatement, i - 1))
		Case "union", "enum", "type": Return False
		End Select
		Return True
	End If
	Return StartsWith(sRest, "(") AndAlso CBool(ClosingBracket(sRest, 1) = Len(sRest))
End Function

'Reads the macros, the #defines that can declare members and the includes of the lines of a file
Private Sub ReadMacros(ByRef File As MacroFile, ByRef FileName As WString, ByRef Lines As WStringList)
	Dim As Boolean bMacro
	Dim As Integer Pos1, Pos2
	File.FileName = FileName
	File.Loaded = True
	File.Includes.Clear
	Erase File.Macros
	File.MacroCount = 0
	For i As Integer = 0 To Lines.Count - 1
		If CBool(InStr(Lines.Item(i), "#") = 0) AndAlso (Not bMacro) Then Continue For
		Dim As UString sLine = Trim(Lines.Item(i), Any !"\t "), sLower = LCase(..Left(sLine, 10))
		If bMacro Then
			If StartsWith(sLower, "#endmacro") Then
				bMacro = False
			Else
				File.Macros(File.MacroCount - 1).Body.Add Lines.Item(i)
			End If
		ElseIf StartsWith(sLower, "#macro ") OrElse StartsWith(sLower, !"#macro\t") Then
			bMacro = True
			File.MacroCount += 1
			ReDim Preserve File.Macros(File.MacroCount - 1)
			Dim As UString sIgnored
			sLine = Trim(GetLineWithoutComments(Mid(sLine, 8), sIgnored), Any !"\t ")
			Pos1 = InStr(sLine, "(")
			Pos2 = InStrRev(sLine, ")")
			With File.Macros(File.MacroCount - 1)
				.StartLine = i + 1
				.HasParameters = True
				If Pos1 = 0 Then
					.Name = LCase(sLine)
				Else
					.Name = LCase(Trim(..Left(sLine, Pos1 - 1), Any !"\t ?"))
					If Pos2 > Pos1 Then .Parameters = Mid(sLine, Pos1 + 1, Pos2 - Pos1 - 1)
				End If
			End With
		ElseIf StartsWith(sLower, "#define ") OrElse StartsWith(sLower, !"#define\t") Then
			'The head is changed to spaces: the body keeps its columns
			sLine = Lines.Item(i)
			Pos1 = InStr(sLine, "#") + 7
			Do While Mid(sLine, Pos1, 1) = " " OrElse Mid(sLine, Pos1, 1) = !"\t"
				Pos1 += 1
			Loop
			Pos2 = Pos1
			Do While IsIdentifierChar(Mid(sLine, Pos2, 1))
				Pos2 += 1
			Loop
			Dim As UString sName = LCase(Mid(sLine, Pos1, Pos2 - Pos1)), sParameters
			Dim As Boolean bParameters = Mid(sLine, Pos2, 1) = "("
			If bParameters Then
				Pos1 = Pos2
				Pos2 = ClosingBracket(sLine, Pos1)
				If Pos2 = 0 Then Continue For
				sParameters = Mid(sLine, Pos1 + 1, Pos2 - Pos1 - 1)
				Pos2 += 1
			End If
			Dim As WStringList Body
			Dim As UString sIgnored, sBody = Mid(sLine, Pos2), sCode = GetLineWithoutComments(sBody, sIgnored)
			Dim As Integer iStart = i
			Body.Add Space(Pos2 - 1) & sBody
			Do While EndsWith(" " & Trim(Replace(sCode, !"\t", " ")), " _") AndAlso CBool(i < Lines.Count - 1)
				i += 1
				Body.Add Lines.Item(i)
				sCode = ..Left(sCode, Len(RTrim(sCode, Any !"\t ")) - 1) & GetLineWithoutComments(Lines.Item(i), sIgnored)
			Loop
			'The headers of Windows have thousands of #defines, the most of them are values
			sLower = " " & LCase(Trim(Replace(sCode, !"\t", " ")))
			If CBool(InStr(sLower, " as ") = 0) AndAlso CBool(InStr(sLower, "declare ") = 0) AndAlso (Not StartsWith(sLower, " const ")) AndAlso (Not IsMacroCall(Mid(sLower, 2))) Then Continue For
			File.MacroCount += 1
			ReDim Preserve File.Macros(File.MacroCount - 1)
			With File.Macros(File.MacroCount - 1)
				.StartLine = iStart
				.Name = sName
				.HasParameters = bParameters
				.Parameters = sParameters
				For n As Integer = 0 To Body.Count - 1
					.Body.Add Body.Item(n)
				Next
			End With
		ElseIf StartsWith(sLower, "#include ") OrElse StartsWith(sLower, !"#include\t") Then
			Pos1 = InStr(sLine, """")
			Pos2 = InStr(Pos1 + 1, sLine, """")
			If Pos1 > 0 AndAlso Pos2 > Pos1 + 1 Then File.Includes.Add ResolvePath(Mid(sLine, Pos1 + 1, Pos2 - Pos1 - 1), FileName)
		End If
	Next
End Sub

'The macros of a file on the disk. The files are read once, and again when they are changed. With tlockMacroFiles
Private Function GetMacroFile(ByRef FileName As WString) As MacroFile Ptr
	Dim As MacroFile Ptr File
	Dim As Integer Idx = MacroFiles.IndexOf(FileName)
	If Idx > -1 Then
		File = MacroFiles.Object(Idx)
		'Many types ask for the same files in a row
		If Abs(Timer - File->Checked) < 2 Then Return File
	Else
		File = _New(MacroFile)
		MacroFiles.Add FileName, File
	End If
	File->Checked = Timer
	Dim As Double FileTime
	If FileExists(FileName) Then FileTime = FileDateTime(FileName)
	If File->Loaded AndAlso File->FileTime = FileTime Then Return File
	File->FileTime = FileTime
	Dim As WStringList Lines
	If FileTime <> 0 Then
		Dim As WString * 2048 b
		Dim As Integer ff = FreeFile_
		Dim As Integer Result = Open(FileName For Input Encoding "utf-32" As #ff)
		If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-16" As #ff)
		If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-8" As #ff)
		If Result <> 0 Then Result = Open(FileName For Input As #ff)
		If Result = 0 Then
			Do Until EOF(ff)
				Line Input #ff, b
				Lines.Add b
			Loop
		End If
		CloseFile_(ff)
	End If
	ReadMacros *File, FileName, Lines
	Return File
End Function

'The macro in the file or in the files that it includes. With tlockMacroFiles
Private Function FindMacro(File As MacroFile Ptr, ByRef sName As WString, bParameters As Boolean, ByRef Visited As WStringList, ByRef FileName As UString) As MacroDefinition Ptr
	For i As Integer = 0 To File->MacroCount - 1
		If File->Macros(i).HasParameters = bParameters AndAlso File->Macros(i).Name = sName Then
			FileName = File->FileName
			Return @File->Macros(i)
		End If
	Next
	For i As Integer = 0 To File->Includes.Count - 1
		If FormClosing Then Return 0
		If Visited.Contains(File->Includes.Item(i)) Then Continue For
		Visited.Add File->Includes.Item(i)
		Dim As MacroDefinition Ptr Macro = FindMacro(GetMacroFile(File->Includes.Item(i)), sName, bParameters, Visited, FileName)
		If Macro Then Return Macro
	Next
	Return 0
End Function

'Splits the text at the character, not in strings and brackets
Private Sub SplitCode(ByRef sText As WString, iChar As Integer, Parts() As UString)
	Dim As Integer iDepth, iStart = 1, n
	Dim As Boolean bString
	Erase Parts
	'An empty UString is a null pointer
	If Len(sText) = 0 Then ReDim Parts(0): Exit Sub
	For i As Integer = 0 To Len(sText)
		Dim As Integer c = sText[i]
		If c = 34 Then
			bString = Not bString
		ElseIf CBool(c = 0) OrElse (CBool(c = iChar) AndAlso CBool(iDepth = 0) AndAlso (Not bString)) Then
			ReDim Preserve Parts(n)
			Parts(n) = Trim(Mid(sText, iStart, i + 1 - iStart), Any !"\t ")
			n += 1
			iStart = i + 2
		ElseIf Not bString Then
			If c = Asc("(") Then iDepth += 1
			If c = Asc(")") Then iDepth -= 1
		End If
	Next
End Sub

'Puts the arguments of the call into a line of the macro: name, #name and ##
Private Function ReplaceMacroParameters(ByRef sLine As WString, Names() As UString, Values() As UString) As UString
	Dim As UString sResult, sWord
	Dim As Integer i = 1, iStart
	Dim As Boolean bString
	Do While i <= Len(sLine)
		If Not bString AndAlso Mid(sLine, i, 2) = "##" Then i += 2: Continue Do
		If bString OrElse Not IsIdentifierChar(Mid(sLine, i, 1)) Then
			If sLine[i - 1] = 34 Then bString = Not bString
			sResult &= Mid(sLine, i, 1)
			i += 1
			Continue Do
		End If
		iStart = i
		Do While i <= Len(sLine) AndAlso IsIdentifierChar(Mid(sLine, i, 1))
			i += 1
		Loop
		sWord = Mid(sLine, iStart, i - iStart)
		For n As Integer = 0 To UBound(Names)
			If LCase(sWord) <> Names(n) Then Continue For
			sWord = Values(n)
			If EndsWith(sResult, "#") Then
				sResult = ..Left(sResult, Len(sResult) - 1)
				sWord = """" & sWord & """"
			End If
			Exit For
		Next
		sResult &= sWord
	Loop
	Return sResult
End Function

'Adds the member of the statement of a macro to the type, 0 - it is not a declaration of a member
Private Function AddMacroMember(typ As TypeElement Ptr, ByRef sStatement As WString, Visibility As Integer) As TypeElement Ptr
	Dim As UString s = sStatement, sLower = LCase(sStatement), sName, sType, sValue
	Dim As Integer Pos1, Pos2
	Dim As TypeElement Ptr te
	If StartsWith(sLower, "declare ") Then
		Dim As ElementTypes ElementType
		Do
			s = LTrim(Mid(s, InStr(s, " ")))
			sLower = LCase(s)
		Loop While StartsWith(sLower, "static ") OrElse StartsWith(sLower, "virtual ") OrElse StartsWith(sLower, "abstract ") OrElse StartsWith(sLower, "const ")
		If StartsWith(sLower, "sub ") Then
			ElementType = E_Sub
		ElseIf StartsWith(sLower, "function ") Then
			ElementType = E_Function
		ElseIf StartsWith(sLower, "property ") Then
			ElementType = E_Property
		Else
			Return 0
		End If
		s = LTrim(Mid(s, InStr(s, " ")))
		Pos1 = 1
		Do While IsIdentifierChar(Mid(s, Pos1, 1))
			Pos1 += 1
		Loop
		sName = ..Left(s, Pos1 - 1)
		If sName = "" Then Return 0
		Pos2 = InStr(s, "(")
		If Pos2 > 0 Then Pos2 = ClosingBracket(s, Pos2)
		Pos1 = InStr(Pos2 + 1, Replace(LCase(s), ")as ", ") as "), " as ")
		If Pos1 > 0 Then sType = Trim(Mid(Replace(s, ")as ", ") as "), Pos1 + 4))
		te = _New(TypeElement)
		te->Declaration = True
		te->ElementType = ElementType
		te->DisplayName = typ->Name & "." & sName
		If ElementType = E_Property Then te->DisplayName &= IIf(sType = "", " [Let]", " [Get]")
		te->DisplayName &= " [Declare]"
		te->Parameters = s
	Else
		'Name As Type, a list of them is given in parts
		Dim As Boolean bConstant = StartsWith(sLower, "const ")
		If bConstant OrElse StartsWith(sLower, "dim ") OrElse StartsWith(sLower, "static ") Then s = LTrim(Mid(s, InStr(s, " ")))
		Pos1 = InStr(s, "=")
		If Pos1 > 0 Then sValue = Trim(Mid(s, Pos1 + 1), Any "> "): s = Trim(..Left(s, Pos1 - 1))
		Pos1 = InStr(LCase(s), " as ")
		If Pos1 > 0 Then sType = Trim(Mid(s, Pos1 + 4)): s = Trim(..Left(s, Pos1 - 1))
		If CBool(sType = "") AndAlso (Not bConstant) Then Return 0
		If StartsWith(LCase(s), "byref ") Then s = LTrim(Mid(s, 7))
		Pos1 = 1
		Do While IsIdentifierChar(Mid(s, Pos1, 1))
			Pos1 += 1
		Loop
		sName = ..Left(s, Pos1 - 1)
		If sName = "" Then Return 0
		te = _New(TypeElement)
		te->DisplayName = typ->Name & "." & sName
		te->ElementType = IIf(bConstant, E_Constant, IIf(StartsWith(LCase(sType), "sub(") OrElse StartsWith(LCase(sType), "function("), E_Event, E_Field))
		te->Value = sValue
		te->Parameters = GetVariableParameters(s, sType, sValue, bConstant)
	End If
	te->Name = sName
	te->TypeIsPointer = EndsWith(LCase(sType), " ptr") OrElse EndsWith(LCase(sType), " pointer")
	te->TypeName = WithoutPointers(sType)
	If te->ElementType <> E_Event AndAlso LCase(te->TypeName) <> "my.sys.object" Then te->TypeName = Mid(te->TypeName, InStrRev(te->TypeName, ".") + 1)
	te->Locals = Visibility
	te->FromMacro = True
	typ->Elements.Add te->Name, te
	Return te
End Function

'Adds the members of the macro of the call sCall to the type. With tlockMacroFiles
Private Sub ExpandMacro(typ As TypeElement Ptr, ByRef sCall As WString, File As MacroFile Ptr, ByRef Visibility As Integer, CtlLibrary As Any Ptr, iDepth As Integer)
	If iDepth > 8 OrElse IsMacroCall(sCall) = False Then Exit Sub
	Dim As Integer Pos1 = InStr(sCall, "("), Pos2
	If Pos1 > 0 Then Pos2 = ClosingBracket(sCall, Pos1)
	Dim As UString sName = LCase(Trim(..Left(sCall, IIf(Pos1 > 0, Pos1 - 1, Len(sCall))), Any !"\t ")), FileName
	Dim As WStringList Visited
	Visited.Add File->FileName
	Dim As MacroDefinition Ptr Macro = FindMacro(File, sName, CBool(Pos1 > 0), Visited, FileName)
	If Macro = 0 Then Exit Sub
	Dim As UString Names(Any), Values(Any), Statements(Any), Parts(Any)
	SplitCode Macro->Parameters, Asc(","), Names()
	Dim As UString sValues
	If Pos1 > 0 Then sValues = Mid(sCall, Pos1 + 1, Pos2 - Pos1 - 1)
	SplitCode sValues, Asc(","), Values()
	If UBound(Values) < UBound(Names) Then ReDim Preserve Values(UBound(Names))
	Dim As Integer nLast = UBound(Names)
	For i As Integer = 0 To nLast
		Names(i) = LCase(Names(i))
	Next
	'The last parameter "args..." takes the rest of the arguments
	If EndsWith(Names(nLast), "...") Then
		Names(nLast) = RTrim(..Left(Names(nLast), Len(Names(nLast)) - 3))
		For i As Integer = nLast + 1 To UBound(Values)
			Values(nLast) &= ", " & Values(i)
		Next
	End If
	Dim As UString Comment
	Dim As Integer i
	Do While i < Macro->Body.Count
		Dim As Integer iLine = i
		Dim As UString sLine = Trim(Replace(Macro->Body.Item(i), !"\t", " ")), sIgnored
		i += 1
		If StartsWith(sLine, "'") Then
			Comment &= IIf(Comment = "", "", " <br> ") & Mid(sLine, 2)
			Continue Do
		ElseIf sLine = "" OrElse StartsWith(sLine, "#") Then
			Comment = ""
			Continue Do
		End If
		sLine = Trim(GetLineWithoutComments(sLine, sIgnored))
		Do While EndsWith(sLine, " _") AndAlso i < Macro->Body.Count
			sLine = ..Left(sLine, Len(sLine) - 1) & Trim(GetLineWithoutComments(Replace(Macro->Body.Item(i), !"\t", " "), sIgnored))
			i += 1
		Loop
		SplitCode ReplaceMacroParameters(sLine, Names(), Values()), Asc(":"), Statements()
		For j As Integer = 0 To UBound(Statements)
			Dim As UString sLower = LCase(Statements(j)), sPrefix
			Select Case sLower
			Case "": Continue For
			Case "public": Visibility = 0: Continue For
			Case "protected": Visibility = 1: Continue For
			Case "private": Visibility = 2: Continue For
			End Select
			If StartsWith(sLower, "declare ") Then
				ReDim Parts(0)
				Parts(0) = Statements(j)
			ElseIf StartsWith(sLower, "as ") OrElse CBool(InStr(sLower, " as ") > 0) OrElse StartsWith(sLower, "const ") Then
				SplitCode Statements(j), Asc(","), Parts()
				If StartsWith(sLower, "const ") Then sPrefix = "Const "
				'As Type a, b
				Dim As UString sFirst = Parts(0), sType
				If StartsWith(LCase(sFirst), "dim ") Then sFirst = LTrim(Mid(sFirst, 5))
				If StartsWith(LCase(sFirst), "static ") Then sFirst = LTrim(Mid(sFirst, 8))
				If sPrefix <> "" Then sFirst = LTrim(Mid(sFirst, 7))
				If StartsWith(LCase(sFirst), "as ") Then
					Dim As Integer iEnd = InStr(sFirst & "=", "=")
					Dim As UString sHead = RTrim(..Left(sFirst, iEnd - 1))
					'The name is the last word before the bounds of an array
					Dim As Integer iName = Len(sHead)
					If EndsWith(sHead, ")") Then iName = InStrRev(sHead, "(") - 1
					Do While iName > 0 AndAlso Mid(sHead, iName, 1) = " "
						iName -= 1
					Loop
					Do While iName > 0 AndAlso IsIdentifierChar(Mid(sHead, iName, 1))
						iName -= 1
					Loop
					sType = Trim(Mid(sHead, 4, IIf(iName > 3, iName - 3, 0)))
					Parts(0) = Mid(sFirst, iName + 1)
					For n As Integer = 0 To UBound(Parts)
						iEnd = InStr(Parts(n) & "=", "=")
						Parts(n) = sPrefix & RTrim(..Left(Parts(n), iEnd - 1)) & " As " & sType & Mid(Parts(n), iEnd)
					Next
				ElseIf sPrefix <> "" Then
					For n As Integer = 1 To UBound(Parts)
						Parts(n) = sPrefix & Parts(n)
					Next
				End If
			Else
				ExpandMacro typ, Statements(j), File, Visibility, CtlLibrary, iDepth + 1
				Continue For
			End If
			For n As Integer = 0 To UBound(Parts)
				Dim As TypeElement Ptr te = AddMacroMember(typ, Parts(n), Visibility)
				If te = 0 Then Continue For
				te->FileName = FileName
				te->StartLine = Macro->StartLine + iLine
				te->EndLine = te->StartLine
				te->StartChar = GetElementStartChar(Macro->Body.Item(iLine), te->Name)
				te->EndChar = te->StartChar + Len(te->Name)
				te->InCondition = typ->InCondition
				te->Comment = Comment
				te->CtlLibrary = CtlLibrary
			Next
		Next
		Comment = ""
	Loop
End Sub

Sub AddMacroMembers(typ As Any Ptr, ByRef sCall As WString, ByRef File As MacroFile, ByRef FileName As WString, ByRef Lines As WStringList, ByRef Visibility As Integer, CtlLibrary As Any Ptr = 0)
	If typ = 0 Then Exit Sub
	MutexLock tlockMacroFiles
	If (Not File.Loaded) OrElse CBool(File.FileName <> FileName) Then ReadMacros File, FileName, Lines
	ExpandMacro typ, sCall, @File, Visibility, CtlLibrary, 0
	MutexUnlock tlockMacroFiles
End Sub

'Reads the lines and the declarations of a closed file into its content. Without tlockSave: only the caller has the content
Sub LoadContent(ByRef Content As EditControlContent, Project As ProjectElement Ptr)
	Dim As WString * 2048 b
	Dim As EditControlLine Ptr FECLine
	Dim As Integer i, iC, OldiC
	Dim As Boolean InAsm
	Dim As Integer ff = FreeFile_
	Dim As Integer Result = Open(Content.FileName For Input Encoding "utf-32" As #ff)
	If Result <> 0 Then Result = Open(Content.FileName For Input Encoding "utf-16" As #ff)
	If Result <> 0 Then Result = Open(Content.FileName For Input Encoding "utf-8" As #ff)
	If Result <> 0 Then Result = Open(Content.FileName For Input As #ff)
	If Result = 0 Then
		Do Until EOF(ff)
			Line Input #ff, b
			FECLine = _New(EditControlLine)
			WLet(FECLine->Text, b)
			If FECLine->Text = 0 Then _Delete(FECLine): Exit Do
			Content.Lines.Add(FECLine)
			iC = FindCommentIndex(b, OldiC)
			FECLine->CommentIndex = iC
			FECLine->InAsm = InAsm
			Content.ChangeCollapsibility i
			If FECLine->ConstructionIndex = C_Asm Then
				InAsm = FECLine->ConstructionPart = 0
			End If
			FECLine->InAsm = InAsm
			OldiC = iC
			i += 1
		Loop
	End If
	CloseFile_(ff)
	LoadFunctionsWithContent Content.FileName, Project, Content
End Sub

Sub LoadFunctions(ByRef Path As WString, LoadParameter As LoadParam = FilePathAndIncludeFiles, ByRef Types As WStringOrStringList, ByRef Enums As WStringOrStringList, ByRef Functions As WStringOrStringList, ByRef TypeProcedures As WStringOrStringList, ByRef Args As WStringOrStringList, ec As Control Ptr = 0, CtlLibrary As Library Ptr = 0, CurFileItem As Any Ptr = 0, OldFileItem As Any Ptr = 0)
	If FormClosing Then Exit Sub
	Dim As EditControlContent Ptr File = CurFileItem, OldFile = OldFileItem
	If LoadParameter = LoadParam.OnlyFilePathOverwriteWithContent Then
		If File Then LoadContent *File, File->Tag
		Exit Sub
	End If
	MutexLock tlockSave 'If LoadParameter <> LoadParam.OnlyFilePathOverwrite Then
	If LoadParameter <> LoadParam.OnlyIncludeFiles AndAlso LoadParameter <> LoadParam.OnlyFilePathOverwrite AndAlso LoadParameter <> LoadParam.OnlyFilePathOverwriteWithContent Then
		If ec = 0 Then
			MutexLock tlockIncludeFiles
			If IncludeFiles.Contains(Path) Then
				MutexUnlock tlockIncludeFiles
				MutexUnlock tlockSave
				Exit Sub
			Else
				If File = 0 Then
					File = _New(EditControlContent)
					File->FileName = Path
				End If
				IncludeFiles.Add Path, File
			End If
			MutexUnlock tlockIncludeFiles
		End If
		If @Types = @Comps Then
			pfSplash->lblProcess.Text = Path
			#if defined(__USE_GTK__) OrElse defined(__USE_APPLE__)
				'GTK, macOS: the label is drawn by the loop of the events (Windows: at once)
				pApp->DoEvents
			#endif
		End If
	End If
	Var Idx = -1
	'Only the includes: the declarations of the file are not read, so it is not put into IncludeFiles, else the load of
	'the file (by a file that includes it, or by its tab) finds it there and skips it: its declarations were never loaded
	Dim As Boolean bOwnFile
	If File = 0 AndAlso LoadParameter = LoadParam.OnlyIncludeFiles Then
		File = _New(EditControlContent)
		File->FileName = Path
		bOwnFile = True
	End If
	MutexLock tlockIncludeFiles
	If File = 0 Then
		If IncludeFiles.Contains(Path, , , , Idx) Then
			File = IncludeFiles.Object(Idx)
			If File = 0 Then
				File = _New(EditControlContent)
				File->FileName = Path
				IncludeFiles.Object(Idx) = File
			End If
		Else
			File = _New(EditControlContent)
			File->FileName = Path
			IncludeFiles.Add Path, File
		End If
		'ElseIf CurFileItem <> 0 AndAlso IncludeFiles.Contains(Path, , , , Idx) Then
		'	IncludeFiles.Object(Idx) = CurFileItem
	End If
	If CBool(OldFile <> 0) AndAlso (Not bOwnFile) AndAlso OldFile->Includes.Contains(Path, , , , Idx) Then
		OldFile->Includes.Object(Idx) = File
	End If
	MutexUnlock tlockIncludeFiles
	'	#ifdef __US_GTK__
	'		Exit Sub
	'	#endif
	Dim As WString * 2048 b, b1, Comment, bTrim, bTrimLCase
	Dim As WString * 255 PathFunction, LoadFunctionPath
	Dim As String t, e, tOrig, bt, CurrentCondition
	Dim As Integer Pos1, Pos2, Pos3, Pos4, Pos5, l, n, nc, Index, iStart, i, j, iC, OldiC
	Dim As TypeElement Ptr te, tbi, typ, lastfunctionte
	Dim As Boolean inType, inUnion, inEnum, InFunc, bInFuncOfMacro, InNamespace, InAsm, OldInType
	Dim As Boolean bTypeIsPointer
	Dim As Integer inPubProPri = 0
	Dim As Integer Result
	'Dim b As WString * 2048 ' for V1.07 Line Input not working fine
	Dim As EditControlLine Ptr FECLine
	Dim As Integer LastIndexFunction
	Dim As WStringList Lines, Namespaces, OldTypes
	Dim As MacroFile Macros
	Dim As Boolean bEnumInType 'the items of an enum in a type look like calls of a #define
	Dim As IntegerList TypesPubProPri
	Dim As ConditionStack Conditions
	Dim As String sNoOptions
	PathFunction = Path
	If ec <> 0 Then
		With *Cast(EditControl Ptr, ec)
			For i As Integer = 0 To .LinesCount - 1
				Lines.Add .Lines(i)
			Next
		End With
	Else
		Dim As Integer ff = FreeFile_
		Result = Open(PathFunction For Input Encoding "utf-32" As #ff)
		If Result <> 0 Then Result = Open(PathFunction For Input Encoding "utf-16" As #ff)
		If Result <> 0 Then Result = Open(PathFunction For Input Encoding "utf-8" As #ff)
		If Result <> 0 Then Result = Open(PathFunction For Input As #ff)
		If Result = 0 Then
			inType = False
			i = 0
			Do Until EOF(ff)
				Line Input #ff, b
				Lines.Add b
			Loop
		End If
		CloseFile_(ff)
	End If
	For i As Integer = 0 To Lines.Count - 1
		b1 = Replace(Lines.Item(i), !"\t", " ")
		If StartsWith(Trim(b1), "'") Then
			If i = 0 OrElse Trim(Comment) = "" Then
				Comment = Mid(Trim(b1), 2)
			Else
				Comment &= " <br> " & Mid(Trim(b1), 2)
			End If
			Continue For
		ElseIf Trim(b1) = "" Then
			Comment = ""
			Continue For
		Else
			'The next lines of a statement join its first line, their comments stay for the procedure
			Dim As UString sRawLine = b1, sNextLine, sParametersComments, sLineComment
			Dim As Integer iFirstLine = i
			b1 = GetLineWithoutComments(b1, sLineComment)
			Do While EndsWith(RTrim(b1), " _") AndAlso i < Lines.Count - 1
				i += 1
				sNextLine = Replace(Lines.Item(i), !"\t", " ")
				sRawLine &= Chr(10) & sNextLine
				b1 = ..Left(RTrim(b1), Len(RTrim(b1)) - 1) & GetLineWithoutComments(sNextLine, sLineComment)
			Loop
			If sLineComment <> "" Then Comment = sLineComment
			If InStr(sRawLine, "/'") > 0 OrElse i > iFirstLine Then
				Do While InStr(b1, "  ") > 0
					b1 = Replace(b1, "  ", " ")
				Loop
				b1 = Replace(Replace(Replace(b1, " )", ")"), " ,", ","), "( ", "(")
				Dim As UString sLowerLine = " " & LCase(b1)
				If InStr(sLowerLine, " sub ") > 0 OrElse InStr(sLowerLine, " function ") > 0 OrElse InStr(sLowerLine, " property ") > 0 OrElse InStr(sLowerLine, " operator ") > 0 OrElse InStr(sLowerLine, " constructor") > 0 Then
					sParametersComments = GetParametersComments(sRawLine)
					If sParametersComments <> "" Then
						If Trim(Comment) <> "" Then Comment &= !"\r"
						Comment &= sParametersComments
					End If
				End If
			End If
		End If
		Dim As WString Ptr res(Any)
		Split(b1, """", res())
		b = ""
		For j As Integer = 0 To UBound(res)
			If j = 0 Then
				b = *res(0)
			ElseIf j Mod 2 = 0 Then
				b &= """" & *res(j)
			Else
				b &= """" & WSpace(Len(*res(j)))
			End If
			_Deallocate(res(j))
		Next
		Erase res
		Pos4 = InStr(b, "'")
		If Pos4 > 0 Then
			b = Left(b, Pos4 - 1)
		End If
		If inType Then
			b = Replace(b, ":", "%")
		End If
		Split(b, ":", res())
		Dim k As Integer = 1
		For j As Integer = 0 To UBound(res)
			l = Len(*res(j))
			b = Mid(b1, k, l)
			bTrim = Trim(b, Any !"\t ") 'DeleteSpaces(Trim(b, Any !"\t "))
			bTrimLCase = LCase(bTrim)
			k = k + Len(*res(j)) + 1
			If CBool(j = 0) AndAlso StartsWith(bTrim, "#") Then Conditions.AddLine bTrim, sNoOptions
			'A macro can open a procedure that another macro closes (glib-object.bi): it is not a procedure of the file
			If StartsWith(bTrimLCase & " ", "#macro ") Then bInFuncOfMacro = InFunc
			If StartsWith(bTrimLCase & " ", "#endmacro ") Then InFunc = bInFuncOfMacro
			If CInt(StartsWith(LTrim(LCase(b)), "#include ")) Then
				Pos1 = InStr(b, """")
				If Pos1 > 0 Then
					Pos2 = InStr(Pos1 + 1, b, """")
					LoadFunctionPath = ResolvePath(Mid(b, Pos1 + 1, Pos2 - Pos1 - 1), PathFunction)
					MutexLock tlockIncludeFiles
					Var Idx = IncludeFiles.IndexOf(LoadFunctionPath)
					If Idx <> -1 Then
						File->Includes.Add LoadFunctionPath, IncludeFiles.Object(Idx)
					Else
						File->Includes.Add LoadFunctionPath
					End If
					File->IncludeLines.Add i
					File->IncludeConditions.Add Conditions.Text
					MutexUnlock tlockIncludeFiles
				End If
			ElseIf LoadParameter <> LoadParam.OnlyIncludeFiles Then
				Pos3 = InStr(bTrimLCase, " as ")
				If CInt(StartsWith(bTrimLCase, "type ") OrElse StartsWith(bTrimLCase, "private type ") OrElse StartsWith(bTrimLCase, "public type ") OrElse _
					StartsWith(bTrimLCase, "class ") OrElse StartsWith(bTrimLCase, "private class ") OrElse StartsWith(bTrimLCase, "public class ")) AndAlso CInt(IIf(inType, Pos3 = 0, True)) Then
					Pos1 = InStr(" " & bTrimLCase, " type ")
					Pos5 = 5
					If Pos1 = 0 Then Pos1 = InStr(" " & bTrimLCase, " class "): Pos5 = 6
					If Pos1 > 0 Then
						Pos2 = InStr(bTrimLCase, " extends ")
						If Pos2 > 0 Then
							t = Trim(Mid(bTrim, Pos1 + Pos5, Pos2 - Pos1 - Pos5))
							e = Trim(Mid(bTrim, Pos2 + 9))
						ElseIf Pos3 > 0 Then
							If Trim(Left(LCase(bTrim), Pos3)) = "type" Then  'Like "Type As    Short gint16, gshort, gunichar2" Then
								Pos5 = InStrRev(bTrim, " ")
								t = Trim(Mid(bTrim, Pos5 + 1))
								e = Trim(Mid(bTrim, Pos3 + 4, Pos5 - (Pos3 + 4)))
							Else
								t = Trim(Mid(bTrim, Pos1 + Pos5, Pos3 - Pos1 - Pos5))
								e = Trim(Mid(bTrim, Pos3 + 4))
							End If
						Else
							Pos2 = InStr(Pos1 + Pos5, bTrim, " ")
							If Pos2 > 0 Then
								t = Trim(Mid(bTrim, Pos1 + Pos5, Pos2 - Pos1 - Pos5))
							Else
								t = Trim(Mid(bTrim, Pos1 + Pos5))
							End If
							e = ""
						End If
						Pos4 = InStr(e, "'")
						If Pos4 > 0 Then
							e = Trim(Left(e, Pos4 - 1))
						End If
						bTypeIsPointer = EndsWith(LCase(e), " ptr") OrElse EndsWith(LCase(e), " pointer")
						e = WithoutPointers(e)
						tOrig = t
						If t = "Object" And e = "Object" Then
							t = "My.Sys.Object"
							e = ""
						End If
						OldInType = inType
						inType = Pos3 = 0
						inPubProPri = 0
						If Types.Contains(t, , , , Idx) AndAlso Cast(TypeElement Ptr, Types.Object(Idx))->FileName = PathFunction AndAlso OldTypes.Count = 0 Then
							tbi = Types.Object(Idx)
						Else
							tbi = _New( TypeElement)
						End If
						tbi->Name = t
						tbi->DisplayName = t & IIf(Pos5 = 5, " [Type]", " [Class]")
						tbi->TypeIsPointer = bTypeIsPointer
						tbi->TypeName = e
						tbi->ElementType = IIf(Pos3 > 0, E_TypeCopy, E_Type)
						tbi->InCondition = CurrentCondition
						tbi->StartLine = i
						tbi->StartChar = GetElementStartChar(Lines.Item(i), tbi->Name)
						tbi->FileName = PathFunction
						If CtlLibrary Then tbi->IncludeFile = Replace(MakeRelativePath(PathFunction, CtlLibrary->IncludeFolder), "\", "/")
						tbi->Parameters = Trim(Mid(bTrim, Pos1 + Pos5))
						tbi->CtlLibrary = CtlLibrary
						tbi->Tag = CtlLibrary
						If Comment <> "" Then tbi->Comment = Comment: Comment = ""
						If inType Then OldTypes.Add t, tbi
						typ = tbi
						If Types.Contains(t, , , , Idx) AndAlso Cast(TypeElement Ptr, Types.Object(Idx))->FileName = PathFunction Then
							If OldTypes.Count > 1 Then
								TypesInFunc.Add t, tbi
							End If
						ElseIf InFunc = False Then
							If OldTypes.Count > 1 Then
								Dim As TypeElement Ptr teOld = OldTypes.Object(OldTypes.Count - 2)
								teOld->Elements.Add t, tbi
								teOld->Types.Add t, tbi
							Else
								Types.Add t, tbi
								If Namespaces.Count > 0 Then
									Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
									If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add tOrig, tbi
									For n_i As Integer = 0 To Namespaces.Count - 1
										tbi->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
									Next
								End If
							End If
						Else
							TypesInFunc.Add t, tbi
						End If
					End If
				ElseIf StartsWith(bTrimLCase & " ", "end type ") OrElse StartsWith(bTrimLCase & " ", "end class ") OrElse StartsWith(bTrimLCase & " ", "__startofclassbody__ ") Then
					If OldTypes.Count > 0 Then
						If OldTypes.Count > 1 AndAlso typ->InCondition = "Not " & Cast(TypeElement Ptr, OldTypes.Object(OldTypes.Count - 2))->InCondition Then
							OldTypes.Remove OldTypes.Count - 1
						End If
						OldTypes.Remove OldTypes.Count - 1
					End If
					If OldTypes.Count > 0 Then
						inType = True
						typ = OldTypes.Object(OldTypes.Count - 1)
						tbi = typ
						Var Idx = TypesPubProPri.IndexOfObject(typ)
						If Idx > -1 Then inPubProPri = TypesPubProPri.Item(Idx)
					Else
						inType = False
					End If
				ElseIf StartsWith(bTrimLCase, "union ") Then
					inUnion = True
					t = Trim(Mid(bTrim, 7))
					Pos2 = InStr(t, "'")
					If Pos2 > 0 Then t = Trim(Left(t, Pos2 - 1))
					'If Not Types.Contains(t) Then
					tbi = _New( TypeElement)
					tbi->Name = t
					tbi->DisplayName = t & " [Union]"
					tbi->TypeName = ""
					tbi->ElementType = E_Union
					tbi->StartLine = i
					tbi->StartChar = GetElementStartChar(Lines.Item(i), tbi->Name)
					tbi->FileName = PathFunction
					tbi->CtlLibrary = CtlLibrary
					Types.Add t, tbi
					typ = tbi
					If Namespaces.Count > 0 Then
						Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
						If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add tbi->Name, tbi
					End If
					'End If
				ElseIf CInt(StartsWith(bTrimLCase, "end union")) Then
					inUnion = False
				ElseIf StartsWith(bTrimLCase, "#if ") Then
					CurrentCondition = Trim(Mid(bTrimLCase, 5))
				ElseIf StartsWith(bTrimLCase, "#ifdef") Then
					CurrentCondition = Trim(Mid(bTrimLCase, 7))
				ElseIf StartsWith(bTrimLCase, "#ifndef") Then
					CurrentCondition = "Not " & Trim(Mid(bTrimLCase, 8))
				ElseIf StartsWith(bTrimLCase, "#elseif") Then
					CurrentCondition = Trim(Mid(bTrimLCase, 8))
				ElseIf StartsWith(bTrimLCase, "#else") Then
					CurrentCondition = "Not " & CurrentCondition
				ElseIf StartsWith(bTrimLCase, "#endif") Then
					CurrentCondition = ""
				ElseIf StartsWith(bTrimLCase & " ", "#define ") Then
					If Not InFunc Then
						Dim As UString b2 = Trim(Mid(bTrim, 9))
						Pos1 = InStr(b2, " ")
						Pos2 = InStr(b2, "(")
						Pos3 = InStr(b2, ")")
						If Pos2 > 0 AndAlso (Pos2 < Pos1 OrElse Pos1 = 0) Then Pos1 = Pos2
						te = _New( TypeElement)
						If Pos1 = 0 Then
							te->Name = b2
						Else
							te->Name = Trim(Left(b2, Pos1 - 1))
						End If
						te->DisplayName = te->Name
						te->ElementType = E_Define
						te->Parameters = Trim(b2)
						Pos4 = InStr(te->Parameters, "'")
						If Pos4 > 0 Then
							te->Parameters = Trim(Left(te->Parameters, Pos4 - 1))
						End If
						If Pos1 > 0 Then
							te->Value = Trim(Mid(b2, IIf(Pos3, Pos3, Pos1) + 1))
						End If
						If inType Then
							te->Locals = inPubProPri
						End If
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->EndLine = i
						If Comment <> "" Then te->Comment= Comment: Comment = ""
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						Globals.Defines.Add te->Name, te
						lastfunctionte = te
						If inType AndAlso typ <> 0 Then
							typ->Elements.Add te->Name, te
						Else
							LastIndexFunction = Functions.Add(te->Name, te)
							If Namespaces.Count > 0 Then
								Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
								If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
								For n_i As Integer = 0 To Namespaces.Count - 1
									te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
								Next
								te->FullName = te->OwnerNamespace & "." & te->Name
							Else
								te->FullName = te->Name
							End If
						End If
					End If
				ElseIf StartsWith(bTrimLCase & " ", "#macro ") Then
					Pos1 = InStr(8, bTrim, " ")
					Pos2 = InStr(8, bTrim, "(")
					Pos3 = InStr(8, bTrim, ")")
					If Pos2 > 0 AndAlso (Pos2 < Pos1 OrElse Pos1 = 0) Then Pos1 = Pos2
					te = _New( TypeElement)
					If Pos1 = 0 Then
						te->Name = Trim(Mid(bTrim, 8))
					Else
						te->Name = Trim(Mid(bTrim, 8, Pos1 - 8))
					End If
					te->DisplayName = te->Name
					te->ElementType = E_Macro
					te->Parameters = Trim(Mid(bTrim, 8))
					Pos4 = InStr(te->Parameters, "'")
					If Pos4 > 0 Then
						te->Parameters = Trim(Left(te->Parameters, Pos4 - 1))
					End If
					If Pos2 > 0 AndAlso Pos3 > 0 OrElse Pos1 > 0 Then
						te->Value = Trim(Mid(bTrim, IIf(Pos2 > 0, Pos3 + 1, Pos1 + 1)))
					End If
					te->StartLine = i
					te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
					te->EndLine = i
					If Comment <> "" Then te->Comment= Comment: Comment = ""
					te->FileName = PathFunction
					te->CtlLibrary = CtlLibrary
					Globals.Defines.Add te->Name, te
					lastfunctionte = te
					If inType AndAlso typ <> 0 Then
						typ->Elements.Add te->Name, te
					Else
						LastIndexFunction = Functions.Add(te->Name, te)
						If Namespaces.Count > 0 Then
							Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
							If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
							For n_i As Integer = 0 To Namespaces.Count - 1
								te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
							Next
							te->FullName = te->OwnerNamespace & "." & te->Name
						Else
							te->FullName = te->Name
						End If
					End If
				ElseIf StartsWith(bTrimLCase & " ", "namespace ") AndAlso Pos3 = 0 Then
					InNamespace = True
					Pos1 = InStr(11, bTrim, " ")
					Dim As String Names
					Dim As WString Ptr res1(Any)
					If Pos1 = 0 Then
						Names = Trim(Mid(bTrim, 11))
					Else
						Names = Trim(Mid(bTrim, 11, Pos1 - 11))
					End If
					Split(Names, ".", res1())
					nc = UBound(res1)
					For n As Integer = 0 To nc
						te = _New( TypeElement)
						te->Name = Trim(*res1(n))
						te->DisplayName = te->Name
						te->ElementType = E_Namespace
						te->Parameters = bTrim
						Pos4 = InStr(te->Parameters, "'")
						If Pos4 > 0 Then
							te->Parameters = Trim(Left(te->Parameters, Pos4 - 1))
						End If
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->EndLine = i
						te->ControlType = nc
						If Comment <> "" Then te->Comment = Comment: Comment = ""
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						Globals.Namespaces.Add te->Name, te
						If Namespaces.Count > 0 Then
							Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
							If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
							For n_i As Integer = 0 To Namespaces.Count - 1
								te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
							Next
							te->FullName = te->OwnerNamespace & "." & te->Name
						Else
							te->FullName = te->Name
						End If
						Namespaces.Add te->Name, te
						_Deallocate(res1(n))
					Next
					Erase res1
				ElseIf StartsWith(bTrimLCase & " ", "end namespace ") Then
					InNamespace = False
					If Namespaces.Count > 0 Then
						nc = Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->ControlType
						For i As Integer = 0 To nc
							If Namespaces.Count > 0 Then Namespaces.Remove Namespaces.Count - 1
						Next i
					End If
				ElseIf StartsWith(bTrimLCase & " ", "declare ") Then
					iStart = 9
					Pos1 = InStr(9, bTrim, " ")
					Pos3 = InStr(9, bTrim, "(")
					If StartsWith(Trim(Mid(bTrimLCase, 9)), "static ") OrElse StartsWith(Trim(Mid(bTrimLCase, 9)), "virtual ") OrElse StartsWith(Trim(Mid(bTrimLCase, 9)), "abstract ") Then
						iStart = Pos1
						Pos1 = InStr(Pos1 + 1, bTrim, " ")
					End If
					Pos4 = InStr(Pos1 + 1, bTrim, " ")
					If Pos4 > 0 AndAlso (Pos4 < Pos3 OrElse Pos3 = 0) Then Pos3 = Pos4
					Pos4 = InStr(bTrim, "(")
					If Pos4 > 0 AndAlso (Pos4 < Pos1 OrElse Pos1 = 0) Then Pos1 = Pos4
					If StartsWith(LCase(Trim(Mid(bTrim, 9))), "operator") Then _Deallocate(res(j)): Continue For
					te = _New( TypeElement)
					te->Declaration = True
					Select Case LCase(IIf(Pos1 = 0, Trim(Mid(bTrim, iStart)), Trim(Mid(bTrim, iStart, Pos1 - iStart))))
					Case "sub": te->ElementType = E_Sub
					Case "function": te->ElementType = E_Function
					Case "property": te->ElementType = E_Property
					Case "operator": te->ElementType = E_Operator
					Case "constructor": te->ElementType = E_Constructor
					Case "destructor": te->ElementType = E_Destructor
					End Select
					If inType AndAlso typ <> 0 AndAlso (te->ElementType = E_Constructor OrElse te->ElementType = E_Destructor) Then
						te->Name = typ->Name
						te->DisplayName = typ->Name & " [" & IIf(te->ElementType = E_Constructor, "Constructor", "Destructor") & "] [Declare]"
						te->TypeName = typ->Name
						te->Parameters = typ->Name & IIf(Pos4 > 0, Mid(bTrim, Pos4), "()")
					Else
						If Pos3 = 0 Then
							te->Name = Trim(Mid(bTrim, Pos1))
						Else
							te->Name = Trim(Mid(bTrim, Pos1, Pos3 - Pos1))
						End If
						If te->ElementType = E_Property Then
							If EndsWith(bTrim, ")") Then
								te->DisplayName = te->Name & " [Let] [Declare]"
							Else
								te->DisplayName = te->Name & " [Get] [Declare]"
							End If
						Else
							te->DisplayName = te->Name & " [Declare]"
						End If
						te->Parameters = Trim(Mid(bTrim, Pos1))
						If inType AndAlso typ <> 0 Then te->DisplayName = typ->Name & "." & te->DisplayName
						Pos2 = InStr(bTrim, ")")
						Pos3 = InStr(Pos2, bTrimLCase, ")as ")
						If Pos3 = 0 Then Pos3 = InStr(Pos2 + 1, bTrimLCase, " as ")
						If Pos3 = 0 Then
							te->TypeName = ""
						Else
							te->TypeName = Trim(Mid(bTrim, Pos3 + 4))
						End If
						Pos4 = InStr(te->TypeName, "'")
						If Pos4 > 0 Then
							Pos5 = InStr(Trim(Mid(te->TypeName, Pos4 + 1)), " ")
							If Pos5 > 0 Then
								te->EnumTypeName = Left(Trim(Mid(te->TypeName, Pos4 + 1)), Pos5 - 1)
							Else
								te->EnumTypeName = Trim(Mid(te->TypeName, Pos4 + 1))
							End If
							te->TypeName = Trim(Left(te->TypeName, Pos4 - 1))
						End If
						te->TypeIsPointer = EndsWith(LCase(te->TypeName), " ptr") OrElse EndsWith(LCase(te->TypeName), " pointer")
						te->TypeName = WithoutPointers(te->TypeName)
						Pos4 = InStrRev(te->TypeName, ".")
						If Pos4 > 0 AndAlso LCase(te->TypeName) <> "my.sys.object" Then
							te->TypeName = Mid(te->TypeName, Pos4 + 1)
						End If
					End If
					If inType Then
						te->Locals = inPubProPri
					End If
					If te->ElementType = E_Operator Then
						te->Locals = 2
					End If
					Pos4 = InStr(te->Parameters, "'")
					If Pos4 > 0 Then
						te->Parameters = Trim(Left(te->Parameters, Pos4 - 1))
					End If
					te->StartLine = i
					te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
					te->EndLine = i
					If Comment <> "" Then te->Comment = Comment: Comment = ""
					te->FileName = PathFunction
					te->CtlLibrary = CtlLibrary
					If inType AndAlso typ <> 0 AndAlso te->ElementType <> E_Constructor AndAlso te->ElementType <> E_Destructor Then
						typ->Elements.Add te->Name, te
					Else
						LastIndexFunction = Functions.Add(te->Name, te)
						lastfunctionte = te
						If Not inType Then
							If Namespaces.Count > 0 Then
								Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
								If Index <> -1 Then
									Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
								End If
								For n_i As Integer = 0 To Namespaces.Count - 1
									te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
								Next
								te->FullName = te->OwnerNamespace & "." & te->Name
							Else
								te->FullName = te->Name
							End If
						End If
					End If
				ElseIf inType OrElse inUnion Then
					If bTrimLCase = "public:" Then
						inPubProPri = 0
						Var Idx = TypesPubProPri.IndexOfObject(tbi)
						If Idx = -1 Then
							TypesPubProPri.Add inPubProPri, tbi
						Else
							TypesPubProPri.Item(Idx) = inPubProPri
						End If
						Comment = ""
					ElseIf bTrimLCase = "protected:" Then
						inPubProPri = 1
						Var Idx = TypesPubProPri.IndexOfObject(tbi)
						If Idx = -1 Then
							TypesPubProPri.Add inPubProPri, tbi
						Else
							TypesPubProPri.Item(Idx) = inPubProPri
						End If
						Comment = ""
					ElseIf bTrimLCase = "private:" Then
						inPubProPri = 2
						Var Idx = TypesPubProPri.IndexOfObject(tbi)
						If Idx = -1 Then
							TypesPubProPri.Add inPubProPri, tbi
						Else
							TypesPubProPri.Item(Idx) = inPubProPri
						End If
						Comment = ""
					ElseIf CInt(StartsWith(bTrimLCase, "as ")) OrElse CInt(StartsWith(bTrimLCase, "const ")) OrElse InStr(bTrimLCase, " as ") Then
						Dim As WString * 2048 b2 = bTrim
						Dim As WString * 2048 CurType, ElementValue, TypeComment
						Dim As WString Ptr res1(Any)
						Dim As Integer uu, ct
						Dim As Boolean bOldAs
						If StartsWith(LCase(b2), "dim ") Then
							b2 = Trim(Mid(b2, 4))
						ElseIf StartsWith(LCase(b2), "redim ") Then
							b2 = Trim(Mid(b2, 6))
						ElseIf StartsWith(LCase(b2), "static ") Then
							b2 = Trim(Mid(b2, 7))
						End If
						Pos1 = InStr(b2, "'")
						Pos2 = InStr(b2, "/'")
						If Pos2 > 0 AndAlso Pos2 < Pos1 Then
							Pos1 = InStr(b2, "'/")
							If Pos1 = 0 Then
								TypeComment = Trim(Mid(b2, Pos2 + 2))
								b2 = Trim(Left(b2, Pos2 - 1))
							Else
								TypeComment = Trim(Mid(b2, Pos2 + 2, Pos1 - 1 - (Pos2 + 2)))
								b2 = Trim(Left(b2, Pos2 - 1)) & " " & Trim(Mid(b2, Pos1 + 3))
							End If
						ElseIf Pos1 > 0 Then
							TypeComment = Trim(Mid(b2, Pos1 + 1))
							b2 = Trim(Left(b2, Pos1 - 1))
						End If
						Pos1 = InStr(b2, "=>")
						If Pos1 > 0 Then b2 = Trim(Left(b2, Pos1 - 1))
						If StartsWith(LCase(b2), "as ") Then
							If StartsWith(LCase(b2), "as ") Then CurType = Trim(Mid(b2, 4)) Else CurType = Trim(b2)
							bOldAs = True
							Pos1 = InStr(CurType, " ")
							Pos2 = InStr(CurType, " Ptr ")
							Pos3 = InStr(CurType, " Pointer ")
							If Pos2 > 0 Then
								Pos1 = Pos2 + 4
							ElseIf Pos3 > 0 Then
								Pos1 = Pos2 + 8
							End If
							If Pos1 > 0 Then
								Split GetChangedCommas(Mid(CurType, Pos1 + 1)), ",", res1()
								If UBound(res1) > -1 Then
									CurType = ..Left(CurType, Pos1 + Len(*res1(0)))
								End If
							End If
						Else
							Split GetChangedCommas(b2), ",", res1()
						End If
						For n As Integer = 0 To UBound(res1)
							*res1(n) = Trim(Replace(*res1(n), ";", ","))
							ElementValue = ""
							If InStr(LCase(b2), " sub(") = 0 Then
								Pos1 = InStr(*res1(n), "=")
								If Pos1 > 0 Then
									ElementValue = Trim(Mid(*res1(n), Pos1 + 1))
									If CBool(n = 0) AndAlso bOldAs Then
										CurType = Trim(..Left(CurType, Len(CurType) - Len(*res1(n)) + Pos1 - 2))
										CurType = Replace(CurType, "`", "=")
									End If
								End If
								If Pos1 > 0 Then *res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							End If
							Pos1 = InStr(LCase(*res1(n)), " as ")
							If Pos1 > 0 AndAlso Not bOldAs Then
								CurType = Trim(Mid(*res1(n), Pos1 + Len("As") + 2))
								CurType = Replace(CurType, "`", "=")
								*res1(n) = Trim(..Left(*res1(n), Pos1 - 1))
							End If
							'If Pos1 > 0 Then
							'	CurType = Trim(Mid(*res1(n), Pos1 + 4))
							''								Pos2 = InStr(CurType, "*") 'David Change. Like Wstring * 200
							''								If Pos2 > 1 Then CurType = Trim(Mid(*res1(n), Pos1 + 4, Pos2 - Pos1 - 3)) Else CurType = Trim(Mid(*res1(n), Pos1 + 4))
							'	*res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							'End If
							'If CBool(n = 0) AndAlso bOldAs Then
							'	CurType = Trim(..Left(CurType, Len(CurType) - Len(*res1(n))))
							'	CurType = Replace(CurType, "`", "=")
							'End If
							Pos1 = InStr(*res1(n), ":")
							If Pos1 > 0 Then
								ct += Len(*res1(n)) - Pos1 + 1
								*res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							End If
							If StartsWith(LCase(*res1(n)), "byref") OrElse StartsWith(LCase(*res1(n)), "byval") Then
								ct += Len(*res1(n)) - Len(Trim(Mid(*res1(n), 6)))
								*res1(n) = Trim(Mid(*res1(n), 6))
							End If
							Pos1 = InStr(*res1(n), "(")
							If Pos1 > 0 Then
								ct += Len(*res1(n)) - Pos1 + 1
								*res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							End If
							Pos1 = InStr(LCase(*res1(n)), " alias ")
							If Pos1 > 0 Then
								ct += Len(*res1(n)) - Pos1 + 1
								*res1(n) = Trim(..Left(*res1(n), Pos1 - 1))
							End If
							ct += Len(*res1(n)) - Len(Trim(*res1(n)))
							*res1(n) = Trim(*res1(n))
							Pos1 = InStrRev(*res1(n), " ")
							If Pos1 > 0 Then *res1(n) = Trim(Mid(*res1(n), Pos1 + 1))
							If CBool(n = 0) AndAlso bOldAs Then
								CurType = Trim(..Left(CurType, Len(CurType) - Len(*res1(n)) - ct))
							End If
							If Not (StartsWith(LCase(CurType), "sub") OrElse StartsWith(LCase(CurType), "function")) Then
								Pos1 = InStrRev(CurType, ".")
								If Pos1 > 0 Then CurType = Mid(CurType, Pos1 + 1)
							End If
							Var te = _New( TypeElement)
							te->Name = *res1(n)
							If tbi AndAlso tbi->Name <> "" Then
								te->DisplayName = tbi->Name & "." & te->Name
							Else
								te->DisplayName = te->Name
							End If
							te->TypeName = CurType
							Pos4 = InStr(te->TypeName, "'")
							If Pos4 > 0 Then
								Pos5 = InStr(Trim(Mid(te->TypeName, Pos4 + 1)), " ")
								If Pos5 > 0 Then
									te->EnumTypeName = Left(Trim(Mid(te->TypeName, Pos4 + 1)), Pos5 - 1)
								Else
									te->EnumTypeName = Trim(Mid(te->TypeName, Pos4 + 1))
								End If
								te->TypeName = Trim(Left(te->TypeName, Pos4 - 1))
							ElseIf TypeComment <> "" Then
								te->EnumTypeName = TypeComment
							End If
							te->TypeIsPointer = EndsWith(LCase(te->TypeName), " ptr") OrElse EndsWith(LCase(te->TypeName), " pointer")
							te->TypeName = WithoutPointers(te->TypeName)
							te->Value = ElementValue
							te->ElementType = IIf(StartsWith(bTrimLCase, "const "), E_Constant, IIf(StartsWith(LCase(te->TypeName), "sub(") OrElse StartsWith(LCase(te->TypeName), "function("), E_Event, E_Field))
							te->Locals = inPubProPri
							te->StartLine = i
							te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
							te->Parameters = GetVariableParameters(*res1(n), CurType, te->Value, te->ElementType = E_Constant)
							te->FileName = PathFunction
							te->CtlLibrary = CtlLibrary
							If Comment <> "" Then te->Comment = Comment: Comment = ""
							If tbi Then tbi->Elements.Add te->Name, te
							_Deallocate(res1(n))
						Next n
						Erase res1
					ElseIf bTrimLCase = "enum" OrElse StartsWith(bTrimLCase, "enum ") Then
						bEnumInType = True
					ElseIf StartsWith(bTrimLCase, "end enum") Then
						bEnumInType = False
					ElseIf inType AndAlso (Not bEnumInType) AndAlso IsMacroCall(bTrim) Then
						'A macro or a #define declares members of the type (ComVB6Decl)
						AddMacroMembers typ, bTrim, Macros, PathFunction, Lines, inPubProPri, CtlLibrary
						Comment = ""
					End If
				ElseIf CInt(StartsWith(Trim(LCase(b)), "enum ")) OrElse CInt(StartsWith(Trim(LCase(b)), "public enum ")) OrElse CInt(StartsWith(Trim(LCase(b)), "private enum ")) OrElse CInt(Trim(LCase(b)) = "enum") Then
					inEnum = True
					Pos2 = InStr(" " & bTrimLCase, " enum")
					t = Trim(Mid(" " & bTrim, Pos2 + 5))
					Pos2 = InStr(t, "'")
					If Pos2 > 0 Then t = Trim(Left(t, Pos2 - 1))
					If Not Comps.Contains(t) Then
						tbi = _New( TypeElement)
						tbi->Name = t
						tbi->DisplayName = t & " [Enum]"
						tbi->TypeName = ""
						tbi->ElementType = E_Enum
						tbi->StartLine = i
						tbi->StartChar = GetElementStartChar(Lines.Item(i), tbi->Name)
						tbi->FileName = PathFunction
						tbi->CtlLibrary = CtlLibrary
						If InFunc = False Then
							If inType Then
								tbi->Elements.Add t, tbi
								tbi->Enums.Add t, tbi
							Else
								Enums.Add t, tbi
								If Namespaces.Count > 0 Then
									Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
									If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add tbi->Name, tbi
									For n_i As Integer = 0 To Namespaces.Count - 1
										tbi->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
									Next
								End If
							End If
						Else
							EnumsInFunc.Add t, tbi
						End If
					End If
				ElseIf CInt(StartsWith(bTrimLCase, "end enum")) Then
					inEnum = False
				ElseIf inEnum Then
					If StartsWith(bTrim, "#") OrElse StartsWith(bTrim, "'") Then _Deallocate(res(j)): Continue For
					Dim As WString * 2048 b2 = b, ElementValue
					Dim As WString Ptr res1(Any)
					Pos2 = InStr(b2, "'")
					If Pos2 > 0 Then b2 = Trim(Left(b2, Pos2 - 1))
					Split b2, ",", res1()
					For n As Integer = 0 To UBound(res1)
						Pos3 = InStr(*res1(n), "=")
						If Pos3 > 0 Then
							ElementValue = Trim(Mid(*res1(n), Pos3 + 1))
						Else
							ElementValue = ""
						End If
						If Pos3 > 0 Then
							t = Trim(Left(*res1(n), Pos3 - 1))
						Else
							t = Trim(*res1(n))
						End If
						Var te = _New( TypeElement)
						te->Name = t
						If tbi AndAlso tbi->Name <> "" Then
							te->DisplayName = tbi->Name & "." & te->Name
						Else
							te->DisplayName = te->Name
						End If
						te->ElementType = E_EnumItem
						te->Value = ElementValue
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->Parameters = Trim(*res1(n))
						te->FileName = PathFunction
						If tbi Then tbi->Elements.Add te->Name, te
						te = _New( TypeElement)
						te->Name = t
						If tbi AndAlso tbi->Name <> "" Then
							te->DisplayName = tbi->Name & "." & te->Name
						Else
							te->DisplayName = te->Name
						End If
						te->ElementType = E_EnumItem
						te->Value = ElementValue
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->Parameters = Trim(*res1(n))
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						Args.Add te->Name, te
						_Deallocate(res1(n))
					Next n
					Erase res1
				Else 'If LoadParameter <> LoadParam.OnlyTypes Then
					If CInt(StartsWith(bTrimLCase & " ", "end sub ")) OrElse _
						CInt(StartsWith(bTrimLCase & " ", "end function ")) OrElse _
						CInt(StartsWith(bTrimLCase & " ", "end property ")) OrElse _
						CInt(StartsWith(bTrimLCase & " ", "end operator ")) OrElse _
						CInt(StartsWith(bTrimLCase & " ", "end constructor ")) OrElse _
						CInt(StartsWith(bTrimLCase & " ", "end destructor ")) Then
						InFunc = False
						If lastfunctionte <> 0 Then
							lastfunctionte->EndLine = i
							LastIndexFunction = -1
						End If
					ElseIf CInt(StartsWith(bTrimLCase, "operator ")) OrElse _
						CInt(StartsWith(bTrimLCase, "private operator ")) OrElse _
						CInt(StartsWith(bTrimLCase, "public operator ")) Then
						InFunc = True
					ElseIf CInt(StartsWith(bTrimLCase, "constructor ")) OrElse _
						CInt(StartsWith(bTrimLCase, "private constructor ")) OrElse _
						CInt(StartsWith(bTrimLCase, "public constructor ")) Then
						InFunc = True
						Pos3 = InStr(bTrim, "(")
						Pos5 = InStr(bTrimLCase, " constructor ") + 12
						n = Len(bTrim) - Len(Trim(Mid(bTrim, Pos5)))
						Pos4 = InStr(n + 1, bTrim, " ")
						If Pos4 > 0 AndAlso (Pos4 < Pos3 OrElse Pos3 = 0) Then Pos3 = Pos4
						te = _New( TypeElement)
						If Pos3 = 0 Then
							te->Name = Trim(Mid(bTrim, Pos5))
						Else
							te->Name = Trim(Mid(bTrim, Pos5, Pos3 - Pos5))
						End If
						te->DisplayName = te->Name & " [Constructor]"
						te->TypeName = te->Name
						te->ElementType = E_Constructor
						te->Locals = IIf(StartsWith(bTrimLCase, "private "), 1, 0)
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->Parameters = te->Name & IIf(Pos3 > 0, Mid(bTrim, Pos3), "()")
						If Comment <> "" Then te->Comment = Comment: Comment = ""
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						If Namespaces.Count > 0 Then
							Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
							If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
							For n_i As Integer = 0 To Namespaces.Count - 1
								te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
							Next
							te->FullName = te->OwnerNamespace & "." & te->Name
						Else
							te->FullName = te->Name
						End If
						LastIndexFunction = Functions.Add(te->Name, te)
						lastfunctionte = te
					ElseIf CInt(StartsWith(bTrimLCase, "destructor ")) OrElse _
						CInt(StartsWith(bTrimLCase, "private destructor ")) OrElse _
						CInt(StartsWith(bTrimLCase, "public destructor ")) Then
						InFunc = True
						Pos3 = InStr(bTrim, "(")
						Pos5 = InStr(bTrimLCase, " destructor ") + 11
						n = Len(bTrim) - Len(Trim(Mid(bTrim, Pos5), Any !"\t "))
						Pos4 = InStr(n + 1, bTrim, " ")
						If Pos4 > 0 AndAlso (Pos4 < Pos3 OrElse Pos3 = 0) Then Pos3 = Pos4
						te = _New( TypeElement)
						If Pos3 = 0 Then
							te->Name = Trim(Mid(bTrim, Pos5))
						Else
							te->Name = Trim(Mid(bTrim, Pos5, Pos3 - Pos5))
						End If
						te->DisplayName = te->Name & " [Destructor]"
						te->TypeName = te->Name
						te->ElementType = E_Destructor
						te->Locals = IIf(StartsWith(bTrimLCase, "private "), 1, 0)
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->Parameters = te->Name & IIf(Pos3 > 0, Mid(bTrim, Pos3), "()")
						If Comment <> "" Then te->Comment = Comment: Comment = ""
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						If Namespaces.Count > 0 Then
							Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
							If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
							For n_i As Integer = 0 To Namespaces.Count - 1
								te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
							Next
							te->FullName = te->OwnerNamespace & "." & te->Name
						Else
							te->FullName = te->Name
						End If
						LastIndexFunction = Functions.Add(te->Name, te)
						lastfunctionte = te
					ElseIf CInt(StartsWith(bTrimLCase, "sub ")) OrElse _
						CInt(StartsWith(bTrimLCase, "private sub ")) OrElse _
						CInt(StartsWith(bTrimLCase, "public sub ")) Then
						InFunc = True
						Pos3 = InStr(bTrim, "(")
						Pos5 = InStr(bTrimLCase, " sub ") + 4
						n = Len(bTrim) - Len(Trim(Mid(bTrim, Pos5)))
						Pos4 = InStr(n + 1, bTrim, " ")
						If Pos4 > 0 AndAlso (Pos4 < Pos3 OrElse Pos3 = 0) Then Pos3 = Pos4
						te = _New( TypeElement)
						If Pos3 = 0 Then
							te->Name = Trim(Mid(bTrim, Pos5))
						Else
							te->Name = Trim(Mid(bTrim, Pos5, Pos3 - Pos5))
						End If
						te->DisplayName = te->Name
						Pos1 = InStr(te->Name, ".")
						If Pos1 > 0 Then
							bt = Left(te->Name, Pos1 - 1)
							te->Name = Mid(te->Name, Pos1 + 1)
							te->OwnerTypeName = bt
							te->Locals = 2
						Else
							bt = ""
							te->Locals = 0 'IIf(StartsWith(bTrimLCase, "private sub "), 1, 0)
						End If
						te->TypeName = ""
						te->ElementType = E_Sub
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->Parameters = Trim(Mid(bTrim, Pos5))
						If EndsWith(LCase(te->Parameters), " __export__") Then
							te->Parameters = Trim(Left(te->Parameters, Len(te->Parameters) - 11))
						End If
						If Comment <> "" Then te->Comment = Comment: Comment = ""
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						If Namespaces.Count > 0 Then
							If bt = "" Then
								Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
								If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
							End If
							For n_i As Integer = 0 To Namespaces.Count - 1
								te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
							Next
							te->FullName = te->OwnerNamespace & "." & IIf(bt = "", "", bt & ".") & te->Name
						Else
							te->FullName = IIf(bt = "", "", bt & ".") & te->Name
						End If
						If bt <> "" Then
							te->Parameters = Trim(Mid(te->Parameters, Len(bt) + 2))
							'te->TypeProcedure = True
							'n = Types.IndexOf(bt)
							'If n > -1 Then
							'	Cast(TypeElement Ptr, Types.Object(n))->Elements.Add te->Name, te
							'ElseIf n = -1 Then
							'	If bt = "Object" Then
							'		n = Comps.IndexOf("My.Sys.Object")
							'	Else
							'		n = Comps.IndexOf(bt)
							'	End If
							'	If n > -1 AndAlso Comps.Object(n) <> 0 Then
							'		Cast(TypeElement Ptr, Comps.Object(n))->Elements.Add te->Name, te
							'	Else
							'		'?bTrim
							'	End If
							'End If
							LastIndexFunction = TypeProcedures.Add(te->Name, te)
						Else
							'LastIndexFunction = Functions.Add(te->Name, te)
							LastIndexFunction = Functions.Add(te->Name, te)
						End If
						lastfunctionte = te
					ElseIf CInt(StartsWith(bTrimLCase, "function ")) OrElse _
						CInt(StartsWith(bTrimLCase, "private function ")) OrElse _
						CInt(StartsWith(bTrimLCase, "public function ")) Then
						InFunc = True
						Pos3 = InStr(bTrim, "(")
						Pos5 = InStr(bTrimLCase, " function") + 9
						If StartsWith(Trim(Mid(bTrim, Pos5)), "=") Then _Deallocate(res(j)): Continue For
						n = Len(bTrim) - Len(Trim(Mid(bTrim, Pos5)))
						Pos4 = InStr(n + 1, bTrim, " ")
						If Pos4 > 0 AndAlso (Pos4 < Pos3 OrElse Pos3 = 0) Then Pos3 = Pos4
						te = _New( TypeElement)
						If Pos3 = 0 Then
							te->Name = Trim(Mid(bTrim, Pos5))
						Else
							te->Name = Trim(Mid(bTrim, Pos5, Pos3 - Pos5))
						End If
						te->DisplayName = te->Name
						Pos1 = InStr(te->Name, ".")
						If Pos1 > 0 Then
							bt = Left(te->Name, Pos1 - 1)
							te->Name = Mid(te->Name, Pos1 + 1)
							te->OwnerTypeName = bt
							te->Locals = 2
						Else
							bt = ""
							te->Locals = 0 'IIf(StartsWith(bTrimLCase, "private function "), 1, 0)
						End If
						Pos4 = InStrRev(bTrim, ")")
						Pos3 = InStr(Pos4, bTrimLCase, ")as ")
						If Pos3 = 0 Then Pos3 = InStr(Pos4 + 1, bTrimLCase, " as ")
						te->TypeName = Trim(Mid(bTrim, Pos3 + 4))
						te->TypeIsPointer = EndsWith(LCase(te->TypeName), " ptr") OrElse EndsWith(LCase(te->TypeName), " pointer")
						te->TypeName = WithoutPointers(te->TypeName)
						te->ElementType = E_Function
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->Parameters = Trim(Mid(bTrim, Pos5))
						If EndsWith(LCase(te->Parameters), " __export__") Then
							te->Parameters = Trim(Left(te->Parameters, Len(te->Parameters) - 11))
						End If
						If Comment <> "" Then te->Comment = Comment: Comment = ""
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						If Namespaces.Count > 0 Then
							If bt = "" Then
								Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
								If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
							End If
							For n_i As Integer = 0 To Namespaces.Count - 1
								te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
							Next
							te->FullName = te->OwnerNamespace & "." & IIf(bt = "", "", bt & ".") & te->Name
						Else
							te->FullName = IIf(bt = "", "", bt & ".") & te->Name
						End If
						If bt <> "" Then
							te->Parameters = Trim(Mid(te->Parameters, Len(bt) + 2))
							'te->TypeProcedure = True
							'n = Types.IndexOf(bt)
							'If n > -1 Then
							'	Cast(TypeElement Ptr, Types.Object(n))->Elements.Add te->Name, te
							'ElseIf n = -1 Then
							'	If bt = "Object" Then
							'		n = Comps.IndexOf("My.Sys.Object")
							'	Else
							'		n = Comps.IndexOf(bt)
							'	End If
							'	If n > -1 AndAlso Comps.Object(n) <> 0 Then
							'		Cast(TypeElement Ptr, Comps.Object(n))->Elements.Add te->Name, te
							'	Else
							'		'?bTrim
							'	End If
							'End If
							LastIndexFunction = TypeProcedures.Add(te->Name, te)
						Else
							'LastIndexFunction = Functions.Add(te->Name, te)
							LastIndexFunction = Functions.Add(te->Name, te)
						End If
						lastfunctionte = te
					ElseIf CInt(StartsWith(bTrimLCase, "property ")) OrElse _
						CInt(StartsWith(bTrimLCase, "private property ")) OrElse _
						CInt(StartsWith(bTrimLCase, "public property ")) Then
						InFunc = True
						Pos3 = InStr(bTrim, "(")
						Pos5 = InStr(bTrimLCase, " property") + 9
						n = Len(bTrim) - Len(Trim(Mid(bTrim, Pos5)))
						Pos4 = InStr(n + 1, bTrim, " ")
						If Pos4 > 0 AndAlso (Pos4 < Pos3 OrElse Pos3 = 0) Then Pos3 = Pos4
						te = _New( TypeElement)
						If Pos3 = 0 Then
							te->Name = Trim(Mid(bTrim, Pos5))
						Else
							te->Name = Trim(Mid(bTrim, Pos5, Pos3 - Pos5))
						End If
						If EndsWith(bTrim, ")") Then
							te->DisplayName = te->Name & " [Let]"
						Else
							te->DisplayName = te->Name & " [Get]"
						End If
						Pos1 = InStr(te->Name, ".")
						If Pos1 > 0 Then
							bt = Left(te->Name, Pos1 - 1)
							te->Name = Mid(te->Name, Pos1 + 1)
							te->OwnerTypeName = bt
							te->Locals = 2
						Else
							bt = ""
							te->Locals = 0 'IIf(StartsWith(bTrimLCase, "private property "), 1, 0)
						End If
						Pos4 = InStr(bTrim, ")")
						Pos3 = InStr(Pos4, bTrimLCase, ")as ")
						If Pos3 = 0 Then Pos3 = InStr(Pos4 + 1, bTrimLCase, " as ")
						te->TypeName = Trim(Mid(bTrim, Pos3 + 4))
						te->TypeIsPointer = EndsWith(LCase(te->TypeName), " ptr") OrElse EndsWith(LCase(te->TypeName), " pointer")
						te->TypeName = WithoutPointers(te->TypeName)
						te->ElementType = E_Property
						te->StartLine = i
						te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
						te->Parameters = Trim(Mid(bTrim, Pos5))
						If Comment <> "" Then te->Comment = Comment: Comment = ""
						te->FileName = PathFunction
						te->CtlLibrary = CtlLibrary
						If Namespaces.Count > 0 Then
							If bt = "" Then
								Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
								If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
							End If
							For n_i As Integer = 0 To Namespaces.Count - 1
								te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
							Next
							te->FullName = te->OwnerNamespace & "." & IIf(bt = "", "", bt & ".") & te->Name
						Else
							te->FullName = IIf(bt = "", "", bt & ".") & te->Name
						End If
						If bt <> "" Then
							te->Parameters = Trim(Mid(te->Parameters, Len(bt) + 2))
							'te->TypeProcedure = True
							'n = Types.IndexOf(bt)
							'If n > -1 Then Cast(TypeElement Ptr, Types.Object(n))->Elements.Add te->Name, te
							'If n = -1 Then
							'	n = Comps.IndexOf(bt)
							'	If n > -1 AndAlso Comps.Object(n) <> 0 Then Cast(TypeElement Ptr, Comps.Object(n))->Elements.Add te->Name, te
							'End If
							'Else
							'	LastIndexFunction = Functions.Add(te->Name, te)
						End If
						LastIndexFunction = TypeProcedures.Add(te->Name, te)
						lastfunctionte = te
					ElseIf (CInt(Not inType) AndAlso CInt(Not inEnum) AndAlso CInt(Not InFunc) OrElse InStr(bTrimLCase, " shared ") > 0) AndAlso _
						CInt(CInt(StartsWith(bTrimLCase, "dim ")) OrElse _
						CInt(StartsWith(bTrimLCase, "common ")) OrElse _
						CInt(StartsWith(bTrimLCase, "static ")) OrElse _
						CInt(StartsWith(bTrimLCase, "const ")) OrElse _
						CInt(StartsWith(bTrimLCase, "redim ")) OrElse _
						CInt(StartsWith(bTrimLCase, "extern ")) OrElse _
						CInt(StartsWith(bTrimLCase, "var "))) Then
						Dim As WString * 2048 b2 = Trim(Mid(bTrim, InStr(bTrim, " ")))
						Dim As WString * 2048 CurType, ElementValue
						Dim As Integer ct
						Dim As WString Ptr res1(Any)
						Dim As Boolean bShared = StartsWith(bTrimLCase, "extern "), bOldAs
						Pos1 = InStr(b2, "'")
						If Pos1 > 0 Then b2 = Trim(Left(b2, Pos1 - 1))
						If StartsWith(LCase(b2), "shared ") Then bShared = True: b2 = Trim(Mid(b2, 7))
						If StartsWith(LCase(b2), "import ") Then b2 = Trim(Mid(b2, 7))
						If StartsWith(LCase(b2), "as ") Then
							bOldAs = True
							CurType = Trim(Mid(b2, 4))
							Pos1 = InStr(CurType, " ")
							Pos2 = InStr(CurType, " Ptr ")
							Pos3 = InStr(CurType, " Pointer ")
							If Pos2 > 0 Then
								Pos1 = Pos2 + 4
							ElseIf Pos3 > 0 Then
								Pos1 = Pos2 + 8
							End If
							If Pos1 > 0 Then
								Split GetChangedCommas(Mid(CurType, Pos1 + 1)), ",", res1()
								If UBound(res1) > -1 Then
									CurType = Trim(..Left(CurType, Pos1 + Len(*res1(0))))
								End If
							End If
						Else
							Split GetChangedCommas(b2), ",", res1()
						End If
						For n As Integer = 0 To UBound(res1)
							*res1(n) = Trim(Replace(*res1(n), ";", ","))
							Pos1 = InStr(*res1(n), "=")
							If Pos1 > 0 Then
								ElementValue = Trim(Mid(*res1(n), Pos1 + 1))
								If CBool(n = 0) AndAlso bOldAs Then
									CurType = Trim(..Left(CurType, Len(CurType) - Len(*res1(n)) + Pos1 - 2))
									CurType = Replace(CurType, "`", "=")
								End If
							Else
								ElementValue = ""
							End If
							If Pos1 > 0 Then *res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							Pos1 = InStr(LCase(*res1(n)), " as ")
							If Pos1 > 0 Then
								CurType = Trim(Mid(*res1(n), Pos1 + 4))
								CurType = Replace(CurType, "`", "=")
								*res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							End If
							Pos1 = InStr(*res1(n), ":")
							If Pos1 > 0 Then
								ct += Len(*res1(n)) - Pos1 + 1
								*res1(n) = Trim(..Left(*res1(n), Pos1 - 1))
							End If
							If StartsWith(LCase(*res1(n)), "byref") OrElse StartsWith(LCase(*res1(n)), "byval") Then
								ct += Len(*res1(n)) - Len(Trim(Mid(*res1(n), 6)))
								*res1(n) = Trim(Mid(*res1(n), 6))
								'Else
								'	Pos1 = InStrRev(*res1(n), " ") 'David Change,  a As WString*2
								'	*res1(n) = Trim(Mid(*res1(n), Pos1 + 1))
							End If
							Pos1 = InStr(*res1(n), "(")
							If Pos1 > 0 Then
								ct += Len(*res1(n)) - Pos1 + 1
								*res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							End If
							Pos1 = InStr(LCase(*res1(n)), " alias ")
							If Pos1 > 0 Then
								ct += Len(*res1(n)) - Pos1 + 1
								*res1(n) = Trim(Left(*res1(n), Pos1 - 1))
							End If
							ct += Len(*res1(n)) - Len(Trim(*res1(n)))
							*res1(n) = Trim(*res1(n))
							Pos1 = InStrRev(*res1(n), " ")
							If Pos1 > 0 Then
								*res1(n) = Trim(Mid(*res1(n), Pos1 + 1))
							End If
							If CBool(n = 0) AndAlso bOldAs Then
								CurType = Trim(..Left(CurType, Len(CurType) - Len(*res1(n)) - ct))
								CurType = Replace(CurType, "`", "=")
							End If
							If Not (StartsWith(LCase(CurType), "sub") OrElse StartsWith(LCase(CurType), "function")) Then
								Pos1 = InStrRev(CurType, ".")
								If Pos1 > 0 Then CurType = Mid(CurType, Pos1 + 1)
							End If
							Dim As String sSuffixType = TakeTypeSuffix(*res1(n))
							If sSuffixType <> "" OrElse InStr(bTrimLCase, " as ") = 0 Then CurType = sSuffixType
							Var te = _New( TypeElement)
							te->Name = *res1(n)
							te->DisplayName = te->Name
							If StartsWith(bTrimLCase, "common ") Then
								te->ElementType = E_CommonVariable
							ElseIf StartsWith(bTrimLCase, "const ") Then
								te->ElementType = E_Constant
							ElseIf bShared Then
								te->ElementType = E_SharedVariable
							Else
								te->ElementType = IIf(StartsWith(LCase(te->TypeName), "sub(") OrElse StartsWith(LCase(te->TypeName), "function("), E_Event, E_Property)
							End If
							te->TypeIsPointer = EndsWith(LCase(CurType), " pointer") OrElse EndsWith(LCase(CurType), " ptr")
							te->TypeName = CurType
							te->TypeName = WithoutPointers(te->TypeName)
							te->Value = ElementValue
							te->Locals = 0 'IIf(bShared, 0, 2)
							te->StartLine = i
							te->StartChar = GetElementStartChar(Lines.Item(i), te->Name)
							te->Parameters = GetVariableParameters(*res1(n), CurType, te->Value, te->ElementType = E_Constant)
							te->FileName = PathFunction
							te->CtlLibrary = CtlLibrary
							If Comment <> "" Then te->Comment = Comment: Comment = ""
							Args.Add te->Name, te
							If Namespaces.Count > 0 Then
								Index = Globals.Namespaces.IndexOf(Cast(TypeElement Ptr, Namespaces.Object(Namespaces.Count - 1))->Name)
								If Index > -1 Then Cast(TypeElement Ptr, Globals.Namespaces.Object(Index))->Elements.Add te->Name, te
								For n_i As Integer = 0 To Namespaces.Count - 1
									te->OwnerNamespace &= IIf(n_i = 0, "", ".") & Namespaces.Item(n_i)
								Next
							End If
							_Deallocate(res1(n))
						Next
						Erase res1
					End If
				End If
			End If
			_Deallocate(res(j))
		Next
		Erase res
		If FormClosing Then
			MutexUnlock tlockSave
			If bOwnFile Then _Delete(File)
			Exit Sub
		End If
	Next
	Lines.Clear
	MutexUnlock tlockSave 'If LoadParameter <> LoadParam.OnlyFilePathOverwrite Then
	If CInt(LoadParameter <> LoadParam.OnlyFilePath) AndAlso CInt(LoadParameter <> LoadParam.OnlyFilePathOverwrite) AndAlso CInt(LoadParameter <> LoadParam.OnlyFilePathOverwriteWithContent) Then
		'A copy: tlockSave is not held here, the main thread clears the lists of a changed file (#749)
		Dim As WStringList Incs
		Dim As IntegerList IncLines
		Dim As WStringList IncConditions
		CopyIncludes File, Incs, IncLines, IncConditions
		If bOwnFile Then _Delete(File)
		For i As Integer = 0 To Incs.Count - 1
			LoadFunctions Incs.Item(i), , Types, Enums, Functions, TypeProcedures, Args
			If FormClosing Then Exit Sub
		Next
	End If
End Sub

tlock = MutexCreate()
'LoadFunctionsCount and the status bar of LoadFunctions (not tlock: the threads wait for the main thread there)
tlockSave = MutexCreate()
tlockToDo = MutexCreate()
tlockGDB = MutexCreate()
tlockSuggestions = MutexCreate()

tlockIncludeFiles = MutexCreate()

'LoadFunctionsCount: the threads of LoadFunctions start and end at the same time, += and -= without a lock lost a change
Dim Shared As Any Ptr tlockCount
tlockCount = MutexCreate()

tlockLoadPaths = MutexCreate()
tlockMacroFiles = MutexCreate()

'Adds a path to LoadPaths, the threads of LoadFunctions get a pointer to it. Also LoadSuggestions adds from its thread
Function AddLoadPath(ByRef Path As WString, ByRef bAdded As Boolean = False) As WString Ptr
	MutexLock tlockLoadPaths
	bAdded = Not LoadPaths.Contains(Path)
	If bAdded Then LoadPaths.Add Path
	Function = @LoadPaths.Item(LoadPaths.IndexOf(Path))
	MutexUnlock tlockLoadPaths
End Function

Function IncludeFilesObject(ByRef Path As WString) As Any Ptr
	Dim As Any Ptr File
	Dim As Integer Idx = -1
	MutexLock tlockIncludeFiles
	If IncludeFiles.Contains(Path, , , , Idx) Then File = IncludeFiles.Object(Idx)
	MutexUnlock tlockIncludeFiles
	Return File
End Function

Function IncludeFilesContains(ByRef Path As WString) As Boolean
	MutexLock tlockIncludeFiles
	Function = IncludeFiles.Contains(Path)
	MutexUnlock tlockIncludeFiles
End Function

Sub CopyIncludes(File As Any Ptr, ByRef Incs As WStringList, ByRef IncLines As IntegerList, ByRef IncConditions As WStringList)
	If File = 0 Then Exit Sub
	MutexLock tlockIncludeFiles
	With *Cast(EditControlContent Ptr, File)
		For i As Integer = 0 To .Includes.Count - 1
			Incs.Add .Includes.Item(i), .Includes.Object(i)
			IncLines.Add IIf(i < .IncludeLines.Count, .IncludeLines.Item(i), 0)
			If i < .IncludeConditions.Count Then IncConditions.Add .IncludeConditions.Item(i) Else IncConditions.Add ""
		Next
	End With
	MutexUnlock tlockIncludeFiles
End Sub

'The status bar and the tabs at the start (Finished = False) and at the end of the threads of LoadFunctions
Sub UpdateLoadFunctionsStatus(Finished As Boolean)
	If Not Finished Then
		stBar.Panels[2]->Caption = ""
		Exit Sub
	End If
	'Other threads started after it: the last of them shows the end
	If LoadFunctionsCount <> 0 Then Exit Sub
	stBar.Panels[2]->Caption = ML("IntelliSense fully loaded")
	'The tabs: tmrIncludedNames_Timer. Here can be a thread, the main thread can close a tab at the same time
End Sub

#if defined(__USE_GTK__) AndAlso Not defined(__FB_WIN32__)
	'The threads of LoadFunctions don't change the status bar and the tabs themselves, the main thread does it: the
	'controls and their strings are only of the main thread. ThreadsEnter (gdk_threads_enter) does not lock anything
	'in GTK3: the caption was reallocated by a thread while the main thread read it, heap corruption and crashes in
	'malloc after a new project on machines with many cores (#749)
	Function LoadFunctionsStatusIdle cdecl(ByVal Finished As gpointer) As gboolean
		If Not FormClosing Then UpdateLoadFunctionsStatus Finished <> 0
		Return False
	End Function
#endif

Private Sub PostLoadFunctionsStatus(Finished As Boolean)
	#if defined(__USE_GTK__) AndAlso Not defined(__FB_WIN32__)
		g_idle_add(Cast(GSourceFunc, @LoadFunctionsStatusIdle), Cast(gpointer, IIf(Finished, 1, 0)))
	#else
		UpdateLoadFunctionsStatus Finished
	#endif
End Sub

Sub StartOfLoadFunctions
	MutexLock tlockCount
	LoadFunctionsCount += 1
	Dim As Boolean bFirst = LoadFunctionsCount = 1
	MutexUnlock tlockCount
	'Before tlock: the caption waits for the main thread (macOS: dispatch_sync), a busy main thread must not hold
	'the other threads of LoadFunctions
	If bFirst Then PostLoadFunctionsStatus False
	MutexLock tlock
End Sub

Sub EndOfLoadFunctions
	MutexLock tlockCount
	LoadFunctionsCount -= 1
	Dim As Boolean Finished = LoadFunctionsCount = 0
	If Finished Then LoadFunctionsVersion += 1
	MutexUnlock tlockCount
	MutexUnlock tlock
	'After tlock (StartOfLoadFunctions): the status bar and the tabs wait for the main thread
	If Finished Then PostLoadFunctionsStatus True
End Sub

Sub LoadFunctionsSub(Param As Any Ptr)
	StartOfLoadFunctions
	If Not FormClosing Then
		If Not IncludeFilesContains(QWString(Param)) Then LoadFunctions QWString(Param), FilePathAndIncludeFiles, Globals.Types, Globals.Enums, Globals.Functions, Globals.TypeProcedures, Globals.Args
	End If
	EndOfLoadFunctions
End Sub

Sub LoadOnlyFilePath(Param As Any Ptr)
	StartOfLoadFunctions
	If Not FormClosing Then
		If Not IncludeFilesContains(QWString(Param)) Then LoadFunctions QWString(Param), LoadParam.OnlyFilePath, Globals.Types, Globals.Enums, Globals.Functions, Globals.TypeProcedures, Globals.Args
	End If
	EndOfLoadFunctions
End Sub

Sub LoadOnlyFilePathOverwrite(Param As Any Ptr)
	StartOfLoadFunctions
	If Not FormClosing Then
		LoadFunctions QWString(Param), LoadParam.OnlyFilePathOverwrite, Globals.Types, Globals.Enums, Globals.Functions, Globals.TypeProcedures, Globals.Args
	End If
	EndOfLoadFunctions
End Sub

Sub LoadOnlyFilePathOverwriteWithContent(Param As Any Ptr)
	StartOfLoadFunctions
	If Not FormClosing Then
		LoadFunctions Cast(EditControlContent Ptr, Param)->FileName, LoadParam.OnlyFilePathOverwriteWithContent, Globals.Types, Globals.Enums, Globals.Functions, Globals.TypeProcedures, Globals.Args, , , Param
	End If
	EndOfLoadFunctions
End Sub

Sub LoadOnlyIncludeFiles(Param As Any Ptr)
	StartOfLoadFunctions
	If Not FormClosing Then
		LoadFunctions QWString(Param), LoadParam.OnlyIncludeFiles, Globals.Types, Globals.Enums, Globals.Functions, Globals.TypeProcedures, Globals.Args
	End If
	EndOfLoadFunctions
End Sub

Enum Paragraph
	parStart
	parSyntax
	parUsage
	parParameters
	parReturnValue
	parDescription
	parExample
	parDifferencesFromQB
	parSeeAlso
End Enum

Sub LoadHelp
	Dim As WStringOrStringList Ptr pFunctions = @Globals.Functions
	Dim As Boolean InEnglish
	Dim As Integer Fn = FreeFile_, tEncode
	If LCase(App.CurLanguage) = "english" OrElse Dir(ExePath & "/Settings/Others/KeywordsHelp." & App.CurLanguage & ".txt") = "" Then
		InEnglish = True
		WLet(KeywordsHelpPath, ExePath & "/Settings/Others/KeywordsHelp.txt")
	Else
		WLet(KeywordsHelpPath, ExePath & "/Settings/Others/KeywordsHelp." & App.CurLanguage & ".txt")
	End If
	Dim As Integer Result = -1
	Result = Open(*KeywordsHelpPath For Input Encoding "utf-8" As #Fn)
	If Result <> 0 Then Result = Open(*KeywordsHelpPath For Input Encoding "utf-16" As #Fn)
	If Result <> 0 Then Result = Open(*KeywordsHelpPath For Input Encoding "utf-32" As #Fn)
	If Result <> 0 Then Result = Open(*KeywordsHelpPath For Input As #Fn): tEncode= 1
	If Result = 0 Then
		#ifdef __FB_WIN32__
			If tEncode = 1 AndAlso Not InEnglish Then MsgBox ML("The file encoding is not UTF-8 (BOM). You should convert it to UTF-8 (BOM).") & Chr(13, 10) & *KeywordsHelpPath
		#endif
		Dim As TypeElement Ptr te, te1
		Dim As WString * 1024 Buff, StartBuff, bTrim
		Dim As Boolean bStart, bStartEnd, bDescriptionStart, bDescriptionEnd, bReturnValueStart, bOperator
		Dim As Paragraph Parag
		Dim As WString * 1024 MLSyntax = ML("Syntax"), MLUsage = ML("Usage"), MLParameters = ML("Parameters"), MLReturnValue = ML("Return Value"), MLDescription = ML("Description"), _
		MLExample = ML("Example"), MLDifferencesFromQB = ML("Differences from QB"), MLSeeAlso = ML("See also"), MLMoreDetails = ML("More details ..."), MLDot = ML(".")
		Dim As Integer Pos2, Pos1, LineNumber
		Do Until EOF(Fn)
			LineNumber += 1
			Line Input #Fn, Buff
			If Trim(Buff) = "" Then Continue Do
			If StartsWith(Buff, "---") Then
				If StartsWith(Buff, "------------ KeyWin32AbnormalTermination") Then
					pFunctions = @GlobalFunctionsHelp
				End If
				bStart = True : bDescriptionStart = False : bReturnValueStart = False
				Parag = parStart
			ElseIf Buff = "Syntax" OrElse Buff = MLSyntax Then
				Parag = parSyntax
			ElseIf Buff = "Usage" OrElse Buff = MLUsage Then
				Parag = parUsage
			ElseIf Buff = "Parameters" OrElse Buff = MLParameters Then
				Parag = parParameters
			ElseIf Buff = "Return Value" OrElse Buff = MLReturnValue Then
				Parag = parReturnValue: bReturnValueStart = True
			ElseIf Buff = "Description" OrElse Buff = MLDescription Then
				Parag = parDescription : bDescriptionStart = True
			ElseIf Buff = "Example" OrElse Buff = MLExample Then
				Parag = parExample
			ElseIf Buff = "Differences from QB" OrElse Buff = MLDifferencesFromQB Then
				Parag = parDifferencesFromQB
			ElseIf Buff = "See also" OrElse Buff = MLSeeAlso Then
				Parag = parSeeAlso
			Else
				If bStart Then
					If te <> 0 Then
						If bDescriptionEnd = False Then  ' the last one not add ending
							te->Comment &= " " & " <a href=""" & *KeywordsHelpPath & "|" & Str(LineNumber) & "|" & MLMoreDetails & "|" & StartBuff & """>" & MLMoreDetails & !"</a>\r"
							bDescriptionEnd = True
						End If
						If te->Name = "Print" Then
							te1 = _New( TypeElement)
							te1->Name = "?"
							te1->DisplayName = te->DisplayName
							te1->ElementType = te->ElementType
							te1->FileName = te->FileName
							te1->Parameters = te->Parameters
							te1->Comment = te->Comment
							pFunctions->Add te1->Name, te1
						ElseIf te->Name = "#include" Then
							te1 = _New( TypeElement)
							te1->Name = "once"
							te1->DisplayName = te->DisplayName
							te1->ElementType = te->ElementType
							te1->FileName = te->FileName
							te1->Parameters = te->Parameters
							te1->Comment = te->Comment
							pFunctions->Add te1->Name, te1
						End If
					End If
					bTrim = Trim(Buff)
					Pos2 = InStr(bTrim, "   ")  ' For good understanding, KeyWords + "   " + Local
					If Pos2 > 0 Then bTrim = Trim(Left(bTrim, Pos2))
					StartBuff = bTrim
					bOperator = False
					If StartsWith(bTrim, "Operator ") Then bOperator = True: bTrim = Trim(Mid(bTrim, 10))
					If StartsWith(bTrim, "Placement ") Then bTrim = Trim(Mid(bTrim, 11))
					Pos1 = InStr(bTrim, " ")
					If Pos1 > 0 Then bTrim = Left(bTrim, Pos1 - 1)
					Pos1 = InStr(bTrim, "...")
					If Pos1 > 0 Then bTrim = Left(bTrim, Pos1 - 1)
					Pos1 = InStr(bTrim, "(")
					If Pos1 = 1 Then bTrim = Mid(bTrim, Pos1 + 1) Else If Pos1 > 1 Then bTrim = Left(bTrim, Pos1 - 1)
					te = _New( TypeElement)
					te->Name = bTrim
					te->DisplayName = Trim(Buff)
					If bOperator Then
						te->ElementType = E_KeywordOperator
					Else
						te->ElementType = E_Keyword
					End If
					te->FileName = *KeywordsHelpPath
					pFunctions->Add te->Name, te
					bStartEnd = False
					bDescriptionEnd = False
					te->Comment = "<a href=""" & *KeywordsHelpPath & "|" & Str(LineNumber) & "|" & MLMoreDetails & "|" & StartBuff & """>" & IIf(Pos2 = 0, Trim(Buff), Left(Trim(Buff), Pos2)) & !"</a>\r   " & IIf(Pos2 = 0, "", LTrim(Mid(Trim(Buff), Pos2)))
					'DebugPrint  "te->Name " & te->Name, , False, False
					'Print te->Name
				ElseIf Parag = parStart Then
					If Buff <> "" AndAlso te <> 0 Then
						If te->Comment = "" Then
							te->Comment = Buff
						Else
							te->Comment &= " " & LTrim(Buff, !"\t")
						End If
						'DebugPrint  "te->Comment " & te->Comment, , False, False
					End If
				ElseIf Parag = parSyntax Then
					If Not bStartEnd Then
						If te <> 0 AndAlso Not EndsWith(te->Comment, ".") Then te->Comment &= "."
						bStartEnd = True
					End If
					If te <> 0 AndAlso Trim(Buff) <> "" Then
						If StartsWith(Trim(Buff), "Declare ") AndAlso te->Name <> "Declare" Then
							bTrim = LTrim(Mid(LTrim(Buff), 9))
							If StartsWith(bTrim, "Function ") Then
								Buff = LTrim(Mid(LTrim(bTrim), 10))
								te->ElementType = E_KeywordFunction
							ElseIf StartsWith(bTrim, "Sub ") Then
								Buff = LTrim(Mid(LTrim(bTrim), 5))
								te->ElementType = E_KeywordSub
							ElseIf StartsWith(bTrim, "Operator ") Then
								Buff = LTrim(Mid(LTrim(bTrim), 10))
								te->ElementType = E_KeywordOperator
							End If
						End If
						If te->Parameters = "" Then
							te->Parameters = Buff
						ElseIf EndsWith(te->Parameters, " ") Then
							te->Parameters &= LTrim(Buff)
						Else
							te->Parameters &= !"\r" & Buff
						End If
					End If
				ElseIf Parag = parUsage Then
					'If Buff <> "" AndAlso te <> 0 Then te->Comment &= !"\r" & Trim(Buff)
				ElseIf Parag = parParameters Then
					'If Buff <> "" AndAlso te <> 0 Then te->Comment &= !"\r" & Trim(Buff)
				ElseIf Parag = parReturnValue Then
					If Buff <> "" AndAlso te <> 0 Then
						If bReturnValueStart Then
							te->Comment &= !"\r" & MLReturnValue & !"\r   " & Buff '"<a href=""" & *KeywordsHelpPath & "~" & Str(LineNumber) & "~" & MLMoreDetails & "~" & StartBuff & """>" & MLReturnValue & !"</a>\r " & Trim(Buff)
						Else
							te->Comment &= !"\r" & Trim(Buff)
							bReturnValueStart = False
						End If
					End If
				ElseIf Parag = parDescription Then
					If Not bDescriptionEnd Then
						Pos1 = InStr(Buff, MLDot) 'you must add "." to your language file for good local showing
						If Pos1 = InStr(Buff, "...") Then Pos1 = InStr(Pos1 + 3, Buff, MLDot)
						'If Pos1 < 100 Then Pos1 = 100
						If Pos1 > 0 Then
							Buff = Left(Buff, Pos1) & " <a href=""" & *KeywordsHelpPath & "|" & Str(LineNumber) & "|" & MLMoreDetails & "|" & StartBuff & """>" & MLMoreDetails & !"</a>\r"
							bDescriptionEnd = True
						End If
						If Buff <> "" AndAlso te <> 0 Then
							If bDescriptionStart Then
								te->Comment &= !"\r" & MLDescription & !"\r   " & Buff '!"\r<a href=""" & *KeywordsHelpPath & "~" & Str(LineNumber) & "~" & MLMoreDetails & "~" & StartBuff & """>" & MLDescription & !"</a>\r " & Trim(Buff)
							Else
								te->Comment &= " " & Trim(Buff)
							End If
						End If
						bDescriptionStart = False
					End If
				ElseIf Parag = parExample Then
					
				ElseIf Parag = parDifferencesFromQB Then
					
				ElseIf Parag = parSeeAlso Then
					If te <> 0 AndAlso EndsWith(te->Parameters, !"\r") Then te->Parameters = Left(te->Parameters, Len(te->Parameters) - 1)
					If bDescriptionEnd = False Then
						te->Comment &= " <a href=""" & *KeywordsHelpPath & "|" & Str(LineNumber) & "|" & MLMoreDetails & "|" & StartBuff & """>" & MLMoreDetails & !"</a>\r"
						bDescriptionEnd = True
					End If
				End If
				bStart = False
			End If
		Loop
	End If
	CloseFile_(Fn)
	pFunctions = @GlobalAsmFunctionsHelp
	InEnglish = False
	Fn = FreeFile_
	If LCase(App.CurLanguage) = "english" OrElse Dir(ExePath & "/Settings/Others/AsmKeywordsHelp." & App.CurLanguage & ".txt") = "" Then
		InEnglish = True
		WLet(AsmKeywordsHelpPath, ExePath & "/Settings/Others/AsmKeywordsHelp.txt")
	Else
		WLet(AsmKeywordsHelpPath, ExePath & "/Settings/Others/AsmKeywordsHelp." & App.CurLanguage & ".txt")
	End If
	Result = -1
	Result = Open(*AsmKeywordsHelpPath For Input Encoding "utf-8" As #Fn)
	If Result <> 0 Then Result = Open(*AsmKeywordsHelpPath For Input Encoding "utf-16" As #Fn)
	If Result <> 0 Then Result = Open(*AsmKeywordsHelpPath For Input Encoding "utf-32" As #Fn)
	If Result <> 0 Then Result = Open(*AsmKeywordsHelpPath For Input As #Fn): tEncode= 1
	If Result = 0 Then
		#ifdef __FB_WIN32__
			If tEncode = 1 AndAlso Not InEnglish Then MsgBox ML("The file encoding is not UTF-8 (BOM). You should convert it to UTF-8 (BOM).") & Chr(13, 10) & *AsmKeywordsHelpPath
		#endif
		Dim As TypeElement Ptr te, te1
		Dim As WString * 1024 Buff, StartBuff, bTrim
		Dim As Boolean bAsmCommand, bExampleStarted
		Dim As Paragraph Parag
		Dim As List Commands
		Dim As WString * 1024 MLSyntax = ML("Syntax"), MLExample = ML("Example"), MLMoreDetails = ML("More details ..."), MLDot = ML(".")
		Dim As Integer Pos1, Pos2, LineNumber
		Do Until EOF(Fn)
			LineNumber += 1
			Line Input #Fn, Buff
			If Trim(Buff) = "" Then Continue Do
			Dim As UString res(Any)
			Pos1 = InStr(Buff, " — ")
			bAsmCommand = False
			If Pos1 > 0 Then
				bAsmCommand = True
				Split(Left(Buff, Pos1 - 1), ", ", res())
				For i As Integer = 0 To UBound(res)
					If InStr(Trim(res(i)), " ") Then bAsmCommand = False: Exit For
				Next
			End If
			If bAsmCommand Then
				Parag = parStart
				Commands.Clear
				For i As Integer = 0 To UBound(res)
					te = _New( TypeElement)
					te->Name = Trim(res(i))
					te->DisplayName = Trim(res(i))
					te->ElementType = E_Keyword
					te->FileName = *AsmKeywordsHelpPath
					te->Comment = "<a href=""" & *AsmKeywordsHelpPath & "|" & Str(LineNumber - 1) & "|" & te->Name & "|" & te->Name & """>" & te->Name & !"</a>\r   " & Mid(Buff, Pos1 + 3) & !"\r"
					pFunctions->Add te->Name, te
					Commands.Add te
				Next
			ElseIf Buff = "Syntax" OrElse Buff = MLSyntax Then
				Parag = parSyntax
			ElseIf Buff = "Example" OrElse Buff = "Examples" OrElse Buff = MLExample Then
				Parag = parExample
				bExampleStarted = True
			ElseIf Buff = "Arithmetic And Logic Instructions" Then
				
			Else
				If Parag = parStart Then
					For i As Integer = 0 To Commands.Count - 1
						te = Commands.Item(i)
						If te->Comment = "" Then
							te->Comment = Buff
						Else
							te->Comment &= "   " & LTrim(Buff, !"\t")
						End If
					Next i
				ElseIf Parag = parSyntax Then
					For i As Integer = 0 To Commands.Count - 1
						te = Commands.Item(i)
						If te->Parameters = "" Then
							te->Parameters = Buff
						ElseIf EndsWith(te->Parameters, " ") Then
							te->Parameters &= LTrim(Buff)
						Else
							te->Parameters &= !"\r" & Buff
						End If
					Next
				ElseIf Parag = parExample Then
					For i As Integer = 0 To Commands.Count - 1
						te = Commands.Item(i)
						If bExampleStarted Then
							te->Comment &= !"\r\r" & MLExample & !"\r   " & Buff
							bExampleStarted	= False
						Else
							te->Comment &= !"\r" & "   " & Trim(Buff)
						End If
					Next
				End If
			End If
		Loop
	End If
	CloseFile_(Fn)
End Sub

Sub LoadSnippets
	Dim As UString f
	f = Dir(ExePath & "/Settings/Snippets/*.ini")
	While f <> ""
		Dim As Integer i, Pos1, Pos2, Pos3
		Dim As Integer Fn = FreeFile_, Result
		Dim As WString * 2048 Buff, Parameters, NewParameters
		Dim As TypeElement Ptr te, teParam
		Dim As UString FileName = ExePath & "/Settings/Snippets/" & f
		Result = Open(FileName For Input Encoding "utf-8" As #Fn)
		If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-16" As #Fn)
		If Result <> 0 Then Result = Open(FileName For Input Encoding "utf-32" As #Fn)
		If Result <> 0 Then Result = Open(FileName For Input As #Fn)
		If Result = 0 Then
			Do Until EOF(Fn)
				Line Input #Fn, Buff
				Pos1 = InStr(Buff, "=")
				If (Len(Trim(Buff, Any !"\t ")) > 0) AndAlso (Pos1 > 0) AndAlso Trim(Mid(Buff, Pos1 + 1), Any !"\t ") <> "" Then
					te = _New( TypeElement)
					te->Name = Trim(Mid(Buff, 1, Pos1 - 1), Any !"\t ")
					te->DisplayName = te->Name
					te->ElementType = E_Snippet
					Parameters = Trim(Mid(Buff, Pos1 + 1), Any !"\t ")
					Parameters = Replace(Parameters, "\r", !"\r")
					Parameters = Replace(Parameters, "\t", !"\t")
					te->Comment = te->Name
					Snippets.Add te->Name, te
					'Placeholders: ${N:default}, ${N} and $N; a repeated N gets the text of the first one.
					'The position is taken from the already built text, so it is right on every line.
					Dim As Integer s = 1, idx
					Dim As String Number
					Pos1 = InStr(Parameters, "$")
					NewParameters = ""
					Do While Pos1 > 0
						NewParameters &= Mid(Parameters, s, Pos1 - s)
						Number = ""
						Dim As UString DisplayName
						If Mid(Parameters, Pos1 + 1, 1) = "{" Then
							Pos3 = InStr(Pos1 + 2, Parameters, "}")
							If Pos3 = 0 Then Pos3 = Len(Parameters) + 1
							Pos2 = InStr(Pos1 + 2, Parameters, ":")
							If Pos2 > 0 AndAlso Pos2 < Pos3 Then
								Number = Mid(Parameters, Pos1 + 2, Pos2 - Pos1 - 2)
								DisplayName = Mid(Parameters, Pos2 + 1, Pos3 - Pos2 - 1)
							Else
								Number = Mid(Parameters, Pos1 + 2, Pos3 - Pos1 - 2)
								If Number <> "" AndAlso te->Elements.Contains(Number, , , , idx) Then DisplayName = Cast(TypeElement Ptr, te->Elements.Object(idx))->DisplayName
							End If
							s = Pos3 + 1
						Else
							i = Pos1 + 1
							Do While i <= Len(Parameters) AndAlso Mid(Parameters, i, 1) >= "0" AndAlso Mid(Parameters, i, 1) <= "9"
								Number &= Mid(Parameters, i, 1)
								i += 1
							Loop
							If Number <> "" AndAlso te->Elements.Contains(Number, , , , idx) Then DisplayName = Cast(TypeElement Ptr, te->Elements.Object(idx))->DisplayName
							s = i
						End If
						If Number = "" Then
							'Not a placeholder: the $ stays in the text
							NewParameters &= "$"
							If s <= Pos1 Then s = Pos1 + 1
						Else
							teParam = _New(TypeElement)
							teParam->ElementType = E_Snippet
							teParam->Name = Number
							teParam->DisplayName = DisplayName
							teParam->StartLine = InStrCount(NewParameters, !"\r")
							teParam->EndLine = teParam->StartLine
							teParam->StartChar = Len(NewParameters) - InStrRev(NewParameters, !"\r")
							teParam->EndChar = teParam->StartChar + Len(DisplayName)
							te->Elements.Add teParam->Name, teParam
							NewParameters &= DisplayName
						End If
						Pos1 = InStr(s, Parameters, "$")
					Loop
					NewParameters &= Mid(Parameters, s)
					te->Parameters = NewParameters
					te->Elements.Sort
				End If
			Loop
			Snippets.Sort
		End If
		CloseFile_(Fn)
		f = Dir()
	Wend
End Sub

Function GetTypeLink(ByRef TypeName As String, ByVal bMarkDown As Boolean = False) As String
	'putFont As Function(ByVal pThis As Any Ptr,ByVal pVal As IFontDisp Ptr) As HRESULT
	Dim As String NewTypeName
	If bMarkDown Then
		If StartsWith(TypeName, "Const ") Then
			NewTypeName = Trim(Mid(TypeName, 7))
			Return "[`Const`](""https://www.freebasic.net/wiki/KeyPgConst"")" & IIf(pkeywords1 <> 0 AndAlso pkeywords1->Contains(NewTypeName), "[`" & NewTypeName & "`]" & "(a href=""https://www.freebasic.net/wiki/KeyPg" & NewTypeName & """)", "[`" & NewTypeName & "`]")
		Else
			Dim As Integer posi = InStrRev(LCase(TypeName), " as ") + 4
			If posi < 5 Then posi = 1
			NewTypeName = Trim(Mid(TypeName, posi))
			Return IIf(pkeywords1 <> 0 AndAlso pkeywords1->Contains(NewTypeName), "[`" & NewTypeName & "`](""https://www.freebasic.net/wiki/KeyPg" & NewTypeName & """)" , "[`" & NewTypeName & "`]")
		End If
	Else
		If StartsWith(TypeName, "Const ") Then
			NewTypeName = Trim(Mid(TypeName, 7))
			Return "<a href=""https://www.freebasic.net/wiki/KeyPgConst"">Const</a> " & IIf(pkeywords1 <> 0 AndAlso pkeywords1->Contains(NewTypeName), "<a href=""https://www.freebasic.net/wiki/KeyPg" & NewTypeName & """>" & NewTypeName & "</a>", "[[" & NewTypeName & "]]")
		Else
			Dim As Integer posi = InStrRev(LCase(TypeName), " as ") + 4
			If posi < 5 Then posi = 1
			NewTypeName = Trim(Mid(TypeName, posi))
			Return IIf(pkeywords1 <> 0 AndAlso pkeywords1->Contains(NewTypeName), "<a href=""https://www.freebasic.net/wiki/KeyPg" & NewTypeName & """>" & NewTypeName & "</a>", "[[" & NewTypeName & "]]")
		End If
	End If
End Function

#ifdef __USE_GTK__
	'GTK: the pictures of the toolbox are the icons of the theme with the names of the files in the resources of the
	'libraries; Chr(10) & "Name=FileName" & Chr(10) & ... of the pictures of the .rc files with other file names
	Dim Shared As String ToolBoxIconNames

	Sub LoadToolBoxIconNames(ByRef RcFile As String)
		Dim As Integer Fn = FreeFile
		If Open(RcFile For Input As #Fn) <> 0 Then Exit Sub
		If ToolBoxIconNames = "" Then ToolBoxIconNames = Chr(10)
		Dim As String sLine
		Do Until EOF(Fn)
			Line Input #Fn, sLine
			sLine = Trim(sLine, Any !" \t\r")
			Dim As Integer Pos1 = InStr(sLine, " "), Pos2 = InStr(sLine, """")
			If Pos1 = 0 OrElse Pos2 = 0 OrElse Pos2 < Pos1 Then Continue Do
			If UCase(Trim(Mid(sLine, Pos1, Pos2 - Pos1))) <> "PNG" Then Continue Do
			Dim As String sName = Left(sLine, Pos1 - 1)
			Dim As String sFile = Replace(Mid(sLine, Pos2 + 1, InStr(Pos2 + 1, sLine, """") - Pos2 - 1), "\", "/")
			sFile = Mid(sFile, InStrRev(sFile, "/") + 1)
			If LCase(Right(sFile, 4)) = ".png" Then sFile = Left(sFile, Len(sFile) - 4)
			If sFile = sName OrElse sFile = "" Then Continue Do
			If InStr(LCase(ToolBoxIconNames), Chr(10) & LCase(sName) & "=") = 0 Then ToolBoxIconNames &= sName & "=" & sFile & Chr(10)
		Loop
		Close #Fn
	End Sub

	Function ToolBoxIconName(ByRef ControlName As String) As String
		Dim As Integer Pos1 = InStr(LCase(ToolBoxIconNames), Chr(10) & LCase(ControlName) & "=")
		If Pos1 = 0 Then Return ControlName
		Pos1 += Len(ControlName) + 2
		Return Mid(ToolBoxIconNames, Pos1, InStr(Pos1, ToolBoxIconNames, Chr(10)) - Pos1)
	End Function
#endif

Sub LoadToolBox(ForLibrary As Library Ptr = 0)
	Dim As String f
	Dim As Integer i, j
	Dim As My.Sys.Drawing.Cursor cur
	Dim As String IncludePath
	Dim As UString MFF, Temp
	Dim As UInteger Attr
	Dim As Library Ptr MFFCtlLibrary
	#ifdef __USE_JNI__
		'Android: MyFbFramework is in the library of the IDE (DesignerStatic.bi), the path only names its folder
		MFF = "Controls/MyFbFramework/mff"
	#elseif Not defined(__USE_GTK__)
		#ifdef __FB_64BIT__
			MFF = IIf(i = 0, "Controls\MyFbFramework\mff64.dll", "")
		#else
			MFF = IIf(i = 0, "Controls\MyFbFramework\mff32.dll", "")
		#endif
	#else
		#ifndef __USE_GTK2__
			#ifdef __FB_WIN32__
				#ifdef __FB_64BIT__
					#ifdef __USE_GTK4__
						MFF = IIf(i = 0, "Controls/MyFbFramework/mff64_gtk4.dll", "")
					#else
						MFF = IIf(i = 0, "Controls/MyFbFramework/mff64_gtk3.dll", "")
					#endif
				#else
					MFF = IIf(i = 0, "Controls/MyFbFramework/mff32_gtk3.dll", "")
				#endif
			#else
				#ifdef __FB_64BIT__
					#ifdef __USE_GTK4__
						MFF = IIf(i = 0, "Controls/MyFbFramework/libmff64_gtk4.so", "")
					#else
						MFF = IIf(i = 0, "Controls/MyFbFramework/libmff64_gtk3.so", "")
					#endif
				#else
					MFF = IIf(i = 0, "Controls/MyFbFramework/libmff32_gtk3.so", "")
				#endif
			#endif
		#else
			#ifdef __FB_WIN32__
				#ifdef __FB_64BIT__
					MFF = IIf(i = 0, "Controls/MyFbFramework/mff64_gtk2.dll", "")
				#else
					MFF = IIf(i = 0, "Controls/MyFbFramework/mff32_gtk2.dll", "")
				#endif
			#else
				#ifdef __FB_64BIT__
					MFF = IIf(i = 0, "Controls/MyFbFramework/libmff64_gtk2.so", "")
				#else
					MFF = IIf(i = 0, "Controls/MyFbFramework/libmff32_gtk2.so", "")
				#endif
			#endif
		#endif
	#endif
	If ForLibrary = 0 Then
		IncludeMFFPath = iniSettings.ReadBool("Options", "IncludeMFFPath", True)
		WLet(MFFPath, iniSettings.ReadString("Options", "MFFPath", "./Controls/MyFbFramework"))
		Do Until iniSettings.KeyExists("ControlLibraries", "Path_" & WStr(i)) = -1
			Dim As IniFile ini
			Temp = iniSettings.ReadString("ControlLibraries", "Path_" & WStr(i), MFF)
			#ifdef __USE_APPLE__
				'The settings have the paths of Windows: the folders of the library would not be found
				Temp = GetOSPath(Temp)
				MFF = GetOSPath(MFF)
			#endif
			ini.Load GetFolderName(ResolvePath(Temp)) & "Settings.ini"
			Var CtlLibrary = _New(Library)
			CtlLibrary->Name = ini.ReadString("Setup", "Name")
			CtlLibrary->Tips = ini.ReadString("Setup", "Tips")
			CtlLibrary->Path = Temp
			CtlLibrary->HeadersFolder = ini.ReadString("Setup", "HeadersFolder")
			CtlLibrary->SourcesFolder = ini.ReadString("Setup", "SourcesFolder")
			CtlLibrary->IncludeFolder = GetFullPath(GetFullPath(ini.ReadString("Setup", "IncludeFolder"), Temp))
			CtlLibrary->Lib32Folder = GetFullPath(GetFullPath(ini.ReadString("Setup", "Lib32Folder"), Temp))
			CtlLibrary->Lib64Folder = GetFullPath(GetFullPath(ini.ReadString("Setup", "Lib64Folder"), Temp))
			CtlLibrary->Lib64ArmFolder = GetFullPath(GetFullPath(ini.ReadString("Setup", "Lib64ArmFolder"), Temp))
			CtlLibrary->LibX32Folder = GetFullPath(GetFullPath(ini.ReadString("Setup", "LibX32Folder"), Temp))
			CtlLibrary->LibX64Folder = GetFullPath(GetFullPath(ini.ReadString("Setup", "LibX64Folder"), Temp))
			CtlLibrary->Enabled = iniSettings.ReadBool("ControlLibraries", "Enabled_" & WStr(i), False)
			If Temp = MFF Then
				If CtlLibrary->HeadersFolder = "" Then CtlLibrary->HeadersFolder = "mff"
				If CtlLibrary->SourcesFolder = "" Then CtlLibrary->SourcesFolder = "mff"
				MFFCtlLibrary = CtlLibrary
			End If
			ControlLibraries.Add CtlLibrary
			i += 1
		Loop
	End If
	Dim As Library Ptr CtlLibrary
	For i = 0 To ControlLibraries.Count - 1
		CtlLibrary = ControlLibraries.Item(i)
		If ForLibrary <> 0 AndAlso CtlLibrary <> ForLibrary Then Continue For
		#if defined(__USE_JNI__) OrElse defined(__USE_WASM__) OrElse defined(__USE_APPLE__)
			'Web and Android: only MyFbFramework, which is in the program of the IDE (the same handle as in Designer.bas)
			CtlLibrary->Handle = IIf(InStr(LCase(CtlLibrary->Path), "mff"), Cast(Any Ptr, 1), 0)
			If CtlLibrary->Handle = 0 Then Continue For
			#if defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
				'The pictures of the toolbox (like the icon theme of GTK below): a full path, the designer changes the current folder
				AddResourceSearchPath GetOSPath(GetFolderName(GetFullPath(CtlLibrary->Path)) & "resources")
			#else
				'Web: the pictures of the toolbox are loaded by the browser from the folder of the library next to the page,
				'the ones whose files have other names are in the .rc file of its sources (PagePanel: Panel.png)
				AddResourceSearchPath GetFolderName(CtlLibrary->Path) & "resources"
				Dim As String RcFolder = GetFolderName(Replace(GetFullPath(CtlLibrary->Path), "\", "/")) & CtlLibrary->SourcesFolder & "/"
				Dim As String RcFile = Dir(RcFolder & "*.rc")
				If RcFile <> "" Then AddResourceFile RcFolder & RcFile
			#endif
		#else
			CtlLibrary->Handle = DyLibLoad(GetFullPath(CtlLibrary->Path))
			If Not FileExists(GetFullPath(CtlLibrary->Path)) Then
				MsgBox ML("File not found") & ": " & WChr(13, 10) & WChr(13, 10) & GetFullPath(CtlLibrary->Path) & WChr(13, 10) & WChr(13, 10) & ML("Can not load control to toolbox")
			ElseIf CtlLibrary->Handle = 0 Then
				MsgBox ML("File not loaded") & ": " & WChr(13, 10) & WChr(13, 10) & GetFullPath(CtlLibrary->Path) & WChr(13, 10) & WChr(13, 10) & ML("Can not load control to toolbox")
			End If
		#endif
		If Not CtlLibrary->Enabled Then Continue For
		#ifdef __USE_GTK__
			gtk_icon_theme_append_search_path(gtk_icon_theme_get_default(), ToUtf8(GetOSPath(GetFolderName(GetFullPath(CtlLibrary->Path)) & "/resources")))
			gtk_icon_theme_append_search_path(gtk_icon_theme_get_default(), ToUtf8(GetOSPath(GetFolderName(GetFullPath(CtlLibrary->Path)) & "/Resources")))
			'The pictures whose files have other names are in the .rc file of the sources (PagePanel: Panel.png)
			Dim As String RcFolder = GetOSPath(GetFullPath(GetFullPath(CtlLibrary->SourcesFolder, CtlLibrary->Path)))
			If Not EndsWith(RcFolder, Slash) Then RcFolder &= Slash
			Dim As String RcFile = Dir(RcFolder & "*.rc")
			If RcFile <> "" Then LoadToolBoxIconNames RcFolder & RcFile
		#endif
		IncludePath = GetFullPath(GetFullPath(CtlLibrary->HeadersFolder, CtlLibrary->Path))
		If Not EndsWith(IncludePath, Slash) Then IncludePath &= Slash
		f = Dir(IncludePath & "*.bi")
		While f <> ""
			LoadFunctions GetOSPath(IncludePath & f), LoadParam.OnlyFilePath, Comps, Globals.Enums, Globals.Functions, Globals.TypeProcedures, Globals.Args, , CtlLibrary
			f = Dir()
		Wend
		IncludePath = GetFullPath(GetFullPath(CtlLibrary->SourcesFolder, CtlLibrary->Path))
		If Not EndsWith(IncludePath, Slash) Then IncludePath &= Slash
		f = Dir(IncludePath & "*.bas")
		While f <> ""
			LoadFunctions GetOSPath(IncludePath & f), LoadParam.OnlyFilePath, Comps, Globals.Enums, Globals.Functions, Globals.TypeProcedures, Globals.Args, , CtlLibrary
			f = Dir()
		Wend
	Next i
	Comps.Sort
	Var iOld = -1, iNew = 0
	Dim As String it = "Cursor"
	Dim As String wikiFolder = ExePath & "/Controls/MyFbFramework/MyFbFramework.wiki/"
	Dim As String wikiTitle
	Dim As List ECLines, teList
	Dim As TypeElement Ptr tbi, tbi1, te, te1
	For i = 0 To Comps.Count - 1
		tbi = Cast(TypeElement Ptr, Comps.Object(i))
		If tbi=0 Then Continue For
		If LCase(Comps.Item(i)) = "control" OrElse LCase(Comps.Item(i)) = "containercontrol" OrElse LCase(Comps.Item(i)) = "menu" OrElse LCase(Comps.Item(i)) = "component" OrElse LCase(Comps.Item(i)) = "dialog" OrElse LCase(Comps.Item(i)) = "reportcontrol" Then Continue For
		'The element of a report item in the designer of the Web IDE, not a control of the user
		If LCase(Comps.Item(i)) = "reporthost" Then Continue For
		If tbi->ElementType = E_TypeCopy Then Continue For
		If ForLibrary <> 0 AndAlso tbi->Tag <> ForLibrary Then Continue For
		iNew = GetTypeControl(Comps.Item(i))
		tbi->ControlType = iNew
		If iNew = 0 Then Continue For
		it = Comps.Item(i)
		#ifndef __USE_GTK__
			Dim As Any Ptr LibHandle
			If tbi->Tag Then LibHandle = Cast(Library Ptr, tbi->Tag)->Handle
			imgListTools.Add it, it, LibHandle
			Var toolb = tbToolBox.Groups.Item(iNew - 1)->Buttons.Add(tbsCheckGroup, it, , @ToolBoxClick, it, it, it, True, Cast(ToolButtonState, tstEnabled Or tstWrap))
		#else
			Var toolb = tbToolBox.Groups.Item(iNew - 1)->Buttons.Add(tbsCheckGroup, ToolBoxIconName(it), , @ToolBoxClick, it, it, it, True, Cast(ToolButtonState, tstEnabled Or tstWrap))
		#endif
		toolb->Tag = Comps.Object(i)
		iOld = iNew
	Next i
	' HTML STYLE
	#if 0
		If Dir(wikiFolder) = "" Then MkDir wikiFolder
		Dim As String ControlParent, TmpControlName, TmpControlChildName, TmpControlSubName
		Dim As String ControlTypArr(0 To 5) = {"type", "Control", "Container Control", "Component", "Dialog", "Report Control"}
		Dim As Integer Posi
		Dim As Dictionary ControlParentDict
		If Dir(ExePath & "/Controls/MyFbFramework/ControlParent.csv") <> "" Then
			ControlParentDict.LoadFromFile(ExePath & "/Controls/MyFbFramework/ControlParent.csv")
		Else
			ControlParentDict.Add "NULL", "NULL"
		End If
		
		For i = 0 To Comps.Count - 1
			tbi = Cast(TypeElement Ptr, Comps.Object(i))
			If tbi = 0 OrElse tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			Dim As Integer Fn = FreeFile_
			Open wikiFolder & Comps.Item(i) & ".mediawiki" For Output As #Fn
			Print #Fn, "== Definition =="
			If Trim(tbi->OwnerNamespace) <> "" Then Print #Fn, "Namespace: [[" & tbi->OwnerNamespace & "]]"
			If tbi->ControlType = 0 Then
				Posi = ControlParentDict.IndexOfKey(Comps.Item(i))
				If Posi <> -1 Then TmpControlName = ControlParentDict.Item(Posi)->Text Else TmpControlName= ""
				Print #Fn,  "```" & Comps.Item(i) & "``` is a type or collection of the " & TmpControlName & " control, part of the freeBasic framework MyFbFramework."
			Else
				TmpControlName = Comps.Item(i)
				Print #Fn,  "```" & Comps.Item(i) & "``` is a " & ControlTypArr(tbi->ControlType) & " within the MyFbFramework."
				Print #Fn, "The " & TmpControlName & " control structure is highly analogous to the VB6, vb.net " & TmpControlName & " control, with similar components, properties, and behaviors but uses the syntax and conventions defined by the MyFbFramework."
			End If
			
			Print #Fn, ""
			Print #Fn, "'''" & Comps.Item(i) & "''' - " & tbi->Comment
			Print #Fn, ""
			Print #Fn, "== Properties =="
			Print #Fn, "<table>"
			Print #Fn, "<thead>"
			Print #Fn, "<tr class=""header"">"
			Print #Fn, "<th>Name</th>"
			Print #Fn, "<th>Description</th>"
			Print #Fn, "</tr>"
			Print #Fn, "</thead>"
			Print #Fn, "<tbody>"
			FPropertyItems.Clear
			TabWindow.FillProperties Comps.Item(i)
			FPropertyItems.Sort
			For j As Integer = 0 To FPropertyItems.Count - 1
				te = FPropertyItems.Object(j)
				If te = 0 OrElse te->ElementType <> ElementTypes.E_Field AndAlso te->ElementType <> ElementTypes.E_Property Then Continue For
				Var Pos1 = InStr(te->DisplayName, "[")
				If Pos1 > 0 Then wikiTitle = Trim(Left(te->DisplayName, Pos1 - 1)) Else wikiTitle = te->DisplayName
				Print #Fn, "<tr class=""property"">"
				Print #Fn, "<td><a href=""" & wikiTitle & """>" & FPropertyItems.Item(j) & "</a></td>"
				'Print #Fn, "<td>[[" & wikiTitle & "|" & FPropertyItems.Item(j) & "]]</td>"
				Print #Fn, "<td>" & te->Comment & "</td>"
				Print #Fn, "</tr>"
				Dim As Integer Fn1 = FreeFile_
				Open wikiFolder & wikiTitle & ".mediawiki" For Output As #Fn1
				Print #Fn1, "<h2>" & wikiTitle & " Property" & "</h2>"
				Print #Fn1, te->Comment
				If tbi->OwnerNamespace <> "" Then
					Print #Fn1, "<h2>Definition</h2>"
					Print #Fn1, "Namespace: [[" & tbi->OwnerNamespace & "]]"
				End If
				Posi = InStr(wikiTitle, ".")
				If Posi > 0 Then
					TmpControlChildName = Left(wikiTitle, Posi - 1)
					TmpControlSubName = Mid(wikiTitle, Posi + 1)
				Else
					TmpControlChildName = ""
					TmpControlSubName = wikiTitle
				End If
				
				If Posi > 0 Then
					If TmpControlName <> "" AndAlso TmpControlName <> TmpControlChildName Then
						Print #Fn1,  "```" & TmpControlSubName & "``` is property of the " & TmpControlChildName & " within the " & TmpControlName & " control, part of the freeBasic framework MyFbFramework."
					Else
						Print #Fn1,  "```" & TmpControlSubName & "``` is property of the "  & TmpControlChildName & " control, part of the freeBasic framework MyFbFramework."
					End If
				End If
				
				Print #Fn1, "<h2>Syntax</h2>"
				Print #Fn1, "```fb"
				Print #Fn1, te->Parameters
				Print #Fn1, "```"
				Print #Fn1, "<h2>Property Value</h2>"
				Print #Fn1, GetTypeLink(te->TypeName)
				Print #Fn1, "<h2>See also</h2>"
				Print #Fn1, "* [[" & Left(te->DisplayName, InStr(te->DisplayName, ".") - 1) & "]]"
				If Trim(TmpControlChildName) <> "" Then Print #Fn1, "`" & TmpControlChildName & "`[[" & TmpControlChildName & ".mediawiki]]"
				If TmpControlName <> "" AndAlso TmpControlName <> TmpControlChildName Then Print #Fn1, "[`" & TmpControlName & "`](" & TmpControlName & ".mediawiki)"
				CloseFile_(Fn1)
			Next
			Print #Fn, "</tbody>"
			Print #Fn, "</table>"
			Print #Fn, "== Methods =="
			Print #Fn, "<table>"
			Print #Fn, "<thead>"
			Print #Fn, "<tr class=""header"">"
			Print #Fn, "<th>Name</th>"
			Print #Fn, "<th>Description</th>"
			Print #Fn, "</tr>"
			Print #Fn, "</thead>"
			Print #Fn, "<tbody>"
			For j As Integer = 0 To FPropertyItems.Count - 1
				te = FPropertyItems.Object(j)
				If te = 0 OrElse te->ElementType <> ElementTypes.E_Function AndAlso te->ElementType <> ElementTypes.E_Sub AndAlso te->ElementType <> ElementTypes.E_Define AndAlso te->ElementType <> ElementTypes.E_Macro Then Continue For
				Var Pos1 = InStr(te->DisplayName, "[")
				If Pos1 > 0 Then wikiTitle = Trim(Left(te->DisplayName, Pos1 - 1)) Else wikiTitle = te->DisplayName
				Print #Fn, "<tr class=""method"">"
				Print #Fn, "<td><a href=""" & wikiTitle & """>" & FPropertyItems.Item(j) & "</a></td>"
				'Print #Fn, "<td>[[" & wikiTitle & "|" & FPropertyItems.Item(j) & "]]</td>"
				Print #Fn, "<td>" & te->Comment & "</td>"
				Print #Fn, "</tr>"
				If Not teList.Contains(te) Then
					teList.Add te
					Dim As Integer Fn1 = FreeFile_
					Open wikiFolder & wikiTitle & ".mediawiki" For Output As #Fn1
					Print #Fn1, "<h2>" & wikiTitle & " Method" & "</h2>"
					Print #Fn1, te->Comment
					If tbi->OwnerNamespace <> "" Then
						Print #Fn1, "<h2>Definition</h2>"
						Print #Fn1, "Namespace: [[" & tbi->OwnerNamespace & "]]"
					End If
					Posi = InStr(wikiTitle, ".")
					If Posi > 0 Then
						TmpControlChildName = Left(wikiTitle, Posi - 1)
						TmpControlSubName = Mid(wikiTitle, Posi + 1)
					Else
						TmpControlChildName = ""
						TmpControlSubName = wikiTitle
					End If
					If Posi > 0 Then
						If TmpControlName <> "" AndAlso TmpControlName <> TmpControlChildName Then
							Print #Fn1,  "```" & TmpControlSubName & "``` is method of the " & TmpControlChildName & " within the " & TmpControlName & " control, part of the freeBasic framework MyFbFramework."
						Else
							Print #Fn1,  "```" & TmpControlSubName & "``` is method of the " & TmpControlChildName & " control, part of the freeBasic framework MyFbFramework."
						End If
					End If
					
					Print #Fn1, "<h2>Syntax</h2>"
					Print #Fn1, "```fb"
					Print #Fn1, IIf(te->ElementType = ElementTypes.E_Function, "Declare Function", "Declare Sub") & " " & te->Parameters
					Print #Fn1, "```"
					Print #Fn1, ""
					Pos1 = InStr(te->Parameters, "(")
					If Pos1 > 0 Then
						SplitParameters te->Parameters, Pos1, Mid(te->Parameters, Pos1 + 1, Len(te->Parameters) - Pos1 - 1), te->FileName, te, te->StartLine, 0, ECLines, te->InCondition, te->Declaration, False
						Print #Fn1, "<h2>Parameters</h2>"
						Print #Fn1, "{|"
						Print #Fn1, "|'''Part'''||'''Type'''||'''Description'''"
						For k As Integer = 0 To te->Elements.Count - 1
							If Trim(te->Elements.Item(k)) = "" Then Continue For
							te1 = te->Elements.Object(k)
							Print #Fn1, "|-"
							Print #Fn1, "|<code>" & te->Elements.Item(k) & "</code>||" & GetTypeLink(te1->TypeName) & "||" & te1->Comment
						Next
						Print #Fn1, "|}"
					End If
					If te->ElementType = ElementTypes.E_Function Then
						Print #Fn1, ""
						Print #Fn1, "<h2>Return Value</h2>"
						Print #Fn1, GetTypeLink(te->TypeName)
					End If
					Print #Fn1, "<h2>See also</h2>"
					Print #Fn1, "* [[" & Left(te->DisplayName, InStr(te->DisplayName, ".") - 1) & "]]"
					If TmpControlName <> "" AndAlso TmpControlName <> TmpControlChildName Then Print #Fn1, "[`" & TmpControlName & "`](" & TmpControlName & ".mediawiki)"
					CloseFile_(Fn1)
				End If
			Next
			Print #Fn, "</tbody>"
			Print #Fn, "</table>"
			Print #Fn, "== Events =="
			If FPropertyItems.Count > 0 Then
				Print #Fn, "<table>"
				Print #Fn, "<thead>"
				Print #Fn, "<tr class=""header"">"
				Print #Fn, "<th>Name</th>"
				Print #Fn, "<th>Description</th>"
				Print #Fn, "</tr>"
				Print #Fn, "</thead>"
				Print #Fn, "<tbody>"
				For j As Integer = 0 To FPropertyItems.Count - 1
					te = FPropertyItems.Object(j)
					If te = 0 OrElse te->ElementType <> ElementTypes.E_Event Then Continue For
					Var Pos1 = InStr(te->DisplayName, "[")
					If Pos1 > 0 Then wikiTitle = Trim(Left(te->DisplayName, Pos1 - 1)) Else wikiTitle = te->DisplayName
					Print #Fn, "<tr class=""event"">"
					Print #Fn, "<td><a href=""" & wikiTitle & """>" & FPropertyItems.Item(j) & "</a></td>"
					'Print #Fn, "<td>[[" & wikiTitle & "|" & FPropertyItems.Item(j) & "]]</td>"
					Print #Fn, "<td>" & te->Comment & "</td>"
					Print #Fn, "</tr>"
					If Not teList.Contains(te) Then
						teList.Add te
						Dim As Integer Fn1 = FreeFile_
						Open wikiFolder & wikiTitle & ".mediawiki" For Output As #Fn1
						Print #Fn1, "<h2>" & wikiTitle & " Event" & "</h2>"
						Print #Fn1, te->Comment
						If tbi->OwnerNamespace <> "" Then
							Print #Fn1, "<h2>Definition</h2>"
							Print #Fn1, "Namespace: [[" & tbi->OwnerNamespace & "]]"
						End If
						Posi = InStr(wikiTitle, ".")
						If Posi > 0 Then
							TmpControlChildName = Left(wikiTitle, Posi - 1)
							TmpControlSubName = Mid(wikiTitle, Posi + 1)
						Else
							TmpControlChildName = ""
							TmpControlSubName = wikiTitle
						End If
						If Posi > 0 Then
							If TmpControlName <> "" AndAlso TmpControlName <> TmpControlChildName Then
								Print #Fn1,  "``" & TmpControlSubName & "``` is event of the " & TmpControlChildName & " within the " & TmpControlName & " control, part of the freeBasic framework MyFbFramework."
							Else
								Print #Fn1,  "```" & TmpControlSubName & "``` is event of the "  & TmpControlChildName & " control, part of the freeBasic framework MyFbFramework."
							End If
						End If
						
						Print #Fn1, "<h2>Syntax</h2>"
						Print #Fn1, "```fb"
						Print #Fn1, te->Parameters
						Print #Fn1, "```"
						Print #Fn1, ""
						Pos1 = InStr(te->Parameters, "(")
						If Pos1 > 0 Then
							SplitParameters te->Parameters, Pos1, Mid(te->Parameters, Pos1 + 1, Len(te->Parameters) - Pos1 - 1), te->FileName, te, te->StartLine, 0, ECLines, te->InCondition, te->Declaration, False
							Print #Fn1, "<h2>Parameters</h2>"
							Print #Fn1, "{|"
							Print #Fn1, "|'''Part'''||'''Type'''||'''Description'''"
							For k As Integer = 0 To te->Elements.Count - 1
								If Trim(te->Elements.Item(k)) = "" Then Continue For
								te1 = te->Elements.Object(k)
								Print #Fn1, "|-"
								Print #Fn1, "|<code>" & te->Elements.Item(k) & "</code>||" & GetTypeLink(te1->TypeName) & "||" & IIf(te1->Name = "Designer", "The designer of the object that received the signal. When an object is created without a designer, the designer will be empty. This can be checked with the command: <code>Designer.IsEmpty()</code>", IIf(te1->Name = "Sender", "The object which received the signal", te1->Comment))
							Next
							Print #Fn1, "|}"
						End If
						If StartsWith(LCase(te->TypeName), "function(") Then
							Print #Fn1, ""
							Print #Fn1, "<h2>Return Value</h2>"
							Print #Fn1, GetTypeLink(te->TypeName)
						End If
						Print #Fn1, ""
						Print #Fn1, "<h2>See also</h2>"
						Print #Fn1, "* [[" & Left(te->DisplayName, InStr(te->DisplayName, ".") - 1) & "]]"
						If TmpControlName <> "" AndAlso TmpControlName <> TmpControlChildName Then Print #Fn1, "[`" & TmpControlName & "`](" & TmpControlName & ".md)"
						CloseFile_(Fn1)
					End If
				Next
			Else
				Print #Fn, "(No events defined for this component)"
			End If
			Print #Fn, "</tbody>"
			Print #Fn, "</table>"
			If tbi->OwnerNamespace <> "" Then
				Print #Fn, "<h2>See also</h2>"
				Print #Fn, "* [[" & tbi->OwnerNamespace & "]]"
			End If
			CloseFile_(Fn)
		Next i
		For i = 0 To Globals.Enums.Count - 1
			tbi = Cast(TypeElement Ptr, Globals.Enums.Object(i))
			If tbi = 0 OrElse tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			Dim As Integer Fn = FreeFile_
			Open wikiFolder & Globals.Enums.Item(i) & ".mediawiki" For Output As #Fn
			Print #Fn, "<h2>" & Globals.Enums.Item(i) & " Enum</h2>"
			Print #Fn,  "`" & Globals.Enums.Item(i) & "` is a global enum within the MyFbFramework."
			Print #Fn, tbi->Comment
			If tbi->OwnerNamespace <> "" Then
				Print #Fn, "<h2>Definition</h2>"
				If Trim(tbi->OwnerNamespace) <> "" Then Print #Fn, "Namespace: [[" & tbi->OwnerNamespace & "]]"
			End If
			Print #Fn, "<h2>Fields</h2>"
			Print #Fn, "<table>"
			Print #Fn, "<tbody>"
			For j As Integer = 0 To tbi->Elements.Count - 1
				te = tbi->Elements.Object(j)
				If te = 0 Then Continue For
				Print #Fn, "<tr class=""property"">"
				Print #Fn, "<td>" & tbi->Elements.Item(j) & "</td>"
				Print #Fn, "<td>" & te->Value & "</td>"
				Print #Fn, "<td>" & te->Comment & "</td>"
				Print #Fn, "</tr>"
			Next
			Print #Fn, "</tbody>"
			Print #Fn, "</table>"
			If tbi->OwnerNamespace <> "" Then
				Print #Fn, "<h2>See also</h2>"
				Print #Fn, "* [[" & tbi->OwnerNamespace & "]]"
			End If
			CloseFile_(Fn)
		Next i
		For i = 0 To Globals.Namespaces.Count - 1
			tbi = Cast(TypeElement Ptr, Globals.Namespaces.Object(i))
			If tbi = 0 OrElse tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			If Not teList.Contains(tbi) Then
				teList.Add tbi
				Dim As Boolean bNamespaces, bTypes, bEnums, bDefines, bMacros, bMethods, bConstants, bVariables
				For ii As Integer = 0 To Globals.Namespaces.Count - 1
					tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
					If tbi1 = 0 OrElse tbi1->CtlLibrary <> MFFCtlLibrary Then Continue For
					If tbi1->Name <> tbi->Name Then Continue For
					For j As Integer = 0 To tbi1->Elements.Count - 1
						te = tbi1->Elements.Object(j)
						If te = 0 Then Continue For
						Select Case te->ElementType
						Case E_Namespace: bNamespaces = True
						Case E_Type, E_TypeCopy, E_Class, E_Union: bTypes = True
						Case E_Enum: bEnums = True
						Case E_Define: bDefines = True
						Case E_Macro: bMacros = True
						Case E_Function, E_Sub: bMethods = True
						Case E_Constant: bConstants = True
						Case E_CommonVariable, E_LocalVariable, E_ExternVariable, E_SharedVariable: bVariables = True
						End Select
					Next
				Next
				Dim As Integer Fn = FreeFile_
				Open wikiFolder & tbi->FullName & ".mediawiki" For Output As #Fn
				Print #Fn,  "`" & tbi->FullName & "` is a global namespaces within the MyFbFramework."
				Print #Fn, tbi->Comment
				Print #Fn, ""
				If bNamespaces Then
					Dim As WStringList Namespaces
					Print #Fn, "== Namespaces =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse te->ElementType <> E_Namespace Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							If Not Namespaces.Contains(te->Name) Then
								Namespaces.Add te->Name
								Print #Fn, "<tr class=""namespace"">"
								Print #Fn, "<td><a href=""" & te->FullName & """>" & te->Name & "</a></td>"
								Print #Fn, "<td>" & te->Comment & "</td>"
								Print #Fn, "</tr>"
							End If
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				If bTypes Then
					Print #Fn, "== Types =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse (te->ElementType <> E_Type AndAlso te->ElementType <> E_TypeCopy AndAlso te->ElementType <> E_Union AndAlso te->ElementType <> E_Class) Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							Print #Fn, "<tr class=""type"">"
							Print #Fn, "<td><a href=""" & te->Name & """>" & te->Name & "</a></td>"
							Print #Fn, "<td>" & te->Comment & "</td>"
							Print #Fn, "</tr>"
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				If bEnums Then
					Print #Fn, "== Enums =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse te->ElementType <> E_Enum Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							Print #Fn, "<tr class=""enum"">"
							Print #Fn, "<td><a href=""" & te->Name & """>" & te->Name & "</a></td>"
							Print #Fn, "<td>" & te->Comment & "</td>"
							Print #Fn, "</tr>"
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				If bDefines Then
					Print #Fn, "== Defines =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse (te->ElementType <> E_Define AndAlso te->ElementType <> E_Macro) Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							Print #Fn, "<tr class=""define"">"
							Print #Fn, "<td><a href=""" & te->FullName & """>" & te->Name & "</a></td>"
							Print #Fn, "<td>" & te->Comment & "</td>"
							Print #Fn, "</tr>"
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				If bMacros Then
					Print #Fn, "== Macros =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse (te->ElementType <> E_Define AndAlso te->ElementType <> E_Macro) Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							Print #Fn, "<tr class=""macro"">"
							Print #Fn, "<td><a href=""" & te->FullName & """>" & te->Name & "</a></td>"
							Print #Fn, "<td>" & te->Comment & "</td>"
							Print #Fn, "</tr>"
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				If bMethods Then
					Print #Fn, "== Methods =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse (te->ElementType <> ElementTypes.E_Function AndAlso te->ElementType <> ElementTypes.E_Sub) Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							If te->Declaration Then Continue For
							Print #Fn, "<tr class=""method"">"
							Print #Fn, "<td><a href=""" & te->FullName & """>" & te->Name & "</a></td>"
							Print #Fn, "<td>" & te->Comment & "</td>"
							Print #Fn, "</tr>"
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				If bConstants Then
					Print #Fn, "== Constants =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse te->ElementType <> ElementTypes.E_Constant Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							Print #Fn, "<tr class=""constant"">"
							Print #Fn, "<td><a href=""" & te->Name & """>" & te->Name & "</a></td>"
							Print #Fn, "<td>" & te->Comment & "</td>"
							Print #Fn, "</tr>"
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				If bVariables Then
					Print #Fn, "== Variables =="
					Print #Fn, "<table>"
					Print #Fn, "<tbody>"
					For ii As Integer = 0 To Globals.Namespaces.Count - 1
						tbi1 = Cast(TypeElement Ptr, Globals.Namespaces.Object(ii))
						If tbi1 = 0 OrElse tbi1->Name <> tbi->Name Then Continue For
						For j As Integer = 0 To tbi1->Elements.Count - 1
							te = tbi1->Elements.Object(j)
							If te = 0 OrElse (te->ElementType <> ElementTypes.E_CommonVariable AndAlso te->ElementType <> ElementTypes.E_LocalVariable AndAlso te->ElementType <> ElementTypes.E_ExternVariable AndAlso te->ElementType <> ElementTypes.E_SharedVariable) Then Continue For
							If te->CtlLibrary <> MFFCtlLibrary Then Continue For
							Print #Fn, "<tr class=""variable"">"
							Print #Fn, "<td><a href=""" & te->Name & """>" & te->Name & "</a></td>"
							Print #Fn, "<td>" & te->Comment & "</td>"
							Print #Fn, "</tr>"
						Next
					Next
					Print #Fn, "</tbody>"
					Print #Fn, "</table>"
					Print #Fn, ""
				End If
				CloseFile_(Fn)
			End If
		Next i
		For i = 0 To Globals.Functions.Count - 1
			tbi = Cast(TypeElement Ptr, Globals.Functions.Object(i))
			If tbi = 0 OrElse tbi->Declaration Then Continue For
			If tbi->ElementType <> ElementTypes.E_Define AndAlso tbi->ElementType <> ElementTypes.E_Macro AndAlso tbi->ElementType <> ElementTypes.E_Function AndAlso tbi->ElementType <> ElementTypes.E_Sub Then Continue For
			If tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			Dim As Integer Fn1 = FreeFile_
			Open wikiFolder & tbi->FullName & ".mediawiki" For Output As #Fn1
			Print #Fn1, "<h2>" & tbi->FullName & IIf(tbi->ElementType = ElementTypes.E_Function, " Function", IIf(tbi->ElementType = ElementTypes.E_Sub, " Method", IIf(tbi->ElementType = ElementTypes.E_Define, " Define", IIf(tbi->ElementType = ElementTypes.E_Macro, " Macro", "")))) & "</h2>"
			Dim As WString Ptr Lines()
			Split(tbi->Comment, Chr(13) & Chr(10), Lines())
			For iLine As Integer = 0 To UBound(Lines)
				If Trim(*Lines(iLine), Any !"\t ") <> "Parameters" AndAlso Trim(*Lines(iLine), Any !"\t ") <> "Return Value" AndAlso Trim(*Lines(iLine), Any !"\t ") <> "See also" Then
					Print #Fn1, LTrim(*Lines(iLine), Any !"\t ")
				End If
			Next
			'Print #Fn1, tbi->Comment
			If tbi->OwnerNamespace <> "" Then
				Print #Fn1, "<h2>Definition</h2>"
				Print #Fn1, "Namespace: [[" & tbi->OwnerNamespace & "]]"
			End If
			Print #Fn1, "`" & tbi->FullName & "` Is a global " & IIf(tbi->ElementType = ElementTypes.E_Function, "function", IIf(tbi->ElementType = ElementTypes.E_Sub, "sub", IIf(tbi->ElementType = ElementTypes.E_Define, "definition", IIf(tbi->ElementType = ElementTypes.E_Macro, "macro", "")))) & " within the MyFbFramework."
			Print #Fn1, "<h2>Syntax</h2>"
			Print #Fn1, ""
			Print #Fn1, "```fb"
			Print #Fn1, IIf(tbi->ElementType = ElementTypes.E_Function, "Function", IIf(tbi->ElementType = ElementTypes.E_Sub, "Sub", IIf(tbi->ElementType = ElementTypes.E_Define, "#define", IIf(tbi->ElementType = ElementTypes.E_Macro, "#macro", "")))) & " " & tbi->Parameters
			Print #Fn1, "```"
			Print #Fn1, ""
			Var Pos1 = InStr(tbi->Parameters, "(")
			If Pos1 > 0 Then
				SplitParameters tbi->Parameters, Pos1, Mid(tbi->Parameters, Pos1 + 1, Len(tbi->Parameters) - Pos1 - 1), tbi->FileName, tbi, tbi->StartLine, 0, ECLines, tbi->InCondition, tbi->Declaration, False
				Print #Fn1, "<h2>Parameters</h2>"
				Print #Fn1, "{|"
				Print #Fn1, "|'''Part'''||'''Type'''||'''Description'''"
				For k As Integer = 0 To tbi->Elements.Count - 1
					te1 = tbi->Elements.Object(k)
					If te1 = 0 Then Continue For
					Dim As UString Comment = IIf(te1->Value = "", "Required. ", "Optional. ")
					Dim As Boolean bFinded
					For kk As Integer = iLine To UBound(Lines)
						If LCase(Trim(*Lines(kk), Any !"\t ")) = LCase(tbi->Elements.Item(k)) Then
							bFinded = True
						ElseIf bFinded Then
							If Trim(*Lines(kk), Any !"\t ") = "Return Value" OrElse Trim(*Lines(kk), Any !"\t ") = "Remarks" OrElse Trim(*Lines(kk), Any !"\t ") = "Example" OrElse Trim(*Lines(kk), Any !"\t ") = "See also" OrElse (k < tbi->Elements.Count - 1 AndAlso LCase(Trim(*Lines(kk), Any !"\t ")) = LCase(tbi->Elements.Item(k + 1))) Then
								iLine = kk
								Exit For
							Else
								Comment = Comment & IIf(Comment = "", "", !"\r") & Trim(*Lines(kk), Any !"\t ")
							End If
						End If
					Next
					If Trim(tbi->Elements.Item(k)) = "" Then Continue For
					Print #Fn1, "|-"
					Print #Fn1, "|<code>" & tbi->Elements.Item(k) & "</code>||" & GetTypeLink(te1->TypeName) & "||" & te1->Comment & Comment
				Next
				Print #Fn1, "|}"
			End If
			If tbi->ElementType = ElementTypes.E_Function Then
				Print #Fn1, ""
				Print #Fn1, "<h2>Return Value</h2>"
				Print #Fn1, GetTypeLink(tbi->TypeName)
				Print #Fn1, ""
				Dim bFinded As Boolean
				For kk As Integer = iLine To UBound(Lines)
					If Trim(*Lines(kk), Any !"\t ") = "Return Value" Then
						bFinded = True
					ElseIf bFinded Then
						If Trim(*Lines(kk), Any !"\t ") = "Remarks" OrElse Trim(*Lines(kk), Any !"\t ") = "Example" OrElse Trim(*Lines(kk), Any !"\t ") = "See also" Then
							iLine = kk
							Exit For
						Else
							Print #Fn1, Trim(*Lines(kk), Any !"\t ")
						End If
					End If
				Next
			End If
			Dim As Boolean bSeeAlso, bExample
			For kk As Integer = iLine To UBound(Lines)
				If LTrim(*Lines(kk), Any !"\t ") = "Remarks" Then
					If bExample Then
						Print #Fn1, "```"
						bExample = False
					End If
					Print #Fn1, "<h2>" & LTrim(*Lines(kk), Any !"\t ") & "</h2>"
				ElseIf LTrim(*Lines(kk), Any !"\t ") = "Example" Then
					bExample = True
					Print #Fn1, "<h2>" & LTrim(*Lines(kk), Any !"\t ") & "</h2>"
					Print #Fn1, "```fb"
				ElseIf LTrim(*Lines(kk), Any !"\t ") = "See also" Then
					If bExample Then
						Print #Fn1, "```"
						bExample = False
					End If
					bSeeAlso = True
					Print #Fn1, "<h2>" & LTrim(*Lines(kk), Any !"\t ") & "</h2>"
				ElseIf bSeeAlso Then
					If Trim(*Lines(kk), Any !"\t ") = "" Then Continue For
					Print #Fn1, "* [[" & LTrim(*Lines(kk), Any !"\t ") & "]]"
				ElseIf bExample Then
					Print #Fn1, Lines(kk)
				Else
					Print #Fn1, LTrim(*Lines(kk), Any !"\t ")
				End If
			Next
			If tbi->OwnerNamespace <> "" AndAlso Not bSeeAlso Then
				Print #Fn1, "<h2>See also</h2>"
				Print #Fn1, "* [[" & te->OwnerNamespace & "]]"
			End If
			CloseFile_(Fn1)
			For kk As Integer = 0 To UBound(Lines)
				If Lines(kk) Then _Deallocate(*Lines(kk))
			Next
			Erase Lines
		Next i
		
		For i = 0 To Globals.Args.Count - 1
			tbi = Cast(TypeElement Ptr, Globals.Args.Object(i))
			If tbi = 0 OrElse tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			If tbi->Name <> "App" AndAlso tbi->Name <> "Clipboard" AndAlso tbi->Name <> "DebugWindowHandle" AndAlso tbi->Name <> "DefaultFont" Then Continue For
			Dim As Integer Fn = FreeFile_
			Open wikiFolder & tbi->Name & ".mediawiki" For Output As #Fn
			Print #Fn, "== Definition =="
			If Trim(tbi->OwnerNamespace) <> "" Then Print #Fn, "Namespace: " & tbi->OwnerNamespace
			Print #Fn,  "`" & tbi->Name & "` is a global variable in MyFbFramework."
			Print #Fn, ""
			Print #Fn, "'''" & tbi->Name & "''' - " & tbi->Comment
			Print #Fn, ""
			Print #Fn, "<pre>"
			Print #Fn, tbi->Parameters
			Print #Fn, "</pre>"
			Print #Fn, ""
			Print #Fn, "== Property Value =="
			Print #Fn, GetTypeLink(tbi->TypeName)
			CloseFile_(Fn)
		Next i
	#elseif 0
		''TODO Will be out of stack if working with all the *EX MFF controls together
		' Markdown STYLE
		'This is a component of the MyFbFramework, which is part of the freeBasic framework and belongs to the container control.
		
		'This is part of the MyFbFramework FreeBasic framework. It belongs to the container control.
		'This is part of the properties of the grid control. It belongs to the .
		
		'The Grid control is similar in functionality to the DataGridView in VB.Net but uses the syntax and conventions defined by the MyFbFramework.
		If Dir(wikiFolder) = "" Then MkDir wikiFolder
		Dim As String ControlParent, TmpControlName, TmpControlChildName, TmpControlSubName, StringToC, tmpDefinition
		Dim As String ControlTypArr(0 To 5) = {"Type", "Control", "Container Control", "Component", "Dialog", "Report Control"}
		Dim As Integer Posi
		Dim As Boolean bNotEmpty
		Dim As Dictionary ControlParentDict
		Dim As WString Ptr FileContentPtr, FileContentPtr1, FileContentEmpty
		Dim As FileEncodings FileEncoding = FileEncodings.Utf8
		Dim As NewLineTypes NewLineType, NewLineType1
		If Dir(ExePath & "/Controls/MyFbFramework/ControlParent.csv") <> "" Then
			ControlParentDict.LoadFromFile(ExePath & "/Controls/MyFbFramework/ControlParent.csv")
		Else
			ControlParentDict.Add "NULL", "NULL"
		End If
		For i = 0 To Comps.Count - 1
			tbi = Cast(TypeElement Ptr, Comps.Object(i))
			If tbi = 0 OrElse tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			If tbi->ControlType = 0 Then
				Posi = ControlParentDict.IndexOfKey(Comps.Item(i))
				If Posi <> -1 Then TmpControlName = ControlParentDict.Item(Posi)->Text Else TmpControlName= ""
				tmpDefinition = "`" & Comps.Item(i) & "` is a type or collection of the " & TmpControlName & " control, part of the freeBasic framework MyFbFramework."
			Else
				TmpControlName = Comps.Item(i)
				tmpDefinition = "```" & Comps.Item(i) & "``` is a " & ControlTypArr(tbi->ControlType) & " within the MyFbFramework."
				tmpDefinition &= "The " & TmpControlName & " control structure is highly analogous to the VB6, vb.net " & TmpControlName & " control, with similar components, properties, and behaviors but uses the syntax and conventions defined by the MyFbFramework."
			End If
			
			WAdd(FileContentPtr, Chr(13, 10) & "## " & Comps.Item(i))
			WAdd(FileContentPtr, Chr(13, 10) & "### Definition")
			If Trim(tbi->OwnerNamespace) <> "" Then WAdd(FileContentPtr, Chr(13, 10) & "Namespace: " & tbi->OwnerNamespace & " ")
			FPropertyItems.Clear
			TabWindow.FillProperties Comps.Item(i)
			FPropertyItems.Sort
			WAdd(FileContentPtr, Chr(13, 10))
			WAdd(FileContentPtr, Chr(13, 10) & "`" & Comps.Item(i) & "` - " & IIf(Trim(tbi->Comment) <> "", WStr(tbi->Comment), WStr(tmpDefinition)))
			WAdd(FileContentPtr, Chr(13, 10))
			bNotEmpty = False
			WAdd(FileContentPtr, Chr(13, 10) & "### Properties")
			WLet(FileContentPtr1, Chr(13, 10) & "|Name|Description|Syntax|")
			WAdd(FileContentPtr1, Chr(13, 10) & "| :---- | :---- | :---- |")
			For j As Integer = 0 To FPropertyItems.Count - 1
				te = FPropertyItems.Object(j)
				If te = 0 OrElse te->ElementType <> ElementTypes.E_Field AndAlso te->ElementType <> ElementTypes.E_Property Then Continue For
				Var Pos1 = InStr(te->DisplayName, "[")
				If Pos1 > 0 Then wikiTitle = Trim(Left(te->DisplayName, Pos1 - 1)) Else wikiTitle = te->DisplayName
				WAdd(FileContentPtr1, Chr(13, 10) & "|" & FPropertyItems.Item(j) & "|" & Trim(te->Comment, Any !"\r\n\t ") & "|`" & te->Parameters & "`|")
				bNotEmpty = True
			Next
			If bNotEmpty Then
				WAdd(FileContentPtr, Chr(13, 10) & *FileContentPtr1)
			Else
				WAdd(FileContentPtr, Chr(13, 10) & "(No properties defined)")
			End If
			
			WAdd(FileContentPtr, Chr(13, 10))
			bNotEmpty = False
			WAdd(FileContentPtr, Chr(13, 10) & "### Methods")
			WLet(FileContentPtr1, Chr(13, 10) & "|Name|Description|Syntax|")
			WAdd(FileContentPtr1, Chr(13, 10) & "| :---- | :---- | :---- |")
			For j As Integer = 0 To FPropertyItems.Count - 1
				te = FPropertyItems.Object(j)
				If te = 0 OrElse te->ElementType <> ElementTypes.E_Function AndAlso te->ElementType <> ElementTypes.E_Sub AndAlso te->ElementType <> ElementTypes.E_Define AndAlso te->ElementType <> ElementTypes.E_Macro Then Continue For
				Var Pos1 = InStr(te->DisplayName, "[")
				If Pos1 > 0 Then wikiTitle = Trim(Left(te->DisplayName, Pos1 - 1)) Else wikiTitle = te->DisplayName
				WAdd(FileContentPtr1, Chr(13, 10) & "|" & FPropertyItems.Item(j) & "|" & Trim(te->Comment, Any !"\r\n\t ") & "|`" & IIf(te->ElementType = ElementTypes.E_Function, "Declare Function", "Declare Sub") & " " & te->Parameters & "`|")
				bNotEmpty = True
			Next
			If bNotEmpty Then
				WAdd(FileContentPtr, Chr(13, 10) & *FileContentPtr1)
			Else
				WAdd(FileContentPtr, Chr(13, 10) & "(No methods defined)")
			End If
			bNotEmpty = False
			WAdd(FileContentPtr, Chr(13, 10) & "### Events")
			WLet(FileContentPtr1, Chr(13, 10) & "|Name|Description|Syntax|")
			WAdd(FileContentPtr1, Chr(13, 10) & "| :---- | :---- | :---- |")
			For j As Integer = 0 To FPropertyItems.Count - 1
				te = FPropertyItems.Object(j)
				If te = 0 OrElse te->ElementType <> ElementTypes.E_Event Then Continue For
				Var Pos1 = InStr(te->DisplayName, "[")
				If Pos1 > 0 Then wikiTitle = Trim(Left(te->DisplayName, Pos1 - 1)) Else wikiTitle = te->DisplayName
				WAdd(FileContentPtr1, Chr(13, 10) & "|" & FPropertyItems.Item(j) & "|" & Trim(te->Comment, Any !"\r\n\t ") & "|`" & te->Parameters & "`|")
				bNotEmpty = True
			Next
			If bNotEmpty Then
				WAdd(FileContentPtr, Chr(13, 10) & *FileContentPtr1)
			Else
				WAdd(FileContentPtr, Chr(13, 10) & "(No events defined)")
			End If
			'SaveToFile(wikiFolder & Comps.Item(i) & ".md", *FileContentPtr, FileEncoding, NewLineType)
			'If tbi->ControlType <> 0 Then
			'Debug.Print Comps.Item(i)
			AIContext.Add(Comps.Item(i), *FileContentPtr)
			'End If
			_Deallocate(FileContentPtr ): FileContentPtr = 0
		Next i
		WLet(FileContentPtr, "## " & "Globals Enums")
		For i = 0 To Globals.Enums.Count - 1
			tbi = Cast(TypeElement Ptr, Globals.Enums.Object(i))
			If tbi = 0 OrElse tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			WAdd(FileContentPtr, Chr(13, 10) & "### " & Globals.Enums.Item(i) & " Enum")
			WAdd(FileContentPtr, Chr(13, 10) &  "`" & Globals.Enums.Item(i) & "` is a global enum within the MyFbFramework.")
			WAdd(FileContentPtr, Chr(13, 10) & tbi->Comment)
			If tbi->OwnerNamespace <> "" Then
				WAdd(FileContentPtr, Chr(13, 10) & "#### Definition")
				If Trim(tbi->OwnerNamespace) <> "" Then WAdd(FileContentPtr, Chr(13, 10) & "Namespace: " & tbi->OwnerNamespace)
			End If
			WAdd(FileContentPtr, Chr(13, 10) & "#### Fields")
			WAdd(FileContentPtr, Chr(13, 10) & "|Name|Description|Syntax|")
			WAdd(FileContentPtr, Chr(13, 10) & "| :---- | :---- | :---- |")
			For j As Integer = 0 To tbi->Elements.Count - 1
				te = tbi->Elements.Object(j)
				If te = 0 Then Continue For
				WAdd(FileContentPtr, Chr(13, 10) & "|`" & tbi->Elements.Item(j) & "`|" & te->Value & "|`" & te->Comment & "`|")
			Next
		Next i
		'SaveToFile(wikiFolder & "Globals Enums.md", *FileContentPtr, FileEncoding, NewLineType)
		AIContext.Add("Globals Enums", *FileContentPtr)
		_Deallocate(FileContentPtr ): FileContentPtr = 0
		If FileContentPtr1 Then Deallocate(FileContentPtr1 ): FileContentPtr1 = 0
		WLet(FileContentPtr1, "## Globals Procedures")
		WAdd(FileContentPtr1, Chr(13, 10) & "|Name|Type|Description|Syntax|")
		WAdd(FileContentPtr1, Chr(13, 10) & "| :---- | :---- | :---- | :---- |")
		For i = 0 To Globals.Functions.Count - 1
			tbi = Cast(TypeElement Ptr, Globals.Functions.Object(i))
			If tbi = 0 OrElse tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
			If tbi->ElementType <> ElementTypes.E_Define AndAlso tbi->ElementType <> ElementTypes.E_Macro AndAlso tbi->ElementType <> ElementTypes.E_Function AndAlso tbi->ElementType <> ElementTypes.E_Sub Then Continue For
			If tbi->Declaration Then Continue For
			WAdd(FileContentPtr1, Chr(13, 10) & "|" & Replace(tbi->FullName, "My.Sys.Forms.", "") & "|" & IIf(tbi->ElementType = ElementTypes.E_Function, " Function", IIf(tbi->ElementType = ElementTypes.E_Sub, " Method", IIf(tbi->ElementType = ElementTypes.E_Define, " Define", IIf(tbi->ElementType = ElementTypes.E_Macro, " Macro", "")))) & "|" )
			WAdd(FileContentPtr1, "|`" & IIf(tbi->ElementType = ElementTypes.E_Function, "Function", IIf(tbi->ElementType = ElementTypes.E_Sub, "Sub", IIf(tbi->ElementType = ElementTypes.E_Define, "#define", IIf(tbi->ElementType = ElementTypes.E_Macro, "#macro", "")))) & " " & tbi->Parameters & "`|")
		Next i
		'SaveToFile(wikiFolder & "Globals Procedures.md", *FileContentPtr1, FileEncoding, NewLineType)
		AIContext.Add("Globals Procedures", *FileContentPtr1)
		_Deallocate(FileContentPtr1 ): FileContentPtr1 = 0
		'WLet(FileContentPtr1, "## Globals Args")
		'For i = 0 To Globals.Args.Count - 1
		'	tbi = Cast(TypeElement Ptr, Globals.Args.Object(i))
		'	If tbi->CtlLibrary <> MFFCtlLibrary Then Continue For
		'	WAdd(FileContentPtr1, Chr(13, 10) & "### " & tbi->Name)
		'	WAdd(FileContentPtr, Chr(13, 10) & "#### Definition")
		'	If Trim(tbi->OwnerNamespace) <> "" Then WAdd(FileContentPtr1, Chr(13, 10) & "Namespace:  " & tbi->OwnerNamespace)
		'	WAdd(FileContentPtr1, Chr(13, 10) &  "`" & tbi->Name & "` is a global variable in MyFbFramework.")
		'	WAdd(FileContentPtr1, Chr(13, 10) & "")
		'	WAdd(FileContentPtr1, Chr(13, 10) & "`" & tbi->Name & "` - " & tbi->Comment)
		'	WAdd(FileContentPtr1, Chr(13, 10) & "#### Syntax")
		'	WAdd(FileContentPtr1, Chr(13, 10) & "```FreeBasic")
		'	WAdd(FileContentPtr1, Chr(13, 10) & tbi->Parameters)
		'	WAdd(FileContentPtr1, Chr(13, 10) & "```")
		'	WAdd(FileContentPtr1, Chr(13, 10) & "")
		'	WAdd(FileContentPtr1, Chr(13, 10) & "#### Property Value")
		'	WAdd(FileContentPtr1, Chr(13, 10) & GetTypeLink(tbi->TypeName, True))
		'Next i
		'SaveToFile(wikiFolder & "Globals Args.md", *FileContentPtr1, FileEncoding, NewLineType)
		'Deallocate FileContentPtr1 : FileContentPtr1 = 0
	#endif
	
	
	For i = 0 To ControlLibraries.Count - 1
		CtlLibrary = ControlLibraries.Item(i)
		If CtlLibrary = 0 OrElse (ForLibrary <> 0 AndAlso CtlLibrary <> ForLibrary) Then Continue For
		'macOS, iOS: the handle of MyFbFramework is only a mark (it is in the program of the IDE, LoadToolBox)
		#ifndef __USE_APPLE__
			If CtlLibrary->Handle Then DyLibFree(CtlLibrary->Handle)
		#endif
	Next i
	Exit Sub
	ErrorHandler:
	MsgBox ErrDescription(Err) & " (" & Err & ") " & _
	"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
	"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
	"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
End Sub

Sub LoadInterfaceTheme
	iniInterfaceTheme.Load GetUserThemePath("Dark", True)
	darkBkColor = iniInterfaceTheme.ReadInteger("Colors", "DarkBackground", darkBkColor)
	darkHlBkColor = iniInterfaceTheme.ReadInteger("Colors", "DarkBackgroundHighlight", darkHlBkColor)
	darkTextColor = iniInterfaceTheme.ReadInteger("Colors", "Text", darkTextColor)
	#ifdef __USE_WINAPI__
		DeleteObject(hbrBkgnd)
		DeleteObject(hbrHlBkgnd)
		hbrBkgnd = CreateSolidBrush(darkBkColor)
		hbrHlBkgnd = CreateSolidBrush(darkHlBkColor)
	#endif
End Sub

Sub LoadTheme
	iniTheme.Load GetUserThemePath(*CurrentTheme)
	#ifdef __USE_GTK__
		NormalText.ForegroundOption = iniTheme.ReadInteger("Colors", "NormalTextForeground", clBlack)
		NormalText.BackgroundOption = iniTheme.ReadInteger("Colors", "NormalTextBackground", clWhite)
	#else
		NormalText.ForegroundOption = iniTheme.ReadInteger("Colors", "NormalTextForeground", IIf(g_darkModeEnabled, darkTextColor, clBlack))
		NormalText.BackgroundOption = iniTheme.ReadInteger("Colors", "NormalTextBackground", IIf(g_darkModeEnabled, darkBkColor, clWhite))
	#endif
	NormalText.FrameOption = iniTheme.ReadInteger("Colors", "NormalTextFrame", -1)
	NormalText.Bold = iniTheme.ReadInteger("FontStyles", "NormalTextBold", 0)
	NormalText.Italic = iniTheme.ReadInteger("FontStyles", "NormalTextItalic", 0)
	NormalText.Underline = iniTheme.ReadInteger("FontStyles", "NormalTextUnderline", 0)
	Bookmarks.ForegroundOption = iniTheme.ReadInteger("Colors", "BookmarksForeground", -1)
	Bookmarks.BackgroundOption = iniTheme.ReadInteger("Colors", "BookmarksBackground", -1)
	Bookmarks.FrameOption = iniTheme.ReadInteger("Colors", "BookmarksFrame", -1)
	Bookmarks.IndicatorOption = iniTheme.ReadInteger("Colors", "BookmarksIndicator", -1)
	Bookmarks.Bold = iniTheme.ReadInteger("FontStyles", "BookmarksBold", 0)
	Bookmarks.Italic = iniTheme.ReadInteger("FontStyles", "BookmarksItalic", 0)
	Bookmarks.Underline = iniTheme.ReadInteger("FontStyles", "BookmarksUnderline", 0)
	Breakpoints.ForegroundOption = iniTheme.ReadInteger("Colors", "BreakpointsForeground", -1)
	Breakpoints.BackgroundOption = iniTheme.ReadInteger("Colors", "BreakpointsBackground", -1)
	Breakpoints.FrameOption = iniTheme.ReadInteger("Colors", "BreakpointsFrame", -1)
	Breakpoints.IndicatorOption = iniTheme.ReadInteger("Colors", "BreakpointsIndicator", -1)
	Breakpoints.Bold = iniTheme.ReadInteger("FontStyles", "BreakpointsBold", 0)
	Breakpoints.Italic = iniTheme.ReadInteger("FontStyles", "BreakpointsItalic", 0)
	Breakpoints.Underline = iniTheme.ReadInteger("FontStyles", "BreakpointsUnderline", 0)
	Comments.ForegroundOption = iniTheme.ReadInteger("Colors", "CommentsForeground", -1)
	Comments.BackgroundOption = iniTheme.ReadInteger("Colors", "CommentsBackground", -1)
	Comments.FrameOption = iniTheme.ReadInteger("Colors", "CommentsFrame", -1)
	Comments.Bold = iniTheme.ReadInteger("FontStyles", "CommentsBold", 0)
	Comments.Italic = iniTheme.ReadInteger("FontStyles", "CommentsItalic", 0)
	Comments.Underline = iniTheme.ReadInteger("FontStyles", "CommentsUnderline", 0)
	CurrentBrackets.ForegroundOption = iniTheme.ReadInteger("Colors", "CurrentBracketsForeground", -1)
	CurrentBrackets.BackgroundOption = iniTheme.ReadInteger("Colors", "CurrentBracketsBackground", -1)
	CurrentBrackets.FrameOption = iniTheme.ReadInteger("Colors", "CurrentBracketsFrame", -1)
	CurrentBrackets.Bold = iniTheme.ReadInteger("FontStyles", "CurrentBracketsBold", 0)
	CurrentBrackets.Italic = iniTheme.ReadInteger("FontStyles", "CurrentBracketsItalic", 0)
	CurrentBrackets.Underline = iniTheme.ReadInteger("FontStyles", "CurrentBracketsUnderline", 0)
	CurrentLine.ForegroundOption = iniTheme.ReadInteger("Colors", "CurrentLineForeground", -1)
	CurrentLine.BackgroundOption = iniTheme.ReadInteger("Colors", "CurrentLineBackground", -1)
	CurrentLine.FrameOption = iniTheme.ReadInteger("Colors", "CurrentLineFrame", -1)
	CurrentWord.ForegroundOption = iniTheme.ReadInteger("Colors", "CurrentWordForeground", -1)
	CurrentWord.BackgroundOption = iniTheme.ReadInteger("Colors", "CurrentWordBackground", -1)
	CurrentWord.FrameOption = iniTheme.ReadInteger("Colors", "CurrentWordFrame", -1)
	CurrentWord.Bold = iniTheme.ReadInteger("FontStyles", "CurrentWordBold", 0)
	CurrentWord.Italic = iniTheme.ReadInteger("FontStyles", "CurrentWordItalic", 0)
	CurrentWord.Underline = iniTheme.ReadInteger("FontStyles", "CurrentWordUnderline", 0)
	ExecutionLine.ForegroundOption = iniTheme.ReadInteger("Colors", "ExecutionLineForeground", -1)
	ExecutionLine.BackgroundOption = iniTheme.ReadInteger("Colors", "ExecutionLineBackground", -1)
	ExecutionLine.FrameOption = iniTheme.ReadInteger("Colors", "ExecutionLineFrame", -1)
	ExecutionLine.IndicatorOption = iniTheme.ReadInteger("Colors", "ExecutionLineIndicator", -1)
	FoldLines.ForegroundOption = iniTheme.ReadInteger("Colors", "FoldLinesForeground", -1)
	Identifiers.ForegroundOption = iniTheme.ReadInteger("Colors", "IdentifiersForeground", NormalText.ForegroundOption)
	Identifiers.BackgroundOption = iniTheme.ReadInteger("Colors", "IdentifiersBackground", NormalText.BackgroundOption)
	Identifiers.FrameOption = iniTheme.ReadInteger("Colors", "IdentifiersFrame", NormalText.FrameOption)
	Identifiers.Bold = iniTheme.ReadInteger("FontStyles", "IdentifiersBold", 0)
	Identifiers.Italic = iniTheme.ReadInteger("FontStyles", "IdentifiersItalic", 0)
	Identifiers.Underline = iniTheme.ReadInteger("FontStyles", "IdentifiersUnderline", 0)
	IndicatorLines.ForegroundOption = iniTheme.ReadInteger("Colors", "IndicatorLinesForeground", -1)
	For k As Integer = 0 To UBound(Keywords)
		Keywords(k).ForegroundOption = iniTheme.ReadInteger("Colors", Replace(KeywordLists.Item(k), " ", "") & "Foreground", iniTheme.ReadInteger("Colors", "KeywordsForeground", -1))
		Keywords(k).BackgroundOption = iniTheme.ReadInteger("Colors", Replace(KeywordLists.Item(k), " ", "") & "Background", iniTheme.ReadInteger("Colors", "KeywordsBackground", -1))
		Keywords(k).FrameOption = iniTheme.ReadInteger("Colors", Replace(KeywordLists.Item(k), " ", "") & "Frame", iniTheme.ReadInteger("Colors", "KeywordsFrame", -1))
		Keywords(k).Bold = iniTheme.ReadInteger("FontStyles", Replace(KeywordLists.Item(k), " ", "") & "Bold", iniTheme.ReadInteger("Colors", "KeywordsBold", 0))
		Keywords(k).Italic = iniTheme.ReadInteger("FontStyles", Replace(KeywordLists.Item(k), " ", "") & "Italic", iniTheme.ReadInteger("Colors", "KeywordsItalic", 0))
		Keywords(k).Underline = iniTheme.ReadInteger("FontStyles", Replace(KeywordLists.Item(k), " ", "") & "Underline", iniTheme.ReadInteger("Colors", "KeywordsUnderline", 0))
	Next k
	LineNumbers.ForegroundOption = iniTheme.ReadInteger("Colors", "LineNumbersForeground", -1)
	LineNumbers.BackgroundOption = iniTheme.ReadInteger("Colors", "LineNumbersBackground", -1)
	LineNumbers.Bold = iniTheme.ReadInteger("FontStyles", "LineNumbersBold", 0)
	LineNumbers.Italic = iniTheme.ReadInteger("FontStyles", "LineNumbersItalic", 0)
	LineNumbers.Underline = iniTheme.ReadInteger("FontStyles", "LineNumbersUnderline", 0)
	Numbers.ForegroundOption = iniTheme.ReadInteger("Colors", "NumbersForeground", -1)
	Numbers.BackgroundOption = iniTheme.ReadInteger("Colors", "NumbersBackground", -1)
	Numbers.FrameOption = iniTheme.ReadInteger("Colors", "NumbersFrame", -1)
	Numbers.Bold = iniTheme.ReadInteger("FontStyles", "NumbersBold", 0)
	Numbers.Italic = iniTheme.ReadInteger("FontStyles", "NumbersItalic", 0)
	Numbers.Underline = iniTheme.ReadInteger("FontStyles", "NumbersUnderline", 0)
	RealNumbers.ForegroundOption = iniTheme.ReadInteger("Colors", "RealNumbersForeground", Numbers.ForegroundOption )
	RealNumbers.BackgroundOption = iniTheme.ReadInteger("Colors", "RealNumbersBackground", Numbers.ForegroundOption )
	RealNumbers.FrameOption = iniTheme.ReadInteger("Colors", "RealNumbersFrame", Numbers.ForegroundOption )
	RealNumbers.Bold = iniTheme.ReadInteger("FontStyles", "RealNumbersBold", Numbers.Bold)
	RealNumbers.Italic = iniTheme.ReadInteger("FontStyles", "RealNumbersItalic", Numbers.Italic)
	RealNumbers.Underline = iniTheme.ReadInteger("FontStyles", "RealNumbersUnderline", Numbers.Underline)
	Selection.ForegroundOption = iniTheme.ReadInteger("Colors", "SelectionForeground", -1)
	Selection.BackgroundOption = iniTheme.ReadInteger("Colors", "SelectionBackground", -1)
	Selection.FrameOption = iniTheme.ReadInteger("Colors", "SelectionFrame", -1)
	SpaceIdentifiers.ForegroundOption = iniTheme.ReadInteger("Colors", "SpaceIdentifiersForeground", -1)
	Strings.ForegroundOption = iniTheme.ReadInteger("Colors", "StringsForeground", -1)
	Strings.BackgroundOption = iniTheme.ReadInteger("Colors", "StringsBackground", -1)
	Strings.FrameOption = iniTheme.ReadInteger("Colors", "StringsFrame", -1)
	Strings.Bold = iniTheme.ReadInteger("FontStyles", "StringsBold", 0)
	Strings.Italic = iniTheme.ReadInteger("FontStyles", "StringsItalic", 0)
	Strings.Underline = iniTheme.ReadInteger("FontStyles", "StringsUnderline", 0)
	
	ColorOperators.ForegroundOption = iniTheme.ReadInteger("Colors", "OperatorsForeground", -1)
	ColorOperators.BackgroundOption = iniTheme.ReadInteger("Colors", "OperatorsBackground", -1)
	ColorOperators.FrameOption = iniTheme.ReadInteger("Colors", "ColorOperatorsFrame", -1)
	ColorOperators.Bold = iniTheme.ReadInteger("FontStyles", "OperatorsBold", 0)
	ColorOperators.Italic = iniTheme.ReadInteger("FontStyles", "OperatorsItalic", 0)
	ColorOperators.Underline = iniTheme.ReadInteger("FontStyles", "OperatorsUnderline", 0)
	
	ColorByRefParameters.ForegroundOption = iniTheme.ReadInteger("Colors", "ByRefParametersForeground", Identifiers.ForegroundOption)
	ColorByRefParameters.BackgroundOption = iniTheme.ReadInteger("Colors", "ByRefParametersBackground", Identifiers.BackgroundOption)
	ColorByRefParameters.FrameOption = iniTheme.ReadInteger("Colors", "ByRefParametersFrame", Identifiers.FrameOption)
	ColorByRefParameters.Bold = iniTheme.ReadInteger("FontStyles", "ByRefParametersBold", 0)
	ColorByRefParameters.Italic = iniTheme.ReadInteger("FontStyles", "ByRefParametersItalic", 0)
	ColorByRefParameters.Underline = iniTheme.ReadInteger("FontStyles", "ByRefParametersUnderline", 0)
	
	ColorByValParameters.ForegroundOption = iniTheme.ReadInteger("Colors", "ByValParametersForeground", Identifiers.ForegroundOption)
	ColorByValParameters.BackgroundOption = iniTheme.ReadInteger("Colors", "ByValParametersBackground", Identifiers.BackgroundOption)
	ColorByValParameters.FrameOption = iniTheme.ReadInteger("Colors", "ByValParametersFrame", Identifiers.FrameOption)
	ColorByValParameters.Bold = iniTheme.ReadInteger("FontStyles", "ByValParametersBold", 0)
	ColorByValParameters.Italic = iniTheme.ReadInteger("FontStyles", "ByValParametersItalic", 0)
	ColorByValParameters.Underline = iniTheme.ReadInteger("FontStyles", "ByValParametersUnderline", 0)
	
	ColorCommonVariables.ForegroundOption = iniTheme.ReadInteger("Colors", "CommonVariablesForeground", Identifiers.ForegroundOption)
	ColorCommonVariables.BackgroundOption = iniTheme.ReadInteger("Colors", "CommonVariablesBackground", Identifiers.BackgroundOption)
	ColorCommonVariables.FrameOption = iniTheme.ReadInteger("Colors", "CommonVariablesFrame", Identifiers.FrameOption)
	ColorCommonVariables.Bold = iniTheme.ReadInteger("FontStyles", "CommonVariablesBold", 0)
	ColorCommonVariables.Italic = iniTheme.ReadInteger("FontStyles", "CommonVariablesItalic", 0)
	ColorCommonVariables.Underline = iniTheme.ReadInteger("FontStyles", "CommonVariablesUnderline", 0)
	
	ColorComps.ForegroundOption = iniTheme.ReadInteger("Colors", "ComponentsForeground", Identifiers.ForegroundOption)
	ColorComps.BackgroundOption = iniTheme.ReadInteger("Colors", "ComponentsBackground", Identifiers.BackgroundOption)
	ColorComps.FrameOption = iniTheme.ReadInteger("Colors", "ComponentsFrame", Identifiers.FrameOption)
	ColorComps.Bold = iniTheme.ReadInteger("FontStyles", "ComponentsBold", 0)
	ColorComps.Italic = iniTheme.ReadInteger("FontStyles", "ComponentsItalic", 0)
	ColorComps.Underline = iniTheme.ReadInteger("FontStyles", "ComponentsUnderline", 0)
	
	ColorConstants.ForegroundOption = iniTheme.ReadInteger("Colors", "ConstantsForeground", Identifiers.ForegroundOption)
	ColorConstants.BackgroundOption = iniTheme.ReadInteger("Colors", "ConstantsBackground", Identifiers.BackgroundOption)
	ColorConstants.FrameOption = iniTheme.ReadInteger("Colors", "ConstantsFrame", Identifiers.FrameOption)
	ColorConstants.Bold = iniTheme.ReadInteger("FontStyles", "ConstantsBold", 0)
	ColorConstants.Italic = iniTheme.ReadInteger("FontStyles", "ConstantsItalic", 0)
	ColorConstants.Underline = iniTheme.ReadInteger("FontStyles", "ConstantsUnderline", 0)
	
	ColorDefines.ForegroundOption = iniTheme.ReadInteger("Colors", "DefinesForeground", Identifiers.ForegroundOption)
	ColorDefines.BackgroundOption = iniTheme.ReadInteger("Colors", "DefinesBackground", Identifiers.BackgroundOption)
	ColorDefines.FrameOption = iniTheme.ReadInteger("Colors", "DefinesFrame", Identifiers.FrameOption)
	ColorDefines.Bold = iniTheme.ReadInteger("FontStyles", "DefinesBold", 0)
	ColorDefines.Italic = iniTheme.ReadInteger("FontStyles", "DefinesItalic", 0)
	ColorDefines.Underline = iniTheme.ReadInteger("FontStyles", "DefinesUnderline", 0)
	
	ColorFields.ForegroundOption = iniTheme.ReadInteger("Colors", "FieldsForeground", Identifiers.ForegroundOption)
	ColorFields.BackgroundOption = iniTheme.ReadInteger("Colors", "FieldsBackground", Identifiers.BackgroundOption)
	ColorFields.FrameOption = iniTheme.ReadInteger("Colors", "FieldsFrame", Identifiers.FrameOption)
	ColorFields.Bold = iniTheme.ReadInteger("FontStyles", "FieldsBold", 0)
	ColorFields.Italic = iniTheme.ReadInteger("FontStyles", "FieldsItalic", 0)
	ColorFields.Underline = iniTheme.ReadInteger("FontStyles", "FieldsUnderline", 0)
	
	ColorGlobalFunctions.ForegroundOption = iniTheme.ReadInteger("Colors", "GlobalFunctionsForeground", Identifiers.ForegroundOption)
	ColorGlobalFunctions.BackgroundOption = iniTheme.ReadInteger("Colors", "GlobalFunctionsBackground", Identifiers.BackgroundOption)
	ColorGlobalFunctions.FrameOption = iniTheme.ReadInteger("Colors", "GlobalFunctionsFrame", Identifiers.FrameOption)
	ColorGlobalFunctions.Bold = iniTheme.ReadInteger("FontStyles", "GlobalFunctionsBold", 0)
	ColorGlobalFunctions.Italic = iniTheme.ReadInteger("FontStyles", "GlobalFunctionsItalic", 0)
	ColorGlobalFunctions.Underline = iniTheme.ReadInteger("FontStyles", "GlobalFunctionsUnderline", 0)
	
	ColorEnumMembers.ForegroundOption = iniTheme.ReadInteger("Colors", "EnumMembersForeground", Identifiers.ForegroundOption)
	ColorEnumMembers.BackgroundOption = iniTheme.ReadInteger("Colors", "EnumMembersBackground", Identifiers.BackgroundOption)
	ColorEnumMembers.FrameOption = iniTheme.ReadInteger("Colors", "EnumMembersFrame", Identifiers.FrameOption)
	ColorEnumMembers.Bold = iniTheme.ReadInteger("FontStyles", "EnumMembersBold", 0)
	ColorEnumMembers.Italic = iniTheme.ReadInteger("FontStyles", "EnumMembersItalic", 0)
	ColorEnumMembers.Underline = iniTheme.ReadInteger("FontStyles", "EnumMembersUnderline", 0)
	
	ColorGlobalEnums.ForegroundOption = iniTheme.ReadInteger("Colors", "GlobalEnumsForeground", Identifiers.ForegroundOption)
	ColorGlobalEnums.BackgroundOption = iniTheme.ReadInteger("Colors", "GlobalEnumsBackground", Identifiers.BackgroundOption)
	ColorGlobalEnums.FrameOption = iniTheme.ReadInteger("Colors", "GlobalEnumsFrame", Identifiers.FrameOption)
	ColorGlobalEnums.Bold = iniTheme.ReadInteger("FontStyles", "GlobalEnumsBold", 0)
	ColorGlobalEnums.Italic = iniTheme.ReadInteger("FontStyles", "GlobalEnumsItalic", 0)
	ColorGlobalEnums.Underline = iniTheme.ReadInteger("FontStyles", "GlobalEnumsUnderline", 0)
	
	ColorLineLabels.ForegroundOption = iniTheme.ReadInteger("Colors", "LineLabelsForeground", Identifiers.ForegroundOption)
	ColorLineLabels.BackgroundOption = iniTheme.ReadInteger("Colors", "LineLabelsBackground", Identifiers.BackgroundOption)
	ColorLineLabels.FrameOption = iniTheme.ReadInteger("Colors", "LineLabelsFrame", Identifiers.FrameOption)
	ColorLineLabels.Bold = iniTheme.ReadInteger("FontStyles", "LineLabelsBold", 0)
	ColorLineLabels.Italic = iniTheme.ReadInteger("FontStyles", "LineLabelsItalic", 0)
	ColorLineLabels.Underline = iniTheme.ReadInteger("FontStyles", "LineLabelsUnderline", 0)
	
	ColorLocalVariables.ForegroundOption = iniTheme.ReadInteger("Colors", "LocalVariablesForeground", Identifiers.ForegroundOption)
	ColorLocalVariables.BackgroundOption = iniTheme.ReadInteger("Colors", "LocalVariablesBackground", Identifiers.BackgroundOption)
	ColorLocalVariables.FrameOption = iniTheme.ReadInteger("Colors", "LocalVariablesFrame", Identifiers.FrameOption)
	ColorLocalVariables.Bold = iniTheme.ReadInteger("FontStyles", "LocalVariablesBold", 0)
	ColorLocalVariables.Italic = iniTheme.ReadInteger("FontStyles", "LocalVariablesItalic", 0)
	ColorLocalVariables.Underline = iniTheme.ReadInteger("FontStyles", "LocalVariablesUnderline", 0)
	
	ColorMacros.ForegroundOption = iniTheme.ReadInteger("Colors", "MacrosForeground", Identifiers.ForegroundOption)
	ColorMacros.BackgroundOption = iniTheme.ReadInteger("Colors", "MacrosBackground", Identifiers.BackgroundOption)
	ColorMacros.FrameOption = iniTheme.ReadInteger("Colors", "MacrosFrame", Identifiers.FrameOption)
	ColorMacros.Bold = iniTheme.ReadInteger("FontStyles", "MacrosBold", 0)
	ColorMacros.Italic = iniTheme.ReadInteger("FontStyles", "MacrosItalic", 0)
	ColorMacros.Underline = iniTheme.ReadInteger("FontStyles", "MacrosUnderline", 0)
	
	ColorGlobalNamespaces.ForegroundOption = iniTheme.ReadInteger("Colors", "GlobalNamespacesForeground", Identifiers.ForegroundOption)
	ColorGlobalNamespaces.BackgroundOption = iniTheme.ReadInteger("Colors", "GlobalNamespacesBackground", Identifiers.BackgroundOption)
	ColorGlobalNamespaces.FrameOption = iniTheme.ReadInteger("Colors", "GlobalNamespacesFrame", Identifiers.FrameOption)
	ColorGlobalNamespaces.Bold = iniTheme.ReadInteger("FontStyles", "GlobalNamespacesBold", 0)
	ColorGlobalNamespaces.Italic = iniTheme.ReadInteger("FontStyles", "GlobalNamespacesItalic", 0)
	ColorGlobalNamespaces.Underline = iniTheme.ReadInteger("FontStyles", "GlobalNamespacesUnderline", 0)
	
	ColorProperties.ForegroundOption = iniTheme.ReadInteger("Colors", "PropertiesForeground", Identifiers.ForegroundOption)
	ColorProperties.BackgroundOption = iniTheme.ReadInteger("Colors", "PropertiesBackground", Identifiers.BackgroundOption)
	ColorProperties.FrameOption = iniTheme.ReadInteger("Colors", "PropertiesFrame", Identifiers.FrameOption)
	ColorProperties.Bold = iniTheme.ReadInteger("FontStyles", "PropertiesBold", 0)
	ColorProperties.Italic = iniTheme.ReadInteger("FontStyles", "PropertiesItalic", 0)
	ColorProperties.Underline = iniTheme.ReadInteger("FontStyles", "PropertiesUnderline", 0)
	
	ColorSharedVariables.ForegroundOption = iniTheme.ReadInteger("Colors", "SharedVariablesForeground", Identifiers.ForegroundOption)
	ColorSharedVariables.BackgroundOption = iniTheme.ReadInteger("Colors", "SharedVariablesBackground", Identifiers.BackgroundOption)
	ColorSharedVariables.FrameOption = iniTheme.ReadInteger("Colors", "SharedVariablesFrame", Identifiers.FrameOption)
	ColorSharedVariables.Bold = iniTheme.ReadInteger("FontStyles", "SharedVariablesBold", 0)
	ColorSharedVariables.Italic = iniTheme.ReadInteger("FontStyles", "SharedVariablesItalic", 0)
	ColorSharedVariables.Underline = iniTheme.ReadInteger("FontStyles", "SharedVariablesUnderline", 0)
	
	ColorSubs.ForegroundOption = iniTheme.ReadInteger("Colors", "SubsForeground", Identifiers.ForegroundOption)
	ColorSubs.BackgroundOption = iniTheme.ReadInteger("Colors", "SubsBackground", Identifiers.BackgroundOption)
	ColorSubs.FrameOption = iniTheme.ReadInteger("Colors", "SubsFrame", Identifiers.FrameOption)
	ColorSubs.Bold = iniTheme.ReadInteger("FontStyles", "SubsBold", 0)
	ColorSubs.Italic = iniTheme.ReadInteger("FontStyles", "SubsItalic", 0)
	ColorSubs.Underline = iniTheme.ReadInteger("FontStyles", "SubsUnderline", 0)
	
	ColorGlobalTypes.ForegroundOption = iniTheme.ReadInteger("Colors", "GlobalTypesForeground", Identifiers.ForegroundOption)
	ColorGlobalTypes.BackgroundOption = iniTheme.ReadInteger("Colors", "GlobalTypesBackground", Identifiers.BackgroundOption)
	ColorGlobalTypes.FrameOption = iniTheme.ReadInteger("Colors", "GlobalTypesFrame", Identifiers.FrameOption)
	ColorGlobalTypes.Bold = iniTheme.ReadInteger("FontStyles", "GlobalTypesBold", 0)
	ColorGlobalTypes.Italic = iniTheme.ReadInteger("FontStyles", "GlobalTypesItalic", 0)
	ColorGlobalTypes.Underline = iniTheme.ReadInteger("FontStyles", "GlobalTypesUnderline", 0)
	
	SetAutoColors
End Sub

Sub UpdateAllTabWindows
	Dim As TabWindow Ptr tb
	#ifdef __USE_GTK__
		tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb <> 0 Then tb->txtCode.Update
	#else
		For jj As Integer = 0 To TabPanels.Count - 1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(jj))->tabCode
			For i As Integer = 0 To ptabCode->TabCount - 1
				tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
				If tb <> 0 Then tb->txtCode.PaintControl True
			Next
		Next
	#endif
End Sub

' AI agent names: the key is "model|provider", the lists show "DeepSeek-V3 · Silicon".
' The combos keep the key in ItemData (a WString Ptr).
Function AIAgentShortName(ByRef Key As WString) As UString
	Dim As Integer p = InStrRev(Key, "|")
	If p = 0 Then Return Key
	Dim As UString ModelPart = Trim(Left(Key, p - 1)), ProviderPart = Trim(Mid(Key, p + 1))
	Dim As UString ShortModel = Mid(ModelPart, InStrRev(ModelPart, "/") + 1)
	If ShortModel = "" Then ShortModel = ModelPart
	If ShortModel = "" Then Return Key
	If ProviderPart = "" Then Return ShortModel
	Return ShortModel & " " & WChr(183) & " " & ProviderPart
End Function

Function AIMaskAPIKey(ByRef APIKey As WString) As UString
	If Len(APIKey) <= 12 OrElse InStr(APIKey, "XXX") > 0 Then Return APIKey
	Return Left(APIKey, 6) & WChr(8230) & Right(APIKey, 4)
End Function

Function AIComboKey(ByRef Cbo As ComboBoxEdit, Index As Integer) As UString
	If Index < 0 OrElse Index >= Cbo.ItemCount Then Return ""
	Dim As WString Ptr p = Cbo.ItemData(Index)
	If p Then Return *p
	Return Cbo.Item(Index)
End Function

Function AIComboIndexOf(ByRef Cbo As ComboBoxEdit, ByRef Key As WString) As Integer
	Dim As WString Ptr p
	For i As Integer = 0 To Cbo.ItemCount - 1
		p = Cbo.ItemData(i)
		If p <> 0 AndAlso *p = Key Then Return i
	Next
	Return -1
End Function

Sub AIComboInsert(ByRef Cbo As ComboBoxEdit, Index As Integer, ByRef Key As WString)
	Dim As UString DisplayName = AIAgentShortName(Key)
	If Cbo.IndexOf(DisplayName) > -1 Then
		Dim As Integer p = InStrRev(Key, "|")
		If p > 0 Then DisplayName = Left(Key, p - 1) & " " & WChr(183) & " " & Mid(Key, p + 1) Else DisplayName = Key
		If Cbo.IndexOf(DisplayName) > -1 Then DisplayName = Key
	End If
	Dim As WString Ptr pKey
	WLet(pKey, Key)
	If Index < 0 OrElse Index >= Cbo.ItemCount Then
		Cbo.AddItem DisplayName
		Index = Cbo.ItemCount - 1
	Else
		Cbo.InsertItem Index, DisplayName
	End If
	Cbo.ItemData(Index) = pKey
End Sub

Sub AIComboAdd(ByRef Cbo As ComboBoxEdit, ByRef Key As WString)
	AIComboInsert Cbo, -1, Key
End Sub

Sub AIComboRemove(ByRef Cbo As ComboBoxEdit, Index As Integer)
	If Index < 0 OrElse Index >= Cbo.ItemCount Then Exit Sub
	Dim As WString Ptr p = Cbo.ItemData(Index)
	Cbo.RemoveItem Index
	If p Then WDeAllocate(p)
End Sub

Sub AIComboSet(ByRef Cbo As ComboBoxEdit, Index As Integer, ByRef Key As WString)
	If Index < 0 OrElse Index >= Cbo.ItemCount Then Exit Sub
	Dim As Integer CurrentIndex = Cbo.ItemIndex
	Dim As UString NewKey = Key
	AIComboRemove Cbo, Index
	AIComboInsert Cbo, Index, NewKey
	If CurrentIndex = Index Then Cbo.ItemIndex = Index
End Sub

Sub AIComboClear(ByRef Cbo As ComboBoxEdit)
	Dim As WString Ptr p
	For i As Integer = 0 To Cbo.ItemCount - 1
		p = Cbo.ItemData(i)
		If p Then WDeAllocate(p)
	Next
	Cbo.Clear
End Sub

Sub LoadSettings
	Dim As UString Temp
	Dim As ToolType Ptr Tool
	Dim As ModelInfo Ptr Info
	Dim i As Integer = 0
	WLet(DefaultAIAgent, iniSettings.ReadString("AIAgents", "DefaultAIAgent", "deepseek/deepseek-chat-v3-0324:free|OpenRouter"))
	AILoadClaudeSettings
	WLet(CurrentAIAgent, *DefaultAIAgent)
	cboAIAgentModels.AddItem ML("(not selected)")
	cboBuildConfiguration.AddItem ML("No options")
	Do Until iniSettings.KeyExists("AIAgents", "Version_" & WStr(i)) + iniSettings.KeyExists("Compilers", "Version_" & WStr(i)) + iniSettings.KeyExists("MakeTools", "Version_" & WStr(i)) + _
		iniSettings.KeyExists("Debuggers", "Version_" & WStr(i)) + iniSettings.KeyExists("Terminals", "Version_" & WStr(i)) + iniSettings.KeyExists("BuildConfigurations", "Name_" & WStr(i)) + _
		iniSettings.KeyExists("Helps", "Version_" & WStr(i)) + iniSettings.KeyExists("OtherEditors", "Version_" & WStr(i)) + _
		iniSettings.KeyExists("IncludePaths", "Path_" & WStr(i)) + iniSettings.KeyExists("LibraryPaths", "Path_" & WStr(i)) = -10
		Temp = iniSettings.ReadString("Compilers", "Version_" & WStr(i), "")
		If Temp <> "" Then
			Tool = _New(ToolType)
			Tool->Name = Temp
			Tool->Path = iniSettings.ReadString("Compilers", "Path_" & WStr(i), "")
			Tool->Parameters = iniSettings.ReadString("Compilers", "Command_" & WStr(i), "")
			Compilers.Add Temp, Tool->Path, Tool
		End If
		Temp = iniSettings.ReadString("AIAgents", "Version_" & WStr(i), "")
		If i = 0 AndAlso Temp = "" Then Temp = "deepseek/deepseek-chat-v3-0324:free|OpenRouter"
		If Temp <> "" Then
			Info = _New(ModelInfo)
			Info->Name = Temp
			Info->ModelName = iniSettings.ReadString("AIAgents", "ModelName_" & WStr(i), "deepseek/deepseek-chat-v3-0324:free")
			Info->Provider = iniSettings.ReadString("AIAgents", "Provider_" & WStr(i), "OpenRouter")
			Info->Port = iniSettings.ReadInteger("AIAgents", "Port_" & WStr(i), 443)
			Info->Host = iniSettings.ReadString("AIAgents", "Host_" & WStr(i), "openrouter.ai")
			Info->Address = iniSettings.ReadString("AIAgents", "Address_" & WStr(i), "api/v1/chat/completions")
			Info->APIKey = iniSettings.ReadString("AIAgents", "APIKey_" & WStr(i), "sk-or-v1-XXXXXX")
			Info->Response_Format = iniSettings.ReadString("AIAgents", "Response_Format_" & WStr(i), "")
			Info->Temperature = iniSettings.ReadFloat("AIAgents", "Temperature_" & WStr(i), 0.6)
			Info->Top_P = iniSettings.ReadFloat("AIAgents", "Top_P_" & WStr(i), 0)
			Info->Stream = iniSettings.ReadBool("AIAgents", "Stream_" & WStr(i), True)
			Info->ContentSize = iniSettings.ReadInteger("AIAgents", "ContentSize_" & WStr(i), 100) * 1024
			AIComboAdd cboAIAgentModels, Temp
			AIAgents.Add Temp, Info->Host, Info
			If *CurrentAIAgent = Temp Then
				AIAgentModelName = Info->ModelName
				AIAgentProvider = Info->Provider
				AIAgentHost = Info->Host
				AIAgentPort = Info->Port
				AIAgentAddress  = Info->Address
				AIAgentAPIKey = Info->APIKey
				AIAgentTemperature = Info->Temperature
				AIAgentStream  = Info->Stream
				AIAgentContentSize  = Info->ContentSize
				'cboAIAgentModels.Text = Temp
				cboAIAgentModels.ItemIndex = Max(0, AIComboIndexOf(cboAIAgentModels, Temp))
				AIPostDataFirstTime= True
				AIIncludeFileNameList.Clear
			End If
		End If
		Temp = iniSettings.ReadString("MakeTools", "Version_" & WStr(i), "")
		If Temp <> "" Then
			Tool = _New(ToolType)
			Tool->Name = Temp
			Tool->Path = iniSettings.ReadString("MakeTools", "Path_" & WStr(i), "")
			Tool->Parameters = iniSettings.ReadString("MakeTools", "Command_" & WStr(i), "")
			MakeTools.Add Temp, Tool->Path, Tool
		End If
		Temp = iniSettings.ReadString("Debuggers", "Version_" & WStr(i), "")
		If Temp <> "" Then
			Tool = _New(ToolType)
			Tool->Name = Temp
			Tool->Path = iniSettings.ReadString("Debuggers", "Path_" & WStr(i), "")
			Tool->Parameters = iniSettings.ReadString("Debuggers", "Command_" & WStr(i), "")
			Debuggers.Add Temp, Tool->Path, Tool
		End If
		Temp = iniSettings.ReadString("Terminals", "Version_" & WStr(i), "")
		If Temp <> "" Then
			Tool = _New(ToolType)
			Tool->Name = Temp
			Tool->Path = iniSettings.ReadString("Terminals", "Path_" & WStr(i), "")
			Tool->Parameters = iniSettings.ReadString("Terminals", "Command_" & WStr(i), "")
			Terminals.Add Temp, Tool->Path, Tool
		End If
		Temp = iniSettings.ReadString("OtherEditors", "Version_" & WStr(i), "")
		If Temp <> "" Then
			Tool = _New(ToolType)
			Tool->Name = Temp
			Tool->Path = iniSettings.ReadString("OtherEditors", "Path_" & WStr(i), "")
			Tool->Parameters = iniSettings.ReadString("OtherEditors", "Command_" & WStr(i), "")
			Tool->Extensions = iniSettings.ReadString("OtherEditors", "Extensions_" & WStr(i), "")
			OtherEditors.Add Temp, Tool->Path, Tool
		End If
		
		Temp = iniSettings.ReadString("Helps", "Version_" & WStr(i), "")
		If Temp <> "" Then Helps.Add Temp, iniSettings.ReadString("Helps", "Path_" & WStr(i), "")
		Temp = iniSettings.ReadString("BuildConfigurations", "Name_" & WStr(i), "")
		If Temp <> "" Then BuildConfigurations.Add Temp, iniSettings.ReadString("BuildConfigurations", "Switches_" & WStr(i), ""): cboBuildConfiguration.AddItem Temp
		Temp = iniSettings.ReadString("IncludePaths", "Path_" & WStr(i), "")
		If Temp <> "" Then IncludePaths.Add Temp
		Temp = iniSettings.ReadString("LibraryPaths", "Path_" & WStr(i), "")
		If Temp <> "" Then LibraryPaths.Add Temp
		i += 1
	Loop
	
	WLet(DefaultCompiler32, iniSettings.ReadString("Compilers", "DefaultCompiler32", ""))
	WLet(CurrentCompiler32, *DefaultCompiler32)
	WLet(DefaultCompiler64, iniSettings.ReadString("Compilers", "DefaultCompiler64", ""))
	WLet(CurrentCompiler64, *DefaultCompiler64)
	WLet(Compiler32Path, Compilers.Get(*CurrentCompiler32, "fbc"))
	WLet(Compiler64Path, Compilers.Get(*CurrentCompiler64, "fbc"))
	WLet(DefaultMakeTool, iniSettings.ReadString("MakeTools", "DefaultMakeTool", "make"))
	WLet(CurrentMakeTool1, *DefaultMakeTool)
	WLet(MakeToolPath1, MakeTools.Get(*CurrentMakeTool1, "make"))
	WLet(CurrentMakeTool2, *DefaultMakeTool)
	WLet(MakeToolPath2, MakeTools.Get(*CurrentMakeTool2, "make"))
	'The default debuggers: Integrated IDE Debugger, for the 32-bit programs in the 64-bit IDE and for the 64-bit programs
	'in the 32-bit IDE Integrated GDB Debugger
	'(macOS: Integrated LLDB Debugger)
	#ifdef __FB_64BIT__
		#if defined(__FB_DARWIN__) OrElse defined(__USE_COCOA__)
			WLet(DefaultDebugger32, iniSettings.ReadString("Debuggers", "DefaultDebugger32", "Integrated LLDB Debugger"))
		#else
			WLet(DefaultDebugger32, iniSettings.ReadString("Debuggers", "DefaultDebugger32", "Integrated GDB Debugger"))
		#endif
	#else
		WLet(DefaultDebugger32, iniSettings.ReadString("Debuggers", "DefaultDebugger32", "Integrated IDE Debugger"))
	#endif
	DefaultDebuggerType32 = DebuggerTypeFromName(*DefaultDebugger32)
	WLet(CurrentDebugger32, *DefaultDebugger32)
	CurrentDebuggerType32 = DefaultDebuggerType32
	WLet(Debugger32Path, Debuggers.Get(*CurrentDebugger32, ""))
	WLet(GDBDebugger32, iniSettings.ReadString("Debuggers", "GDBDebugger32", ""))
	WLet(GDBDebugger32Path, Debuggers.Get(*GDBDebugger32, ""))
	#ifdef __FB_64BIT__
		WLet(DefaultDebugger64, iniSettings.ReadString("Debuggers", "DefaultDebugger64", "Integrated IDE Debugger"))
	#else
		WLet(DefaultDebugger64, iniSettings.ReadString("Debuggers", "DefaultDebugger64", "Integrated GDB Debugger"))
	#endif
	DefaultDebuggerType64 = DebuggerTypeFromName(*DefaultDebugger64)
	WLet(CurrentDebugger64, *DefaultDebugger64)
	CurrentDebuggerType64 = DefaultDebuggerType64
	WLet(Debugger64Path, Debuggers.Get(*CurrentDebugger64, ""))
	WLet(GDBDebugger64, iniSettings.ReadString("Debuggers", "GDBDebugger64", ""))
	WLet(GDBDebugger64Path, Debuggers.Get(*GDBDebugger64, ""))
	WLet(LLDBDebugger32, iniSettings.ReadString("Debuggers", "LLDBDebugger32", ""))
	WLet(LLDBDebugger32Path, Debuggers.Get(*LLDBDebugger32, ""))
	WLet(LLDBDebugger64, iniSettings.ReadString("Debuggers", "LLDBDebugger64", ""))
	WLet(LLDBDebugger64Path, Debuggers.Get(*LLDBDebugger64, ""))
	GDBInterface = DebuggerInterfaceFromName(iniSettings.ReadString("Debuggers", "GDBInterface", "CLI"))
	LLDBInterface = DebuggerInterfaceFromName(iniSettings.ReadString("Debuggers", "LLDBInterface", "CLI"))
	WLet(DefaultTerminal, iniSettings.ReadString("Terminals", "DefaultTerminal", ""))
	WLet(CurrentTerminal, *DefaultTerminal)
	WLet(TerminalPath, Terminals.Get(*CurrentTerminal, ""))
	WLet(DefaultHelp, iniSettings.ReadString("Helps", "DefaultHelp", ""))
	WLet(HelpPath, Helps.Get(*DefaultHelp, ""))
	WLet(DefaultBuildConfiguration, iniSettings.ReadString("BuildConfigurations", "DefaultBuildConfiguration", ""))
	cboBuildConfiguration.ItemIndex = Max(0, cboBuildConfiguration.IndexOf(*DefaultBuildConfiguration))
	UseMakeOnStartWithCompile = iniSettings.ReadBool("Options", "UseMakeOnStartWithCompile", False)
	CreateNonStaticEventHandlers = iniSettings.ReadBool("Options", "CreateNonStaticEventHandlers", True)
	PlaceStaticEventHandlersAfterTheConstructor = iniSettings.ReadBool("Options", "PlaceStaticEventHandlersAfterTheConstructor", True)
	CreateStaticEventHandlersWithAnUnderscoreAtTheBeginning = iniSettings.ReadBool("Options", "CreateStaticEventHandlersWithAnUnderscoreAtTheBeginning", False)
	CreateEventHandlersWithoutStaticEventHandlerIfEventAllowsIt = iniSettings.ReadBool("Options", "CreateEventHandlersWithoutStaticEventHandlerIfEventAllowsIt", True)
	CreateFormTypesWithoutTypeWord = iniSettings.ReadBool("Options", "CreateFormTypesWithoutTypeWord", False)
	OpenCommandPromptInMainFileFolder = iniSettings.ReadBool("Options", "OpenCommandPromptInMainFileFolder", True)
	WLet(CommandPromptFolder, iniSettings.ReadString("Options", "CommandPromptFolder", "%USERDOCUMENTS%/Visual FB Editor Projects"))
	LimitDebug = iniSettings.ReadBool("Options", "LimitDebug", False)
	DisplayWarningsInDebug = iniSettings.ReadBool("Options", "DisplayWarningsInDebug", False)
	StopAtFirstLine = iniSettings.ReadBool("Options", "StopAtFirstLine", False)
	ApplyCodeChangesAutomatically = iniSettings.ReadBool("Options", "ApplyCodeChangesAutomatically", True)
	CloseTabsOpenedByDebugger = iniSettings.ReadBool("Options", "CloseTabsOpenedByDebugger", False)
	TurnOnEnvironmentVariables = iniSettings.ReadBool("Options", "TurnOnEnvironmentVariables", True)
	WLet(EnvironmentVariables, iniSettings.ReadString("Options", "EnvironmentVariables"))
	Dim As UString LoadedProjectsPath = iniSettings.ReadString("Options", "ProjectsPath", "%USERDOCUMENTS%/Visual FB Editor Projects")
	#if defined(__USE_GTK__) OrElse defined(__USE_APPLE__) OrElse defined(__USE_WINAPI__)
		'./Projects of the old settings: it would be in the folder of the IDE (on macOS in its bundle)
		If LoadedProjectsPath = "./Projects" Then LoadedProjectsPath = "%USERDOCUMENTS%/Visual FB Editor Projects"
	#endif
	WLet(ProjectsPath, LoadedProjectsPath)
	#if defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
		'Android, macOS, iOS: the folder of the projects in the documents is made at the first start (New Project saves
		'the new projects in it)
		If StartsWith(*ProjectsPath, "%USERDOCUMENTS%") Then EnsureFolderExists GetFullPath(*ProjectsPath)
	#endif
	GridSize =iniSettings.ReadInteger("Options", "GridSize", 10)
	ShowAlignmentGrid = iniSettings.ReadBool("Options", "ShowAlignmentGrid", True)
	SnapToGridOption = iniSettings.ReadBool("Options", "SnapToGrid", True)
	AutoIncrement = iniSettings.ReadBool("Options", "AutoIncrement", True)
	AutoCreateRC = iniSettings.ReadBool("Options", "AutoCreateRC", True)
	AutoSaveSession = iniSettings.ReadBool("Options", "AutoSaveSession", False)
	AutoSaveBeforeCompiling = iniSettings.ReadInteger("Options", "AutoSaveBeforeCompiling", 1)
	AutoCreateBakFiles = iniSettings.ReadBool("Options", "AutoCreateBakFiles", False)
	AddRelativePathsToRecent = iniSettings.ReadBool("Options", "AddRelativePathsToRecent", True)
	WhenVisualFBEditorStarts = iniSettings.ReadInteger("Options", "WhenVisualFBEditorStarts", 2)
	WLet(DefaultProjectFile, iniSettings.ReadString("Options", "DefaultProjectFile", "Files/Form.frm"))
	DefaultFileFormat = iniSettings.ReadInteger("Options", "DefaultFileFormat", FileEncodings.Utf8BOM)
	#ifdef __FB_WIN32__
		DefaultNewLineFormat = iniSettings.ReadInteger("Options", "DefaultNewLineFormat", NewLineTypes.WindowsCRLF)
	#elseif defined(__FB_DARWIN__)
		DefaultNewLineFormat = iniSettings.ReadInteger("Options", "DefaultNewLineFormat", NewLineTypes.MacOSCR)
	#else
		DefaultNewLineFormat = iniSettings.ReadInteger("Options", "DefaultNewLineFormat", NewLineTypes.LinuxLF)
	#endif
	LastOpenedFileType = iniSettings.ReadInteger("Options", "LastOpenedFileType", 0)
	AutoComplete = iniSettings.ReadBool("Options", "AutoComplete", True)
	#ifdef __USE_GTK__
		AutoSuggestions = iniSettings.ReadBool("Options", "AutoSuggestions", False)
	#else
		AutoSuggestions = iniSettings.ReadBool("Options", "AutoSuggestions", True)
	#endif
	AutoIndentation = iniSettings.ReadBool("Options", "AutoIndentation", True)
	ShowSpaces = iniSettings.ReadBool("Options", "ShowSpaces", True)
	ShowKeywordsToolTip = iniSettings.ReadBool("Options", "ShowKeywordsTooltip", True)
	ShowTooltipsAtTheTop = iniSettings.ReadBool("Options", "ShowTooltipsAtTheTop", False)
	GlobalSettings.ShowSymbolsTooltipsOnMouseHover = iniSettings.ReadBool("Options", "ShowSymbolsTooltipsOnMouseHover", True)
	GlobalSettings.ShowClassesExplorerOnOpenWindow = iniSettings.ReadBool("Options", "ShowClassesExplorerOnOpenWindow", True)
	ShowHorizontalSeparatorLines = iniSettings.ReadBool("Options", "ShowHorizontalSeparatorLines", True)
	ShowHolidayFrame = iniSettings.ReadBool("Options", "ShowHolidayFrame", True)
	WLet(HolidayFrameImage, iniSettings.ReadString("Options", "HolidayFrameImage", ""))
	HolidayFrameOpacity = Max(1, Min(100, iniSettings.ReadInteger("Options", "HolidayFrameOpacity", 100)))
	UseDirect2D = iniSettings.ReadBool("Options", "UseDirect2D", True)
	HighlightBrackets = iniSettings.ReadBool("Options", "HighlightBrackets", True)
	HighlightCurrentLine = iniSettings.ReadBool("Options", "HighlightCurrentLine", True)
	HighlightCurrentWord = iniSettings.ReadBool("Options", "HighlightCurrentWord", True)
	TabAsSpaces = iniSettings.ReadBool("Options", "TabAsSpaces", True)
	ChoosedTabStyle = iniSettings.ReadInteger("Options", "ChoosedTabStyle", 1)
	CodeEditorHoverTime = iniSettings.ReadInteger("Options", "CodeEditorHoverTime", 0)
	TabWidth = iniSettings.ReadInteger("Options", "TabWidth", 4)
	AutoSaveCharMax = iniSettings.ReadInteger("Options", "AutoSaveCharMax", 100)
	HistoryLimit = iniSettings.ReadInteger("Options", "HistoryLimit", 20)
	IntellisenseLimit = iniSettings.ReadInteger("Options", "IntellisenseLimit", 100)
	HistoryCodeDays = iniSettings.ReadInteger("Options", "HistoryCodeDays", 100)
	HistoryCodeCleanDay = iniSettings.ReadInteger("Options", "HistoryCodeCleanDay", Int(Now))
	If HistoryCodeCleanDay <> Int(Now) Then HistoryCodeClean()
	SyntaxHighlightingIdentifiers = iniSettings.ReadBool("Options", "SyntaxHighlightingIdentifiers", True)
	ChangeIdentifiersCase = iniSettings.ReadBool("Options", "ChangeIdentifiersCase", True)
	ChangeKeyWordsCase = iniSettings.ReadBool("Options", "ChangeKeyWordsCase", True)
	ChangeEndingType = iniSettings.ReadBool("Options", "ChangeEndingType", True)
	ChoosedIdentifiersCase = iniSettings.ReadInteger("Options", "ChoosedIdentifiersCase", 0)
	ChoosedKeyWordsCase = iniSettings.ReadInteger("Options", "ChoosedKeyWordsCase", 0)
	ChoosedConstructions = iniSettings.ReadInteger("Options", "ChoosedConstructions", 0)
	AddSpacesToOperators = iniSettings.ReadBool("Options", "AddSpacesToOperators", True)
	WLet(CurrentInterfaceTheme, iniSettings.ReadString("Options", "CurrentInterfaceTheme", "Dark"))
	WLet(CurrentTheme, iniSettings.ReadString("Options", "CurrentTheme", "Default Theme"))
	WLet(EditorFontName, iniSettings.ReadString("Options", "EditorFontName", "Courier New"))
	EditorFontSize = iniSettings.ReadInteger("Options", "EditorFontSize", 10)
	#ifdef __USE_GTK__
		WLet(InterfaceFontName, iniSettings.ReadString("Options", "InterfaceFontName", "Ubuntu"))
		InterfaceFontSize = iniSettings.ReadInteger("Options", "InterfaceFontSize", 11)
	#else
		WLet(InterfaceFontName, iniSettings.ReadString("Options", "InterfaceFontName", "Tahoma"))
		InterfaceFontSize = iniSettings.ReadInteger("Options", "InterfaceFontSize", 8)
	#endif
	DisplayMenuIcons = iniSettings.ReadBool("Options", "DisplayMenuIcons", True)
	ShowMainToolBar = iniSettings.ReadBool("Options", "ShowMainToolbar", True)
	DarkMode = iniSettings.ReadBool("Options", "DarkMode", True)
	#ifdef __USE_APPLE__
		'macOS, iOS: the windows have the mode of the settings from the start (not the one of the system)
		App.DarkMode = DarkMode
	#endif
	'gLocalToolBox = iniSettings.ReadBool("Options", "ShowToolBoxLocal", False)
	gLocalProperties = iniSettings.ReadBool("Options", "PropertiesLocal", False)
	'gLocalKeyWords = iniSettings.ReadBool("Options", "KeyWordsLocal", False)
	ProjectAutoSuggestions = False
	
	If (*CurrentTheme = "Default Theme" AndAlso DarkMode) OrElse (*CurrentTheme = "Dark (Visual Studio)" AndAlso Not DarkMode) Then
		WLet(CurrentTheme, IIf(DarkMode, "Dark (Visual Studio)", "Default Theme"))
	End If
	#ifdef __USE_WINAPI__
		If DarkMode AndAlso g_darkModeSupported Then
			txtLabelProperty.BackColor = darkBkColor
			txtLabelEvent.BackColor = darkBkColor
			fAddIns.txtDescription.BackColor = GetSysColor(COLOR_WINDOW)
		End If
	#endif
	pDefaultFont->Name = WGet(InterfaceFontName)
	pDefaultFont->Size  = InterfaceFontSize
	mnuMain.DisplayIcons = DisplayMenuIcons
	mnuMain.ImagesList = IIf(DisplayMenuIcons, @imgList, 0)
	MainReBar.Visible = ShowMainToolBar
	SetDarkMode DarkMode, False
	
	WLet(Compiler32Arguments, iniSettings.ReadString("Parameters", "Compiler32Arguments", "-b {S} -exx"))
	WLet(Compiler64Arguments, iniSettings.ReadString("Parameters", "Compiler64Arguments", "-b {S} -exx"))
	WLet(Make1Arguments, iniSettings.ReadString("Parameters", "Make1Arguments", ""))
	WLet(Make2Arguments, iniSettings.ReadString("Parameters", "Make2Arguments", "clean"))
	WLet(RunArguments, iniSettings.ReadString("Parameters", "RunArguments", ""))
	WLet(Debug32Arguments, iniSettings.ReadString("Parameters", "Debug32Arguments", ""))
	WLet(Debug64Arguments, iniSettings.ReadString("Parameters", "Debug64Arguments", ""))
	pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("KeyWords"): pApp->DoEvents
	LoadKeyWords
	LoadInterfaceTheme
	LoadTheme
	#ifdef __USE_WINAPI__
		'Print Date & " " & Time & Chr(9) & __FUNCTION__ & Chr(9) & " (Line " & __LINE__ & ") " & "Initial DWriteFactory failure! pDWriteFactory =" & pDWriteFactory & " pD2D1Factory" &  pD2D1Factory
		If pDWriteFactory <> 0  AndAlso pD2D1Factory <> 0  Then
			UnloadD2D1
			g_Direct2DEnabled = True
		End If
		LoadD2D1
	#endif
	LoadHolidayFrame
End Sub

'Loads the picture of the holiday frame: HolidayFrameImage, or Resources/Frame.png when it is empty or cannot be loaded.
'Returns False when HolidayFrameImage is given, but cannot be loaded.
Function LoadHolidayFrame() As Boolean
	Dim As Boolean bLoaded
	Dim As UString FileName = Trim(WGet(HolidayFrameImage))
	'The first picture goes into EditControlFrame. A changed picture goes into a new bitmap and the old one is not freed:
	'Canvas finds its Direct2D bitmaps by the HBITMAP, so a freed handle given again to the new picture
	'would draw the old picture
	Static As Boolean bFirst = True
	Dim As My.Sys.Drawing.BitmapType Ptr pFrame
	If bFirst Then pFrame = @EditControlFrame Else pFrame = New My.Sys.Drawing.BitmapType
	bFirst = False
	If FileName <> "" Then bLoaded = FileExists(FileName) AndAlso pFrame->LoadFromFile(FileName) AndAlso pFrame->Handle <> 0
	If Not bLoaded Then
		#ifdef __USE_APPLE__
			'iOS: the pictures are in AppResources of the bundle
			pFrame->LoadFromFile(FindResourceFile("Frame"))
		#else
			pFrame->LoadFromFile(ExePath & "/Resources/Frame.png")
		#endif
	End If
	HolidayFrame = pFrame
	Return FileName = "" OrElse bLoaded
End Function

Sub LoadLanguageTexts
	Dim As UString appDataSettings = GetUserDataPath("Settings/" & GetFileName(SettingsPath))
	If appDataSettings = "" Then Exit Sub
	'Settings imported in Options take the place of the settings at the start (#27)
	Dim As UString importSettings = appDataSettings & ".import"
	If FileExists(importSettings) Then
		If CopyFileToPath(importSettings, appDataSettings, True) Then
			DeleteFileFromPath importSettings
		Else
			MsgBox "Unable to import settings to: " & appDataSettings
		End If
	End If
	If Not FileExists(appDataSettings) Then
		If Not CopyFileToPath(SettingsPath, appDataSettings) Then
			MsgBox "Unable to copy settings to: " & appDataSettings
			Exit Sub
		End If
	End If
	If FileExists(appDataSettings) Then
		iniSettings.Load appDataSettings
	End If
	App.CurLanguagePath = ExePath & "/Settings/Languages/"
	App.CurLanguage = iniSettings.ReadString("Options", "Language", "english")
	Dim As Boolean StartGeneral = True, StartKeyWords, StartProperty, StartCompiler, StartTemplates
	If App.CurLanguage = "" Then
		mpKeys.Add "#Til", "English"
		mlKeys.Add "#Til", "English"
		mlCompiler.Add "#Til", "English"
		App.CurLanguage = "English"
	Else
		mlKeys.Clear
		mcKeys.Clear
		mpKeys.Clear
		mlCompiler.Clear
		Dim As Integer i, Pos1, Pos2
		Dim As Integer Fn = FreeFile_, Result
		Dim As WString * 2048 Buff, tKey
		Dim As WString * MAX_PATH Filename = ExePath & "/Settings/Languages/" & App.CurLanguage & ".lng"
		Result = Open(Filename For Input Encoding "utf-8" As #Fn)
		If Result <> 0 Then Result = Open(Filename For Input Encoding "utf-16" As #Fn)
		If Result <> 0 Then Result = Open(Filename For Input Encoding "utf-32" As #Fn)
		If Result <> 0 Then Result = Open(Filename For Input As #Fn)
		If Result = 0 Then
			Do Until EOF(Fn)
				Line Input #Fn, Buff
				If LCase(Trim(Buff)) = "[keywords]" Then
					StartKeyWords = True
					StartProperty = False
					StartCompiler = False
					StartTemplates = False
					StartGeneral = False
				ElseIf LCase(Trim(Buff)) = "[property]" Then
					StartKeyWords = False
					StartProperty = True
					StartCompiler = False
					StartTemplates = False
					StartGeneral = False
				ElseIf LCase(Trim(Buff)) = "[compiler]" Then
					StartKeyWords = False
					StartProperty = False
					StartCompiler = True
					StartTemplates = False
					StartGeneral = False
				ElseIf LCase(Trim(Buff)) = "[templates]" Then
					StartKeyWords = False
					StartProperty = False
					StartCompiler = False
					StartTemplates = True
					StartGeneral = False
				ElseIf LCase(Trim(Buff)) = "[general]" Then
					StartKeyWords = False
					StartProperty = False
					StartCompiler = False
					StartTemplates = False
					StartGeneral = True
				End If
				Pos1 = InStr(Buff, "=")
				If Len(Trim(Buff, Any !"\t ")) > 0 AndAlso Pos1 > 0 Then
					Pos2 = InStr(Pos1, Buff, "|")
					'David Change For the Control Property's Language.
					'note: "=" already convert To "~"
					tKey = Trim(Mid(Buff, 1, Pos1 - 1), Any !"\t ")
					Var Pos3 = InStr(Buff, "~")
					If Pos3 > 0 AndAlso Pos3 < Pos1 Then Buff = Replace(Buff, "~", "=")
					If StartGeneral = True Then
						If Trim(Mid(Buff, Pos1 + 1), Any !"\t ") <> "" Then mlKeys.Add Trim(Left(Buff, Pos1 - 1), Any !"\t "), Trim(Mid(Buff, Pos1 + 1), Any !"\t ")
					ElseIf StartProperty = True Then
						If Pos2 > 0 Then
							mpKeys.Add tKey, Trim(Mid(Buff, Pos1 + 1, Pos2 - Pos1 - 1), Any !"\t ")
							If Len(Buff) - Pos2 <= 1 Then
								mcKeys.Add tKey, Trim(Mid(Buff, 1, Pos1 - 1), Any !"\t ")  & IIf(Trim(Mid(Buff, 1, Pos1 - 1)) <> Trim(Mid(Buff, Pos1 + 1, Pos2 - Pos1 - 1)), "  " & Trim(Mid(Buff, Pos1 + 1, Pos2 - Pos1 - 1), Any !"\t "), "")   ' No comment
							Else
								mcKeys.Add tKey, Trim(Mid(Buff, 1, Pos1 - 1), Any !"\t ")  & IIf(Trim(Mid(Buff, 1, Pos1 - 1)) <> Trim(Mid(Buff, Pos1 + 1, Pos2 - Pos1 - 1)), "  " & Trim(Mid(Buff, Pos1 + 1, Pos2 - Pos1 - 1), Any !"\t "), "") & Chr(13, 10) & Trim(Mid(Buff, Pos2 + 1, Len(Buff) - Pos2), Any !"\t ")
							End If
						Else
							mpKeys.Add tKey, Trim(Mid(Buff, Pos1 + 1, Len(Buff) - Pos2), Any !"\t ")
							mcKeys.Add tKey, Trim(Mid(Buff, 1, Pos1 - 1), Any !"\t ") & "  " & Trim(Mid(Buff, Pos1 + 1, Len(Buff) - Pos2), Any !"\t ")
						End If
					ElseIf StartKeyWords = True Then
						
					ElseIf StartCompiler = True Then
						If Trim(Mid(Buff, Pos1 + 1), Any !"\t ") <> "" Then mlCompiler.Add tKey, Trim(Mid(Buff, Pos1 + 1), Any !"\t ")
					ElseIf StartTemplates = True Then
						If Trim(Mid(Buff, Pos1 + 1), Any !"\t ") <> "" Then mlTemplates.Add tKey, Trim(Mid(Buff, Pos1 + 1), Any !"\t ")
					End If
				End If
			Loop
			mlKeys.SortKeys
			mpKeys.SortKeys
			mlCompiler.SortKeys
			mlTemplates.SortKeys
			CloseFile_(Fn)
			Exit Sub
		Else
			MsgBox ML("Open file failure!") &  " " & Chr(13, 10) & ML("in function") & " Main.LoadLanguageTexts" & Chr(13, 10) & "  " & ExePath & "/Settings/Languages/" & App.CurLanguage & ".lng"
		End If
		CloseFile_(Fn)
	End If
	mlKeys.Clear
	mcKeys.Clear
	mpKeys.Clear
	mlCompiler.Clear
	mpKeys.Add "#Til", "English"
	mlKeys.Add "#Til", "English"
	mlCompiler.Add "#Til", "English"
	App.CurLanguage = "english"
End Sub

Sub LoadHotKeys
	Dim As UString appDataSettingsHotKeys = GetUserDataPath("Settings/Others/HotKeys.txt")
	If appDataSettingsHotKeys = "" Then Exit Sub
	If Not FileExists(appDataSettingsHotKeys) Then
		If Not CopyFileToPath(ExePath & "/Settings/Others/HotKeys.txt", appDataSettingsHotKeys) Then
			MsgBox "Unable to copy default hotkeys to: " & appDataSettingsHotKeys
			Exit Sub
		End If
	End If
	Dim As Integer Fn = FreeFile_, Pos1
	Dim As String Buff
	If Open(appDataSettingsHotKeys For Input As #Fn) = 0 Then
		While Not EOF(Fn)
			Line Input #Fn, Buff
			Pos1 = InStr(Buff, "=")
			If Pos1 > 0 Then
				HotKeys.Add Left(Buff, Pos1 - 1), Mid(Buff, Pos1 + 1)
			End If
		Wend
	End If
	CloseFile_(Fn)
End Sub

#ifdef __USE_GTK__
	Dim Shared progress_bar_timer_id As UInteger
	Function progress_cb(ByVal user_data As gpointer) As gboolean
		gtk_progress_bar_pulse(GTK_PROGRESS_BAR(user_data))
		'?gtk_progress_bar_get_fraction (GTK_PROGRESS_BAR(user_data))
		If progress_bar_timer_id = 0 Then
			Return False
			'Return G_SOURCE_REMOVE
		Else
			Return True
		End If
	End Function
#endif

Sub StartProgress
	prProgress.Visible = True
	#ifdef __USE_GTK__
		progress_bar_timer_id = g_timeout_add(100, Cast(GSourceFunc, @progress_cb), prProgress.Handle)
	#endif
End Sub

Sub StopProgress
	#ifdef __USE_GTK__
		If progress_bar_timer_id <> 0 Then
			'g_source_remove_ progress_bar_timer_id
			progress_bar_timer_id = 0
		End If
	#endif
	prProgress.Visible = False
End Sub

Dim As Double tWidth = Max(8, DefaultFont.Size) * 0.85
stBar.Align = DockStyle.alBottom
stBar.Add ML("Press F1 for get more information"), tWidth * 25
stBar.Add("", tWidth * 50) 'Row +Col
stBar.Add ML("IntelliSense fully loaded"), tWidth * 27
stBar.Add "UTF-8 (BOM)", tWidth * 11
stBar.Add "CR+LF", tWidth * 6
stBar.Add "NUM", tWidth * 4
stBar.Panels[0]->Width = Max(stBar.Width - 50 - stBar.Panels[1]->Width - stBar.Panels[2]->Width - stBar.Panels[3]->Width  - stBar.Panels[4]->Width - stBar.Panels[5]->Width, 20)
Var spProgress = stBar.Add("")
spProgress->Width = stBar.Panels[2]->Width + 3
prProgress.Width = stBar.Panels[2]->Width + 3
prProgress.Visible = False
prProgress.Marquee = True

#ifdef __USE_GTK__
	prProgress.Height = 30
	gtk_box_pack_end (GTK_BOX (gtk_statusbar_get_message_area (GTK_STATUSBAR(stBar.Handle))), prProgress.Handle, False, True, 10)
#else
	prProgress.SetMarquee True, 100
	prProgress.Top = 3
	prProgress.Parent = @stBar
#endif

'stBar.Add ""
'stBar.Panels[1]->Alignment = 1

Function HK(Key As String, Default As String = "", WithSpace As Boolean = False) As String
	Dim As String HotKey = HotKeys.Get(Key, Default)
	If HotKey = "" Then
		Return ""
	ElseIf WithSpace Then
		Return " (" & HotKey & ")"
	Else
		Return !"\t" & HotKey
	End If
End Function

Sub GDBCommand
	fTheme.Text = ML("GDB Command")
	fTheme.lblThemeName.Text = ML("Type command:")
	If fTheme.ShowModal(frmMain) = ModalResults.OK Then
		'ShowResult = True
		#if Not (defined(__FB_WIN32__) AndAlso defined(__USE_GTK__))
			command_debug fTheme.txtThemeName.Text
		#endif
	End If
End Sub

Sub CreateMenusAndToolBars
	pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Create Menus And ToolBars"): pApp->DoEvents
	imgList.Name = "imgList"
	imgList.Add "StartWithCompile", "StartWithCompile"
	imgList.Add "Start", "Start"
	imgList.Add "Break", "Break"
	imgList.Add "EndProgram", "EndProgram"
	imgList.Add "New", "New"
	imgList.Add "Open", "Open"
	imgList.Add "Save", "Save"
	imgList.Add "SaveAll", "SaveAll"
	imgList.Add "Close", "Close"
	imgList.Add "Exit", "Exit"
	imgList.Add "Undo", "Undo"
	imgList.Add "Redo", "Redo"
	imgList.Add "Cut", "Cut"
	imgList.Add "Copy", "Copy"
	imgList.Add "Paste", "Paste"
	imgList.Add "Find", "Find"
	imgList.Add "Code", "Code"
	imgList.Add "CompleteWord", "CompleteWord"
	imgList.Add "Console", "Console"
	imgList.Add "Form", "Form"
	imgList.Add "Report", "Report"
	imgList.Add "MainForm", "MainForm"
	imgList.Add "MainReport", "MainReport"
	imgList.Add "Format", "Format"
	imgList.Add "Unformat", "Unformat"
	imgList.Add "Numbering", "Numbering"
	imgList.Add "CodeAndForm", "CodeAndForm"
	imgList.Add "SyntaxCheck", "SyntaxCheck"
	imgList.Add "List", "List"
	imgList.Add "UseDebugger", "UseDebugger"
	imgList.Add "Compile", "Compile"
	imgList.Add "Make", "Make"
	imgList.Add "Book", "Book"
	imgList.Add "About", "About"
	imgList.Add "Session", "Session"
	imgList.Add "File", "File"
	imgList.Add "MainFile", "MainFile"
	imgList.Add "Resource", "Resource"
	imgList.Add "MainResource", "MainResource"
	imgList.Add "Module", "Module"
	imgList.Add "MainModule", "MainModule"
	imgList.Add "NotSetted", "NotSetted"
	imgList.Add "UserControl", "UserControl"
	imgList.Add "Eraser", "Eraser"
	imgList.Add "Pin", "Pin"
	imgList.Add "Pinned", "Pinned"
	imgList.Add "ParameterInfo", "ParameterInfo"
	imgList.Add "Parameters", "Parameters"
	imgList.Add "Folder", "Folder"
	imgList.Add "MainProject", "MainProject"
	imgList.Add "Project", "Project"
	imgList.Add "Apply", "Apply"
	imgList.Add "Add", "Add"
	imgList.Add "Remove", "Remove"
	imgList.Add "Error", "Error"
	imgList.Add "Warning", "Warning"
	imgList.Add "Info", "Info"
	imgList.Add "Label", "Label"
	imgList.Add "Component", "Component"
	imgList.Add "Property", "Property"
	imgList.Add "Sub", "Sub"
	imgList.Add "Bookmark", "Bookmark"
	imgList.Add "Breakpoint", "Breakpoint"
	imgList.Add "B32", "B32"
	imgList.Add "B64", "B64"
	imgList.Add "Opened", "Opened"
	imgList.Add "Tools", "Tools"
	imgList.Add "StandartTypes", "StandartTypes"
	imgList.Add "Enum", "Enum"
	imgList.Add "Type", "Type"
	imgList.Add "Function", "Function"
	imgList.Add "Event", "Event"
	imgList.Add "Collapsed", "Collapsed"
	imgList.Add "Categorized", "Categorized"
	imgList.Add "BlockComment", "BlockComment"
	imgList.Add "Comment", "Comment"
	imgList.Add "UnComment", "UnComment"
	imgList.Add "Print", "Print"
	imgList.Add "PrintPreview", "PrintPreview"
	imgList.Add "FileError", "FileError"
	imgList.Add "Up", "Up"
	imgList.Add "Down", "Down"
	imgList.Add "Sort", "Sort"
	imgList.Add "EnumItem", "EnumItem"
	imgList.Add "Update", "Update"
	imgList.Add "Forum", "Forum"
	imgList.Add "Fixme", "Fixme"
	imgList.Add "Suggestions", "Suggestions"
	imgList.Add "DarkMode", "DarkMode"
	imgList.Add "FindSymbol", "FindSymbol"
	imgList.Add "NewChat", "NewChat"
	imgList.Add "AddComment", "AddComment"
	imgList.Add "TracepointError", "TracepointError"
	imgList.Add "Intellicode", "Intellicode"
	imgList.Add "OptimizeCode", "OptimizeCode"
	imgList.Add "ConvertC", "ConvertC"
	imgList.Add "Translate", "Translate"
	imgList.Add "TranslateE", "TranslateE"
	imgList.Add "WebBrowserItem", "WebBrowserItem"
	imgList.Add "UseDirect2D", "UseDirect2D"
	imgList.Add "AlignLefts", "AlignLefts"
	imgList.Add "AlignCenters", "AlignCenters"
	imgList.Add "AlignRights", "AlignRights"
	imgList.Add "AlignTops", "AlignTops"
	imgList.Add "AlignMiddles", "AlignMiddles"
	imgList.Add "AlignBottoms", "AlignBottoms"
	imgList.Add "AlignToGrid", "AlignToGrid"
	imgList.Add "MakeSameSizeWidth", "MakeSameSizeWidth"
	imgList.Add "MakeSameSizeHeight", "MakeSameSizeHeight"
	imgList.Add "MakeSameSizeBoth", "MakeSameSizeBoth"
	imgList.Add "SizeToGrid", "SizeToGrid"
	imgList.Add "HorizontalSpacingMakeEqual", "HorizontalSpacingMakeEqual"
	imgList.Add "HorizontalSpacingIncrease", "HorizontalSpacingIncrease"
	imgList.Add "HorizontalSpacingDecrease", "HorizontalSpacingDecrease"
	imgList.Add "HorizontalSpacingRemove", "HorizontalSpacingRemove"
	imgList.Add "VerticalSpacingMakeEqual", "VerticalSpacingMakeEqual"
	imgList.Add "VerticalSpacingIncrease", "VerticalSpacingIncrease"
	imgList.Add "VerticalSpacingDecrease", "VerticalSpacingDecrease"
	imgList.Add "VerticalSpacingRemove", "VerticalSpacingRemove"
	imgList.Add "CenterInParentHorizontally", "CenterInParentHorizontally"
	imgList.Add "CenterInParentVertically", "CenterInParentVertically"
	imgList.Add "BringToFront", "BringToFront"
	imgList.Add "SendToBack", "SendToBack"
	imgList.Add "LockControls", "LockControls"
	imgList.Add "StepInto", "StepInto"
	imgList.Add "StepOver", "StepOver"
	imgList.Add "StepOut", "StepOut"
	imgList.Add "RunToCursor", "RunToCursor"
	imgList.Add "SetNextStatement", "SetNextStatement"
	imgList.Add "ShowNextStatement", "ShowNextStatement"
	
	'imgListD.Add "StartWithCompileD", "StartWithCompile"
	'imgListD.Add "StartD", "Start"
	'imgListD.Add "BreakD", "Break"
	'imgListD.Add "EndD", "EndProgram"
	imgList32.Name = "imgList32"
	imgList32.ImageWidth = 32
	imgList32.ImageHeight = 32
	imgList32.Add "AppWindows", "AppWindows"
	imgList32.Add "AppAndroid", "AppAndroid"
	imgList32.Add "AppAddin", "AppAddin"
	imgList32.Add "AppControl", "AppControl"
	imgList32.Add "AppConsole", "AppConsole"
	imgList32.Add "AppGUI", "AppGUI"
	imgList32.Add "AppDynamic", "AppDynamic"
	imgList32.Add "AppStatic", "AppStatic"
	imgList32.Add "AppGTK", "AppGTK"
	imgList32.Add "AppEmpty", "AppEmpty"
	imgList32.Add "File32", "File32"
	imgList32.Add "Resource32", "Resource32"
	imgList32.Add "Module32", "Module32"
	imgList32.Add "UserControl32", "UserControl32"
	imgList32.Add "Form32", "Form32"
	imgList32.Add "Form3D32", "Form3D32"
	imgList32.Add "Manifest32", "Manifest32"
	
	'mnuMain.ImagesList = @imgList
	pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Load Hot Keys"): pApp->DoEvents
	LoadHotKeys
	Var miFile = mnuMain.Add(ML("&File"), "", "File")
	miFile->Add(ML("&New Project") & HK("NewProject", "Ctrl+Shift+N"), "Project", "NewProject", @mClick)
	miFile->Add("-")
	miFile->Add(ML("&New") & HK("New", "Ctrl+N"), "New", "New", @mClick)
	miFile->Add(ML("&Open") & "..." & HK("Open", "Ctrl+O"), "Open", "Open", @mClick)
	'miFile->Add(ML("New Project") & HK("NewProject", "Ctrl+Shift+N"), "Project", "NewProject", @mClick)
	'miFile->Add(ML("Open Project") & HK("OpenProject", "Ctrl+Shift+O"), "", "OpenProject", @mClick)
	miFile->Add("-")
	miSaveProject = miFile->Add(ML("Save Project") & "..." & HK("SaveProject", "Ctrl+Shift+S"), "SaveAll", "SaveProject", @mClick, , , False)
	miSaveProjectAs = miFile->Add(ML("Save Project As") & "..." & HK("SaveProjectAs"), "", "SaveProjectAs", @mClick, , , False)
	miCloseProject = miFile->Add(ML("Close Project") & HK("CloseProject", "Ctrl+Shift+F4"), "", "CloseProject", @mClick, , , False)
	miFile->Add("-")
	miFile->Add(ML("Open Session") & HK("OpenSession", "Ctrl+Alt+O"), "", "OpenSession", @mClick)
	miFile->Add(ML("Save Session") & HK("SaveFolder", "Ctrl+Alt+S"), "", "SaveSession", @mClick)
	miFile->Add("-")
	miFile->Add(ML("Open Folder") & HK("OpenFolder", "Alt+O"), "", "OpenFolder", @mClick)
	miCloseFolder = miFile->Add(ML("Close Folder") & HK("CloseFolder", "Alt+F4"), "", "CloseFolder", @mClick, , , False)
	miFile->Add("-")
	miSave = miFile->Add(ML("&Save") & "..." & HK("Save", "Ctrl+S"), "Save", "Save", @mClick, , , False)
	miSaveAs = miFile->Add(ML("Save &As") & "..." & HK("SaveAs"), "", "SaveAs", @mClick, , , False)
	miSaveAll = miFile->Add(ML("Save All") & HK("SaveAll", "Ctrl+Alt+Shift+S"), "SaveAll", "SaveAll", @mClick, , , False)
	miFile->Add("-")
	miClose = miFile->Add(ML("&Close") & HK("Close", "Ctrl+F4"), "Close", "Close", @mClick, , , False)
	miCloseAll = miFile->Add(ML("Close All") & HK("CloseAll", "Ctrl+Shift+F4"), "", "CloseAll", @mClick, , , False)
	miCloseSession = miFile->Add(ML("Close Session") & HK("CloseSession", "Ctrl+Alt+Shift+F4"), "", "CloseSession", @mClick, , , False)
	miFile->Add("-")
	miPrint = miFile->Add(ML("&Print") & HK("Print", "Ctrl+P"), "Print", "Print", @mClick, , , False)
	miPrintPreview = miFile->Add(ML("Print P&review") & HK("PrintPreview"), "PrintPreview", "PrintPreview", @mClick, , , False)
	miPageSetup = miFile->Add(ML("Page Set&up") & "..." & HK("PageSetup"), "", "PageSetup", @mClick, , , False)
	miFile->Add("-")
	Var miFileFormat = miFile->Add(ML("File format"))
	miPlainText = miFileFormat->Add(ML("Encoding") & ": " & ML("Plain text") & HK("PlainText"), "", "PlainText", @mClick, True)
	miUtf8 = miFileFormat->Add(ML("Encoding") & ": " & ML("Utf8") & HK("Utf8"), "", "Utf8", @mClick, True)
	miUtf8BOM = miFileFormat->Add(ML("Encoding") & ": " & ML("Utf8 (BOM)") & HK("Utf8BOM"), "", "Utf8BOM", @mClick, True)
	miUtf16BOM = miFileFormat->Add(ML("Encoding") & ": " & ML("Utf16 (BOM)") & HK("Utf16BOM"), "", "Utf16BOM", @mClick, True)
	miUtf32BOM = miFileFormat->Add(ML("Encoding") & ": " & ML("Utf32 (BOM)") & HK("Utf32BOM"), "", "Utf32BOM", @mClick, True)
	miFileFormat->Add("-")
	miWindowsCRLF = miFileFormat->Add(ML("Newline") & ": " & ML("Windows (CRLF)") & HK("WindowsCRLF"), "", "WindowsCRLF", @mClick, True)
	miLinuxLF = miFileFormat->Add(ML("Newline") & ": " & ML("Linux (LF)") & HK("LinuxLF"), "", "LinuxLF", @mClick, True)
	miMacOSCR = miFileFormat->Add(ML("Newline") & ": " & ML("MacOS (CR)") & HK("MacOSCR"), "", "MacOSCR", @mClick, True)
	miUtf8BOM->Checked = True
	#ifdef __FB_WIN32__
		miWindowsCRLF->Checked = True
	#else
		miLinuxLF->Checked = True
	#endif
	miFile->Add("-")
	
	'David Change  Add Recent Sessions
	miRecentSessions = miFile->Add(ML("Recent Sessions"), "", "RecentSessions", @mClick)
	Dim sTmp As WString * 1024
	For i As Integer = 0 To miRecentMax
		sTmp = iniSettings.ReadString("MRUSessions", "MRUSession_0" & WStr(i), "")
		If Trim(sTmp) <> "" Then
			MRUSessions.Add sTmp
			miRecentSessions->Add(sTmp, "", sTmp, @mClickMRU)
		End If
	Next
	miRecentSessions->Add("-")
	miRecentSessions->Add(ML("Clear Recently Opened"),"","ClearSessions", @mClickMRU)
	
	miRecentFolders = miFile->Add(ML("Recent Folders"), "", "RecentFolders", @mClick)
	For i As Integer = 0 To miRecentMax
		sTmp = iniSettings.ReadString("MRUFolders", "MRUFolder_0" & WStr(i), "")
		If Trim(sTmp) <> "" Then
			MRUFolders.Add sTmp
			miRecentFolders->Add(sTmp, "", sTmp, @mClickMRU)
		End If
	Next
	miRecentFolders->Add("-")
	miRecentFolders->Add(ML("Clear Recently Opened"),"","ClearFolders", @mClickMRU)
	
	' Add Recent Sessions
	miRecentProjects = miFile->Add(ML("Recent Projects"), "", "RecentProjects", @mClick)
	For i As Integer = 0 To miRecentMax
		sTmp = iniSettings.ReadString("MRUProjects", "MRUProject_0" & WStr(i), "")
		If Trim(sTmp) <> "" Then
			MRUProjects.Add sTmp
			miRecentProjects->Add(sTmp, "", sTmp, @mClickMRU)
		End If
	Next
	miRecentProjects->Add("-")
	miRecentProjects->Add(ML("Clear Recently Opened"),"","ClearProjects", @mClickMRU)
	
	miRecentFiles = miFile->Add(ML("Recent Files"), "", "RecentFiles", @mClick)
	For i As Integer = 0 To miRecentMax
		sTmp = iniSettings.ReadString("MRUFiles", "MRUFile_0" & WStr(i), "")
		If Trim(sTmp) <> "" Then
			MRUFiles.Add sTmp
			miRecentFiles->Add(sTmp, "", sTmp, @mClickMRU)
		End If
	Next
	miRecentFiles->Add("-")
	miRecentFiles->Add(ML("Clear Recently Opened"), "", "ClearFiles", @mClickMRU)
	
	mnuAIChat.Add(ML("&Edit"), "Edit", "AIChatEdit", @mClickAIChat, , , True)
	mnuAIChat.Add("-")
	mnuAIChat.Add(ML("&Open") & "..." , "Open", "AIChatOpen", @mClickAIChat, , , True)
	mnuAIChat.Add(ML("&Paste"), "Paste", "AIChatPaste", @mClickAIChat, , , True)
	mnuAIChat.Add(ML("&Paste") & " Code", "Paste", "AIChatPasteCode", @mClickAIChat, , , True)
	mnuAIChat.Add("-")
	mnuAIChat.Add(ML("&Save") , "Save", "AIChatSave", @mClickAIChat, , , True)
	mnuAIChat.Add(ML("Save &As") & "...", "", "AIChatSaveAs", @mClickAIChat, , , True)
	mnuAIChat.Add("-")
	miRecentAIChat = mnuAIChat.Add(ML("Recent Files"), "", "RecentFiles", @mClickAIChat)
	For i As Integer = 0 To miRecentMax
		sTmp = iniSettings.ReadString("MRUAIChat", "MRUAIChat_0" & WStr(i), "")
		If Trim(sTmp) <> "" AndAlso Dir(GetAIChatDirectory() & sTmp) <> "" Then
			MRUAIChat.Add sTmp
			miRecentAIChat->Add(sTmp, "", sTmp, @mClickAIChat)
		End If
	Next
	miRecentAIChat->Add("-")
	miRecentAIChat->Add(ML("Clear Recently Opened"), "", "ClearAIChat", @mClickAIChat)
	AIChatAddViewMenu
	
	miFile->Add("-")
	miFile->Add(ML("&Command Prompt") & HK("CommandPrompt", "Alt+C"), "Console", "CommandPrompt", @mClick)
	miFile->Add("-")
	miFile->Add(ML("&Exit") & HK("Exit", "Alt+F4"), "Exit", "Exit", @mClick)
	
	Var miEdit = mnuMain.Add(ML("&Edit"), "", "Tahrir")
	miUndo = miEdit->Add(ML("Undo") & HK("Undo", "Ctrl+Z"), "Undo", "Undo", @mClick, , , False)
	miRedo = miEdit->Add(ML("Redo") & HK("Redo", "Ctrl+Shift+Z"), "Redo", "Redo", @mClick, , , False)
	miEdit->Add("-")
	miCutCurrentLine = miEdit->Add(ML("C&ut Current Line") & HK("CutCurrentLine", "Ctrl+Y"), "", "CutCurrentLine", @mClick, , , False)
	miCut = miEdit->Add(ML("Cu&t") & HK("Cut", "Ctrl+X"), "Cut", "Cut", @mClick, , , False)
	miCopy = miEdit->Add(ML("&Copy") & HK("Copy", "Ctrl+C"), "Copy", "Copy", @mClick, , , False)
	miPaste = miEdit->Add(ML("&Paste") & HK("Paste", "Ctrl+V"), "Paste", "Paste", @mClick, , , False)
	miEdit->Add("-")
	miSingleComment = miEdit->Add(ML("&Single Comment") & HK("SingleComment", "Ctrl+I"), "Comment", "SingleComment", @mClick, , , False)
	miBlockComment = miEdit->Add(ML("&Block Comment") & HK("BlockComment", "Ctrl+Alt+I"), "BlockComment", "BlockComment", @mClick, , , False)
	miUncommentBlock = miEdit->Add(ML("&Uncomment Block") & HK("UnComment", "Ctrl+Shift+I"), "UnComment", "UnComment", @mClick, , , False)
	miEdit->Add("-")
	miDuplicate = miEdit->Add(ML("&Duplicate") & HK("Duplicate", "Ctrl+D"), "", "Duplicate", @mClick, , , False)
	miEdit->Add("-")
	miSelectAll = miEdit->Add(ML("Select &All") & HK("SelectAll", "Ctrl+A"), "", "SelectAll", @mClick, , , False)
	miEdit->Add("-")
	miIndent = miEdit->Add(ML("&Indent") & HK("Indent", "Tab"), "", "Indent", @mClick, , , False)
	miOutdent = miEdit->Add(ML("&Outdent") & HK("Outdent", "Shift+Tab"), "", "Outdent", @mClick, , , False)
	miEdit->Add("-")
	miFormat = miEdit->Add(ML("&Format") & HK("Format", "Ctrl+Tab"), "Format", "Format", @mClick, , , False)
	miUnformat = miEdit->Add(ML("&Unformat") & HK("Unformat", "Ctrl+Shift+Tab"), "Unformat", "Unformat", @mClick, , , False)
	miFormatProject = miEdit->Add(ML("&Format Project") & HK("FormatProject"), "", "FormatProject", @mClick, , , False)
	miUnformatProject = miEdit->Add(ML("&Unformat Project") & HK("UnformatProject"), "", "UnformatProject", @mClick, , , False)
	miAddSpaces = miEdit->Add(ML("Add &Spaces") & HK("AddSpaces"), "", "AddSpaces", @mClick, , , False)
	miDeleteBlankLines = miEdit->Add(ML("Merge Multiple Blank Lines"), "", "DeleteBlankLines", @mClick)
	miEdit->Add("-")
	miSuggestions = miEdit->Add(ML("Suggestions") & HK("Suggestions"), "Suggestions", "Suggestions", @mClick, , , False)
	miCompleteWord = miEdit->Add(ML("Complete Word") & HK("CompleteWord", "Ctrl+Space"), "CompleteWord", "CompleteWord", @mClick, , , False)
	miParameterInfo = miEdit->Add(ML("Parameter Info") & HK("ParameterInfo", "Ctrl+J"), "ParameterInfo", "ParameterInfo", @mClick, , , False)
	miEdit->Add("-")
	Var miTry = miEdit->Add(ML("Error Handling"), "", "Try")
	miNumbering = miTry->Add(ML("Numbering") & HK("NumberOn"), "Numbering", "NumberOn", @mClick, , , False)
	miMacroNumbering = miTry->Add(ML("Macro numbering") & HK("MacroNumberOn"), "", "MacroNumberOn", @mClick, , , False)
	miRemoveNumbering = miTry->Add(ML("Remove Numbering") & HK("NumberOff"), "", "NumberOff", @mClick, , , False)
	miTry->Add("-")
	miPreprocessorNumbering = miTry->Add(ML("Preprocessor numbering") & HK("PreprocessorNumberOn"), "Numbering", "PreprocessorNumberOn", @mClick, , , False)
	miRemovePreprocessorNumbering = miTry->Add(ML("Remove Preprocessor numbering") & HK("PreprocessorNumberOff"), "", "PreprocessorNumberOff", @mClick, , , False)
	miTry->Add("-")
	miProcedureNumbering = miTry->Add(ML("Procedure numbering") & HK("ProcedureNumberOn"), "Numbering", "ProcedureNumberOn", @mClick, , , False)
	miProcedureMacroNumbering = miTry->Add(ML("Procedure macro numbering") & HK("ProcedureMacroNumberOn"), "", "ProcedureMacroNumberOn", @mClick, , , False)
	miRemoveProcedureNumbering = miTry->Add(ML("Remove Procedure numbering") & HK("ProcedureNumberOff"), "", "ProcedureNumberOff", @mClick, , , False)
	miTry->Add("-")
	miModuleMacroNumbering = miTry->Add(ML("Module macro numbering") & HK("ModuleMacroNumberOn"), "Numbering", "ModuleMacroNumberOn", @mClick, , , False)
	miModuleMacroNumberingStartsOfProcedures = miTry->Add(ML("Module macro numbering: Starts of procedures") & HK("ModuleMacroNumberOnStartsOfProcs"), "", "ModuleMacroNumberOnStartsOfProcs", @mClick, , , False)
	miRemoveModuleNumbering = miTry->Add(ML("Remove Module numbering") & HK("ModuleNumberOff"), "", "ModuleNumberOff", @mClick, , , False)
	miTry->Add("-")
	miModulePreprocessorNumbering = miTry->Add(ML("Module preprocessor numbering") & HK("ModulePreprocessorNumberOn"), "Numbering", "ModulePreprocessorNumberOn", @mClick, , , False)
	miRemoveModulePreprocessorNumbering = miTry->Add(ML("Remove Module preprocessor numbering") & HK("ModulePreprocessorNumberOff"), "", "ModulePreprocessorNumberOff", @mClick, , , False)
	miTry->Add("-")
	miProjectMacroNumbering = miTry->Add(ML("Project macro numbering") & HK("ProjectMacroNumberOn"), "Numbering", "ProjectMacroNumberOn", @mClick, , , False)
	miProjectMacroNumberingStartsOfProcedures = miTry->Add(ML("Project macro numbering: Starts of procedures") & HK("ProjectMacroNumberOnStartsOfProcs"), "", "ProjectMacroNumberOnStartsOfProcs", @mClick, , , False)
	miRemoveProjectNumbering = miTry->Add(ML("Remove Project numbering") & HK("ProjectNumberOff"), "", "ProjectNumberOff", @mClick, , , False)
	miTry->Add("-")
	miProjectPreprocessorNumbering = miTry->Add(ML("Project preprocessor numbering") & HK("ProjectPreprocessorNumberOn"), "Numbering", "ProjectPreprocessorNumberOn", @mClick, , , False)
	miRemoveProjectPreprocessorNumbering = miTry->Add(ML("Remove Project preprocessor numbering") & HK("ProjectPreprocessorNumberOff"), "", "ProjectPreprocessorNumberOff", @mClick, , , False)
	miTry->Add("-")
	'miOnErrorResumeNext = miTry->Add("On Error Resume Next" & HK("OnErrorResumeNext"), "", "OnErrorResumeNext", @mClick, , , False)
	miOnErrorGoto = miTry->Add("On Error Goto ..." & HK("OnErrorGoto"), "", "OnErrorGoto", @mClick, , , False)
	miOnErrorGotoResumeNext = miTry->Add("On Error Goto ... Resume Next" & HK("OnErrorGotoResumeNext"), "", "OnErrorGotoResumeNext", @mClick, , , False)
	miOnLocalErrorGoto = miTry->Add("On Local Error Goto ..." & HK("OnLocalErrorGoto"), "", "OnLocalErrorGoto", @mClick, , , False)
	miOnLocalErrorGotoResumeNext = miTry->Add("On Local Error Goto ... Resume Next" & HK("OnLocalErrorGotoResumeNext"), "", "OnLocalErrorGotoResumeNext", @mClick, , , False)
	miRemoveErrorHandling = miTry->Add(ML("Remove Error Handling") & HK("RemoveErrorHandling"), "", "RemoveErrorHandling", @mClick, , , False)
	
	Var miSearch = mnuMain.Add(ML("&Search"), "", "Search")
	miFind = miSearch->Add(ML("&Find") & "..." & HK("Find", "Ctrl+F"), "Find", "Find", @mClick, , , False)
	miReplace = miSearch->Add(ML("&Replace") & "..."  & HK("Replace", "Ctrl+H"), "", "Replace", @mClick, , , False)
	miFindNext = miSearch->Add(ML("Find &Next") & HK("FindNext", "F3"), "", "FindNext", @mClick, , , False)
	miFindPrevious = miSearch->Add(ML("Find &Previous") & HK("FindPrev", "Shift+F3"), "", "FindPrev", @mClick, , , False)
	miSearch->Add("-")
	miSearch->Add(ML("Find In Files") & "..." & HK("FindInFiles", "Ctrl+Shift+F"), "", "FindInFiles", @mClick)
	miSearch->Add(ML("Replace In Files") & "..." & HK("ReplaceInFiles", "Ctrl+Shift+H"), "", "ReplaceInFiles", @mClick)
	miSearch->Add("-")
	miGoto = miSearch->Add(ML("&Goto") & HK("Goto", "Ctrl+G"), "", "Goto", @mClick, , , False)
	miSearch->Add("-")
	miDefine = miSearch->Add(ML("&Define") & HK("Define", "F2"), "", "Define", @mClick, , , False)
	miRenameSymbol = miSearch->Add(ML("Rename Symbol") & "..." & HK("RenameSymbol", "Shift+F2"), "", "RenameSymbol", @mClick, , , False)
	miListOfNames = miSearch->Add(ML("List of Names") & "..." & HK("ListOfNames"), "", "ListOfNames", @mClick, , , False)
	Var miBookmark = miSearch->Add(ML("Bookmarks"), "", "Bookmarks")
	miToggleBookmark = miBookmark->Add(ML("Toggle Bookmark") & HK("ToggleBookmark", "F6"), "Bookmark", "ToggleBookmark", @mClick, , , False)
	miNextBookmark = miBookmark->Add(ML("Next Bookmark") & HK("NextBookmark", "Ctrl+F6"), "", "NextBookmark", @mClick, , , False)
	miPreviousBookmark = miBookmark->Add(ML("Previous Bookmark") & HK("PreviousBookmark", "Ctrl+Shift+F6"), "", "PreviousBookmark", @mClick, , , False)
	miClearAllBookmarks = miBookmark->Add(ML("Clear All Bookmarks") & HK("ClearAllBookmarks"), "", "ClearAllBookmarks", @mClick, , , False)
	
	Var miView = mnuMain.Add(ML("&View"), "", "View")
	miCode = miView->Add(ML("Code") & HK("Code", "Ctrl+F7"), "Code", "Code", @mClick, , , False)
	miForm = miView->Add(ML("Form") & HK("Form", "Shift+F7"), "Form", "Form", @mClick, , , False)
	miCodeAndForm = miView->Add(ML("Code And Form") & HK("CodeAndForm", "Ctrl+Shift+F7"), "CodeAndForm", "CodeAndForm", @mClick, , , False)
	miView->Add("-")
	miGotoCodeForm = miView->Add(ML("Goto Code/Form") & HK("GotoCodeForm", "F7"), "GotoCodeForm", "GotoCodeForm", @mClick, , , False)
	miView->Add("-")
	Var miCollapse = miView->Add(ML("Collapse") & HK("Collapse"), "", "Collapse", @mClick)
	miCollapseCurrent = miCollapse->Add(ML("Current") & HK("CollapseCurrent"), "", "CollapseCurrent", @mClick, , , False)
	miCollapseAllProcedures = miCollapse->Add(ML("All procedures") & HK("CollapseAllProcedures"), "", "CollapseAllProcedures", @mClick, , , False)
	miCollapseAll = miCollapse->Add(ML("All") & HK("CollapseAll"), "", "CollapseAll", @mClick, , , False)
	Var miUnCollapse = miView->Add(ML("Uncollapse") & HK("UnCollapse"), "", "UnCollapse", @mClick)
	miUnCollapseCurrent = miUnCollapse->Add(ML("Current") & HK("UnCollapseCurrent"), "", "UnCollapseCurrent", @mClick, , , False)
	miUnCollapseAllProcedures = miUnCollapse->Add(ML("All procedures") & HK("UnCollapseAllProcedures"), "", "UnCollapseAllProcedures", @mClick, , , False)
	miUnCollapseAll = miUnCollapse->Add(ML("All") & HK("UnCollapseAll"), "", "UnCollapseAll", @mClick, , , False)
	miView->Add("-")
	miView->Add(ML("Dark Mode") & HK("DarkMode"), "DarkMode", "DarkMode", @mClick)
	miView->Add("-")
	miView->Add(ML("Project Explorer") & HK("ProjectExplorer", "Ctrl+R"), "Project", "ProjectExplorer", @mClick)
	miView->Add(ML("Properties Window") & HK("PropertiesWindow", "F4"), "Property", "PropertiesWindow", @mClick)
	miView->Add(ML("Events Window") & HK("EventsWindow", "Ctrl+E"), "Event", "EventsWindow", @mClick)
	miView->Add(ML("Toolbox") & HK("Toolbox", "Ctrl+T"), "Tools", "Toolbox", @mClick)
	Var miOtherWindows = miView->Add(ML("Other Windows"))
	miOtherWindows->Add(ML("Output Window") & HK("OutputWindow"), "", "OutputWindow", @mClick)
	miOtherWindows->Add(ML("Problems Window") & HK("ProblemsWindow"), "", "ProblemsWindow", @mClick)
	miOtherWindows->Add(ML("Suggestions Window") & HK("SuggestionsWindow"), "", "SuggestionsWindow", @mClick)
	miOtherWindows->Add(ML("Find Window") & HK("FindWindow"), "", "FindWindow", @mClick)
	miOtherWindows->Add(ML("ToDo Window") & HK("ToDoWindow"), "", "ToDoWindow", @mClick)
	miOtherWindows->Add(ML("Change Log Window") & HK("ChangeLogWindow"), "", "ChangeLogWindow", @mClick)
	miOtherWindows->Add(ML("Immediate Window") & HK("ImmediateWindow"), "", "ImmediateWindow", @mClick)
	miOtherWindows->Add(ML("Locals Window") & HK("LocalsWindow"), "", "LocalsWindow", @mClick)
	miOtherWindows->Add(ML("Globals Window") & HK("GlobalsWindow"), "", "GlobalsWindow", @mClick)
	'miOtherWindows->Add(ML("Procedures Window") & HK("ProceduresWindow"), "", "ProceduresWindow", @mclick)
	miOtherWindows->Add(ML("Threads Window") & HK("ThreadsWindow"), "", "ThreadsWindow", @mClick)
	miOtherWindows->Add(ML("Watch Window") & HK("WatchWindow"), "", "WatchWindow", @mClick)
	miView->Add("-")
	miImageManager = miView->Add(ML("Image Manager") & HK("ImageManager"), "", "ImageManager", @mClick, , , False)
	miView->Add("-")
	miToolBars = miView->Add(ML("Toolbars") & HK("Toolbars"), "", "Toolbars", @mClick)
	mnuStandardToolBar = miToolBars->Add(ML("Standard") & HK("Standard"), "", "Standard", @mClick, True)
	mnuEditToolBar = miToolBars->Add(ML("Edit") & HK("Edit"), "", "Edit", @mClick, True)
	mnuProjectToolBar = miToolBars->Add(ML("Project") & HK("Project"), "", "Project", @mClick, True)
	mnuFormatToolBar = miToolBars->Add(ML("Format") & HK("FormFormat"), "", "FormFormat", @mClick, True)
	mnuBuildToolBar = miToolBars->Add(ML("Build") & HK("Build"), "", "Build", @mClick, True)
	mnuDebugToolBar = miToolBars->Add(ML("Debug") & HK("Debug"), "", "Debug", @mClick, True)
	mnuRunToolBar = miToolBars->Add(ML("Run") & HK("Run"), "", "Run", @mClick, True)
	
	Var miProject = mnuMain.Add(ML("&Project"), "", "Project")
	miProject->Add(ML("Add &Form") & HK("AddForm", "Ctrl+Alt+N"), "Form", "AddForm", @mClick)
	miProject->Add(ML("Add &Module") & HK("AddModule","Ctrl+Alt+M"), "Module", "AddModule", @mClick)
	miProject->Add(ML("Add &Include File") & HK("AddIncludeFile", ""), "File", "AddIncludeFile", @mClick)
	miProject->Add(ML("Add &User Control") & HK("AddUserControl", "Ctrl+Alt+U"), "UserControl", "AddUserControl", @mClick)
	miProject->Add(ML("Add &Report") & HK("AddReport"), "Report", "AddReport", @mClick)
	miProject->Add(ML("Add &Resource File") & HK("AddResoureFile",""), "Resource", "AddResourceFile", @mClick)
	miProject->Add(ML("Add Ma&nifest File") & HK("AddManifestFile",""), "File", "AddManifestFile", @mClick)
	miProject->Add(ML("Add From Templates") & "..." & HK("AddFromTemplates"), "Add", "AddFromTemplates", @mClick)
	miProject->Add(ML("Add Files") & "..." & HK("AddFilesToProject"), "Add", "AddFilesToProject", @mClick)
	miProject->Add("-")
	miRename = miProject->Add(ML("R&ename") & HK("Rename"), "Rename", "Rename", @mClick, , , False)
	miRemoveFileFromProject = miProject->Add(ML("&Remove") & HK("RemoveFileFromProject"), "Remove", "RemoveFileFromProject", @mClick, , , False)
	miProject->Add("-")
	miOpenProjectFolder = miProject->Add(ML("&Open Project Folder") & HK("OpenProjectFolder"), "", "OpenProjectFolder", @mClick, , , False)
	miProject->Add(ML("Import from Folder") & "..." & HK("OpenFolder", "Alt+O"), "", "OpenFolder", @mClick)
	miProject->Add("-")
	miProjectProperties = miProject->Add(ML("&Project Properties") & "..." & HK("ProjectProperties"), "", "ProjectProperties", @mClick, , , False)
	
	Var miFormFormat = mnuMain.Add(ML("F&ormat"), "", "FormFormat")
	Var miAlign = miFormFormat->Add(ML("&Align"), "Align", "Align", @mClick)
	miAlignLefts = miAlign->Add(ML("&Lefts") & HK("AlignLefts"), "AlignLefts", "AlignLefts", @mClick)
	miAlignCenters = miAlign->Add(ML("&Centers") & HK("AlignLefts"), "AlignCenters", "AlignCenters", @mClick)
	miAlignRights = miAlign->Add(ML("&Rights") & HK("AlignRights"), "AlignRights", "AlignRights", @mClick)
	miAlign->Add("-")
	miAlignTops = miAlign->Add(ML("&Tops") & HK("AlignTops"), "AlignTops", "AlignTops", @mClick)
	miAlignMiddles = miAlign->Add(ML("&Middles") & HK("AlignMiddles"), "AlignMiddles", "AlignMiddles", @mClick)
	miAlignBottoms = miAlign->Add(ML("&Bottoms") & HK("AlignBottoms"), "AlignBottoms", "AlignBottoms", @mClick)
	miAlign->Add("-")
	miAlignToGrid = miAlign->Add(ML("to &Grid") & HK("AlignToGrid"), "AlignToGrid", "AlignToGrid", @mClick)
	Var miMakeSameSize = miFormFormat->Add(ML("&Make Same Size"), "MakeSameSize", "MakeSameSize", @mClick)
	miMakeSameSizeWidth = miMakeSameSize->Add(ML("&Width") & HK("MakeSameSizeWidth"), "MakeSameSizeWidth", "MakeSameSizeWidth", @mClick)
	miMakeSameSizeHeight = miMakeSameSize->Add(ML("&Height") & HK("MakeSameSizeHeight"), "MakeSameSizeHeight", "MakeSameSizeHeight", @mClick)
	miMakeSameSizeBoth = miMakeSameSize->Add(ML("&Both") & HK("MakeSameSizeBoth"), "MakeSameSizeBoth", "MakeSameSizeBoth", @mClick)
	miFormFormat->Add("-")
	miFormFormat->Add(ML("Size to Gri&d") & HK("SizeToGrid"), "SizeToGrid", "SizeToGrid", @mClick)
	miFormFormat->Add("-")
	Var miHorizontalSpacing = miFormFormat->Add(ML("&Horizontal Spacing"), "HorizontalSpacing", "HorizontalSpacing", @mClick)
	miHorizontalSpacingMakeEqual = miHorizontalSpacing->Add(ML("Make &Equal") & HK("HorizontalSpacingMakeEqual"), "HorizontalSpacingMakeEqual", "HorizontalSpacingMakeEqual", @mClick)
	miHorizontalSpacingIncrease = miHorizontalSpacing->Add(ML("&Increase") & HK("HorizontalSpacingIncrease"), "HorizontalSpacingIncrease", "HorizontalSpacingIncrease", @mClick)
	miHorizontalSpacingDecrease = miHorizontalSpacing->Add(ML("&Decrease") & HK("HorizontalSpacingDecrease"), "HorizontalSpacingDecrease", "HorizontalSpacingDecrease", @mClick)
	miHorizontalSpacingRemove = miHorizontalSpacing->Add(ML("&Remove") & HK("HorizontalSpacingRemove"), "HorizontalSpacingRemove", "HorizontalSpacingRemove", @mClick)
	Var miVerticalSpacing = miFormFormat->Add(ML("&Vertical Spacing"), "VerticalSpacing", "VerticalSpacing", @mClick)
	miVerticalSpacingMakeEqual = miVerticalSpacing->Add(ML("Make &Equal") & HK("VerticalSpacingMakeEqual"), "VerticalSpacingMakeEqual", "VerticalSpacingMakeEqual", @mClick)
	miVerticalSpacingIncrease = miVerticalSpacing->Add(ML("&Increase") & HK("VerticalSpacingIncrease"), "VerticalSpacingIncrease", "VerticalSpacingIncrease", @mClick)
	miVerticalSpacingDecrease = miVerticalSpacing->Add(ML("&Decrease") & HK("VerticalSpacingDecrease"), "VerticalSpacingDecrease", "VerticalSpacingDecrease", @mClick)
	miVerticalSpacingRemove = miVerticalSpacing->Add(ML("&Remove") & HK("VerticalSpacingRemove"), "VerticalSpacingRemove", "VerticalSpacingRemove", @mClick)
	miFormFormat->Add("-")
	Var miCenterInParent = miFormFormat->Add(ML("&Center in Parent"), "CenterInParent", "CenterInParent", @mClick)
	miCenterInParentHorizontally = miCenterInParent->Add(ML("&Horizontally") & HK("CenterInParentHorizontally"), "CenterInParentHorizontally", "CenterInParentHorizontally", @mClick)
	miCenterInParentVertically = miCenterInParent->Add(ML("&Vertically") & HK("CenterInParentVertically"), "CenterInParentVertically", "CenterInParentVertically", @mClick)
	miFormFormat->Add("-")
	Var miOrder = miFormFormat->Add(ML("&Order"), "Order", "Order", @mClick)
	miOrderBringToFront = miOrder->Add(ML("&Bring to Front") & HK("BringToFront"), "BringToFront", "BringToFront", @mClick)
	miOrderSendToBack = miOrder->Add(ML("&Send to Back") & HK("SendToBack"), "SendToBack", "SendToBack", @mClick)
	miFormFormat->Add("-")
	miLockControls = miFormFormat->Add(ML("&Lock Controls") & HK("LockControls"), "LockControls", "LockControls", @mClick)
	
	Var miBuild = mnuMain.Add(ML("&Build"), "", "Build")
	miSyntaxCheck = miBuild->Add(ML("&Syntax Check") & HK("SyntaxCheck"), "SyntaxCheck", "SyntaxCheck", @mClick, , , False)
	miBuild->Add("-")
	miCompile = miBuild->Add(ML("&Compile") & HK("Compile", "Ctrl+F9"), "Compile", "Compile", @mClick, , , False)
	miCompileAll = miBuild->Add(ML("Compile &All") & HK("CompileAll", "Ctrl+Alt+F9"), "", "CompileAll", @mClick, , , False)
	miBuild->Add("-")
	Var miBuildBundleAPK = miBuild->Add(ML("&Build Bundle / APK") & HK("BuildBundleAPK"), "", "BuildBundleAPK", @mClick)
	miBuildBundle = miBuildBundleAPK->Add(ML("Build &Bundle") & HK("BuildBundle"), "", "BuildBundle", @mClick, , , False)
	miBuildAPK = miBuildBundleAPK->Add(ML("Build &APK") & HK("BuildAPK"), "", "BuildAPK", @mClick, , , False)
	Var miGenerateSignedBundleAPK = miBuild->Add(ML("&Generate Signed Bundle / APK") & HK("GenerateSignedBundleAPK"), "", "GenerateSignedBundleAPK", @mClick)
	miGenerateSignedBundleAPK->Add(ML("Create Key Store") & HK("CreateKeyStore"), "", "CreateKeyStore", @mClick)
	miGenerateSignedBundleAPK->Add("-")
	miGenerateSignedBundle = miGenerateSignedBundleAPK->Add(ML("Generate Signed &Bundle") & HK("GenerateSignedBundle"), "", "GenerateSignedBundle", @mClick, , , False)
	miGenerateSignedAPK = miGenerateSignedBundleAPK->Add(ML("Generate Signed &APK") & HK("GenerateSignedAPK"), "", "GenerateSignedAPK", @mClick, , , False)
	miBuild->Add("-")
	miMake = miBuild->Add(ML("&Make") & HK("Make"), "Make", "Make", @mClick, , , False)
	miMakeClean = miBuild->Add(ML("Make Clea&n") & HK("MakeClean"), "", "MakeClean", @mClick, , , False)
	miBuild->Add("-")
	miBuild->Add(ML("&Parameters") & HK("Parameters"), "Parameters", "Parameters", @mClick)
	
	Var miDebug = mnuMain.Add(ML("&Debug"), "", "Debug")
	mnuUseDebugger = miDebug->Add(ML("&Use Debugger") & HK("UseDebugger"), "", "UseDebugger", @mClick, True)
	mnuUseProfiler = miDebug->Add(ML("Use &Profiler") & HK("UseProfiler"), "", "UseProfiler", @mClick, True)
	miDebug->Add("-")
	miStepInto = miDebug->Add(ML("Step &Into") & HK("StepInto", "F8"), "StepInto", "StepInto", @mClick, , , False)
	miStepOver = miDebug->Add(ML("Step &Over") & HK("StepOver", "Shift+F8"), "StepOver", "StepOver", @mClick, , , False)
	miStepOut = miDebug->Add(ML("Step O&ut") & HK("StepOut", "Ctrl+Shift+F8"), "StepOut", "StepOut", @mClick, , , False)
	miRunToCursor = miDebug->Add(ML("&Run To Cursor") & HK("RunToCursor", "Ctrl+F8"), "RunToCursor", "RunToCursor", @mClick, , , False)
	miDebug->Add("-")
	miGDBCommand = miDebug->Add(ML("&GDB Command") & HK("GDBCommand"), "", "GDBCommand", @mClick, , , False)
	miAddWatch = miDebug->Add(ML("&Add Watch") & HK("AddWatch"), "", "AddWatch", @mClick, , , False)
	miDebug->Add("-")
	miToggleBreakpoint = miDebug->Add(ML("&Toggle Breakpoint") & HK("Breakpoint", "F9"), "Breakpoint", "Breakpoint", @mClick, , , False)
	miBreakpointHitCount = miDebug->Add(ML("Breakpoint &Hit Count") & "..." & HK("BreakpointHitCount"), "", "BreakpointHitCount", @mClick)
	miBreakpointCondition = miDebug->Add(ML("Breakpoint &Condition") & "..." & HK("BreakpointCondition"), "", "BreakpointCondition", @mClick)
	miDebug->Add(ML("&Breakpoints") & "..." & HK("Breakpoints", "Ctrl+Alt+B"), "", "Breakpoints", @mClick)
	miDebug->Add(ML("Break on &Memory Address") & "..." & HK("BreakOnMemory"), "", "BreakOnMemory", @mClick)
	miDebug->Add(ML("Cancel Break on Variable") & HK("BreakOnVariableCancel"), "", "BreakOnVariableCancel", @mClick)
	miDebug->Add(ML("Call C&hain") & "..." & HK("CallChain"), "", "CallChain", @mClick)
	miDebug->Add(ML("&Attach to Process") & "..." & HK("AttachToProcess"), "", "AttachToProcess", @mClick)
	miClearAllBreakpoints = miDebug->Add(ML("&Clear All Breakpoints") & HK("ClearAllBreakpoints", "Ctrl+Shift+F9"), "", "ClearAllBreakpoints", @mClick, , , False)
	miDebug->Add("-")
	miSetNextStatement = miDebug->Add(ML("Set &Next Statement") & HK("SetNextStatement"), "SetNextStatement", "SetNextStatement", @mClick, , , False)
	miShowNextStatement = miDebug->Add(ML("Show Ne&xt Statement") & HK("ShowNextStatement"), "ShowNextStatement", "ShowNextStatement", @mClick, , , False)
	miApplyCodeChanges = miDebug->Add(ML("&Apply Code Changes") & HK("ApplyCodeChanges", "Alt+F10"), "", "ApplyCodeChanges", @mClick, , , False)
	
	Var miRun = mnuMain.Add(ML("&Run"), "", "Run")
	mnuStartWithCompile = miRun->Add(ML("Start With &Compile") & HK("StartWithCompile", "F5"), "StartWithCompile", "StartWithCompile", @mClick, , , False)
	mnuStart = miRun->Add(ML("&Start") & HK("Start", "Ctrl+F5"), "Start", "Start", @mClick, , , False)
	mnuBreak = miRun->Add(ML("&Break") & HK("Break", "Ctrl+Break"), "Break", "Break", @mClick, , , False)
	mnuEnd = miRun->Add(ML("&End") & HK("End"), "EndProgram", "End", @mClick, , , False)
	'Detach: the program runs on without the debugger (Integrated IDE Debugger)
	mnuDetach = miRun->Add(ML("&Detach") & HK("Detach"), "", "Detach", @mClick, , , False)
	#if defined(__NO_PROCESS_DEBUGGER__)
		mnuDetach->Visible = False
	#endif
	mnuRestart = miRun->Add(ML("&Restart") & HK("Restart", "Shift+F5"), "", "Restart", @mClick, , , False)
	
	miXizmat = mnuMain.Add(ML("Servi&ce"), "", "Service")
	miAddProcedure = miXizmat->Add(ML("Add &Procedure") & "..." & HK("AddProcedure"), "", "AddProcedure", @mClick, , , False)
	miAddType = miXizmat->Add(ML("Add &Type") & "..." & HK("AddType"), "", "AddType", @mClick, , , False)
	miAddVariable = miXizmat->Add(ML("Add &Variable") & "..." & HK("AddVariable"), "", "AddVariable", @mClick, , , False)
	miAddTypeDeclares = miXizmat->Add(ML("Add Declarations of Type Members") & "..." & HK("AddTypeDeclares"), "", "AddTypeDeclares", @mClick, , , False)
	miAddProcedureDeclares = miXizmat->Add(ML("Add Declarations of Procedures") & "..." & HK("AddProcedureDeclares"), "", "AddProcedureDeclares", @mClick, , , False)
	miMoveProcedures = miXizmat->Add(ML("Move Procedures") & "..." & HK("MoveProcedures"), "", "MoveProcedures", @mClick, , , False)
	miXizmat->Add("-")
	miXizmat->Add(ML("&Add-Ins") & "..." & HK("AddIns"), "", "AddIns", @mClick)
	miXizmat->Add("-")
	miXizmat->Add(ML("&Tools") & "..." & HK("Tools"), "", "Tools", @mClick)
	#if Not defined(__USE_WASM__) AndAlso Not defined(__USE_JNI__)
		'The Web IDE in the browser, which compiles with this IDE (StartWebIDEServer)
		miXizmat->Add(ML("&Web IDE Server"), "", "WebIDEServer", @mClick)
	#endif
	miXizmat->Add("-")
	Dim As My.Sys.Drawing.BitmapType Bitm
	Dim As WString * 1024 Buff
	Dim As MenuItem Ptr mi
	Dim As UserToolType Ptr tt
	Dim As UString ToolsINI, LegacyToolsINI
	#ifdef __USE_GTK__
		ToolsINI = GetUserDataPath("Tools/ToolsX.ini")
		LegacyToolsINI = ExePath & "/Tools/ToolsX.ini"
	#else
		ToolsINI = GetUserDataPath("Tools/Tools.ini")
		LegacyToolsINI = ExePath & "/Tools/Tools.ini"
	#endif
	If ToolsINI = "" Then
		ToolsINI = LegacyToolsINI
	ElseIf Not FileExists(ToolsINI) AndAlso FileExists(LegacyToolsINI) Then
		If Not CopyFileToPath(LegacyToolsINI, ToolsINI) Then MsgBox "Unable to migrate tools configuration to: " & ToolsINI
	End If
	If FileExists(ToolsINI) Then
		Dim As Integer Fn = FreeFile_
		Open ToolsINI For Input Encoding "utf8" As #Fn
		Do Until EOF(Fn)
			Line Input #Fn, Buff
			If StartsWith(Buff, "Path=") Then
				tt = _New( UserToolType)
				tt->Path = Mid(Buff, 6)
				Tools.Add tt
			ElseIf tt <> 0 Then
				If StartsWith(Buff, "Name=") Then
					tt->Name = Mid(Buff, 6)
				ElseIf StartsWith(Buff, "Parameters=") Then
					tt->Parameters = Mid(Buff, 12)
				ElseIf StartsWith(Buff, "WorkingFolder=") Then
					tt->WorkingFolder = Mid(Buff, 15)
				ElseIf StartsWith(Buff, "Accelerator=") Then
					tt->Accelerator = Mid(Buff, 13)
					'The icon of the program of the tool (Windows)
					#ifdef __USE_WINAPI__
						Dim As HICON IcoHandle
						ExtractIconEx(GetFullPath(tt->Path), NULL, NULL, @IcoHandle, 1)
						Bitm = IcoHandle
						DestroyIcon IcoHandle
					#endif
					mi = miXizmat->Add(tt->Name & !"\t" & tt->Accelerator, Bitm, "Tools", @mClickTool)
					#ifndef __USE_WIN32_COMPAT__
						Bitm.Handle = 0
					#endif
					mi->Tag = tt
				ElseIf StartsWith(Buff, "LoadType=") Then
					tt->LoadType = Cast(LoadTypes, Val(Mid(Buff, 10)))
				ElseIf StartsWith(Buff, "WaitComplete=") Then
					tt->WaitComplete = Cast(Boolean, Mid(Buff, 14))
				End If
			End If
		Loop
		CloseFile_(Fn)
	End If
	miXizmat->Add("-")
	miXizmat->Add(ML("&Options") & HK("Options"), "Tools", "Options", @mClick)
	
	miWindow = mnuMain.Add(ML("&Window"), "", "Window")
	mnuSplitHorizontally = miWindow->Add(ML("Split &Horizontally") & HK("SplitHorizontally"), "", "SplitHorizontally", @mClick, True, , False)
	mnuSplitVertically = miWindow->Add(ML("Split &Vertically") & HK("SplitVertically"), "", "SplitVertically", @mClick, True, , False)
	mnuWindowSeparator = miWindow->Add("-")
	mnuWindowSeparator->Visible = False
	
	Var miHelp = mnuMain.Add(ML("&Help"), "", "Help")
	miHelp->Add(ML("&Content") & HK("Content", "F1"), "Book", "Content", @mClick)
	miHelps = miHelp->Add(ML("&Others"), "", "Others")
	Dim As WString * 1024 sTmp2
	For i As Integer = 0 To pHelps->Count - 1
		sTmp = pHelps->Item(i)->Key 'iniSettings.ReadString("Helps", "Version_" & WStr(i), "")
		sTmp2 = pHelps->Item(i)->Text 'iniSettings.ReadString("Helps", "Path_" & WStr(i), "")
		If Trim(sTmp) <> "" Then
			miHelps->Add(Trim(sTmp) & HK(sTmp), sTmp2, sTmp, @mClickHelp)
		End If
	Next
	miHelp->Add("-")
	miHelp->Add(ML("FreeBasic WiKi") & HK("FreeBasicWiKi"), "Book", "FreeBasicWiKi", @mClick)
	miHelp->Add(ML("FreeBasic Forums") & HK("FreeBasicForums"), "Forum", "FreeBasicForums", @mClick)
	Var miGitHub = miHelp->Add(ML("GitHub"))
	miGitHub->Add(ML("FreeBasic Repository") & HK("FreeBasicRepository"), "", "FreeBasicRepository", @mClick)
	miGitHub->Add("-")
	miGitHub->Add(ML("VisualFBEditor Repository") & HK("VisualFBEditorRepository"), "", "VisualFBEditorRepository", @mClick)
	miGitHub->Add(ML("VisualFBEditor WiKi") & HK("VisualFBEditorWiKi"), "Book", "VisualFBEditorWiKi", @mClick)
	miGitHub->Add(ML("VisualFBEditor Discussions") & HK("VisualFBEditorDiscussions"), "Forum", "VisualFBEditorDiscussions", @mClick)
	miGitHub->Add("-")
	miGitHub->Add(ML("MyFbFramework Repository") & HK("MyFbFrameworkRepository"), "", "MyFbFrameworkRepository", @mClick)
	miGitHub->Add(ML("MyFbFramework WiKi") & HK("MyFbFrameworkWiKi"), "Book", "MyFbFrameworkWiKi", @mClick)
	miGitHub->Add(ML("MyFbFramework Discussions") & HK("MyFbFrameworkDiscussions"), "Forum", "MyFbFrameworkDiscussions", @mClick)
	miHelp->Add("-")
	miHelp->Add(ML("Tip of the Day"), "Book", "TipoftheDay", @mClick)
	miHelp->Add("-")
	miHelp->Add(ML("&About") & HK("About"), "About", "About", @mClick)
	
	'mnuForm.ImagesList = @imgList '<m>
	mnuForm.Add(ML("Cu&t"), "Cut", "Cut", @mClick)
	mnuForm.Add(ML("&Copy"), "Copy", "Copy", @mClick)
	mnuForm.Add(ML("&Paste"), "Paste", "Paste", @mClick)
	
	'mnuTabs.ImagesList = @imgList '<m>
	miTabSetAsMain = mnuTabs.Add(ML("&Set as Main"), "", "SetAsMain", @mClick)
	miTabReloadHistoryCode = mnuTabs.Add(ML("&Reload History Code"), "", "ReloadHistoryCode", @mClick)
	mnuTabs.Add("-")
	mnuTabs.Add(ML("&Close"), "Close", "Close", @mClick)
	mnuTabs.Add(ML("Close All Without Current"), "", "CloseAllWithoutCurrent", @mClick)
	mnuTabs.Add(ML("Close &All"), "", "CloseAll", @mClick)
	mnuTabs.Add("-")
	mnuTabs.Add(ML("Split Up"), "", "SplitUp", @mClick)
	mnuTabs.Add(ML("Split Down"), "", "SplitDown", @mClick)
	mnuTabs.Add(ML("Split Left"), "", "SplitLeft", @mClick)
	mnuTabs.Add(ML("Split Right"), "", "SplitRight", @mClick)
	mnuTabs.Add("-")
	mnuTabs.Add(ML("Split &Horizontally"), "", "SplitHorizontally", @mClick)
	mnuTabs.Add(ML("Split &Vertically"), "", "SplitVertically", @mClick)
	
	'mnuVars.ImagesList = @imgList '<m>
	mnuVars.Add(ML("Variable Dump"), "", "VariableDump", @mClick)
	mnuVars.Add(ML("Pointed data Dump"), "", "PointedDataDump", @mClick)
	mnuVars.Add("-")
	mnuVars.Add(ML("Show String"), "", "ShowString", @mClick)
	mnuVars.Add(ML("Show/Expand Variable"), "", "ShowExpandVariable", @mClick)
	mnuVars.Add(ML("Edit Value") & "...", "", "EditValue", @mClick)
	mnuVars.Add("-")
	mnuVars.Add(ML("Break on Variable Change"), "", "BreakOnVariable", @mClick)
	mnuVars.Add(ML("Break on Variable Value") & "...", "", "BreakOnVariableValue", @mClick)
	mnuVars.Add(ML("Cancel Break on Variable"), "", "BreakOnVariableCancel", @mClick)
	mnuVars.Add("-")
	mnuVars.Add(ML("Change Array Index") & "...", "", "ChangeArrayIndex", @mClick)
	mnuVars.Add(ML("Track Array Index") & "...", "", "TrackArrayIndex", @mClick)
	mnuVars.Add(ML("Stop Array Tracking"), "", "StopArrayTracking", @mClick)

	mnuMemory.Add(ML("Edit Memory") & "...", "", "EditMemory", @mClick)
	mnuMemory.Add(ML("Go to Address") & "...", "", "GoToAddress", @mClick)
	mnuMemory.Add(ML("Refresh"), "", "RefreshMemory", @mClick)
	
	'The menu of Show/Expand Variable: the commands of Locals (of Watches for a watch, DbgViewVariableCommand)
	mnuShowExpand.Add(ML("Variable Dump"), "", "VariableDump", @mClick)
	mnuShowExpand.Add(ML("Pointed data Dump"), "", "PointedDataDump", @mClick)
	mnuShowExpand.Add("-")
	mnuShowExpand.Add(ML("Show String"), "", "ShowString", @mClick)
	mnuShowExpand.Add(ML("Show/Expand Variable"), "", "ShowExpandVariable", @mClick)
	mnuShowExpand.Add(ML("Edit Value") & "...", "", "EditValue", @mClick)
	mnuShowExpand.Add("-")
	mnuShowExpand.Add(ML("Break on Variable Change"), "", "BreakOnVariable", @mClick)
	mnuShowExpand.Add(ML("Break on Variable Value") & "...", "", "BreakOnVariableValue", @mClick)
	mnuShowExpand.Add(ML("Cancel Break on Variable"), "", "BreakOnVariableCancel", @mClick)
	mnuShowExpand.Add("-")
	mnuShowExpand.Add(ML("Change Array Index") & "...", "", "ChangeArrayIndex", @mClick)
	mnuShowExpand.Add(ML("Track Array Index") & "...", "", "TrackArrayIndex", @mClick)
	mnuShowExpand.Add(ML("Stop Array Tracking"), "", "StopArrayTracking", @mClick)
	mnuShowExpand.OnPopup = @DbgViewShowExpandMenu_Popup
	mnuVars.OnPopup = @DbgViewVarsMenu_Popup
	mnuWatch.OnPopup = @DbgViewVarsMenu_Popup

	mnuWatch.Add(ML("Memory Dump"), "", "MemoryDumpWatch", @mClick)
	mnuWatch.Add("-")
	mnuWatch.Add(ML("Show String"), "", "ShowStringWatch", @mClick)
	mnuWatch.Add(ML("Show/Expand Variable"), "", "ShowExpandVariableWatch", @mClick)
	mnuWatch.Add(ML("Edit Value") & "...", "", "EditValueWatch", @mClick)
	mnuWatch.Add("-")
	mnuWatch.Add(ML("Break on Variable Change"), "", "BreakOnVariableWatch", @mClick)
	mnuWatch.Add(ML("Break on Variable Value") & "...", "", "BreakOnVariableValueWatch", @mClick)
	mnuWatch.Add(ML("Cancel Break on Variable"), "", "BreakOnVariableCancelWatch", @mClick)
	
	mnuProblems.Add(ML("Copy"), "", "ProblemsCopy", @mClick)
	mnuProblems.Add(ML("Copy All"), "", "ProblemsCopyAll", @mClick)
	
	mnuProcedures.Add(ML("Locate procedure (source)"), "", "LocateProcedure", @mClick)
	mnuProcedures.Add(ML("Toggle sort by module or by procedure"), "", "ToggleSort", @mClick)
	mnuProcedures.Add("-")
	mnuProcedures.Add(ML("Enable/disable"), "", "EnableDisable", @mClick)
	
	'mnuExplorer.ImagesList = @imgList '<m>
	miSetAsMain = mnuExplorer.Add(ML("&Set As Main"), "", "SetAsMain", @mClick)
	miClearStartUp = mnuExplorer.Add(ML("&Clear Start Up"), "", "ClearStartUp", @mClick)
	mnuExplorer.Add("-")
	Var miAdd = mnuExplorer.Add(ML("&Add"), "Add", "Add", @mClick)
	miAdd->Add(ML("Add &Form"), "Form", "AddForm", @mClick)
	miAdd->Add(ML("Add &Report"), "Report", "AddReport", @mClick)
	miAdd->Add(ML("Add &Module"), "Module", "AddModule", @mClick)
	miAdd->Add(ML("Add &Include File"), "File", "AddIncludeFile", @mClick)
	miAdd->Add(ML("Add &User Control"), "UserControl", "AddUserControl", @mClick)
	miAdd->Add(ML("Add &Resource File"), "Resource", "AddResourceFile", @mClick)
	miAdd->Add(ML("Add Ma&nifest File"), "File", "AddManifestFile", @mClick)
	miAdd->Add(ML("Add From Templates") & "...", "", "AddFromTemplates", @mClick)
	miAdd->Add(ML("Add Files") & "...", "", "AddFilesToProject", @mClick)
	miExplorerRename = mnuExplorer.Add(ML("Rename"), "", "Rename", @mClick, , , False)
	miRemoveFiles = mnuExplorer.Add(ML("&Remove"), "Remove", "RemoveFileFromProject", @mClick)
	miExplorerDeleteFile = mnuExplorer.Add(ML("Delete File from Disk") & "...", "", "DeleteFileFromDisk", @mClick, , , False)
	mnuExplorer.Add("-")
	miExplorerOpenProjectFolder = mnuExplorer.Add(ML("Open Project Folder"), "", "OpenProjectFolder", @mClick, , , False)
	miExplorerCloseProject = mnuExplorer.Add(ML("Close Project"), "", "CloseProject", @mClick, , , False)
	mnuExplorer.Add("-")
	miExplorerProjectProperties = mnuExplorer.Add(ML("Project &Properties") & "...", "", "ProjectProperties", @mClick, , , False)
	
	'txtCommands.Left = 300
	'txtCommands.AnchorRight = asAnchor
	'cboCommands.ImagesList = @imgList
	'txtCommands.Style = cbDropDown
	'txtCommands.Align = 3
	'txtCommands.Items.Add "fdfd"
	
	tbStandard.Name = "Standard"
	tbStandard.ImagesList = @imgList
	tbStandard.HotImagesList = @imgList
	'tbStandard.DisabledImagesList = @imgListD
	'	#ifdef __USE_GTK__
	'		tbStandard.Align = 3
	'	#endif
	tbStandard.Flat = True
	tbStandard.List = True
	tbStandard.Buttons.Add tbsAutosize, "New", , @mClick, "New", , ML("New") & HK("New", "Ctrl+N", True), True
	tbStandard.Buttons.Add , "Open", , @mClick, "Open", , ML("Open") & HK("Open", "Ctrl+O", True), True
	tbtSave = tbStandard.Buttons.Add(, "Save", , @mClick, "Save", , ML("Save") & "..." & HK("Save", "Ctrl+S", True), True, ToolButtonState.tstNone)
	tbtSaveAll = tbStandard.Buttons.Add(, "SaveAll", , @mClick, "SaveAll", , ML("Save &All") & HK("SaveAll", "Ctrl+Alt+Shift+S", True), True, ToolButtonState.tstNone)
	tbStandard.Buttons.Add tbsSeparator
	tbtUndo = tbStandard.Buttons.Add(, "Undo", , @mClick, "Undo", , ML("Undo") & HK("Undo", "Ctrl+Z", True), True, ToolButtonState.tstNone)
	tbtRedo = tbStandard.Buttons.Add(, "Redo", , @mClick, "Redo", , ML("Redo") & HK("Redo", "Ctrl+Shift+Z", True), True, ToolButtonState.tstNone)
	tbStandard.Buttons.Add tbsSeparator
	tbtCut = tbStandard.Buttons.Add(, "Cut", , @mClick, "Cut", , ML("Cut") & HK("Cut", "Ctrl+X", True), True, ToolButtonState.tstNone)
	tbtCopy = tbStandard.Buttons.Add(, "Copy", , @mClick, "Copy", , ML("Copy") & HK("Copy", "Ctrl+C", True), True, ToolButtonState.tstNone)
	tbtPaste = tbStandard.Buttons.Add(, "Paste", , @mClick, "Paste", , ML("Paste") & HK("Paste", "Ctrl+V", True), True, ToolButtonState.tstNone)
	tbStandard.Buttons.Add tbsSeparator
	tbtFind = tbStandard.Buttons.Add(, "Find", , @mClick, "Find", , ML("Find") & HK("Find", "Ctrl+F", True), True, ToolButtonState.tstNone)
	tbStandard.Buttons.Add tbsSeparator
	tbStandard.Buttons.Add(, "DarkMode", , @mClick, "DarkMode", , ML("Dark Mode") & HK("DarkMode"), True)
	tbtUseDirect2D = tbStandard.Buttons.Add(tbsCheck, "UseDirect2D", , @mClick, "UseDirect2D", , ML("Use Direct2D (For Windows)") & HK("UseDirect2D"), True)
	Var b = UseDirect2D
	tbtUseDirect2D->Checked = UseDirect2D
	UseDirect2D = b
	'tbStandard.Buttons.Add tbsSeparator
	tbEdit.Name = "Edit"
	tbEdit.ImagesList = @imgList
	tbEdit.HotImagesList = @imgList
	'tbEdit.DisabledImagesList = @imgListD
	'	#ifdef __USE_GTK__
	'		tbEdit.Align = 3
	'	#endif
	tbEdit.Flat = True
	tbEdit.List = True
	tbtFormat = tbEdit.Buttons.Add(, "Format", , @mClick, "Format", , ML("Format") & HK("Format", "Ctrl+Tab", True), True, ToolButtonState.tstNone)
	tbtUnformat = tbEdit.Buttons.Add(, "Unformat", , @mClick, "Unformat", , ML("Unformat") & HK("Unformat", "Shift+Ctrl+Tab", True), True, ToolButtonState.tstNone)
	tbEdit.Buttons.Add tbsSeparator
	tbtSingleComment = tbEdit.Buttons.Add(, "Comment", , @mClick, "SingleComment", , ML("Single comment") & HK("SingleComment", "Ctrl+I", True), True, ToolButtonState.tstNone)
	tbtBlockComment = tbEdit.Buttons.Add(, "BlockComment", , @mClick, "BlockComment", , ML("Block comment") & HK("BlockComment", "Ctrl+Alt+I", True), True, ToolButtonState.tstNone)
	tbtUncommentBlock = tbEdit.Buttons.Add(, "UnComment", , @mClick, "UnComment", , ML("UnComment") & HK("UnComment", "Shift+Ctrl+I", True), True, ToolButtonState.tstNone)
	tbEdit.Buttons.Add tbsSeparator
	tbtCompleteWord = tbEdit.Buttons.Add(, "CompleteWord", , @mClick, "CompleteWord", , ML("Complete Word") & HK("CompleteWord", "Ctrl+Space", True), True, ToolButtonState.tstNone)
	tbtParameterInfo = tbEdit.Buttons.Add(, "ParameterInfo", , @mClick, "ParameterInfo", , ML("Parameter Info") & HK("ParameterInfo", "Ctrl+J", True), True)
	tbEdit.Buttons.Add tbsSeparator
	tbtSyntaxCheck = tbEdit.Buttons.Add(, "SyntaxCheck", , @mClick, "SyntaxCheck", , ML("Syntax Check"), True, ToolButtonState.tstNone)
	tbtSuggestions = tbEdit.Buttons.Add(, "Suggestions", , @mClick, "Suggestions", , ML("Suggestions"), True, ToolButtonState.tstNone)
	Var tbButton = tbEdit.Buttons.Add(tbsWholeDropdown, "List", , @mClick, "Try", ML("Error Handling"), ML("Error Handling"), True)
	'tbButton->DropDownMenu.ImagesList = @imgList
	dmiNumbering = tbButton->DropDownMenu.Add(ML("Numbering"), "Numbering", "NumberOn", @mClick, , , False)
	dmiMacroNumbering = tbButton->DropDownMenu.Add(ML("Macro numbering"), "", "MacroNumberOn", @mClick, , , False)
	dmiRemoveNumbering = tbButton->DropDownMenu.Add(ML("Remove Numbering"), "", "NumberOff", @mClick, , , False)
	tbButton->DropDownMenu.Add "-"
	dmiPreprocessorNumbering = tbButton->DropDownMenu.Add(ML("Preprocessor Numbering"), "Numbering", "PreprocessorNumberOn", @mClick, , , False)
	dmiRemovePreprocessorNumbering = tbButton->DropDownMenu.Add(ML("Remove Preprocessor Numbering"), "", "PreprocessorNumberOff", @mClick, , , False)
	tbButton->DropDownMenu.Add "-"
	dmiProcedureNumbering = tbButton->DropDownMenu.Add(ML("Procedure numbering"), "Numbering", "ProcedureNumberOn", @mClick, , , False)
	dmiProcedureMacroNumbering = tbButton->DropDownMenu.Add(ML("Procedure macro numbering"), "", "ProcedureMacroNumberOn", @mClick, , , False)
	dmiRemoveProcedureNumbering = tbButton->DropDownMenu.Add(ML("Remove Procedure numbering"), "", "ProcedureNumberOff", @mClick, , , False)
	tbButton->DropDownMenu.Add "-"
	dmiModuleMacroNumbering = tbButton->DropDownMenu.Add(ML("Module macro numbering"), "Numbering", "ModuleMacroNumberOn", @mClick, , , False)
	dmiModuleMacroNumberingStartsOfProcedures = tbButton->DropDownMenu.Add(ML("Module macro numbering: Starts of procedures"), "", "ModuleMacroNumberOnStartsOfProcs", @mClick, , , False)
	dmiRemoveModuleNumbering = tbButton->DropDownMenu.Add(ML("Remove Module numbering"), "", "ModuleNumberOff", @mClick, , , False)
	tbButton->DropDownMenu.Add "-"
	dmiModulePreprocessorNumbering = tbButton->DropDownMenu.Add(ML("Module preprocessor numbering"), "Numbering", "ModulePreprocessorNumberOn", @mClick, , , False)
	dmiRemoveModulePreprocessorNumbering = tbButton->DropDownMenu.Add(ML("Remove Module preprocessor numbering"), "", "ModulePreprocessorNumberOff", @mClick, , , False)
	tbButton->DropDownMenu.Add "-"
	'dmiOnErrorResumeNext = tbButton->DropDownMenu.Add("On Error Resume Next", "", "OnErrorResumeNext", @mClick, , , False)
	dmiOnErrorGoto = tbButton->DropDownMenu.Add("On Error Goto ...", "", "OnErrorGoto", @mClick, , , False)
	dmiOnErrorGotoResumeNext = tbButton->DropDownMenu.Add("On Error Goto ... Resume Next", "", "OnErrorGotoResumeNext", @mClick, , , False)
	dmiOnLocalErrorGoto = tbButton->DropDownMenu.Add("On Local Error Goto ...", "", "OnLocalErrorGoto", @mClick, , , False)
	dmiOnLocalErrorGotoResumeNext = tbButton->DropDownMenu.Add("On Local Error Goto ... Resume Next", "", "OnLocalErrorGotoResumeNext", @mClick, , , False)
	dmiRemoveErrorHandling = tbButton->DropDownMenu.Add(ML("Remove Error Handling"), "", "RemoveErrorHandling", @mClick, , , False)
	'tbStandard.Buttons.Add tbsSeparator
	tbBuild.Name = "Build"
	tbBuild.ImagesList = @imgList
	tbBuild.HotImagesList = @imgList
	'tbBuild.DisabledImagesList = @imgListD
	'	#ifdef __USE_GTK__
	'		tbBuild.Align = 3
	'	#endif
	tbBuild.Flat = True
	tbBuild.List = True
	tbtUseDebugger = tbBuild.Buttons.Add(Cast(ToolButtonStyle, tbsCheck Or tbsAutosize), "UseDebugger", , @mClick, "TBUseDebugger", , ML("Use Debugger"), True)
	tbtCompile = tbBuild.Buttons.Add(, "Compile", , @mClick, "Compile", , ML("Compile") & HK("Compile", "Ctrl+F9", True), True, ToolButtonState.tstNone)
	Var tbMake = tbBuild.Buttons.Add(Cast(ToolButtonStyle, tbsAutosize Or tbsWholeDropdown), "Make", , @mClick, "Make", , ML("Make"), True)
	dmiMake = tbMake->DropDownMenu.Add("Make", "", "Make", @mClick, , , False)
	dmiMakeClean = tbMake->DropDownMenu.Add("Make clean", "", "MakeClean", @mClick, , , False)
	tbBuild.Buttons.Add , "Parameters", , @mClick, "Parameters", , ML("Parameters"), True
	tbBuild.Name = "Build"
	tbBuild.ImagesList = @imgList
	tbBuild.HotImagesList = @imgList
	'tbBuild.DisabledImagesList = @imgListD
	'	#ifdef __USE_GTK__
	'		tbBuild.Align = 3
	'	#endif
	tbDebug.Name = "Run"
	tbDebug.ImagesList = @imgList
	tbDebug.HotImagesList = @imgList
	tbDebug.Flat = True
	tbDebug.List = True
	tbtStepInto = tbDebug.Buttons.Add(, "StepInto", , @mClick, "StepInto", , ML("Step Into") & HK("StepInto", "F8", True), True)
	tbtStepOver = tbDebug.Buttons.Add(, "StepOver", , @mClick, "StepOver", , ML("Step Over") & HK("StepOver", "Shift+F8", True), True)
	tbtStepOut = tbDebug.Buttons.Add(, "StepOut", , @mClick, "StepOut", , ML("Step Out") & HK("StepOut", "Ctrl+Shift+F8", True), True)
	tbtRunToCursor = tbDebug.Buttons.Add(, "RunToCursor", , @mClick, "RunToCursor", , ML("Run To Cursor") & HK("RunToCursor", "Ctrl+F8", True), True)
	tbDebug.Buttons.Add tbsSeparator
	tbtToggleBreakpoint = tbDebug.Buttons.Add(, "Breakpoint", , @mClick, "ToggleBreakpoint", , ML("Toggle Breakpoint") & HK("ToggleBreakpoint", "F9", True), True)
	tbDebug.Buttons.Add tbsSeparator
	tbtSetNextStatement = tbDebug.Buttons.Add(, "SetNextStatement", , @mClick, "SetNextStatement", , ML("Set Next Statement") & HK("SetNextStatement", , True), True)
	tbtToggleBreakpoint = tbDebug.Buttons.Add(, "ShowNextStatement", , @mClick, "ShowNextStatement", , ML("Show Next Statement") & HK("ShowNextStatement", , True), True)
	'tbStandard.Buttons.Add tbsSeparator
	tbRun.Name = "Run"
	tbRun.ImagesList = @imgList
	tbRun.HotImagesList = @imgList
	'tbRun.DisabledImagesList = @imgListD
	'	#ifdef __USE_GTK__
	'		tbRun.Align = 3
	'	#endif
	tbRun.Flat = True
	tbRun.List = True
	tbtStartWithCompile = tbRun.Buttons.Add( , "StartWithCompile", , @mClick, "StartWithCompile", , ML("Start With Compile") & HK("StartWithCompile", "F5", True), True, ToolButtonState.tstNone)
	tbtStart = tbRun.Buttons.Add( , "Start", , @mClick, "Start", , ML("Start") & HK("Start", "Ctrl+F5", True), True, ToolButtonState.tstNone)
	tbtBreak = tbRun.Buttons.Add( , "Break", , @mClick, "Break", , ML("Break") & HK("Break", "Ctrl+Pause", True), True, ToolButtonState.tstNone)
	tbtEnd = tbRun.Buttons.Add( , "EndProgram", , @mClick, "End", , ML("End"), True, ToolButtonState.tstNone)
	'tbStandard.Buttons.Add tbsSeparator
	tbProject.Name = "Run"
	tbProject.ImagesList = @imgList
	tbProject.HotImagesList = @imgList
	'tbProject.DisabledImagesList = @imgListD
	'	#ifdef __USE_GTK__
	'		tbProject.Align = 3
	'	#endif
	tbProject.Flat = True
	tbProject.List = True
	tbtNotSetted = tbProject.Buttons.Add(Cast(ToolButtonStyle, tbsAutosize Or tbsCheckGroup), "NotSetted", , @mClick, "NotSetted", , ML("Not Setted"), True)
	tbtConsole = tbProject.Buttons.Add(Cast(ToolButtonStyle, tbsAutosize Or tbsCheckGroup), "Console", , @mClick, "Console", , ML("Console"), True)
	tbtGUI = tbProject.Buttons.Add(Cast(ToolButtonStyle, tbsAutosize Or tbsCheckGroup), "Form", , @mClick, "GUI", , ML("GUI"), True)
	tbProject.Buttons.Add tbsSeparator
	#ifdef __USE_GTK__
		tbt32Bit = tbProject.Buttons.Add(tbsCheckGroup, "B32", , @mClick, "B32", , ML("32-bit"), True)
		tbt64Bit = tbProject.Buttons.Add(tbsCheckGroup, "B64", , @mClick, "B64", , ML("64-bit"), True)
	#else
		tbt32Bit = tbProject.Buttons.Add(Cast(ToolButtonStyle, tbsAutosize Or tbsCheckGroup), "B32", , @mClick, "B32", , ML("32-bit"), True)
		tbt64Bit = tbProject.Buttons.Add(Cast(ToolButtonStyle, tbsAutosize Or tbsCheckGroup), "B64", , @mClick, "B64", , ML("64-bit"), True)
	#endif
	#ifdef __FB_64BIT__
		tbt64Bit->Checked = True
	#else
		tbt32Bit->Checked = True
	#endif
	tbProject.Buttons.Add tbsSeparator
	tbtUseDefine = tbProject.Buttons.Add(Cast(ToolButtonStyle, tbsWholeDropdown Or tbsAutosize), "Apply", , @mClick, "Use", ML("Use") & ": " & ML("Default"), ML("Use"), True)
	tbButton = tbtUseDefine
	Var mnuDefault = tbButton->DropDownMenu.Add(ML("Default"), "", "Default:", @mClickUseDefine, True)
	tbButton->DropDownMenu.Add "-"
	Var mnuWinAPI = tbButton->DropDownMenu.Add("WinAPI", "", "WinAPI", @mClickUseDefine)
	Var mnuDefaultWinAPI = mnuWinAPI->Add(ML("Default"), "", "DefaultWinAPI:__USE_WINAPI__", @mClickUseDefine, True)
	mnuWinAPI->Add "-"
	mnuWinAPI->Add "Windows NT 4.0", "", "WindowsNT4:__USE_WINAPI__ -d _WIN32_WINNT=&h0400", @mClickUseDefine, True
	mnuWinAPI->Add "Windows 2000", "", "Windows2000:__USE_WINAPI__ -d _WIN32_WINNT=&h0500", @mClickUseDefine, True
	mnuWinAPI->Add "Windows XP", "", "WindowsXP:__USE_WINAPI__ -d _WIN32_WINNT=&h0501", @mClickUseDefine, True
	mnuWinAPI->Add "Windows Server 2003", "", "WindowsServer2003:__USE_WINAPI__ -d _WIN32_WINNT=&h0502", @mClickUseDefine, True
	mnuWinAPI->Add "Windows Vista", "", "WindowsVista:__USE_WINAPI__ -d _WIN32_WINNT=&h0600", @mClickUseDefine, True
	mnuWinAPI->Add "Windows Server 2008", "", "WindowsServer2008:__USE_WINAPI__ -d _WIN32_WINNT=&h0600", @mClickUseDefine, True
	mnuWinAPI->Add "Windows 7", "", "Windows7:__USE_WINAPI__ -d _WIN32_WINNT=&h0601", @mClickUseDefine, True
	mnuWinAPI->Add "Windows 8", "", "Windows8:__USE_WINAPI__ -d _WIN32_WINNT=&h0602", @mClickUseDefine, True
	mnuWinAPI->Add "Windows 8.1", "", "Windows8_1:__USE_WINAPI__ -d _WIN32_WINNT=&h0603", @mClickUseDefine, True
	mnuWinAPI->Add "Windows 10", "", "Windows10:__USE_WINAPI__ -d _WIN32_WINNT=&h0A00", @mClickUseDefine, True
	Var mnuGTK = tbButton->DropDownMenu.Add("GTK", "", "GTK", @mClickUseDefine)
	mnuGTK->Add ML("Default"), "", "Default:__USE_GTK__", @mClickUseDefine, True
	mnuGTK->Add "-"
	mnuGTK->Add "GTK2", "", "GTK2:__USE_GTK__ -d __USE_GTK2__", @mClickUseDefine, True
	mnuGTK->Add "GTK3", "", "GTK3:__USE_GTK__ -d __USE_GTK3__", @mClickUseDefine, True
	mnuGTK->Add "GTK4", "", "GTK4:__USE_GTK__ -d __USE_GTK4__", @mClickUseDefine, True
	Var mnuJNI = tbButton->DropDownMenu.Add("JNI", "", "JNI", @mClickUseDefine)
	mnuJNI->Add ML("Default"), "", "Default:__USE_JNI__", @mClickUseDefine, True
	mnuJNI->Add "-"
	mnuJNI->Add "Android GUI", "", "AndroidGUI:__USE_JNI__ -d __USE_ANDROIDGUI__", @mClickUseDefine, True
	mnuJNI->Add "Native GUI", "", "NativeGUI:__USE_JNI__ -d __USE_NATIVEGUI__", @mClickUseDefine, True
	Var mnuWASM = tbButton->DropDownMenu.Add("WASM", "", "WASM:__USE_WASM__ -target js-asmjs -r", @mClickUseDefine)
	'macOS and iOS: the programs of the IDE on the Mac (iOS: in the Simulator)
	tbButton->DropDownMenu.Add "Cocoa", "", "Cocoa:__USE_COCOA__", @mClickUseDefine, True
	tbButton->DropDownMenu.Add "UIKit (iOS)", "", "UIKit:__USE_UIKIT__", @mClickUseDefine, True
	mnuDefault->Checked = True
	miUseDefine = mnuDefault
	tbtUseGen = tbProject.Buttons.Add(Cast(ToolButtonStyle, tbsWholeDropdown Or tbsAutosize), "Apply", , @mClick, "Gen", ML("Backend") & ": " & ML("Default"), ML("Backend") & " (-gen)", True)
	tbButton = tbtUseGen
	Var mnuGenDefault = tbButton->DropDownMenu.Add(ML("Default"), "", "GenDefault:", @mClickUseGen, True)
	tbButton->DropDownMenu.Add "-"
	tbButton->DropDownMenu.Add "GAS", "", "GenGAS:gas", @mClickUseGen, True
	tbButton->DropDownMenu.Add "GCC", "", "GenGCC:gcc", @mClickUseGen, True
	tbButton->DropDownMenu.Add "LLVM", "", "GenLLVM:llvm", @mClickUseGen, True
	tbButton->DropDownMenu.Add "CLANG", "", "GenCLANG:clang", @mClickUseGen, True
	mnuGenDefault->Checked = True
	miUseGen = mnuGenDefault
	tbProject.Buttons.Add tbsSeparator
	tbButton = tbProject.Buttons.Add(tbsCustom)
	tbButton->Width = 170
	tbButton->Child = @cboBuildConfiguration
	tbFormat.Name = "Format"
	tbFormat.ImagesList = @imgList
	tbFormat.HotImagesList = @imgList
	tbFormat.Flat = True
	tbFormat.List = True
	tbtAlignLefts = tbFormat.Buttons.Add(, "AlignLefts", , @mClick, "AlignLefts", , ML("Align Lefts"), True)
	tbtAlignCenters = tbFormat.Buttons.Add(, "AlignCenters", , @mClick, "AlignCenters", , ML("Align Centers"), True)
	tbtAlignRights = tbFormat.Buttons.Add(, "AlignRights", , @mClick, "AlignRights", , ML("Align Rights"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtAlignTops = tbFormat.Buttons.Add(, "AlignTops", , @mClick, "AlignTops", , ML("Align Tops"), True)
	tbtAlignMiddles = tbFormat.Buttons.Add(, "AlignMiddles", , @mClick, "AlignMiddles", , ML("Align Middles"), True)
	tbtAlignBottoms = tbFormat.Buttons.Add(, "AlignBottoms", , @mClick, "AlignBottoms", , ML("Align Bottoms"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtAlignToGrid = tbFormat.Buttons.Add(, "AlignToGrid", , @mClick, "AlignToGrid", , ML("Align to Grid"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtMakeSameSizeWidth = tbFormat.Buttons.Add(, "MakeSameSizeWidth", , @mClick, "MakeSameSizeWidth", , ML("Make Same Width"), True)
	tbtMakeSameSizeHeight = tbFormat.Buttons.Add(, "MakeSameSizeHeight", , @mClick, "MakeSameSizeHeight", , ML("Make Same Height"), True)
	tbtMakeSameSizeBoth = tbFormat.Buttons.Add(, "MakeSameSizeBoth", , @mClick, "MakeSameSizeBoth", , ML("Make Same Size"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtSizeToGrid = tbFormat.Buttons.Add(, "SizeToGrid", , @mClick, "SizeToGrid", , ML("Size to Grid"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtHorizontalSpacingMakeEqual = tbFormat.Buttons.Add(, "HorizontalSpacingMakeEqual", , @mClick, "HorizontalSpacingMakeEqual", , ML("Make Equal Horizontal Space"), True)
	tbtHorizontalSpacingIncrease = tbFormat.Buttons.Add(, "HorizontalSpacingIncrease", , @mClick, "HorizontalSpacingIncrease", , ML("Increase Horizontal Space"), True)
	tbtHorizontalSpacingDecrease = tbFormat.Buttons.Add(, "HorizontalSpacingDecrease", , @mClick, "HorizontalSpacingDecrease", , ML("Decrease Horizontal Space"), True)
	tbtHorizontalSpacingRemove = tbFormat.Buttons.Add(, "HorizontalSpacingRemove", , @mClick, "HorizontalSpacingRemove", , ML("Remove Horizontal Space"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtVerticalSpacingMakeEqual = tbFormat.Buttons.Add(, "VerticalSpacingMakeEqual", , @mClick, "VerticalSpacingMakeEqual", , ML("Make Equal Vertical Space"), True)
	tbtVerticalSpacingIncrease = tbFormat.Buttons.Add(, "VerticalSpacingIncrease", , @mClick, "VerticalSpacingIncrease", , ML("Increase Vertical Space"), True)
	tbtVerticalSpacingDecrease = tbFormat.Buttons.Add(, "VerticalSpacingDecrease", , @mClick, "VerticalSpacingDecrease", , ML("Decrease Vertical Space"), True)
	tbtVerticalSpacingRemove = tbFormat.Buttons.Add(, "VerticalSpacingRemove", , @mClick, "VerticalSpacingRemove", , ML("Remove Vertical Space"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtCenterInParentHorizontally = tbFormat.Buttons.Add(, "CenterInParentHorizontally", , @mClick, "CenterInParentHorizontally", , ML("Center In Parent Horizontally"), True)
	tbtCenterInParentVertically = tbFormat.Buttons.Add(, "CenterInParentVertically", , @mClick, "CenterInParentVertically", , ML("Center In Parent Vertically"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtOrderBringToFront = tbFormat.Buttons.Add(, "BringToFront", , @mClick, "BringToFront", , ML("Bring to Front"), True)
	tbtOrderSendToBack = tbFormat.Buttons.Add(, "SendToBack", , @mClick, "SendToBack", , ML("Send to Back"), True)
	tbFormat.Buttons.Add tbsSeparator
	tbtLockControls = tbFormat.Buttons.Add(Cast(ToolButtonStyle, tbsCheck Or tbsAutosize), "LockControls", , @mClick, "TBLockControls", , ML("Lock Controls"), True)
End Sub

CreateMenusAndToolBars
'tbStandard.AddRange 1, @cboCommands

Sub tbLeft_OnResize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
	pnlLeftPin.Height = NewHeight
End Sub

tbLeft.ImagesList = @imgList
tbLeft.Buttons.Add tbsCheck, "Pinned", , @mClick, "PinLeft", "", ML("Pin"), , Cast(ToolButtonState, tstEnabled Or tstChecked)
tbLeft.Flat = True
#ifdef __USE_JNI__
	'Android: the button with its picture is 32 dp
	tbLeft.Width = 32
#elseif defined(__USE_WASM__)
	'Web: the button (16 + 2 * 2 + 2 * 1) and the padding of the row of the buttons (2 * 2, SETBUTTONS)
	tbLeft.Width = 26
#else
	tbLeft.Width = 23
#endif
tbLeft.Parent = @pnlLeftPin
tbLeft.OnResize = @tbLeft_OnResize

tbExplorer.ImagesList = @imgList
tbExplorer.HotImagesList = @imgList
'tbExplorer.DisabledImagesList = @imgList
tbExplorer.Flat = True
tbExplorer.Align = DockStyle.alTop
tbExplorer.AutoSize = True
tbExplorer.ExtraMargins.Right = tbLeft.Width + PinToolBarGap
tbExplorer.Buttons.Add , "Add",, @mClick, "AddFilesToProject", , ML("Add"), True
tbtRemoveFileFromProject = tbExplorer.Buttons.Add(, "Remove", , @mClick, "RemoveFileFromProject", , ML("&Remove"), True, ToolButtonState.tstNone)
tbExplorer.Buttons.Add tbsSeparator
Var tbFolder = tbExplorer.Buttons.Add(tbsWholeDropdown, "Folder", , @mClick, "Folder", , ML("Show Folders"), True)
miShowWithFolders = tbFolder->DropDownMenu.Add(ML("Show With Folders"), "", "ShowWithFolders", @mClick, , , True)
miShowWithoutFolders = tbFolder->DropDownMenu.Add(ML("Show Without Folders"), "", "ShowWithoutFolders", @mClick, , , True)
miShowAsFolder = tbFolder->DropDownMenu.Add(ML("Show As Folder"), "", "ShowAsFolder", @mClick, , , False)
tbExplorer.Buttons.Add tbsSeparator
Var tbSearch = tbExplorer.Buttons.Add(tbsCustom)
txtExplorer.Width = 2
tbSearch->Child = @txtExplorer
tbSearch->Expand = True
tbExplorer.Buttons.Add tbsSeparator

Sub tbFormClick(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Object)
	Var bFlag = Cast(ToolButton Ptr, @Sender)->Checked
	Select Case Sender.ToString
	Case "Text"
		If bFlag Then
			tbToolBox.Style = tpsBothHorizontal
		Else
			tbToolBox.Style = tpsIcons
		End If
		'tbToolBox.RecreateWnd
	Case "Components"
		frmComponents.Show frmMain
	End Select
	pnlToolBox_Resize *pnlToolBox.Designer, pnlToolBox, pnlToolBox.Width, pnlToolBox.Height
End Sub

tbForm.ImagesList = @imgList
tbForm.HotImagesList = @imgList
'tbForm.DisabledImagesList = @imgListD
tbForm.Align = DockStyle.alTop
tbForm.Flat = True
tbForm.ExtraMargins.Right = tbLeft.Width + PinToolBarGap
tbForm.Buttons.Add tbsCheck, "Label", , @tbFormClick, "Text", "", ML("Text"), , Cast(ToolButtonState, tstChecked Or tstEnabled)
tbForm.Buttons.Add tbsSeparator
tbForm.Buttons.Add , "Component", , @tbFormClick, "Components", "", ML("Add Components")
tbForm.Buttons.Add tbsSeparator
Var FormSearch = tbForm.Buttons.Add(tbsCustom)
txtForm.Width = 2
FormSearch->Child = @txtForm
FormSearch->Expand = True
tbForm.Buttons.Add tbsSeparator

#ifdef __USE_JNI__
	'Android: a unit of the forms is one dp (the IDE is too big in the physical size of the designer), and the panels
	'are narrower on the small screen
	AndroidDesignDpi = 160
	tabLeftWidth = iniSettings.ReadInteger("MainWindow", "LeftWidth", 150)
	tabRightWidth = iniSettings.ReadInteger("MainWindow", "RightWidth", 150)
	tabBottomHeight = iniSettings.ReadInteger("MainWindow", "BottomHeight", 110)
#elseif defined(__USE_UIKIT__)
	'iPhone: the panels leave the place to the editor
	tabLeftWidth = 110
	tabRightWidth = 110
	tabBottomHeight = iniSettings.ReadInteger("MainWindow", "BottomHeight", 110)
#else
	tabLeftWidth = iniSettings.ReadInteger("MainWindow", "LeftWidth", 200)
	tabRightWidth = iniSettings.ReadInteger("MainWindow", "RightWidth", 200)
	tabBottomHeight = iniSettings.ReadInteger("MainWindow", "BottomHeight", 200)
#endif

splLeft.Align = SplitterAlignmentConstants.alLeft
splRight.Align = SplitterAlignmentConstants.alRight
splBottom.Align = SplitterAlignmentConstants.alBottom

#ifdef __USE_GTK__
	'The panels which are not pinned and closed: only the strip of the tabs is seen
	Dim Shared As Boolean LeftPanelClosed, RightPanelClosed, BottomPanelClosed
	
	Function WidgetMinimumSize(w As GtkWidget Ptr, bHeight As Boolean) As Integer
		#ifdef __USE_GTK4__
			Dim As gint Size
			gtk_widget_measure(w, IIf(bHeight, GTK_ORIENTATION_VERTICAL, GTK_ORIENTATION_HORIZONTAL), -1, @Size, NULL, NULL, NULL)
			Return Size
		#elseif defined(__USE_GTK2__)
			Dim As GtkRequisition Requisition
			gtk_widget_size_request(w, @Requisition)
			Return IIf(bHeight, Requisition.height, Requisition.width)
		#else
			Dim As gint Size
			If bHeight Then gtk_widget_get_preferred_height(w, @Size, NULL) Else gtk_widget_get_preferred_width(w, @Size, NULL)
			Return Size
		#endif
	End Function
	
	'The size of the strip of the tabs, it depends on the theme and on the font: the minimum size of the notebook
	'without the one of its biggest page. MinSize is returned when the tabs are not shown yet
	Function TabsStripSize(tc As TabControl Ptr, bHeight As Boolean, MinSize As Integer) As Integer
		Dim As GtkWidget Ptr nb = tc->Handle
		If nb = 0 OrElse GTK_IS_NOTEBOOK(nb) = 0 Then Return MinSize
		Dim As gint RequestWidth, RequestHeight
		gtk_widget_get_size_request(nb, @RequestWidth, @RequestHeight)
		If RequestWidth <> -1 OrElse RequestHeight <> -1 Then gtk_widget_set_size_request(nb, -1, -1)
		Dim As Integer PageSize, StripSize = WidgetMinimumSize(nb, bHeight)
		For i As Integer = 0 To gtk_notebook_get_n_pages(GTK_NOTEBOOK(nb)) - 1
			PageSize = Max(PageSize, WidgetMinimumSize(gtk_notebook_get_nth_page(GTK_NOTEBOOK(nb), i), bHeight))
		Next
		If RequestWidth <> -1 OrElse RequestHeight <> -1 Then gtk_widget_set_size_request(nb, RequestWidth, RequestHeight)
		StripSize -= PageSize
		Return Max(MinSize, CInt(IIf(bHeight, tc->UnScaleY(StripSize), tc->UnScaleX(StripSize))))
	End Function
#endif

Sub CloseLeft()
	splLeft.Visible = False
	#ifdef __USE_GTK__
		LeftPanelClosed = True
		pnlLeft.Width = TabsStripSize(@tabLeft, False, 30)
	#else
		tabLeft.SelectedTabIndex = -1
		pnlLeft.Width = tabLeft.ItemWidth(0) + 2
	#endif
	pnlLeftPin.Visible = False
	frmMain.RequestAlign
End Sub

Sub ShowLeft()
	#ifdef __USE_GTK__
		LeftPanelClosed = False
	#endif
	tabLeft.SetFocus
	pnlLeft.Width = tabLeftWidth
	pnlLeft.RequestAlign
	splLeft.Visible = True
	pnlLeftPin.Left = tabLeftWidth - pnlLeftPin.Width - PinRightGap(tabLeft)
	pnlLeftPin.Visible = True
	'#IfNDef __USE_GTK__
	frmMain.RequestAlign
	'#EndIf
End Sub

Sub CloseRight()
	splRight.Visible = False
	#ifdef __USE_GTK__
		RightPanelClosed = True
		pnlRight.Width = TabsStripSize(@tabRight, False, 30)
	#else
		tabRight.SelectedTabIndex = -1
		pnlRight.Width = tabRight.ItemWidth(0) + 2
	#endif
	pnlRightPin.Visible = False
	frmMain.RequestAlign
End Sub

Sub ShowRight()
	#ifdef __USE_GTK__
		RightPanelClosed = False
	#endif
	tabRight.SetFocus
	pnlRight.Width = tabRightWidth
	pnlRight.RequestAlign
	splRight.Visible = True
	pnlRightPin.Left = tabRightWidth - pnlRightPin.Width - tabRight.ItemWidth(0) - PinRightGap(tabRight)
	pnlRightPin.Visible = True
	frmMain.RequestAlign
End Sub

Sub CloseBottom()
	splBottom.Visible = False
	#ifdef __USE_GTK__
		BottomPanelClosed = True
		pnlBottom.Height = TabsStripSize(ptabBottom, True, 25)
	#else
		ptabBottom->SelectedTabIndex = -1
		pnlBottom.Height = ptabBottom->ItemHeight(0) + 2
	#endif
	pnlBottomPin.Visible = False
	frmMain.RequestAlign
End Sub

Sub ShowBottom()
	#ifdef __USE_GTK__
		BottomPanelClosed = False
	#endif
	ptabBottom->SetFocus
	'The splitter can make the panel as low as its tabs (easily with a finger): it did not open any more
	If tabBottomHeight < ptabBottom->ItemHeight(0) + 60 Then tabBottomHeight = ptabBottom->ItemHeight(0) + 60
	pnlBottom.Height = tabBottomHeight
	pnlBottom.RequestAlign
	splBottom.Visible = True
	pnlBottomPin.Visible = True
	frmMain.RequestAlign '<bp>
End Sub

Function GetLeftClosedStyle As Boolean
	Return Not tabLeft.TabPosition = tpTop
End Function

Dim Shared bClosing As Boolean
Sub SetLeftClosedStyle(Value As Boolean, WithClose As Boolean = True)
	If bClosing Then Exit Sub
	#ifdef __USE_JNI__
		'Android: there is no mouse leaving the panel, the not pinned panel is closed at once
		WithClose = True
	#endif
	bClosing = True
	With *tbLeft.Buttons.Item("PinLeft")
		If Value Then
			tabLeft.TabPosition = tpLeft
			.ImageKey = "Pin"
			.Checked = False
			pnlLeftPin.Top = PinClosedTop(tabLeft)
			#ifdef __USE_COCOA__
				pnlLeftPin.Left = tabLeftWidth - pnlLeftPin.Width - PinClosedRightGap(tabLeft)
			#endif
			If WithClose Then CloseLeft
		Else
			#ifdef __USE_GTK__
				LeftPanelClosed = False
			#endif
			pnlLeft.Width = tabLeftWidth
			tabLeft.TabPosition = tpTop
			splLeft.Visible = True
			pnlLeftPin.Visible = True
			.ImageKey = "Pinned"
			.Checked = True
			pnlLeftPin.Top = tabPinTop
		End If
	End With
	'#IfNDef __USE_GTK__
	frmMain.RequestAlign
	'#EndIf
	bClosing = False
End Sub

Sub tabLeft_DblClick(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	SetLeftClosedStyle Not GetLeftClosedStyle
End Sub

#ifndef __USE_GTK__
	Sub scrTool_Scroll(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef NewPos As Integer)
		tbToolBox.Top = -NewPos
	End Sub
	
	scrTool.Style = sbVertical
	scrTool.Align = DockStyle.alRight
	scrTool.ArrowChangeSize = tbToolBox.ButtonHeight
	scrTool.PageSize = 3 * scrTool.ArrowChangeSize
	scrTool.OnScroll = @scrTool_Scroll
	scrTool.OnMouseWheel = @scrTool_MouseWheel
	'scrTool.OnResize = @pnlToolBox_Resize
#endif

Function ToolType.GetCommand(ByRef FileName As WString = "", WithoutProgram As Boolean = False) As UString
	Dim As ProjectElement Ptr Project
	Dim As ExplorerElement Ptr ee
	Dim As TreeNode Ptr ProjectNode
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	Dim As UString ProjectFile = ""
	Dim As UString CompileLine, MainFile = GetMainFile(, Project, ProjectNode)
	Dim As UString FirstLine = GetFirstCompileLine(MainFile, Project, CompileLine)
	Dim As UString ExeFile = GetExeFileName(MainFile, CompileLine & " " & FirstLine)
	Dim As UString CurrentWord = ""
	Dim As UString Params
	If Trim(This.Path) <> "" AndAlso Not WithoutProgram Then
		'#ifdef __USE_GTK__
		'	If Not g_find_program_in_path(ToUTF8(This.Path)) = NULL Then
		'#else
		If Not FileExists(This.Path) Then
			'#endif
			Params = """" & ResolvePath(This.Path, pApp->FileName) & """ "
		Else
			Params = """" & ResolvePath(This.Path, pApp->FileName) & """ "
		End If
	End If
	Params &= This.Parameters
	If ProjectNode <> 0 Then ee = ProjectNode->Tag
	If ee <> 0 Then ProjectFile = *ee->FileName
	If tb <> 0 Then CurrentWord = tb->txtCode.GetWordAtCursor
	Params = Replace(Params, "{P}", ProjectFile)
	Params = Replace(Params, "{P|S}", IIf(ProjectFile = "", MainFile, ProjectFile))
	Params = Replace(Params, "{S}", MainFile)
	Params = Replace(Params, "{W}", CurrentWord)
	Params = Replace(Params, "{E}", ExeFile)
	Params = Replace(Params, "{D}", GetFolderName(ExeFile))
	If InStr(Params, "{|F}") > 0 Then
		Params = Replace(Params, "{|F}", "")
	ElseIf InStr(Params, "{F}") > 0 Then
		Params = Replace(Params, "{F}", FileName)
	ElseIf FileName <> "" Then
		Params &= " """ & FileName & """"
	End If
	Return Params
End Function

Sub tvExplorer_NodeActivate(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Item As TreeNode)
	#ifdef __USE_GTK__
		If Item.Nodes.Count > 0 Then
			If Item.IsExpanded Then
				Item.Collapse
			Else
				Item.Expand
			End If
		End If
	#endif
	RestoreStatusText
	If Item.ImageKey = "Opened" Then Exit Sub
	If Item.ImageKey = "Project" AndAlso Item.ParentNode = 0 Then Exit Sub
	Dim As ExplorerElement Ptr ee = Item.Tag
	If ee <> 0 Then
		If *ee Is TypeElement Then
			Dim As TypeElement Ptr te = Item.Tag
			If te->Tag <> 0 Then
				Dim As TabWindow Ptr tb = te->Tag
				If Not tb->IsSelected Then
					tb->SelectTab
				End If
				tb->txtCode.SetSelection te->StartLine, te->StartLine, te->StartChar, te->StartChar
			End If
			Exit Sub
		Else
			Dim As Integer Pos1 = InStrRev(*ee->FileName, ".")
			If Pos1 > 0 Then
				Dim As UString Extension = Mid(*ee->FileName, Pos1)
				For i As Integer = 0 To pOtherEditors->Count - 1
					Dim As ToolType Ptr Tool = pOtherEditors->Item(i)->Object
					If InStr(" " & LCase(Tool->Extensions) & ",", " " & LCase(Extension) & ",") > 0 Then
						If Not FileExists(GetFullPath(Tool->Path)) Then Continue For
						'Shell """" & Tool->GetCommand(*ee->FileName) & """"
						PipeCmd "", Tool->GetCommand(*ee->FileName)
						Exit Sub
					End If
				Next
			End If
			Dim As String extStr = LCase(Right(*ee->FileName, 4))
			If CBool(extStr = ".exe" OrElse extStr = ".dll"  OrElse extStr = ".png" OrElse extStr = ".jpg" OrElse extStr = ".bmp" OrElse extStr = ".ico" OrElse extStr = ".cur" OrElse extStr = ".gif" OrElse extStr = ".avi" OrElse _
				extStr = ".chm" OrElse extStr = ".zip" OrElse extStr = ".rar") OrElse EndsWith(LCase(*ee->FileName), ".dll.a") OrElse EndsWith(LCase(*ee->FileName), ".so") OrElse EndsWith(LCase(*ee->FileName), ".7z") Then
				Shell *ee->FileName
				'PipeCmd "", *ee->FileName
				Exit Sub
			ElseIf extStr = ".vfp" Then
				AddProject *ee->FileName
				WLet(RecentProject, *ee->FileName)
				tpProject->SelectTab
				Exit Sub
			End If
		End If
	End If
	Dim t As Boolean
	Dim As TabWindow Ptr tb
	Dim As TabControl Ptr ptabCode
	For j As Integer = 0 To TabPanels.Count - 1
		ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
		For i As Integer = 0 To ptabCode->TabCount - 1
			tb = Cast(TabWindow Ptr, ptabCode->Tabs[i])
			If tb->tn = @Item Then
				ptabCode->SelectedTabIndex = ptabCode->Tabs[i]->Index
				If tb->Des <> 0 AndAlso tb->tbrTop.Buttons.Item("Code")->Checked Then
					tb->tbrTop.Buttons.Item("CodeAndForm")->Checked = True
					tbrTop_ButtonClick *tb->tbrTop.Designer, tb->tbrTop, *tb->tbrTop.Buttons.Item("CodeAndForm")
				End If
				tb->txtCode.SetFocus
				t = True
				Exit For
			End If
		Next i
	Next j
	If Not t Then
		If ee <> 0 Then
			If InStr(WGet(ee->FileName), "\") = 0 AndAlso InStr(WGet(ee->FileName), "/") = 0 AndAlso WGet(ee->TemplateFileName) <> "" Then
				AddTab WGet(ee->TemplateFileName), True, @Item
			Else
				AddTab WGet(ee->FileName), , @Item
			End If
		End If
	End If
End Sub

Sub tvExplorer_NodeExpanding(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Item As TreeNode, ByRef Cancel As Boolean)
	Dim As ExplorerElement Ptr ee = Item.Tag
	If ee = 0 OrElse Not FolderExists(*ee->FileName) Then Exit Sub
	If bNotExpand Then Exit Sub
	bNotExpand = True
	ExpandFolder @Item
	bNotExpand = False
End Sub

Sub tvExplorer_DblClick(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	Dim tn As TreeNode Ptr = tvExplorer.SelectedNode
	If tn = 0 Then Exit Sub
	tvExplorer_NodeActivate Designer, Sender, *tn
	'	If tn->ImageKey = "Project" Then Exit Sub
	'	Dim t As Boolean
	'	For i As Integer = 0 To ptabCode->TabCount - 1
	'		If Cast(TabWindow Ptr, ptabCode->Tabs[i])->tn = tn Then
	'			ptabCode->SelectedTabIndex = ptabCode->Tabs[i]->Index
	'			t = True
	'			Exit For
	'		End If
	'	Next i
	'	If Not t Then
	'		If tn->Tag <> 0 Then AddTab *Cast(ExplorerElement Ptr, tn->Tag)->FileName, , tn
	'	End If
	'	', Why the tvExplorer.SelectedNode changed after add tab
	'	tvExplorer.SelectedNode = tn
End Sub

Sub tvExplorer_KeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
	#ifdef __USE_GTK__
		Select Case Key
		Case GDK_KEY_Left
			
		End Select
	#else
		If Key = VK_RETURN Then tvExplorer_DblClick Designer, Sender
	#endif
End Sub

Function GetParentNode(tn As TreeNode Ptr) As TreeNode Ptr
	If tn = 0 OrElse tn->ParentNode = 0 Then
		Return tn
	ElseIf tn->ImageKey = "Project" Then 'tn->Tag <> 0 AndAlso *Cast(ExplorerElement Ptr, tn->Tag) Is ProjectElement Then
		Return tn
	Else
		Return GetParentNode(tn->ParentNode)
	End If
End Function

Sub tvExplorer_SelChange(ByRef Designer As My.Sys.Object, ByRef Sender As TreeView, ByRef Item As TreeNode)
	Static OldParentNode As TreeNode Ptr
	Dim As TreeNode Ptr ptn = tvExplorer.SelectedNode
	miExplorerDeleteFile->Enabled = GetNodeFile(ptn) <> ""
	If ptn = 0 Then Exit Sub 'David Change For Safty
	ptn = GetParentNode(ptn)
	If ptn > 0 AndAlso OldParentNode <> ptn Then
		OldParentNode = ptn
		'If MainNode <> 0 Then MainNode->Bold = False
		'MainNode = ptn
		'lblLeft.Text = ML("Main Project") & ": " & MainNode->Text
		mLoadLog = False
		mLoadToDo = False
		If ptn->Tag > 0 Then
			Select Case Cast(ProjectElement Ptr, ptn->Tag)->ProjectFolderType
			Case ProjectFolderTypes.ShowWithFolders: miShowWithFolders->RadioItem = True
			Case ProjectFolderTypes.ShowWithoutFolders: miShowWithoutFolders->RadioItem = True
			Case ProjectFolderTypes.ShowAsFolder: miShowAsFolder->RadioItem = True
			End Select
		End If
		ChangeMenuItemsEnabled
		If ptn->ImageKey <> "Project" AndAlso ptn->ImageKey <> "MainProject" AndAlso ptn->ImageKey <> "Opened" Then  'David Change For compile Single .bas file Then
			'miSaveProject->Enabled = False
			'miSaveProjectAs->Enabled = False
			'miCloseProject->Enabled = False
			'miCloseFolder->Enabled = False
			'miExplorerCloseProject->Enabled = False
			'miProjectProperties->Enabled = False
			'miExplorerProjectProperties->Enabled = False
			'			MainNode = 0
			'			lblLeft.Text = ML("Main Project") & ": " & ML("Automatic")
		Else
			'miSaveProject->Enabled = True
			'miSaveProjectAs->Enabled = True
			'miCloseProject->Enabled = True
			'miCloseFolder->Enabled = True
			'miExplorerCloseProject->Enabled = True
			'miProjectProperties->Enabled = True
			'miExplorerProjectProperties->Enabled = True
			'			MainNode->ImageKey = "MainProject"
			'			MainNode->Bold = True
			If mStartLoadSession = False Then
				If tpChangeLog->IsSelected AndAlso Not mLoadLog Then
					If mChangeLogEdited AndAlso mChangelogName<> "" Then
						txtChangeLog.SaveToFile(mChangelogName)  ' David Change
						mChangeLogEdited = False
					End If
					mChangelogName = GetUserChangeLogPath(StringExtract(ptn->Text, ".") & "_Change.log")
					txtChangeLog.Text = ML("Waiting") & "...... "
					If Dir(mChangelogName)<>"" AndAlso mChangelogName<> "" Then
						txtChangeLog.LoadFromFile(mChangelogName) ' David Change
						#ifndef __USE_GTK__
							If InStr(txtChangeLog.Text,Chr(13,10)) < 1 Then txtChangeLog.Text = Replace(txtChangeLog.Text,Chr(10),Chr(13,10))
						#endif
					Else
						txtChangeLog.Text = ""
					End If
					mLoadLog = True
				End If
				If tpToDo->IsSelected AndAlso Not mLoadToDo Then
					WLet(gSearchSave, WChr(84) + "ODO")
					ThreadCounter(ThreadCreate_(@FindSubProj, ptn))
					mLoadToDo = True
				End If
			End If
		End If
	End If
End Sub

Sub tvExplorer_MouseUp(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If MouseButton <> 1 Then Exit Sub
	Dim As TreeNode Ptr ptn, tn = tvExplorer.DraggedNode
	If tn = 0 Then
		tn = tvExplorer.SelectedNode
	Else
		tvExplorer.SelectedNode = tn
	End If
	If tn <> 0 AndAlso tn->ParentNode <> 0 Then
		ptn = GetParentNode(tn)
		If ptn->ImageKey <> "Project" Then
			miProjectProperties->Enabled = False
			miCloseProject->Enabled = False
		End If
		miSetAsMain->Caption = ML("Set as Main")
		If tn->ImageKey = "Opened" Then
			miSetAsMain->Enabled = False
		End If
	Else
		miSetAsMain->Caption = ML("Set as Start Up")
	End If
	Dim As String tmpKeyStr = " @Sub @StandartTypes @Property @Enum @EnumItem @Type @Function @Opened "
	If CInt(tn = 0) OrElse CInt(tn <> 0 AndAlso InStr(tmpKeyStr, " @" & tn->ImageKey & " ")) Then
		miSetAsMain->Enabled = IIf(tn <> 0 AndAlso tn->ParentNode <> 0, False, True)
		miRemoveFiles->Enabled = False
		miRemoveFiles->Caption = ML("Remove")
	Else
		miSetAsMain->Enabled = True
		miRemoveFiles->Enabled = True
		miRemoveFiles->Caption = ML("Remove") & " " & tn->Text
	End If
	miExplorerDeleteFile->Enabled = GetNodeFile(tn) <> ""
End Sub

'A file with code is dragged from the project tree to the code editor: #include (EditControl.EC_GetDroppedInclude)
Sub tvExplorer_NodeBeginDrag(ByRef Designer As My.Sys.Object, ByRef Sender As TreeView, ByRef Item As TreeNode, ByRef DragText As UString)
	Dim As UString sFile = GetNodeFile(@Item)
	Select Case LCase(Mid(sFile, InStrRev(sFile, ".") + 1))
	Case "bi", "bas", "inc", "frm", "rpt"
		DragIncludeFile = sFile
		DragText = GetIncludeLine(sFile, "")
	End Select
End Sub

Sub tvExplorer_NodeEndDrag(ByRef Designer As My.Sys.Object, ByRef Sender As TreeView)
	DragIncludeFile = ""
End Sub

Sub tvExplorer_BeforeLabelEdit(ByRef Designer As My.Sys.Object, ByRef Sender As TreeView, ByRef Item As TreeNode, ByRef NodeLabel As WString, ByRef Cancel As Boolean)
	If Not g_bAllowLabelEdit Then
		Cancel = True
		Exit Sub
	End If
	g_bAllowLabelEdit = False
	If Item.IsEmpty Then Exit Sub
	If Item.ImageKey = "Opened" Then
		Cancel = True
	End If
End Sub

Sub tvExplorer_AfterLabelEdit(ByRef Designer As My.Sys.Object, ByRef Sender As TreeView, ByRef Item As TreeNode, ByRef NodeLabel As WString, ByRef Cancel As Boolean)
	If Item.IsEmpty Then Exit Sub
	If Item.ImageKey = "Opened" Then
		Cancel = True
	ElseIf Item.ImageKey = "Project" Then
		Dim As ProjectElement Ptr ppe = Item.Tag
		If ppe <> 0 AndAlso *ppe->FileName <> "" Then
			Dim As Boolean bModified = EndsWith(NodeLabel, "*")
			Dim As UString bFileName = GetFolderName(*ppe->FileName) & NodeLabel
			If bModified Then
				bFileName = Left(bFileName, Len(bFileName) - 1)
			End If
			#ifdef __USE_WINAPI__
				If MoveFile(ppe->FileName, bFileName.vptr) = 0 Then
					MsgBox ML("Renaming error!") & " " & GetErrorString(GetLastError, , True)
					Cancel = True
					Exit Sub
				End If
			#else
				Dim As Long Result = Name(*ppe->FileName, bFileName)
				If Result <> 0 Then
					MsgBox ML("Renaming error!") & " " & Err2Description(Result)
					Cancel = True
					Exit Sub
				End If
			#endif
			WLet(ppe->FileName, bFileName)
		End If
	Else
		Dim As TabWindow Ptr tb = GetTabFromTn(@Item)
		Dim As TreeNode Ptr ptn = GetParentNode(@Item)
		Dim As ExplorerElement Ptr ee = Item.Tag
		Dim As Boolean bModified
		If ee <> 0 AndAlso *ee->FileName <> "" Then
			bModified = EndsWith(NodeLabel, "*")
			Dim As UString bFileName = GetFolderName(*ee->FileName) & NodeLabel
			If bModified Then
				bFileName = Left(bFileName, Len(bFileName) - 1)
			End If
			If InStr(*ee->FileName, Any ":\/") > 0 Then
				#ifdef __USE_WINAPI__
					If MoveFile(ee->FileName, bFileName.vptr) = 0 Then
						MsgBox ML("Renaming error!") & " " & GetErrorString(GetLastError, , True)
						Cancel = True
						Exit Sub
					End If
				#else
					Dim As Long Result = Name(*ee->FileName, bFileName)
					If Result <> 0 Then
						MsgBox ML("Renaming error!") & " " & Err2Description(Result)
						Cancel = True
						Exit Sub
					End If
				#endif
			End If
			If ptn <> 0 AndAlso ptn->ImageKey = "Project" Then
				Dim As ProjectElement Ptr pee = ptn->Tag
				If pee <> 0 Then
					If WGet(pee->MainFileName) = WGet(ee->FileName) Then WLet(pee->MainFileName, bFileName)
					If WGet(pee->ResourceFileName) = WGet(ee->FileName) Then WLet(pee->ResourceFileName, bFileName)
					If WGet(pee->IconResourceFileName) = WGet(ee->FileName) Then WLet(pee->IconResourceFileName, bFileName)
					If WGet(pee->BatchCompilationFileNameWindows) = WGet(ee->FileName) Then WLet(pee->BatchCompilationFileNameWindows, bFileName)
					If WGet(pee->BatchCompilationFileNameLinux) = WGet(ee->FileName) Then WLet(pee->BatchCompilationFileNameLinux, bFileName)
					If Not EndsWith(ptn->Text, "*") Then ptn->Text & = "*"
				End If
			End If
			WLet(ee->FileName, bFileName)
			If tb Then
				tb->FileName = bFileName
			End If
		End If
		If tb Then
			bModified = EndsWith(tb->Caption, "*")
			If bModified AndAlso Not EndsWith(NodeLabel, "*") Then
				tb->Caption = NodeLabel & "*"
			Else
				tb->Caption = NodeLabel
			End If
		End If
	End If
End Sub

tvExplorer.Images = @imgList
tvExplorer.SelectedImages = @imgList
tvExplorer.Align = DockStyle.alClient
tvExplorer.HideSelection = False
#ifdef __USE_WINAPI__
	tvExplorer.EditLabels = True
#endif
'tvExplorer.OnDblClick = @tvExplorer_DblClick
tvExplorer.OnNodeActivate = @tvExplorer_NodeActivate
tvExplorer.OnNodeExpanding = @tvExplorer_NodeExpanding
tvExplorer.OnMouseUp = @tvExplorer_MouseUp
tvExplorer.OnKeyDown = @tvExplorer_KeyDown
tvExplorer.OnSelChanged = @tvExplorer_SelChange
tvExplorer.OnBeforeLabelEdit = @tvExplorer_BeforeLabelEdit
tvExplorer.OnAfterLabelEdit = @tvExplorer_AfterLabelEdit
tvExplorer.OnNodeBeginDrag = @tvExplorer_NodeBeginDrag
tvExplorer.OnNodeEndDrag = @tvExplorer_NodeEndDrag
tvExplorer.ContextMenu = @mnuExplorer

Sub tabLeft_SelChange(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewIndex As Integer)
	#ifdef __USE_GTK__
		If tabLeft.TabPosition = tpLeft And LeftPanelClosed Then
	#else
		If tabLeft.TabPosition = tpLeft And tabLeft.SelectedTabIndex <> -1 Then
	#endif
		ShowLeft
		'		tabLeft.SetFocus
		'		pnlLeft.Width = tabLeftWidth
		'		pnlLeft.RequestAlign
		'		splLeft.Visible = True
		'		tbLeft.Visible = True
		'		'#IfNDef __USE_GTK__
		'		frmMain.RequestAlign
		'		'#EndIf
	End If
End Sub

Sub tabLeft_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	#ifdef __USE_GTK__
		If tabLeft.TabPosition = tpLeft And LeftPanelClosed Then
	#else
		If tabLeft.TabPosition = tpLeft And pnlLeft.Width = 30 Then
	#endif
		ShowLeft
		'		tabLeft.SetFocus
		'		pnlLeft.Width = tabLeftWidth
		'		pnlLeft.RequestAlign
		'		splLeft.Visible = True
		'		tbLeft.Visible = True
		'		frmMain.RequestAlign
	End If
End Sub

Sub pnlLeft_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer = -1, NewHeight As Integer = -1)
	If tabLeft.TabCount = 0 Then
		tabLeftWidth = NewWidth
	Else
		#ifdef __USE_GTK__
			If Not LeftPanelClosed Then tabLeftWidth = NewWidth ': tabLeft.Width = pnlLeft.Width
		#else
			If tabLeft.SelectedTabIndex <> -1 Then tabLeftWidth = pnlLeft.Width
		#endif
	End If
End Sub

pnlLeft.Name = "pnlLeft"
pnlLeft.Align = DockStyle.alLeft
pnlLeft.Width = tabLeftWidth
pnlLeft.OnResize = @pnlLeft_Resize

tabLeft.Name = "tabLeft"
tabLeft.GroupName = "ToolWindow"
tabLeft.Width = tabLeftWidth
tabLeft.Align = DockStyle.alClient
tabLeft.Detachable = True
tabLeft.Reorderable = True
tabLeft.OnClick = @tabLeft_Click
tabLeft.OnDblClick = @tabLeft_DblClick
tabLeft.OnSelChange = @tabLeft_SelChange
pnlLeft.Add @tabLeft
'tabLeft.TabPosition = tpLeft

Function AddToTabControl(ByRef Caption As WString, ByRef NameOfTabPage As WString, ByRef DefaultParent As WString = "", DefaultIndex As Integer = 0) As TabPage Ptr
	Dim As String Parent = iniSettings.ReadString("MainWindow", NameOfTabPage & "Parent", DefaultParent)
	Dim As Integer Index = iniSettings.ReadInteger("MainWindow", NameOfTabPage & "Index", DefaultIndex)
	If Parent <> "tabLeft" AndAlso Parent <> "tabRight" AndAlso Parent <> "tabBottom" Then Parent = DefaultParent
	Select Case Parent
	Case "tabLeft": Return tabLeft.InsertTab(Index, Caption)
	Case "tabRight": Return tabRight.InsertTab(Index, Caption)
	Case "tabBottom": Return tabBottom.InsertTab(Index, Caption)
	End Select
	Return 0
End Function


tpProject = AddToTabControl(ML("Project"), "Project", "tabLeft", 0)

tpToolbox = AddToTabControl(ML("Toolbox"), "Toolbox", "tabLeft", 1) ' ToolBox is better than "Form"
tpToolbox->Name = "Toolbox"
tpAIAgent = AddToTabControl(ML("AI Agent"), "AIAgent", "tabLeft", 2) ' ToolBox is better than "Form"
tpAIAgent->Name = "AIAgent"
tpAIAgent->Add @tbAIAgent
tpAIAgent->Add @pnlAIAgent

pnlAIAgent.Align = DockStyle.alClient
pnlAIAgent.Width = tabLeftWidth
'pnlAIAgent.OnResize = @pnlAIAgent_Resize
#ifdef __USE_GTK4__
	'GTK 4: the pin is as big as its button (the theme gives its size), in the middle of the row of the toolbar,
	'as far from the right edge as from the top (it was smaller than its button and higher than the middle)
	Sub PinOverlayPlace(ByRef tbPin As ToolBar, tb As Control Ptr, x As gint, y As gint, allocation As GdkRectangle Ptr, ByRef Margin As Integer)
		Dim As GtkRequisition MinSize, NatSize
		gtk_widget_get_preferred_size(tbPin.Handle, @MinSize, @NatSize)
		Dim As Integer RowHeight = gtk_widget_get_allocated_height(tb->Handle)
		Dim As Integer Gap = Max(0, (RowHeight - NatSize.height) \ 2)
		allocation->width = NatSize.width
		allocation->height = NatSize.height
		allocation->x = x - NatSize.width - Gap
		allocation->y = y + Gap
		Margin = tbPin.UnScaleX(NatSize.width + Gap * 2)
	End Sub
#endif
#ifdef __USE_GTK__
	#ifndef __USE_GTK2__
		Function OverlayLeft_get_child_position(self As GtkOverlay Ptr, widget As GtkWidget Ptr, allocation As GdkRectangle Ptr, user_data As Any Ptr) As Boolean
			Dim As gint x, y
			'The toolbar of the selected tab: the toolbar of another tab may be not made yet (the tab was not shown), then
			'its place is not known and the pin was outside the panel (AI Agent shown first: the pin was not seen)
			Dim As Control Ptr tb = IIf(tabLeft.SelectedTab = tpProject, @tbExplorer, IIf(tabLeft.SelectedTab = tpAIAgent, @tbAIAgent, @tbForm))
			#ifdef __USE_GTK4__
				gtk4compat_translate_coordinates(tb->Handle, pnlLeft.Handle, tb->ScaleX(pnlLeft.Width), 0, @x, @y)
			#else
				gtk_widget_translate_coordinates(tb->Handle, pnlLeft.Handle, tb->ScaleX(pnlLeft.Width), 0, @x, @y)
			#endif
			#ifdef __USE_GTK4__
				Dim As Integer Margin
				PinOverlayPlace tbLeft, tb, x - IIf(tabLeft.TabPosition = TabPosition.tpLeft, x - pnlLeft.ScaleX(pnlLeft.Width), 0), y, allocation, Margin
				If tbExplorer.ExtraMargins.Right <> Margin Then tbExplorer.ExtraMargins.Right = Margin
				If tbForm.ExtraMargins.Right <> Margin Then tbForm.ExtraMargins.Right = Margin
				If tbAIAgent.ExtraMargins.Right <> Margin Then tbAIAgent.ExtraMargins.Right = Margin
			#else
				tbLeft.Width = tbLeft.Buttons.Item(0)->Width + tbLeft.Height - tbLeft.Buttons.Item(0)->Height
				tbExplorer.ExtraMargins.Right = tbLeft.Width - 10
				tbForm.ExtraMargins.Right = tbLeft.Width - 10
				tbAIAgent.ExtraMargins.Right = tbLeft.Width - 10
				allocation->x = x - tbLeft.ScaleX(tbLeft.Width) - IIf(tabLeft.TabPosition = TabPosition.tpLeft, x - pnlLeft.ScaleX(pnlLeft.Width), 0)
				allocation->y = y
				allocation->width = tbLeft.ScaleX(tbLeft.Width)
				allocation->height = tbLeft.ScaleY(tbLeft.Height)
			#endif
			Return True
		End Function
	#endif
#endif

pnlLeftPin.Anchor.Right = AnchorStyle.asAnchor
pnlLeftPin.Top = tabPinTop
pnlLeftPin.Width = tbLeft.Width
pnlLeftPin.Left = tabLeftWidth - pnlLeftPin.Width - PinRightGap(tabLeft)
pnlLeftPin.Height = tbLeft.Height
pnlLeftPin.Parent = @pnlLeft
#ifdef __USE_GTK__
	#ifndef __USE_GTK2__
		Dim As GtkWidget Ptr overlayLeft = gtk_overlay_new()
		gtk_container_add(GTK_CONTAINER(overlayLeft), pnlLeft.Handle)
		g_object_ref(pnlLeftPin.Handle)
		gtk_container_remove(GTK_CONTAINER(pnlLeft.Handle), pnlLeftPin.Handle)
		gtk_overlay_add_overlay(GTK_OVERLAY(overlayLeft), pnlLeftPin.Handle)
		g_signal_connect(overlayLeft, "get-child-position", G_CALLBACK(@OverlayLeft_get_child_position), @pnlLeft)
		pnlLeft.WriteProperty("overlaywidget", overlayLeft)
	#endif
#endif

Function SetVisibleToTreeNode(Node As TreeNode Ptr, ByRef SearchText As WString) As Boolean
	Dim As Boolean bVisible
	If Node->Nodes.Count > 0 Then
		If SearchText = "" AndAlso (Node->ParentNode <> 0 OrElse Node->ImageKey <> "Project") Then
			Node->Collapse
		Else
			Node->Expand
		End If
	End If
	For i As Integer = 0 To Node->Nodes.Count - 1
		If SetVisibleToTreeNode(Node->Nodes.Item(i), SearchText) Then
			bVisible = True
		End If
	Next
	If Not bVisible Then
		bVisible = SearchText = "" OrElse InStr(LCase(Node->Text), SearchText) > 0
	End If
	Node->Visible = bVisible
	Return bVisible
End Function

Sub txtExplorer_Change(ByRef Designer As My.Sys.Object, Sender As TextBox)
	Dim As UString SearchText = Trim(LCase(txtExplorer.Text))
	For i As Integer = 0 To tvExplorer.Nodes.Count - 1
		SetVisibleToTreeNode(tvExplorer.Nodes.Item(i), SearchText)
	Next
	If SearchText <> "" Then
		tvExplorer.ExpandAll
	End If
End Sub

txtExplorer.OnChange = @txtExplorer_Change

lblLeft.Text = ML("Main File") & ": " & ML("Automatic")
lblLeft.Align = DockStyle.alBottom
#ifdef __USE_JNI__
	'Android: the text of the label is one line of the font of Android (about 20 dp)
	lblLeft.WordWraps = False
	lblLeft.Height = 24
#else
	lblLeft.Height = Max(8, DefaultFont.Size) / 72 * 96 + 5
#endif
tpProject->Add @tbExplorer
tpProject->Add @lblLeft
tpProject->Add @tvExplorer

pnlToolBox.Align = DockStyle.alClient
pnlToolBox.Add @tbToolBox
#ifndef __USE_GTK__
	pnlToolBox.Add @scrTool
#endif
pnlToolBox.OnResize = @pnlToolBox_Resize

Sub txtForm_Change(ByRef Designer As My.Sys.Object, Sender As TextBox)
	Dim As Boolean bVisible
	Dim As UString SearchText = Trim(LCase(txtForm.Text))
	For i As Integer = 0 To tbToolBox.Groups.Count - 1
		For j As Integer = 0 To tbToolBox.Groups.Item(i)->Buttons.Count - 1
			bVisible =  SearchText = "" OrElse InStr(LCase(tbToolBox.Groups.Item(i)->Buttons.Item(j)->Caption), SearchText) > 0
			tbToolBox.Groups.Item(i)->Buttons.Item(j)->Visible = bVisible
		Next
	Next
End Sub

txtForm.OnChange = @txtForm_Change

tpToolbox->Add @pnlToolBox 'tbToolBox
tpToolbox->Add @tbForm

'tpToolbox->Style = tpToolbox->Style Or ES_AUTOVSCROLL or WS_VSCROLL

'pnlLeft.Width = 153
'pnlLeft.Align = 1
'pnlLeft.AddRange 1, @tabLeft
Sub cboAIAgentModels_Change(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	Dim As Integer Index = pAIAgents->IndexOfKey(AIComboKey(cboAIAgentModels, cboAIAgentModels.ItemIndex))
	If Index < 0 Then
		ShowMessages("AIAgents not found! ") & cboAIAgentModels.Text
		Return
	End If
	Dim As ModelInfo Ptr Info = Cast(ModelInfo Ptr, pAIAgents->Item(Index)->Object)
	If bInAIThread Then ThreadsEnter
	If Info Then
		WLet(DefaultAIAgent, Info->Name)
		WLet(CurrentAIAgent, Info->Name)
		bAIAgentFirstRun = True
		AIAgentModelName = Info->ModelName
		AIAgentProvider = Info->Provider
		AIAgentHost = Info->Host
		AIAgentPort = Info->Port
		AIAgentAddress  = Info->Address
		AIAgentAPIKey = Info->APIKey
		AIAgentTemperature = Info->Temperature
		AIAgentStream  = Info->Stream
		AIAgentContentSize  = Info->ContentSize
		AIPostDataFirstTime = True
		AIIncludeFileNameList.Clear
	End If
	If bInAIThread Then ThreadsLeave
	AIStateRepaint 'The model in the row under the box of the question
End Sub

tbAIAgent.ImagesList = @imgList
tbAIAgent.HotImagesList = @imgList
tbAIAgent.Flat = True
tbAIAgent.Align = DockStyle.alTop
tbAIAgent.AutoSize = True
tbAIAgent.ExtraMargins.Right = tbLeft.Width + PinToolBarGap
tbAIAgent.Buttons.Add , "NewChat", , @mClick, "AINewChat", , ML("New Chat"), True
'The saved chats on the left of the AI Agent (the last changed first): a chat is opened and continued.
'The chats are grouped by the day (Today, Yesterday, Earlier). On Windows every row is drawn by the IDE
'(owner-draw ListView): the title (the first question), the time, the beginning of the first answer and
'the state of the chat (the opened chat, AI is working)
Dim Shared As ListView lvAIChats
'The list of the chats and the row of the account of Claude Code under it
Dim Shared As Panel pnlAIChatsSide, pnlAIAccount
Dim Shared As Splitter splAIChats
'The chats of the list: the file, the title, the beginning of the answer, the time
Dim Shared As UString AIChatNames(Any), AIChatTitles(Any), AIChatSnippets(Any), AIChatTimeTexts(Any)
'The rows of the list: >= 0 is the index of the chat (AIChatNames), < 0 is the header of the group -(Group + 1)
Dim Shared As Integer AIChatRows(Any)
Dim Shared As Integer AIChatHoverRow = -1
Dim Shared As Boolean AIChatsFilling
'There is a question in the chat which is not saved yet
Dim Shared As Boolean AIChatDirty
Const AIChatGroupToday = 0, AIChatGroupYesterday = 1, AIChatGroupEarlier = 2

Function AIChatGroupName(Group As Integer) As UString
	Select Case Group
	Case AIChatGroupToday: Return ML("Today")
	Case AIChatGroupYesterday: Return ML("Yesterday")
	Case Else: Return ML("Earlier")
	End Select
End Function

'The row of the chat in the list (-1: the chat is not in the list)
Function AIChatRowOf(ByRef ChatName As WString) As Integer
	For i As Integer = 0 To UBound(AIChatRows)
		If AIChatRows(i) >= 0 AndAlso AIChatNames(AIChatRows(i)) = ChatName Then Return i
	Next
	Return -1
End Function

'No row is selected (SelectedItemIndex = -1 of ListView selects all rows on Windows)
Sub AIChatsClearSelection()
	#ifdef __USE_WINAPI__
		If lvAIChats.Handle Then
			ListView_SetItemState(lvAIChats.Handle, -1, 0, LVIS_SELECTED Or LVIS_FOCUSED)
		End If
	#else
		lvAIChats.SelectedItemIndex = -1
	#endif
End Sub

#ifdef __USE_WINAPI__
	'The chat chosen in the list, opened by the timer (after LVN_ITEMCHANGED)
	Dim Shared As UString AIChatPendingOpen
	Const AIChatOpenTimerID = 7301

	Sub AIChatsOpenTimer(ByVal hWnd As HWND, ByVal uMsg As UINT, ByVal idEvent As UINT_PTR, ByVal dwTime As DWORD)
		KillTimer(hWnd, idEvent)
		If AIChatPendingOpen = "" Then Exit Sub
		Dim As UString ChatName = AIChatPendingOpen
		AIChatPendingOpen = ""
		AIChatOpenName ChatName
	End Sub
#endif

Sub lvAIChats_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
	If AIChatsFilling Then Exit Sub
	If ItemIndex < 0 OrElse ItemIndex > UBound(AIChatRows) Then Exit Sub
	Dim As Integer Chat = AIChatRows(ItemIndex)
	If Chat < 0 Then
		'The header of a group is not chosen: the opened chat stays selected
		AIChatsFilling = True
		Dim As Integer Row = -1
		If RecentAIChat <> 0 Then Row = AIChatRowOf(*RecentAIChat)
		If Row >= 0 Then lvAIChats.SelectedItemIndex = Row Else AIChatsClearSelection
		AIChatsFilling = False
		Exit Sub
	End If
	'ListView sends LVN_ITEMCHANGED also when the row is selected by the program (not only by the user):
	'the opened chat is not opened again
	If RecentAIChat <> 0 AndAlso *RecentAIChat = AIChatNames(Chat) Then Exit Sub
	#ifdef __USE_WINAPI__
		'The chat is opened after the notification: AIChatsFill deletes the items of the list, and the items
		'must not be deleted in LVN_ITEMCHANGED (the heap was corrupted, C0000374)
		AIChatPendingOpen = AIChatNames(Chat)
		If lvAIChats.Handle Then SetTimer(lvAIChats.Handle, AIChatOpenTimerID, 0, @AIChatsOpenTimer)
	#else
		AIChatOpenName AIChatNames(Chat)
	#endif
End Sub

'The only column is as wide as the list (also after the vertical scroll bar appears or goes away)
Sub AIChatsFitColumn()
	#ifdef __USE_WINAPI__
		If lvAIChats.Handle = 0 Then Exit Sub
		Dim As RECT rc
		GetClientRect(lvAIChats.Handle, @rc)
		SendMessage(lvAIChats.Handle, LVM_SETCOLUMNWIDTH, 0, rc.right)
	#endif
End Sub

Sub lvAIChats_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
	AIChatsFitColumn
End Sub

#ifdef __USE_WINAPI__
	'The fonts of the rows are made from the font of the list (again when the font of the list is changed)
	Dim Shared As HFONT AIChatFontBase, AIChatFontTitle, AIChatFontTitleBold, AIChatFontSmall, AIChatFontHeader

	Sub AIChatFontsUpdate(BaseFont As HFONT)
		If AIChatFontTitle <> 0 AndAlso BaseFont = AIChatFontBase Then Exit Sub
		If AIChatFontTitle Then DeleteObject AIChatFontTitle
		If AIChatFontTitleBold Then DeleteObject AIChatFontTitleBold
		If AIChatFontSmall Then DeleteObject AIChatFontSmall
		If AIChatFontHeader Then DeleteObject AIChatFontHeader
		AIChatFontBase = BaseFont
		Dim As LOGFONT lf
		If BaseFont = 0 OrElse GetObject(BaseFont, SizeOf(lf), @lf) = 0 Then GetObject(GetStockObject(DEFAULT_GUI_FONT), SizeOf(lf), @lf)
		Dim As Long FontHeight = Abs(lf.lfHeight)
		If FontHeight < 8 Then FontHeight = 12
		lf.lfWeight = FW_NORMAL
		AIChatFontTitle = CreateFontIndirect(@lf)
		lf.lfWeight = FW_BOLD
		AIChatFontTitleBold = CreateFontIndirect(@lf)
		lf.lfWeight = FW_NORMAL
		lf.lfHeight = -Max(FontHeight * 85 \ 100, 8)
		AIChatFontSmall = CreateFontIndirect(@lf)
		lf.lfWeight = FW_BOLD
		lf.lfHeight = -Max(FontHeight * 80 \ 100, 8)
		AIChatFontHeader = CreateFontIndirect(@lf)
	End Sub

	Sub AIChatFillRound(ByVal hDC As HDC, ByVal x1 As Long, ByVal y1 As Long, ByVal x2 As Long, ByVal y2 As Long, ByVal Radius As Long, ByVal Clr As COLORREF)
		Dim As HBRUSH Brush = CreateSolidBrush(Clr)
		Dim As HGDIOBJ OldBrush = SelectObject(hDC, Brush)
		Dim As HGDIOBJ OldPen = SelectObject(hDC, GetStockObject(NULL_PEN))
		RoundRect(hDC, x1, y1, x2 + 1, y2 + 1, Radius, Radius)
		SelectObject(hDC, OldPen)
		SelectObject(hDC, OldBrush)
		DeleteObject(Brush)
	End Sub

	Sub AIChatDrawText(ByVal hDC As HDC, ByRef Text As WString, ByVal x1 As Long, ByVal y1 As Long, ByVal x2 As Long, ByVal y2 As Long, ByVal Flags As ULong)
		If x2 <= x1 Then Exit Sub
		Dim As RECT r
		SetRect(@r, x1, y1, x2, y2)
		DrawText(hDC, @Text, -1, @r, Flags Or DT_SINGLELINE Or DT_NOPREFIX)
	End Sub

	Function AIChatTextWidth(ByVal hDC As HDC, ByRef Text As WString) As Long
		Dim As SIZE sz
		GetTextExtentPoint32(hDC, @Text, Len(Text), @sz)
		Return sz.cx
	End Function

	'The color between the color and the background (Percent: of the color)
	Function AIChatBlend(ByVal Clr As COLORREF, ByVal Back As COLORREF, ByVal Percent As Long) As COLORREF
		Dim As Long r = ((Clr And &HFF) * Percent + (Back And &HFF) * (100 - Percent)) \ 100
		Dim As Long g = (((Clr Shr 8) And &HFF) * Percent + ((Back Shr 8) And &HFF) * (100 - Percent)) \ 100
		Dim As Long b = (((Clr Shr 16) And &HFF) * Percent + ((Back Shr 16) And &HFF) * (100 - Percent)) \ 100
		Return r Or (g Shl 8) Or (b Shl 16)
	End Function

	'The rows are owner-drawn after the window of the list is made: with LVS_OWNERDRAWFIXED at the creation the list
	'sends WM_MEASUREITEM from CreateWindowEx, and Control of MyFbFramework took then another control by the ID
	'(Handles.Item(ID - 1000)) and changed its Handle (the heap was corrupted, C0000374).
	'The height of the rows (two lines: the title and the time, the beginning of the answer and the state)
	'is the height of the small images (an empty ImageList 1 x height)
	Dim Shared As HIMAGELIST AIChatRowImages

	Sub lvAIChats_Create(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		If Sender.Handle = 0 Then Exit Sub
		If AIChatRowImages = 0 Then AIChatRowImages = ImageList_Create(1, Sender.ScaleY(44), ILC_COLOR32, 1, 0)
		SendMessage(Sender.Handle, LVM_SETIMAGELIST, LVSIL_SMALL, Cast(LPARAM, AIChatRowImages))
		SetWindowLongPtr(Sender.Handle, GWL_STYLE, GetWindowLongPtr(Sender.Handle, GWL_STYLE) Or LVS_OWNERDRAWFIXED)
		AIChatsFitColumn
		InvalidateRect(Sender.Handle, NULL, True)
	End Sub

	'ItemState: MyFbFramework gives the itemState of DRAWITEMSTRUCT as the 4th parameter (ItemAction) of OnDrawItem
	Sub lvAIChats_DrawItem(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer, ItemState As Integer, ItemAction As Integer, ByRef R As My.Sys.Drawing.Rect, ByRef Canvas As My.Sys.Drawing.Canvas)
		Dim As HDC hDC = Canvas.Handle
		Dim As Long w = R.Right - R.Left, h = R.Bottom - R.Top
		If ItemIndex < 0 OrElse ItemIndex > UBound(AIChatRows) Then Exit Sub
		If hDC = 0 OrElse w <= 0 OrElse h <= 0 Then Exit Sub
		AIChatFontsUpdate Sender.Font.Handle

		Dim As Boolean Dark = g_darkModeEnabled
		Dim As COLORREF ClrBack = IIf(Dark, darkBkColor, GetSysColor(COLOR_WINDOW))
		Dim As COLORREF ClrText = IIf(Dark, darkTextColor, GetSysColor(COLOR_WINDOWTEXT))
		Dim As COLORREF ClrMuted = AIChatBlend(ClrText, ClrBack, 58)
		Dim As COLORREF ClrHeader = AIChatBlend(ClrText, ClrBack, 50)
		Dim As COLORREF ClrHover = AIChatBlend(ClrText, ClrBack, 7)
		Dim As COLORREF ClrSelected = IIf(Dark, BGR(9, 71, 113), BGR(225, 236, 252))
		Dim As COLORREF ClrAccent = IIf(Dark, BGR(89, 143, 236), BGR(37, 99, 235))
		Dim As COLORREF ClrWorking = IIf(Dark, BGR(55, 166, 96), BGR(22, 163, 74))

		'The row is drawn in the memory and then at once (no flicker)
		Dim As HDC hMemDC = CreateCompatibleDC(hDC)
		Dim As HBITMAP hBitmap = CreateCompatibleBitmap(hDC, w, h)
		Dim As HGDIOBJ OldBitmap = SelectObject(hMemDC, hBitmap)
		Dim As HGDIOBJ OldFont = SelectObject(hMemDC, AIChatFontTitle)
		Dim As RECT rcAll
		SetRect(@rcAll, 0, 0, w, h)
		Dim As HBRUSH BackBrush = CreateSolidBrush(ClrBack)
		FillRect(hMemDC, @rcAll, BackBrush)
		DeleteObject(BackBrush)
		SetBkMode(hMemDC, TRANSPARENT)

		Dim As Long Pad = Sender.ScaleX(8)
		Dim As Integer Chat = AIChatRows(ItemIndex)
		If Chat < 0 Then
			'The header of the group
			SelectObject(hMemDC, AIChatFontHeader)
			SetTextColor(hMemDC, ClrHeader)
			AIChatDrawText(hMemDC, UCase(AIChatGroupName(-Chat - 1)), Pad + 2, 0, w - Pad, h - Sender.ScaleY(6), DT_LEFT Or DT_BOTTOM)
		Else
			Dim As Boolean Selected = (ItemState And ODS_SELECTED) <> 0
			Dim As Boolean Hovered = (ItemIndex = AIChatHoverRow)
			Dim As Boolean Opened = RecentAIChat <> 0 AndAlso *RecentAIChat = AIChatNames(Chat)
			Dim As Boolean Working = Opened AndAlso bInAIThread
			Dim As Long Radius = Sender.ScaleX(8)
			If Selected Then
				AIChatFillRound(hMemDC, 3, 1, w - 4, h - 2, Radius, ClrSelected)
			ElseIf Hovered Then
				AIChatFillRound(hMemDC, 3, 1, w - 4, h - 2, Radius, ClrHover)
			End If

			Dim As Long LineH = (h - Sender.ScaleY(8)) \ 2
			Dim As Long yTop = Sender.ScaleY(4), yBottom = yTop + LineH
			Dim As Long DotSize = Sender.ScaleX(7)
			Dim As Long xText = Pad + DotSize + Sender.ScaleX(7)

			'The point of the state: the opened chat, AI is working, the other chats
			Dim As COLORREF ClrDot = IIf(Working, ClrWorking, IIf(Opened, ClrAccent, AIChatBlend(ClrText, ClrBack, 30)))
			AIChatFillRound(hMemDC, Pad, yTop + (LineH - DotSize) \ 2, Pad + DotSize, yTop + (LineH - DotSize) \ 2 + DotSize, DotSize, ClrDot)

			'The time on the right
			SelectObject(hMemDC, AIChatFontSmall)
			SetTextColor(hMemDC, IIf(Opened, ClrAccent, ClrMuted))
			Dim As Long TimeW = AIChatTextWidth(hMemDC, AIChatTimeTexts(Chat))
			AIChatDrawText(hMemDC, AIChatTimeTexts(Chat), w - Pad - TimeW, yTop, w - Pad, yTop + LineH, DT_RIGHT Or DT_VCENTER)

			'The title (the opened chat in bold)
			SelectObject(hMemDC, IIf(Opened, AIChatFontTitleBold, AIChatFontTitle))
			SetTextColor(hMemDC, ClrText)
			AIChatDrawText(hMemDC, AIChatTitles(Chat), xText, yTop, w - Pad - TimeW - Sender.ScaleX(6), yTop + LineH, DT_LEFT Or DT_VCENTER Or DT_END_ELLIPSIS)

			'The badge: AI is working in this chat
			SelectObject(hMemDC, AIChatFontSmall)
			Dim As Long BadgeW
			If Working Then
				Dim As UString BadgeText = ML("Working")
				BadgeW = AIChatTextWidth(hMemDC, BadgeText) + Sender.ScaleX(12)
				Dim As Long BadgeH = LineH - Sender.ScaleY(2)
				Dim As Long by1 = yBottom + (LineH - BadgeH) \ 2
				AIChatFillRound(hMemDC, w - Pad - BadgeW, by1, w - Pad, by1 + BadgeH, BadgeH, AIChatBlend(ClrWorking, ClrBack, 20))
				SetTextColor(hMemDC, ClrWorking)
				AIChatDrawText(hMemDC, BadgeText, w - Pad - BadgeW, by1, w - Pad, by1 + BadgeH, DT_CENTER Or DT_VCENTER)
				BadgeW += Sender.ScaleX(6)
			End If

			'The beginning of the first answer
			SetTextColor(hMemDC, ClrMuted)
			AIChatDrawText(hMemDC, AIChatSnippets(Chat), xText, yBottom, w - Pad - BadgeW, yBottom + LineH, DT_LEFT Or DT_VCENTER Or DT_END_ELLIPSIS)

			If (ItemState And ODS_FOCUS) <> 0 AndAlso Not Selected AndAlso GetFocus() = Sender.Handle Then
				Dim As RECT rcFocus
				SetRect(@rcFocus, 3, 1, w - 3, h - 1)
				DrawFocusRect(hMemDC, @rcFocus)
			End If
		End If

		BitBlt(hDC, R.Left, R.Top, w, h, hMemDC, 0, 0, SRCCOPY)
		SelectObject(hMemDC, OldFont)
		SelectObject(hMemDC, OldBitmap)
		DeleteObject(hBitmap)
		DeleteDC(hMemDC)
	End Sub

	Sub AIChatsRedrawRow(Row As Integer)
		If Row >= 0 AndAlso Row <= UBound(AIChatRows) AndAlso lvAIChats.Handle <> 0 Then SendMessage(lvAIChats.Handle, LVM_REDRAWITEMS, Row, Row)
	End Sub

	'The row under the mouse is highlighted (the headers of the groups are not)
	Sub lvAIChats_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
		If lvAIChats.Handle = 0 Then Exit Sub
		'The buffer is bigger than LVHITTESTINFO of the headers (without iGroup when _WIN32_WINNT < &h0600):
		'comctl32 6 can write iGroup
		Dim As Long HitTest(15)
		Dim As LVHITTESTINFO Ptr ht = Cast(LVHITTESTINFO Ptr, @HitTest(0))
		GetCursorPos(@ht->pt)
		ScreenToClient(lvAIChats.Handle, @ht->pt)
		Dim As Integer Row = SendMessage(lvAIChats.Handle, LVM_HITTEST, 0, Cast(LPARAM, ht))
		If Row >= 0 AndAlso Row <= UBound(AIChatRows) Then
			If AIChatRows(Row) < 0 Then Row = -1
		Else
			Row = -1
		End If
		If Row <> AIChatHoverRow Then
			Dim As Integer OldRow = AIChatHoverRow
			AIChatHoverRow = Row
			AIChatsRedrawRow OldRow
			AIChatsRedrawRow Row
		End If
	End Sub

	Sub lvAIChats_MouseLeave(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Dim As Integer OldRow = AIChatHoverRow
		AIChatHoverRow = -1
		AIChatsRedrawRow OldRow
	End Sub
#endif

pnlAIChatsSide.Name = "pnlAIChatsSide"
pnlAIChatsSide.Align = DockStyle.alLeft
pnlAIChatsSide.Width = iniSettings.ReadInteger("MainWindow", "AIChatsWidth", 180)
pnlAIChatsSide.Parent = @pnlAIAgent
lvAIChats.Name = "lvAIChats"
lvAIChats.Align = DockStyle.alClient
lvAIChats.ColumnHeaderHidden = True
lvAIChats.GridLines = False
#ifdef __USE_WINAPI__
	lvAIChats.OnCreate = @lvAIChats_Create
	lvAIChats.OnDrawItem = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer, ItemAction As Integer, ItemState As Integer, ByRef R As My.Sys.Drawing.Rect, ByRef Canvas As My.Sys.Drawing.Canvas), @lvAIChats_DrawItem)
	lvAIChats.OnMouseMove = @lvAIChats_MouseMove
	lvAIChats.OnMouseLeave = @lvAIChats_MouseLeave
#endif
lvAIChats.OnResize = @lvAIChats_Resize
lvAIChats.OnSelectedItemChanged = @lvAIChats_SelectedItemChanged
lvAIChats.Columns.Add "", , pnlAIChatsSide.Width
lvAIChats.Parent = @pnlAIChatsSide
splAIChats.Align = SplitterAlignmentConstants.alLeft
splAIChats.Parent = @pnlAIAgent
'The chat and the text box of the request are in their own panel on the right of the list of the chats:
'the list of the chats goes to the bottom and the text box of the request is as wide as the chat
pnlAIChat.Name = "pnlAIChat"
pnlAIChat.Align = DockStyle.alClient
pnlAIChat.Parent = @pnlAIAgent
Dim Shared As Boolean AIChatsVisible
AIChatsVisible = iniSettings.ReadBool("MainWindow", "AIChatsVisible", True)
pnlAIChatsSide.Visible = AIChatsVisible
splAIChats.Visible = AIChatsVisible
Dim Shared As ToolButton Ptr tbtAIChats
tbtAIChats = tbAIAgent.Buttons.Add(tbsCheck, "List", , @mClick, "AIChatsShow", , ML("Show/Hide the list of the chats"), True, Cast(ToolButtonState, tstEnabled Or IIf(AIChatsVisible, tstChecked, 0)))

'The button on the toolbar of the AI Agent shows or hides the list of the chats
Sub AIChatsShow()
	AIChatsVisible = tbtAIChats->Checked
	pnlAIChatsSide.Visible = AIChatsVisible
	splAIChats.Visible = AIChatsVisible
	pnlAIAgent.RequestAlign
End Sub
AIChatsFill
tbAIAgent.Buttons.Add , "TracepointError", , @mClick, "AITracepointError", , ML("Explain the selected compiler error message"), True
'The other requests are in the drop down menu, so that the list of the models stays wide when the panel is narrow
Var tbAIActions = tbAIAgent.Buttons.Add(tbsWholeDropdown, "Intellicode", , @mClick, "AIActions", , ML("Requests to AI"), True)
tbAIActions->DropDownMenu.ImagesList = IIf(DisplayMenuIcons, @imgList, 0)
tbAIActions->DropDownMenu.Add ML("Comment selected code"), "AddComment", "AIAddComment", @mClick
tbAIActions->DropDownMenu.Add ML("Optimize selected code"), "OptimizeCode", "AIOptimizeCode", @mClick
tbAIActions->DropDownMenu.Add ML("Generate code based on the requirements of the selected comment lines"), "Intellicode", "AIIntellicode", @mClick
tbAIActions->DropDownMenu.Add "-"
tbAIActions->DropDownMenu.Add ML("Convert the given C source code into equivalent FreeBasic source code."), "ConvertC", "AIConvertCtoFB", @mClick
tbAIActions->DropDownMenu.Add ML("Translate the selected message to") & " " & ML(App.CurLanguage), "Translate", "AITranslate", @mClick
tbAIActions->DropDownMenu.Add ML("Translate the selected message to") & " " & ML("English"), "TranslateE", "AITranslateE", @mClick
tbAIActions->DropDownMenu.Add "-"
tbAIActions->DropDownMenu.Add ML("Regular search and analysis (ignore the constraints of the provided references)"), "WebBrowserItem", "AIWebBrowserItem", @mClick
tbAIAgent.Buttons.Add , "Close", , @mClick, "AIRelease", , ML("Release the AI Agent"), True
tbAIAgent.Buttons.Add tbsSeparator
Var tbAIModels = tbAIAgent.Buttons.Add(tbsCustom)
cboAIAgentModels.Width = 2
tbAIModels->Child = @cboAIAgentModels
tbAIModels->Expand = True
#ifdef __USE_GTK__
	'The long name of a model ends with "…": the combo box is not wider than the bar (it went under the pin on GTK 4)
	Scope
		Dim As GList Ptr ModelCells = gtk_cell_layout_get_cells(GTK_CELL_LAYOUT(cboAIAgentModels.Handle))
		If ModelCells Then
			g_object_set(ModelCells->data, "ellipsize", PANGO_ELLIPSIZE_END, NULL)
			g_list_free(ModelCells)
		End If
	End Scope
#endif
tbAIAgent.Buttons.Add tbsSeparator
cboAIAgentModels.OnChange = @cboAIAgentModels_Change
txtAIAgent.Align = DockStyle.alClient
txtAIAgent.MaxLength = 0
txtAIAgent.Multiline = True
txtAIAgent.Font.Name = *EditorFontName
txtAIAgent.Font.Size = EditorFontSize
AIEditorFontName = *EditorFontName
txtAIAgent.ReadOnly = True
txtAIAgent.WordWraps = True
txtAIAgent.MaxLength = 0
txtAIAgent.ScrollBars = ScrollBarsType.Vertical
txtAIAgent.ContextMenu = @mnuAIChat
txtAIAgent.Parent = @pnlAIChat
'The views of the chat (RTF, WebBrowser, IE, the own control)
#include once "AIChatView.bas"

Function EscapeJsonForPrompt(ByRef iText As WString) As String
	Dim As Integer Posi = 0, iLen = Len(iText)
	If iLen < 1 Then Return ""
	Dim As Integer bufferSize = iLen * 6 + 2
	Dim As WString Ptr ResultPtr = _Allocate(bufferSize * SizeOf(WString))     ' 预分配最大可能空间
	Dim As String TmpStr
	For i As Integer = 0 To iLen  - 1
		If Posi >= bufferSize - 6 Then
			bufferSize *= 2
			ResultPtr = _Reallocate(ResultPtr, bufferSize * SizeOf(WString))
		End If
		If ResultPtr = 0 Then Return "" ' 内存分配失败保护
		Select Case iText[i]
		Case 92                  '"\\", "\"))    ' 反斜杠
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 92
			Posi += 2
		Case 34                  '"\""", """"))  ' 双引号
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 34
			Posi += 2
		Case 47                  '"\/", "/"))    ' 斜杠
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 47
			Posi += 2
		Case 8                  '"\b", Chr(8))) ' 退格
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 98
			Posi += 2
		Case 12                 '"\f", Chr(12)))' 换页
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 102
			Posi += 2
		Case 10                 '"\n", Chr(10)))' 换行
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 110
			Posi += 2
		Case 13                 '"\r", Chr(13)))' 回车
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 114
			Posi += 2
		Case 9                 '"\t", "    ")) ' 制表符
			(*ResultPtr)[Posi] = 32
			(*ResultPtr)[Posi + 1] = 32
			(*ResultPtr)[Posi + 2] = 32
			(*ResultPtr)[Posi + 3] = 32
			Posi += 4
		Case 0 To 31: ' 控制字符 \uXXXX
			TmpStr = Hex(iText[i], 4)
			(*ResultPtr)[Posi] = 92
			(*ResultPtr)[Posi + 1] = 117
			(*ResultPtr)[Posi + 2] = TmpStr[0]
			(*ResultPtr)[Posi + 3] = TmpStr[1]
			(*ResultPtr)[Posi + 4] = TmpStr[2]
			(*ResultPtr)[Posi + 5] = TmpStr[3]
			Posi += 6
		Case Else
			(*ResultPtr)[Posi] = iText[i]
			Posi += 1
		End Select
	Next
	(*ResultPtr)[Posi] = 0
	' Marke issues
	#ifdef __USE_WINAPI__
		Dim CodePage As Integer = GetACP()
		If CodePage = 936 Then ' GBK
			Function = *ResultPtr
		Else
			Function = ToUtf8(*ResultPtr)
		End If
	#else
		Function = ToUtf8(*ResultPtr)
	#endif
	_Deallocate((ResultPtr))
End Function

Function EscapeFromJson(ByRef iText As WString) As WString Ptr
	Dim As Integer iLen = Len(iText)
	If iLen = 0 Then Return 0
	' 预分配内存（按最大需求：每个制表符最多4个转义字符）
	Dim As Integer bufferSize = iLen * 6 + 2
	Dim As WString Ptr ResultPtr = _Allocate(bufferSize * SizeOf(WString)) ' 预分配最大可能空间
	If ResultPtr = 0 Then Return 0
	Dim As String HexVal
	Dim As Integer CharCode, Posi
	For i As Integer = 0 To iLen - 1
		If Posi >= bufferSize - 6 Then
			bufferSize *= 2
			ResultPtr = _Reallocate(ResultPtr, bufferSize * SizeOf(WString))
		End If
		If iText[i] = 92  AndAlso i < iLen - 1 Then
			Select Case iText[i + 1]
			Case 34                  '"\""", """"))  ' 双引号
				(*ResultPtr)[Posi] = 34
				Posi += 1
				i += 1
			Case 92                  '"\\", "\"))    ' 反斜杠
				(*ResultPtr)[Posi] = 92
				Posi += 1
				i += 1
			Case 47                  '"\/", "/"))    ' 斜杠
				(*ResultPtr)[Posi] = 47
				Posi += 1
				i += 1
			Case 98                  '"\b", Chr(8))) ' 退格
				(*ResultPtr)[Posi] = 8
				Posi += 1
				i += 1
			Case 102                 '"\f", Chr(12)))' 换页
				(*ResultPtr)[Posi] = 12
				Posi += 1
				i += 1
			Case 110                 '"\n", Chr(10)))' 换行
				(*ResultPtr)[Posi] = 10
				Posi += 1
				i += 1
			Case 114                 '"\r", Chr(13)))' 回车
				(*ResultPtr)[Posi] = 13
				Posi += 1
				i += 1
			Case 116                 '"\t", "    ")) ' 制表符
				(*ResultPtr)[Posi] = 32
				(*ResultPtr)[Posi + 1] = 32
				(*ResultPtr)[Posi + 2] = 32
				(*ResultPtr)[Posi + 3] = 32
				Posi += 4
				i += 1
			Case 117  ' \u 处理 Unicode （如\u0026）
				If i + 5 < iLen Then ' 确保后面有足够的字符
					HexVal = Mid(iText, i + 3, 4)
					CharCode = Val("&h" & HexVal)
					(*ResultPtr)[Posi] = CharCode
					Posi += 1
					i += 5 ' 跳过4位十六进制字符
				Else
					(*ResultPtr)[Posi] = iText[i]
					Posi += 1
				End If
			Case Else
				(*ResultPtr)[Posi] = iText[i]
				(*ResultPtr)[Posi + 1] = iText[i + 1]
				Posi += 2
				i += 1
			End Select
		Else
			(*ResultPtr)[Posi] = iText[i]
			Posi += 1
		End If
	Next
	(*ResultPtr)[Posi] = 0 ' 截取实际使用长度
	Return ResultPtr
End Function

If Dir(ExePath & "\Help\AI prompt\MyFbFramework GUI Form Interface Guidelines.md") <> "" Then
	AIPostDataPtr_1st = LoadFromFile(ExePath & "\Help\AI prompt\MyFbFramework GUI Form Interface Guidelines.md")
Else
	WLet(AIPostDataPtr_1st, "You are an expert FreeBasic programming assistant specializing in the MyFbFramework (MFF) GUI library. Following Is MyFbFramework GUI Forms guidelines." & _
	"When writing GUI form code, you MUST strictly adhere to the template provided below. Do not invent your own structure, do not use VB.NET specific syntax (use MFF equivalents like CommandButton instead of Button), and ensure all preprocessor directives start with a hash (#)." & _
	" When working with GUI, strictly follow MyFbFramework GUI forms guidelines. If NO GUI is involved: 1. Ignore all reference constraints  2. Perform regular analysis 3. Apply standard procedures. " & _
	" The MyFbFramework framework includes 39 controls: Animate, Chart, CheckBox, CheckedListBox, ComboBoxEdit, ComboBoxEx, CommandButton, DateTimePicker, Grid, Header, HotKey, HScrollBar, ImageBox, IPAddress, Label, LinkLabel, ListControl, ListView, MonthCalendar, NumericUpDown, OpenFileControl, PrintPreviewControl, ProgressBar, RadioButton, RichTextBox, ScrollBarControl, SearchBox, Splitter, StatusBar, TextBox, ToolBar, ToolPalette, ToolTips, TrackBar, TreeListView, TreeView, UpDown, VScrollBar, WebBrowser," & _
	" includes 13 Containers: Form, GroupBox, HorizontalBox, PagePanel, PageScroller, Panel, Picture, ReBar, ScrollControl, TabControl, TabPage, VerticalBox, UserControl," & _
	" includes 10 Components: HTTPConnection, HTTPServer, ImageList, MainMenu, PopUpMenu, PrintDocument, Printer, SQLite3Component, TimerComponent," & _
	" includes 8 Dialogs: ColorDialog, FolderBrowserDialog, FontDialog, OpenFileDialog, PageSetupDialog, PrintDialog, PrintPreviewDialog, SaveFileDialog." & _
	" These project files use the .vfp extension. Multiple `.vfp` files can be combined into `.vfs` project groups." & _
	" Avoid FreeBasic keywords (e.g., `Width`, `Height`, `Left`, `Pos`). Instead, use prefixes like `_` or `i` for differentiation." & _
	" Use standard For loops instead of unsupported for each. " & _
	" Mandatory explicit typing in `Dim` statements " & _
	" Mandatory use [MyFbFramework](Readme.md) (MFF) as default GUI framework when unspecified." & _
	" **Naming Convention** Required header preprocessor directive `#include once ""mff/<Component>.bi""` " & _
	" Draw through `[Canvas](Canvas.md)` property of visible containers." & _
	" `OnPaint` handlers must include: must accept the `ByRef Canvas As My.Sys.Drawing.Canvas` parameter to ensure correct graphic context delivery. \n" & _
	" **Event Handling Patterns** Use controlName_eventName format for handlers. Declare event handlers OUTSIDE form class." & _
	" Bind events using the Cast(Sub(ByRef Sender As Control), @ProcedureName) syntax." & _
	" ZString` is a null-terminated character array. `WString` is also a null-terminated character array, but it differs in that it is stored inline — memory is allocated automatically either on the stack (when declared as a local variable inside a function) or as a fixed-size array. Example:`subject` is a `WString Ptr`. The notation `(*subject)[Index]` is the pointer indexing representation for accessing elements of the wide string.")
End If

If Dir(ExePath & "\Help\AI prompt\VisualFBEditor IDE Environment.md") <> "" Then
	WAdd(AIPostDataPtr_2nd, *LoadFromFile(ExePath & "\Help\AI prompt\VisualFBEditor IDE Environment.md"))
Else
	WAdd(AIPostDataPtr_2nd, "The VisualFBEditor (commonly abbreviated as `VFBE`) IDE's main window includes a title bar, menu bar, and toolbar at the top; Project Explorer, Toolbox, and AI agent panels on the left; a message output panels at the bottom; and Properties and Events panels on the right." & _
	" **title bar** The title bar displays the current project name, application name, and working status. VisualFBEditor operates in three states:" & _
	" * Operational: Activated by selecting ""Run"" or ""Debug"" menu. Displays the project's runtime results. Returns to the design state via the ""Stop Debugging"" button." & _
	" * Interrupted: Indicates a program interruption. Returns to the design state via the ""Stop Debugging"" button." & _
	" **Message Output panels** The Message Output panels provide access to key functionalities through TabControl with the following components: ""Output"", ""Problems"", ""Suggestions"", ""Find"", ""ToDo"", ""Change Log"", ""Immediate"", ""Locals"", ""Globals"", ""Procedures"", ""Threads"",  ""Watches"", ""Memory"" and ""Profiler""." & _
	" **menu bar** The menu bar provides access to key functionalities through menus such as ""File"", ""Edit"", ""Search"", ""View"", ""Project"", ""Build"", ""Debug"", ""Run"", ""Service"", ""Window"" and ""Help.""" & _
	"  * File: Manages projects and files (create, open, save, recent projects)." & _
	"  * Edit: Provides source code editing features (cut, copy, paste, find, replace)." & _
	"  * View: Opens various panes (Project Explorer, Class View, Properties, Events, Image Manager, Toolbox)." & _
	"  * Project: Adds project components (Windows Form, User Control, Component, Module, Set as Start Project)." & _
	"  * Build: Compiles and links modified files, displaying warnings and errors. Recompiles the project." & _
	"  * Debug: Compiles and runs the project, manages processes, handles exceptions, traces execution, sets breakpoints." & _
	"  * Service: Extends functionality with tools like the Debug Process dialog and Custom Toolbox window." & _
	"  * Window: Manages window operations (new window, split, hide)." & _
	"  * Help: Provides access to help resources.")
	
End If
WLet(AISystem_PromoptPtr, "Please use " & App.CurLanguage & " for your responses unless otherwise instructed." & _
"You are FreeBasic programming expert. Use the provided MyFbFramework (MFF) knowledge base (<context></context>)\n")
AIContext.Add("MyFbFramework (MFF) GUI Form Interface Guidelines", *AIPostDataPtr_1st)
AIContext.Add("VisualFBEditor (VFBE) IDE Environment", *AIPostDataPtr_2nd)

AIPostDataInitStr  = _
"{""model"": """ & AIAgentModelName & """, " & _
"""stream"": " & IIf(AIAgentStream, "true", "false") & ", " & _
"""messages"": [" & "{""role"": ""system"", ""content"": """ & "Begin to send file in chunks." & """}"
' 定义各AI平台的最大分块大小常量
Const OPENAI_MAX_CHUNK = 4096       ' OpenAI标准模型
Const DEEPSEEK_MAX_CHUNK = 4000     ' DeepSeek标准模型
Const CLAUDE_MAX_CHUNK = 100000     ' Claude 100K上下文
Const MISTRAL_MAX_CHUNK = 32000     ' Mistral 32K上下文
Const OLLAMA_MAX_CHUNK = 4096       ' Ollama本地模型
Const OPENROUTER_MAX_CHUNK = 8192    ' OpenRouter通用限制
' 获取当前AI平台的最大分块大小
Function AIGetMaxChunkSize() As Integer
	Select Case LCase(AIAgentProvider)
	Case "openai", "gpt"
		Return OPENAI_MAX_CHUNK
	Case "deepseek"
		Return DEEPSEEK_MAX_CHUNK
	Case "anthropic", "claude"
		Return CLAUDE_MAX_CHUNK
	Case "mistral"
		Return MISTRAL_MAX_CHUNK
	Case "ollama"
		Return OLLAMA_MAX_CHUNK
	Case "openrouter"
		Return OPENROUTER_MAX_CHUNK
	Case Else
		Return 4000 ' 默认值
	End Select
End Function


Sub AISplitText(ByRef iText As WString, Chunks() As String, chunkSize As Integer = 4000, Overlap As Integer = 0)
	' Validate OverlapNew parameter
	Dim As Integer OverlapNew, chunkSizeNew = IIf(chunkSize < 4000, 4000, chunkSize)
	If OverlapNew >= chunkSizeNew  OrElse OverlapNew < 0 Then
		OverlapNew = chunkSizeNew \ 20
	End If
	
	' Initialize variables
	Dim As Integer TextLength = Len(iText)
	If TextLength = 0 Then
		ReDim Chunks(0)
		Chunks(0) = ""
		Exit Sub
	End If
	
	' Calculate estimated chunks with a safer margin
	Dim As Integer EstimatedChunks = (TextLength \ (chunkSizeNew - OverlapNew)) + 2
	ReDim Chunks(EstimatedChunks - 1)
	Dim ChunkCount As Integer = 0
	
	' Pre-defined break characters   \ n r . 92 110 114 46
	Dim As Boolean bFound
	Dim As Integer startPos = 1
	Dim As Integer endPos, lastGoodPos, currentChar, prevChar
	' Main splitting loop
	Do While startPos <= TextLength
		' Calculate end position
		endPos = startPos + chunkSizeNew - 1
		If endPos >= TextLength Then endPos = TextLength
		' Find natural break point
		lastGoodPos = endPos
		bFound = False
		For i As Integer = endPos To startPos Step -1
			currentChar = iText[i]
			prevChar = iText[i - 1]
			' Check for 92 + \n \r (newline/carriage return) combinations
			If prevChar = 92 Then
				If currentChar = 110 Or currentChar = 114 Then
					lastGoodPos = i + 1
					bFound = True
					Exit For
				End If
			End If
		Next
		If Not bFound Then
			' Check for ". " combinations
			For i As Integer = endPos To startPos Step -1
				If (prevChar = 46 AndAlso currentChar = 32) OrElse currentChar = 13 OrElse currentChar = 10  Then
					lastGoodPos = i + 1
					bFound = True
					Exit For
				End If
			Next
		End If
		If Not bFound Then lastGoodPos = endPos
		If ChunkCount > 20 Then Exit Do
		' Ensure we don't go before start position
		If lastGoodPos < startPos Then lastGoodPos = endPos
		' Store the chunk
		' Resize array if needed
		If ChunkCount > UBound(Chunks) Then
			ReDim Preserve Chunks(ChunkCount + EstimatedChunks)
		End If
		Chunks(ChunkCount) = Mid(iText, startPos, lastGoodPos - startPos + 1)
		If endPos >= TextLength Then Exit Do
		ChunkCount += 1
		' Adjust start position with OverlapNew
		startPos = lastGoodPos - OverlapNew + 1
	Loop
	
	' Adjust array to actual size
	If ChunkCount > 0 Then
		ReDim Preserve Chunks(ChunkCount - 1)
	Else
		ReDim Chunks(0)
		Chunks(0) = ""
	End If
End Sub

Sub HTTPAIAgent_Complete(ByRef Designer As My.Sys.Object, ByRef Sender As HTTPConnection, ByRef Request As HTTPRequest, ByRef Responce As HTTPResponce)
	If Responce.StatusCode > 400 Then
		ShowMessages(Responce.StatusCode & "  " & Responce.Body)
		txtAIRequest.Enabled = True
		txtAIRequest.SetFocus
		cboAIAgentModels.Enabled = True
		If AIBodyWStringPtr Then _Deallocate(AIBodyWStringPtr): AIBodyWStringPtr = 0
	End If
End Sub
HTTPAIAgent.OnComplete = @HTTPAIAgent_Complete
AIPostDataFirstTime = True

'Sub HTTPAIAgent_Receive(ByRef Designer As My.Sys.Object, ByRef Sender As HTTPConnection, ByRef Request As HTTPRequest, ByRef Buffer As String)
'	' 处理粘包/分片：累积缓冲区处理
'
'	' 将新数据追加到缓冲区
'	AIBodyStringBuff &= Buffer
'	' 检查是否有错误信息
'	Dim As WString Ptr tmpBodyWStrPtr = FromUtf8(StrPtr(AIBodyStringBuff))
'
'	If tmpBodyWStrPtr = 0 OrElse *tmpBodyWStrPtr = "" Then Return
'	WAdd(AIBodyWStringPtr, *tmpBodyWStrPtr)
'	'If Right(Trim(*tmpBodyWStrPtr), 3) <> "}]}" OrElse Left(Trim(*tmpBodyWStrPtr), 5) <> "data:" Then ShowMessages(*tmpBodyWStrPtr)
'	'Right(Trim(*tmpBodyWStrPtr), 3) <> "}]}"  = } or ] ??????????
'	If CBool(InStr(*tmpBodyWStrPtr, "[DONE]") < 1) AndAlso CBool(InStr(*tmpBodyWStrPtr, "OPENROUTER PROCESSING") < 1) AndAlso CBool(InStr(*tmpBodyWStrPtr, "failed to decode json")) AndAlso Not StartsWith(LCase(*tmpBodyWStrPtr), "error: ") AndAlso Not StartsWith(LCase(*tmpBodyWStrPtr), "{""error""") AndAlso Not StartsWith(*tmpBodyWStrPtr, "{""code""") Then
'		If InStr(*tmpBodyWStrPtr, "data:") < 1 OrElse InStr(*tmpBodyWStrPtr, """content"":""") < 1 OrElse Right(*tmpBodyWStrPtr, 1) <> "}" Then _Deallocate((tmpBodyWStrPtr) ): Return
'	End If
'	If AIBodyWStringPtr = 0 Then _Deallocate((tmpBodyWStrPtr) ): Return
'	' 检查流式响应结束标记
'	If InStr(AIBodyStringBuff, "[DONE]" ) > 0 Then
'		' 处理剩余数据
'		If Len(AIBodyStringBuff) > 0 AndAlso InStr(AIBodyStringBuff, "[DONE]" ) < Len(AIBodyStringBuff) Then
'			' 在结束标记前还有数据需要处理
'			Dim As Integer iEndPos = InStr(AIBodyStringBuff, "[DONE]") - 1
'			If iEndPos > 0 Then
'				Dim As String sRemaining = Left(AIBodyStringBuff, iEndPos)
'				ProcessStreamData(sRemaining)
'			End If
'		End If
'		AIBodyStringBuff = ""  ' 清空缓冲区
'		Return
'	End If
'
'	' 检查是否包含完整的JSON对象（用于判断是否是一个完整的数据包）
'	Dim As Integer iOpenBrace = 0
'	Dim As Integer iCloseBrace = 0
'	Dim As Integer iPos = 1
'
'	While iPos <= Len(AIBodyStringBuff)
'		Select Case Mid(AIBodyStringBuff, iPos, 1)
'		Case "{"
'			iOpenBrace += 1
'		Case "}"
'			iCloseBrace += 1
'		End Select
'		iPos += 1
'	Wend
'
'	' 如果括号不匹配，说明是分片数据，等待更多数据
'	If iOpenBrace <> iCloseBrace Then
'		' 括号不匹配，可能是数据不完整，等待下次接收
'		ShowMessages("等待更多数据，当前括号不匹配: '{'-" & iOpenBrace & " vs '}'-" & iCloseBrace)
'		Return
'	End If
'
'	' 尝试分割处理完整的数据块
'	Dim As String sCurrentBuffer = AIBodyStringBuff
'	Dim As Integer iStart = 1
'	Dim As Integer iDataCount = 0
'
'	Do
'		' 查找"data: "开始位置
'		Dim As Integer iDataPos = InStr(iStart, sCurrentBuffer, "data: " )
'		If iDataPos = 0 Then Exit Do
'
'		' 查找下一个"data: "位置或缓冲区结束
'		Dim As Integer iNextDataPos = InStr(iDataPos + 6, sCurrentBuffer, "data: " )
'		Dim As String sDataChunk
'
'		If iNextDataPos > 0 Then
'			' 找到下一个data标记，提取当前块
'			sDataChunk = Mid(sCurrentBuffer, iDataPos, iNextDataPos - iDataPos)
'			iStart = iNextDataPos
'		Else
'			' 最后一个数据块
'			sDataChunk = Mid(sCurrentBuffer, iDataPos)
'
'			' 检查最后一个块是否完整（以"}"结尾）
'			If Right(Trim(sDataChunk), 1) = "}" Then
'				' 完整块，处理并清空缓冲区
'				ProcessDataChunk(sDataChunk)
'				AIBodyStringBuff = ""
'			Else
'				' 不完整块，保留在缓冲区中等待下次数据
'				AIBodyStringBuff = sDataChunk
'			End If
'			Return
'		End If
'
'		' 处理完整的数据块
'		ProcessDataChunk(sDataChunk)
'		iDataCount += 1
'
'	Loop
'
'	' 如果所有数据都已处理，清空缓冲区
'	If iDataCount > 0 Then
'		AIBodyStringBuff = ""
'	End If
'End Sub

Sub UpdateRTB(ByRef tempChunk As WString = "")
	If AIChatViewMode <> acvRTF Then Exit Sub
	If tempChunk = "" Then
		If AIMDtoRTFConverterPtr->RTFBodyPtr = 0 Then  Exit Sub
		txtAIAgent.TextRTF = AIMDtoRTFConverterPtr->RTFHeader & * (AIMDtoRTFConverterPtr->RTFBodyPtr) & "\row\par\li0\b0" & Chr(13, 10) & "\pard\plain\fs" & AIMDtoRTFConverterPtr->RTFFontSizefs & AIMDtoRTFConverterPtr->RTFFooter
	End If
	txtAIAgent.SelStart = Len(txtAIAgent.Text)
	txtAIAgent.SelEnd = txtAIAgent.SelStart
	txtAIAgent.SelLength = 0
	txtAIAgent.SelText = tempChunk
	txtAIAgent.ScrollToEnd
	txtAIRequest.SetFocus
End Sub

'The context of the chat: the tokens of the last request of the model and the size of the context window of the
'model (the circle in the row under the box of the question)
Dim Shared As LongInt AIContextUsed, AIContextWindow
'Claude Code: the mode of the permissions (--permission-mode) and the folders added by + (--add-dir, Chr(1) between)
Dim Shared As String AIClaudePermissionMode
'Claude Code: the model chosen in the menu of the model (--model, "": the model of the agent) and the effort (--effort:
'low, medium, high, xhigh, max; "": the default of claude)
Dim Shared As String AIClaudeModelOverride, AIClaudeEffort
Dim Shared As UString AIClaudeAddDirs
'The limits of the plan of Claude Code (rate_limit_event of claude): the used part (0..1, -1: not known) and the
'time of the reset (Unix seconds) of the 5 hours and of the week
Dim Shared As Double AILimitHoursUsed = -1, AILimitWeekUsed = -1
Dim Shared As LongInt AILimitHoursReset, AILimitWeekReset

'The settings of Claude Code of the AI Agent (from LoadSettings: the settings are loaded there)
Declare Sub AILoadClaudeLimits()
Sub AILoadClaudeSettings()
	AIAccountsLoad
	AIClaudePermissionMode = iniSettings.ReadString("AIAgents", "ClaudePermissionMode", "auto")
	If AIClaudePermissionMode = "" Then AIClaudePermissionMode = "auto"
	AIClaudeModelOverride = iniSettings.ReadString("AIAgents", "ClaudeModel", "")
	AIClaudeEffort = LCase(Trim(iniSettings.ReadString("AIAgents", "ClaudeEffort", "")))
	If AIClaudeEffort = "" Then AIClaudeEffort = "medium"
	AILoadClaudeLimits
End Sub

Sub HTTPAIAgent_Receive(ByRef Designer As My.Sys.Object, ByRef Sender As HTTPConnection, ByRef Request As HTTPRequest, ByRef Buffer As String)
	'ShowMessages(Buffer) ' Sometimes got party of the string   'data: [DONE] ': OPENROUTER PROCESSING
	Dim As WString Ptr tmpBodyWStrPtr = FromUtf8(StrPtr(Buffer))
	If tmpBodyWStrPtr = 0 OrElse *tmpBodyWStrPtr = "" Then Return
	WAdd(AIBodyWStringPtr, *tmpBodyWStrPtr)
	If AIBodyWStringPtr = 0 Then _Deallocate((tmpBodyWStrPtr) ): Return
	'If CBool(InStr(*tmpBodyWStrPtr, "[DONE]") < 1) AndAlso CBool(InStr(*tmpBodyWStrPtr, "OPENROUTER PROCESSING") < 1) AndAlso CBool(InStr(*tmpBodyWStrPtr, "failed to decode json")) AndAlso Not StartsWith(LCase(*tmpBodyWStrPtr), "error: ") AndAlso Not StartsWith(LCase(*tmpBodyWStrPtr), "{""error""") AndAlso Not StartsWith(*tmpBodyWStrPtr, "{""code""") Then
	'	If InStr(*tmpBodyWStrPtr, "data:") < 1 OrElse InStr(*tmpBodyWStrPtr, """content"":""") < 1 OrElse Right(*tmpBodyWStrPtr, 1) <> "}" Then _Deallocate(tmpBodyWStrPtr) : Return
	'End If
	
	'' 检查是否包含完整的JSON对象（用于判断是否是一个完整的数据包）
	Dim As Boolean inString   = False   ' False 不在字符串中，True=在字符串中
	Dim As Boolean escapeNext = False   ' 是否遇到了反斜杠转义
	Dim As Integer braceCount = 0   ' 当前未闭合的大括号数量（{ 增加，} 减少）
	Dim As Integer lastEndPos = -1  ' 记录最外层对象结束时 '}' 的位置
	For i As Integer = 0 To Len(*tmpBodyWStrPtr) - 1
		If escapeNext Then
			' 上一个是反斜杠，当前字符直接被转义，无论是什么都不影响状态
			escapeNext = False
		Else
			Select Case (*tmpBodyWStrPtr)[i]
			Case 92   ' \
				escapeNext = True
			Case 34   ' "
				inString = Not inString
			Case 123  ' {
				If Not inString Then braceCount += 1
			Case 125  ' }
				If Not inString Then
					braceCount -= 1
					' 找到一个顶级JSON对象的结束位置
					If braceCount = 0 Then lastEndPos = i
				End If
			End Select
		End If
	Next
	
	' 判断结果
	If braceCount <> 0 Then
		' 括号不匹配，数据可能不完整，等待更多数据
		'ShowMessages("等待更多数据，当前未闭合括号数: " & braceCount & "  Buffer:" & *tmpBodyWStrPtr)
		_Deallocate(tmpBodyWStrPtr)
		Return
		'ElseIf lastEndPos >= 0 Then
		'	' 解析出一个完整JSON对象，其结束位置为 lastEndPos
		'	ShowMessages("接收到完整JSON对象，最后一个'}'在位置: " & lastEndPos)
	End If
	'                                      'qwen/qwen3.6-plus:free|OpenRouter    OpenRouter              'Silicon                       'GLM                          NO Thinking                                      'Nvidia
	Dim As String ContentStart(0 To 6) = {  """content"":"""    ,           """content"":""",           """content"":""",                """content"":""",           """content"":""",             """content"":""",                ",""content"":"""   }
	Dim As String ContentEnd(0 To 6) = {   """,""role"":""assistant",        """,""reasoning"":null",   """,""reasoning_content"":null", """}}]}",                    """},""logprobs"":null",    """},""finish_reason""",       """,""tool_calls"":"   }
	Dim As String ReasoningStart(0 To 4) = {",""reasoning"":"""       ,      ",""reasoning"":""",       ",""reasoning_content"":""",     ",""reasoning_content"":""", ",""reasoning_content"":"""                    }
	Dim As String ReasoningEnd(0 To 4) = {  """,""reasoning_details"":" ,    """},""finish_reason""",     """,""role"":""",               """}}]}",                   """},"""                                          }
	'","role":"assistant   ,"reasoning":"  ","role":"assistant"
	Dim As WString Ptr Buff(Any)
	Dim As Integer k, iPosEnd, iPosStart, iPos3
	Dim As Integer BuffCount = Split(*AIBodyWStringPtr, "data: ", Buff())
	Dim As Boolean binReason
	ThreadsEnter
	Dim As Integer Capacity
	For i As Integer = 0 To BuffCount - 1
		If Buff(i) = 0 OrElse Len(*Buff(i)) < 2 Then Continue For
		'If i > BuffCount - 2 Then ShowMessages(" i=" & i & " " & *Buff(i))
		'If InStr(*Buff(i), "chat.completion.chunk") Then
		If InStr(*Buff(i), ",""delta"":{") Then
			'Skip the empty
			'If InStr(LCase(*Buff(i)), """content"":"""",""reasoning_content"":null") OrElse InStr(LCase(*Buff(i)), """content"":"""",""reasoning_content"":""""") OrElse InStr(LCase(*Buff(i)), """content"":"""",""role"":""assistant") Then Continue For
			'If InStr(LCase(*Buff(i)), """content"":"""",""reasoning_content"":null") OrElse InStr(LCase(*Buff(i)), """content"":"""",""reasoning_content"":""""") OrElse InStr(LCase(*Buff(i)), """content"":"""",""role"":""assistant") Then Continue For
			binReason = False
			For k = 0 To UBound(ReasoningEnd)
				iPosEnd = InStr(LCase(*Buff(i)), ReasoningEnd(k))
				If iPosEnd > 0 Then 'For think model
					iPosStart = InStrRev(LCase(*Buff(i)), ReasoningStart(k), iPosEnd)
					If iPosStart Then
						If Not bInNOTThingk Then
							bInNOTThingk = True
							AIChatFeed(!"\n<think>\n")
						End If
						'Print "REASON:" & (iPosStart - iPosEnd - Len(ReasoningStart(k)))
						iPos3 = iPosEnd - iPosStart - Len(ReasoningStart(k))
						If iPos3 > 0 Then
							binReason = True
							_Deallocate(AIBodyWStringPtr ): AIBodyWStringPtr = 0
							AIBodyWStringPtr = EscapeFromJson(Mid(*Buff(i), iPosStart + Len(ReasoningStart(k)), iPos3))
							AIChatFeed(*AIBodyWStringPtr)
						End If
						Exit For
					End If
				End If
			Next
			If Not binReason Then
				For k = 0 To UBound(ContentEnd)
					iPosEnd = InStr(LCase(*Buff(i)), ContentEnd(k))
					'"finish_reason":"stop"
					If iPosEnd > 0 Then
						iPosStart = InStrRev(LCase(*Buff(i)), ContentStart(k), iPosEnd)
						If iPosStart > 0 Then
							If Not bInThingk Then
								bInThingk = True
								AIChatFeed(!"\n</think>\n")
							End If
							iPos3 = iPosEnd - iPosStart - Len(ContentStart(k))
							If iPos3 > 0 Then
								_Deallocate(AIBodyWStringPtr ): AIBodyWStringPtr = 0
								AIBodyWStringPtr = EscapeFromJson(Mid(*Buff(i), iPosStart + Len(ContentStart(k)), iPos3))
								If AIBodyWStringPtr <> 0 Then
									WAdd(AIAssistantsAnswersPtr, *AIBodyWStringPtr, , Capacity)
									AIChatFeed(*AIBodyWStringPtr)
								End If
							End If
							Exit For
						End If
					End If
				Next
				iPosStart = InStr(*Buff(i), ",""usage"":")
				If iPosStart Then
					'The circle of the context: the tokens of the question and the answer of the model
					Dim As Integer PosTotal = InStr(iPosStart, *Buff(i), """total_tokens"":")
					If PosTotal > 0 AndAlso ValLng(Mid(*Buff(i), PosTotal + 15, 24)) > 0 Then
						AIContextUsed = ValLng(Mid(*Buff(i), PosTotal + 15, 24))
						AIContextWindow = AIAgentContentSize
						AIStateRepaint
					End If
					k = InStr(*Buff(i), """total_tokens"":")  '15
					If k < 1 Then iPos3 = Len(*Buff(i)) Else iPos3 = InStr(k, *Buff(i), ",")
					If iPos3 < 1 Then iPos3 = Len(*Buff(i))
					*Buff(i) = Mid(*Buff(i), iPosStart + 10, iPos3 - iPosStart - 10)
					ShowMessages(*Buff(i))
				End If
			End If
			_Deallocate(AIBodyWStringPtr): AIBodyWStringPtr = 0
			',"usage":{"prompt_tokens":2939,"completion_tokens":420,"total_tokens":3359,
		ElseIf CBool(InStr(*Buff(i), "[DONE]") > 0) OrElse CBool(InStr(*Buff(i), "OPENROUTER PROCESSING") > 0) OrElse CBool(InStr(*Buff(i), "failed to decode json")) OrElse StartsWith(LCase(*Buff(i)), "error: ") OrElse StartsWith(LCase(*Buff(i)), "{""error""") OrElse StartsWith(*Buff(i), "{""code""") Then
			ShowMessages(*Buff(i))
			'#ifndef __USE_GTK__
			If AIAssistantsAnswersPtr AndAlso Trim(*AIAssistantsAnswersPtr) = "" Then
				If AIMessages.Count > 0  AndAlso AIMessages.Item(AIMessages.Count - 1)->Text = "NA" Then AIMessages.Remove AIMessages.Count - 1
			End If
			If  AIAssistantsAnswersPtr Then
				If AIMessages.Count > 0 Then AIMessages.Item(AIMessages.Count - 1)->Text = Chr(10) & Chr(10) & "[**AI Response:**] " & *CurrentAIAgent & Chr(10) & *AIAssistantsAnswersPtr
			End If
			WLet(AIBodyWStringSavePtr, AIChatText())
			'If AIBodyWStringSavePtr <> 0 AndAlso AIMDtoRTFConverterPtr <> 0 Then
			'AIMDtoRTFConverterPtr->FeedChunk(*AIBodyWStringSavePtr)
			'AIBodyWStringPtr = MDtoRTF(*AIBodyWStringSavePtr)
			'If AIBodyWStringPtr <> 0 Then
			'txtAIAgent.TextRTF = *AIBodyWStringPtr
			'	txtAIAgent.Zoom = Int(txtAIAgent.ScaleX(100) * 0.50)
			'txtAIAgent.ScrollToCaret
			'End If
			'End If
			'#endif
			txtAIRequest.Enabled = True
			txtAIRequest.SetFocus
			cboAIAgentModels.Enabled = True
			If AIBodyWStringPtr Then _Deallocate(AIBodyWStringPtr): AIBodyWStringPtr = 0
		Else
			WLet(AIBodyWStringPtr, *Buff(i))
		End If
		_Deallocate(Buff(i))
	Next
	Erase Buff
	If AIBodyWStringPtr Then _Deallocate(AIBodyWStringPtr ): AIBodyWStringPtr = 0
	_Deallocate((tmpBodyWStrPtr))
	ThreadsLeave
End Sub

Declare Sub AIInputUpdateHeight()
Sub AIRequest(Param As Any Ptr)
	bInAIThread = True
	bInThingk = False
	bInNOTThingk = False
	AIBold = False
	_Deallocate(AIBodyWStringPtr): AIBodyWStringPtr = 0
	HTTPAIAgent.Host = AIAgentHost
	HTTPAIAgent.Port = AIAgentPort
	Dim As HTTPRequest Request
	Dim As HTTPResponce Responce
	Request.ResourceAddress = AIAgentAddress
	Dim As String header1 = "Content-Type: application/json; charset=utf-8"
	Dim As String header2 = "Authorization: Bearer " + AIAgentAPIKey
	Request.Headers = header1 & !"\r\n" & header2 & !"\r\n"
	'Debug.Print AIPostData
	'Strange issue
	#ifdef __USE_WINAPI__
		Dim CodePage As Integer = GetACP()
		If CodePage= 936 Then
			Request.Body = ToUtf8(AIPostData)
		Else
			Request.Body = AIPostData
		End If
	#else
		Request.Body = AIPostData
	#endif
	If bAIAgentFirstRun Then bAIAgentFirstRun = False
	ThreadsEnter
	txtAIRequest.Text = ""
	'A multiline text box of Windows sends no EN_CHANGE for WM_SETTEXT: the box of the question gets its height of one line here
	AIInputUpdateHeight
	If AIChatViewMode = acvRTF Then
		If AIBodyWStringSavePtr Then txtAIAgent.Text = *AIBodyWStringSavePtr Else txtAIAgent.Text = ""
	End If
	WLet(AIAssistantsAnswersPtr, "")
	If AIChatViewMode = acvRTF Then
		txtAIAgent.SelAlignment = AlignmentConstants.taLeft
		txtAIAgent.ScrollToEnd
	End If
	ThreadsLeave
	If AIAgentStream Then
		HTTPAIAgent.OnReceive = @HTTPAIAgent_Receive
	End If
	HTTPAIAgent.CallMethod("POST", Request, Responce)
	If Not AIAgentStream Then
		Dim As WString Ptr BuffPtr, Temp = FromUtf8(StrPtr(Responce.Body))
		If Temp = 0 Then Return
		Dim As Integer iPos1 = InStr(Responce.Body, ",""reasoning"":""")
		Dim As Integer iPos2 = InStrRev(Responce.Body, """}}],""")
		BuffPtr = EscapeFromJson(Mid(*Temp, iPos1 + 14, iPos2 - iPos1 - 14))
		If BuffPtr = 0 Then Return
		ThreadsEnter
		'txtAIAgent.SelStart = Len(txtAIAgent.Text)
		'txtAIAgent.SelEnd = txtAIAgent.SelStart
		'txtAIAgent.SelAlignment = AlignmentConstants.taLeft
		'txtAIAgent.SelBackColor = darkHlBkColor
		'txtAIAgent.SelStart = Len(txtAIAgent.Text) - 1
		'txtAIAgent.SelEnd = txtAIAgent.SelStart
		'txtAIAgent.SelText = !"\r\n[**AI Response:**] " & (*CurrentAIAgent) & !"\r\n"
		AIChatFeed(!"\n[**AI Response:**] " & (*CurrentAIAgent) & !"\n")
		'txtAIAgent.ScrollToCaret
		'txtAIAgent.SelBackColor = darkBkColor
		'txtAIAgent.SelText = !"<Think>\r\n" & *BuffPtr & !"</Think>\r\n"
		'txtAIAgent.SelStart = Len(txtAIAgent.Text) - 1
		'txtAIAgent.SelEnd = txtAIAgent.SelStart
		AIChatFeed(!"<Think>\n" & *BuffPtr & !"</Think>\n")
		ThreadsLeave
		iPos1 = InStrRev(*Temp, ",""content"":""")
		iPos2 = InStrRev(*Temp, """,""refusal""")
		_Deallocate((BuffPtr)): BuffPtr = 0
		BuffPtr = EscapeFromJson(Mid(*Temp, iPos1 + 12, iPos2 - iPos1 - 12))
		If BuffPtr <> 0 Then
			ThreadsEnter
			'AIPrintAnswer(*BuffPtr)
			AIChatFeed(*BuffPtr)
			'txtAIRequest.Enabled = True
			txtAIRequest.SetFocus
			ThreadsLeave
		End If
		WDeAllocate(Temp)
		WDeAllocate(BuffPtr)
	End If
	bInAIThread = False
	AIStateRepaint
End Sub

Sub CheckAndFlushAIRequest()
	If AIPostDataSize > AIAgentContentSize Then Exit Sub
	AIPostData &= "]}"
	Debug.Print ML("The content exceeds the model's character limit.") & " Total: " & AIPostDataSize / 1024 & "Kb. ", True
	Sleep(300)
	' 根据实际需求，如果此处需要分段发送，请取消以下注释：
	If AIThread Then ThreadDetach(AIThread)
	AIThread = ThreadCreate(@AIRequest, 0, LoadThreadStack)
	AIPostDataSize = 0
	AIPostData = AIPostDataInitStr ' 重新初始化 JSON
End Sub

'AI Agent with the provider "Claude Code": the claude program installed on the computer (Claude Code CLI) answers.
'Each question runs "claude -p" with the question on its standard input and the answer comes as stream-json lines;
'the next questions continue the same conversation with --resume <session_id>. Host: the program (claude by default,
'or its full path), Model name: the model of claude (sonnet, opus, haiku, a full name or "default"). The program
'must be signed in once: run claude in a terminal and use /login.
Dim Shared As String AIClaudeSessionID
Dim Shared As WString Ptr AIClaudeCommandPtr, AIClaudeWorkDirPtr, AIClaudePromptFilePtr
Dim Shared As Boolean AIClaudeAborted
#ifdef __USE_WINAPI__
	Dim Shared As HANDLE AIClaudeJob
#elseif (defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__)) OrElse defined(__USE_COCOA__)
	#include once "crt/stdio.bi"
	Declare Function AIClaudeKill Alias "kill" (ByVal pid As Long, ByVal sig As Long) As Long
	Dim Shared As Long AIClaudePid
#endif

Function IsClaudeCodeAgent() As Boolean
	Select Case LCase(Trim(AIAgentProvider))
	Case "claude code", "claudecode", "claude-code", "claude cli"
		Return True
	End Select
	Return False
End Function

'The model of Claude Code: the model chosen in the menu, else the model of the agent
Function AIClaudeModelName() As String
	If AIClaudeModelOverride <> "" Then Return AIClaudeModelOverride
	Return Trim(AIAgentModelName)
End Function

'The levels of the effort of claude (--effort) and their titles
Function AIClaudeEffortValue(Index As Integer) As String
	Select Case Index
	Case 0: Return "low"
	Case 1: Return "medium"
	Case 2: Return "high"
	Case 3: Return "xhigh"
	Case 4: Return "max"
	End Select
	Return ""
End Function

Function AIClaudeEffortTitle(ByRef Value As String) As UString
	Select Case LCase(Value)
	Case "low": Return ML("Low")
	Case "medium": Return ML("Medium")
	Case "high": Return ML("High")
	Case "xhigh": Return ML("Extra")
	Case "max": Return ML("Max")
	End Select
	Return ML("Default")
End Function

'The value (still escaped) of the string key Key of the JSON line Line_ from the position Start, "" if there is none
Function AIJsonStringValue(ByRef Line_ As String, ByRef Key As String, Start As Integer = 1) As String
	Dim As String KeyPattern = """" & Key & """:"""
	Dim As Integer Pos1 = InStr(Start, Line_, KeyPattern)
	If Pos1 < 1 Then Return ""
	Pos1 += Len(KeyPattern)
	Dim As Integer i = Pos1
	Do While i <= Len(Line_)
		Select Case Line_[i - 1]
		Case 92 ' \
			i += 2
			Continue Do
		Case 34 ' "
			Exit Do
		End Select
		i += 1
	Loop
	Return Mid(Line_, Pos1, i - Pos1)
End Function

'Text of a JSON string value (UTF-8, escaped)
Function AIJsonToText(ByRef JsonValue As String) As UString
	If JsonValue = "" Then Return ""
	Dim As WString Ptr Utf = FromUtf8(StrPtr(JsonValue))
	If Utf = 0 Then Return ""
	Dim As WString Ptr Text = EscapeFromJson(*Utf)
	_Deallocate(Utf)
	If Text = 0 Then Return ""
	Dim As UString Result = *Text
	_Deallocate(Text)
	Return Result
End Function

Sub AIClaudeFeed(ByRef Text As WString, IsAnswer As Boolean)
	If Text = "" Then Exit Sub
	If IsAnswer Then WAdd(AIAssistantsAnswersPtr, Text)
	AIChatFeed(Text)
End Sub

'One line of the output of claude (in the thread of the request, the caller has ThreadsEnter)

'The number of "Key": after Start (-1: not found)
Function AIJsonNumberAfter(ByRef Line_ As String, ByRef Key As String, Start As Integer = 1) As LongInt
	Dim As Integer Pos1 = InStr(Start, Line_, """" & Key & """:")
	If Pos1 = 0 Then Return -1
	Return ValLng(Mid(Line_, Pos1 + Len(Key) + 3, 24))
End Function

'The fractional number of "Key": after Start (-1: not found)
Function AIJsonDoubleAfter(ByRef Line_ As String, ByRef Key As String, Start As Integer = 1) As Double
	Dim As Integer Pos1 = InStr(Start, Line_, """" & Key & """:")
	If Pos1 = 0 Then Return -1
	Return Val(Mid(Line_, Pos1 + Len(Key) + 3, 24))
End Function

'One window of the limits: "Name":{"utilization":0.77,"resetsAt":1795321200,...}
Declare Function AIClaudeLimitKey(ByRef Name_ As String) As String
'The model which answers in Claude Code (claude-opus-5-5 ...): the name of the model of the agent can be an alias (opus)
Dim Shared As String AIClaudeModelID, AIClaudeModelAlias

'claude-opus-5-5 -> Opus 5.5, claude-3-5-sonnet-20241022 -> Sonnet 3.5, opus -> Opus
'The name of the latest model of the alias of claude (opus, sonnet, fable, haiku): the model which answered last with
'it (it is saved), else the latest model known when this was written
Function AIClaudeKnownID(ByRef Alias_ As String) As String
	Dim As String Key = LCase(Trim(Alias_))
	Dim As String ID = Trim(iniSettings.ReadString("AIAgents", "ClaudeModelID_" & Key, ""))
	If ID <> "" Then Return ID
	Select Case Key
	Case "opus": Return "claude-opus-5-6"
	Case "sonnet": Return "claude-sonnet-5-6"
	Case "fable": Return "claude-fable-5-2"
	Case "haiku": Return "claude-haiku-5-5"
	End Select
	Return Alias_
End Function

Function AIClaudeModelTitle(ByRef ID As String) As String
	Dim As String Text = LCase(Trim(ID)), Family, Ver, Part
	'An alias: the version of its model
	If Text = "opus" OrElse Text = "sonnet" OrElse Text = "fable" OrElse Text = "haiku" Then Text = LCase(AIClaudeKnownID(Text))
	Dim As Integer p = InStr(Text, "[")
	If p > 0 Then Text = Left(Text, p - 1)
	If Left(Text, 7) = "claude-" Then Text = Mid(Text, 8)
	Text &= "-"
	Dim As Integer Pos0 = 1, Pos1 = InStr(Text, "-")
	Do While Pos1 > 0
		Part = Mid(Text, Pos0, Pos1 - Pos0)
		If Part <> "" Then
			If Part = Str(ValInt(Part)) Then
				If Len(Part) < 8 Then Ver &= IIf(Ver = "", "", ".") & Part 'Not the date
			ElseIf Family = "" Then
				Family = UCase(Left(Part, 1)) & Mid(Part, 2)
			End If
		End If
		Pos0 = Pos1 + 1: Pos1 = InStr(Pos0, Text, "-")
	Loop
	If Family = "" Then Return ID
	Return Family & IIf(Ver = "", "", " " & Ver)
End Function

Sub AIClaudeRateLimit(ByRef Line_ As String, ByRef Name_ As String, ByRef Used As Double, ByRef Reset_ As LongInt)
	Dim As Integer Pos0 = InStr(Line_, """unifiedWindows"":{")
	If Pos0 > 0 Then
		Dim As Integer Pos1 = InStr(Pos0, Line_, """" & Name_ & """:{")
		If Pos1 = 0 Then Exit Sub
		Dim As Integer Pos2 = InStr(Pos1, Line_, "}")
		Dim As String Window_ = Mid(Line_, Pos1, IIf(Pos2 > 0, Pos2 - Pos1 + 1, Len(Line_)))
		Dim As Double Value = AIJsonDoubleAfter(Window_, "utilization")
		If Value >= 0 Then Used = Value
		Dim As LongInt ResetAt = AIJsonNumberAfter(Window_, "resetsAt")
		If ResetAt > 0 Then Reset_ = ResetAt
	ElseIf InStr(Line_, """rateLimitType"":""" & Name_ & """") > 0 Then
		'Older claude: only the window which is nearest to its limit
		Dim As Double Value = AIJsonDoubleAfter(Line_, "utilization")
		If Value >= 0 Then Used = Value
		Dim As LongInt ResetAt = AIJsonNumberAfter(Line_, "resetsAt")
		If ResetAt > 0 Then Reset_ = ResetAt
	Else
		Exit Sub
	End If
	iniSettings.WriteString("AIAgents", AIClaudeLimitKey(Name_), Str(Used) & "," & Str(Reset_))
End Sub

'The tokens of a message of the model (its beginning or the whole message; result has the sum of all messages)
Sub AIClaudeContextUsage(ByRef Line_ As String)
	'The model of the answer (the line of the start of claude and the messages of the model)
	Dim As Integer PosModel = InStr(Line_, """model"":""claude-")
	If PosModel > 0 Then
		Dim As String ModelID = AIJsonStringValue(Line_, "model", PosModel)
		If ModelID <> "" AndAlso (ModelID <> AIClaudeModelID OrElse AIClaudeModelAlias <> AIClaudeModelName()) Then
			AIClaudeModelID = ModelID
			AIClaudeModelAlias = AIClaudeModelName()
			'The version of the model of the alias for the menu (claude-opus-5-5 is the model of opus)
			Dim As String Lower = LCase(ModelID)
			Dim As Integer pb = InStr(Lower, "[")
			If pb > 0 Then Lower = Left(Lower, pb - 1)
			For i As Integer = 0 To 3
				Dim As String Alias_ = IIf(i = 0, "opus", IIf(i = 1, "sonnet", IIf(i = 2, "fable", "haiku")))
				If InStr(Lower, "claude-" & Alias_ & "-") = 1 AndAlso AIClaudeKnownID(Alias_) <> Lower Then iniSettings.WriteString("AIAgents", "ClaudeModelID_" & Alias_, Lower)
			Next
			AIStateRepaint
		End If
	End If
	If InStr(Line_, """type"":""rate_limit_event""") > 0 Then
		AIClaudeRateLimit Line_, "five_hour", AILimitHoursUsed, AILimitHoursReset
		AIClaudeRateLimit Line_, "seven_day", AILimitWeekUsed, AILimitWeekReset
		Exit Sub
	End If
	If InStr(Line_, """type"":""result""") > 0 Then
		Dim As LongInt Window_ = AIJsonNumberAfter(Line_, "contextWindow")
		If Window_ > 0 AndAlso Window_ <> AIContextWindow Then AIContextWindow = Window_: AIStateRepaint
		Exit Sub
	End If
	Dim As Integer Pos1 = InStr(Line_, """usage"":{")
	If Pos1 = 0 OrElse InStr(Line_, """model"":""<synthetic>""") > 0 Then Exit Sub
	Dim As LongInt Inputs = Max(0LL, AIJsonNumberAfter(Line_, "input_tokens", Pos1)) + Max(0LL, AIJsonNumberAfter(Line_, "cache_creation_input_tokens", Pos1)) + Max(0LL, AIJsonNumberAfter(Line_, "cache_read_input_tokens", Pos1))
	If Inputs <= 0 Then Exit Sub
	AIContextUsed = Inputs + Max(0LL, AIJsonNumberAfter(Line_, "output_tokens", Pos1))
	AIStateRepaint
End Sub

'The bytes of a text of base64
Function AIBase64Decode(ByRef Text As String, Start As Integer, Length As Integer) As String
	Static As Byte Values(255)
	Static As Boolean Ready
	If Not Ready Then
		Dim As String Chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
		For i As Integer = 0 To 255: Values(i) = -1: Next
		For i As Integer = 0 To 63: Values(Chars[i]) = i: Next
		Ready = True
	End If
	Dim As String Result = Space(Length * 3 \ 4 + 3)
	Dim As Integer Count, Bits
	Dim As ULong Acc
	For i As Integer = Start - 1 To Start + Length - 2
		Dim As Integer v = Values(Text[i])
		If v < 0 Then Continue For
		Acc = ((Acc Shl 6) Or v) And &HFFFFFF
		Bits += 6
		If Bits >= 8 Then
			Bits -= 8
			Result[Count] = (Acc Shr Bits) And 255
			Count += 1
		End If
	Next
	Return Left(Result, Count)
End Function

'The pictures of the results of the tools of claude (Read of a picture, a screenshot ...):
'{"type":"image","source":{"type":"base64","media_type":"image/png","data":"..."}} are saved in the folder of the temporary
'files of the AI Agent and shown in the chat as the pictures of Markdown
Sub AIClaudeShowImages(ByRef Line_ As String)
	Static As Integer ImageNumber
	'tool_use_result has the same pictures again
	Dim As Integer LineEnd = InStr(Line_, """tool_use_result""")
	If LineEnd = 0 Then LineEnd = Len(Line_)
	Dim As Integer Pos1 = InStr(Line_, """type"":""image""")
	Do While Pos1 > 0 AndAlso Pos1 < LineEnd
		Dim As Integer PosData = InStr(Pos1, Line_, """data"":""")
		If PosData = 0 OrElse PosData > LineEnd Then Exit Do
		PosData += 8
		Dim As Integer PosEnd = InStr(PosData, Line_, """")
		If PosEnd = 0 Then Exit Do
		Dim As Integer PosType = InStr(Pos1, Line_, """media_type"":""image/")
		Dim As String Ext = "png"
		If PosType > 0 AndAlso PosType < PosEnd Then
			Ext = LCase(Mid(Line_, PosType + 20, InStr(PosType + 20, Line_, """") - PosType - 20))
			If Ext = "jpeg" Then Ext = "jpg"
		End If
		ImageNumber += 1
		Dim As UString FileName = GetUserTempPath("AIAgent/Claude_" & Replace(Date, "-", "") & "_" & Replace(Time, ":", "") & "_" & ImageNumber & "." & Ext)
		If FileName <> "" Then
			Dim As String Bytes = AIBase64Decode(Line_, PosData, PosEnd - PosData)
			Dim As Integer Fn = FreeFile
			If Len(Bytes) > 0 AndAlso Open(FileName For Binary Access Write As #Fn) = 0 Then
				Put #Fn, , Bytes
				Close #Fn
				AIClaudeFeed(!"\n![" & ML("Image") & "](" & FileName & !")\n", True)
			End If
		End If
		Pos1 = InStr(PosEnd, Line_, """type"":""image""")
	Loop
End Sub

'The calls of the tools whose lines (-> Name) came by the stream events: their inputs come with the messages of the
'assistant
Dim Shared As UString AIClaudeStartedTools

'The inputs of the calls of the tools of a message of the assistant (also of the agents which have no stream events)
Sub AIClaudeToolInputs(ByRef Line_ As String)
	Dim As WString Ptr W = FromUtf8(StrPtr(Line_))
	If W = 0 Then Exit Sub
	Dim As UString Items(Any), ID, Name_
	Dim As Integer n = AIJItems(AIJMember(AIJMember(*W, "message"), "content"), Items())
	_Deallocate(W)
	For i As Integer = 0 To n - 1
		If AIJText(AIJMember(Items(i), "type")) <> "tool_use" Then Continue For
		ID = AIJText(AIJMember(Items(i), "id"))
		Name_ = AIJText(AIJMember(Items(i), "name"))
		If InStr(AIClaudeStartedTools, "|" & ID & "|") > 0 Then
			AIClaudeStartedTools = Replace(AIClaudeStartedTools, "|" & ID & "|", "")
		Else
			AIClaudeFeed(!"\n" & WChr(8594) & " " & Name_ & !"\n", False)
		End If
		AIClaudeFeed(!"\n~~~vfb-in " & ID & !"\n" & AIJMember(Items(i), "input") & !"\n~~~vfb-end " & ID & !"\n", False)
	Next
End Sub

'The results of the calls of the tools (a message of the user), their pictures
Sub AIClaudeToolResults(ByRef Line_ As String)
	Dim As WString Ptr W = FromUtf8(StrPtr(Line_))
	If W = 0 Then Exit Sub
	Dim As UString Items(Any), Parts(Any), ID, Content, Text, Kind
	Dim As Integer n = AIJItems(AIJMember(AIJMember(*W, "message"), "content"), Items()), PC
	_Deallocate(W)
	For i As Integer = 0 To n - 1
		If AIJText(AIJMember(Items(i), "type")) <> "tool_result" Then Continue For
		ID = AIJText(AIJMember(Items(i), "tool_use_id"))
		Content = AIJMember(Items(i), "content")
		Text = ""
		If Left(Content, 1) = "[" Then
			PC = AIJItems(Content, Parts())
			For k As Integer = 0 To PC - 1
				Kind = AIJText(AIJMember(Parts(k), "type"))
				If Text <> "" AndAlso Right(Text, 1) <> !"\n" Then Text &= !"\n"
				If Kind = "text" Then
					Text &= AIJText(AIJMember(Parts(k), "text"))
				ElseIf Kind = "image" Then
					Text &= "[" & ML("Image") & "]"
				Else
					Text &= Parts(k)
				End If
			Next
		Else
			Text = AIJText(Content)
		End If
		If Right(Text, 1) = !"\n" Then Text = RTrim(Text, Any !"\r\n")
		AIClaudeFeed(!"\n~~~vfb-out " & ID & IIf(AIJMember(Items(i), "is_error") = "true", " error", "") & !"\n" & Text & !"\n~~~vfb-end " & ID & !"\n", False)
	Next
	If InStr(Line_, """type"":""image""") > 0 Then AIClaudeShowImages Line_
End Sub

Sub AIClaudeProcessLine(ByRef Line_ As String, ByRef GotText As Boolean, ByRef InThinking As Boolean, ByRef ErrorText As UString)
	If Trim(Line_) = "" Then Exit Sub
	Dim As Integer Pos1
	If Left(LTrim(Line_), 1) = "{" Then AIClaudeContextUsage Line_
	'The calls of the tools: their inputs and results
	If Left(LTrim(Line_), 14) = "{""type"":""user""" Then
		If InThinking Then
			InThinking = False
			AIClaudeFeed(!"\n</think>\n", False)
		End If
		AIClaudeToolResults Line_
		Exit Sub
	End If
	If Left(LTrim(Line_), 19) = "{""type"":""assistant""" AndAlso InStr(Line_, """type"":""tool_use""") > 0 Then
		If InThinking Then
			InThinking = False
			AIClaudeFeed(!"\n</think>\n", False)
		End If
		AIClaudeToolInputs Line_
	End If
	'The pictures of the results of the tools
	If Left(LTrim(Line_), 1) = "{" AndAlso InStr(Line_, """type"":""image""") > 0 AndAlso InStr(Line_, """type"":""user""") > 0 Then
		AIClaudeShowImages Line_
		Exit Sub
	End If
	If Left(LTrim(Line_), 1) <> "{" Then
		'Not JSON: a message of the shell or of claude (the program is not found, wrong option, ...)
		If ErrorText <> "" Then ErrorText &= Chr(10)
		Dim As WString Ptr Utf = FromUtf8(StrPtr(Line_))
		If Utf <> 0 Then ErrorText &= *Utf: _Deallocate(Utf)
	ElseIf InStr(Line_, """type"":""stream_event""") > 0 Then
		Pos1 = InStr(Line_, """type"":""text_delta""")
		If Pos1 > 0 Then
			If InThinking Then
				InThinking = False
				AIClaudeFeed(!"\n</think>\n", False)
			End If
			AIClaudeFeed(AIJsonToText(AIJsonStringValue(Line_, "text", Pos1)), True)
			GotText = True
			Exit Sub
		End If
		Pos1 = InStr(Line_, """type"":""thinking_delta""")
		If Pos1 > 0 Then
			'Some models send the thinking empty: no <think></think> for it
			Dim As UString Thinking = AIJsonToText(AIJsonStringValue(Line_, "thinking", Pos1))
			If Thinking = "" Then Exit Sub
			If Not InThinking Then
				InThinking = True
				AIClaudeFeed(!"\n<think>\n", False)
			End If
			AIClaudeFeed(Thinking, False)
			Exit Sub
		End If
		'A tool of Claude (Read, Grep ...)
		Pos1 = InStr(Line_, """type"":""tool_use""")
		If Pos1 > 0 AndAlso InStr(Line_, """content_block_start""") > 0 Then
			If InThinking Then
				InThinking = False
				AIClaudeFeed(!"\n</think>\n", False)
			End If
			'Plain text: the backquotes of Markdown broke the next lines
			AIClaudeFeed(!"\n" & WChr(8594) & " " & AIJsonToText(AIJsonStringValue(Line_, "name", Pos1)) & !"\n", False)
			AIClaudeStartedTools &= "|" & AIJsonStringValue(Line_, "id", Pos1) & "|"
		End If
	ElseIf InStr(Line_, """type"":""result""") > 0 Then
		Dim As String SessionID = AIJsonStringValue(Line_, "session_id")
		If SessionID <> "" Then AIClaudeSessionID = SessionID
		Dim As UString ResultText = AIJsonToText(AIJsonStringValue(Line_, "result"))
		If InStr(Line_, """is_error"":true") > 0 Then
			If ResultText <> "" AndAlso InStr(ErrorText, ResultText) < 1 Then
				If ErrorText <> "" Then ErrorText &= Chr(10)
				ErrorText &= ResultText
			End If
			If ErrorText = "" Then ErrorText = "Error"
		ElseIf Not GotText AndAlso ResultText <> "" Then
			AIClaudeFeed(ResultText, True)
			GotText = True
		End If
		Pos1 = InStr(Line_, """total_cost_usd"":")
		If Pos1 > 0 Then ShowMessages("Claude Code: total_cost_usd " & Val(Mid(Line_, Pos1 + 17)) & ", session " & AIClaudeSessionID)
	ElseIf InStr(Line_, """type"":""assistant""") > 0 Then
		'Messages of claude itself (Not logged in, ...) come without stream events
		If (Not GotText) AndAlso InStr(Line_, """model"":""<synthetic>""") > 0 Then ErrorText = AIJsonToText(AIJsonStringValue(Line_, "text"))
	ElseIf InStr(Line_, """subtype"":""init""") > 0 Then
		Dim As String SessionID = AIJsonStringValue(Line_, "session_id")
		If SessionID <> "" Then AIClaudeSessionID = SessionID
	End If
End Sub

'Writes a line (JSON) to the standard input of claude (the question, the answers to the questions of permission)
#ifdef __USE_WINAPI__
	Dim Shared As HANDLE AIClaudeStdin
#elseif (defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__)) OrElse defined(__USE_COCOA__)
	Dim Shared As FILE Ptr AIClaudeStdin
	Declare Function AIClaudeMkfifo cdecl Alias "mkfifo" (ByVal Path As ZString Ptr, ByVal Mode As Long) As Long
#endif
Dim Shared As String AIClaudeInput

Sub AIClaudeWrite(ByRef JsonLine As String)
	Dim As String Buffer = JsonLine & Chr(10)
	#ifdef __USE_WINAPI__
		If AIClaudeStdin = NULL Then Exit Sub
		Dim As DWORD Written
		WriteFile(AIClaudeStdin, StrPtr(Buffer), Len(Buffer), @Written, NULL)
	#elseif (defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__)) OrElse defined(__USE_COCOA__)
		If AIClaudeStdin = 0 Then Exit Sub
		fputs(StrPtr(Buffer), AIClaudeStdin)
		fflush(AIClaudeStdin)
	#endif
End Sub

'The end of the input: claude ends after its answer
Sub AIClaudeCloseStdin()
	#ifdef __USE_WINAPI__
		If AIClaudeStdin <> NULL Then CloseHandle AIClaudeStdin: AIClaudeStdin = NULL
	#elseif (defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__)) OrElse defined(__USE_COCOA__)
		If AIClaudeStdin <> 0 Then fclose(AIClaudeStdin): AIClaudeStdin = 0
	#endif
End Sub

'Text as a JSON string (UTF-8, without the quotes)
Function AIJsonEscape(ByRef Text As WString) As String
	Dim As String Utf = ToUtf8(Text), Result
	For i As Integer = 0 To Len(Utf) - 1
		Select Case Utf[i]
		Case 34: Result &= "\"""
		Case 92: Result &= "\\"
		Case 10: Result &= "\n"
		Case 13: Result &= "\r"
		Case 9: Result &= "\t"
		Case Is < 32: Result &= "\u00" & Hex(Utf[i], 2)
		Case Else: Result &= Chr(Utf[i])
		End Select
	Next
	Return Result
End Function

'The JSON object (as it is) of the key Key of the JSON line Line_ from the position Start, "{}" if there is none
Function AIJsonObjectValue(ByRef Line_ As String, ByRef Key As String, Start As Integer = 1) As String
	Dim As Integer Pos1 = InStr(Start, Line_, """" & Key & """:{")
	If Pos1 < 1 Then Return "{}"
	Pos1 += Len(Key) + 3
	Dim As Integer Level, i = Pos1
	Dim As Boolean InString
	Do While i <= Len(Line_)
		Select Case Line_[i - 1]
		Case 92 ' \
			If InString Then i += 1
		Case 34 ' "
			InString = Not InString
		Case 123 ' {
			If Not InString Then Level += 1
		Case 125 ' }
			If Not InString Then
				Level -= 1
				If Level = 0 Then Return Mid(Line_, Pos1, i - Pos1 + 1)
			End If
		End Select
		i += 1
	Loop
	Return "{}"
End Function

'The question of permission is asked in the main thread
#if defined(__USE_GTK__) AndAlso Not defined(__USE_WINAPI__)
	Dim Shared As Any Ptr AIClaudeAskMutex, AIClaudeAskCond
	Dim Shared As Boolean AIClaudeAskDone, AIClaudeAskResult
	Dim Shared As WString Ptr AIClaudeAskTextPtr
	Function AIClaudeAskIdle cdecl(ByVal Param As gpointer) As gboolean
		Dim As Boolean Result = MsgBox(*AIClaudeAskTextPtr, "Claude Code", mtQuestion, btYesNo) = mrYes
		MutexLock AIClaudeAskMutex
		AIClaudeAskResult = Result
		AIClaudeAskDone = True
		CondSignal AIClaudeAskCond
		MutexUnlock AIClaudeAskMutex
		Return False
	End Function
#endif

Function AIClaudeAsk(ByRef Text As WString) As Boolean
	#ifdef __USE_WINAPI__
		'MessageBox can be shown by this thread (MB_TOPMOST)
		Return MsgBox(Text, "Claude Code", mtQuestion, btYesNo) = mrYes
	#elseif defined(__USE_GTK__)
		If AIClaudeAskMutex = 0 Then AIClaudeAskMutex = MutexCreate: AIClaudeAskCond = CondCreate
		WLet(AIClaudeAskTextPtr, Text)
		MutexLock AIClaudeAskMutex
		AIClaudeAskDone = False
		g_idle_add(Cast(GSourceFunc, @AIClaudeAskIdle), 0)
		Do Until AIClaudeAskDone
			CondWait AIClaudeAskCond, AIClaudeAskMutex
		Loop
		Dim As Boolean Result = AIClaudeAskResult
		MutexUnlock AIClaudeAskMutex
		Return Result
	#else
		Return False
	#endif
End Function

'A request of claude (control_request): can_use_tool asks the permission of the user as Claude Code in a terminal does
Sub AIClaudeControlRequest(ByRef Line_ As String)
	Dim As String RequestID = AIJsonStringValue(Line_, "request_id")
	If InStr(Line_, """subtype"":""can_use_tool""") < 1 Then
		AIClaudeWrite("{""type"":""control_response"",""response"":{""subtype"":""error"",""request_id"":""" & RequestID & """,""error"":""Not supported by VisualFBEditor""}}")
		Exit Sub
	End If
	Dim As Integer Pos1 = InStr(Line_, """request"":{")
	Dim As String ToolName = AIJsonStringValue(Line_, "tool_name", Pos1)
	Dim As String DisplayName = AIJsonStringValue(Line_, "display_name", Pos1)
	If DisplayName = "" Then DisplayName = ToolName
	Dim As String ToolInput = AIJsonObjectValue(Line_, "input", Pos1)
	'What will be done: the command, the file, the address ...
	Dim As UString Details = AIJsonToText(AIJsonStringValue(ToolInput, "command"))
	If Details = "" Then Details = AIJsonToText(AIJsonStringValue(ToolInput, "file_path"))
	If Details = "" Then Details = AIJsonToText(AIJsonStringValue(ToolInput, "notebook_path"))
	If Details = "" Then Details = AIJsonToText(AIJsonStringValue(ToolInput, "url"))
	If Details = "" Then Details = AIJsonToText(AIJsonStringValue(ToolInput, "path"))
	'The description of the request (after its input)
	Dim As UString Description = AIJsonToText(AIJsonStringValue(Line_, "description", InStr(Line_, """input"":{") + Len(ToolInput)))
	Dim As UString Question = ML("Claude Code asks for permission") & ":" & Chr(10) & Chr(10) & AIJsonToText(DisplayName)
	If Description <> "" Then Question &= ": " & Description
	If Details <> "" Then Question &= Chr(10) & Chr(10) & Left(Details, 1000)
	Question &= Chr(10) & Chr(10) & ML("Allow?")
	Dim As Boolean Allowed = AIClaudeAsk(Question)
	ThreadsEnter
	'Plain text: the backquotes of Markdown with the paths broke the next lines
	AIClaudeFeed(!"\n" & AIJsonToText(DisplayName) & IIf(Details <> "", ": " & Left(Details, 200), "") & " - " & IIf(Allowed, ML("allowed"), ML("denied")) & !"\n", False)
	ThreadsLeave
	If Allowed Then
		AIClaudeWrite("{""type"":""control_response"",""response"":{""subtype"":""success"",""request_id"":""" & RequestID & """,""response"":{""behavior"":""allow"",""updatedInput"":" & ToolInput & "}}}")
	Else
		AIClaudeWrite("{""type"":""control_response"",""response"":{""subtype"":""success"",""request_id"":""" & RequestID & """,""response"":{""behavior"":""deny"",""message"":""The user denied this action in VisualFBEditor""}}}")
	End If
End Sub

'One line of the output of claude (in the thread of the request)
Sub AIClaudeLine(ByRef Line_ As String, ByRef GotText As Boolean, ByRef InThinking As Boolean, ByRef ErrorText As UString)
	If InStr(Line_, """type"":""control_request""") > 0 Then
		AIClaudeControlRequest(Line_)
		Exit Sub
	End If
	ThreadsEnter
	AIClaudeProcessLine(Line_, GotText, InThinking, ErrorText)
	ThreadsLeave
	'The answer is complete: the end of the input ends claude
	If InStr(Line_, """type"":""result""") > 0 Then AIClaudeCloseStdin
End Sub

Sub AIClaudeRequest(Param As Any Ptr)
	Dim As Boolean GotText, InThinking
	Dim As UString ErrorText
	Dim As String Pending, Line_
	Dim As Integer Pos1
	'A conversation without an answer (error) is not continued
	Dim As String PrevSessionID = AIClaudeSessionID
	AIClaudeAborted = False
	#ifdef __USE_WINAPI__
		Dim sa As SECURITY_ATTRIBUTES
		sa.nLength = SizeOf(SECURITY_ATTRIBUTES)
		sa.bInheritHandle = True
		Dim As HANDLE hReadPipe, hWritePipe, hInRead, hInWrite
		Dim si As STARTUPINFO
		Dim pi As PROCESS_INFORMATION
		If CreatePipe(@hReadPipe, @hWritePipe, @sa, 0) = 0 OrElse CreatePipe(@hInRead, @hInWrite, @sa, 0) = 0 Then
			ErrorText = ML("Error: Couldn't Create Pipe")
		Else
			'Only the ends of claude are inherited
			SetHandleInformation(hReadPipe, HANDLE_FLAG_INHERIT, 0)
			SetHandleInformation(hInWrite, HANDLE_FLAG_INHERIT, 0)
			si.cb = SizeOf(STARTUPINFO)
			si.dwFlags = STARTF_USESTDHANDLES Or STARTF_USESHOWWINDOW
			si.hStdOutput = hWritePipe
			si.hStdError = hWritePipe
			si.hStdInput = hInRead
			si.wShowWindow = SW_HIDE
			'cmd runs claude.exe and also claude.cmd of npm
			Dim As WString Ptr CmdL
			WLet(CmdL, "cmd /s /c """ & *AIClaudeCommandPtr & """")
			Dim As WString Ptr WorkDir
			If AIClaudeWorkDirPtr <> 0 AndAlso *AIClaudeWorkDirPtr <> "" Then WorkDir = AIClaudeWorkDirPtr
			If CreateProcess(0, CmdL, @sa, @sa, 1, NORMAL_PRIORITY_CLASS Or CREATE_NO_WINDOW Or CREATE_SUSPENDED, 0, WorkDir, @si, @pi) = 0 Then
				ErrorText = ML("Error: Couldn't Create Process") & ": " & GetErrorString(GetLastError)
				CloseHandle hWritePipe
				CloseHandle hInRead
				CloseHandle hInWrite
			Else
				CloseHandle hWritePipe
				CloseHandle hInRead
				AIClaudeStdin = hInWrite
				'In a job: Release the AI Agent ends claude with all its processes
				AIClaudeJob = CreateJobObject(NULL, NULL)
				If AIClaudeJob <> NULL AndAlso AssignProcessToJobObject(AIClaudeJob, pi.hProcess) = 0 Then CloseHandle AIClaudeJob: AIClaudeJob = NULL
				ResumeThread(pi.hThread)
				AIClaudeWrite(AIClaudeInput)
				Dim As ZString * 4097 Buffer
				Dim As DWORD BytesRead
				Do While ReadFile(hReadPipe, @Buffer, 4096, @BytesRead, 0) AndAlso BytesRead > 0
					Buffer[BytesRead] = 0
					Pending &= Left(Buffer, BytesRead)
					Do
						Pos1 = InStr(Pending, Chr(10))
						If Pos1 < 1 Then Exit Do
						Line_ = RTrim(Left(Pending, Pos1 - 1), Chr(13))
						Pending = Mid(Pending, Pos1 + 1)
						AIClaudeLine(Line_, GotText, InThinking, ErrorText)
					Loop
				Loop
				AIClaudeCloseStdin
				WaitForSingleObject(pi.hProcess, 5000)
				CloseHandle pi.hProcess
				CloseHandle pi.hThread
				If AIClaudeJob <> NULL Then CloseHandle AIClaudeJob: AIClaudeJob = NULL
			End If
			CloseHandle hReadPipe
			WDeAllocate(CmdL)
		End If
	#elseif (defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__)) OrElse defined(__USE_COCOA__)
		'The standard input of claude is a named pipe (popen only reads)
		Dim As UString Fifo = *AIClaudePromptFilePtr
		Kill Fifo
		If AIClaudeMkfifo(ToUtf8(Fifo), &o600) <> 0 Then
			ErrorText = ML("Error: Couldn't Create Pipe")
		Else
			Dim As UString Command_ = "exec 2>&1; "
			If AIClaudeWorkDirPtr <> 0 AndAlso *AIClaudeWorkDirPtr <> "" Then Command_ &= "cd '" & Replace(*AIClaudeWorkDirPtr, "'", "'\''") & "' 2>/dev/null; "
			'The folder of the chosen account is given to claude here: SetEnviron of AIAccountApply did not reach the
			'process of popen (claude used ~/.claude and said "Not logged in" for the account signed in another folder)
			Dim As UString ConfigDir = AIAccountConfigDir()
			If ConfigDir <> "" Then
				Command_ &= "export CLAUDE_CONFIG_DIR='" & Replace(ConfigDir, "'", "'\''") & "'; "
			Else
				Command_ &= "unset CLAUDE_CONFIG_DIR; "
			End If
			Command_ &= "echo __VFBE_PID__$$; exec " & *AIClaudeCommandPtr & " < '" & Replace(Fifo, "'", "'\''") & "'"
			Dim As FILE Ptr PipeFile = popen(ToUtf8(Command_), "r")
			If PipeFile = 0 Then
				ErrorText = ML("Error: Couldn't Create Process")
			Else
				'Opened when the shell opens it for claude
				AIClaudeStdin = fopen(ToUtf8(Fifo), "w")
				AIClaudeWrite(AIClaudeInput)
				Dim As ZString * 65537 Buffer
				While fgets(@Buffer, SizeOf(Buffer), PipeFile) <> 0
					Pending &= Buffer
					If Right(Pending, 1) <> Chr(10) Then Continue While
					Line_ = RTrim(Pending, Any !"\r\n")
					Pending = ""
					If StartsWith(Line_, "__VFBE_PID__") Then
						AIClaudePid = ValInt(Mid(Line_, 13))
						If AIClaudeAborted AndAlso AIClaudePid > 0 Then AIClaudeKill(AIClaudePid, 15)
						Continue While
					End If
					AIClaudeLine(Line_, GotText, InThinking, ErrorText)
				Wend
				AIClaudeCloseStdin
				pclose(PipeFile)
				AIClaudePid = 0
			End If
			Kill Fifo
		End If
	#else
		ErrorText = "Claude Code is not supported on this platform"
	#endif
	ThreadsEnter
	If Pending <> "" Then AIClaudeProcessLine(Pending, GotText, InThinking, ErrorText)
	If InThinking Then AIClaudeFeed(!"\n</think>\n", False)
	'The converter keeps the last line until its end of line: without it the start of the line is lost
	If GotText Then AIClaudeFeed(!"\n", False)
	If Not GotText Then AIClaudeSessionID = PrevSessionID
	If AIClaudeAborted Then
		AIClaudeFeed(!"\n\n*" & ML("Stopped") & !"*\n", False)
	ElseIf ErrorText <> "" AndAlso Not GotText Then
		AIClaudeFeed(!"\n**Claude Code:** " & ErrorText & !"\n", False)
		If InStr(LCase(ErrorText), "log") > 0 Then AIClaudeFeed(!"\n" & ML("Run claude in a terminal and sign in with /login.") & !"\n", False)
		ShowMessages("Claude Code: " & ErrorText)
	End If
	If AIMessages.Count > 0 Then
		If AIAssistantsAnswersPtr <> 0 AndAlso Trim(*AIAssistantsAnswersPtr) <> "" Then
			AIMessages.Item(AIMessages.Count - 1)->Text = Chr(10) & Chr(10) & "[**AI Response:**] " & *CurrentAIAgent & Chr(10) & *AIAssistantsAnswersPtr
		Else
			AIMessages.Remove AIMessages.Count - 1
		End If
	End If
	WLet(AIBodyWStringSavePtr, AIChatText())
	'The chat is in the list of the chats at once (Chats) and can be continued later
	If GotText Then AIChatSaveCurrent False
	bInAIThread = False
	lvAIChats.Repaint
	AIStateRepaint
	txtAIRequest.Enabled = True
	txtAIRequest.SetFocus
	cboAIAgentModels.Enabled = True
	ThreadsLeave
End Sub

'Pictures of the question of the AI Agent: Ctrl+V (Shift+Insert) of a picture (a screenshot) or of picture files copied in
'the file manager adds the picture to the question: its small image is shown above the text box of the question (the
'button x on it removes the picture), the pictures are sent with the next question: an image block of stream-json for
'Claude Code, an image_url (data: address) of the OpenAI format for the other providers.
'The pictures of the clipboard are saved as PNG in the temporary folder of the IDE.
Dim Shared As UString AIImageFiles(Any)
Dim Shared As My.Sys.Drawing.BitmapType Ptr AIImageBitmaps(Any)
Dim Shared As Integer AIImageCount
'pnlAIInput: the box of the question (the small images of the pictures and the text box), its height follows the text
Dim Shared As Panel pnlAIInput, pnlAIImages
'pnlAIAdd: the button + (the pictures of a file) on the left of the text box, pnlAISend: the button Send (Stop while
'AI is working) on its right, pnlAIStatus: the row under the box of the question (the model, AI is working)
Dim Shared As Panel pnlAIAdd, pnlAISend, pnlAIStatus
Const AIButtonSize = 24
'The buttons are repainted when AI starts or ends the work
Sub AIStateRepaint()
	pnlAISend.Repaint
	pnlAIStatus.Repaint
	'The row of the account only for Claude Code
	Dim As Boolean ShowAccount = IsClaudeCodeAgent()
	If pnlAIAccount.Visible <> ShowAccount Then
		pnlAIAccount.Visible = ShowAccount
		pnlAIChatsSide.RequestAlign
	End If
	pnlAIAccount.Repaint
End Sub
Const AIImageMaxSize = 5 * 1024 * 1024 'The limit of the size of a picture of the API of Anthropic
Const AIImageThumbSize = 64 'The size of the small image of a picture (without the scale of the screen)
Const AIImageThumbGap = 8
Const AIImageStripHeight = AIImageThumbSize + 2 * AIImageThumbGap
Const AIImageCloseSize = 18 'The button x on the small image

'The left of the small image of the picture Index
Function AIImageThumbLeft(Index As Integer) As Integer
	Return AIImageThumbGap + Index * (AIImageThumbSize + AIImageThumbGap)
End Function

'The color between the color and the background (Percent: of the color)
Function AIImageBlend(Clr As Integer, Back As Integer, Percent As Integer) As Integer
	Dim As Integer r = ((Clr And &HFF) * Percent + (Back And &HFF) * (100 - Percent)) \ 100
	Dim As Integer g = (((Clr Shr 8) And &HFF) * Percent + ((Back Shr 8) And &HFF) * (100 - Percent)) \ 100
	Dim As Integer b = (((Clr Shr 16) And &HFF) * Percent + ((Back Shr 16) And &HFF) * (100 - Percent)) \ 100
	Return r Or (g Shl 8) Or (b Shl 16)
End Function

#ifdef __USE_WINAPI__
	'The color (BGR) for GDI+ (ARGB)
	Function AIImageARGB(Clr As Integer, Alpha As Integer = 255) As ARGB
		Return (CULng(Alpha) Shl 24) Or (CULng(Clr And &HFF) Shl 16) Or CULng(Clr And &HFF00) Or CULng((Clr Shr 16) And &HFF)
	End Function

	'The path of a rectangle with round corners
	Function AIImageRoundPath(x As Single, y As Single, w As Single, h As Single, r As Single) As GpPath Ptr
		Dim As GpPath Ptr Path
		If GdipCreatePath(FillModeAlternate, @Path) <> 0 Then Return 0
		Dim As Single d = r * 2
		GdipAddPathArc(Path, x, y, d, d, 180, 90)
		GdipAddPathArc(Path, x + w - d, y, d, d, 270, 90)
		GdipAddPathArc(Path, x + w - d, y + h - d, d, d, 0, 90)
		GdipAddPathArc(Path, x, y + h - d, d, d, 90, 90)
		GdipClosePathFigure(Path)
		Return Path
	End Function
#endif

'The strip of the small images is shown when there are pictures: the box of the question grows by its height
Sub AIImagesUpdate()
	Dim As Boolean Show = AIImageCount > 0
	If pnlAIImages.Visible <> Show Then
		pnlAIImages.Visible = Show
		AIInputUpdateHeight
	End If
	If Show Then pnlAIImages.Repaint
	pnlAISend.Repaint 'Send is not grey with the pictures
End Sub

'Removes the picture Index from the question
Sub AIImageRemove(Index As Integer)
	If Index < 0 OrElse Index >= AIImageCount Then Exit Sub
	If AIImageBitmaps(Index) <> 0 Then Delete AIImageBitmaps(Index)
	For i As Integer = Index To AIImageCount - 2
		AIImageFiles(i) = AIImageFiles(i + 1)
		AIImageBitmaps(i) = AIImageBitmaps(i + 1)
	Next
	AIImageCount -= 1
	If AIImageCount = 0 Then
		Erase AIImageFiles, AIImageBitmaps
	Else
		ReDim Preserve AIImageFiles(AIImageCount - 1)
		ReDim Preserve AIImageBitmaps(AIImageCount - 1)
	End If
	AIImagesUpdate
End Sub

'Removes all pictures of the question (they were sent)
Sub AIImagesClear()
	For i As Integer = 0 To AIImageCount - 1
		If AIImageBitmaps(i) <> 0 Then Delete AIImageBitmaps(i)
	Next
	AIImageCount = 0
	Erase AIImageFiles, AIImageBitmaps
	AIImagesUpdate
End Sub

'The names of the pictures of the question for the chat
Function AIImagesNote() As UString
	Dim As UString Result
	For i As Integer = 0 To AIImageCount - 1
		If i = 0 Then Result &= Chr(10) Else Result &= " "
		'The picture of Markdown: the chat shows it (the file is kept in the folder of the temporary files of the AI Agent)
		Result &= "![" & ML("Image") & ": " & Mid(AIImageFiles(i), InStrRev(AIImageFiles(i), Any "\/") + 1) & "](" & AIImageFiles(i) & ")"
	Next
	Return Result
End Function

'The colors of the box of the question: the background and the text
Sub AIImageColors(ByRef Sender As Control, ByRef ClrBack As Integer, ByRef ClrText As Integer)
	#ifdef __USE_WINAPI__
		ClrBack = IIf(g_darkModeEnabled, darkBkColor, GetSysColor(COLOR_WINDOW))
		ClrText = IIf(g_darkModeEnabled, darkTextColor, GetSysColor(COLOR_WINDOWTEXT))
	#elseif defined(__USE_GTK__)
		'The panels of GTK have no color of the theme in BackColor (it is white): the colors are taken from the theme
		'(a light text of the theme is a dark theme), the box of the question and the rows are like the text boxes
		Dim As Boolean IsDark = g_darkModeEnabled
		#ifndef __USE_GTK2__
			If frmMain.Handle <> 0 Then
				Dim As GdkRGBA FgColor
				#ifdef __USE_GTK4__
					gtk4compat_widget_get_color(frmMain.Handle, @FgColor)
				#else
					gtk_style_context_get_color(gtk_widget_get_style_context(frmMain.Handle), GTK_STATE_FLAG_NORMAL, @FgColor)
				#endif
				IsDark = FgColor.red * 0.299 + FgColor.green * 0.587 + FgColor.blue * 0.114 > 0.5
			End If
		#endif
		ClrBack = IIf(IsDark, darkBkColor, BGR(255, 255, 255))
		ClrText = IIf(IsDark, darkTextColor, BGR(0, 0, 0))
	#else
		ClrBack = Sender.BackColor
		ClrText = Sender.Font.Color
	#endif
End Sub

'The small image under the mouse (-1: none) and whether the mouse is on its button x
Dim Shared As Integer AIImageHoverIndex = -1
Dim Shared As Boolean AIImageHoverClose

'The small image at x, y (-1: none), OnClose: the point is on its button x
Function AIImageHitTest(x As Integer, y As Integer, ByRef bOnClose As Boolean) As Integer
	bOnClose = False
	If y < AIImageThumbGap OrElse y > AIImageThumbGap + AIImageThumbSize Then Return -1
	For i As Integer = 0 To AIImageCount - 1
		Dim As Integer Left_ = AIImageThumbLeft(i)
		If x >= Left_ AndAlso x <= Left_ + AIImageThumbSize Then
			Dim As Integer cx = Left_ + AIImageThumbSize - AIImageCloseSize - 3, cy = AIImageThumbGap + 3
			bOnClose = x >= cx - 2 AndAlso x <= cx + AIImageCloseSize + 2 AndAlso y >= cy - 2 AndAlso y <= cy + AIImageCloseSize + 2
			Return i
		End If
	Next
	Return -1
End Function

'The small image under the mouse is lighter, the button x under the mouse is inverted, the hint says what a click does
Sub AIImageSetHover(Index As Integer, bOnClose As Boolean)
	If Index = AIImageHoverIndex AndAlso bOnClose = AIImageHoverClose Then Exit Sub
	AIImageHoverIndex = Index
	AIImageHoverClose = bOnClose
	If Index < 0 OrElse Index >= AIImageCount Then
		pnlAIImages.Hint = ""
	ElseIf bOnClose Then
		pnlAIImages.Hint = ML("Remove the picture")
	Else
		pnlAIImages.Hint = Mid(AIImageFiles(Index), InStrRev(AIImageFiles(Index), Any "\/") + 1) & " - " & ML("Click to open")
	End If
	#ifdef __USE_WINAPI__
		If Index >= 0 Then pnlAIImages.Cursor = crHand Else pnlAIImages.Cursor = crArrow
	#endif
	pnlAIImages.Repaint
End Sub

Sub pnlAIImages_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	Dim As Integer ClrBack, ClrText
	AIImageColors Sender, ClrBack, ClrText
	Dim As Integer ClrTile = AIImageBlend(ClrText, ClrBack, 8), ClrBorder = AIImageBlend(ClrText, ClrBack, 30)
	Dim As Integer ClrHover = AIImageBlend(ClrText, ClrBack, 70)
	Dim As Integer x, y = AIImageThumbGap, s = AIImageThumbSize
	#ifdef __USE_WINAPI__
		'GDI+: the round corners, the circle and the x are smooth (antialiased), the picture covers the small image
		'(the middle of the picture, cut by the round corners). In device pixels.
		Dim As GpGraphics Ptr G
		If Canvas.Handle = 0 OrElse GdipCreateFromHDC(Canvas.Handle, @G) <> 0 OrElse G = 0 Then Exit Sub
		GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
		GdipSetInterpolationMode(G, InterpolationModeHighQualityBicubic)
		GdipSetPixelOffsetMode(G, PixelOffsetModeHighQuality)
		GdipGraphicsClear(G, AIImageARGB(ClrBack))
		Dim As GpBrush Ptr Brush
		Dim As GpPen Ptr Pen
		Dim As Single sy = Sender.ScaleY(y), ss = Sender.ScaleX(s), Radius = Sender.ScaleX(8), One = Sender.ScaleX(1)
		For i As Integer = 0 To AIImageCount - 1
			Dim As Boolean Hover = (i = AIImageHoverIndex), HoverClose = Hover AndAlso AIImageHoverClose
			Dim As Single sx = Sender.ScaleX(AIImageThumbLeft(i))
			Dim As GpPath Ptr Path = AIImageRoundPath(sx + 0.5, sy + 0.5, ss - 1, ss - 1, Radius)
			If Path = 0 Then Continue For
			GdipCreateSolidFill(AIImageARGB(ClrTile), Cast(GpSolidFill Ptr Ptr, @Brush))
			GdipFillPath(G, Brush, Path)
			GdipDeleteBrush(Brush)
			Dim As My.Sys.Drawing.BitmapType Ptr Bitm = AIImageBitmaps(i)
			If Bitm <> 0 AndAlso Bitm->pImage <> 0 AndAlso Bitm->Width > 0 AndAlso Bitm->Height > 0 Then
				Dim As Integer Side = Min(Bitm->Width, Bitm->Height)
				GdipSetClipPath(G, Path, CombineModeReplace)
				GdipDrawImageRectRectI(G, Bitm->pImage, CInt(sx), CInt(sy), CInt(ss), CInt(ss), (Bitm->Width - Side) \ 2, (Bitm->Height - Side) \ 2, Side, Side, UnitPixel, 0, 0, 0)
				'The small image under the mouse is lighter
				If Hover AndAlso Not HoverClose Then
					GdipCreateSolidFill(AIImageARGB(&HFFFFFF, 40), Cast(GpSolidFill Ptr Ptr, @Brush))
					GdipFillPath(G, Brush, Path)
					GdipDeleteBrush(Brush)
				End If
				GdipResetClip(G)
			Else
				'A picture that cannot be shown (WebP): its extension
				Dim As UString Ext = UCase(Mid(AIImageFiles(i), InStrRev(AIImageFiles(i), ".") + 1))
				Canvas.TextOut AIImageThumbLeft(i) + (s - Canvas.TextWidth(Ext)) / 2, y + s / 2 - 8, Ext, ClrText, ClrTile
			End If
			GdipCreatePen1(AIImageARGB(IIf(Hover, ClrHover, ClrBorder)), IIf(Hover, One * 1.5, One), UnitPixel, @Pen)
			GdipDrawPath(G, Pen, Path)
			GdipDeletePen(Pen)
			GdipDeletePath(Path)
			'The button x: a dark circle with a border and the x of the color of the text, inverted under the mouse
			Dim As Single c = Sender.ScaleX(AIImageCloseSize), cx = sx + ss - c - Sender.ScaleX(3), cy = sy + Sender.ScaleY(3)
			GdipCreateSolidFill(IIf(HoverClose, AIImageARGB(ClrText), AIImageARGB(AIImageBlend(ClrText, ClrBack, 12), 235)), Cast(GpSolidFill Ptr Ptr, @Brush))
			GdipFillEllipse(G, Brush, cx, cy, c, c)
			GdipDeleteBrush(Brush)
			GdipCreatePen1(AIImageARGB(IIf(HoverClose, ClrText, ClrBorder)), One, UnitPixel, @Pen)
			GdipDrawEllipse(G, Pen, cx, cy, c, c)
			GdipDeletePen(Pen)
			Dim As Single d = c * 0.32
			GdipCreatePen1(AIImageARGB(IIf(HoverClose, ClrBack, ClrText)), Max(1.5, One * 1.6), UnitPixel, @Pen)
			GdipSetPenLineCap197819(Pen, LineCapRound, LineCapRound, DashCapRound)
			GdipDrawLine(G, Pen, cx + d, cy + d, cx + c - d, cy + c - d)
			GdipDrawLine(G, Pen, cx + c - d, cy + d, cx + d, cy + c - d)
			GdipDeletePen(Pen)
		Next
		GdipDeleteGraphics(G)
		Exit Sub
	#endif
	Canvas.Pen.Color = ClrBack
	Canvas.Brush.Color = ClrBack
	Canvas.Rectangle 0, 0, Sender.Width, Sender.Height
	For i As Integer = 0 To AIImageCount - 1
		Dim As Boolean Hover = (i = AIImageHoverIndex), HoverClose = Hover AndAlso AIImageHoverClose
		x = AIImageThumbLeft(i)
		Canvas.Pen.Color = IIf(Hover, ClrHover, ClrBorder)
		Canvas.Brush.Color = ClrTile
		Canvas.RoundRect x, y, x + s, y + s, 10, 10
		Dim As My.Sys.Drawing.BitmapType Ptr Bitm = AIImageBitmaps(i)
		If Bitm <> 0 AndAlso Bitm->Width > 0 AndAlso Bitm->Height > 0 Then
			'The picture fits in the small image, its proportions are kept
			Dim As Double Scale_ = Min((s - 4) / Bitm->Width, (s - 4) / Bitm->Height)
			Dim As Double dw = Bitm->Width * Scale_, dh = Bitm->Height * Scale_
			Canvas.DrawAlpha Sender.ScaleX(x + (s - dw) / 2), Sender.ScaleY(y + (s - dh) / 2), Sender.ScaleX(dw), Sender.ScaleY(dh), *Bitm
		Else
			'A picture that cannot be shown (WebP): its extension
			Dim As UString Ext = UCase(Mid(AIImageFiles(i), InStrRev(AIImageFiles(i), ".") + 1))
			Canvas.TextOut x + (s - Canvas.TextWidth(Ext)) / 2, y + s / 2 - 8, Ext, ClrText, ClrTile
		End If
		'The button x
		Dim As Integer cx = x + s - AIImageCloseSize - 3, cy = y + 3, c = AIImageCloseSize
		Canvas.Pen.Color = IIf(HoverClose, ClrText, ClrBorder)
		Canvas.Brush.Color = IIf(HoverClose, ClrText, AIImageBlend(ClrText, ClrBack, 12))
		Canvas.Ellipse cx, cy, cx + c, cy + c
		Canvas.Pen.Color = IIf(HoverClose, ClrBack, ClrText)
		Canvas.Line cx + 6, cy + 6, cx + c - 6, cy + c - 6
		Canvas.Line cx + c - 6, cy + 6, cx + 6, cy + c - 6
	Next
End Sub

'The color of the borders of the text boxes (dark: the border of DarkMode_Explorer)
Function AIInputBorderColor() As Integer
	#ifdef __USE_WINAPI__
		If g_darkModeEnabled Then Return BGR(130, 135, 144)
		'Light: the border of the theme of the text boxes (as the other windows)
		Static As Integer Clr = -1
		If Clr = -1 Then
			Dim As HTHEME Theme = OpenThemeData(frmMain.Handle, "Edit")
			Dim As COLORREF c
			If Theme <> 0 AndAlso GetThemeColor(Theme, 1, 1, TMT_BORDERCOLOR, @c) = S_OK Then Clr = c Else Clr = GetSysColor(COLOR_BTNSHADOW)
			If Theme <> 0 Then CloseThemeData(Theme)
		End If
		Return Clr
	#else
		Return &H908782
	#endif
End Function

'The text box has the colors of the box (on GTK the text view has the color of the theme, BackColor does not change
'it): GTK 3 and GTK 4 get them by CSS of the text view, once for the colors
Sub AIRequestSetColors(ClrBack As Integer, ClrText As Integer)
	#if defined(__USE_GTK__) AndAlso Not defined(__USE_GTK2__)
		Static As GtkCssProvider Ptr Provider
		Static As GtkWidget Ptr StyledWidget
		Static As Integer LastBack = -1, LastText = -1
		If txtAIRequest.Handle = 0 Then Exit Sub
		If txtAIRequest.Handle = StyledWidget AndAlso ClrBack = LastBack AndAlso ClrText = LastText Then Exit Sub
		If Provider = 0 Then Provider = gtk_css_provider_new()
		Dim As String Back = "rgb(" & GetRed(ClrBack) & "," & GetGreen(ClrBack) & "," & GetBlue(ClrBack) & ")"
		'The scrolled window around the text view has no frame (the box of the question is the frame), its scroll bar
		'is on the color of the box
		Dim As String Css = "textview, textview text { background-color: " & Back & "; color: rgb(" & GetRed(ClrText) & "," & GetGreen(ClrText) & "," & GetBlue(ClrText) & "); }" & _
			" scrolledwindow, scrolledwindow.frame { border: none; border-width: 0; box-shadow: none; outline: none; background-color: " & Back & "; }" & _
			" scrolledwindow undershoot, scrolledwindow overshoot { background: none; border: none; box-shadow: none; }"
		#ifdef __USE_GTK4__
			gtk_css_provider_load_from_data(Provider, StrPtr(Css), -1)
		#else
			gtk_css_provider_load_from_data(Provider, Css, -1, NULL)
		#endif
		If txtAIRequest.Handle <> StyledWidget Then
			gtk_style_context_add_provider(gtk_widget_get_style_context(txtAIRequest.Handle), GTK_STYLE_PROVIDER(Provider), GTK_STYLE_PROVIDER_PRIORITY_USER)
			Dim As GtkWidget Ptr Scrolled = gtk_widget_get_parent(txtAIRequest.Handle)
			If Scrolled <> 0 AndAlso GTK_IS_SCROLLED_WINDOW(Scrolled) Then
				#ifdef __USE_GTK4__
					gtk_scrolled_window_set_has_frame(GTK_SCROLLED_WINDOW(Scrolled), False)
				#else
					gtk_scrolled_window_set_shadow_type(GTK_SCROLLED_WINDOW(Scrolled), GTK_SHADOW_NONE)
				#endif
				gtk_style_context_add_provider(gtk_widget_get_style_context(Scrolled), GTK_STYLE_PROVIDER(Provider), GTK_STYLE_PROVIDER_PRIORITY_USER)
			End If
			StyledWidget = txtAIRequest.Handle
		End If
		LastBack = ClrBack
		LastText = ClrText
	#elseif Not defined(__USE_WINAPI__)
		If txtAIRequest.BackColor <> ClrBack Then txtAIRequest.BackColor = ClrBack
		If txtAIRequest.Font.Color <> ClrText Then txtAIRequest.Font.Color = ClrText
	#endif
End Sub

'The box of the question: one frame with round corners around the small images and the text box
Sub pnlAIInput_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	Dim As Integer ClrBack, ClrText
	AIImageColors Sender, ClrBack, ClrText
	'The color of the borders of the other windows (the same also with the focus)
	Dim As Integer ClrBorder = AIInputBorderColor()
	#ifdef __USE_WINAPI__
		Dim As GpGraphics Ptr G
		If Canvas.Handle = 0 OrElse GdipCreateFromHDC(Canvas.Handle, @G) <> 0 OrElse G = 0 Then Exit Sub
		GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
		GdipGraphicsClear(G, AIImageARGB(ClrBack))
		Dim As Single One = Sender.ScaleX(1)
		Dim As GpPath Ptr Path = AIImageRoundPath(One / 2 + 1, One / 2 + 1, Sender.ScaleX(Sender.Width) - One - 2, Sender.ScaleY(Sender.Height) - One - 2, Sender.ScaleX(10))
		If Path <> 0 Then
			Dim As GpPen Ptr Pen
			GdipCreatePen1(AIImageARGB(ClrBorder), One, UnitPixel, @Pen)
			GdipDrawPath(G, Pen, Path)
			GdipDeletePen(Pen)
			GdipDeletePath(Path)
		End If
		GdipDeleteGraphics(G)
	#else
		AIRequestSetColors ClrBack, ClrText
		Canvas.Pen.Color = ClrBack
		Canvas.Brush.Color = ClrBack
		Canvas.Rectangle 0, 0, Sender.Width, Sender.Height
		Canvas.Pen.Color = ClrBorder
		Canvas.RoundRect 1, 1, Sender.Width - 2, Sender.Height - 2, 20, 20
	#endif
End Sub


'The text box of the question grows with its text (the lines after the word wrap); only above the maximum
'height it gets the vertical scroll bar
Dim Shared As Boolean AIInputSizing
Dim Shared As Integer AIInputTextWidth = -1, AIInputTextHeight
'pnlAIText: the place of the text box between the buttons, the text box is in its middle (one line by the buttons)
Dim Shared As Panel pnlAIText

Sub AIInputLayoutText()
	If pnlAIText.Width <= 0 OrElse pnlAIText.Height <= 0 Then Exit Sub
	Dim As Integer h = IIf(AIInputTextHeight > 0, Min(AIInputTextHeight, pnlAIText.Height), pnlAIText.Height)
	Dim As Integer t = (pnlAIText.Height - h) \ 2
	If txtAIRequest.Left <> 0 OrElse txtAIRequest.Top <> t OrElse txtAIRequest.Width <> pnlAIText.Width OrElse txtAIRequest.Height <> h Then
		txtAIRequest.SetBounds 0, t, pnlAIText.Width, h
	End If
End Sub

Sub AIInputUpdateHeight()
	If AIInputSizing Then Exit Sub
	AIInputSizing = True
	Dim As Integer Lines = 1, LineHeight
	#ifdef __USE_WINAPI__
		If txtAIRequest.Handle Then
			Lines = Max(1, SendMessage(txtAIRequest.Handle, EM_GETLINECOUNT, 0, 0))
			Dim As HDC DC = GetDC(txtAIRequest.Handle)
			Dim As HGDIOBJ OldFont = SelectObject(DC, txtAIRequest.Font.Handle)
			Dim As TEXTMETRIC TM
			GetTextMetrics(DC, @TM)
			SelectObject(DC, OldFont)
			ReleaseDC(txtAIRequest.Handle, DC)
			LineHeight = txtAIRequest.UnScaleY(TM.tmHeight)
		End If
	#elseif defined(__USE_GTK__)
		'The lines on the screen (the long lines are wrapped) and the height of a line of the text view
		If txtAIRequest.Handle <> 0 AndAlso GTK_IS_TEXT_VIEW(txtAIRequest.Handle) Then
			Dim As GtkTextView Ptr TV = GTK_TEXT_VIEW(txtAIRequest.Handle)
			Dim As GtkTextIter It
			Dim As GdkRectangle CharRect
			gtk_text_buffer_get_start_iter(gtk_text_view_get_buffer(TV), @It)
			'The height of one line on the screen (the place of the first character; gtk_text_view_get_line_yrange
			'gives the height of the whole wrapped line)
			gtk_text_view_get_iter_location(TV, @It, @CharRect)
			If CharRect.height > 0 Then LineHeight = txtAIRequest.UnScaleY(CharRect.height)
			Lines = 1
			Do While gtk_text_view_forward_display_line(TV, @It)
				Lines += 1
			Loop
			'The empty line after the last new line (the iterator stops at the end without moving onto it)
			If gtk_text_iter_is_end(@It) AndAlso gtk_text_iter_starts_line(@It) AndAlso gtk_text_iter_get_offset(@It) > 0 Then Lines += 1
		Else
			Lines = Max(1, txtAIRequest.LinesCount)
		End If
	#else
		Lines = Max(1, txtAIRequest.LinesCount)
	#endif
	If LineHeight <= 0 Then LineHeight = Max(12, CInt(txtAIRequest.Font.Size * 1.7))
	Dim As Integer MaxLines = Max(3, Min(12, (pnlAIChat.Height \ 3) \ LineHeight))
	Dim As Boolean NeedScroll = Lines > MaxLines
	Dim As Integer TextHeight = Min(Lines, MaxLines) * LineHeight + 2
	AIInputTextHeight = TextHeight
	'One line is not lower than the buttons + and Send: it is in the middle of them
	Dim As Integer NewHeight = Max(TextHeight, AIButtonSize) + pnlAIInput.Margins.Top + pnlAIInput.Margins.Bottom + IIf(pnlAIImages.Visible, AIImageStripHeight, 0)
	#ifdef __USE_WINAPI__
		If txtAIRequest.Handle Then
			Dim As Boolean HasScroll = (GetWindowLong(txtAIRequest.Handle, GWL_STYLE) And WS_VSCROLL) <> 0
			If HasScroll <> NeedScroll Then ShowScrollBar(txtAIRequest.Handle, SB_VERT, NeedScroll)
		End If
	#endif
	If pnlAIInput.Height <> NewHeight Then
		pnlAIInput.Height = NewHeight
		pnlAIChat.RequestAlign
		pnlAIInput.Repaint
	End If
	AIInputLayoutText
	AIInputSizing = False
End Sub

Sub pnlAIText_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
	AIInputLayoutText
End Sub

Sub pnlAIText_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	Dim As Integer ClrBack, ClrText
	AIImageColors Sender, ClrBack, ClrText
	Canvas.Pen.Color = ClrBack
	Canvas.Brush.Color = ClrBack
	Canvas.Rectangle 0, 0, Sender.Width + 1, Sender.Height + 1
End Sub

'A click above or below the text box (one line) goes to the text box
Sub pnlAIText_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If txtAIRequest.Enabled Then txtAIRequest.SetFocus
End Sub

#ifdef __USE_WINAPI__
	'The grey hint in the empty text box (EM_SETCUEBANNER is only for the text box of one line): it is drawn after
	'the text box is drawn
	Dim Shared As Boolean AIHintShown
	Function AIRequestHintProc(ByVal hWnd As HWND, ByVal uMsg As UINT, ByVal wParam As WPARAM, ByVal lParam As LPARAM, ByVal uIdSubclass As UINT_PTR, ByVal dwRefData As DWORD_PTR) As LRESULT
		'Enter sends the question (txtAIRequest_OnKeyDown): its character must not be a new line of the text box,
		'only Shift+Enter and Ctrl+Enter are new lines
		If uMsg = WM_CHAR AndAlso wParam = 13 AndAlso GetKeyState(VK_SHIFT) >= 0 AndAlso GetKeyState(VK_CONTROL) >= 0 Then Return 0
		Dim As LRESULT Result = DefSubclassProc(hWnd, uMsg, wParam, lParam)
		Select Case uMsg
		Case WM_PAINT
			AIHintShown = GetWindowTextLength(hWnd) = 0
			If AIHintShown Then
				Dim As Integer ClrBack, ClrText
				AIImageColors txtAIRequest, ClrBack, ClrText
				Dim As RECT rc
				SendMessage(hWnd, EM_GETRECT, 0, Cast(LPARAM, @rc))
				HideCaret(hWnd)
				Dim As HDC DC = GetDC(hWnd)
				Dim As HGDIOBJ OldFont = SelectObject(DC, Cast(HGDIOBJ, SendMessage(hWnd, WM_GETFONT, 0, 0)))
				SetBkMode(DC, TRANSPARENT)
				SetTextColor(DC, AIImageBlend(ClrText, ClrBack, 45))
				Dim As WString * 256 Hint = Replace(ML("Enter - send, Shift+Enter - new line"), " - ", " " & WChr(&H2014) & " ")
				DrawTextW(DC, @Hint, -1, @rc, DT_SINGLELINE Or DT_END_ELLIPSIS Or DT_NOPREFIX)
				SelectObject(DC, OldFont)
				ReleaseDC(hWnd, DC)
				ShowCaret(hWnd)
			End If
		Case WM_NCDESTROY
			RemoveWindowSubclass(hWnd, @AIRequestHintProc, 1)
		End Select
		Return Result
	End Function
#endif

Sub txtAIRequest_Change(ByRef Designer As My.Sys.Object, ByRef Sender As TextBox)
	AIInputUpdateHeight
	#ifdef __USE_WINAPI__
		'The text box draws only the changed text: the hint goes away (or comes) with the whole text box
		If txtAIRequest.Handle AndAlso AIHintShown <> (GetWindowTextLength(txtAIRequest.Handle) = 0) Then InvalidateRect(txtAIRequest.Handle, NULL, True)
	#endif
	pnlAISend.Repaint 'Send is grey without the text and the pictures
End Sub

Sub txtAIRequest_Create(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	AIInputTextWidth = -1
	#ifdef __USE_WINAPI__
		SetWindowSubclass(txtAIRequest.Handle, @AIRequestHintProc, 1, 0)
	#endif
	AIInputUpdateHeight
End Sub

'Another width wraps the text in other lines
Sub txtAIRequest_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
	If NewWidth = AIInputTextWidth OrElse txtAIRequest.Handle = 0 Then Exit Sub
	AIInputTextWidth = NewWidth
	AIInputUpdateHeight
End Sub

'The window of a picture of the question in its size (a click on its small image): a click or Esc closes it
Dim Shared As Form frmAIImagePreview
Dim Shared As Integer AIImagePreviewIndex = -1
#ifdef __USE_WINAPI__
	'The picture scaled to the window once (high quality), the paint only copies it: the window does not flicker
	Dim Shared As GpBitmap Ptr AIImagePreviewCache
	Dim Shared As Integer AIImagePreviewCacheW, AIImagePreviewCacheH

	Sub AIImagePreviewFreeCache()
		If AIImagePreviewCache <> 0 Then GdipDisposeImage(Cast(GpImage Ptr, AIImagePreviewCache))
		AIImagePreviewCache = 0
		AIImagePreviewCacheW = 0
		AIImagePreviewCacheH = 0
	End Sub
#endif

Sub frmAIImagePreview_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	Dim As Integer i = AIImagePreviewIndex
	If i < 0 OrElse i >= AIImageCount Then Exit Sub
	Dim As My.Sys.Drawing.BitmapType Ptr Bitm = AIImageBitmaps(i)
	If Bitm = 0 OrElse Bitm->Width = 0 OrElse Bitm->Height = 0 Then Exit Sub
	'The picture fits in the window, its proportions are kept (device pixels)
	Dim As Double cw = Sender.ScaleX(Sender.ClientWidth), ch = Sender.ScaleY(Sender.ClientHeight)
	Dim As Double Scale_ = Min(1, Min(cw / Bitm->Width, ch / Bitm->Height))
	Dim As Integer dw = Max(1, CInt(Bitm->Width * Scale_)), dh = Max(1, CInt(Bitm->Height * Scale_))
	#ifdef __USE_WINAPI__
		If Bitm->pImage = 0 Then Exit Sub
		If AIImagePreviewCache = 0 OrElse AIImagePreviewCacheW <> dw OrElse AIImagePreviewCacheH <> dh Then
			AIImagePreviewFreeCache
			If GdipCreateBitmapFromScan0(dw, dh, 0, PixelFormat32bppPARGB, NULL, @AIImagePreviewCache) = 0 AndAlso AIImagePreviewCache <> 0 Then
				Dim As GpGraphics Ptr CG
				If GdipGetImageGraphicsContext(Cast(GpImage Ptr, AIImagePreviewCache), @CG) = 0 AndAlso CG <> 0 Then
					GdipSetInterpolationMode(CG, InterpolationModeHighQualityBicubic)
					GdipSetPixelOffsetMode(CG, PixelOffsetModeHighQuality)
					GdipDrawImageRectI(CG, Bitm->pImage, 0, 0, dw, dh)
					GdipDeleteGraphics(CG)
				End If
				AIImagePreviewCacheW = dw
				AIImagePreviewCacheH = dh
			End If
		End If
		Dim As GpGraphics Ptr G
		If Canvas.Handle = 0 OrElse GdipCreateFromHDC(Canvas.Handle, @G) <> 0 OrElse G = 0 Then Exit Sub
		GdipGraphicsClear(G, AIImageARGB(IIf(g_darkModeEnabled, darkBkColor, GetSysColor(COLOR_BTNFACE))))
		If AIImagePreviewCache <> 0 Then GdipDrawImageI(G, Cast(GpImage Ptr, AIImagePreviewCache), CInt((cw - dw) / 2), CInt((ch - dh) / 2))
		GdipDeleteGraphics(G)
	#else
		Canvas.DrawAlpha (cw - dw) / 2, (ch - dh) / 2, dw, dh, *Bitm
	#endif
End Sub

Sub frmAIImagePreview_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	frmAIImagePreview.CloseForm
End Sub

Sub frmAIImagePreview_KeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
	#ifdef __USE_GTK__
		If Key = GDK_KEY_Escape OrElse Key = GDK_KEY_Return OrElse Key = GDK_KEY_space Then frmAIImagePreview.CloseForm
	#else
		If Key = 27 OrElse Key = 13 OrElse Key = 32 Then frmAIImagePreview.CloseForm
	#endif
End Sub

Sub frmAIImagePreview_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer, NewHeight As Integer)
	frmAIImagePreview.Repaint
End Sub

Sub AIImagePreviewShow(Index As Integer)
	If Index < 0 OrElse Index >= AIImageCount Then Exit Sub
	Dim As My.Sys.Drawing.BitmapType Ptr Bitm = AIImageBitmaps(Index)
	If Bitm = 0 OrElse Bitm->Width = 0 OrElse Bitm->Height = 0 Then Exit Sub
	AIImagePreviewIndex = Index
	Static As Boolean Created
	If Not Created Then
		Created = True
		With frmAIImagePreview
			.Name = "frmAIImagePreview"
			.StartPosition = FormStartPosition.CenterParent
			.MinimizeBox = False
			.KeyPreview = True
			.DoubleBuffered = True
			.OnPaint = @frmAIImagePreview_Paint
			.OnMouseDown = @frmAIImagePreview_MouseDown
			.OnKeyDown = @frmAIImagePreview_KeyDown
			.OnResize = @frmAIImagePreview_Resize
		End With
	End If
	'The picture in its size, not larger than 85% of the main window
	Dim As Double w = frmMain.UnScaleX(Bitm->Width), h = frmMain.UnScaleY(Bitm->Height)
	Dim As Double Scale_ = Min(1, Min(frmMain.Width * 0.85 / w, frmMain.Height * 0.85 / h))
	frmAIImagePreview.Text = Mid(AIImageFiles(Index), InStrRev(AIImageFiles(Index), Any "\/") + 1) & "  (" & Bitm->Width & " x " & Bitm->Height & ")"
	frmAIImagePreview.Width = Max(200, CInt(w * Scale_) + 16)
	frmAIImagePreview.Height = Max(150, CInt(h * Scale_) + 39)
	frmAIImagePreview.ShowModal frmMain
	AIImagePreviewIndex = -1
	#ifdef __USE_WINAPI__
		AIImagePreviewFreeCache
	#endif
End Sub

'The button x on a small image removes its picture, a click on the small image shows the picture in its size
Sub pnlAIImages_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If MouseButton <> 0 Then Exit Sub
	Dim As Boolean bOnClose
	Dim As Integer Index = AIImageHitTest(x, y, bOnClose)
	If Index < 0 Then Exit Sub
	If bOnClose Then
		AIImageRemove Index
		'The small image that came to the place of the removed one is under the mouse now
		AIImageHoverIndex = -2
		Index = AIImageHitTest(x, y, bOnClose)
		AIImageSetHover Index, bOnClose
	Else
		AIImageSetHover -1, False
		AIImagePreviewShow Index
	End If
	txtAIRequest.SetFocus
End Sub

Sub pnlAIImages_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	Dim As Boolean bOnClose
	Dim As Integer Index = AIImageHitTest(x, y, bOnClose)
	AIImageSetHover Index, bOnClose
End Sub

Sub pnlAIImages_MouseLeave(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	AIImageSetHover -1, False
End Sub

'The media type of a picture by the extension of its file, "" if it cannot be sent
Function AIImageMediaType(ByRef FileName As WString) As String
	Select Case LCase(Mid(FileName, InStrRev(FileName, ".") + 1))
	Case "png": Return "image/png"
	Case "jpg", "jpeg": Return "image/jpeg"
	Case "gif": Return "image/gif"
	Case "webp": Return "image/webp"
	End Select
	Return ""
End Function

Function AIBase64(ByRef Bytes As String) As String
	Static As ZString * 65 Chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	Dim As Integer n = Len(Bytes), j
	Dim As ULong b
	If n = 0 Then Return ""
	Dim As String Result = String(((n + 2) \ 3) * 4, 61) '61: =
	For i As Integer = 0 To n - 1 Step 3
		b = CULng(Bytes[i]) Shl 16
		If i + 1 < n Then b Or= CULng(Bytes[i + 1]) Shl 8
		If i + 2 < n Then b Or= Bytes[i + 2]
		Result[j] = Chars[(b Shr 18) And 63]
		Result[j + 1] = Chars[(b Shr 12) And 63]
		If i + 1 < n Then Result[j + 2] = Chars[(b Shr 6) And 63]
		If i + 2 < n Then Result[j + 3] = Chars[b And 63]
		j += 4
	Next
	Return Result
End Function

Function AIReadBinaryFile(ByRef FileName As WString) As String
	Dim As String Result
	Dim As Integer Fn = FreeFile_
	If Open(FileName For Binary Access Read As #Fn) = 0 Then
		If LOF(Fn) > 0 Then
			Result = String(LOF(Fn), 0)
			Get #Fn, , Result
		End If
		CloseFile_(Fn)
	End If
	Return Result
End Function

'Adds the picture to the question: its small image is shown above the text box of the question
Function AIAddImage(ByRef FileName As WString) As Boolean
	If FileLen(FileName) > AIImageMaxSize Then
		ShowMessages(ML("The picture is larger than 5 MB, it is not sent") & ": " & FileName)
		Return False
	End If
	For i As Integer = 0 To AIImageCount - 1
		If AIImageFiles(i) = FileName Then Return True 'Already added
	Next
	Dim As My.Sys.Drawing.BitmapType Ptr Bitm = New My.Sys.Drawing.BitmapType
	If Not Bitm->LoadFromFile(FileName) Then Delete Bitm: Bitm = 0 'The extension is shown instead of the picture
	AIImageCount += 1
	ReDim Preserve AIImageFiles(AIImageCount - 1)
	ReDim Preserve AIImageBitmaps(AIImageCount - 1)
	AIImageFiles(AIImageCount - 1) = FileName
	AIImageBitmaps(AIImageCount - 1) = Bitm
	AIImagesUpdate
	Return True
End Function

'The file of a picture of the clipboard
Function AIPastedImageFile() As UString
	Return GetUserTempPath("AIAgent/Paste_" & Replace(Date, "-", "") & "_" & Replace(Time, ":", "") & "_" & (AIImageCount + 1) & ".png")
End Function

'Ctrl+V in the question: the picture files or the picture of the clipboard are added (the text of the clipboard is pasted
'by the text box). True: a picture was added
Function AIPasteImages() As Boolean
	Dim As Boolean Added
	#ifdef __USE_WINAPI__
		If OpenClipboard(NULL) = 0 Then Return False
		If IsClipboardFormatAvailable(CF_HDROP) Then
			'Files copied in Explorer
			Dim As HDROP hDrop = GetClipboardData(CF_HDROP)
			If hDrop <> 0 Then
				Dim As WString * (MAX_PATH + 1) FileName
				Dim As Integer Count = DragQueryFileW(hDrop, &hFFFFFFFF, NULL, 0)
				For i As Integer = 0 To Count - 1
					If DragQueryFileW(hDrop, i, @FileName, MAX_PATH) > 0 AndAlso AIImageMediaType(FileName) <> "" Then
						If AIAddImage(FileName) Then Added = True
					End If
				Next
			End If
		ElseIf IsClipboardFormatAvailable(CF_BITMAP) AndAlso IsClipboardFormatAvailable(CF_UNICODETEXT) = 0 Then
			'A picture (Print Screen, Snipping Tool, a picture copied in a browser), PNG by GDI+
			Dim As HBITMAP hBitmap = GetClipboardData(CF_BITMAP)
			Dim As UString FileName = IIf(hBitmap <> 0, AIPastedImageFile(), "")
			If FileName <> "" Then
				Static As ULONG_PTR GdipToken
				If GdipToken = 0 Then
					Dim As GdiplusStartupInput StartupInput
					StartupInput.GdiplusVersion = 1
					GdiplusStartup(@GdipToken, @StartupInput, NULL)
				End If
				'The encoder of PNG from the list of GDI+: GdipSaveImageToFile does not know an encoder before this list is made
				Dim As CLSID PngEncoder
				Dim As Integer FoundEncoder
				Dim As UINT EncoderCount, EncodersSize
				If GdipGetImageEncodersSize(@EncoderCount, @EncodersSize) = 0 AndAlso EncodersSize > 0 Then
					Dim As ImageCodecInfo Ptr Encoders = _Allocate(EncodersSize)
					If Encoders <> 0 AndAlso GdipGetImageEncoders(EncoderCount, EncodersSize, Encoders) = 0 Then
						For i As Integer = 0 To EncoderCount - 1
							If Encoders[i].MimeType <> 0 AndAlso *Cast(WString Ptr, Encoders[i].MimeType) = "image/png" Then PngEncoder = Encoders[i].Clsid: FoundEncoder = 1: Exit For
						Next
					End If
					If Encoders <> 0 Then _Deallocate(Encoders)
				End If
				Dim As GpBitmap Ptr pBitmap
				If FoundEncoder <> 0 AndAlso GdipCreateBitmapFromHBITMAP(hBitmap, NULL, @pBitmap) = 0 Then
					If GdipSaveImageToFile(Cast(GpImage Ptr, pBitmap), FileName, @PngEncoder, NULL) = 0 Then Added = AIAddImage(FileName) Else Kill FileName
					GdipDisposeImage(Cast(GpImage Ptr, pBitmap))
				End If
			End If
		End If
		CloseClipboard
	#elseif defined(__USE_GTK__) AndAlso Not defined(__USE_GTK4__)
		Dim As GtkClipboard Ptr Clip = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD)
		'Files copied in the file manager
		Dim As gchar Ptr Ptr Uris = gtk_clipboard_wait_for_uris(Clip)
		If Uris <> 0 Then
			Dim As Integer i
			While Uris[i] <> 0
				Dim As gchar Ptr Path = g_filename_from_uri(Uris[i], NULL, NULL)
				If Path <> 0 Then
					Dim As UString FileName = WStr(*Path)
					If AIImageMediaType(FileName) <> "" AndAlso AIAddImage(FileName) Then Added = True
					g_free(Path)
				End If
				i += 1
			Wend
			g_strfreev(Uris)
		ElseIf gtk_clipboard_wait_is_text_available(Clip) = 0 Then
			Dim As GdkPixbuf Ptr Pixbuf = gtk_clipboard_wait_for_image(Clip)
			If Pixbuf <> 0 Then
				Dim As UString FileName = AIPastedImageFile()
				If FileName <> "" AndAlso gdk_pixbuf_save(Pixbuf, ToUtf8(FileName), "png", NULL, NULL) Then Added = AIAddImage(FileName)
				g_object_unref(Pixbuf)
			End If
		End If
	#endif
	Return Added
End Function

'The content of the question in JSON: a string, or with pictures an array of the text and the pictures.
'EscapedText: the text escaped for JSON. The pictures are sent once: AIImagesClear after the question is sent.
Function AIUserContentJson(ByRef EscapedText As String, ByRef Text As WString, IsClaude As Boolean) As String
	Dim As String Images, MediaType, Bytes
	For i As Integer = 0 To AIImageCount - 1
		MediaType = AIImageMediaType(AIImageFiles(i))
		Bytes = AIReadBinaryFile(AIImageFiles(i))
		If MediaType = "" OrElse Bytes = "" Then
			ShowMessages(ML("The picture cannot be read") & ": " & AIImageFiles(i))
			Continue For
		End If
		If IsClaude Then
			Images &= ",{""type"":""image"",""source"":{""type"":""base64"",""media_type"":""" & MediaType & """,""data"":""" & AIBase64(Bytes) & """}}"
		Else
			Images &= ",{""type"":""image_url"",""image_url"":{""url"":""data:" & MediaType & ";base64," & AIBase64(Bytes) & """}}"
		End If
	Next
	If Images = "" Then Return """" & EscapedText & """"
	'A question of only pictures: an empty text block is not accepted by the API
	If EscapedText = "" Then Return "[" & Mid(Images, 2) & "]"
	Return "[{""type"":""text"",""text"":""" & EscapedText & """}" & Images & "]"
End Function

'Sends the question of txtAIRequest to claude (from txtAIRequest_OnKeyDown)
Dim Shared As UString AIClaudeSessionAgent
'The folder of the session of claude: --resume finds a session only in the folder where it was started
Dim Shared As UString AIClaudeSessionDir

'The chats of the AI Agent are the .md files of GetAIChatDirectory. A chat of Claude Code keeps its session (the id and
'the folder of claude) in <chat>.md.session: an opened chat is continued (--resume) by the next question.
Sub AIChatSaveSession(ByRef ChatFile As WString)
	'The chat as it is shown (the calls of the tools, thinking) in <chat>.md.view
	AIChatSaveView ChatFile
	If AIClaudeSessionID = "" Then Exit Sub
	SaveToFile(ChatFile & ".session", AIClaudeSessionID & Chr(10) & AIClaudeSessionDir)
End Sub

Function AIReadFileBytes(ByRef FileName As WString) As String
	Dim As Integer Fn = FreeFile
	If Open(FileName For Binary Access Read As #Fn) <> 0 Then Return ""
	Dim As String Result
	If LOF(Fn) > 0 Then Result = String(LOF(Fn), 0): Get #Fn, , Result
	Close #Fn
	Return Result
End Function

'The tokens of the context of an opened chat of Claude Code: the last message of the model in the file of its session
'(<config of claude>/projects/<folder, its characters other than letters and digits are ->/<id>.jsonl)
'The folder of the settings of claude of an account ("": the folder .claude of the home folder)
Function AIClaudeConfigFolder(ByRef ConfigDir As WString) As UString
	If ConfigDir = "" Then Return Environ("USERPROFILE") & Slash & ".claude"
	Return ConfigDir
End Function

'The folder of the projects of claude for a folder: its characters other than letters and digits are -
Function AIClaudeProjectFolder(ByRef WorkDir As WString) As UString
	Dim As UString Folder
	For i As Integer = 1 To Len(WorkDir)
		Dim As UString Ch = Mid(WorkDir, i, 1)
		Folder &= IIf(InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789", Ch) > 0, Ch, "-")
	Next
	Return Folder
End Function

'The file of the session of claude in the folder of an account ("": it is not there)
Function AIClaudeFindSessionFile(ByRef ConfigDir As WString, ByRef SessionID As WString, ByRef WorkDir As WString) As UString
	If SessionID = "" Then Return ""
	Dim As UString Projects = AIClaudeConfigFolder(ConfigDir) & Slash & "projects"
	Dim As UString SessionFile = Projects & Slash & AIClaudeProjectFolder(WorkDir) & Slash & SessionID & ".jsonl"
	If FileExists(SessionFile) Then Return SessionFile
	'The folder is not known: the session is looked for in all folders of the projects
	Dim As UString Found = Dir(Projects & Slash & "*", fbDirectory)
	Dim As UString Folders
	Do While Found <> ""
		If Found <> "." AndAlso Found <> ".." Then Folders &= Found & Chr(1)
		Found = Dir()
	Loop
	Dim As Integer Pos0 = 1, Pos1 = InStr(Folders, Chr(1))
	Do While Pos1 > 0
		Dim As UString Test = Projects & Slash & Mid(Folders, Pos0, Pos1 - Pos0) & Slash & SessionID & ".jsonl"
		If FileExists(Test) Then Return Test
		Pos0 = Pos1 + 1: Pos1 = InStr(Pos0, Folders, Chr(1))
	Loop
	Return ""
End Function

Sub AIClaudeSessionUsage()
	AIContextUsed = 0
	If AIClaudeSessionID <> "" Then
		Dim As UString SessionFile = AIClaudeFindSessionFile(AIAccountConfigDir(), AIClaudeSessionID, AIClaudeSessionDir)
		If SessionFile <> "" Then
			Dim As String Text = AIReadFileBytes(SessionFile)
			Dim As Integer LineEnd = Len(Text), LineStart
			Do While LineEnd > 0
				LineStart = InStrRev(Text, Chr(10), LineEnd - 1)
				Dim As String Line_ = Mid(Text, LineStart + 1, LineEnd - LineStart)
				If InStr(Line_, """type"":""assistant""") > 0 AndAlso InStr(Line_, """usage"":{") > 0 AndAlso InStr(Line_, """model"":""<synthetic>""") = 0 Then
					AIClaudeContextUsage Line_
					If AIContextUsed > 0 Then Exit Do
				End If
				LineEnd = LineStart
			Loop
		End If
	End If
	AIStateRepaint
End Sub

Sub AIChatLoadSession(ByRef ChatFile As WString)
	AIClaudeSessionID = ""
	AIClaudeSessionDir = ""
	If Not FileExists(ChatFile & ".session") Then Exit Sub
	Dim As WString Ptr pText = LoadFromFile(ChatFile & ".session")
	If pText = 0 Then Exit Sub
	Dim As UString Text = Replace(*pText, Chr(13), "")
	_Deallocate(pText)
	Dim As Integer Pos1 = InStr(Text, Chr(10))
	If Pos1 > 0 Then
		AIClaudeSessionID = Trim(Left(Text, Pos1 - 1))
		AIClaudeSessionDir = Trim(Mid(Text, Pos1 + 1), Any !" \n")
	Else
		AIClaudeSessionID = Trim(Text)
	End If
	'The chat continues with the agent of Claude Code which is selected now
	AIClaudeSessionAgent = *CurrentAIAgent
	AIClaudeSessionUsage
End Sub

'Loads a chat of the AI Agent to AIMessages. Dictionary.SaveToFile writes Key Tab Text and a new line for every item,
'but the questions and the answers have many lines: Dictionary.LoadFromFile reads one line for an item. The tabs are
'the separators (they are replaced in the keys and the texts), the end of the text is the last new line before the
'next question.
Function AIChatLoadFile(ByRef FileName As WString) As Boolean
	AIMessages.Clear
	Dim As WString Ptr pText = LoadFromFile(FileName)
	If pText = 0 Then Return False
	Dim As UString Parts(Any)
	Split(*pText, WChr(9), Parts())
	_Deallocate(pText)
	Dim As UString Key, Text, Part
	If UBound(Parts) >= 0 Then Key = Parts(0)
	Dim As Integer Pos1
	For i As Integer = 1 To UBound(Parts)
		Part = Parts(i)
		If i = UBound(Parts) Then
			Text = Part
			Part = ""
		Else
			Pos1 = InStrRev(Part, Chr(13, 10, 10, 10) & "[**")
			If Pos1 = 0 Then Pos1 = InStrRev(Part, Chr(13, 10))
			If Pos1 = 0 Then Pos1 = InStrRev(Part, Chr(10, 10, 10) & "[**")
			If Pos1 = 0 Then Pos1 = InStrRev(Part, Chr(10))
			If Pos1 = 0 Then
				Text = Part
				Part = ""
			Else
				Text = Left(Part, Pos1 - 1)
				Part = Mid(Part, Pos1 + IIf(Mid(Part, Pos1, 1) = Chr(13), 2, 1))
			End If
		End If
		If Right(Text, 2) = Chr(13, 10) Then
			Text = Left(Text, Len(Text) - 2)
		ElseIf Right(Text, 1) = Chr(10) Then
			Text = Left(Text, Len(Text) - 1)
		End If
		If Trim(Key, Any !" \r\n") <> "" Then AIMessages.Add Key, Text
		Key = Part
	Next
	Return AIMessages.Count > 0
End Function

'The menu of the button Chats of the AI Agent: the saved chats, the last changed first
Sub AIChatsFill()
	AIChatsFilling = True
	AIChatHoverRow = -1
	#ifdef __USE_WINAPI__
		'The list is not drawn while it is filled again: else the rows and the scroll bar are seen to go away
		'and come again (Clear and Add); the first visible row stays the same after the filling
		Dim As Integer OldTopRow = -1
		If lvAIChats.Handle Then
			OldTopRow = SendMessage(lvAIChats.Handle, LVM_GETTOPINDEX, 0, 0)
			SendMessage(lvAIChats.Handle, WM_SETREDRAW, False, 0)
		End If
	#endif
	lvAIChats.ListItems.Clear
	Erase AIChatNames, AIChatTitles, AIChatSnippets, AIChatTimeTexts, AIChatRows
	Dim As UString ChatDirectory = GetAIChatDirectory()
	Dim As UString Names(Any)
	Dim As Double Times(Any)
	Dim As Integer Count
	If ChatDirectory <> "" Then
		#ifdef __USE_WINAPI__
			'FindFirstFileW: the names of the chats are in the language of the questions (Dir gives them in ANSI)
			Dim As WString * MAX_PATH Mask = ChatDirectory & "*.md"
			Dim As WIN32_FIND_DATAW fd
			Dim As HANDLE hFind = FindFirstFileW(@Mask, @fd)
			If hFind <> INVALID_HANDLE_VALUE Then
				Do
					If (fd.dwFileAttributes And FILE_ATTRIBUTE_DIRECTORY) = 0 Then
						ReDim Preserve Names(Count), Times(Count)
						Names(Count) = fd.cFileName
						'The local time: Today and Yesterday of the list are the days of the user
						Dim As FILETIME ChatFileTime
						FileTimeToLocalFileTime(@fd.ftLastWriteTime, @ChatFileTime)
						Times(Count) = ChatFileTime.dwHighDateTime * 4294967296.0 + ChatFileTime.dwLowDateTime
						Count += 1
					End If
				Loop While FindNextFileW(hFind, @fd)
				FindClose hFind
			End If
		#else
			Dim As String FileName = Dir(ToUtf8(ChatDirectory & "*.md"))
			While FileName <> ""
				Dim As WString Ptr pName = FromUtf8(StrPtr(FileName))
				If pName <> 0 Then
					ReDim Preserve Names(Count), Times(Count)
					Names(Count) = *pName
					Times(Count) = FileDateTime(ChatDirectory & *pName)
					Count += 1
					_Deallocate(pName)
				End If
				FileName = Dir()
			Wend
		#endif
	End If
	'The last changed first (the order of the indexes: Swap of the strings in an array is not used)
	Dim As Integer Order(Any), Best
	If Count > 0 Then ReDim Order(Count - 1)
	For i As Integer = 0 To Count - 1
		Order(i) = i
	Next
	For i As Integer = 0 To Min(Count, 30) - 1
		Best = i
		For j As Integer = i + 1 To Count - 1
			If Times(Order(j)) > Times(Order(Best)) Then Best = j
		Next
		If Best <> i Then Swap Order(i), Order(Best)
	Next
	Dim As UString Caption, Stamp, ChatName, Snippet
	Dim As Integer n, Pos1, Group, LastGroup = -1, Row
	Dim As Double ChatTime, Today = Int(Now)
	For i As Integer = 0 To Min(Count, 30) - 1
		ChatName = Names(Order(i))
		'The title is the first question of the chat (like the list of the chats of Claude)
		Caption = ""
		Snippet = ""
		Dim As WString Ptr pText = LoadFromFile(ChatDirectory & ChatName)
		If pText <> 0 Then
			Dim As UString Text = Left(*pText, 4000)
			_Deallocate(pText)
			'The beginning of the first answer is the second line of the row
			Pos1 = InStr(Text, "[**AI Response:**]")
			If Pos1 > 0 Then Pos1 = InStr(Pos1, Text, Chr(10))
			If Pos1 > 0 Then
				Snippet = Mid(Text, Pos1 + 1, 600)
				Pos1 = InStr(Snippet, "[**")
				If Pos1 > 0 Then Snippet = Left(Snippet, Pos1 - 1)
				Snippet = Replace(Replace(Replace(Snippet, Chr(13), " "), Chr(10), " "), Chr(9), " ")
				Snippet = Replace(Replace(Replace(Replace(Snippet, "**", ""), "`", ""), "#", ""), "> ", "")
				Do While InStr(Snippet, "  ") > 0
					Snippet = Replace(Snippet, "  ", " ")
				Loop
				Snippet = Trim(Left(Trim(Snippet), 160))
			End If
			Pos1 = InStr(Text, "[**User Question:**]")
			If Pos1 > 0 Then
				Pos1 = InStr(Pos1, Text, Chr(10))
				If Pos1 > 0 Then
					Text = Mid(Text, Pos1 + 1)
					Text = Replace(Replace(Text, Chr(13), " "), Chr(10), " ")
					Pos1 = InStr(Text, Chr(9))
					If Pos1 > 0 Then Text = Left(Text, Pos1 - 1)
					Caption = Trim(Left(Text, 80))
				End If
			End If
		End If
		If Caption = "" Then
			Caption = Trim(ChatName)
			If LCase(Right(Caption, 3)) = ".md" Then Caption = Left(Caption, Len(Caption) - 3)
			'Title_yyyymmdd_hhmm: the title without the time
			Stamp = Right(Caption, 13)
			If Len(Caption) > 13 AndAlso Mid(Stamp, 9, 1) = "_" AndAlso Val(Left(Stamp, 8)) > 19000000 Then Caption = RTrim(Left(Caption, Len(Caption) - 13), Any "_ ")
			'Older names begin with the time of the question: MM-DD-YYYY HHMMSS
			If Len(Caption) > 18 AndAlso Mid(Caption, 3, 1) = "-" AndAlso Mid(Caption, 6, 1) = "-" AndAlso Mid(Caption, 11, 1) = " " Then Caption = LTrim(Mid(Caption, 18))
			If Trim(Caption) = "" Then Caption = ChatName
		End If
		'The day of the chat: the group of the row and the time on the right
		#ifdef __USE_WINAPI__
			ChatTime = Times(Order(i)) / 864000000000.0 - 109205 'FILETIME (from 1601) to the date of FreeBASIC (from 1899-12-30)
		#else
			ChatTime = Times(Order(i))
		#endif
		If Int(ChatTime) >= Today Then
			Group = AIChatGroupToday
		ElseIf Int(ChatTime) = Today - 1 Then
			Group = AIChatGroupYesterday
		Else
			Group = AIChatGroupEarlier
		End If
		ReDim Preserve AIChatNames(i), AIChatTitles(i), AIChatSnippets(i), AIChatTimeTexts(i)
		AIChatNames(i) = ChatName
		AIChatTitles(i) = Caption
		AIChatSnippets(i) = Snippet
		AIChatTimeTexts(i) = Format(ChatTime, IIf(Group = AIChatGroupEarlier, "dd.mm.yyyy", "hh:nn"))
		If Group <> LastGroup Then
			LastGroup = Group
			Row = UBound(AIChatRows) + 1
			ReDim Preserve AIChatRows(Row)
			AIChatRows(Row) = -(Group + 1)
			lvAIChats.ListItems.Add AIChatGroupName(Group)
		End If
		Row = UBound(AIChatRows) + 1
		ReDim Preserve AIChatRows(Row)
		AIChatRows(Row) = i
		lvAIChats.ListItems.Add Caption
		If RecentAIChat <> 0 AndAlso *RecentAIChat = ChatName Then lvAIChats.SelectedItemIndex = Row
	Next
	AIChatsFitColumn
	#ifdef __USE_WINAPI__
		If lvAIChats.Handle Then
			If OldTopRow > 0 AndAlso OldTopRow <= UBound(AIChatRows) Then
				Dim As Integer NewTopRow = SendMessage(lvAIChats.Handle, LVM_GETTOPINDEX, 0, 0)
				Dim As RECT rcRow
				rcRow.left = LVIR_BOUNDS
				If NewTopRow <> OldTopRow AndAlso SendMessage(lvAIChats.Handle, LVM_GETITEMRECT, 0, Cast(LPARAM, @rcRow)) Then
					SendMessage(lvAIChats.Handle, LVM_SCROLL, 0, (OldTopRow - NewTopRow) * (rcRow.bottom - rcRow.top))
				End If
			End If
			SendMessage(lvAIChats.Handle, WM_SETREDRAW, True, 0)
			RedrawWindow(lvAIChats.Handle, NULL, NULL, RDW_INVALIDATE Or RDW_ERASE Or RDW_FRAME)
		End If
	#endif
	AIChatsFilling = False
End Sub

'The opened chat is selected in the list without filling the list again (the rows and the scroll bar are not
'drawn again); the list is filled only when the chat is not in it yet
Sub AIChatsSelectOpened()
	Dim As Integer Row = -1
	If RecentAIChat <> 0 Then Row = AIChatRowOf(*RecentAIChat)
	If RecentAIChat <> 0 AndAlso Row < 0 Then AIChatsFill: Exit Sub
	AIChatsFilling = True
	If Row >= 0 Then lvAIChats.SelectedItemIndex = Row Else AIChatsClearSelection
	AIChatsFilling = False
	#ifdef __USE_WINAPI__
		'The title of the opened chat is bold: the rows are drawn again (without erasing the background)
		If lvAIChats.Handle Then InvalidateRect(lvAIChats.Handle, NULL, False)
	#endif
End Sub

'Saves the chat of the AI Agent (New Chat, another chat is opened, after an answer of Claude Code)
Sub AIChatSaveCurrent(ClearAfter As Boolean = True)
	If AIMessages.Count < 1 Then Exit Sub
	'An opened chat without a new question is not written again (it stays at its place in the list)
	If RecentAIChat <> 0 AndAlso Not AIChatDirty AndAlso CInt(FileExists(GetAIChatDirectory() & *RecentAIChat)) Then
		If ClearAfter Then AIMessages.Clear
		Exit Sub
	End If
	AIChatDirty = False
	Dim As WString * 260 FileName, tmpName = Left(AIMessages.Item(0)->Key, 200)
	Dim As Integer iBracketPos, iFirstNlPos, iSecondNlPos
	iBracketPos = InStr(tmpName, "]")
	If iBracketPos < 1 Then
		tmpName = ML("Untitled")
	Else
		iFirstNlPos = InStr(iBracketPos + 1, tmpName, !"\n")
		If iFirstNlPos > 0 Then
			tmpName = Mid(tmpName, iFirstNlPos + 1)
			iSecondNlPos = InStr(tmpName, !"\n")
			If iSecondNlPos > 0 AndAlso iSecondNlPos <= 50 Then
				tmpName = Left(tmpName, iSecondNlPos - 1)
			Else
				tmpName = Left(tmpName, 50)
			End If
		Else
			tmpName = Trim(Mid(tmpName, iBracketPos + 1, 50))
		End If
	End If
	If RecentAIChat Then FileName = *RecentAIChat Else FileName = FormatFileName(tmpName) & Format(Now, "_yyyymmdd_hhmm") & ".md"
	Dim As UString ChatDirectory = GetAIChatDirectory()
	If ChatDirectory = "" Then Exit Sub
	AIMessages.SaveToFile(ChatDirectory & FileName)
	AIChatSaveSession(ChatDirectory & FileName)
	If Not MRUAIChat.Contains(FileName) Then
		MRUAIChat.Add FileName
		miRecentAIChat->Add(FileName, "", FileName, @mClickAIChat)
	End If
	If ClearAfter Then
		ShowMessages(ML("The conversation context was saved to") & " " & ChatDirectory & FileName)
		AIMessages.Clear
	Else
		'The next saves of this chat go to the same file
		WLet(RecentAIChat, FileName)
	End If
	AIChatsFill
End Sub

'The program claude (the host of the agent, else claude of the PATH), in quotes when it has spaces
Function AIClaudeExe() As UString
	Dim As UString Exe = Trim(AIAgentHost)
	If Exe = "" OrElse InStr(LCase(Exe), "anthropic.com") > 0 Then Exe = "claude"
	If InStr(Exe, " ") > 0 AndAlso Left(Exe, 1) <> """" Then Exe = """" & Exe & """"
	Return Exe
End Function

Declare Function AIClaudeSessionToAccount() As Boolean
Sub AIClaudeStart()
	'Another agent was selected: a new conversation of claude
	If AIClaudeSessionAgent <> *CurrentAIAgent Then AIClaudeSessionID = ""
	AIClaudeSessionAgent = *CurrentAIAgent
	'The session of the chat can be in the folder of another account: it is copied to the chosen account (else a new conversation)
	If AIClaudeSessionID <> "" AndAlso Not AIClaudeSessionToAccount() Then AIClaudeSessionID = ""
	'Claude Code works as when it is run in a terminal: its own system prompt, tools, settings (CLAUDE.md, memory), skills
	'and MCP servers. Only the question is sent by the IDE, the conversation continues with --resume.
	'Folder: the folder of the current file (else the folder of the IDE), the folder of the IDE is added (--add-dir) for the
	'questions about VisualFBEditor. The questions of permission (Edit, Bash ...) come as control_request on the output of
	'claude (--permission-prompt-tool stdio) and are asked as in a terminal, the answers go to its input (stream-json).
	'Auto mode: the safe actions are done without questions (as Claude Code in its desktop app), the others are asked.
	AIClaudeInput = "{""type"":""user"",""message"":{""role"":""user"",""content"":" & AIUserContentJson(AIJsonEscape(Replace(txtAIRequest.Text, Chr(13, 10), Chr(10))), txtAIRequest.Text, True) & "}}"
	#ifndef __USE_WINAPI__
		Dim As UString Fifo = GetUserTempPath("AIAgent/ClaudeInput")
		If Fifo = "" Then
			bInAIThread = False
			AIStateRepaint
			txtAIRequest.Enabled = True
			Exit Sub
		End If
		WLet(AIClaudePromptFilePtr, Fifo)
	#endif
	Dim As UString IDEDir = ExePath
	Dim As UString WorkDir = IDEDir
	If AIClaudeSessionID <> "" AndAlso AIClaudeSessionDir <> "" AndAlso CInt(FolderExists(AIClaudeSessionDir)) Then
		'A continued conversation: claude finds the session only in its folder
		WorkDir = AIClaudeSessionDir
	Else
		Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb <> 0 AndAlso tb->FileName <> "" AndAlso CInt(FileExists(tb->FileName)) Then WorkDir = GetFolderName(tb->FileName, False)
	End If
	If AIClaudeSessionID = "" Then AIClaudeSessionDir = WorkDir
	Dim As UString Exe = AIClaudeExe()
	Dim As UString Command_ = Exe & " -p --input-format stream-json --output-format stream-json --verbose --include-partial-messages" & _
	" --permission-prompt-tool stdio --permission-mode " & AIClaudePermissionMode
	If WorkDir <> IDEDir Then Command_ &= " --add-dir """ & IDEDir & """"
	If AIClaudeAddDirs <> "" Then
		Dim As UString Dirs = AIClaudeAddDirs & Chr(1)
		Dim As Integer Pos1 = 1, Pos2 = InStr(Dirs, Chr(1))
		While Pos2 > 0
			If Pos2 > Pos1 Then Command_ &= " --add-dir """ & Mid(Dirs, Pos1, Pos2 - Pos1) & """"
			Pos1 = Pos2 + 1
			Pos2 = InStr(Pos1, Dirs, Chr(1))
		Wend
	End If
	Dim As String Model = AIClaudeModelName()
	If Model <> "" AndAlso LCase(Model) <> "default" AndAlso InStr(Model, " ") < 1 AndAlso InStr(Model, """") < 1 Then Command_ &= " --model " & Model
	If AIClaudeEffort <> "" AndAlso InStr(AIClaudeEffort, " ") < 1 Then Command_ &= " --effort " & AIClaudeEffort
	If AIClaudeSessionID <> "" Then Command_ &= " --resume " & AIClaudeSessionID
	WLet(AIClaudeCommandPtr, Command_)
	WLet(AIClaudeWorkDirPtr, WorkDir)
	AIMessages.Add(Chr(10) & Chr(10) & "[**User Question:**] " & Date & " " & Time & Chr(10) & txtAIRequest.Text & AIImagesNote() & Chr(10), " NA "): AIChatDirty = True
	WLet(AIAssistantsAnswersPtr, "")
	txtAIRequest.Text = ""
	AIImagesClear
	'A multiline text box of Windows sends no EN_CHANGE for WM_SETTEXT: the box of the question gets its height of one line here
	AIInputUpdateHeight
	ClearMessages
	cboAIAgentModels.Enabled = False
	If AIThread Then ThreadDetach(AIThread)
	AIThread = ThreadCreate(@AIClaudeRequest, 0, LoadThreadStack)
End Sub

'Ends the answer of claude (Release the AI Agent)
Sub AIClaudeAbort()
	AIClaudeAborted = True
	AIClaudeCloseStdin
	#ifdef __USE_WINAPI__
		If AIClaudeJob <> NULL Then TerminateJobObject(AIClaudeJob, 1)
	#elseif (defined(__FB_LINUX__) AndAlso Not defined(__USE_JNI__)) OrElse defined(__USE_COCOA__)
		If AIClaudePid > 0 Then AIClaudeKill(AIClaudePid, 15)
	#endif
End Sub

Sub txtAIRequest_OnKeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
	'Shift+Insert: the pictures of the clipboard (Ctrl+V is Paste of the menu Edit)
	#ifdef __USE_GTK__
		Const KeyInsert = GDK_KEY_Insert
	#else
		Const KeyInsert = 45
	#endif
	If Key = KeyInsert AndAlso Shift = ShiftMask Then
		AIPasteImages
		Return
	End If
	#ifdef __USE_GTK__
		'GTK: the key of Enter is GDK_KEY_Return (GDK_KEY_KP_Enter on the numbers), Shift is the state of the modifiers
		'(with NumLock GDK_MOD2_MASK too): Shift+Enter, Ctrl+Enter are a new line
		If Key <> GDK_KEY_Return AndAlso Key <> GDK_KEY_KP_Enter Then Return
		If (Shift And (GDK_SHIFT_MASK Or GDK_CONTROL_MASK)) <> 0 Then Return
	#else
		If Key <> 13 Then Return
		If Shift = 4 OrElse Shift = 1 Then Return 'Ctrl ,Shift
	#endif
	If bInAIThread Then
		ShowMessages(ML("Please waiting, AI is working hard......"))
		Return
	End If
	If txtAIRequest.Text = "" AndAlso AIImageCount = 0 Then Return
	'The tables of the answer are not wider than the panel (twips, a margin for the scroll bar)
	If AIMDtoRTFConverterPtr <> 0 Then AIMDtoRTFConverterPtr->RTFMaxWidth = Max(3000, (txtAIAgent.Width - 40) * 15)
	AIChatFeed(!"\n[**User Question:**] " & Date & " " & Time & !"\n")
	AIChatFeed(!"\n" & txtAIRequest.Text & AIImagesNote() & !"\n")
	'txtAIAgent.ScrollToEnd
	AIChatFeed(!"\n[**AI Response:**] " & *CurrentAIAgent & !"\n")
	WLet(AIBodyWStringSavePtr, AIChatText())
	bInAIThread = True
	lvAIChats.Repaint 'The badge Working of the opened chat
	AIStateRepaint
	txtAIRequest.Enabled = False
	'Provider "Claude Code": the question goes to the claude program (Claude Code) of the computer, not to an HTTP API
	If IsClaudeCodeAgent() Then
		AIClaudeStart
		Return
	End If
	Dim As String site_url = "https://github.com/XusinboyBekchanov/VisualFBEditor"
	Dim As String site_name = "VisualFBEditor"
	Dim As String ExtraHeaders = IIf(InStr(LCase(AIAgentProvider),  "openrouter"), ", ""extra_headers"": {""HTTP-Referer"": """ & site_url & """, ""X-Title"": """ & site_name & """}}", "}")
	'监控反馈：
	'记录每次API调用的实际token使用量 自动调整后续分块大小:
	'If lastTokenUsage > MaxChunkSize * 0.9 Then
	Dim As Integer MaxChunkSize = AIGetMaxChunkSize()
	Dim As Integer ChunkThreshold, ChunkOverlap, MaxChunks
	Dim As String UserChunks(), AssistantChunks()
	
	'AICalculateChunkParameters(ChunkThreshold, ChunkOverlap, MaxChunkSize)
	ChunkThreshold = MaxChunkSize * 0.8  ' 代码需要更小分块
	If ChunkThreshold < 512 Then ChunkThreshold = 512    '确保最小值
	ChunkOverlap = 0       ' 代码需要更大重叠??????
	Dim As WString * MAX_PATH FileName , IncludeFile
	Dim As WString Ptr ControlBIContentPtr
	Dim As Integer i, ControlBIIndex
	Dim As String ContentType
	AIPostData = _
	"{""model"": """ & AIAgentModelName & """, " & _
	"""stream"": " & IIf(AIAgentStream, "true", "false") & ", " & _
	"""messages"": [" & "{""role"": ""system"", ""content"": """ & "Begin to send file in chunks." & """}"
	
	' Find the control in txtAIRequest.Text
	ContentType= "Markdown "
	Dim As Boolean bShouldSend
	Dim As Integer  AIContextCount = AIContext.Count - 1
	For j As Integer = 0 To AIContextCount
		FileName = AIContext.Item(j)->Key
		'Debug.Print FileName & " j=" & j
		bShouldSend = False
		'If InStr(FileName, "MyFbFramework") Then
		'	If InStr(txtAIRequest.Text, "MyFbFramework") > 0 Then bShouldSend = True
		'	If InStr(txtAIRequest.Text, "MFF") > 0 Then bShouldSend = True
		'	If InStr(txtAIRequest.Text, "Interface") > 0 Then bShouldSend = True
		'	If InStr(txtAIRequest.Text, "GUI ") > 0 Then bShouldSend = True
		'
		If j = 0 Then
			bShouldSend = True 'MyFbFramework must be send
		Else
			If InStr(FileName, "VisualFBEditor") Then
				If InStr(txtAIRequest.Text, "VisualFBEditor") > 0 Then bShouldSend = True
				If InStr(txtAIRequest.Text, "VFBE") > 0 Then bShouldSend = True
				If InStr(txtAIRequest.Text, "IDE") > 0 Then bShouldSend = True
			Else
				bShouldSend = InStr(txtAIRequest.Text, FileName)
			End If
		End If
		If bShouldSend AndAlso CBool(AIIncludeFileNameList.Count < 1 OrElse Not AIIncludeFileNameList.Contains(FileName)) Then
			WLet(ControlBIContentPtr, AIContext.Item(j)->Text)
			ContentType= "Markdown "
			If ControlBIContentPtr <> 0 AndAlso Trim(*ControlBIContentPtr) <> "" Then
				If Len(*ControlBIContentPtr) > MaxChunkSize Then
					AISplitText(" <context> ```" & ContentType & EscapeJsonForPrompt(*ControlBIContentPtr & " ``` </context> "), UserChunks(), ChunkThreshold, ChunkOverlap)
					MaxChunks = UBound(UserChunks) + 1
					For i = 0 To MaxChunks - 2
						AIPostData &= ", {""role"": ""system"", ""content"": ""[" & FileName & " part " & (i + 1) & "/" & (MaxChunks) & "] " & UserChunks(i) & """}"
					Next
					i = MaxChunks - 1
					AIPostData &= ", {""role"": ""system"", ""content"": ""[" & FileName & " final part " & (i + 1) & "/" & (MaxChunks) & "] " & UserChunks(i) & """}"
				Else
					AIPostData &= ", {""role"": ""system"", ""content"": """  & " <context> ```" & ContentType & EscapeJsonForPrompt(*ControlBIContentPtr) & " ``` </context> " & """}"
				End If
				AIIncludeFileNameList.Add(AIContext.Item(j)->Key)
			End If
			_Deallocate(ControlBIContentPtr ): ControlBIContentPtr = 0
			Erase UserChunks
			
			
			
			
			
			
			
			
			
			
			
			
			
			
			
			
			
			
			
			
			
		End If
		
		
	Next
	If AIMessages.Count > 0 Then
		For j As Integer = 0 To AIMessages.Count - 1
			If Len(AIMessages.Item(j)->Key) > MaxChunkSize OrElse Len(AIMessages.Item(j)->Text) > MaxChunkSize Then
				AISplitText(EscapeJsonForPrompt(AIMessages.Item(j)->Key), UserChunks(), ChunkThreshold, ChunkOverlap)
				AISplitText(EscapeJsonForPrompt(AIMessages.Item(j)->Text), AssistantChunks(), ChunkThreshold, ChunkOverlap)
				MaxChunks = Max(UBound(UserChunks), UBound(AssistantChunks)) + 1
				ReDim Preserve UserChunks(MaxChunks - 1)
				ReDim Preserve AssistantChunks(MaxChunks - 1)
				For i = 0 To MaxChunks - 1 'strictly adhere to the user/assistant alternating format required by the DeepSeek API.
					AIPostData &= ", {""role"": ""user"", ""content"": ""[User chunk " & (i + 1) & "/" & (MaxChunks) & "] " & UserChunks(i) & """}"
					AIPostData &= ", {""role"": ""assistant"", ""content"": ""[AI chunk " & (i + 1) & "/" & (MaxChunks) & "] " & AssistantChunks(i) & """}"
				Next
				i = MaxChunks - 1
				AIPostData &= ", {""role"": ""user"", ""content"": ""[User final part chunk " & (i + 1) & "/" & (MaxChunks) & "] " & UserChunks(i) & """}"
				AIPostData &= ", {""role"": ""assistant"", ""content"": ""[AI final part chunk " & (i + 1) & "/" & (MaxChunks) & "] " & AssistantChunks(i) & """}"
			Else
				AIPostData &= ", {""role"": ""user"", ""content"": """ & EscapeJsonForPrompt(AIMessages.Item(j)->Key) & """}"
				AIPostData &= ", {""role"": ""assistant"", ""content"": """ & EscapeJsonForPrompt(AIMessages.Item(j)->Text) & """}"
			End If
		Next
		Erase UserChunks
		
		
		
		
		
		
	End If
	If Len(txtAIRequest.Text) > MaxChunkSize Then
		AISplitText(EscapeJsonForPrompt(txtAIRequest.Text), UserChunks(), ChunkThreshold, ChunkOverlap)
		MaxChunks = UBound(UserChunks) + 1
		For i = 0 To MaxChunks - 2 'strictly adhere to the user/assistant alternating format required by the DeepSeek API.
			AIPostData &= ", {""role"": ""user"", ""content"": ""[**User question** part " & (i + 1) & "/" & (MaxChunks) & "] " & UserChunks(i) & """}"
			AIPostData &= ", {""role"": ""assistant"", ""content"": ""[**Received** part " & (i + 1) & "/" & (MaxChunks) & "] - please send next segment: " & """}"
		Next
		i = MaxChunks - 1
		AIPostData &= ", {""role"": ""user"", ""content"": " & AIUserContentJson("[**User question** final part " & (i + 1) & "/" & (MaxChunks) & "] " & UserChunks(i), txtAIRequest.Text, False) & "}]" & ExtraHeaders
		
	Else
		AIPostData  &= ", {""role"": ""user"", ""content"": " & AIUserContentJson(EscapeJsonForPrompt(txtAIRequest.Text), txtAIRequest.Text, False) & "}]" & ExtraHeaders
	End If
	
	AIMessages.Add(Chr(10) & Chr(10) & "[**User Question:**] " & Date & " " & Time & Chr(10) & txtAIRequest.Text & AIImagesNote() & Chr(10), " NA "): AIChatDirty = True
	AIImagesClear
	WLet(AIAssistantsAnswersPtr, "")
	ClearMessages
	'Debug.Print "--AIRequest Begin-- " & Time, True
	'Debug.Print AIPostData, True
	'Debug.Print "--AIRequest End-- " & Time, True
	Erase UserChunks
	Erase AssistantChunks
	cboAIAgentModels.Enabled = False
	Sleep(300)
	If AIThread Then ThreadDetach(AIThread)
	AIThread = ThreadCreate(@AIRequest, 0, LoadThreadStack)
End Sub

Public Sub AIChatPaste(ByVal IsFBCode As Boolean = False)
	Dim As WString Ptr res(Any), tmpWStrPtr
	Dim As Integer Capacity
	pstBar->Panels[0]->Caption = ML("Wait until tool quits")
	If IsFBCode Then
		WLet(tmpWStrPtr, "```FreeBasic" & Chr(10) & Replace(Clipboard.GetAsText, Chr(9), "    ") & Chr(10) & "```" & Chr(10))
		If tmpWStrPtr = 0 Then Return
		AIMessages.Add *tmpWStrPtr, " "
		WAdd(AIBodyWStringPtr, *tmpWStrPtr, , Capacity)
		_Deallocate(tmpWStrPtr)
	Else
		Dim As Integer maxIdx = Split(Clipboard.GetAsText, Chr(9), res())
		If maxIdx <= 1 Then
			AIMessages.Add *res(0), "NA"
			WAdd(AIBodyWStringPtr, *res(0) & Chr(10), , Capacity)
		Else
			For j As Integer = 0 To maxIdx - 2 Step 2
				If Trim(*res(j)) <> "" Then
					AIMessages.Add *res(j), *res(j + 1)
					WAdd(AIBodyWStringPtr, *res(j) & Chr(10) & *res(j + 1) & Chr(10), , Capacity)
				End If
				_Deallocate(res(j))
				_Deallocate(res(j + 1))
			Next
		End If
		If maxIdx >= 2 AndAlso (maxIdx Mod 2 = 1) Then _Deallocate(res(maxIdx - 1))
		Erase res
	End If
	If AIBodyWStringPtr Then
		WLet(AIBodyWStringSavePtr, *AIBodyWStringPtr)
		AIChatReset
		AIChatFeed(*AIBodyWStringPtr)
		txtAIRequest.Enabled = True
		txtAIRequest.SetFocus
		If (Not IsFBCode) AndAlso (AIBodyWStringSavePtr <> 0) Then _Deallocate(AIBodyWStringPtr): AIBodyWStringPtr = 0
	End If
	
	frmMain.Cursor = 0
	pstBar->Panels[0]->Caption = ML("Press F1 for get more information")
End Sub

Public Sub AIRelease()
	If IsClaudeCodeAgent() Then
		'The thread of the request enables the controls when claude ends
		If bInAIThread Then AIClaudeAbort Else txtAIRequest.Enabled = True: cboAIAgentModels.Enabled = True
		Exit Sub
	End If
	ThreadsEnter
	If pHTTPAIAgent <> 0 Then pHTTPAIAgent->Abort = True
	ThreadsLeave
	Sleep(500)
	'If AIThread Then ThreadDetach(AIThread)
	WLet(AIAssistantsAnswersPtr, "")
	bInAIThread = False
	lvAIChats.Repaint
	AIStateRepaint
	txtAIRequest.Enabled = True
	txtAIRequest.SetFocus
	cboAIAgentModels.Enabled = True
End Sub

Public Sub AIResetContext()
	AIContextUsed = 0
	AIClaudeAddDirs = ""
	AIStateRepaint
	txtAIAgent.Text = " "
	AIChatReset
	ThreadsEnter
	If pHTTPAIAgent <> 0 Then pHTTPAIAgent->Abort = True
	ThreadsLeave
	'Claude Code: the next question starts a new conversation (session) of claude
	If bInAIThread AndAlso IsClaudeCodeAgent() Then AIClaudeAbort
	_Deallocate(AIBodyWStringPtr): AIBodyWStringPtr = 0
	_Deallocate(AIBodyWStringSavePtr): AIBodyWStringSavePtr = 0
	AIPostData = _
	"{""model"": """ & AIAgentModelName & """, " & _
	"""stream"": " & "true" & ", " & _
	"""messages"": [" & _
	"{""role"": ""system"", ""content"": """ & "Clear all historical context and start a completely new conversation."  & """}, " & _
	"{""role"": ""user"", ""content"": """ & "Please use " & App.CurLanguage & " confirm the context has been reset." & """}]}"
	
	AIChatSaveCurrent
	'The next question starts a new session of claude (after the chat with its session was saved)
	AIClaudeSessionID = ""
	AIClaudeSessionDir = ""
	_Deallocate((RecentAIChat)): RecentAIChat = 0
	AIChatsClearSelection
	AIChatFeed(Chr(10) & "[**AI Response:**] " & *CurrentAIAgent & Chr(10))
	AIIncludeFileNameList.Clear
	AIPostDataFirstTime = True
	txtAIRequest.Enabled = True
	WLet(AIAssistantsAnswersPtr, "")
	txtAIRequest.Enabled = True
	txtAIRequest.SetFocus
	cboAIAgentModels.Enabled = True
	If IsClaudeCodeAgent() Then Exit Sub
	Sleep(300)
	If AIThread Then ThreadDetach(AIThread)
	AIThread = ThreadCreate(@AIRequest, 0, LoadThreadStack)
End Sub

'The buttons + and Send of the box of the question: a circle at the bottom of the panel (by the last line of the text)
Dim Shared As Boolean AIAddHover, AISendHover

Function AIRequestCanSend() As Boolean
	Return txtAIRequest.Text <> "" OrElse AIImageCount > 0
End Function

Sub AIButtonPaint(ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas, IsSend As Boolean)
	Dim As Integer ClrBack, ClrText
	AIImageColors Sender, ClrBack, ClrText
	Dim As Boolean Hover = IIf(IsSend, AISendHover, AIAddHover)
	Dim As Boolean Working = bInAIThread
	Dim As Boolean Active = Working OrElse AIRequestCanSend()
	#ifdef __USE_WINAPI__
		Dim As GpGraphics Ptr G
		If Canvas.Handle = 0 OrElse GdipCreateFromHDC(Canvas.Handle, @G) <> 0 OrElse G = 0 Then Exit Sub
		GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
		GdipSetPixelOffsetMode(G, PixelOffsetModeHighQuality)
		GdipGraphicsClear(G, AIImageARGB(ClrBack))
		Dim As Single D = Sender.ScaleX(AIButtonSize - 2)
		Dim As Single cx = Sender.ScaleX(Sender.Width) / 2, cy = Sender.ScaleY(Sender.Height) - Sender.ScaleY(AIButtonSize) / 2
		Dim As GpBrush Ptr Brush
		Dim As GpPen Ptr Pen
		If IsSend Then
			'A filled circle with an arrow up (Stop: a square), grey when there is nothing to send
			Dim As Integer ClrCircle = IIf(Active, IIf(Hover, AIImageBlend(ClrText, ClrBack, 80), ClrText), AIImageBlend(ClrText, ClrBack, 30))
			GdipCreateSolidFill(AIImageARGB(ClrCircle), Cast(GpSolidFill Ptr Ptr, @Brush))
			GdipFillEllipse(G, Brush, cx - D / 2, cy - D / 2, D, D)
			GdipDeleteBrush(Brush)
			If Working Then
				Dim As Single q = D * 0.32
				Dim As GpPath Ptr Path = AIImageRoundPath(cx - q / 2, cy - q / 2, q, q, Sender.ScaleX(2))
				GdipCreateSolidFill(AIImageARGB(ClrBack), Cast(GpSolidFill Ptr Ptr, @Brush))
				If Path <> 0 Then GdipFillPath(G, Brush, Path): GdipDeletePath(Path)
				GdipDeleteBrush(Brush)
			Else
				GdipCreatePen1(AIImageARGB(ClrBack), Sender.ScaleX(1.8), UnitPixel, @Pen)
				GdipSetPenLineCap197819(Pen, LineCapRound, LineCapRound, DashCapRound)
				GdipDrawLine(G, Pen, cx, cy + D * 0.24, cx, cy - D * 0.24)
				GdipDrawLine(G, Pen, cx - D * 0.2, cy - D * 0.04, cx, cy - D * 0.24)
				GdipDrawLine(G, Pen, cx + D * 0.2, cy - D * 0.04, cx, cy - D * 0.24)
				GdipDeletePen(Pen)
			End If
		Else
			'+ on a light circle while the mouse is over it
			If Hover Then
				GdipCreateSolidFill(AIImageARGB(AIImageBlend(ClrText, ClrBack, 16)), Cast(GpSolidFill Ptr Ptr, @Brush))
				GdipFillEllipse(G, Brush, cx - D / 2, cy - D / 2, D, D)
				GdipDeleteBrush(Brush)
			End If
			GdipCreatePen1(AIImageARGB(AIImageBlend(ClrText, ClrBack, IIf(Hover, 95, 75))), Sender.ScaleX(1.6), UnitPixel, @Pen)
			GdipSetPenLineCap197819(Pen, LineCapRound, LineCapRound, DashCapRound)
			GdipDrawLine(G, Pen, cx - D * 0.26, cy, cx + D * 0.26, cy)
			GdipDrawLine(G, Pen, cx, cy - D * 0.26, cx, cy + D * 0.26)
			GdipDeletePen(Pen)
		End If
		GdipDeleteGraphics(G)
	#else
		Dim As Integer D = AIButtonSize - 2, x = (Sender.Width - D) \ 2, y = Sender.Height - AIButtonSize + 1
		Canvas.Pen.Color = ClrBack
		Canvas.Brush.Color = ClrBack
		Canvas.Rectangle 0, 0, Sender.Width, Sender.Height
		Dim As Integer cx = x + D \ 2, cy = y + D \ 2
		If IsSend Then
			Dim As Integer ClrCircle = IIf(Active, ClrText, AIImageBlend(ClrText, ClrBack, 30))
			Canvas.Pen.Color = ClrCircle
			Canvas.Brush.Color = ClrCircle
			Canvas.RoundRect x, y, x + D, y + D, D, D
			Canvas.Pen.Color = ClrBack
			If Working Then
				Canvas.Brush.Color = ClrBack
				Canvas.Rectangle cx - 3, cy - 3, cx + 4, cy + 4
			Else
				Canvas.Line cx, cy + 5, cx, cy - 5
				Canvas.Line cx - 4, cy - 1, cx, cy - 5
				Canvas.Line cx + 4, cy - 1, cx, cy - 5
			End If
		Else
			'The arms of + are equal (the line of cairo has both its ends)
			Canvas.Pen.Color = AIImageBlend(ClrText, ClrBack, 75)
			Canvas.Line cx - 5, cy, cx + 5, cy
			Canvas.Line cx, cy - 5, cx, cy + 5
		End If
	#endif
End Sub

Sub pnlAIAdd_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	AIButtonPaint Sender, Canvas, False
End Sub

Sub pnlAISend_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	AIButtonPaint Sender, Canvas, True
End Sub

'The mouse is over the circle of the button (the logical coordinates of the panel)
Function AIButtonHit(ByRef Sender As Control, x As Integer, y As Integer) As Boolean
	Return y >= Sender.Height - AIButtonSize AndAlso y < Sender.Height
End Function

Sub AIButtonSetHover(ByRef Sender As Control, ByRef Hover As Boolean, Value As Boolean)
	If Hover = Value Then Exit Sub
	Hover = Value
	#ifdef __USE_WINAPI__
		Sender.Cursor = IIf(Value, crHand, crArrow)
	#endif
	Sender.Repaint
End Sub

Sub pnlAIAdd_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	AIButtonSetHover Sender, AIAddHover, AIButtonHit(Sender, x, y)
End Sub

Sub pnlAISend_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	AIButtonSetHover Sender, AISendHover, AIButtonHit(Sender, x, y)
End Sub

Sub pnlAIAdd_MouseLeave(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	AIButtonSetHover Sender, AIAddHover, False
End Sub

Sub pnlAISend_MouseLeave(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	AIButtonSetHover Sender, AISendHover, False
End Sub

'Send: the question is sent like with Enter; while AI is working the button stops it
Sub pnlAISend_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If MouseButton <> 0 OrElse Not AIButtonHit(Sender, x, y) Then Exit Sub
	If bInAIThread Then
		AIRelease
	ElseIf AIRequestCanSend() Then
		txtAIRequest_OnKeyDown txtAIRequest, txtAIRequest, 13, 0
	End If
	AIStateRepaint
End Sub

'The row under the box of the question: AI is working (on the left); the model, the mode of Claude Code (a click shows
'their menu) and the circle of the context (on the right)
Dim Shared As PopupMenu mnuAIModels
#ifdef __USE_GTK__
	#if defined(__USE_GTK__) AndAlso Not defined(__USE_GTK4__) AndAlso Not defined(__USE_GTK2__)
		'GTK 3.22 (not in the headers of fbc)
		Extern "C"
			Declare Sub gtk_menu_popup_at_rect(ByVal menu As GtkMenu Ptr, ByVal rect_window As GdkWindow Ptr, ByVal rect As Const GdkRectangle Ptr, ByVal rect_anchor As GdkGravity, ByVal menu_anchor As GdkGravity, ByVal trigger_event As Const GdkEvent Ptr)
			Declare Sub gtk_popover_popup(ByVal popover As GtkPopover Ptr)
		End Extern
	#endif

	'The place x1..x2, y1..y2 of Ctrl (logical; y2 = -1: the height of Ctrl) in the pixels of GTK: in the window of the
	'widget (InWindow, GTK 3), else in the widget
	Function AIGtkAnchorRect(ByRef Ctrl As Control, x1 As Integer, x2 As Integer, y1 As Integer, y2 As Integer, InWindow As Boolean) As GdkRectangle
		Dim As GdkRectangle r
		r.x = Ctrl.ScaleX(x1)
		r.width = Max(1, CInt(Ctrl.ScaleX(x2)) - r.x)
		r.y = Ctrl.ScaleY(y1)
		r.height = Max(1, CInt(Ctrl.ScaleY(IIf(y2 < 0, Ctrl.Height, y2))) - r.y)
		#ifndef __USE_GTK4__
			If InWindow AndAlso gtk_widget_get_has_window(Ctrl.Handle) = 0 Then
				Dim As GtkAllocation a
				gtk_widget_get_allocation(Ctrl.Handle, @a)
				r.x += a.x
				r.y += a.y
			End If
		#endif
		Return r
	End Function

	'The menu of the row as AIMenuShow of Windows: above the place x1..x2 of Ctrl (under it when there is no room), its
	'right side at x2 (AlignLeft: its left side at x1). It is shown from the press of the mouse: the release of the
	'button does not close it (GTK 3 gets the press as the current event)
	#ifdef __USE_GTK4__
		Declare Sub AIGtkMenuStyleAll()
	#endif
	Sub AIMenuPopup(ByRef Ctrl As Control, x1 As Integer, x2 As Integer, AlignLeft As Boolean = False, y1 As Integer = 0, y2 As Integer = -1)
		mnuAIModels.ParentWindow = @frmMain
		Dim As GtkWidget Ptr MenuWidget = mnuAIModels.Handle
		If MenuWidget = 0 OrElse Ctrl.Handle = 0 Then
			mnuAIModels.Popup 0, 0
			Exit Sub
		End If
		#ifdef __USE_GTK4__
			'The changes of the items are applied before the menu is shown (as PopupMenu.Popup)
			#ifdef __MFF_MENU_MODEL__
				If mnuAIModels.FModelIdle Then mnuAIModels.ModelRebuild
			#endif
			'The labels of the items get their markup before the size of the menu is measured (the long header of
			'Effort in one line made the menu very wide)
			AIGtkMenuStyleAll
			If gtk_widget_get_parent(MenuWidget) <> Ctrl.Handle Then
				If gtk_widget_get_parent(MenuWidget) Then gtk_widget_unparent(MenuWidget)
				gtk_widget_set_parent(MenuWidget, Ctrl.Handle)
			End If
			Dim As GdkRectangle r = AIGtkAnchorRect(Ctrl, x1, x2, y1, y2, False)
			gtk_popover_set_pointing_to(GTK_POPOVER(MenuWidget), @r)
			gtk_popover_set_position(GTK_POPOVER(MenuWidget), GTK_POS_TOP)
			gtk_widget_set_halign(MenuWidget, IIf(AlignLeft, GTK_ALIGN_START, GTK_ALIGN_END))
			gtk_popover_popup(GTK_POPOVER(MenuWidget))
		#elseif defined(__USE_GTK2__)
			gtk_menu_popup(GTK_MENU(MenuWidget), NULL, NULL, NULL, NULL, 1, gtk_get_current_event_time())
		#else
			'Without a parent Wayland can not place the menu (as PopupMenu.Popup)
			Dim As GtkWidget Ptr ParentToplevel = gtk_widget_get_toplevel(frmMain.Handle)
			Dim As GtkWidget Ptr MenuToplevel = gtk_widget_get_toplevel(MenuWidget)
			If ParentToplevel <> 0 AndAlso GTK_IS_WINDOW(ParentToplevel) AndAlso MenuToplevel <> 0 AndAlso MenuToplevel <> MenuWidget AndAlso GTK_IS_WINDOW(MenuToplevel) Then
				gtk_window_set_transient_for(GTK_WINDOW(MenuToplevel), GTK_WINDOW(ParentToplevel))
			End If
			'The gap between the menu and the place (6 as in Windows)
			Dim As GdkRectangle r = AIGtkAnchorRect(Ctrl, x1, x2, y1, y2, True)
			r.y -= 6
			r.height += 12
			gtk_menu_popup_at_rect(GTK_MENU(MenuWidget), gtk_widget_get_window(Ctrl.Handle), @r, IIf(AlignLeft, GDK_GRAVITY_NORTH_WEST, GDK_GRAVITY_NORTH_EAST), IIf(AlignLeft, GDK_GRAVITY_SOUTH_WEST, GDK_GRAVITY_SOUTH_EAST), NULL)
		#endif
	End Sub

	'The menus of the row as the menus of Windows (AIMenuPaint): the items are not checkable (no box on the left), the
	'part of the title after the middle dot and the note (under the title) are grey, on the right the check of the chosen
	'item (blue), else the key (1..4) or the value of the menu of the item (grey). The labels of the items get the markup:
	'GTK 3 when the item is added, GTK 4 before the popup (the widgets of the model are made then, they are found by the
	'text of the caption)
	Dim Shared As String AIGtkMenuTexts(Any), AIGtkMenuMarkups(Any), AIGtkMenuRights(Any)
	Dim Shared As Integer AIGtkMenuCount
	Declare Sub mnuAIModels_Click(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)

	Function AIGtkMarkupEscape(ByRef Text As UString) As String
		Dim As String s = ToUtf8(Text)
		Dim As gchar Ptr p = g_markup_escape_text(StrPtr(s), -1)
		If p = 0 Then Return ""
		s = *p
		g_free p
		Return s
	End Function

	Sub AIGtkMenuStyle(Lbl As GtkWidget Ptr, Index As Integer, OnlyLabel As Boolean = False)
		If Lbl = 0 OrElse Index < 0 OrElse Index >= AIGtkMenuCount Then Exit Sub
		Dim As GtkWidget Ptr Parent = gtk_widget_get_parent(Lbl)
		Dim As Boolean InBox = Parent <> 0 AndAlso GTK_IS_BOX(Parent)
		'Underscores of the names are not mnemonics
		gtk_label_set_use_underline(GTK_LABEL(Lbl), False)
		If AIGtkMenuRights(Index) <> "" AndAlso Not InBox Then
			'The item of a submenu of GTK 4 (GtkModelButton): the value after the title
			gtk_label_set_markup(GTK_LABEL(Lbl), AIGtkMenuMarkups(Index) & "    " & AIGtkMenuRights(Index))
		Else
			gtk_label_set_markup(GTK_LABEL(Lbl), AIGtkMenuMarkups(Index))
		End If
		If AIGtkMenuRights(Index) = "" OrElse Not InBox Then Exit Sub
		Dim As GtkWidget Ptr RightLbl = gtk_label_new("")
		gtk_label_set_markup(GTK_LABEL(RightLbl), AIGtkMenuRights(Index))
		#ifdef __USE_GTK2__
			'GTK 2 has no margins and expand of widgets: the alignment and the padding of GtkMisc
			gtk_misc_set_alignment(GTK_MISC(RightLbl), 1.0, 0.0)
			gtk_misc_set_padding(GTK_MISC(RightLbl), 12, 0)
		#else
			gtk_label_set_xalign(GTK_LABEL(RightLbl), 1.0)
			gtk_widget_set_margin_start(RightLbl, 24)
			gtk_widget_set_hexpand(Lbl, True)
			gtk_widget_set_valign(RightLbl, GTK_ALIGN_START)
		#endif
		#ifdef __USE_GTK4__
			gtk_box_append(GTK_BOX(Parent), RightLbl)
		#else
			'The label of the item is packed at the end: the new label goes after it
			gtk_box_pack_end(GTK_BOX(Parent), RightLbl, False, False, 0)
			gtk_box_reorder_child(GTK_BOX(Parent), RightLbl, 0)
			gtk_widget_show(RightLbl)
		#endif
	End Sub

	Sub AIGtkMenuClear()
		AIGtkMenuCount = 0
		Erase AIGtkMenuTexts, AIGtkMenuMarkups, AIGtkMenuRights
		mnuAIModels.ParentWindow = @frmMain
		mnuAIModels.Clear
	End Sub

	'The lines of the text (up to MaxChars): a label which wraps is as wide as its text in one line in the menus of GTK 4
	Function AIGtkWrapText(ByRef Text As UString, MaxChars As Integer) As UString
		Dim As UString Result, Line_, Word
		Dim As Integer i = 1, n = Len(Text)
		Do While i <= n
			Dim As Integer j = InStr(i, Text, " ")
			If j = 0 Then j = n + 1
			Word = Mid(Text, i, j - i)
			If Line_ <> "" AndAlso Len(Line_) + 1 + Len(Word) > MaxChars Then
				Result &= Line_ & Chr(10)
				Line_ = Word
			ElseIf Line_ = "" Then
				Line_ = Word
			Else
				Line_ &= " " & Word
			End If
			i = j + 1
		Loop
		Return Result & Line_
	End Function
	
	'An item of the menu (of the item ParentItem when it is not 0). Header: the grey text above the items (not chosen)
	Function AIGtkMenuAdd(ParentItem As MenuItem Ptr, ByRef Title As UString, ByRef Key As String, ByRef Note As UString = "", ByRef RightText As UString = "", Checked As Boolean = False, Header As Boolean = False) As MenuItem Ptr
		Dim As Integer DotPos = IIf(Header, 0, InStrRev(Title, WChr(&HB7)))
		Dim As UString Name_ = Title, Grey
		If DotPos > 0 Then
			Name_ = RTrim(Left(Title, DotPos - 1))
			Grey = LTrim(Mid(Title, DotPos + 1))
		End If
		'The caption has no mnemonic: GTK 4 finds the label by it
		Dim As UString Caption = Replace(Replace(Name_, "&", ""), "_", " ")
		Dim As MenuItem Ptr mi
		If ParentItem <> 0 Then
			mi = ParentItem->Add(Caption, "", Key, @mnuAIModels_Click, False, -1, Not Header)
		Else
			mi = mnuAIModels.Add(Caption, "", Key, @mnuAIModels_Click, False, -1, Not Header)
		End If
		Dim As String Markup
		If Header Then
			Markup = "<span size=""smaller"" alpha=""60%"">" & AIGtkMarkupEscape(AIGtkWrapText(Name_, 46)) & "</span>"
		Else
			Markup = AIGtkMarkupEscape(Name_)
			If Grey <> "" Then Markup &= "  <span alpha=""55%"">" & AIGtkMarkupEscape(Grey) & "</span>"
			If Note <> "" Then Markup &= !"\n<span size=""smaller"" alpha=""55%"">" & AIGtkMarkupEscape(Note) & "</span>"
		End If
		Dim As String Right_
		If Checked Then
			Right_ = "<span foreground=""#598FEC""><b>" & ToUtf8(WChr(&H2713)) & "</b></span>"
		ElseIf RightText <> "" Then
			Right_ = "<span alpha=""55%"">" & AIGtkMarkupEscape(RightText) & "</span>"
		End If
		ReDim Preserve AIGtkMenuTexts(AIGtkMenuCount)
		ReDim Preserve AIGtkMenuMarkups(AIGtkMenuCount)
		ReDim Preserve AIGtkMenuRights(AIGtkMenuCount)
		AIGtkMenuTexts(AIGtkMenuCount) = ToUtf8(Caption)
		AIGtkMenuMarkups(AIGtkMenuCount) = Markup
		AIGtkMenuRights(AIGtkMenuCount) = Right_
		AIGtkMenuCount += 1
		#ifndef __USE_GTK4__
			If mi <> 0 Then AIGtkMenuStyle mi->Label, AIGtkMenuCount - 1
		#endif
		Return mi
	End Function

	#ifdef __USE_GTK4__
		'The labels of the items in the widgets of the menu (the pages of the submenus too): the first item with the text
		'which is not yet done
		Sub AIGtkMenuStyleTree(w As GtkWidget Ptr, Done() As Boolean)
			Dim As GtkWidget Ptr c = gtk_widget_get_first_child(w), NextChild
			While c
				NextChild = gtk_widget_get_next_sibling(c)
				If GTK_IS_LABEL(c) Then
					Dim As ZString Ptr pText = Cast(ZString Ptr, gtk_label_get_text(GTK_LABEL(c)))
					If pText <> 0 AndAlso *pText <> "" Then
						Dim As String Text = *pText
						For i As Integer = 0 To AIGtkMenuCount - 1
							If (Not Done(i)) AndAlso AIGtkMenuTexts(i) = Text Then
								Done(i) = True
								AIGtkMenuStyle c, i
								Exit For
							End If
						Next
					End If
				Else
					AIGtkMenuStyleTree c, Done()
				End If
				c = NextChild
			Wend
		End Sub
		
		Sub AIGtkMenuStyleAll()
			If AIGtkMenuCount = 0 OrElse mnuAIModels.Handle = 0 Then Exit Sub
			Dim As Boolean Done(AIGtkMenuCount - 1)
			AIGtkMenuStyleTree mnuAIModels.Handle, Done()
		End Sub
	#endif

	Sub AIGtkMenuShow(ByRef Ctrl As Control, x1 As Integer, x2 As Integer, AlignLeft As Boolean = False)
		AIMenuPopup Ctrl, x1, x2, AlignLeft
	End Sub
#elseif Not defined(__USE_WINAPI__)
	'Cocoa, UIKit, Android, Web: the menu of the platform at the mouse (PopupMenu.Popup), the check of the chosen item,
	'the note and the value of the item in its text
	Declare Sub mnuAIModels_Click(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)

	Sub AIMenuPopup(ByRef Ctrl As Control, x1 As Integer, x2 As Integer, AlignLeft As Boolean = False, y1 As Integer = 0, y2 As Integer = -1)
		mnuAIModels.ParentWindow = @frmMain
		mnuAIModels.Popup 0, 0
	End Sub

	Function AIGtkMarkupEscape(ByRef Text As UString) As String
		Return ToUtf8(Text)
	End Function

	Sub AIGtkMenuClear()
		mnuAIModels.ParentWindow = @frmMain
		mnuAIModels.Clear
	End Sub

	'An item of the menu (of the item ParentItem when it is not 0). Header: the text above the items (not chosen)
	Function AIGtkMenuAdd(ParentItem As MenuItem Ptr, ByRef Title As UString, ByRef Key As String, ByRef Note As UString = "", ByRef RightText As UString = "", Checked As Boolean = False, Header As Boolean = False) As MenuItem Ptr
		Dim As UString Caption = Replace(Title, "&", "")
		If Note <> "" Then Caption &= " - " & Note
		If RightText <> "" Then Caption &= "    " & RightText
		Dim As MenuItem Ptr mi
		If ParentItem <> 0 Then
			mi = ParentItem->Add(Caption, "", Key, @mnuAIModels_Click, Checked, -1, Not Header)
		Else
			mi = mnuAIModels.Add(Caption, "", Key, @mnuAIModels_Click, Checked, -1, Not Header)
		End If
		If mi <> 0 AndAlso Checked Then mi->Checked = True
		Return mi
	End Function

	Sub AIGtkMenuShow(ByRef Ctrl As Control, x1 As Integer, x2 As Integer, AlignLeft As Boolean = False)
		AIMenuPopup Ctrl, x1, x2, AlignLeft
	End Sub
#endif
'The places in the row (logical): the model, the mode, the circle
Dim Shared As Integer AIStatusModelLeft, AIStatusModelRight, AIStatusModeLeft, AIStatusModeRight, AIStatusRingLeft
'The part under the mouse or with the open menu: 0 none, 1 the model, 2 the mode
Dim Shared As Integer AIStatusHoverPart, AIStatusMenuPart
Const AIStatusRingSize = 14
'The blue of the circle and of the check of the menu, orange: the context is almost full
#define AIAccentColor BGR(89, 143, 236)
#define AIAccentWarnColor BGR(230, 150, 60)

'The modes of the permissions of Claude Code (--permission-mode)
Function AIClaudeModeValue(Index As Integer) As String
	Select Case Index
	Case 1: Return "default"
	Case 2: Return "acceptEdits"
	Case 3: Return "plan"
	Case 4: Return "bypassPermissions"
	Case Else: Return "auto"
	End Select
End Function

Function AIClaudeModeIndex() As Integer
	For i As Integer = 0 To 4
		If AIClaudeModeValue(i) = AIClaudePermissionMode Then Return i
	Next
	Return 0
End Function

Function AIClaudeModeTitle(Index As Integer) As UString
	Select Case Index
	Case 1: Return ML("Manual")
	Case 2: Return ML("Accept edits")
	Case 3: Return ML("Plan")
	Case 4: Return ML("Bypass permissions")
	Case Else: Return ML("Auto")
	End Select
End Function

Function AIClaudeModeNote(Index As Integer) As UString
	Select Case Index
	Case 1: Return ML("Always ask before changes")
	Case 2: Return ML("Accept all the edits of the files")
	Case 3: Return ML("Make a plan before changes")
	Case 4: Return ML("Do everything without questions")
	Case Else: Return ML("Claude decides about the permissions")
	End Select
End Function

Function AIContextWindowSize() As LongInt
	Return IIf(AIContextWindow > 0, AIContextWindow, 200000)
End Function

Function AIThousands(Value As LongInt) As String
	Dim As String s = Str(Value), r
	Dim As Integer n = Len(s)
	For i As Integer = 1 To n
		r &= Mid(s, i, 1)
		If (n - i) Mod 3 = 0 AndAlso i < n Then r &= " "
	Next
	Return r
End Function

Function AIContextHint() As UString
	If AIContextUsed <= 0 Then Return ML("Context") & ": " & ML("no data yet")
	Dim As LongInt Size = AIContextWindowSize()
	Return ML("Context") & ": " & AIThousands(AIContextUsed) & " / " & AIThousands(Size) & " " & ML("tokens") & " (" & Min(100, CInt(AIContextUsed * 100 \ Size)) & "%)"
End Function

#ifndef __USE_WINAPI__
	'The family of the font of the system (GTK: gtk-font-name, "Cantarell 11" -> Cantarell). The fonts of Windows
	'(Segoe UI) and the default font of MyFbFramework may be not installed: a font which is not found is a serif font
	Function AISystemFontName() As String
		Static As String FontName
		If FontName <> "" Then Return FontName
		FontName = "Sans"
		#ifdef __USE_GTK__
			#ifndef __USE_GTK4__
				Dim As gchar Ptr SettingsFont
				Dim As GtkSettings Ptr Settings = gtk_settings_get_default()
				If Settings <> 0 Then g_object_get(Settings, "gtk-font-name", @SettingsFont, NULL)
				If SettingsFont <> 0 Then
					Dim As PangoFontDescription Ptr Desc = pango_font_description_from_string(SettingsFont)
					If Desc <> 0 Then
						Dim As Const gchar Ptr Family = pango_font_description_get_family(Desc)
						If Family <> 0 AndAlso *Family <> "" Then FontName = *Family
						pango_font_description_free(Desc)
					End If
					g_free(SettingsFont)
				End If
			#endif
		#endif
		Return FontName
	End Function

	'The canvas has its own font (not the font of the control): the font of the system in the size of the control
	Sub AICanvasSetFont(ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
		Dim As String FontName = AISystemFontName()
		If Canvas.Font.Name <> FontName Then Canvas.Font.Name = FontName
		If Canvas.Font.Size <> Sender.Font.Size Then Canvas.Font.Size = Sender.Font.Size
	End Sub
#endif

'The texts of the row are measured and drawn with the font of the row (logical units)
Function AIStatusTextWidth(ByRef Sender As Control, ByRef Text As WString) As Integer
	#ifdef __USE_WINAPI__
		Dim As HDC DC = GetDC(Sender.Handle)
		Dim As HGDIOBJ OldFont = SelectObject(DC, Sender.Font.Handle)
		Dim As ..SIZE sz
		GetTextExtentPoint32W(DC, @Text, Len(Text), @sz)
		SelectObject(DC, OldFont)
		ReleaseDC(Sender.Handle, DC)
		Return Sender.UnScaleX(sz.cx)
	#else
		AICanvasSetFont Sender, Sender.Canvas
		Return Sender.Canvas.TextWidth(Text)
	#endif
End Function

Sub AIStatusText(ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas, x As Integer, ByRef Text As WString, Clr As Integer)
	#ifdef __USE_WINAPI__
		Dim As HGDIOBJ OldFont = SelectObject(Canvas.Handle, Sender.Font.Handle)
		SetBkMode(Canvas.Handle, TRANSPARENT)
		SetTextColor(Canvas.Handle, Clr)
		Dim As RECT rc = Type(Sender.ScaleX(x), 0, Sender.ScaleX(Sender.Width), Sender.ScaleY(Sender.Height))
		DrawTextW(Canvas.Handle, @Text, -1, @rc, DT_SINGLELINE Or DT_VCENTER Or DT_NOPREFIX)
		SelectObject(Canvas.Handle, OldFont)
	#else
		AICanvasSetFont Sender, Canvas
		Canvas.TextOut x, (Sender.Height - Canvas.TextHeight(Text)) \ 2, Text, Clr, -1
	#endif
End Sub

'A text on a round background while the mouse is over it or its menu is open
Sub AIStatusDrawPill(ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas, Part As Integer, PillLeft As Integer, PillRight As Integer, ByRef Text As WString, ClrBack As Integer, ClrText As Integer, ByRef Extra As WString = "")
	Dim As Boolean Lit = AIStatusHoverPart = Part OrElse AIStatusMenuPart = Part
	If Lit Then
		Dim As Integer PillColor = AIImageBlend(ClrText, ClrBack, 14)
		#ifdef __USE_WINAPI__
			Dim As GpGraphics Ptr G
			If Canvas.Handle <> 0 AndAlso GdipCreateFromHDC(Canvas.Handle, @G) = 0 AndAlso G <> 0 Then
				GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
				Dim As GpPath Ptr Path = AIImageRoundPath(Sender.ScaleX(PillLeft), Sender.ScaleY(1), Sender.ScaleX(PillRight - PillLeft), Sender.ScaleY(Sender.Height - 2), Sender.ScaleX(6))
				If Path <> 0 Then
					Dim As GpBrush Ptr Brush
					GdipCreateSolidFill(AIImageARGB(PillColor), Cast(GpSolidFill Ptr Ptr, @Brush))
					GdipFillPath(G, Brush, Path)
					GdipDeleteBrush(Brush)
					GdipDeletePath(Path)
				End If
				GdipDeleteGraphics(G)
			End If
		#else
			Canvas.Pen.Color = PillColor
			Canvas.Brush.Color = PillColor
			Canvas.RoundRect PillLeft, 1, PillRight, Sender.Height - 1, 12, 12
		#endif
	End If
	AIStatusText Sender, Canvas, PillLeft + 8, Text, AIImageBlend(ClrText, ClrBack, IIf(Lit, 100, 80))
	'The grey text after it (the effort of Claude Code)
	If Extra <> "" Then
		Dim As Integer ExtraLeft = PillLeft + 8 + AIStatusTextWidth(Sender, Text & " " & Extra) - AIStatusTextWidth(Sender, Extra)
		AIStatusText Sender, Canvas, ExtraLeft, Extra, AIImageBlend(ClrText, ClrBack, IIf(Lit, 65, 50))
	End If
End Sub

Sub pnlAIStatus_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	Dim As Integer ClrBack, ClrText
	AIImageColors Sender, ClrBack, ClrText
	Canvas.Pen.Color = ClrBack
	Canvas.Brush.Color = ClrBack
	Canvas.Rectangle 0, 0, Sender.Width + 1, Sender.Height + 1
	Dim As UString Model = cboAIAgentModels.Text, ModelExtra
	If Model = "" Then
		Model = ML("No model")
	ElseIf IsClaudeCodeAgent() Then
		'Opus 5.5 Medium: the version is known after the first answer (or from the session of the opened chat)
		Dim As String ModelID = IIf(AIClaudeModelID <> "" AndAlso AIClaudeModelAlias = AIClaudeModelName(), AIClaudeModelID, AIClaudeModelName())
		If Trim(ModelID) <> "" Then
			'Opus 5.5 Medium (as in Claude; the effort grey, Claude Code is seen in the list of the agents)
			Model = AIClaudeModelTitle(ModelID)
			ModelExtra = AIClaudeEffortTitle(AIClaudeEffort)
		End If
	End If
	Dim As UString Mode = IIf(IsClaudeCodeAgent(), AIClaudeModeTitle(AIClaudeModeIndex()), "")
	AIStatusRingLeft = Sender.Width - 10 - AIStatusRingSize
	If Mode <> "" Then
		AIStatusModeRight = AIStatusRingLeft - 6
		AIStatusModeLeft = AIStatusModeRight - AIStatusTextWidth(Sender, Mode) - 16
	Else
		AIStatusModeRight = AIStatusRingLeft - 2
		AIStatusModeLeft = AIStatusModeRight
	End If
	AIStatusModelRight = AIStatusModeLeft - 4
	AIStatusModelLeft = AIStatusModelRight - AIStatusTextWidth(Sender, IIf(ModelExtra <> "", Model & " " & ModelExtra, Model)) - 16
	'The circle of the context: the track and the used part from the top clockwise
	'The ring: the 5-hour limit of the plan for Claude Code (when it is known), else the context
	Dim As Double Part = IIf(AIContextUsed > 0, Min(1.0, AIContextUsed / AIContextWindowSize()), 0)
	If IsClaudeCodeAgent() AndAlso AILimitHoursUsed >= 0 Then
		Part = IIf(AILimitHoursReset > 0 AndAlso AILimitHoursReset <= time_(NULL), 0, Min(1.0, AILimitHoursUsed))
	End If
	#ifdef __USE_WINAPI__
		Dim As GpGraphics Ptr G
		If Canvas.Handle <> 0 AndAlso GdipCreateFromHDC(Canvas.Handle, @G) = 0 AndAlso G <> 0 Then
			GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
			GdipSetPixelOffsetMode(G, PixelOffsetModeHighQuality)
			If AIStatusHoverPart = 3 OrElse AIStatusMenuPart = 3 Then
				Dim As GpPath Ptr Path = AIImageRoundPath(Sender.ScaleX(AIStatusRingLeft - 5), Sender.ScaleY(1), Sender.ScaleX(AIStatusRingSize + 10), Sender.ScaleY(Sender.Height - 2), Sender.ScaleX(6))
				If Path <> 0 Then
					Dim As GpBrush Ptr Brush
					GdipCreateSolidFill(AIImageARGB(AIImageBlend(ClrText, ClrBack, 14)), Cast(GpSolidFill Ptr Ptr, @Brush))
					GdipFillPath(G, Brush, Path)
					GdipDeleteBrush(Brush)
					GdipDeletePath(Path)
				End If
			End If
			Dim As Single Thick = Sender.ScaleX(2), d = Sender.ScaleX(AIStatusRingSize) - Thick
			Dim As Single rx = Sender.ScaleX(AIStatusRingLeft) + Thick / 2, ry = (Sender.ScaleY(Sender.Height) - d) / 2
			Dim As GpPen Ptr Pen
			GdipCreatePen1(AIImageARGB(AIImageBlend(ClrText, ClrBack, 25)), Thick, UnitPixel, @Pen)
			GdipDrawEllipse(G, Pen, rx, ry, d, d)
			GdipDeletePen(Pen)
			If Part > 0 Then
				GdipCreatePen1(AIImageARGB(IIf(Part > 0.8, AIAccentWarnColor, AIAccentColor)), Thick, UnitPixel, @Pen)
				GdipSetPenLineCap197819(Pen, LineCapRound, LineCapRound, DashCapRound)
				GdipDrawArc(G, Pen, rx, ry, d, d, -90, Max(4.0, CSng(Part * 360)))
				GdipDeletePen(Pen)
			End If
			GdipDeleteGraphics(G)
		End If
	#elseif defined(__USE_GTK__)
		'The background under the mouse, the grey track and the used part from the top clockwise (cairo, device pixels)
		If AIStatusHoverPart = 3 OrElse AIStatusMenuPart = 3 Then
			Canvas.Pen.Color = AIImageBlend(ClrText, ClrBack, 14)
			Canvas.Brush.Color = AIImageBlend(ClrText, ClrBack, 14)
			Canvas.RoundRect AIStatusRingLeft - 5, 1, AIStatusRingLeft + AIStatusRingSize + 5, Sender.Height - 1, 12, 12
		End If
		Dim As cairo_t Ptr cr = Cast(cairo_t Ptr, Canvas.Handle)
		If cr <> 0 Then
			Dim As Double Thick = Sender.ScaleX(2), d = Sender.ScaleX(AIStatusRingSize) - Thick
			Dim As Double cx = Sender.ScaleX(AIStatusRingLeft) + Thick / 2 + d / 2, cy = Sender.ScaleY(Sender.Height) / 2
			Dim As Integer Track = AIImageBlend(ClrText, ClrBack, 25)
			cairo_save(cr)
			cairo_set_line_width(cr, Thick)
			cairo_new_path(cr)
			cairo_set_source_rgb(cr, GetRed(Track) / 255, GetGreen(Track) / 255, GetBlue(Track) / 255)
			cairo_arc(cr, cx, cy, d / 2, 0, 2 * G_PI)
			cairo_stroke(cr)
			If Part > 0 Then
				Dim As Integer Clr = IIf(Part > 0.8, AIAccentWarnColor, AIAccentColor)
				cairo_set_source_rgb(cr, GetRed(Clr) / 255, GetGreen(Clr) / 255, GetBlue(Clr) / 255)
				cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND)
				cairo_new_path(cr)
				cairo_arc(cr, cx, cy, d / 2, -G_PI / 2, -G_PI / 2 + Max(4.0 / 180 * G_PI, Part * 2 * G_PI))
				cairo_stroke(cr)
			End If
			cairo_restore(cr)
		End If
	#else
		Canvas.Pen.Color = IIf(Part > 0, IIf(Part > 0.8, AIAccentWarnColor, AIAccentColor), AIImageBlend(ClrText, ClrBack, 25))
		Canvas.Brush.Color = ClrBack
		Canvas.RoundRect AIStatusRingLeft, (Sender.Height - AIStatusRingSize) \ 2, AIStatusRingLeft + AIStatusRingSize, (Sender.Height + AIStatusRingSize) \ 2, AIStatusRingSize, AIStatusRingSize
	#endif
	AIStatusDrawPill Sender, Canvas, 1, AIStatusModelLeft, AIStatusModelRight, Model, ClrBack, ClrText, ModelExtra
	If Mode <> "" Then AIStatusDrawPill Sender, Canvas, 2, AIStatusModeLeft, AIStatusModeRight, Mode, ClrBack, ClrText
	If bInAIThread Then
		Dim As UString Working = WChr(&H25CF) & " " & ML("AI is working...")
		AIStatusText Sender, Canvas, 10, Working, AIImageBlend(ClrText, ClrBack, 70)
	End If
End Sub

Function AIStatusPartAt(x As Integer) As Integer
	If x >= AIStatusModelLeft AndAlso x < AIStatusModelRight Then Return 1
	If x >= AIStatusModeLeft AndAlso x < AIStatusModeRight Then Return 2
	If x >= AIStatusRingLeft - 5 AndAlso x < AIStatusRingLeft + AIStatusRingSize + 5 Then Return 3
	Return 0
End Function

Sub pnlAIStatus_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	Dim As Integer Part = AIStatusPartAt(x)
	If Part = AIStatusHoverPart Then Exit Sub
	AIStatusHoverPart = Part
	#ifdef __USE_WINAPI__
		Sender.Cursor = IIf(Part <> 0, crHand, crArrow)
	#endif
	Sender.Repaint
End Sub

Sub pnlAIStatus_MouseLeave(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	If AIStatusHoverPart = 0 Then Exit Sub
	AIStatusHoverPart = 0
	Sender.Repaint
End Sub

Sub AIModelSelect(Index As Integer)
	If Index < 0 OrElse Index >= cboAIAgentModels.ItemCount OrElse Index = cboAIAgentModels.ItemIndex Then Exit Sub
	cboAIAgentModels.ItemIndex = Index
	cboAIAgentModels_Change cboAIAgentModels, cboAIAgentModels
	pnlAIStatus.Repaint
End Sub

'The mode is used by the next question (claude is started for every question)
Sub AIClaudeModeSelect(Index As Integer)
	If Index < 0 OrElse Index > 4 Then Exit Sub
	AIClaudePermissionMode = AIClaudeModeValue(Index)
	iniSettings.WriteString("AIAgents", "ClaudePermissionMode", AIClaudePermissionMode)
	pnlAIStatus.Repaint
End Sub

Declare Sub AIAddFiles()
Declare Sub AIAccountChoose(Chosen As Integer)
Declare Sub AIAddFolder()
Declare Function AIClaudeMenuModel(Index As Integer) As String
Sub mnuAIModels_Click(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
	Dim As String Key = Sender.ToString
	If Left(Key, 7) = "AIModel" Then
		AIModelSelect Val(Mid(Key, 8))
	ElseIf Left(Key, 8) = "AIClaude" Then
		'The model of Claude Code (--model)
		AIClaudeModelOverride = AIClaudeMenuModel(Val(Mid(Key, 9)))
		iniSettings.WriteString("AIAgents", "ClaudeModel", AIClaudeModelOverride)
		pnlAIStatus.Repaint
	ElseIf Left(Key, 8) = "AIEffort" Then
		'The effort of Claude Code (--effort)
		AIClaudeEffort = AIClaudeEffortValue(Val(Mid(Key, 9)))
		iniSettings.WriteString("AIAgents", "ClaudeEffort", AIClaudeEffort)
		pnlAIStatus.Repaint
	ElseIf Left(Key, 6) = "AIMode" Then
		AIClaudeModeSelect Val(Mid(Key, 7))
	ElseIf Left(Key, 9) = "AIAccount" Then
		AIAccountChoose Val(Mid(Key, 10))
	ElseIf Key = "AIAddFiles" Then
		AIAddFiles
		If txtAIRequest.Enabled Then txtAIRequest.SetFocus
	ElseIf Key = "AIAddFolder" Then
		AIAddFolder
		If txtAIRequest.Enabled Then txtAIRequest.SetFocus
	End If
End Sub

'The items of the menu of the row: the titles, the notes under them (the modes), the checked item, the title of the menu
Dim Shared As UString AIMenuTitles(Any), AIMenuNotes(Any), AIMenuHeader
Dim Shared As Integer AIMenuChecked = -1
'The items which open a menu next to the menu (Effort, More models): ">" and the grey text on the right ("" for the
'other items; AIMenuShow clears them)
Dim Shared As UString AIMenuSubs(Any)
'The line above the item (the groups of the items)
Dim Shared As Boolean AIMenuSepBefore(Any)
'The keys of the items (1..4 for the models): grey on the right (the check instead of it on the chosen item)
Dim Shared As String AIMenuKeys(Any)
Dim Shared As Boolean AIMenuSubOpened, AIMenuBack

Function AIMenuIsSub(Index As Integer) As Boolean
	Return Index >= 0 AndAlso Index <= UBound(AIMenuSubs) AndAlso AIMenuSubs(Index) <> ""
End Function

'The models of Claude Code in the menu of the model (--model): the aliases of claude for the latest models
Function AIClaudeMenuModel(Index As Integer) As String
	Select Case Index
	Case 0: Return "opus"
	Case 1: Return "sonnet"
	Case 2: Return "fable"
	Case 3: Return "haiku"
	End Select
	Return ""
End Function

Sub AIMenuSetItems(Part As Integer, AgentsOnly As Boolean = False)
	#ifdef __USE_WINAPI__
		If Part = 1 AndAlso CInt(IsClaudeCodeAgent()) AndAlso CInt(Not AgentsOnly) Then
			'Claude Code: the models, Effort >, More models > (the agents of the list)
			ReDim AIMenuTitles(5)
			ReDim AIMenuNotes(5)
			ReDim AIMenuSubs(5)
			ReDim AIMenuSepBefore(5)
			ReDim AIMenuKeys(5)
			AIMenuSepBefore(4) = True
			AIMenuSepBefore(5) = True
			Dim As String Current = LCase(AIClaudeModelName())
			AIMenuChecked = -1
			For i As Integer = 0 To 3
				Dim As String Alias_ = AIClaudeMenuModel(i)
				'The version is known for the model which answered
				If AIClaudeModelID <> "" AndAlso InStr(LCase(AIClaudeModelID), Alias_) > 0 Then
					AIMenuTitles(i) = AIClaudeModelTitle(AIClaudeModelID)
				Else
					AIMenuTitles(i) = AIClaudeModelTitle(Alias_)
				End If
				'Fable: as in Claude
				If Alias_ = "fable" Then AIMenuTitles(i) &= " " & WChr(&HB7) & " " & ML("Requires usage credits")
				AIMenuKeys(i) = Str(i + 1)
				If Current = Alias_ OrElse (Left(Current, 7) = "claude-" AndAlso InStr(Current, Alias_) > 0) Then AIMenuChecked = i
			Next
			AIMenuTitles(4) = ML("Effort")
			AIMenuSubs(4) = ">" & AIClaudeEffortTitle(AIClaudeEffort)
			AIMenuTitles(5) = ML("More models")
			AIMenuSubs(5) = ">"
			AIMenuHeader = ""
			Exit Sub
		End If
	#endif
	If Part = 1 Then
		Dim As Integer Count = cboAIAgentModels.ItemCount
		ReDim AIMenuTitles(Count - 1)
		ReDim AIMenuNotes(Count - 1)
		For i As Integer = 0 To Count - 1
			AIMenuTitles(i) = cboAIAgentModels.Item(i)
		Next
		AIMenuChecked = cboAIAgentModels.ItemIndex
		AIMenuHeader = ""
	Else
		ReDim AIMenuTitles(4)
		ReDim AIMenuNotes(4)
		For i As Integer = 0 To 4
			AIMenuTitles(i) = AIClaudeModeTitle(i)
			AIMenuNotes(i) = AIClaudeModeNote(i)
		Next
		AIMenuChecked = AIClaudeModeIndex()
		AIMenuHeader = ML("Mode")
	End If
End Sub

#ifdef __USE_WINAPI__
	'The menu like the menu of Claude: a window with round corners, the rows (a title, a note under it), the check of
	'the chosen item on the right. It works like a menu: the mouse is captured until an item is chosen or a click is
	'outside it (Esc, the arrows, Enter, the wheel)
	Dim Shared As HWND AIMenuWnd
	Dim Shared As RECT AIMenuSubRect
	'The menu stays when the menu of its item is opened: its window shows the picture of it (AIMenuSnapBmp) until the
	'menu of the item is closed. The mouse on another item of it goes back to it (AIMenuBack, AIMenuBackHover).
	Dim Shared As HWND AIMenuSnapWnd
	Dim Shared As HBITMAP AIMenuSnapBmp
	Dim Shared As Integer AIMenuSnapW, AIMenuSnapH, AIMenuSnapOffset, AIMenuSnapItemH, AIMenuSnapFirst, AIMenuSnapVisible, AIMenuSnapSub, AIMenuBackHover = -1

	Sub AIMenuSnapDestroy()
		If AIMenuSnapWnd <> 0 Then DestroyWindow AIMenuSnapWnd: AIMenuSnapWnd = 0
		If AIMenuSnapBmp <> 0 Then DeleteObject AIMenuSnapBmp: AIMenuSnapBmp = 0
	End Sub

	'The item of the menu which stays (-1: the point is not on an item of it)
	Function AIMenuSnapItemAt(ByVal pt As ..POINT) As Integer
		If AIMenuSnapWnd = 0 Then Return -1
		Dim As RECT rc
		GetWindowRect(AIMenuSnapWnd, @rc)
		If PtInRect(@rc, pt) = 0 Then Return -1
		Dim As Integer y = pt.y - rc.top - AIMenuSnapOffset
		If y < 0 OrElse AIMenuSnapItemH <= 0 OrElse y \ AIMenuSnapItemH >= AIMenuSnapVisible Then Return -1
		Return AIMenuSnapFirst + y \ AIMenuSnapItemH
	End Function
	Dim Shared As HFONT AIMenuFont, AIMenuFontSmall
	Dim Shared As Integer AIMenuHover = -1, AIMenuTop, AIMenuVisible, AIMenuItemH, AIMenuPad, AIMenuHeaderH, AIMenuWidth, AIMenuHeight

	Function AIMenuCount() As Integer
		Return UBound(AIMenuTitles) + 1
	End Function

	Sub AIMenuPaint(ByVal hWnd As HWND)
		Dim As PAINTSTRUCT ps
		Dim As HDC DC = BeginPaint(hWnd, @ps)
		Dim As Integer W = AIMenuWidth, H = AIMenuHeight, Count = AIMenuCount()
		Dim As HDC MemDC = CreateCompatibleDC(DC)
		Dim As HBITMAP MemBmp = CreateCompatibleBitmap(DC, W, H)
		Dim As HGDIOBJ OldBmp = SelectObject(MemDC, MemBmp)
		Dim As Integer ClrBack, ClrText
		AIImageColors pnlAIStatus, ClrBack, ClrText
		Dim As Integer ClrMenu = AIImageBlend(ClrText, ClrBack, 5)
		Dim As Single S = pnlAIStatus.ScaleX(1)
		Dim As Integer Top = AIMenuPad + AIMenuHeaderH
		Dim As GpGraphics Ptr G
		If GdipCreateFromHDC(MemDC, @G) = 0 AndAlso G <> 0 Then
			GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
			GdipSetPixelOffsetMode(G, PixelOffsetModeHighQuality)
			GdipGraphicsClear(G, AIImageARGB(ClrMenu))
			Dim As GpPen Ptr Pen
			Dim As GpBrush Ptr Brush
			'The border (the corners are round by Windows 11, else by the region of the window)
			Dim As GpPath Ptr Path = AIImageRoundPath(0.5, 0.5, W - 1, H - 1, 8 * S)
			If Path <> 0 Then
				GdipCreatePen1(AIImageARGB(AIInputBorderColor()), 1, UnitPixel, @Pen)
				GdipDrawPath(G, Pen, Path)
				GdipDeletePen(Pen)
				GdipDeletePath(Path)
			End If
			For i As Integer = AIMenuTop To Min(AIMenuTop + AIMenuVisible, Count) - 1
				Dim As Single y = Top + (i - AIMenuTop) * AIMenuItemH
				If i > AIMenuTop AndAlso i <= UBound(AIMenuSepBefore) AndAlso CInt(AIMenuSepBefore(i)) Then
					GdipCreatePen1(AIImageARGB(AIImageBlend(ClrText, ClrBack, 18)), 1, UnitPixel, @Pen)
					GdipDrawLine(G, Pen, AIMenuPad + 10 * S, y, W - AIMenuPad - 10 * S, y)
					GdipDeletePen(Pen)
				End If
				If i = AIMenuHover Then
					Path = AIImageRoundPath(AIMenuPad, y + 2 * S, W - 2 * AIMenuPad, AIMenuItemH - 4 * S, 6 * S)
					If Path <> 0 Then
						GdipCreateSolidFill(AIImageARGB(AIImageBlend(ClrText, ClrBack, 14)), Cast(GpSolidFill Ptr Ptr, @Brush))
						GdipFillPath(G, Brush, Path)
						GdipDeleteBrush(Brush)
						GdipDeletePath(Path)
					End If
				End If
				If i = AIMenuChecked Then
					'The check of the chosen item (by the title)
					Dim As Single cx = W - AIMenuPad - 20 * S, cy = y + IIf(AIMenuNotes(i) <> "", 16 * S, AIMenuItemH / 2)
					GdipCreatePen1(AIImageARGB(AIAccentColor), 1.8 * S, UnitPixel, @Pen)
					GdipSetPenLineCap197819(Pen, LineCapRound, LineCapRound, DashCapRound)
					GdipSetPenLineJoin(Pen, LineJoinRound)
					Dim As GpPointF pts(2) = {Type(cx - 6 * S, cy), Type(cx - 2 * S, cy + 4 * S), Type(cx + 6 * S, cy - 5 * S)}
					GdipDrawLines(G, Pen, @pts(0), 3)
					GdipDeletePen(Pen)
				End If
			Next
			'The scroll bar when not all the items are seen
			If AIMenuVisible < Count Then
				Dim As Single TrackH = H - Top - AIMenuPad
				Dim As Single ThumbH = Max(16 * S, TrackH * AIMenuVisible / Count)
				Dim As Single ThumbY = Top + (TrackH - ThumbH) * AIMenuTop / (Count - AIMenuVisible)
				Path = AIImageRoundPath(W - 5 * S, ThumbY, 3 * S, ThumbH, 1.5 * S)
				If Path <> 0 Then
					GdipCreateSolidFill(AIImageARGB(AIImageBlend(ClrText, ClrBack, 30)), Cast(GpSolidFill Ptr Ptr, @Brush))
					GdipFillPath(G, Brush, Path)
					GdipDeleteBrush(Brush)
					GdipDeletePath(Path)
				End If
			End If
			GdipDeleteGraphics(G)
		End If
		Dim As HGDIOBJ OldFont = SelectObject(MemDC, AIMenuFont)
		SetBkMode(MemDC, TRANSPARENT)
		If AIMenuHeader <> "" Then
			Dim As RECT rh = Type(AIMenuPad + 12 * S, AIMenuPad, W - AIMenuPad, AIMenuPad + AIMenuHeaderH)
			Dim As WString * 1024 Header = AIMenuHeader
			SelectObject(MemDC, AIMenuFontSmall)
			SetTextColor(MemDC, AIImageBlend(ClrText, ClrBack, 55))
			If AIMenuHeaderH > CInt(28 * S) Then
				rh.right -= 12 * S
				rh.top += 7 * S
				DrawTextW(MemDC, @Header, -1, @rh, DT_WORDBREAK Or DT_NOPREFIX)
			Else
				DrawTextW(MemDC, @Header, -1, @rh, DT_SINGLELINE Or DT_VCENTER Or DT_END_ELLIPSIS Or DT_NOPREFIX)
			End If
		End If
		'The titles (the part after the middle dot grey: the provider of the model), the notes grey under them
		For i As Integer = AIMenuTop To Min(AIMenuTop + AIMenuVisible, Count) - 1
			Dim As Integer y = Top + (i - AIMenuTop) * AIMenuItemH
			Dim As WString * 512 Item = AIMenuTitles(i)
			Dim As Integer DotPos = InStrRev(Item, WChr(&HB7))
			Dim As Boolean HasNote = AIMenuNotes(i) <> ""
			Dim As RECT rc = Type(AIMenuPad + 12 * S, y + IIf(HasNote, 6 * S, 0), W - AIMenuPad - 34 * S, y + IIf(HasNote, 26 * S, AIMenuItemH))
			Dim As WString * 512 Name_ = IIf(DotPos > 0, RTrim(Left(Item, DotPos - 1)), Item)
			SelectObject(MemDC, AIMenuFont)
			SetTextColor(MemDC, ClrText)
			DrawTextW(MemDC, @Name_, -1, @rc, DT_SINGLELINE Or DT_VCENTER Or DT_END_ELLIPSIS Or DT_NOPREFIX)
			If DotPos > 0 Then
				Dim As RECT rm = rc
				DrawTextW(MemDC, @Name_, -1, @rm, DT_SINGLELINE Or DT_VCENTER Or DT_NOPREFIX Or DT_CALCRECT)
				rm.left = rm.right + 8 * S
				rm.right = rc.right
				rm.top = rc.top
				rm.bottom = rc.bottom
				Dim As WString * 512 Provider = LTrim(Mid(Item, DotPos + 1))
				SetTextColor(MemDC, AIImageBlend(ClrText, ClrBack, 55))
				If rm.left < rm.right Then DrawTextW(MemDC, @Provider, -1, @rm, DT_SINGLELINE Or DT_VCENTER Or DT_END_ELLIPSIS Or DT_NOPREFIX)
			End If
			If i <> AIMenuChecked AndAlso i <= UBound(AIMenuKeys) AndAlso AIMenuKeys(i) <> "" Then
				Dim As RECT rk = Type(W - AIMenuPad - 30 * S, rc.top, W - AIMenuPad - 10 * S, rc.bottom)
				Dim As WString * 8 Key_ = AIMenuKeys(i)
				SetTextColor(MemDC, AIImageBlend(ClrText, ClrBack, 55))
				DrawTextW(MemDC, @Key_, -1, @rk, DT_SINGLELINE Or DT_VCENTER Or DT_CENTER Or DT_NOPREFIX)
			End If
			If AIMenuIsSub(i) Then
				'The grey text on the right and the arrow of the menu of the item
				Dim As RECT rs = Type(rc.left, rc.top, W - AIMenuPad - 28 * S, rc.bottom)
				Dim As WString * 256 SubText = Mid(AIMenuSubs(i), 2)
				SetTextColor(MemDC, AIImageBlend(ClrText, ClrBack, 55))
				DrawTextW(MemDC, @SubText, -1, @rs, DT_SINGLELINE Or DT_VCENTER Or DT_RIGHT Or DT_NOPREFIX)
				Dim As RECT ra = Type(W - AIMenuPad - 24 * S, rc.top, W - AIMenuPad - 8 * S, rc.bottom)
				Dim As WString * 2 Arrow = WChr(&H203A)
				SetTextColor(MemDC, ClrText)
				DrawTextW(MemDC, @Arrow, -1, @ra, DT_SINGLELINE Or DT_VCENTER Or DT_CENTER Or DT_NOPREFIX)
			End If
			If HasNote Then
				Dim As RECT rn = Type(rc.left, y + 26 * S, W - AIMenuPad - 12 * S, y + AIMenuItemH - 6 * S)
				Dim As WString * 512 Note = AIMenuNotes(i)
				SelectObject(MemDC, AIMenuFontSmall)
				SetTextColor(MemDC, AIImageBlend(ClrText, ClrBack, 55))
				DrawTextW(MemDC, @Note, -1, @rn, DT_SINGLELINE Or DT_VCENTER Or DT_END_ELLIPSIS Or DT_NOPREFIX)
			End If
		Next
		SelectObject(MemDC, OldFont)
		BitBlt(DC, 0, 0, W, H, MemDC, 0, 0, SRCCOPY)
		SelectObject(MemDC, OldBmp)
		DeleteObject(MemBmp)
		DeleteDC(MemDC)
		EndPaint(hWnd, @ps)
	End Sub

	'The panel of the circle (like the usage of Claude): the rows are the titles of the groups (AIPanelValues = -1),
	'the texts (-2) and the rows with a bar (0..1): a title on the left, a grey text on the right, the bar under them
	Dim Shared As Boolean AIMenuPanel
#endif
	'The rows of the usage are made on all systems (GTK shows them in a menu)
	Dim Shared As UString AIPanelTitles(Any), AIPanelRights(Any)
	Dim Shared As Double AIPanelValues(Any)

	Sub AIPanelAdd(ByRef Title As WString, ByRef Right_ As WString, Value As Double)
		Dim As Integer n = UBound(AIPanelTitles) + 1
		ReDim Preserve AIPanelTitles(n)
		ReDim Preserve AIPanelRights(n)
		ReDim Preserve AIPanelValues(n)
		AIPanelTitles(n) = Title
		AIPanelRights(n) = Right_
		AIPanelValues(n) = Value
	End Sub

	Function AIPanelRowHeight(i As Integer, S As Single) As Integer
		Return CInt(IIf(AIPanelValues(i) = -1, 30, IIf(AIPanelValues(i) = -2, 28, 46)) * S)
	End Function

	'The time of the reset in the local time: today the hour, else the day of the week and the hour
	Function AIResetText(ResetAt As LongInt) As UString
		Dim As time_t t = ResetAt, NowT = time_(NULL)
		If ResetAt <= NowT Then Return ML("Reset")
		Dim As tm Ptr p = localtime(@NowT)
		If p = 0 Then Return ""
		Dim As Integer Today = p->tm_yday, ThisYear = p->tm_year
		p = localtime(@t)
		If p = 0 Then Return ""
		Dim As String HM = p->tm_hour & ":" & Right("0" & p->tm_min, 2)
		If p->tm_yday = Today AndAlso p->tm_year = ThisYear Then Return ML("Resets at") & " " & HM
		Dim As UString DayName
		Select Case p->tm_wday
		Case 0: DayName = ML("Sun")
		Case 1: DayName = ML("Mon")
		Case 2: DayName = ML("Tue")
		Case 3: DayName = ML("Wed")
		Case 4: DayName = ML("Thu")
		Case 5: DayName = ML("Fri")
		Case Else: DayName = ML("Sat")
		End Select
		Return ML("Resets") & ": " & DayName & " " & HM
	End Function

	Function AIPercent(Value As Double) As String
		Return CInt(Min(1.0, Max(0.0, Value)) * 100) & " %"
	End Function

	Sub AIPanelSetRows()
		Erase AIPanelTitles, AIPanelRights, AIPanelValues
		Dim As LongInt Size = AIContextWindowSize()
		AIPanelAdd ML("Context window"), "", -1
		If AIContextUsed > 0 Then
			AIPanelAdd AIThousands(AIContextUsed) & " / " & AIThousands(Size) & " " & ML("tokens"), AIPercent(AIContextUsed / Size), AIContextUsed / Size
		Else
			AIPanelAdd ML("No data yet: it is shown after the answer"), "", -2
		End If
		If IsClaudeCodeAgent() Then
			AIPanelAdd ML("Plan usage limits"), "Claude Code", -1
			If AILimitHoursUsed < 0 AndAlso AILimitWeekUsed < 0 Then
				AIPanelAdd ML("No data yet: it is shown after the answer"), "", -2
			End If
			Dim As LongInt NowT = time_(NULL)
			If AILimitHoursUsed >= 0 Then
				Dim As Double Used = IIf(AILimitHoursReset > 0 AndAlso AILimitHoursReset <= NowT, 0, AILimitHoursUsed)
				AIPanelAdd ML("5-hour limit"), AIResetText(AILimitHoursReset) & "    " & AIPercent(Used), Used
			End If
			If AILimitWeekUsed >= 0 Then
				Dim As Double Used = IIf(AILimitWeekReset > 0 AndAlso AILimitWeekReset <= NowT, 0, AILimitWeekUsed)
				AIPanelAdd ML("Weekly") & " " & WChr(&HB7) & " " & ML("all models"), AIResetText(AILimitWeekReset) & "    " & AIPercent(Used), Used
			End If
		End If
	End Sub
#if defined(__USE_GTK__) AndAlso Not defined(__USE_GTK2__)
	'The panel of the circle as in Windows (AIPanelPaint): a popover above the circle, the titles of the groups and the
	'texts grey and small, the rows with a title, a grey text on the right and a bar under them
	Sub AIGtkAddClass(w As GtkWidget Ptr, ByRef ClassName As String)
		#ifdef __USE_GTK4__
			gtk_widget_add_css_class(w, StrPtr(ClassName))
		#else
			gtk_style_context_add_class(gtk_widget_get_style_context(w), StrPtr(ClassName))
		#endif
	End Sub

	Sub AIGtkBoxAdd(Box As GtkWidget Ptr, Child As GtkWidget Ptr, Expand As Boolean = False)
		#ifdef __USE_GTK4__
			If Expand Then gtk_widget_set_hexpand(Child, True)
			gtk_box_append(GTK_BOX(Box), Child)
		#else
			gtk_box_pack_start(GTK_BOX(Box), Child, Expand, Expand, 0)
		#endif
	End Sub

	Sub AIPanelInstallCss()
		Static As Boolean Done
		If Done Then Exit Sub
		Done = True
		Dim As GtkCssProvider Ptr Provider = gtk_css_provider_new()
		Dim As String Css = "progressbar.aibar trough, progressbar.aibar progress { min-height: 4px; border: none; border-radius: 2px; box-shadow: none; }" & _
			"progressbar.aibar trough { background-color: alpha(currentColor, 0.18); background-image: none; }" & _
			"progressbar.aibar progress { background-color: #598FEC; background-image: none; }" & _
			"progressbar.aiwarn progress { background-color: #E6963C; }"
		#ifdef __USE_GTK4__
			gtk_css_provider_load_from_data(Provider, StrPtr(Css), -1)
			gtk_style_context_add_provider_for_display(gdk_display_get_default(), GTK_STYLE_PROVIDER(Provider), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION)
		#else
			gtk_css_provider_load_from_data(Provider, StrPtr(Css), -1, NULL)
			gtk_style_context_add_provider_for_screen(gdk_screen_get_default(), GTK_STYLE_PROVIDER(Provider), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION)
		#endif
		g_object_unref(Provider)
	End Sub

	'The popover is freed after it is closed
	Function AIPanelPopoverFree(user_data As gpointer) As gboolean
		Dim As GtkWidget Ptr w = user_data
		#ifdef __USE_GTK4__
			gtk_widget_unparent(w)
		#else
			gtk_widget_destroy(w)
		#endif
		Return False
	End Function

	Sub AIPanelPopoverClosed(popover As GtkPopover Ptr, user_data As gpointer)
		g_idle_add(Cast(GSourceFunc, @AIPanelPopoverFree), popover)
	End Sub

	Function AIPanelLabel(ByRef Markup As String, XAlign As Single) As GtkWidget Ptr
		Dim As GtkWidget Ptr Lbl = gtk_label_new("")
		gtk_label_set_markup(GTK_LABEL(Lbl), Markup)
		gtk_label_set_xalign(GTK_LABEL(Lbl), XAlign)
		gtk_label_set_ellipsize(GTK_LABEL(Lbl), PANGO_ELLIPSIZE_END)
		Return Lbl
	End Function

	'Above the place x1..x2 of Ctrl (the circle), its right side at x2
	Sub AIPanelPopup(ByRef Ctrl As Control, x1 As Integer, x2 As Integer)
		If Ctrl.Handle = 0 Then Exit Sub
		AIPanelSetRows
		AIPanelInstallCss
		Dim As GtkWidget Ptr Box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0)
		gtk_widget_set_size_request(Box, 380, -1)
		gtk_widget_set_margin_start(Box, 8)
		gtk_widget_set_margin_end(Box, 8)
		gtk_widget_set_margin_top(Box, 4)
		gtk_widget_set_margin_bottom(Box, 6)
		For i As Integer = 0 To UBound(AIPanelTitles)
			Dim As Double Value = AIPanelValues(i)
			Dim As GtkWidget Ptr Row = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12)
			Dim As String Title = AIGtkMarkupEscape(AIPanelTitles(i))
			If Value = -1 Then
				Title = "<span size=""smaller"" alpha=""60%"">" & Title & "</span>"
				gtk_widget_set_margin_top(Row, IIf(i = 0, 4, 12))
				gtk_widget_set_margin_bottom(Row, 4)
			ElseIf Value = -2 Then
				Title = "<span size=""smaller"" alpha=""75%"">" & Title & "</span>"
				gtk_widget_set_margin_top(Row, 4)
				gtk_widget_set_margin_bottom(Row, 4)
			Else
				gtk_widget_set_margin_top(Row, 6)
			End If
			AIGtkBoxAdd Row, AIPanelLabel(Title, 0.0), True
			If AIPanelRights(i) <> "" Then
				AIGtkBoxAdd Row, AIPanelLabel("<span size=""smaller"" alpha=""60%"">" & AIGtkMarkupEscape(AIPanelRights(i)) & "</span>", 1.0)
			End If
			AIGtkBoxAdd Box, Row
			If Value >= 0 Then
				Dim As GtkWidget Ptr Bar = gtk_progress_bar_new()
				gtk_progress_bar_set_fraction(GTK_PROGRESS_BAR(Bar), Min(1.0, Value))
				AIGtkAddClass Bar, "aibar"
				If Value >= 0.75 Then AIGtkAddClass Bar, "aiwarn"
				gtk_widget_set_margin_top(Bar, 8)
				gtk_widget_set_margin_bottom(Bar, 6)
				AIGtkBoxAdd Box, Bar
			End If
		Next
		Dim As GdkRectangle r = AIGtkAnchorRect(Ctrl, x1, x2, 0, -1, False)
		Dim As GtkWidget Ptr Popover
		#ifdef __USE_GTK4__
			Popover = gtk_popover_new()
			gtk_widget_set_parent(Popover, Ctrl.Handle)
			gtk_popover_set_child(GTK_POPOVER(Popover), Box)
			gtk_popover_set_has_arrow(GTK_POPOVER(Popover), False)
			gtk_widget_set_halign(Popover, GTK_ALIGN_END)
		#else
			Popover = gtk_popover_new(Ctrl.Handle)
			gtk_container_add(GTK_CONTAINER(Popover), Box)
			gtk_widget_show_all(Box)
		#endif
		AIGtkAddClass Popover, "aipanel"
		gtk_popover_set_pointing_to(GTK_POPOVER(Popover), @r)
		gtk_popover_set_position(GTK_POPOVER(Popover), GTK_POS_TOP)
		g_signal_connect(Popover, "closed", G_CALLBACK(@AIPanelPopoverClosed), NULL)
		gtk_popover_popup(GTK_POPOVER(Popover))
	End Sub
#elseif Not defined(__USE_WINAPI__)
	'Cocoa, UIKit, Android, Web, GTK 2 (no popovers and CSS): the rows of the panel as the items of the menu of the
	'platform (not chosen)
	Sub AIPanelPopup(ByRef Ctrl As Control, x1 As Integer, x2 As Integer)
		AIPanelSetRows
		AIGtkMenuClear
		For i As Integer = 0 To UBound(AIPanelTitles)
			If AIPanelValues(i) = -1 AndAlso i > 0 Then mnuAIModels.Add("-")
			Dim As UString Text = AIPanelTitles(i)
			If AIPanelRights(i) <> "" Then Text &= "    " & AIPanelRights(i)
			mnuAIModels.Add(Replace(Text, "&", ""), "", "", 0, False, -1, False)
		Next
		AIMenuPopup Ctrl, x1, x2
	End Sub
#endif
#ifdef __USE_WINAPI__

	Sub AIPanelPaint(ByVal hWnd As HWND)
		Dim As PAINTSTRUCT ps
		Dim As HDC DC = BeginPaint(hWnd, @ps)
		Dim As Integer W = AIMenuWidth, H = AIMenuHeight
		Dim As HDC MemDC = CreateCompatibleDC(DC)
		Dim As HBITMAP MemBmp = CreateCompatibleBitmap(DC, W, H)
		Dim As HGDIOBJ OldBmp = SelectObject(MemDC, MemBmp)
		Dim As Integer ClrBack, ClrText
		AIImageColors pnlAIStatus, ClrBack, ClrText
		Dim As Integer ClrGrey = AIImageBlend(ClrText, ClrBack, 55)
		Dim As Single S = pnlAIStatus.ScaleX(1)
		Dim As Integer Pad = CInt(16 * S)
		Dim As GpGraphics Ptr G
		If GdipCreateFromHDC(MemDC, @G) = 0 AndAlso G <> 0 Then
			GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
			GdipSetPixelOffsetMode(G, PixelOffsetModeHighQuality)
			GdipGraphicsClear(G, AIImageARGB(AIImageBlend(ClrText, ClrBack, 5)))
			Dim As GpPen Ptr Pen
			Dim As GpBrush Ptr Brush
			Dim As GpPath Ptr Path = AIImageRoundPath(0.5, 0.5, W - 1, H - 1, 8 * S)
			If Path <> 0 Then
				GdipCreatePen1(AIImageARGB(AIInputBorderColor()), 1, UnitPixel, @Pen)
				GdipDrawPath(G, Pen, Path)
				GdipDeletePen(Pen)
				GdipDeletePath(Path)
			End If
			'The bars: the track and the used part
			Dim As Integer y = AIMenuPad
			For i As Integer = 0 To UBound(AIPanelTitles)
				If AIPanelValues(i) >= 0 Then
					Dim As Single BarY = y + 32 * S, BarW = W - 2 * Pad, BarH = 4 * S
					Path = AIImageRoundPath(Pad, BarY, BarW, BarH, BarH / 2)
					If Path <> 0 Then
						GdipCreateSolidFill(AIImageARGB(AIImageBlend(ClrText, ClrBack, 18)), Cast(GpSolidFill Ptr Ptr, @Brush))
						GdipFillPath(G, Brush, Path)
						GdipDeleteBrush(Brush)
						GdipDeletePath(Path)
					End If
					Dim As Double Value = Min(1.0, AIPanelValues(i))
					If Value > 0 Then
						Path = AIImageRoundPath(Pad, BarY, Max(BarH, CSng(BarW * Value)), BarH, BarH / 2)
						If Path <> 0 Then
							GdipCreateSolidFill(AIImageARGB(IIf(Value >= 0.75, AIAccentWarnColor, AIAccentColor)), Cast(GpSolidFill Ptr Ptr, @Brush))
							GdipFillPath(G, Brush, Path)
							GdipDeleteBrush(Brush)
							GdipDeletePath(Path)
						End If
					End If
				End If
				y += AIPanelRowHeight(i, S)
			Next
			GdipDeleteGraphics(G)
		End If
		SetBkMode(MemDC, TRANSPARENT)
		Dim As HGDIOBJ OldFont = SelectObject(MemDC, AIMenuFont)
		Dim As Integer y = AIMenuPad
		For i As Integer = 0 To UBound(AIPanelTitles)
			Dim As Integer RowH = AIPanelRowHeight(i, S)
			Dim As WString * 512 Title = AIPanelTitles(i), Right_ = AIPanelRights(i)
			Dim As RECT rc = Type(Pad, y, W - Pad, y + IIf(AIPanelValues(i) >= 0, CInt(28 * S), RowH))
			Dim As RECT rr = rc
			If Right_ <> "" Then
				SelectObject(MemDC, AIMenuFontSmall)
				SetTextColor(MemDC, ClrGrey)
				DrawTextW(MemDC, @Right_, -1, @rr, DT_SINGLELINE Or DT_VCENTER Or DT_RIGHT Or DT_NOPREFIX)
				Dim As RECT rw = rr
				DrawTextW(MemDC, @Right_, -1, @rw, DT_SINGLELINE Or DT_NOPREFIX Or DT_CALCRECT)
				rc.right -= (rw.right - rw.left) + CInt(12 * S)
			End If
			If AIPanelValues(i) = -1 Then
				SelectObject(MemDC, AIMenuFontSmall)
				SetTextColor(MemDC, ClrGrey)
			ElseIf AIPanelValues(i) = -2 Then
				SelectObject(MemDC, AIMenuFontSmall)
				SetTextColor(MemDC, AIImageBlend(ClrText, ClrBack, 75))
			Else
				SelectObject(MemDC, AIMenuFont)
				SetTextColor(MemDC, ClrText)
			End If
			DrawTextW(MemDC, @Title, -1, @rc, DT_SINGLELINE Or DT_VCENTER Or DT_END_ELLIPSIS Or DT_NOPREFIX)
			y += RowH
		Next
		SelectObject(MemDC, OldFont)
		BitBlt(DC, 0, 0, W, H, MemDC, 0, 0, SRCCOPY)
		SelectObject(MemDC, OldBmp)
		DeleteObject(MemBmp)
		DeleteDC(MemDC)
		EndPaint(hWnd, @ps)
	End Sub

	Function AIMenuWndProc(ByVal hWnd As HWND, ByVal uMsg As UINT, ByVal wParam As WPARAM, ByVal lParam As LPARAM) As LRESULT
		Select Case uMsg
		Case WM_PAINT
			If hWnd = AIMenuSnapWnd AndAlso AIMenuSnapBmp <> 0 Then
				Dim As PAINTSTRUCT ps
				Dim As HDC DC = BeginPaint(hWnd, @ps)
				Dim As HDC MemDC = CreateCompatibleDC(DC)
				Dim As HGDIOBJ OldBmp = SelectObject(MemDC, AIMenuSnapBmp)
				BitBlt(DC, 0, 0, AIMenuSnapW, AIMenuSnapH, MemDC, 0, 0, SRCCOPY)
				SelectObject(MemDC, OldBmp)
				DeleteDC(MemDC)
				EndPaint(hWnd, @ps)
			ElseIf AIMenuPanel Then
				AIPanelPaint hWnd
			Else
				AIMenuPaint hWnd
			End If
			Return 0
		Case WM_ERASEBKGND
			Return 1
		Case WM_MOUSEACTIVATE
			Return MA_NOACTIVATE
		End Select
		Return DefWindowProc(hWnd, uMsg, wParam, lParam)
	End Function

	'The item of the menu under the point of the screen (-1: none)
	Function AIMenuItemAt(ByVal pt As ..POINT) As Integer
		Dim As RECT rc
		GetWindowRect(AIMenuWnd, @rc)
		If PtInRect(@rc, pt) = 0 Then Return -1
		Dim As Integer y = pt.y - rc.top - AIMenuPad - AIMenuHeaderH
		If y < 0 OrElse pt.x - rc.left < AIMenuPad OrElse pt.x - rc.left >= AIMenuWidth - AIMenuPad Then Return -1
		Dim As Integer Index = AIMenuTop + y \ AIMenuItemH
		If y \ AIMenuItemH >= AIMenuVisible OrElse Index >= AIMenuCount() Then Return -1
		Return Index
	End Function

	Sub AIMenuScrollTo(Index As Integer)
		If Index < AIMenuTop Then AIMenuTop = Index
		If Index >= AIMenuTop + AIMenuVisible Then AIMenuTop = Index - AIMenuVisible + 1
		AIMenuTop = Max(0, Min(AIMenuTop, AIMenuCount() - AIMenuVisible))
	End Sub

	Function AIMenuMakeFont(Height As Integer) As HFONT
		Dim As LOGFONTW lf
		GetObject(GetStockObject(DEFAULT_GUI_FONT), SizeOf(lf), @lf)
		lf.lfHeight = -Height
		lf.lfWeight = FW_NORMAL
		lf.lfFaceName = "Segoe UI"
		Return CreateFontIndirectW(@lf)
	End Function

	'Shows the menu (AIMenuTitles ...) above Pill (the place of the clicked text on the screen): the chosen item or -1
	'Side: the menu is next to Pill (the menu of an item of a menu), else above (under) it
	Function AIMenuShow(ByRef Pill As RECT, AlignLeft As Boolean = False, Side As Boolean = False) As Integer
		AIMenuSubOpened = False
		AIMenuBack = False
		Dim As Integer Count = IIf(AIMenuPanel, 0, AIMenuCount())
		If (Count = 0 AndAlso Not AIMenuPanel) OrElse AIMenuWnd <> 0 Then Return -1
		Static As Boolean Registered
		Dim As WString * 32 ClassName = "VFBE.AIMenu"
		If Not Registered Then
			Dim As WNDCLASSEXW wc
			wc.cbSize = SizeOf(wc)
			wc.style = CS_DROPSHADOW
			wc.lpfnWndProc = @AIMenuWndProc
			wc.hInstance = GetModuleHandle(NULL)
			wc.hCursor = LoadCursor(NULL, IDC_ARROW)
			wc.lpszClassName = @ClassName
			RegisterClassExW(@wc)
			Registered = True
		End If
		Dim As Single S = pnlAIStatus.ScaleX(1)
		Dim As Boolean HasNotes
		For i As Integer = 0 To Count - 1
			If AIMenuNotes(i) <> "" Then HasNotes = True
		Next
		AIMenuItemH = CInt(IIf(HasNotes, 52, 32) * S)
		AIMenuPad = CInt(6 * S)
		AIMenuHeaderH = IIf(AIMenuHeader <> "", CInt(28 * S), 0)
		AIMenuFont = AIMenuMakeFont(CInt(14 * S))
		AIMenuFontSmall = AIMenuMakeFont(CInt(12.5 * S))
		'The width of the longest title and note
		Dim As HDC DC = GetDC(NULL)
		Dim As HGDIOBJ OldFont = SelectObject(DC, AIMenuFont)
		Dim As Integer MaxW
		Dim As ..SIZE sz
		For i As Integer = 0 To Count - 1
			Dim As WString * 512 Item = AIMenuTitles(i)
			If AIMenuIsSub(i) Then Item &= "     " & Mid(AIMenuSubs(i), 2)
			GetTextExtentPoint32W(DC, @Item, Len(Item), @sz)
			MaxW = Max(MaxW, sz.cx + CInt(IIf(AIMenuIsSub(i), 24, 8) * S))
		Next
		SelectObject(DC, AIMenuFontSmall)
		For i As Integer = 0 To Count - 1
			Dim As WString * 512 Note = AIMenuNotes(i)
			GetTextExtentPoint32W(DC, @Note, Len(Note), @sz)
			MaxW = Max(MaxW, sz.cx - CInt(20 * S))
		Next
		SelectObject(DC, OldFont)
		ReleaseDC(NULL, DC)
		AIMenuWidth = Min(CInt(520 * S), Max(CInt(240 * S), MaxW + CInt(70 * S)))
		If AIMenuHeader <> "" AndAlso Not AIMenuPanel Then
			'The height of the header (its lines in the width of the menu)
			Dim As HDC HDC_ = GetDC(NULL)
			Dim As HFONT OldF = SelectObject(HDC_, AIMenuFontSmall)
			Dim As WString * 1024 Header = AIMenuHeader
			Dim As RECT rh = Type(0, 0, AIMenuWidth - 2 * AIMenuPad - CInt(24 * S), 0)
			DrawTextW(HDC_, @Header, -1, @rh, DT_WORDBREAK Or DT_CALCRECT Or DT_NOPREFIX)
			SelectObject(HDC_, OldF)
			ReleaseDC(NULL, HDC_)
			AIMenuHeaderH = Max(CInt(28 * S), rh.bottom + CInt(14 * S))
		End If
		Dim As MONITORINFO mi
		mi.cbSize = SizeOf(mi)
		GetMonitorInfo(MonitorFromRect(@Pill, MONITOR_DEFAULTTONEAREST), @mi)
		If AIMenuPanel Then
			AIMenuWidth = CInt(380 * S)
			AIMenuPad = CInt(8 * S)
			AIMenuHeight = 2 * AIMenuPad
			For i As Integer = 0 To UBound(AIPanelTitles)
				AIMenuHeight += AIPanelRowHeight(i, S)
			Next
			AIMenuVisible = 0
		Else
			Dim As Integer Room = Max(Pill.top - mi.rcWork.top, mi.rcWork.bottom - Pill.bottom) - CInt(16 * S) - 2 * AIMenuPad - AIMenuHeaderH
			AIMenuVisible = Max(1, Min(Count, Min(14, Room \ AIMenuItemH)))
			AIMenuHeight = AIMenuVisible * AIMenuItemH + 2 * AIMenuPad + AIMenuHeaderH
		End If
		Dim As Integer x = Max(mi.rcWork.left, Min(IIf(AlignLeft, Pill.left, Pill.right - AIMenuWidth), mi.rcWork.right - AIMenuWidth))
		Dim As Integer y = Pill.top - CInt(6 * S) - AIMenuHeight
		If y < mi.rcWork.top Then y = Pill.bottom + CInt(6 * S)
		If Side Then
			'On the right of the item (on the left when there is no room), its first item at the height of the item
			x = Pill.right + CInt(2 * S)
			If x + AIMenuWidth > mi.rcWork.right Then x = Max(mi.rcWork.left, Pill.left - AIMenuWidth - CInt(2 * S))
			y = Max(mi.rcWork.top, Min(Pill.top - AIMenuPad - AIMenuHeaderH, mi.rcWork.bottom - AIMenuHeight))
		End If
		AIMenuHover = IIf(AIMenuPanel, -1, AIMenuChecked)
		'Back from the menu of an item: the item under the mouse
		If AIMenuBackHover >= 0 AndAlso Not Side Then AIMenuHover = AIMenuBackHover
		AIMenuBackHover = -1
		AIMenuTop = 0
		If AIMenuHover >= 0 Then AIMenuScrollTo AIMenuHover
		If CInt(Not Side) AndAlso AIMenuSnapWnd <> 0 Then
			'Back from the menu of an item: the window of the menu which stayed works again (it is not drawn anew)
			AIMenuWnd = AIMenuSnapWnd
			AIMenuSnapWnd = 0
			If AIMenuSnapBmp <> 0 Then DeleteObject AIMenuSnapBmp: AIMenuSnapBmp = 0
			If AIMenuSnapW <> AIMenuWidth OrElse AIMenuSnapH <> AIMenuHeight Then SetWindowPos(AIMenuWnd, NULL, x, y, AIMenuWidth, AIMenuHeight, SWP_NOZORDER Or SWP_NOACTIVATE)
			InvalidateRect(AIMenuWnd, NULL, False)
			If AIMenuIsSub(AIMenuHover) Then SetTimer(AIMenuWnd, 7, 400, NULL)
		Else
			If Not Side Then AIMenuSnapDestroy
			AIMenuWnd = CreateWindowExW(WS_EX_TOOLWINDOW Or WS_EX_TOPMOST, @ClassName, NULL, WS_POPUP, x, y, AIMenuWidth, AIMenuHeight, frmMain.Handle, NULL, GetModuleHandle(NULL), NULL)
			If AIMenuWnd = 0 Then
				DeleteObject AIMenuFont: AIMenuFont = 0
				DeleteObject AIMenuFontSmall: AIMenuFontSmall = 0
				Return -1
			End If
			'Windows 11: round corners and the shadow of DWM; else the region of the window
			Dim As Boolean Rounded
			Dim As HMODULE Dwm = LoadLibrary("dwmapi.dll")
			If Dwm <> 0 Then
				Dim As Function(ByVal As HWND, ByVal As DWORD, ByVal As LPCVOID, ByVal As DWORD) As HRESULT SetAttr = Cast(Any Ptr, GetProcAddress(Dwm, "DwmSetWindowAttribute"))
				Dim As Long Pref = 2 'DWMWCP_ROUND
				If SetAttr <> 0 AndAlso SetAttr(AIMenuWnd, 33, @Pref, SizeOf(Pref)) = 0 Then Rounded = True
				FreeLibrary Dwm
			End If
			If Not Rounded Then SetWindowRgn(AIMenuWnd, CreateRoundRectRgn(0, 0, AIMenuWidth + 1, AIMenuHeight + 1, CInt(16 * S), CInt(16 * S)), False)
			ShowWindow(AIMenuWnd, SW_SHOWNOACTIVATE)
		End If
		UpdateWindow(AIMenuWnd)
		SetCapture(AIMenuWnd)
		Dim As Integer Chosen = -1
		Dim As tagMSG AIMenuMsg
		Dim As Boolean Done
		Do While Not Done
			If GetMessage(@AIMenuMsg, NULL, 0, 0) <= 0 Then PostQuitMessage(0): Exit Do
			If GetCapture() <> AIMenuWnd Then Exit Do
			Select Case AIMenuMsg.message
			Case WM_MOUSEMOVE
				If AIMenuPanel Then Continue Do
				Dim As Integer Index = AIMenuItemAt(AIMenuMsg.pt)
				If Side AndAlso Index < 0 Then
					Dim As Integer SnapIndex = AIMenuSnapItemAt(AIMenuMsg.pt)
					If SnapIndex >= 0 AndAlso SnapIndex <> AIMenuSnapSub Then AIMenuBack = True: AIMenuBackHover = SnapIndex: Done = True: Continue Do
				End If
				If Index <> AIMenuHover AndAlso (Index >= 0 OrElse AIMenuHover >= 0) Then
					AIMenuHover = Index: InvalidateRect(AIMenuWnd, NULL, False)
					'The menu of the item opens when the mouse stays on it
					If AIMenuIsSub(Index) Then SetTimer(AIMenuWnd, 7, 400, NULL) Else KillTimer(AIMenuWnd, 7)
				End If
			Case WM_TIMER
				If AIMenuMsg.hwnd = AIMenuWnd AndAlso AIMenuMsg.wParam = 7 Then
					KillTimer(AIMenuWnd, 7)
					If AIMenuIsSub(AIMenuHover) Then Chosen = AIMenuHover: AIMenuSubOpened = True: Done = True
				Else
					DispatchMessage(@AIMenuMsg)
				End If
			Case WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN, WM_NCLBUTTONDOWN, WM_NCRBUTTONDOWN
				Dim As RECT rc
				GetWindowRect(AIMenuWnd, @rc)
				If PtInRect(@rc, AIMenuMsg.pt) = 0 Then
					'A click on the menu which stays: on its item of this menu nothing, on another item back to it
					Dim As Integer SnapIndex = IIf(Side, AIMenuSnapItemAt(AIMenuMsg.pt), -1)
					If SnapIndex >= 0 Then
						If SnapIndex <> AIMenuSnapSub Then AIMenuBack = True: AIMenuBackHover = SnapIndex: Done = True
					Else
						Dim As RECT rs
						If Side AndAlso AIMenuSnapWnd <> 0 AndAlso GetWindowRect(AIMenuSnapWnd, @rs) <> 0 AndAlso PtInRect(@rs, AIMenuMsg.pt) <> 0 Then
						Else
							Done = True
						End If
					End If
				End If
			Case WM_LBUTTONUP
				If AIMenuPanel Then Continue Do
				Dim As Integer Index = AIMenuItemAt(AIMenuMsg.pt)
				If Index >= 0 Then Chosen = Index: AIMenuSubOpened = AIMenuIsSub(Index): Done = True
			Case WM_MOUSEWHEEL
				If AIMenuPanel Then Continue Do
				Dim As Integer OldTop = AIMenuTop
				AIMenuTop = Max(0, Min(AIMenuTop - Sgn(CShort(HiWord(AIMenuMsg.wParam))) * 3, Count - AIMenuVisible))
				If AIMenuTop <> OldTop Then AIMenuHover = AIMenuItemAt(AIMenuMsg.pt): InvalidateRect(AIMenuWnd, NULL, False)
			Case WM_KEYDOWN, WM_SYSKEYDOWN
				Select Case AIMenuMsg.wParam
				Case VK_ESCAPE, VK_MENU, VK_TAB: Done = True
				Case VK_RETURN, VK_SPACE
					If AIMenuHover >= 0 Then Chosen = AIMenuHover: AIMenuSubOpened = AIMenuIsSub(AIMenuHover)
					Done = True
				Case VK_RIGHT
					If AIMenuIsSub(AIMenuHover) Then Chosen = AIMenuHover: AIMenuSubOpened = True: Done = True
				Case VK_LEFT
					'Back to the menu of the item
					If Side Then AIMenuBack = True: AIMenuBackHover = AIMenuSnapSub: Done = True
				Case Asc("1") To Asc("9"), VK_NUMPAD1 To VK_NUMPAD9
					'The key of an item
					Dim As String Key_ = Chr(IIf(AIMenuMsg.wParam >= VK_NUMPAD1, AIMenuMsg.wParam - VK_NUMPAD1 + Asc("1"), AIMenuMsg.wParam))
					For i As Integer = 0 To Min(UBound(AIMenuKeys), Count - 1)
						If AIMenuKeys(i) = Key_ Then Chosen = i: AIMenuSubOpened = False: Done = True: Exit For
					Next
				Case VK_UP, VK_DOWN, VK_HOME, VK_END, VK_PRIOR, VK_NEXT
					If AIMenuPanel Then Continue Do
					Dim As Integer Index = AIMenuHover
					Select Case AIMenuMsg.wParam
					Case VK_UP: Index = IIf(Index <= 0, Count - 1, Index - 1)
					Case VK_DOWN: Index = IIf(Index >= Count - 1, 0, Index + 1)
					Case VK_HOME: Index = 0
					Case VK_END: Index = Count - 1
					Case VK_PRIOR: Index = Max(0, Index - AIMenuVisible)
					Case VK_NEXT: Index = Min(Count - 1, Index + AIMenuVisible)
					End Select
					AIMenuHover = Index
					AIMenuScrollTo Index
					InvalidateRect(AIMenuWnd, NULL, False)
				End Select
			Case WM_KEYUP, WM_SYSKEYUP, WM_CHAR, WM_SYSCHAR
			Case Else
				TranslateMessage(@AIMenuMsg)
				DispatchMessage(@AIMenuMsg)
			End Select
		Loop
		ReleaseCapture
		'The row of the item whose menu is opened (in the coordinates of the screen) for the next menu
		If AIMenuSubOpened AndAlso Chosen >= 0 Then
			Dim As RECT rw
			GetWindowRect(AIMenuWnd, @rw)
			Dim As Integer RowTop = rw.top + AIMenuPad + AIMenuHeaderH + (Chosen - AIMenuTop) * AIMenuItemH
			AIMenuSubRect.left = rw.left: AIMenuSubRect.top = RowTop
			AIMenuSubRect.right = rw.right: AIMenuSubRect.bottom = RowTop + AIMenuItemH
		End If
		KillTimer(AIMenuWnd, 7)
		If AIMenuSubOpened AndAlso CInt(Chosen >= 0) AndAlso CInt(Not Side) Then
			'The picture of the menu (the item of the opened menu is marked) in its window
			AIMenuHover = Chosen
			InvalidateRect(AIMenuWnd, NULL, False)
			UpdateWindow(AIMenuWnd)
			AIMenuSnapDestroy
			Dim As HDC WndDC = GetDC(AIMenuWnd)
			Dim As HDC MemDC = CreateCompatibleDC(WndDC)
			AIMenuSnapBmp = CreateCompatibleBitmap(WndDC, AIMenuWidth, AIMenuHeight)
			Dim As HGDIOBJ OldBmp = SelectObject(MemDC, AIMenuSnapBmp)
			BitBlt(MemDC, 0, 0, AIMenuWidth, AIMenuHeight, WndDC, 0, 0, SRCCOPY)
			SelectObject(MemDC, OldBmp)
			DeleteDC(MemDC)
			ReleaseDC(AIMenuWnd, WndDC)
			AIMenuSnapW = AIMenuWidth: AIMenuSnapH = AIMenuHeight
			AIMenuSnapOffset = AIMenuPad + AIMenuHeaderH: AIMenuSnapItemH = AIMenuItemH
			AIMenuSnapFirst = AIMenuTop: AIMenuSnapVisible = AIMenuVisible: AIMenuSnapSub = Chosen
			AIMenuSnapWnd = AIMenuWnd
		Else
			DestroyWindow AIMenuWnd
		End If
		Erase AIMenuSubs
		Erase AIMenuSepBefore
		Erase AIMenuKeys
		AIMenuWnd = 0
		DeleteObject AIMenuFont: AIMenuFont = 0
		DeleteObject AIMenuFontSmall: AIMenuFontSmall = 0
		Return Chosen
	End Function
#endif

'The accounts of Claude Code: every account has its folder of the settings (CLAUDE_CONFIG_DIR, its login is there),
'the first account is the folder of claude when the IDE was started. ini: AIAgents/ClaudeAccounts (the other folders,
'| between them), AIAgents/ClaudeAccount (the folder of the chosen account)
Dim Shared As UString AIAccountDirs(Any)
Dim Shared As Integer AIAccountIndex
Dim Shared As UString AIAccountDefaultDir, AIAccountName, AIAccountPlan
Dim Shared As Boolean AIAccountHover

Function AIAccountDir(Index As Integer) As UString
	If Index > 0 AndAlso Index <= UBound(AIAccountDirs) Then Return AIAccountDirs(Index)
	Return AIAccountDefaultDir
End Function

Function AIAccountConfigDir() As UString
	Return AIAccountDir(AIAccountIndex)
End Function

Sub AIAccountsSave()
	Dim As UString AccountList
	For i As Integer = 1 To UBound(AIAccountDirs)
		If AccountList <> "" Then AccountList &= "|"
		AccountList &= AIAccountDirs(i)
	Next
	iniSettings.WriteString("AIAgents", "ClaudeAccounts", AccountList)
	If AIAccountIndex > 0 Then
		iniSettings.WriteString("AIAgents", "ClaudeAccount", AIAccountDirs(AIAccountIndex))
	Else
		iniSettings.WriteString("AIAgents", "ClaudeAccount", "")
	End If
End Sub

'The string of Key after Start in a JSON file (the spaces after the colon are allowed), "" if it is not a string
Function AIJsonLooseString(ByRef Text As String, ByRef Key As String, Start As Integer) As UString
	Dim As Integer Pos1 = InStr(Start, Text, """" & Key & """")
	If Pos1 = 0 Then Return ""
	Pos1 += Len(Key) + 2
	Do While Pos1 <= Len(Text) AndAlso InStr(": " & Chr(9, 13, 10), Mid(Text, Pos1, 1)) > 0
		Pos1 += 1
	Loop
	If Mid(Text, Pos1, 1) <> """" Then Return ""
	Dim As Integer Pos2 = Pos1 + 1
	Do While Pos2 <= Len(Text)
		Dim As String Ch = Mid(Text, Pos2, 1)
		If Ch = "\" Then
			Pos2 += 2
		ElseIf Ch = """" Then
			Exit Do
		Else
			Pos2 += 1
		End If
	Loop
	Dim As String Value = Mid(Text, Pos1 + 1, Pos2 - Pos1 - 1)
	Dim As WString Ptr p = FromUtf8(StrPtr(Value))
	If p = 0 Then Return ""
	Dim As UString Result = *p
	_Deallocate(p)
	Return Result
End Function

'The name, the e-mail and the plan of an account from .claude.json of its folder (of the home folder for the first one)
Sub AIAccountInfo(Index As Integer, ByRef Name_ As UString, ByRef Email As UString, ByRef Plan As UString)
	Name_ = "": Email = "": Plan = ""
	Dim As UString Dir_ = AIAccountDir(Index), File_
	If Dir_ <> "" Then File_ = Dir_ & Slash & ".claude.json" Else File_ = Environ("USERPROFILE") & Slash & ".claude.json"
	Dim As String Text = AIReadFileBytes(File_)
	Dim As Integer Pos1 = InStr(Text, """oauthAccount""")
	If Pos1 > 0 Then
		Dim As Integer Pos2 = InStr(Pos1, Text, "{"), Pos3 = InStr(Pos1, Text, "null")
		If Pos2 = 0 OrElse (Pos3 > 0 AndAlso Pos3 < Pos2) Then Pos1 = 0
	End If
	If Pos1 = 0 Then
		Name_ = ML("Not signed in")
		Exit Sub
	End If
	Email = AIJsonLooseString(Text, "emailAddress", Pos1)
	Name_ = AIJsonLooseString(Text, "displayName", Pos1)
	If Name_ = "" Then Name_ = AIJsonLooseString(Text, "fullName", Pos1)
	If Name_ = "" Then Name_ = Left(Email, InStr(Email & "@", "@") - 1)
	Dim As UString OrgType = LCase(AIJsonLooseString(Text, "organizationType", Pos1))
	If Left(OrgType, 7) = "claude_" Then OrgType = Mid(OrgType, 8)
	If OrgType <> "" Then Plan = UCase(Left(OrgType, 1)) & Mid(OrgType, 2)
End Sub

'The e-mail of the account which was signed in the folder of the account (ini: ClaudeEmail[_<folder>]): claude auth login
'signs in to the account of claude.ai of the browser, the e-mail is the hint of the account for Sign in again
Declare Function AIAccountIniKey(ByRef Name_ As String, Index As Integer) As String
Function AIAccountSavedEmail(Index As Integer) As UString
	Return iniSettings.ReadString("AIAgents", AIAccountIniKey("ClaudeEmail", Index), "")
End Function

'The other account of the list with the same e-mail (-1: no)
Function AIAccountSameAs(Index As Integer, ByRef Email As WString) As Integer
	If Email = "" Then Return -1
	For i As Integer = 0 To UBound(AIAccountDirs)
		If i = Index Then Continue For
		Dim As UString Name_, OtherEmail, Plan
		AIAccountInfo i, Name_, OtherEmail, Plan
		If LCase(OtherEmail) = LCase(Email) Then Return i
	Next
	Return -1
End Function

'The e-mail of an account is kept when it is not the e-mail of another account of the list
Sub AIAccountSaveEmail(Index As Integer, ByRef Email As WString)
	If Email = "" OrElse AIAccountSameAs(Index, Email) >= 0 Then Exit Sub
	If LCase(AIAccountSavedEmail(Index)) = LCase(Email) Then Exit Sub
	iniSettings.WriteString("AIAgents", AIAccountIniKey("ClaudeEmail", Index), Email)
End Sub

Dim Shared As UString AIAccountWarned

'Two accounts of the list are signed in to one account of claude.ai: a warning once (not from LoadSettings: the messages
'are not created there)
Sub AIAccountWarnSame()
	Dim As UString Name_, Email, Plan
	AIAccountInfo AIAccountIndex, Name_, Email, Plan
	If AIAccountSameAs(AIAccountIndex, Email) >= 0 Then
		If AIAccountWarned <> Email Then
			AIAccountWarned = Email
			ShowMessages(ML("Claude Code") & ": " & Email & " - " & ML("this account is already in the list. Choose it, press Sign in again and sign in to another account in the browser (sign out of claude.ai there or open the link in a private window)."))
		End If
	Else
		AIAccountWarned = ""
	End If
End Sub

Sub AIAccountRefresh()
	Dim As UString Email
	AIAccountInfo AIAccountIndex, AIAccountName, Email, AIAccountPlan
	AIAccountSaveEmail AIAccountIndex, Email
	pnlAIAccount.Repaint
End Sub

'The folder of the chosen account for claude (the child processes get the environment of the IDE)
Sub AIAccountApply()
	Dim As UString Dir_ = AIAccountConfigDir()
	#ifdef __USE_WINAPI__
		If Dir_ = "" Then
			SetEnvironmentVariableW("CLAUDE_CONFIG_DIR", NULL)
		Else
			SetEnvironmentVariableW("CLAUDE_CONFIG_DIR", StrPtr(Dir_))
		End If
	#endif
	SetEnvVar "CLAUDE_CONFIG_DIR=" & Dir_
End Sub

'The key of the ini of an account: Name_ for the first account, Name_ & "_" & <the letters and the digits of the folder>
'for the others
Function AIAccountIniKey(ByRef Name_ As String, Index As Integer) As String
	Dim As String Key = Name_
	If Index > 0 Then
		Dim As String Dir_ = AIAccountDir(Index), Suffix
		For i As Integer = 1 To Len(Dir_)
			Dim As String Ch = Mid(Dir_, i, 1)
			If InStr("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789", Ch) > 0 Then Suffix &= Ch
		Next
		Key &= "_" & Suffix
	End If
	Return Key
End Function

'Every account has its own limits in the ini: ClaudeLimit_<window>[_<folder>]
Function AIClaudeLimitKey(ByRef Name_ As String) As String
	Return AIAccountIniKey("ClaudeLimit_" & Name_, AIAccountIndex)
End Function

Sub AILoadClaudeLimits()
	AILimitHoursUsed = -1: AILimitHoursReset = 0
	AILimitWeekUsed = -1: AILimitWeekReset = 0
	Dim As String Limit = iniSettings.ReadString("AIAgents", AIClaudeLimitKey("five_hour"), "")
	If InStr(Limit, ",") > 0 Then AILimitHoursUsed = Val(Limit): AILimitHoursReset = ValLng(Mid(Limit, InStr(Limit, ",") + 1))
	Limit = iniSettings.ReadString("AIAgents", AIClaudeLimitKey("seven_day"), "")
	If InStr(Limit, ",") > 0 Then AILimitWeekUsed = Val(Limit): AILimitWeekReset = ValLng(Mid(Limit, InStr(Limit, ",") + 1))
End Sub

Sub AIAccountsLoad()
	AIAccountDefaultDir = Environ("CLAUDE_CONFIG_DIR")
	ReDim AIAccountDirs(0)
	AIAccountIndex = 0
	Dim As UString AccountList = iniSettings.ReadString("AIAgents", "ClaudeAccounts", "")
	Dim As UString Current = iniSettings.ReadString("AIAgents", "ClaudeAccount", "")
	If AccountList <> "" Then
		AccountList &= "|"
		Dim As Integer Pos1 = 1, Pos2 = InStr(AccountList, "|")
		While Pos2 > 0
			If Pos2 > Pos1 Then
				Dim As Integer n = UBound(AIAccountDirs) + 1
				ReDim Preserve AIAccountDirs(n)
				AIAccountDirs(n) = Mid(AccountList, Pos1, Pos2 - Pos1)
				If Current <> "" AndAlso AIAccountDirs(n) = Current Then AIAccountIndex = n
			End If
			Pos1 = Pos2 + 1
			Pos2 = InStr(Pos1, AccountList, "|")
		Wend
	End If
	AIAccountApply
	AIAccountRefresh
End Sub

'Another account: its own sessions and limits (the session of the opened chat is in the folder of the other account)
Sub AIAccountChanged()
	AIAccountsSave
	AIAccountApply
	'The chat and its context stay: its session is copied to the folder of this account with the next question
	'(AIClaudeSessionToAccount)
	AILoadClaudeLimits 'The last known limits of this account
	AIAccountRefresh
	AIAccountWarnSame
	AIStateRepaint
End Sub

'The session of the opened chat for the chosen account: claude finds it only in the folder of the account where it was
'started. When it is in the folder of another account, it is copied to the same folder of the projects of the chosen account,
'the conversation continues with the chosen account. False: the session is not found.
Function AIClaudeSessionToAccount() As Boolean
	If AIClaudeFindSessionFile(AIAccountConfigDir(), AIClaudeSessionID, AIClaudeSessionDir) <> "" Then Return True
	For i As Integer = 0 To UBound(AIAccountDirs)
		If i = AIAccountIndex Then Continue For
		Dim As UString Source = AIClaudeFindSessionFile(AIAccountDir(i), AIClaudeSessionID, AIClaudeSessionDir)
		If Source = "" Then Continue For
		Dim As UString Projects = AIClaudeConfigFolder(AIAccountConfigDir()) & Slash & "projects"
		Dim As UString Target = Projects & Slash & AIClaudeProjectFolder(AIClaudeSessionDir)
		If Not CInt(FolderExists(Projects)) Then MkDir Projects
		If Not CInt(FolderExists(Target)) Then MkDir Target
		Target &= Slash & AIClaudeSessionID & ".jsonl"
		Dim As String Text = AIReadFileBytes(Source)
		Dim As Integer Fn = FreeFile
		If Open(Target For Binary Access Write As #Fn) <> 0 Then Return False
		If Len(Text) > 0 Then Put #Fn, , Text
		Close #Fn
		Return True
	Next
	Return False
End Function

'claude auth login in a console (the console gets the folder of the chosen account)
Sub AIAccountLogin(ByRef Email As WString = "")
	'The e-mail is written on the page of the sign in
	Dim As UString EmailOption
	If Email <> "" AndAlso InStr(Email, """") = 0 AndAlso InStr(Email, " ") = 0 AndAlso InStr(Email, "&") = 0 Then EmailOption = " --email " & Email
	#ifdef __USE_WINAPI__
		Dim As WString * 2048 Cmd = "cmd.exe /c " & AIClaudeExe() & " auth login" & EmailOption & " & echo. & pause"
		Dim As STARTUPINFOW si
		Dim As PROCESS_INFORMATION pi
		si.cb = SizeOf(si)
		If CreateProcessW(NULL, @Cmd, NULL, NULL, False, CREATE_NEW_CONSOLE, NULL, NULL, @si, @pi) Then
			CloseHandle(pi.hThread)
			CloseHandle(pi.hProcess)
		Else
			ShowMessages(ML("Could not start") & ": " & Cmd)
		End If
	#else
		'A terminal with "claude auth login" (the folder of the account in CLAUDE_CONFIG_DIR). The commands are in a script:
		'the terminals take their command differently. claude of the native installer is in ~/.local/bin, which may be
		'not in PATH of the IDE (the IDE was not started from a shell).
		Dim As UString ConfigDir = AIAccountConfigDir(), Exe = AIClaudeExe()
		Dim As String Lf = Chr(10)
		Dim As String Script = "#!/bin/sh" & Lf
		If ConfigDir <> "" Then Script &= "export CLAUDE_CONFIG_DIR='" & ToUtf8(Replace(ConfigDir, "'", "'\''")) & "'" & Lf
		Script &= "C=" & ToUtf8(Exe) & Lf
		If Exe = "claude" Then Script &= "command -v ""$C"" >/dev/null 2>&1 || C=""$HOME/.local/bin/claude""" & Lf
		'WSL: there is no browser of Linux (xdg-open did not open the page of the sign in), the browser of Windows opens it
		'(claude opens the page with $BROWSER)
		Script &= "if [ -z ""$BROWSER"" ] && grep -qi microsoft /proc/version 2>/dev/null; then" & Lf & _
			"  if command -v wslview >/dev/null 2>&1; then export BROWSER=wslview" & Lf & _
			"  elif command -v explorer.exe >/dev/null 2>&1; then export BROWSER=explorer.exe" & Lf & _
			"  elif [ -x /mnt/c/Windows/explorer.exe ]; then export BROWSER=/mnt/c/Windows/explorer.exe; fi" & Lf & _
			"fi" & Lf
		Script &= """$C"" auth login" & ToUtf8(EmailOption) & Lf
		Script &= "echo" & Lf & "printf '%s' '" & ToUtf8(Replace(ML("Press Enter to close"), "'", "")) & "'" & Lf & "read x" & Lf
		Dim As String Launcher = "#!/bin/sh" & Lf & _
			"S=""$(dirname ""$0"")/claude-login.sh""" & Lf & _
			"for t in x-terminal-emulator gnome-terminal konsole xfce4-terminal mate-terminal lxterminal tilix kitty alacritty xterm; do" & Lf & _
			"  command -v $t >/dev/null 2>&1 || continue" & Lf & _
			"  case $t in gnome-terminal|tilix) exec $t -- sh ""$S"" ;; *) exec $t -e sh ""$S"" ;; esac" & Lf & _
			"done" & Lf & "exit 1" & Lf
		Dim As UString ScriptFile = GetUserTempPath("AIAgent/claude-login.sh"), LauncherFile = GetUserTempPath("AIAgent/claude-login-terminal.sh")
		'Binary writes over an older (longer) file would keep its end
		Kill ScriptFile
		Kill LauncherFile
		Dim As Integer Fn = FreeFile_
		If Open(ScriptFile For Binary Access Write As #Fn) = 0 Then
			Put #Fn, , Script
			CloseFile_(Fn)
		End If
		Fn = FreeFile_
		If Open(LauncherFile For Binary Access Write As #Fn) = 0 Then
			Put #Fn, , Launcher
			CloseFile_(Fn)
		End If
		Shell "sh '" & Replace(LauncherFile, "'", "'\''") & "' >/dev/null 2>&1 &"
		ShowMessages(ML("Sign in in the terminal; if no terminal is opened, run") & ": " & IIf(ConfigDir <> "", "CLAUDE_CONFIG_DIR=""" & ConfigDir & """ ", "") & Exe & " auth login" & EmailOption)
	#endif
End Sub

Sub AIAccountAdd()
	Dim As UString Home = Environ("USERPROFILE")
	If Home = "" Then Home = Environ("HOME")
	Dim As UString Dir_
	For n As Integer = 2 To 99
		Dir_ = Home & Slash & ".claude-" & n
		Dim As Boolean Used = CInt(FolderExists(Dir_))
		For i As Integer = 1 To UBound(AIAccountDirs)
			If AIAccountDirs(i) = Dir_ Then Used = True
		Next
		If Not Used Then Exit For
	Next
	MkDir Dir_
	Dim As Integer n = UBound(AIAccountDirs) + 1
	ReDim Preserve AIAccountDirs(n)
	AIAccountDirs(n) = Dir_
	AIAccountIndex = n
	AIAccountChanged
	AIAccountLogin
End Sub

Sub AIAccountRemove()
	If AIAccountIndex < 1 Then Exit Sub
	For i As Integer = AIAccountIndex To UBound(AIAccountDirs) - 1
		AIAccountDirs(i) = AIAccountDirs(i + 1)
	Next
	ReDim Preserve AIAccountDirs(UBound(AIAccountDirs) - 1)
	AIAccountIndex = 0
	AIAccountChanged
End Sub

'The row of the account: the round picture with the first letter, the name, the plan in grey, the arrow
Sub pnlAIAccount_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	Dim As Integer ClrBack, ClrText
	AIImageColors Sender, ClrBack, ClrText
	Canvas.Pen.Color = ClrBack
	Canvas.Brush.Color = ClrBack
	Canvas.Rectangle 0, 0, Sender.Width + 1, Sender.Height + 1
	Dim As Integer Avatar = 24, AvatarLeft = 10
	Dim As UString Name_ = AIAccountName
	If Name_ = "" Then Name_ = ML("Not signed in")
	#ifdef __USE_WINAPI__
		Dim As GpGraphics Ptr G
		If Canvas.Handle <> 0 AndAlso GdipCreateFromHDC(Canvas.Handle, @G) = 0 AndAlso G <> 0 Then
			GdipSetSmoothingMode(G, SmoothingModeAntiAlias)
			GdipSetPixelOffsetMode(G, PixelOffsetModeHighQuality)
			Dim As GpBrush Ptr Brush
			'The line above the row
			GdipCreateSolidFill(AIImageARGB(AIImageBlend(ClrText, ClrBack, 12)), Cast(GpSolidFill Ptr Ptr, @Brush))
			GdipFillRectangle(G, Brush, 0, 0, Sender.ScaleX(Sender.Width), Sender.ScaleY(1))
			GdipDeleteBrush(Brush)
			If AIAccountHover OrElse AIStatusMenuPart = 4 Then
				Dim As GpPath Ptr Path = AIImageRoundPath(Sender.ScaleX(4), Sender.ScaleY(4), Sender.ScaleX(Sender.Width - 8), Sender.ScaleY(Sender.Height - 8), Sender.ScaleX(6))
				If Path <> 0 Then
					GdipCreateSolidFill(AIImageARGB(AIImageBlend(ClrText, ClrBack, 12)), Cast(GpSolidFill Ptr Ptr, @Brush))
					GdipFillPath(G, Brush, Path)
					GdipDeleteBrush(Brush)
					GdipDeletePath(Path)
				End If
			End If
			Dim As Single d = Sender.ScaleX(Avatar), ax = Sender.ScaleX(AvatarLeft), ay = (Sender.ScaleY(Sender.Height) - d) / 2
			GdipCreateSolidFill(AIImageARGB(BGR(217, 119, 87)), Cast(GpSolidFill Ptr Ptr, @Brush))
			GdipFillEllipse(G, Brush, ax, ay, d, d)
			GdipDeleteBrush(Brush)
			'The arrow on the right
			Dim As GpPen Ptr Pen
			Dim As Single cx = Sender.ScaleX(Sender.Width - 18), cy = Sender.ScaleY(Sender.Height) / 2, a = Sender.ScaleX(4)
			GdipCreatePen1(AIImageARGB(AIImageBlend(ClrText, ClrBack, 60)), Sender.ScaleX(1.5), UnitPixel, @Pen)
			GdipSetPenLineCap197819(Pen, LineCapRound, LineCapRound, DashCapRound)
			GdipSetPenLineJoin(Pen, LineJoinRound)
			Dim As GpPointF pts(2) = {Type(cx - a, cy - a / 2), Type(cx, cy + a / 2), Type(cx + a, cy - a / 2)}
			GdipDrawLines(G, Pen, @pts(0), 3)
			GdipDeletePen(Pen)
			GdipDeleteGraphics(G)
		End If
		'The first letter in the circle
		Dim As WString * 2 Letter = UCase(Left(Name_, 1))
		Dim As HGDIOBJ OldFont = SelectObject(Canvas.Handle, Sender.Font.Handle)
		SetBkMode(Canvas.Handle, TRANSPARENT)
		SetTextColor(Canvas.Handle, BGR(255, 255, 255))
		Dim As RECT rc = Type(Sender.ScaleX(AvatarLeft), 0, Sender.ScaleX(AvatarLeft + Avatar), Sender.ScaleY(Sender.Height))
		DrawTextW(Canvas.Handle, @Letter, -1, @rc, DT_SINGLELINE Or DT_VCENTER Or DT_CENTER Or DT_NOPREFIX)
		SelectObject(Canvas.Handle, OldFont)
	#else
		'The line above the row, the row under the mouse, the round picture with the first letter, the arrow
		Canvas.Pen.Color = AIImageBlend(ClrText, ClrBack, 12)
		Canvas.Line 0, 0, Sender.Width, 0
		If AIAccountHover Then
			Canvas.Pen.Color = AIImageBlend(ClrText, ClrBack, 12)
			Canvas.Brush.Color = AIImageBlend(ClrText, ClrBack, 12)
			Canvas.RoundRect 4, 4, Sender.Width - 4, Sender.Height - 4, 12, 12
		End If
		Dim As Integer ay = (Sender.Height - Avatar) \ 2
		Canvas.Pen.Color = BGR(217, 119, 87)
		Canvas.Brush.Color = BGR(217, 119, 87)
		Canvas.RoundRect AvatarLeft, ay, AvatarLeft + Avatar, ay + Avatar, Avatar, Avatar
		Dim As WString * 2 Letter = UCase(Left(Name_, 1))
		AICanvasSetFont Sender, Canvas
		Canvas.TextOut AvatarLeft + (Avatar - Canvas.TextWidth(Letter)) / 2, (Sender.Height - Canvas.TextHeight(Letter)) \ 2, Letter, BGR(255, 255, 255), -1
		Dim As Integer cx = Sender.Width - 18, cy = Sender.Height \ 2
		Canvas.Pen.Color = AIImageBlend(ClrText, ClrBack, 60)
		Canvas.Line cx - 4, cy - 2, cx, cy + 2
		Canvas.Line cx, cy + 2, cx + 4, cy - 2
	#endif
	Dim As Integer x = AvatarLeft + Avatar + 10
	AIStatusText Sender, Canvas, x, Name_, ClrText
	If AIAccountPlan <> "" Then
		x += AIStatusTextWidth(Sender, Name_)
		AIStatusText Sender, Canvas, x, " " & WChr(&HB7) & " " & AIAccountPlan, AIImageBlend(ClrText, ClrBack, 55)
	End If
End Sub

Sub pnlAIAccount_MouseMove(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If AIAccountHover Then Exit Sub
	AIAccountHover = True
	'The login could be done in the console
	AIAccountRefresh
	#ifdef __USE_WINAPI__
		Sender.Cursor = crHand
	#endif
End Sub

Sub pnlAIAccount_MouseLeave(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	AIAccountHover = False
	Sender.Repaint
End Sub

'The item of the menu of the accounts: an account, Add account, Sign in again, Remove from the list
Sub AIAccountChoose(Chosen As Integer)
	Dim As Integer Count = UBound(AIAccountDirs) + 1
	If Chosen < 0 Then Exit Sub
	If Chosen < Count Then
		If Chosen <> AIAccountIndex Then AIAccountIndex = Chosen: AIAccountChanged
	ElseIf Chosen = Count Then
		AIAccountAdd
	ElseIf Chosen = Count + 1 Then
		'The e-mail which was signed in this folder (else the e-mail which is there now)
		Dim As UString Name_, Email, Plan
		AIAccountInfo AIAccountIndex, Name_, Email, Plan
		Dim As UString Saved = AIAccountSavedEmail(AIAccountIndex)
		If Saved = "" Then Saved = Email
		AIAccountLogin Saved
	ElseIf AIAccountIndex > 0 Then
		AIAccountRemove
	End If
End Sub

Sub pnlAIAccount_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If MouseButton <> 0 Then Exit Sub
	If bInAIThread Then ShowMessages(ML("Please waiting, AI is working hard......")): Exit Sub
	Dim As Integer Count = UBound(AIAccountDirs) + 1
	Dim As Integer Items = Count + IIf(AIAccountIndex > 0, 3, 2)
	ReDim AIMenuTitles(Items - 1)
	ReDim AIMenuNotes(Items - 1)
	For i As Integer = 0 To Count - 1
		Dim As UString Name_, Email, Plan
		AIAccountInfo i, Name_, Email, Plan
		AIMenuTitles(i) = Name_
		If Plan <> "" Then AIMenuTitles(i) &= " " & WChr(&HB7) & " " & Plan
		If Email <> "" Then
			AIMenuNotes(i) = Email
			Dim As UString Saved = AIAccountSavedEmail(i)
			If Saved <> "" AndAlso LCase(Saved) <> LCase(Email) Then
				AIMenuNotes(i) &= " " & WChr(&H2014) & " " & ML("was") & " " & Saved
			ElseIf AIAccountSameAs(i, Email) >= 0 Then
				AIMenuNotes(i) &= " " & WChr(&H2014) & " " & ML("the same account twice")
			End If
		ElseIf AIAccountDir(i) <> "" Then
			AIMenuNotes(i) = AIAccountDir(i)
		Else
			AIMenuNotes(i) = ML("The settings of claude")
		End If
	Next
	AIMenuTitles(Count) = ML("Add account")
	AIMenuNotes(Count) = ML("Sign in to another account in a console")
	AIMenuTitles(Count + 1) = ML("Sign in again")
	AIMenuNotes(Count + 1) = ML("Sign in to the chosen account in a console")
	If AIAccountIndex > 0 Then
		AIMenuTitles(Count + 2) = ML("Remove from the list")
		AIMenuNotes(Count + 2) = ML("The folder of its settings is kept")
	End If
	AIMenuChecked = AIAccountIndex
	AIMenuHeader = ML("Accounts of Claude Code")
	Dim As Integer Chosen = -1
	#ifdef __USE_WINAPI__
		Dim As ..POINT p1 = Type(Sender.ScaleX(4), Sender.ScaleY(4)), p2 = Type(Sender.ScaleX(Sender.Width - 4), Sender.ScaleY(Sender.Height - 4))
		ClientToScreen(Sender.Handle, @p1)
		ClientToScreen(Sender.Handle, @p2)
		Dim As RECT Row = Type(p1.x, p1.y, p2.x, p2.y)
		AIStatusMenuPart = 4
		Sender.Repaint
		Chosen = AIMenuShow(Row, True)
		AIStatusMenuPart = 0
		AIAccountHover = False
		Sender.Repaint
	#else
		'The menu of GTK: the item is done by mnuAIModels_Click (AIAccountChoose)
		AIGtkMenuClear
		For i As Integer = 0 To Items - 1
			If i = Count Then mnuAIModels.Add("-")
			AIGtkMenuAdd 0, AIMenuTitles(i), "AIAccount" & i, AIMenuNotes(i), "", i = AIMenuChecked
		Next
		AIGtkMenuShow Sender, 4, Sender.Width - 4, True
		Exit Sub
	#endif
	AIAccountChoose Chosen
End Sub

Sub pnlAIStatus_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If MouseButton <> 0 Then Exit Sub
	Dim As Integer Part = AIStatusPartAt(x)
	If Part = 0 OrElse (Part = 1 AndAlso cboAIAgentModels.ItemCount = 0) Then Exit Sub
	#ifdef __USE_WINAPI__
		If Part = 3 Then
			'The usage: the context and the limits of the plan
			Dim As ..POINT q1 = Type(Sender.ScaleX(AIStatusRingLeft - 5), 0), q2 = Type(Sender.ScaleX(AIStatusRingLeft + AIStatusRingSize + 5), Sender.ScaleY(Sender.Height))
			ClientToScreen(Sender.Handle, @q1)
			ClientToScreen(Sender.Handle, @q2)
			Dim As RECT Ring = Type(q1.x, q1.y, q2.x, q2.y)
			AIPanelSetRows
			AIMenuPanel = True
			AIStatusMenuPart = 3
			Sender.Repaint
			AIMenuShow Ring
			AIMenuPanel = False
			AIStatusMenuPart = 0
			AIStatusHoverPart = 0
			Sender.Repaint
			Exit Sub
		End If
	#else
		If Part = 3 Then
			'The usage (the context and the limits of the plan): the panel above the circle as in Windows
			AIPanelPopup Sender, AIStatusRingLeft - 5, AIStatusRingLeft + AIStatusRingSize + 5
			Exit Sub
		End If
	#endif
	If bInAIThread OrElse Not cboAIAgentModels.Enabled Then Exit Sub
	AIMenuSetItems Part
	#ifdef __USE_WINAPI__
		Dim As Integer PillLeft = IIf(Part = 1, AIStatusModelLeft, AIStatusModeLeft), PillRight = IIf(Part = 1, AIStatusModelRight, AIStatusModeRight)
		Dim As ..POINT p1 = Type(Sender.ScaleX(PillLeft), 0), p2 = Type(Sender.ScaleX(PillRight), Sender.ScaleY(Sender.Height))
		ClientToScreen(Sender.Handle, @p1)
		ClientToScreen(Sender.Handle, @p2)
		Dim As RECT Pill = Type(p1.x, p1.y, p2.x, p2.y)
		AIStatusMenuPart = Part
		Sender.Repaint
		Dim As Integer Chosen = AIMenuShow(Pill)
		If Part = 1 AndAlso IsClaudeCodeAgent() Then
			'Claude Code: the models (0..3), Effort > (4), More models > (5); Left in the menu of an item goes back
			Do While Chosen >= 0 AndAlso AIMenuSubOpened
				Dim As RECT Row = AIMenuSubRect
				Dim As Integer Item = Chosen, SubChosen
				If Item = 4 Then
					ReDim AIMenuTitles(4)
					ReDim AIMenuNotes(4)
					AIMenuChecked = -1
					For i As Integer = 0 To 4
						AIMenuTitles(i) = AIClaudeEffortTitle(AIClaudeEffortValue(i))
						If i = 1 Then AIMenuTitles(i) &= " " & WChr(&HB7) & " " & ML("Recommended")
						If i = 4 Then AIMenuTitles(i) &= " " & WChr(&HB7) & " " & ML("Uses the limits faster")
						If AIClaudeEffortValue(i) = LCase(AIClaudeEffort) Then AIMenuChecked = i
					Next
					AIMenuHeader = ML("Higher effort means more thorough responses, but takes longer and uses your limits faster.")
				Else
					AIMenuSetItems 1, True
				End If
				SubChosen = AIMenuShow(Row, False, True)
				Chosen = -1
				If SubChosen >= 0 Then
					If Item = 4 Then
						AIClaudeEffort = AIClaudeEffortValue(SubChosen)
						iniSettings.WriteString("AIAgents", "ClaudeEffort", AIClaudeEffort)
					Else
						AIModelSelect SubChosen
					End If
				ElseIf AIMenuBack Then
					AIMenuSetItems 1
					Chosen = AIMenuShow(Pill)
				End If
			Loop
			AIMenuSnapDestroy
			If Chosen >= 0 AndAlso Chosen <= 3 Then
				AIClaudeModelOverride = AIClaudeMenuModel(Chosen)
				iniSettings.WriteString("AIAgents", "ClaudeModel", AIClaudeModelOverride)
			End If
			Chosen = -1
		End If
		AIStatusMenuPart = 0
		AIStatusHoverPart = 0
		Sender.Repaint
		If Chosen >= 0 Then
			If Part = 1 Then AIModelSelect Chosen Else AIClaudeModeSelect Chosen
		End If
	#else
		'As the menu of Windows (AIGtkMenuAdd): the check of the chosen item or the key on the right
		AIGtkMenuClear
		If Part = 1 AndAlso IsClaudeCodeAgent() Then
			'Claude Code: the models of claude (1..4), Effort > (the levels), More models > (the agents of the list)
			Dim As String Current = LCase(AIClaudeModelName())
			For i As Integer = 0 To 3
				Dim As String Alias_ = AIClaudeMenuModel(i)
				Dim As UString Title = AIClaudeModelTitle(IIf(AIClaudeModelID <> "" AndAlso InStr(LCase(AIClaudeModelID), Alias_) > 0, AIClaudeModelID, Alias_))
				If Alias_ = "fable" Then Title &= " " & WChr(&HB7) & " " & ML("Requires usage credits")
				AIGtkMenuAdd 0, Title, "AIClaude" & i, "", Str(i + 1), Current = Alias_ OrElse (Left(Current, 7) = "claude-" AndAlso InStr(Current, Alias_) > 0)
			Next
			mnuAIModels.Add("-")
			Var miEffort = AIGtkMenuAdd(0, ML("Effort"), "AIEffortMenu", "", AIClaudeEffortTitle(AIClaudeEffort))
			If miEffort <> 0 Then
				AIGtkMenuAdd miEffort, ML("Higher effort means more thorough responses, but takes longer and uses your limits faster."), "", "", "", False, True
				For i As Integer = 0 To 4
					Dim As UString Title = AIClaudeEffortTitle(AIClaudeEffortValue(i))
					If i = 1 Then Title &= " " & WChr(&HB7) & " " & ML("Recommended")
					If i = 4 Then Title &= " " & WChr(&HB7) & " " & ML("Uses the limits faster")
					AIGtkMenuAdd miEffort, Title, "AIEffort" & i, "", "", AIClaudeEffortValue(i) = LCase(AIClaudeEffort)
				Next
			End If
			mnuAIModels.Add("-")
			Var miMore = AIGtkMenuAdd(0, ML("More models"), "AIMoreModels")
			If miMore <> 0 Then
				For i As Integer = 0 To cboAIAgentModels.ItemCount - 1
					AIGtkMenuAdd miMore, cboAIAgentModels.Item(i), "AIModel" & i, "", "", i = cboAIAgentModels.ItemIndex
				Next
			End If
		Else
			'The agents of the list, or the modes of Claude Code (the header, the notes under the titles; AIMenuSetItems)
			If AIMenuHeader <> "" Then AIGtkMenuAdd 0, AIMenuHeader, "", "", "", False, True
			For i As Integer = 0 To UBound(AIMenuTitles)
				Dim As UString Note
				If i <= UBound(AIMenuNotes) Then Note = AIMenuNotes(i)
				AIGtkMenuAdd 0, AIMenuTitles(i), IIf(Part = 1, "AIModel", "AIMode") & i, Note, "", i = AIMenuChecked
			Next
		End If
		AIGtkMenuShow Sender, IIf(Part = 1, AIStatusModelLeft, AIStatusModeLeft), IIf(Part = 1, AIStatusModelRight, AIStatusModeRight)
	#endif
End Sub

'Files of the question: the pictures go to the small images, the other files (Claude Code) are named in the text (@)
Sub AIAddFiles()
	Dim OpenD As OpenFileDialog
	OpenD.MultiSelect = True
	OpenD.Caption = ML("Add files or photos")
	OpenD.Filter = ML("All Files") & "|*.*|" & ML("Pictures") & " (*.png, *.jpg, *.jpeg, *.gif, *.webp)|*.png;*.jpg;*.jpeg;*.gif;*.webp|"
	If Not OpenD.Execute Then Exit Sub
	Dim As UString Mentions
	For i As Integer = 0 To Max(OpenD.FileNames.Count, 1) - 1
		Dim As UString FileName = IIf(OpenD.FileNames.Count > 0, OpenD.FileNames.Item(i), OpenD.FileName)
		If FileName = "" Then Continue For
		If AIImageMediaType(FileName) <> "" Then
			AIAddImage FileName
		Else
			Mentions &= "@" & IIf(InStr(FileName, " ") > 0, """" & FileName & """", FileName) & " "
		End If
	Next
	If Mentions <> "" Then txtAIRequest.SelText = Mentions
End Sub

'A folder for Claude Code: it may work in it (--add-dir) and it is named in the text (@)
Sub AIAddFolder()
	Dim As FolderBrowserDialog BrowseD
	BrowseD.Caption = ML("Add folder")
	If Not BrowseD.Execute Then Exit Sub
	Dim As UString Folder = BrowseD.Directory
	If Folder = "" Then Exit Sub
	If InStr(Chr(1) & AIClaudeAddDirs & Chr(1), Chr(1) & Folder & Chr(1)) = 0 Then
		If AIClaudeAddDirs <> "" Then AIClaudeAddDirs &= Chr(1)
		AIClaudeAddDirs &= Folder
	End If
	txtAIRequest.SelText = "@" & IIf(InStr(Folder, " ") > 0, """" & Folder & """", Folder) & " "
End Sub

'+: the menu Add files or photos, Add folder (Claude Code)
Sub pnlAIAdd_MouseDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If MouseButton <> 0 OrElse Not AIButtonHit(Sender, x, y) Then Exit Sub
	AIButtonSetHover Sender, AIAddHover, False
	#ifndef __USE_WINAPI__
		'The menu of GTK (always, as the menu of the row): the item is done by mnuAIModels_Click. A folder is only for
		'Claude Code (--add-dir)
		AIGtkMenuClear
		mnuAIModels.Add(ML("Add files or photos"), "", "AIAddFiles", @mnuAIModels_Click)
		mnuAIModels.Add(ML("Add folder"), "", "AIAddFolder", @mnuAIModels_Click, False, -1, IsClaudeCodeAgent())
		AIMenuPopup Sender, 0, Sender.Width, True, Sender.Height - AIButtonSize
		Exit Sub
	#endif
	Dim As Integer Chosen = 0
	If IsClaudeCodeAgent() Then
		#ifdef __USE_WINAPI__
			ReDim AIMenuTitles(1)
			ReDim AIMenuNotes(1)
			AIMenuTitles(0) = ML("Add files or photos")
			AIMenuTitles(1) = ML("Add folder")
			AIMenuChecked = -1
			AIMenuHeader = ""
			Dim As ..POINT p1 = Type(0, Sender.ScaleY(Sender.Height - AIButtonSize)), p2 = Type(Sender.ScaleX(Sender.Width), Sender.ScaleY(Sender.Height))
			ClientToScreen(Sender.Handle, @p1)
			ClientToScreen(Sender.Handle, @p2)
			Dim As RECT Pill = Type(p1.x, p1.y, p2.x, p2.y)
			Chosen = AIMenuShow(Pill, True)
		#endif
	End If
	Select Case Chosen
	Case 0: AIAddFiles
	Case 1: AIAddFolder
	End Select
	If txtAIRequest.Enabled Then txtAIRequest.SetFocus
End Sub

'The row under the box of the question (the first panel of the bottom is the lowest)
pnlAIStatus.Name = "pnlAIStatus"
pnlAIStatus.Align = DockStyle.alBottom
pnlAIStatus.Height = 24
pnlAIStatus.DoubleBuffered = True
'Windows: Segoe UI, the other systems: the font of the system (a font which is not installed is a serif font)
#ifdef __USE_WINAPI__
	pnlAIStatus.Font.Name = "Segoe UI"
#endif
pnlAIStatus.Font.Size = 9
pnlAIStatus.OnPaint = @pnlAIStatus_Paint
pnlAIStatus.OnMouseMove = @pnlAIStatus_MouseMove
pnlAIStatus.OnMouseLeave = @pnlAIStatus_MouseLeave
pnlAIStatus.OnMouseDown = @pnlAIStatus_MouseDown
pnlAIStatus.Parent = @pnlAIChat
pnlAIAccount.Name = "pnlAIAccount"
pnlAIAccount.Align = DockStyle.alBottom
pnlAIAccount.Height = 44
pnlAIAccount.DoubleBuffered = True
'Windows: Segoe UI, the other systems: the font of the system (a font which is not installed is a serif font)
#ifdef __USE_WINAPI__
	pnlAIAccount.Font.Name = "Segoe UI"
#endif
pnlAIAccount.Font.Size = 10
'The agent of the start is loaded already (LoadSettings, without cboAIAgentModels_Change and AIStateRepaint): the row
'of the account is shown for Claude Code from the start
pnlAIAccount.Visible = IsClaudeCodeAgent()
pnlAIAccount.OnPaint = @pnlAIAccount_Paint
pnlAIAccount.OnMouseMove = @pnlAIAccount_MouseMove
pnlAIAccount.OnMouseLeave = @pnlAIAccount_MouseLeave
pnlAIAccount.OnMouseDown = @pnlAIAccount_MouseDown
pnlAIAccount.Parent = @pnlAIChatsSide
'The box of the question: the small images of the pictures above the text box
pnlAIInput.Name = "pnlAIInput"
pnlAIInput.Align = DockStyle.alBottom
pnlAIInput.Height = 34
pnlAIInput.Margins.Left = 6
pnlAIInput.Margins.Top = 6
pnlAIInput.Margins.Right = 6
pnlAIInput.Margins.Bottom = 6
pnlAIInput.DoubleBuffered = True
pnlAIInput.OnPaint = @pnlAIInput_Paint
pnlAIInput.Parent = @pnlAIChat
pnlAIImages.Name = "pnlAIImages"
pnlAIImages.Align = DockStyle.alTop
pnlAIImages.Height = AIImageStripHeight
pnlAIImages.Visible = False
pnlAIImages.DoubleBuffered = True
pnlAIImages.ShowHint = True
pnlAIImages.OnPaint = @pnlAIImages_Paint
pnlAIImages.OnMouseDown = @pnlAIImages_MouseDown
pnlAIImages.OnMouseMove = @pnlAIImages_MouseMove
pnlAIImages.OnMouseLeave = @pnlAIImages_MouseLeave
pnlAIImages.Parent = @pnlAIInput
'The buttons + and Send on the left and the right of the text box
pnlAIAdd.Name = "pnlAIAdd"
pnlAIAdd.Align = DockStyle.alLeft
pnlAIAdd.Width = AIButtonSize + 6
pnlAIAdd.DoubleBuffered = True
pnlAIAdd.Hint = ML("Add files or photos")
pnlAIAdd.ShowHint = True
pnlAIAdd.OnPaint = @pnlAIAdd_Paint
pnlAIAdd.OnMouseMove = @pnlAIAdd_MouseMove
pnlAIAdd.OnMouseLeave = @pnlAIAdd_MouseLeave
pnlAIAdd.OnMouseDown = @pnlAIAdd_MouseDown
pnlAIAdd.Parent = @pnlAIInput
pnlAISend.Name = "pnlAISend"
pnlAISend.Align = DockStyle.alRight
pnlAISend.Width = AIButtonSize + 4
pnlAISend.DoubleBuffered = True
pnlAISend.Hint = ML("Send (Enter); while AI is working: Stop")
pnlAISend.ShowHint = True
pnlAISend.OnPaint = @pnlAISend_Paint
pnlAISend.OnMouseMove = @pnlAISend_MouseMove
pnlAISend.OnMouseLeave = @pnlAISend_MouseLeave
pnlAISend.OnMouseDown = @pnlAISend_MouseDown
pnlAISend.Parent = @pnlAIInput
'The text box is in the box of the question without its own border
txtAIRequest.BorderStyle = BorderStyles.bsNone
pnlAIText.Name = "pnlAIText"
pnlAIText.Align = DockStyle.alClient
pnlAIText.DoubleBuffered = True
pnlAIText.OnPaint = @pnlAIText_Paint
pnlAIText.OnResize = @pnlAIText_Resize
pnlAIText.OnMouseDown = @pnlAIText_MouseDown
pnlAIText.Parent = @pnlAIInput
txtAIRequest.Align = DockStyle.alNone
txtAIRequest.MaxLength = 0
txtAIRequest.Parent = @pnlAIText
txtAIRequest.Font.Name = *EditorFontName
txtAIRequest.Font.Size = EditorFontSize
txtAIRequest.OnChange = @txtAIRequest_Change
txtAIRequest.OnResize = @txtAIRequest_Resize
txtAIRequest.Hint = ML("Press Shift+Enter for a line break; Enter alone submits.") '按 Shift Enter 换行；单独按 Enter 提交。"
txtAIRequest.Multiline= True
txtAIRequest.WantReturn = False
txtAIRequest.WordWraps = True
'WordWraps gives the vertical scroll bar (with it the text box is made with ES_AUTOVSCROLL, it takes the text
'below its height): AIInputUpdateHeight hides it, it shows it only above the maximum height
txtAIRequest.OnCreate = @txtAIRequest_Create
txtAIRequest.OnKeyDown = @txtAIRequest_OnKeyDown
ptxtAIRequest = @txtAIRequest
AIPostDataFirstTime = True
'The height of the box of the question follows its text, there is no splitter for it
splAIAgent.Visible = False
splAIAgent.Parent = @pnlAIChat
splAIAgent.Align = SplitterAlignmentConstants.alBottom

Sub tbProperties_ButtonClick(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Object)
	Var tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 Then Exit Sub
	Select Case Sender.ToString
	Case "Properties"
		
	End Select
End Sub

tbRight.ImagesList = @imgList
tbRight.Buttons.Add tbsCheck, "Pinned", , @mClick, "PinRight", "", ML("Pin"), , Cast(ToolButtonState, tstEnabled Or tstChecked)
tbRight.Flat = True
#ifdef __USE_JNI__
	tbRight.Width = 32
#elseif defined(__USE_WASM__)
	'Web: the button (16 + 2 * 2 + 2 * 1) and the padding of the row of the buttons (2 * 2, SETBUTTONS)
	tbRight.Width = 26
#else
	tbRight.Width = 23
#endif
tbRight.Parent = @pnlRightPin

tbProperties.ImagesList = @imgList
tbProperties.Align = DockStyle.alTop
tbProperties.List = True
tbProperties.ExtraMargins.Right = tbRight.Width + PinToolBarGap
tbProperties.Buttons.Add Cast(ToolButtonStyle, tbsCheck Or tbsAutosize), "Categorized", , @tbProperties_ButtonClick, "PropertyCategory", "", ML("Categorized"), , Cast(ToolButtonState, tstEnabled Or tstChecked)
tbProperties.Buttons.Add tbsSeparator
tbProperties.Buttons.Add tbsAutosize, "Property", , @tbProperties_ButtonClick, "Properties", "", ML("Properties"), , tstEnabled
tbProperties.Buttons.Add tbsShowText, "", , , "SelControlName", "", "", , ToolButtonState.tstNone
tbProperties.Buttons.Add tbsSeparator
Var PropertiesSearch = tbProperties.Buttons.Add(tbsCustom)
txtProperties.Width = 2
PropertiesSearch->Child = @txtProperties
PropertiesSearch->Expand = True
tbProperties.Buttons.Add tbsSeparator
tbProperties.Flat = True

tbEvents.ImagesList = @imgList
tbEvents.Align = DockStyle.alTop
tbEvents.List = True
tbEvents.ExtraMargins.Right = tbRight.Width + PinToolBarGap
tbEvents.Buttons.Add Cast(ToolButtonStyle, tbsAutosize Or tbsCheck), "Categorized", , @tbProperties_ButtonClick, "EventCategory", "", ML("Categorized"), , tstEnabled
tbEvents.Buttons.Add tbsSeparator
tbEvents.Buttons.Add tbsShowText, "", , , "SelControlName", "", "", , ToolButtonState.tstNone
tbEvents.Buttons.Add tbsSeparator
Var EventsSearch = tbEvents.Buttons.Add(tbsCustom)
txtEvents.Width = 2
EventsSearch->Child = @txtEvents
EventsSearch->Expand = True
tbEvents.Buttons.Add tbsSeparator
tbEvents.Flat = True

Sub txtPropertyValue_Activate(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	lvProperties.SetFocus
End Sub

Sub btnPropertyValue_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	Dim As TypeElement Ptr te = Sender.Tag
	Select Case LCase(te->TypeName)
	Case "icon", "cursor", "bitmaptype", "graphictype"
		pfImageManager->WithoutMainNode = True
		If pfImageManager->ShowModal(*pfrmMain) = ModalResults.OK Then
			If pfImageManager->SelectedItem = 0 Then Exit Sub
			txtPropertyValue.Text = pfImageManager->SelectedItem->Text(0)
			PropertyChanged txtPropertyValue, txtPropertyValue.Text, False
		End If
		pfImageManager->WithoutMainNode = False
	Case "font"
		Var tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb = 0 OrElse tb->Des = 0 OrElse tb->Des->SelectedControl = 0 Then Exit Sub
		Dim As SymbolsType Ptr st = tb->Des->Symbols(tb->Des->SelectedControl)
		If st = 0 OrElse st->ReadPropertyFunc = 0 OrElse st->WritePropertyFunc = 0 Then Exit Sub
		Dim As Any Ptr SelFont = txtPropertyValue.Tag
		If SelFont = 0 Then Exit Sub
		Dim As FontDialog fd
		Dim As WString * 255 FontName = QWString(st->ReadPropertyFunc(SelFont, "Name"))
		Dim As Integer FontColor = QInteger(st->ReadPropertyFunc(SelFont, "Color"))
		Dim As Integer FontSize = QInteger(st->ReadPropertyFunc(SelFont, "Size"))
		Dim As FontCharset FontCharset_ = QInteger(st->ReadPropertyFunc(SelFont, "Charset"))
		Dim As Boolean FontBold = QBoolean(st->ReadPropertyFunc(SelFont, "Bold"))
		Dim As Boolean FontItalic = QBoolean(st->ReadPropertyFunc(SelFont, "Italic"))
		Dim As Boolean FontUnderline = QBoolean(st->ReadPropertyFunc(SelFont, "Underline"))
		Dim As Boolean FontStrikeout = QBoolean(st->ReadPropertyFunc(SelFont, "Strikeout"))
		Dim As Integer FontOrientation = QInteger(st->ReadPropertyFunc(SelFont, "Orientation"))
		fd.Font.Name = FontName
		fd.Font.Color = FontColor
		fd.Font.Size = FontSize
		fd.Font.CharSet = FontCharset_
		fd.Font.Bold = FontBold
		fd.Font.Italic = FontItalic
		fd.Font.Underline = FontUnderline
		fd.Font.StrikeOut = FontStrikeout
		fd.Font.Orientation = FontOrientation
		If fd.Execute Then
			Dim As Integer SelCount = tb->Des->SelectedControls.Count
			'Dim As Boolean OnlySelected = Not tb->Des->SelectedControls.Contains(tb->Des->SelectedControl)
			'If OnlySelected Then SelCount = 1
			For i As Integer = 0 To SelCount - 1
				st = tb->Des->Symbols(tb->Des->SelectedControls.Item(i))
				If st = 0 OrElse st->ReadPropertyFunc = 0 OrElse st->WritePropertyFunc = 0 Then Continue For
				SelFont = st->ReadPropertyFunc(tb->Des->SelectedControls.Item(i), te->Name)
				If SelFont = 0 Then Continue For
				FontName = QWString(st->ReadPropertyFunc(SelFont, "Name"))
				FontColor = QInteger(st->ReadPropertyFunc(SelFont, "Color"))
				FontSize = QInteger(st->ReadPropertyFunc(SelFont, "Size"))
				FontCharset_ = QInteger(st->ReadPropertyFunc(SelFont, "Charset"))
				FontBold = QBoolean(st->ReadPropertyFunc(SelFont, "Bold"))
				FontItalic = QBoolean(st->ReadPropertyFunc(SelFont, "Italic"))
				FontUnderline = QBoolean(st->ReadPropertyFunc(SelFont, "Underline"))
				FontStrikeout = QBoolean(st->ReadPropertyFunc(SelFont, "Strikeout"))
				FontOrientation = QInteger(st->ReadPropertyFunc(SelFont, "Orientation"))
				If fd.Font.Name <> FontName Then FontName = fd.Font.Name: st->WritePropertyFunc(SelFont, "Name", @FontName): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Name")
				If fd.Font.Color <> FontColor Then FontColor = fd.Font.Color: st->WritePropertyFunc(SelFont, "Color", @FontColor): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Color")
				If fd.Font.Size <> FontSize Then FontSize = fd.Font.Size: st->WritePropertyFunc(SelFont, "Size", @FontSize): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Size")
				If fd.Font.CharSet <> FontCharset_ Then FontCharset_ = fd.Font.CharSet: st->WritePropertyFunc(SelFont, "Charset", @FontCharset_): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Charset")
				If fd.Font.Bold <> FontBold Then FontBold = fd.Font.Bold: st->WritePropertyFunc(SelFont, "Bold", @FontBold): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Bold")
				If fd.Font.Italic <> FontItalic Then FontItalic = fd.Font.Italic: st->WritePropertyFunc(SelFont, "Italic", @FontItalic): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Italic")
				If fd.Font.Underline <> FontUnderline Then FontUnderline = fd.Font.Underline: st->WritePropertyFunc(SelFont, "Underline", @FontUnderline): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Underline")
				If fd.Font.StrikeOut <> FontStrikeout Then FontStrikeout = fd.Font.StrikeOut: st->WritePropertyFunc(SelFont, "Strikeout", @FontStrikeout): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Strikeout")
				If fd.Font.Orientation <> FontOrientation Then FontOrientation = fd.Font.Orientation: st->WritePropertyFunc(SelFont, "Orientation", @FontOrientation): ChangeControl(*tb->Des, tb->Des->SelectedControls.Item(i), te->Name & ".Orientation")
			Next
			If st->ToStringFunc Then txtPropertyValue.Text = st->ToStringFunc(SelFont)
			If lvProperties.SelectedItem <> 0 Then lvProperties.SelectedItem->Text(1) = txtPropertyValue.Text
		End If
	Case Else
		Var tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb = 0 OrElse tb->Des = 0 OrElse tb->Des->SelectedControl = 0 Then Exit Sub
		Dim As SymbolsType Ptr st = tb->Des->Symbols(tb->Des->SelectedControl)
		If st = 0 OrElse st->ReadPropertyFunc = 0 OrElse st->WritePropertyFunc = 0 Then Exit Sub
		Dim As ColorDialog cd
		cd.Color = Val(txtPropertyValue.Text)
		If cd.Execute Then
			txtPropertyValue.Text = Str(cd.Color)
			PropertyChanged(txtPropertyValue, txtPropertyValue.Text, False)
		End If
	End Select
End Sub

'txtPropertyValue.BorderStyle = 0
txtPropertyValue.Visible = False
txtPropertyValue.WantReturn = True
#if defined(__USE_GTK__) AndAlso Not defined(__USE_GTK2__)
	Scope
		'Only this editor: the theme gives an entry a minimum height and paddings higher than a row of the
		'list, in the row the entry was cut and its text stood below the text of the row
		Dim As GtkCssProvider Ptr pCss = gtk_css_provider_new()
		Dim As String sCss = "entry { min-height: 0; padding-top: 0; padding-bottom: 0; margin: 0; }"
		#ifdef __USE_GTK4__
			gtk_css_provider_load_from_data(pCss, StrPtr(sCss), -1)
		#else
			gtk_css_provider_load_from_data(pCss, StrPtr(sCss), -1, NULL)
		#endif
		gtk_style_context_add_provider(gtk_widget_get_style_context(txtPropertyValue.Handle), GTK_STYLE_PROVIDER(pCss), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION)
		g_object_unref(pCss)
	End Scope
#endif
txtPropertyValue.OnActivate = @txtPropertyValue_Activate
txtPropertyValue.OnLostFocus = @txtPropertyValue_LostFocus

btnPropertyValue.Visible = False
btnPropertyValue.Text = "..."
btnPropertyValue.OnClick = @btnPropertyValue_Click

cboPropertyValue.OnActivate = @txtPropertyValue_Activate
cboPropertyValue.OnChange = @cboPropertyValue_Change
cboPropertyValue.Left = -1
cboPropertyValue.Top = -2

Sub pnlColor_Paint(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Canvas As My.Sys.Drawing.Canvas)
	Canvas.Brush.Color = Val(txtPropertyValue.Text)
	'	SelectObject(Canvas.Handle, Canvas.Brush.Handle)
	'	Rectangle Canvas.Handle, 0, 0, 12, 12
	Canvas.Rectangle 0, 0, 12, 12
End Sub

pnlColor.SetBounds 3, 2, 12, 12
pnlColor.Visible = False
pnlColor.OnPaint = @pnlColor_Paint

pnlPropertyValue.Visible = False
pnlPropertyValue.Add @cboPropertyValue

'Dim Shared CtrlEdit As Control Ptr
Dim Shared Cpnt As Component Ptr
#ifdef __USE_GTK__
	'The cell of the value of the row in the coordinates of the page that holds pnlPropertyValue. Before this the
	'header was taken as high as a row and a few pixels were added: the editor stood lower than the row
	Sub GetPropertyValueCellRect(Item As TreeListViewItem Ptr, ByRef lpRect As Rect, ByRef RowHeight As Integer)
		Dim As GdkRectangle gdkRect
		Dim As GtkTreePath Ptr TreePath = gtk_tree_model_get_path(GTK_TREE_MODEL(lvProperties.TreeStore), @Item->TreeIter)
		gtk_tree_view_get_cell_area(GTK_TREE_VIEW(lvProperties.Handle), TreePath, lvProperties.Columns.Column(1)->Column, @gdkRect)
		gtk_tree_path_free(TreePath)
		Dim As gint wx, wy, px, py
		gtk_tree_view_convert_bin_window_to_widget_coords(GTK_TREE_VIEW(lvProperties.Handle), gdkRect.x, gdkRect.y, @wx, @wy)
		'pnlPropertyValue is placed in the container that holds also the list
		Dim As GtkWidget Ptr Target = gtk_widget_get_parent(pnlPropertyValue.Handle)
		Do While Target <> 0 AndAlso CInt(Not gtk_widget_is_ancestor(lvProperties.Handle, Target))
			Target = gtk_widget_get_parent(Target)
		Loop
		#ifdef __USE_GTK4__
			Dim As gboolean bTranslated: If Target Then bTranslated = gtk4compat_translate_coordinates(lvProperties.Handle, Target, wx, wy, @px, @py)
		#else
			Dim As gboolean bTranslated: If Target Then bTranslated = gtk_widget_translate_coordinates(lvProperties.Handle, Target, wx, wy, @px, @py)
		#endif
		If Target = 0 OrElse bTranslated = 0 Then px = wx: py = wy + lvProperties.Top
		lpRect = Type(px, py, px + gdkRect.width, py + gdkRect.height)
		RowHeight = gdkRect.height
	End Sub
#endif

Sub lvProperties_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
	Var tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 OrElse tb->Des = 0 OrElse tb->Des->SelectedControl = 0 Then Exit Sub
	Dim As SymbolsType Ptr st = tb->Des->Symbols(tb->Des->SelectedControl)
	If st = 0 OrElse st->ReadPropertyFunc = 0 Then Exit Sub
	Dim As Rect lpRect
	Dim As String PropertyName = GetItemText(Item)
	'Dim As TreeListViewItem Ptr Item = lvProperties.ListItems.Item(ItemIndex)
	'lvProperties.SetFocus
	pnlPropertyValue.Visible = False
	txtPropertyValue.Visible = False
	btnPropertyValue.Visible = False
	cboPropertyValue.Visible = False
	pnlColor.Visible = False
	#ifdef __USE_GTK__
		Dim As Integer RowHeight
		GetPropertyValueCellRect Item, lpRect, RowHeight
	#elseif defined(__USE_WASM__) OrElse defined(__USE_APPLE__)
		'Web: the cell of the selected row (the row of the table, the item is the selected one)
		TableCellRect(lvProperties.Handle, TableGetIndex(lvProperties.Handle), 1, @lpRect)
	#elseif defined(__USE_WIN32_COMPAT__)
		'Android: the cell of the selected row in the ListView; the editors are in the page over it (a ListView has no
		'child views), like on GTK
		TableCellRect(lvProperties.Handle, TableGetIndex(lvProperties.Handle), 1, @lpRect)
		If lpRect.Right > lpRect.Left Then
			lpRect.Left += lvProperties.ScaleX(lvProperties.Left): lpRect.Right += lvProperties.ScaleX(lvProperties.Left)
			lpRect.Top += lvProperties.ScaleY(lvProperties.Top): lpRect.Bottom += lvProperties.ScaleY(lvProperties.Top)
		End If
	#else
		ListView_GetSubItemRect(lvProperties.Handle, Item->GetItemIndex, 1, LVIR_BOUNDS, @lpRect)
	#endif
	Var te = GetPropertyType(WGet(st->ReadPropertyFunc(tb->Des->SelectedControl, "ClassName")), PropertyName)
	If te = 0 Then Exit Sub
	'#ifndef __USE_GTK__
	If LCase(te->TypeName) = "boolean" Then
		'CtrlEdit = @pnlPropertyValue
		cboPropertyValue.Visible = True
		cboPropertyValue.Clear
		cboPropertyValue.AddItem " false"
		cboPropertyValue.AddItem " true"
		bNotChange = True
		cboPropertyValue.ItemIndex = cboPropertyValue.IndexOf(" " & Trim(Item->Text(1)))
	ElseIf LCase(te->TypeName) = "integer" AndAlso CInt(te->EnumTypeName <> "") AndAlso CInt(Globals.Enums.Contains(te->EnumTypeName)) Then
		'CtrlEdit = @pnlPropertyValue
		cboPropertyValue.Visible = True
		cboPropertyValue.Clear
		Var tbi = Cast(TypeElement Ptr, Globals.Enums.Object(Globals.Enums.IndexOf(te->EnumTypeName)))
		If tbi Then
			For i As Integer = 0 To tbi->Elements.Count - 1
				cboPropertyValue.AddItem " " & i & " - " & MP(tbi->Elements.Item(i))
			Next i
			If Val(Item->Text(1)) >= 0 AndAlso Val(Trim(Item->Text(1))) <= tbi->Elements.Count - 1 Then
				bNotChange = True
				cboPropertyValue.ItemIndex = Val(Trim(Item->Text(1)))
			End If
		End If
	ElseIf GetTypeIsPointer(te) AndAlso IsBase(te->TypeName, "My.Sys.Object") Then
		'CtrlEdit = @pnlPropertyValue
		cboPropertyValue.Visible = True
		cboPropertyValue.Clear
		cboPropertyValue.AddItem " " & ML("(None)")
		For i As Integer = 1 To tb->cboClass.Items.Count - 1
			Cpnt = tb->cboClass.Items.Item(i)->Object
			If Cpnt <> 0 Then
				Dim As SymbolsType Ptr st = tb->Des->Symbols(Cpnt)
				If st AndAlso st->ReadPropertyFunc Then
					If CInt(te->EnumTypeName <> "") Then
						If IsBase(WGet(st->ReadPropertyFunc(Cpnt, "ClassName")), Trim(te->EnumTypeName)) Then
							cboPropertyValue.AddItem " " & WGet(st->ReadPropertyFunc(Cpnt, "Name"))
						End If
					ElseIf IsBase(WGet(st->ReadPropertyFunc(Cpnt, "ClassName")), GetOriginalType(WithoutPointers(Trim(te->TypeName)))) Then
						cboPropertyValue.AddItem " " & WGet(st->ReadPropertyFunc(Cpnt, "Name"))
					End If
				End If
			End If
		Next i
		bNotChange = True
		cboPropertyValue.ItemIndex = cboPropertyValue.IndexOf(" " & Item->Text(1))
	Else
		Dim tbi As TypeElement Ptr = 0
		If Comps.Contains(te->TypeName) Then
			tbi = Cast(TypeElement Ptr, Comps.Object(Comps.IndexOf(te->TypeName)))
		ElseIf Globals.Enums.Contains(te->TypeName) Then
			tbi = Cast(TypeElement Ptr, Globals.Enums.Object(Globals.Enums.IndexOf(te->TypeName)))
		End If
		If tbi <> 0 AndAlso tbi->ElementType = E_Enum Then
			'CtrlEdit = @pnlPropertyValue
			cboPropertyValue.Visible = True
			cboPropertyValue.Clear
			For i As Integer = 0 To tbi->Elements.Count - 1
				cboPropertyValue.AddItem " " & i & " - " & MP(tbi->Elements.Item(i))
			Next i
			If Val(Trim(Item->Text(1))) >= 0 AndAlso Val(Trim(Item->Text(1))) <= tbi->Elements.Count - 1 Then
				bNotChange = True
				cboPropertyValue.ItemIndex = Val(Trim(Item->Text(1)))
			End If
		Else
			'CtrlEdit = @txtPropertyValue
			'CtrlEdit->Text = Item->Text(1)
			txtPropertyValue.Text = Item->Text(1)
			txtPropertyValue.Visible = True
		End If
	End If
	Dim As String teTypeName = LCase(te->TypeName)
	pnlPropertyValue.SetBounds pnlPropertyValue.UnScaleX(lpRect.Left), pnlPropertyValue.UnScaleY(lpRect.Top), pnlPropertyValue.UnScaleX(lpRect.Right - lpRect.Left), pnlPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top - 1)
	txtPropertyValue.LeftMargin = 3
	If CInt(teTypeName = "icon") OrElse CInt(teTypeName = "cursor") OrElse CInt(teTypeName = "bitmaptype") OrElse CInt(teTypeName = "graphictype") OrElse CInt(teTypeName = "font") OrElse CInt(EndsWith(LCase(PropertyName), "color")) Then
		btnPropertyValue.SetBounds btnPropertyValue.UnScaleX(lpRect.Right - lpRect.Left) - btnPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top) - 1 - 1, -1, btnPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top) - 1 + 2, btnPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top) - 1 + 2
		txtPropertyValue.SetBounds 0, 0, txtPropertyValue.UnScaleX(lpRect.Right - lpRect.Left) - txtPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top) - 1, txtPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top) - 1
		'CtrlEdit->SetBounds UnScaleX(lpRect.Left), UnScaleY(lpRect.Top), UnScaleX(lpRect.Right - lpRect.Left) - btnPropertyValue.Width + UnScaleX(2), UnScaleY(lpRect.Bottom - lpRect.Top - 1)
		btnPropertyValue.Visible = True
		btnPropertyValue.Tag = te
		If teTypeName = "font" Then
			txtPropertyValue.Tag = st->ReadPropertyFunc(tb->Des->SelectedControl, te->Name)
		ElseIf EndsWith(LCase(PropertyName), "color") Then
			pnlColor.BackColor = Val(Trim(Item->Text(1)))
			pnlColor.Visible = True
			txtPropertyValue.LeftMargin = 16
		End If
	Else
		txtPropertyValue.SetBounds 0, 0, txtPropertyValue.UnScaleX(lpRect.Right - lpRect.Left), txtPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top) - 1
		cboPropertyValue.Width = cboPropertyValue.UnScaleX(lpRect.Right - lpRect.Left) + 2
		'CtrlEdit->SetBounds UnScaleX(lpRect.Left), UnScaleY(lpRect.Top), UnScaleX(lpRect.Right - lpRect.Left), UnScaleY(lpRect.Bottom - lpRect.Top - 1)
	End If
	#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
		'Web, Android: the editors have no frames outside of them like on Windows, they are in the cell (the button is square)
		#ifdef __USE_COCOA__
			'macOS: the panel is the whole cell (no line of the selected row under it), NSPopUpButton has its height
			'(21) in the middle of the cell
			pnlPropertyValue.Height = pnlPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top)
		#endif
		Dim As Integer iCellWidth = pnlPropertyValue.Width, iCellHeight = pnlPropertyValue.Height
		#ifdef __USE_COCOA__
			cboPropertyValue.SetBounds 0, (iCellHeight - 21) \ 2, iCellWidth, 21
			txtPropertyValue.SetBounds 0, 0, iCellWidth, iCellHeight
		#else
			cboPropertyValue.SetBounds 0, 0, iCellWidth, iCellHeight
		#endif
		If btnPropertyValue.Visible Then
			btnPropertyValue.SetBounds iCellWidth - iCellHeight, 0, iCellHeight, iCellHeight
			txtPropertyValue.SetBounds 0, 0, iCellWidth - iCellHeight, iCellHeight
		End If
	#endif
	'If CtrlEdit = @pnlPropertyValue Then cboPropertyValue.Width = UnScaleX(lpRect.Right - lpRect.Left + 2)
	'CtrlEdit->Visible = True
	'The value was not in the list (an empty value): no change came, the next one is of the user
	bNotChange = False
	pnlPropertyValue.Visible = True
	#ifdef __USE_JNI__
		'Android: the editor is in the page of the list, over the list (the Spinner is transparent: the panel under it is
		'the background of the cell like the one of an editor of Windows)
		pnlPropertyValue.BackColor = &hFFFFFF
		pnlPropertyValue.BringToFront
	#elseif defined(__USE_APPLE__)
		'Over the text of the cell (the editors are transparent)
		pnlPropertyValue.BackColor = IIf(g_darkModeEnabled, BGR(30, 30, 30), clWhite)
		pnlPropertyValue.BringToFront
	#endif
	'#endif
	'If te->Comment <> 0 Then
	If LCase(App.CurLanguage) = "default" Then
		txtLabelProperty.TextRTF = "{\urtf1\b " & GetItemText(Item) & "\b0\par " & te->Comment & "}"
	Else
		txtLabelProperty.TextRTF = "{\urtf1\b " & Replace(MC(GetItemText(Item)), !"\r\n", "\b0\par ") & "}"
	End If
	'Else
	'	txtLabelProperty.Text = ""
	'End If
End Sub

Sub lvEvents_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
	Var tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 OrElse tb->Des = 0 OrElse tb->Des->SelectedControl = 0 Then Exit Sub
	Dim As SymbolsType Ptr st = tb->Des->Symbols(tb->Des->SelectedControl)
	If st = 0 OrElse st->ReadPropertyFunc = 0 Then Exit Sub
	Var te = GetPropertyType(WGet(st->ReadPropertyFunc(tb->Des->SelectedControl, "ClassName")), GetItemText(Item))
	'If te = 0 Then Exit Sub
	'If te->Comment <> 0 Then
	If LCase(App.CurLanguage) = "default" Then
		txtLabelEvent.TextRTF = "{\urtf1\b " & Item->Text(0) & "\b0\par " & te->Comment & "}"
	Else
		txtLabelEvent.TextRTF = "{\urtf1\b " & Replace(MC(Item->Text(0)), !"\r\n", "\b0\par ") & "}"
	End If
	'Else
	'	txtLabelEvent.Text = ""
	'End If
End Sub

'Sub lvProperties_ItemDblClick(ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
'    If Item <> 0 Then ClickProperty Item->Index
'End Sub

Sub lvEvents_ItemDblClick(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
	Dim As TabWindow Ptr tb = tabRight.Tag
	If tb = 0 OrElse tb->Des = 0 OrElse tb->Des->SelectedControl = 0 Then Exit Sub
	If Item <> 0 Then FindEvent tb, tb->Des->SelectedControl, Item->Text(0)
End Sub

Sub lvProperties_EndScroll(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView)
	'If CtrlEdit = 0 Then Exit Sub
	If lvProperties.SelectedItem = 0 Then
		'CtrlEdit->Visible = False
		pnlPropertyValue.Visible = False
	Else
		Dim As Rect lpRect
		#ifdef __USE_GTK__
			Dim As Integer RowHeight
			GetPropertyValueCellRect lvProperties.SelectedItem, lpRect, RowHeight
		#elseif defined(__USE_WASM__) OrElse defined(__USE_APPLE__)
			TableCellRect(lvProperties.Handle, TableGetIndex(lvProperties.Handle), 1, @lpRect)
		#elseif defined(__USE_WIN32_COMPAT__)
			lpRect = Type(0, 0, 0, 0)
		#else
			ListView_GetSubItemRect(lvProperties.Handle, lvProperties.SelectedItem->GetItemIndex, 1, LVIR_BOUNDS, @lpRect)
		#endif
		'If lpRect.Top < lpRect.Bottom - lpRect.Top Then
		'    txtPropertyValue.Visible = False
		'Else
		pnlPropertyValue.SetBounds pnlPropertyValue.UnScaleX(lpRect.Left), pnlPropertyValue.UnScaleY(lpRect.Top), pnlPropertyValue.UnScaleX(lpRect.Right - lpRect.Left), pnlPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top - 1)
		#ifdef __USE_COCOA__
			'macOS: the panel is the whole cell (lvProperties_SelectedItemChanged)
			pnlPropertyValue.Height = pnlPropertyValue.UnScaleY(lpRect.Bottom - lpRect.Top)
		#endif
		'CtrlEdit->SetBounds UnScaleX(lpRect.Left), UnScaleY(lpRect.Top), UnScaleX(lpRect.Right - lpRect.Left), UnScaleY(lpRect.Bottom - lpRect.Top - 1)
		#ifdef __USE_GTK__
			If pnlPropertyValue.Top < lvProperties.Top + RowHeight OrElse pnlPropertyValue.Top + pnlPropertyValue.Height > lvProperties.Top + lvProperties.Height Then
				pnlPropertyValue.Visible = False
			Else
				pnlPropertyValue.Visible = True
			End If
		#else
			pnlPropertyValue.Visible = True
		#endif
		'CtrlEdit->Visible = True
		'End If
	End If
End Sub

Dim Shared lvWidth As Integer

Sub lvProperties_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer = -1, NewHeight As Integer = -1)
	lvWidth = lvProperties.Width - 22
	lvProperties.Columns.Column(1)->Width = (lvWidth - 32) / 2
	lvProperties.Columns.Column(0)->Width = lvWidth - (lvWidth - 32) / 2
	txtPropertyValue.Width = (lvWidth - 32) / 2
	pnlPropertyValue.Width = (lvWidth - 32) / 2
	cboPropertyValue.Width = (lvWidth - 32) / 2 + 2
	#ifdef __USE_WASM__
		'Web: the square of the color before the value of a color (lvProperties_DrawItem on Windows) is drawn by the table
		If lvProperties.Handle Then SetAttribute(lvProperties.Handle, "data-colorcolumn", "1")
	#endif
	lvProperties_EndScroll(*Sender.Designer, *Cast(TreeListView Ptr, @Sender))
End Sub

Sub lvEvents_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer = -1, NewHeight As Integer = -1)
	lvWidth = lvEvents.Width - 22
	lvEvents.Columns.Column(0)->Width = lvWidth / 2
	lvEvents.Columns.Column(1)->Width = lvWidth / 2
	'lvEvents_EndScroll(*Cast(ListView Ptr, @Sender))
End Sub

'Sub lvProperties_KeyDown(ByRef Sender As Control, Key As Integer, Shift As Integer)
'    Dim iItem As Integer
'	Dim dwState As Integer
'	Dim iIndent As Integer
'	Dim iIndentChild As Integer
'	' Get the selected item...
'	#IfNDef __USE_GTK__
'		iItem = ListView_GetNextItem(lvProperties.Handle, -1, LVNI_FOCUSED Or LVNI_SELECTED)
'	#EndIf
'	If (iItem <> -1) Then
'    ' Get the item's indent and state values
'	#IfNDef __USE_GTK__
'		dwState = Listview_GetItemStateEx(lvProperties.Handle, iItem, iIndent)
'		Select Case Key
'		  ' ========================================================
'		  ' The right arrow key expands the selected item, then selects the current
'		  ' item's first child
'		  Case VK_RIGHT
'			' If the item is collaped, expanded it, otherwise select
'			' the first child of the selected item (if any)
'			If (dwState = 1) Then
'			  AddChildItems(iItem, iIndent)
'			ElseIf (dwState = 2) Then
'			  If iItem < lvProperties.ListItems.Count - 1 AndAlso lvProperties.ListItems.Item(iItem + 1)->Indent > iIndent Then
'				  ListView_SetItemState(lvProperties.Handle, iItem + 1, LVIS_FOCUSED Or LVIS_SELECTED, LVIS_FOCUSED Or LVIS_SELECTED)
'			  End If
'			  'iItem = ListView_GetRelativeItem(m_hwndLV, iItem, lvriChild)
'			  'If (iItem <> -1) Then Call ListView_SetFocusedItem(lvProperties.Handle, iItem)
'			End If
'		  ' ========================================================
'		  ' The left arrow key collapses the selected item, then selects the current
'		  ' item's parent. The backspace key only selects the current item's parent
'		  Case VK_LEFT, VK_BACK
'			' If vbKeyLeft and the item is expanded, collaped it, otherwise select
'			' the parent of the selected item (if any)
'			If (Key = VK_LEFT) And (dwState = 2) Then
'				RemoveChildItems(iItem, iIndent)
'			Else
'				For i As Integer = iItem To 0 Step -1
'					dwState = Listview_GetItemStateEx(lvProperties.Handle, i, iIndentChild)
'					If iIndentChild < iIndent Then
'						ListView_SetItemState(lvProperties.Handle, i, LVIS_FOCUSED Or LVIS_SELECTED, LVIS_FOCUSED Or LVIS_SELECTED)
'						Exit For
'					End If
'				Next
'	'          iItem = ListView_GetRelativeItem(m_hwndLV, iItem, lvriParent)
'	'          If (iItem <> LVI_NOITEM) Then
'	'            Call ListView_SetFocusedItem(m_hwndLV, iItem)
'	'            Call ListView_EnsureVisible(m_hwndLV, iItem, False)
'	'          End If
'			End If
'		End Select   ' KeyCode
'	#EndIf
'  End If   ' (iItem <> LVI_NOITEM)
'End Sub

Sub lvEvents_KeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Item As TreeListViewItem Ptr)
	
End Sub

Sub lvProperties_KeyPress(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer)
	txtPropertyValue.Text = WChr(Key)
	txtPropertyValue.SetFocus
	txtPropertyValue.SetSel 1, 1
	Key = 0
End Sub

Sub lvProperties_KeyUp(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
	#ifndef __USE_GTK__
		Select Case Key
		Case VK_RETURN: txtPropertyValue.SetFocus
		Case VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_NEXT, VK_PRIOR
		End Select
	#endif
	'Key = 0
End Sub

Sub lvProperties_DrawItem(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr, ItemAction As Integer, ItemState As Integer, ByRef R As My.Sys.Drawing.Rect, ByRef Canvas As My.Sys.Drawing.Canvas)
	#ifndef __USE_GTK__
		If Item = 0 Then Exit Sub
		Dim As ..Rect rc = *Cast(..Rect Ptr, @R)
		rc.Left += Sender.ScaleX(40 + Item->Indent * 16)
		If ItemAction = 17 Then                       'if selected Then
			FillRect Canvas.Handle, @rc, GetSysColorBrush(COLOR_HIGHLIGHT)
			SetBkColor Canvas.Handle, GetSysColor(COLOR_HIGHLIGHT)                    'Set text Background
			SetTextColor Canvas.Handle, GetSysColor(COLOR_HIGHLIGHTTEXT)                'Set text color
			If Sender.SelectedItem = Item AndAlso Sender.Focused Then
				DrawFocusRect Canvas.Handle, @rc  'draw focus rectangle
			End If
			lvProperties_EndScroll(Designer, Sender)
		Else
			If g_darkModeSupported AndAlso g_darkModeEnabled Then
				FillRect Canvas.Handle, @rc, hbrBkgnd
				SetBkColor Canvas.Handle, darkBkColor                    'Set text Background
				SetTextColor Canvas.Handle, darkTextColor                'Set text color
			Else
				FillRect Canvas.Handle, @rc, GetSysColorBrush(COLOR_WINDOW)
				SetBkColor Canvas.Handle, GetSysColor(COLOR_WINDOW)                    'Set text Background
				SetTextColor Canvas.Handle, GetSysColor(COLOR_WINDOWTEXT)                'Set text color
			End If
		End If
		'DRAW TEXT
		Dim zTxt As WString * 64
		Dim iIndent As Integer
		Dim l As Integer
		rc.Top = R.Top + Sender.ScaleX(2)
		For i As Integer = 0 To Sender.Columns.Count - 1
			If i = 1 AndAlso EndsWith(LCase(Item->Text(0)), "color") Then
				Canvas.Brush.Color = Val(Item->Text(1))
				SelectObject(Canvas.Handle, Canvas.Brush.Handle)
				Rectangle Canvas.Handle, rc.Left, R.Top + Sender.ScaleY(2), rc.Left + Sender.ScaleX(13 - 1), R.Top + Sender.ScaleY(1 + 13)
				rc.Left += Sender.ScaleX(13 + 3)
			Else
				rc.Left += Sender.ScaleX(3)
			End If
			rc.Right = l + Sender.ScaleX(Sender.Columns.Column(i)->Width)
			zTxt = Item->Text(i)
			iIndent = Item->Indent
			DrawText Canvas.Handle, @zTxt, Len(zTxt), @rc, DT_END_ELLIPSIS     'Draw text
			'TextOut Canvas.Handle, R.Left + IIf(i = 0, 40, l + 3) + 3 + IIf(i = 0, iIndent * 16, 0), R.Top + 2, @zTxt, Len(zTxt)     'Draw text
			If i = 0 Then
				'DRAW IMAGE
				If Sender.StateImages AndAlso Sender.StateImages->Handle AndAlso Item->State > 0 Then
					ImageList_Draw(Sender.StateImages->Handle, Item->State - 1, Canvas.Handle, R.Left + Sender.ScaleX(iIndent * 16 + 3), R.Top, ILD_TRANSPARENT)
				End If
				If Sender.Images AndAlso Sender.Images->Handle Then
					ImageList_Draw(Sender.Images->Handle, Item->ImageIndex, Canvas.Handle, R.Left + Sender.ScaleX(iIndent * 16 + 24), R.Top, ILD_TRANSPARENT)
				End If
			End If
			l += Sender.ScaleX(Sender.Columns.Column(i)->Width)
			rc.Left = l + Sender.ScaleX(3)
		Next
	#endif
End Sub

imgListStates.Add "Collapsed", "Collapsed"
imgListStates.Add "Expanded", "Expanded"
imgListStates.Add "Property", "Property"
imgListStates.Add "Event", "Event"

lvProperties.Align = DockStyle.alClient
'lvProperties.Sort = ssSortAscending
lvProperties.StateImages = @imgListStates
lvProperties.Images = @imgListStates
'lvProperties.ColumnHeaderHidden = True
lvProperties.Columns.Add ML("Property"), , 70
lvProperties.Columns.Add ML("Value"), , 50, , True
pnlPropertyValue.Add @btnPropertyValue
pnlPropertyValue.Add @txtPropertyValue
pnlPropertyValue.Add @pnlColor
#if Not defined(__USE_GTK__) AndAlso Not defined(__USE_JNI__)
	'lvProperties.Add @txtPropertyValue
	'lvProperties.Add @btnPropertyValue
	lvProperties.Add @pnlPropertyValue
#endif
lvProperties.OwnerDraw = True
lvProperties.OnDrawItem = @lvProperties_DrawItem
lvProperties.OnSelectedItemChanged = @lvProperties_SelectedItemChanged
lvProperties.OnEndScroll = @lvProperties_EndScroll
lvProperties.OnResize = @lvProperties_Resize
'lvProperties.OnMouseDown = @lvProperties_MouseDown
'lvProperties.OnKeyDown = @lvProperties_KeyDown
'lvProperties.OnItemDblClick = @lvProperties_ItemDblClick
lvProperties.OnKeyUp = @lvProperties_KeyUp
lvProperties.OnCellEditing = @lvProperties_CellEditing
lvProperties.OnCellEdited = @lvProperties_CellEdited
lvProperties.OnItemExpanding = @lvProperties_ItemExpanding
lvEvents.Align = DockStyle.alClient
lvEvents.SortOrder = ssSortAscending
lvEvents.Columns.Add ML("Event"), , 70
lvEvents.Columns.Add ML("Value"), , -2
lvEvents.OnSelectedItemChanged = @lvEvents_SelectedItemChanged
lvEvents.OnItemKeyDown = @lvEvents_KeyDown
#ifdef __USE_GTK__
	lvEvents.OnItemActivate = @lvEvents_ItemDblClick
#else
	lvEvents.OnItemDblClick = @lvEvents_ItemDblClick
#endif
lvEvents.OnResize = @lvEvents_Resize
lvEvents.Images = @imgListStates

splProperties.Align = SplitterAlignmentConstants.alBottom

splEvents.Align = SplitterAlignmentConstants.alBottom

txtLabelProperty.Height = Max(8, DefaultFont.Size) / 72 * 96 * 4 + 5
txtLabelProperty.Align = DockStyle.alBottom
txtLabelProperty.Multiline = True
txtLabelProperty.ReadOnly = True
#ifdef __USE_WASM__
	'the face of the page, dark in its dark mode
	txtLabelProperty.BackColor = clBtnFace
#elseif Not defined(__USE_GTK__)
	If Not DarkMode Then
		txtLabelProperty.BackColor = clBtnFace
	End If
#endif
txtLabelProperty.WordWraps = True

txtLabelEvent.Height = Max(8, DefaultFont.Size) / 72 * 96 * 4 + 5
txtLabelEvent.Align = DockStyle.alBottom
txtLabelEvent.Multiline = True
txtLabelEvent.ReadOnly = True
#ifdef __USE_WASM__
	'the face of the page, dark in its dark mode
	txtLabelEvent.BackColor = clBtnFace
#elseif Not defined(__USE_GTK__)
	If Not DarkMode Then
		txtLabelEvent.BackColor = clBtnFace
	End If
#endif
txtLabelEvent.WordWraps = True

Function GetRightClosedStyle As Boolean
	Return Not tabRight.TabPosition = tpTop
End Function

Sub SetRightClosedStyle(Value As Boolean, WithClose As Boolean = True)
	If bClosing Then Exit Sub
	#ifdef __USE_JNI__
		'Android: there is no mouse leaving the panel, the not pinned panel is closed at once
		WithClose = True
	#endif
	bClosing = True
	With *tbRight.Buttons.Item("PinRight")
		If Value Then
			tabRight.TabPosition = tpRight
			.ImageKey = "Pin"
			.Checked = False
			pnlRightPin.Top = PinClosedTop(tabRight)
			pnlRightPin.Left = tabRightWidth - pnlRightPin.Width - PinClosedRightGap(tabRight)
			If WithClose Then CloseRight
		Else
			#ifdef __USE_GTK__
				RightPanelClosed = False
			#endif
			tabRight.TabPosition = tpTop
			tabRight.Width = tabRightWidth
			pnlRight.Width = tabRightWidth
			'pnlRight.RequestAlign
			splRight.Visible = True
			pnlRightPin.Visible = True
			.ImageKey = "Pinned"
			.Checked = True
			pnlRightPin.Top = tabPinTop
			pnlRightPin.Left = tabRightWidth - pnlRightPin.Width - PinRightGap(tabRight)
		End If
	End With
	frmMain.RequestAlign
	bClosing = False
End Sub

Sub tabRight_DblClick(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	SetRightClosedStyle Not GetRightClosedStyle
End Sub

Sub tabRight_SelChange(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewIndex As Integer)
	#ifdef __USE_GTK__
		If tabRight.TabPosition = tpRight And RightPanelClosed Then
	#else
		If tabRight.TabPosition = tpRight And tabRight.SelectedTabIndex <> -1 Then
	#endif
		ShowRight
		'		tabRight.SetFocus
		'		pnlRight.Width = tabRightWidth
		'		pnlRight.RequestAlign
		'		splRight.Visible = True
		'		frmMain.RequestAlign
	End If
End Sub

tvVar.Visible = False
tvVar.Align = DockStyle.alClient
tvGlb.Visible = False
tvGlb.Align = DockStyle.alClient
tvGlb.ContextMenu = @mnuVars

Sub tvPrc_NodeActivate(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Item As TreeNode)
	proc_loc
End Sub

tvPrc.Align = DockStyle.alClient
tvPrc.ContextMenu = @mnuProcedures
tvPrc.OnNodeActivate = @tvPrc_NodeActivate

'The tree of the threads of the Integrated IDE Debugger (its own tree, not a copy)
Sub tvThd_NodeActivate(ByRef Designer As My.Sys.Object, ByRef Sender As TreeView, ByRef Item As TreeNode)
	#ifdef __USE_WINAPI__
		If DbgViewIntegrated AndAlso DbgViewStopped Then thread_loc TreeView_GetSelection(tvThd.Handle)
	#endif
End Sub
tvThd.OnNodeActivate = @tvThd_NodeActivate
tvThd.Visible = False
tvThd.Align = DockStyle.alClient
tvWch.ContextMenu = @mnuWatch
tvWch.Visible = False
tvWch.Align = DockStyle.alClient
tvWch.EditLabels = True
tvWch.Nodes.Add
'The tree views show a copy of the list views of GDB and LLDB with CLI, MI and DAP (DebugView.bas)
For p As Integer = 0 To DBGVIEW_PANELS
	With *DbgViewPanelTree(p)
		.OnNodeExpanding = @DbgViewTree_NodeExpanding
		.OnSelChanged = @DbgViewTree_SelChanged
		.OnBeforeLabelEdit = @DbgViewTree_BeforeLabelEdit
		.OnAfterLabelEdit = @DbgViewTree_AfterLabelEdit
		If p <> dpProcedures Then .OnNodeActivate = @DbgViewTree_NodeActivate
	End With
Next

lvProcedures.Visible = False
lvProcedures.Align = DockStyle.alClient
lvProcedures.ContextMenu = @mnuProcedures
lvProcedures.Columns.Add ML("Procedure"), , 300
lvProcedures.Columns.Add ML("Type"), , 150
lvProcedures.Columns.Add ML("File"), , 300
lvProcedures.Columns.Add ML("Followed"), , 80
lvProcedures.Images = @imgListStates
lvProcedures.StateImages = @imgListStates
lvProcedures.OnItemActivate = @DbgViewList_ItemActivate
lvProcedures.OnItemExpanding = @DbgViewList_ItemExpanding
lvProcedures.OnSelectedItemChanged = @DbgViewList_SelectedItemChanged

Sub lvThreads_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
	If Item = 0 Then Exit Sub
	If DbgViewIntegrated Then
		'The copy of the tree of the Integrated IDE Debugger: its node
		#ifdef __USE_WINAPI__
			If DbgViewStopped AndAlso Item->Tag <> 0 Then thread_loc Cast(HTREEITEM, Item->Tag)
		#endif
		Exit Sub
	End If
	If Val(Item->Text(1)) = 0 Then Exit Sub
	SelectSearchResult(Item->Text(2), Val(Item->Text(1)))
End Sub

lvThreads.Align = DockStyle.alClient
lvThreads.Columns.Add ML("Procedure"), , 500
lvThreads.Columns.Add ML("Line"), , 50
lvThreads.Columns.Add ML("File"), , 500
'lvThreads.StateImages = @imgListStates
lvThreads.Images = @imgListStates
lvThreads.StateImages = @imgListStates
lvThreads.OnItemActivate = @lvThreads_ItemActivate
lvThreads.OnSelectedItemChanged = @DbgViewList_SelectedItemChanged
lvThreads.OnItemExpanding = @DbgViewList_ItemExpanding

Sub tvVar_Message(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef message As Message)
	#ifndef __DBG_MFF_UI__
		Select Case message.Msg
		Case CM_NOTIFY
			Dim tvp As NMTREEVIEW Ptr = Cast(NMTREEVIEW Ptr, message.lParam)
			If tvp <> 0 Then
				Select Case tvp->hdr.code
				Case TVN_ITEMEXPANDING
					var_kids(tvp->itemNew.hItem) 'the lines of the components are added when it is expanded
					UpdateItems(TreeView_GetNextItem(tviewvar, tvp->itemNew.hItem, TVGN_CHILD))
				End Select
			End If
		End Select
	#endif
End Sub

tvVar.ContextMenu = @mnuVars
tvVar.OnMessage = @tvVar_Message

Sub lvVar_ItemExpanding(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
	If DbgViewListExpanding(Sender, Item) Then Exit Sub 'a copy of the tree of the Integrated IDE Debugger
	If Item AndAlso Item->Nodes.Count > 0 AndAlso Item->Nodes.Item(0)->Text(0) = "" Then
		ptabBottom->UpdateLock
		Dim lvItem As TreeListViewItem Ptr
		Dim As WString Ptr p = @Item->Text(1)
		Dim As UString sText
		Dim As Boolean b
		Dim As Integer iCount, Pos1, Pos2
		Item->Nodes.Clear
		For i As Integer = 1 To Len(*p) - 1
			If (*p)[i] = Asc("{") Then
				iCount += 1
				b = True
			ElseIf b AndAlso (*p)[i] = Asc("}") Then
				iCount -= 1
				If iCount = 0 Then b = False
			ElseIf CInt(Not b) AndAlso CInt((*p)[i] = Asc(",") OrElse (*p)[i] = Asc("}")) Then
				Pos1 = InStr(sText, "=")
				If Pos1 > 0 Then
					lvItem = Item->Nodes.Add(Trim(Left(sText, Pos1 - 1)))
				Else
					lvItem = Item->Nodes.Add(Str(Item->Nodes.Count))
				End If
				lvItem->Text(1) = Trim(Mid(sText, Pos1 + 1))
				Pos1 = InStr(sText, "<vtable for ")
				Pos2 = InStr(sText, "+")
				If Pos1 > 0 AndAlso Pos2 > 0 Then
					lvItem->Text(2) = Replace(Mid(sText, Pos1 + 12, Pos2 - Pos1 - 12), "::", ".")
				End If
				If StartsWith(lvItem->Text(1), "{") Then
					lvItem->Nodes.Add
				End If
				sText = ""
				Continue For
			End If
			If (*p)[i] <> 13 AndAlso (*p)[i] <> 10 Then
				sText &= WChr((*p)[i])
			End If
		Next
		'Item->Nodes.Remove 0
		ptabBottom->UpdateUnLock
	End If
End Sub

lvLocals.Align = DockStyle.alClient
lvLocals.ContextMenu = @mnuVars
lvLocals.EditLabels = True
lvLocals.Columns.Add ML("Variable"), , 150
lvLocals.Columns.Add ML("Value"), , 500
lvLocals.Columns.Add ML("Type"), , 500
lvLocals.Columns.Column(1)->Editable = True
'lvLocals.StateImages = @imgListStates
lvLocals.Images = @imgListStates
lvLocals.StateImages = @imgListStates
lvLocals.OnItemExpanding = @lvVar_ItemExpanding
lvLocals.OnCellEditing = @DbgViewList_CellEditing
lvLocals.OnCellEdited = @DbgViewList_CellEdited
lvLocals.OnSelectedItemChanged = @DbgViewList_SelectedItemChanged

lvGlobals.Align = DockStyle.alClient
lvGlobals.ContextMenu = @mnuVars
lvGlobals.EditLabels = True
lvGlobals.Columns.Add ML("Variable"), , 150
lvGlobals.Columns.Add ML("Value"), , 500
lvGlobals.Columns.Add ML("Type"), , 500
lvGlobals.Columns.Column(1)->Editable = True
'lvGlobals.StateImages = @imgListStates
lvGlobals.Images = @imgListStates
lvGlobals.StateImages = @imgListStates
lvGlobals.OnItemExpanding = @lvVar_ItemExpanding
lvGlobals.OnCellEditing = @DbgViewList_CellEditing
lvGlobals.OnCellEdited = @DbgViewList_CellEdited
lvGlobals.OnSelectedItemChanged = @DbgViewList_SelectedItemChanged

Sub lvWatches_CellEditing(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr, ByVal SubItemIndex As Integer, CellEditor As Control Ptr, ByRef Cancel As Boolean)
	If Item = 0 Then Exit Sub
	'The copy of the watches of the Integrated IDE Debugger: the names of the watches (DbgViewEditWatch)
	If DbgViewIntegrated Then
		If SubItemIndex = 1 Then
			'The value (Edit Value)
			DbgViewList_CellEditing Designer, Sender, Item, SubItemIndex, CellEditor, Cancel
		ElseIf SubItemIndex > 0 OrElse Item->ParentItem <> 0 Then
			Cancel = True
		End If
		Exit Sub
	End If
	If SubItemIndex > 0 Then Exit Sub
	If Item->ParentItem > 0 Then
		Cancel = True
	End If
End Sub

Sub lvWatches_CellEdited(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr, ByVal SubItemIndex As Integer, ByRef NewText As WString, ByRef Cancel As Boolean)
	If Item = 0 Then Exit Sub
	If SubItemIndex = 1 Then DbgViewList_CellEdited Designer, Sender, Item, SubItemIndex, NewText, Cancel: Exit Sub 'Edit Value
	If DbgViewIntegrated Then Cancel = True: DbgViewEditWatch Item, NewText: Exit Sub 'the copy of the Integrated IDE Debugger
	If SubItemIndex > 0 Then Exit Sub
	#if Not (defined(__FB_WIN32__) AndAlso defined(__USE_GTK__))
		If NewText = "" Then
			WatchIndex = -1
			If Item->Index <> lvWatches.Nodes.Count - 1 Then
				lvWatches.Nodes.Remove Item->Index
			End If
		Else
			WatchIndex = Item->Index
			command_debug "print " & UCase(NewText)
			If Item->Index = lvWatches.Nodes.Count - 1 Then
				lvWatches.Nodes.Add
			End If
		End If
	#endif
	If lvWatches.Nodes.Count = 1 Then
		tpWatches->Caption = ML("Watches")
	Else
		tpWatches->Caption = ML("Watches") & " (" & Str(lvWatches.Nodes.Count - 1) & " " & ML("Pos") & ")"
	End If
End Sub

lvProblems.ContextMenu = @mnuProblems

lvWatches.Align = DockStyle.alClient
lvWatches.ContextMenu = @mnuVars
lvWatches.EditLabels = True
lvWatches.Columns.Add ML("Variable"), , 150
lvWatches.Columns.Add ML("Value"), , 500
lvWatches.Columns.Add ML("Type"), , 500
lvWatches.Columns.Column(0)->Editable = True
lvWatches.Columns.Column(1)->Editable = True
'lvWatches.StateImages = @imgListStates
lvWatches.Images = @imgListStates
lvWatches.StateImages = @imgListStates
lvWatches.OnItemExpanding = @lvVar_ItemExpanding
lvWatches.OnCellEditing = @lvWatches_CellEditing
lvWatches.OnCellEdited = @lvWatches_CellEdited
lvWatches.OnSelectedItemChanged = @DbgViewList_SelectedItemChanged
lvWatches.OnItemDblClick = @DbgViewWatches_ItemDblClick
lvWatches.OnKeyDown = @DbgViewWatches_KeyDown
lvWatches.Nodes.Add

lvMemory.Align = DockStyle.alClient
lvMemory.ContextMenu = @mnuMemory
lvMemory.OnItemDblClick = @DbgViewMemory_DblClick
lvMemory.Columns.Add ML("Address / delta"), , 150
lvMemory.Columns.Add ML("Ascii value"), , 150
'lvMemory.StateImages = @imgListStates
lvMemory.Images = @imgListStates

Sub lvProfiler_ItemExpanding(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
	If Item AndAlso Item->Nodes.Count = 0 Then 'AndAlso Item->Nodes.Item(0)->Text(0) = "" Then
		ptabBottom->UpdateLock
		Item->Nodes.Clear
		Var Idx = ProfilingFunctions.IndexOf(Item->Text(0))
		Dim As TreeListViewItem Ptr tlvi, parenttlvi
		If Idx > -1 Then
			Dim As ProfilingFunction Ptr pfuncitem, pfunc = ProfilingFunctions.Object(Idx)
			parenttlvi = Item->Nodes.Add(ProfilingFunctions.Item(Idx), , 1)
			parenttlvi->Text(1) = pfunc->Count
			parenttlvi->Text(2) = pfunc->Time
			parenttlvi->Text(3) = pfunc->Total
			parenttlvi->Text(4) = pfunc->Proc
			parenttlvi->Text(5) = pfunc->Mangled
			For i As Integer = 0 To pfunc->Items.Count - 1
				pfuncitem = pfunc->Items.Object(i)
				tlvi = parenttlvi->Nodes.Add(pfunc->Items.Item(i), , 1)
				tlvi->Text(1) = pfuncitem->Count
				tlvi->Text(2) = pfuncitem->Time
				tlvi->Text(3) = pfuncitem->Total
				tlvi->Text(4) = pfuncitem->Proc
				tlvi->Text(5) = pfuncitem->Mangled
				'tlvi->Nodes.Add
			Next
		End If
		ptabBottom->UpdateUnLock
	End If
End Sub

Sub lvProfiler_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As TreeListView, ByRef Item As TreeListViewItem Ptr)
	If Item = 0 Then Exit Sub
	Dim As String ItemText = Item->Text(0), FuncName
	Var Pos1 = InStr(ItemText, "(")
	If Pos1 > 0 Then ItemText = Left(ItemText, Pos1 - 1)
	Pos1 = InStr(ItemText, " [")
	If Pos1 > 0 Then ItemText = Left(ItemText, Pos1 - 1)
	Pos1 = InStrRev(ItemText, ".")
	If Pos1 > 0 Then
		FuncName = Mid(ItemText, Pos1 + 1)
	Else
		FuncName = ItemText
	End If
	Dim As TypeElement Ptr te
	Dim As Boolean bFinded
	Var Idx = pGlobalTypeProcedures->IndexOf(FuncName)
	If Idx <> -1 Then
		For i As Integer = Idx To pGlobalTypeProcedures->Count - 1
			If UCase(pGlobalTypeProcedures->Item(i)) <> UCase(FuncName) Then Exit For
			te = pGlobalTypeProcedures->Object(i)
			If UCase(te->FullName) = UCase(ItemText) Then
				bFinded = True
				Exit For
			End If
		Next
	End If
	If Not bFinded Then
		Var Idx = pGlobalFunctions->IndexOf(FuncName)
		If Idx <> -1 Then
			For i As Integer = Idx To pGlobalFunctions->Count - 1
				If UCase(pGlobalFunctions->Item(i)) <> UCase(FuncName) Then Exit For
				te = pGlobalFunctions->Object(i)
				If UCase(te->FullName) = UCase(ItemText) Then
					bFinded = True
					If Not te->Declaration Then Exit For
				End If
			Next
		End If
	End If
	If bFinded Then
		SelectSearchResult(te->FileName, te->StartLine + 2, 0, 0)
	End If
End Sub

lvProfiler.Align = DockStyle.alClient
lvProfiler.OwnerData = True
lvProfiler.Columns.Add ML("Function"), , 500
lvProfiler.Columns.Add ML("Count"), , 100, ColumnFormat.cfRight
lvProfiler.Columns.Add ML("Time"), , 100, ColumnFormat.cfRight
lvProfiler.Columns.Add ML("Total, %"), , 100, ColumnFormat.cfRight
lvProfiler.Columns.Add ML("Proc, %"), , 100, ColumnFormat.cfRight
lvProfiler.Columns.Add ML("Mangled"), , 500
lvProfiler.StateImages = @imgListStates
lvProfiler.Images = @imgListStates
lvProfiler.OnItemExpanding = @lvProfiler_ItemExpanding
lvProfiler.OnItemActivate = @lvProfiler_ItemActivate

Sub tabRight_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	#ifdef __USE_GTK__
		If tabRight.TabPosition = tpRight And RightPanelClosed Then
	#else
		If tabRight.TabPosition = tpRight And pnlRight.Width = 30 Then
	#endif
		ShowRight
		'		tabRight.SetFocus
		'		pnlRight.Width = tabRightWidth
		'		pnlRight.RequestAlign
		'		splRight.Visible = True
		'		frmMain.RequestAlign
	End If
End Sub

Sub pnlRight_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer = -1, NewHeight As Integer = -1)
	If tabRight.TabCount = 0 Then
		tabRightWidth = NewWidth
	Else
		#ifdef __USE_GTK__
			If Not RightPanelClosed Then tabRightWidth = NewWidth: tabRight.SetBounds(0, 0, tabRightWidth, NewHeight)
		#else
			If tabRight.SelectedTabIndex <> -1 Then tabRightWidth = tabRight.Width: If GetRightClosedStyle Then pnlRightPin.Left = tabRightWidth - pnlRightPin.Width - PinClosedRightGap(tabRight)
		#endif
	End If
End Sub

pnlRight.Align = DockStyle.alRight
pnlRight.Width = tabRightWidth
pnlRight.OnResize = @pnlRight_Resize

tabRight.Name = "tabRight"
tabRight.GroupName = "ToolWindow"
tabRight.Width = tabRightWidth
#ifdef __USE_GTK__
	tabRight.Align = DockStyle.alRight
#else
	tabRight.Align = DockStyle.alClient
#endif
tabRight.OnClick = @tabRight_Click
tabRight.OnDblClick = @tabRight_DblClick
tabRight.OnSelChange = @tabRight_SelChange
tabRight.Detachable = True
tabRight.Reorderable = True
'tabRight.TabPosition = tpRight
tpProperties = AddToTabControl(ML("Properties"), "Properties", "tabRight", 0)
tpProperties->Add @tbProperties
tpProperties->Add @txtLabelProperty
tpProperties->Add @splProperties
tpProperties->Add @lvProperties
tpEvents = AddToTabControl(ML("Events"), "Events", "tabRight", 1)
tpEvents->Add @tbEvents
tpEvents->Add @txtLabelEvent
tpEvents->Add @splEvents
tpEvents->Add @lvEvents
pnlRight.Add @tabRight
#if defined(__USE_GTK__) OrElse defined(__USE_JNI__)
	'GTK, Android: the editor of the value is in the page over the list (the list has no child controls)
	tpProperties->Add @pnlPropertyValue
#endif

#ifdef __USE_GTK__
	#ifndef __USE_GTK2__
		Function OverlayRight_get_child_position(self As GtkOverlay Ptr, widget As GtkWidget Ptr, allocation As GdkRectangle Ptr, user_data As Any Ptr) As Boolean
			Dim As gint x, y, x1, y1
			Dim As Control Ptr tb = IIf(tabRight.SelectedTab = tpProperties, @tbProperties, @tbEvents)
			#ifdef __USE_GTK4__
				gtk4compat_translate_coordinates(tb->Handle, pnlRight.Handle, pnlRight.ScaleX(pnlRight.Width), 0, @x, @y)
			#else
				gtk_widget_translate_coordinates(tb->Handle, pnlRight.Handle, pnlRight.ScaleX(pnlRight.Width), 0, @x, @y)
			#endif
			Dim As Control Ptr lv = IIf(tabRight.SelectedTab = tpProperties, @lvProperties, @lvEvents)
			#ifdef __USE_GTK4__
				gtk4compat_translate_coordinates(lv->Handle, pnlRight.Handle, lv->ScaleX(lv->Width), 0, @x1, @y1)
			#else
				gtk_widget_translate_coordinates(lv->Handle, pnlRight.Handle, lv->ScaleX(lv->Width), 0, @x1, @y1)
			#endif
			#ifdef __USE_GTK4__
				Dim As Integer Margin
				PinOverlayPlace tbRight, tb, x - IIf(tabRight.TabPosition = TabPosition.tpRight, pnlRight.ScaleX(pnlRight.Width) - x1 + 1, 0), y, allocation, Margin
				If tbProperties.ExtraMargins.Right <> Margin Then tbProperties.ExtraMargins.Right = Margin
				If tbEvents.ExtraMargins.Right <> Margin Then tbEvents.ExtraMargins.Right = Margin
			#else
				tbRight.Width = tbRight.Buttons.Item(0)->Width + tbRight.Height - tbRight.Buttons.Item(0)->Height
				tbProperties.ExtraMargins.Right = tbRight.Width - 10
				tbEvents.ExtraMargins.Right = tbRight.Width - 10
				allocation->x = x - tbRight.ScaleX(tbRight.Width) - IIf(tabRight.TabPosition = TabPosition.tpRight, pnlRight.ScaleX(pnlRight.Width) - x1 + 1, 0)
				allocation->y = y
				allocation->width = tbRight.ScaleX(tbRight.Width)
				allocation->height = tbRight.ScaleY(tbRight.Height)
			#endif
			Return True
		End Function
	#endif
#endif
pnlRightPin.Anchor.Right = AnchorStyle.asAnchor
pnlRightPin.Top = tabPinTop
pnlRightPin.Width = tbRight.Width
pnlRightPin.Left = tabRightWidth - pnlRightPin.Width - PinRightGap(tabRight)
pnlRightPin.Height = tbRight.Height
pnlRightPin.Parent = @pnlRight
#ifdef __USE_GTK__
	#ifndef __USE_GTK2__
		Dim As GtkWidget Ptr overlayRight = gtk_overlay_new()
		gtk_container_add(GTK_CONTAINER(overlayRight), pnlRight.Handle)
		g_object_ref(pnlRightPin.Handle)
		gtk_container_remove(GTK_CONTAINER(pnlRight.Handle), pnlRightPin.Handle)
		gtk_overlay_add_overlay(GTK_OVERLAY(overlayRight), pnlRightPin.Handle)
		g_signal_connect(overlayRight, "get-child-position", G_CALLBACK(@OverlayRight_get_child_position), @pnlRight)
		pnlRight.WriteProperty("overlaywidget", overlayRight)
	#endif
#endif
'pnlRight.Width = 153
'pnlRight.Align = 2
'pnlRight.AddRange 1, @tabRight

Function SetVisibleToTreeListViewItem(Sender As TreeListView, Node As TreeListViewItem Ptr, ByRef SearchText As WString) As Boolean
	Dim As Boolean bVisible
	If Node->Nodes.Count > 0 Then
		If SearchText = "" Then
			Node->Collapse
		Else
			Node->Expand
		End If
	End If
	For i As Integer = 0 To Node->Nodes.Count - 1
		If SetVisibleToTreeListViewItem(Sender, Node->Nodes.Item(i), SearchText) Then
			bVisible = True
		End If
	Next
	If Not bVisible Then
		bVisible = SearchText = "" OrElse InStr(LCase(Node->Text(0)), SearchText) > 0
	End If
	Node->Visible = bVisible
	Return bVisible
End Function

Sub txtProperties_Change(ByRef Designer As My.Sys.Object, Sender As TextBox)
	tabRight.UpdateLock
	Dim As UString SearchText = Trim(LCase(txtProperties.Text))
	For i As Integer = 0 To lvProperties.Nodes.Count - 1
		SetVisibleToTreeListViewItem(lvProperties, lvProperties.Nodes.Item(i), SearchText)
	Next
	tabRight.UpdateUnLock
End Sub

Sub txtEvents_Change(ByRef Designer As My.Sys.Object, Sender As TextBox)
	tabRight.UpdateLock
	Dim As UString SearchText = Trim(LCase(txtEvents.Text))
	For i As Integer = 0 To lvEvents.Nodes.Count - 1
		SetVisibleToTreeListViewItem(lvEvents, lvEvents.Nodes.Item(i), SearchText)
	Next
	tabRight.UpdateUnLock
End Sub

txtProperties.OnChange = @txtProperties_Change

txtEvents.OnChange = @txtEvents_Change

'ptabCode->Images.AddIcon bmp

Sub tabCode_SelChange(ByRef Designer As My.Sys.Object, ByRef Sender As TabControl, newIndex As Integer)
	'Static tbOld As TabWindow Ptr
	If newIndex = -1 Then Exit Sub
	Dim tb As TabWindow Ptr = Cast(TabWindow Ptr, Sender.Tab(newIndex))
	If tb = 0 Then tbFormat.Visible = False: Exit Sub
	'If tb = tbOld Then Exit Sub
	'	pLocalTypes = @tb->Types
	'	pLocalEnums = @tb->Enums
	'	pLocalProcedures = @tb->Procedures
	'	pLocalFunctions = @tb->Functions
	'	pLocalFunctionsOthers = @tb->FunctionsOthers
	'	pLocalArgs = @tb->Args
	If tb->tn Then tb->tn->SelectItem
	For i As Integer = 3 To miWindow->Count - 1
		If miWindow->Item(i) > 0 AndAlso tb->mi > 0 Then miWindow->Item(i)->Checked = miWindow->Item(i) = tb->mi
	Next
	If tb->Des <> 0 Then
		miLockControls->Checked = tb->Des->LockControls
	End If
	'If tbOld AndAlso tb = tbOld Then Exit Sub
	'If tbOld > 0 Then
	'	tbOld->lvPropertyWidth = tabRightWidth
	'	tbOld->FindFormPosiLeft = pfFind->Left
	'	tbOld->FindFormPosiTop = pfFind->Top
	'End If
	If tb > 0 Then
		'tabRightWidth = tb->lvPropertyWidth
		If tb->FindFormPosiLeft > 0 Then pfFind->Left = tb->FindFormPosiLeft
		If tb->FindFormPosiTop > 0 Then pfFind->Top = tb->FindFormPosiTop
	End If
	#ifndef __USE_GTK__
		For i As Integer = 0 To sourcenb
			If EqualPaths(tb->FileName, source(i)) Then shwtab = i: Exit For
		Next
	#endif
	MouseHoverTimerVal = Timer
	If pfFind->cboFindRange.ItemIndex <> 2 Then
		WLet(gSearchSave, "")
	End If
	If frmMain.ActiveControl <> tb And frmMain.ActiveControl <> @tb->txtCode Then tb->txtCode.SetFocus
	txtLabelProperty.Text = ""
	txtLabelEvent.Text = ""
	pnlPropertyValue.Visible = False
	If tb->cboClass.Items.Count > 1 Then
		tb->FillAllProperties
		'tpProperties->SelectTab
		miForm->Enabled = True
		miCodeAndForm->Enabled = True
		miGotoCodeForm->Enabled = True
		tb->tbrTop.Buttons.Item("Form")->Enabled = True
		tb->tbrTop.Buttons.Item("CodeAndForm")->Enabled = True
	Else
		lvProperties.Nodes.Clear
		lvEvents.Nodes.Clear
		miForm->Enabled = False
		miCodeAndForm->Enabled = False
		miGotoCodeForm->Enabled = False
		tb->tbrTop.Buttons.Item("Form")->Enabled = False
		tb->tbrTop.Buttons.Item("CodeAndForm")->Enabled = False
		tb->tbrTop.Buttons.Item("Code")->Checked = True: tbrTop_ButtonClick *tb->tbrTop.Designer, tb->tbrTop, *tb->tbrTop.Buttons.Item("Code")
		'SetRightClosedStyle True, True
	End If
	tb->UpdateMainCaption
	ChangeFileEncoding tb->FileEncoding
	ChangeNewLineType tb->NewLineType
End Sub

Sub tabCode_SelChanging(ByRef Designer As My.Sys.Object, ByRef Sender As TabControl, ByRef Cancel As Boolean)
	Dim tbOld As TabWindow Ptr = Cast(TabWindow Ptr, Sender.SelectedTab)
	If tbOld = 0 Then Exit Sub
	tbOld->lvPropertyWidth = tabRightWidth
	tbOld->FindFormPosiLeft = pfFind->Left
	tbOld->FindFormPosiTop = pfFind->Top
End Sub

Var ptabPanel = _New(TabPanel)
ptabPanel->Align = DockStyle.alClient
TabPanels.Add ptabPanel
ptabCode = @ptabPanel->tabCode

txtOutput.Name = "txtOutput"
txtOutput.Align = DockStyle.alClient
txtOutput.Multiline = True
txtOutput.ScrollBars = ScrollBarsType.Both
txtOutput.OnDblClick = @txtOutput_DblClick

Sub txtImmediate_KeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
	Dim As Integer iLine = txtImmediate.GetLineFromCharIndex(txtImmediate.SelStart)
	Dim As WString Ptr sLine ' = @txtImmediate.Lines(iLine) '  for got wrong value
	Dim bCtrl As Boolean
	#ifdef __USE_GTK__
		bCtrl = Shift And GDK_CONTROL_MASK
	#else
		bCtrl = GetKeyState(VK_CONTROL) And 8000
	#endif
	WLet(sLine, txtImmediate.Lines(iLine))
	If CInt(Not bCtrl) AndAlso CInt(WGet(sLine) <> "") AndAlso CInt(Not StartsWith(Trim(WGet(sLine)),"'")) Then
		If Key = Keys.Key_Enter Then
			Dim As String TempFolder = GetUserTempPath()
			If TempFolder = "" Then Exit Sub
			SaveAll
			Dim As Integer Fn = FreeFile_
			Open TempFolder & "/FBTemp.bas" For Output Encoding "utf-8" As #Fn
			'Print #Fn, "#Include Once " + Chr(34) + "mff/SysUtils.bas"+Chr(34)
			For i As Integer =0 To iLine
				If StartsWith(Trim(LCase(txtImmediate.Lines(i))),"import ") Then Print #Fn, Mid(Trim(txtImmediate.Lines(i)),7)
			Next
			Print #Fn, "#include once ""mff/UString.bi""" ' for ToUtf8: Str loses the characters, which are not in the ANSI code page
			If CInt(StartsWith(Trim(*sLine),"?")) Then  '
				Print #Fn, "Print ToUtf8(WStr(" & Trim(Mid(Trim(*sLine), 2)) & "))"
			ElseIf CInt(StartsWith(Trim(LCase(*sLine)),"print ")) Then
				Print #Fn, "Print ToUtf8(WStr(" & Trim(Mid(Trim(*sLine), 6)) & "))"
			Else
				Print #Fn, "Print ToUtf8(WStr(" & Trim(*sLine) & "))"
			End If
			CloseFile_(Fn)
			Dim As WString Ptr FbcExe, ExeName
			If tbt32Bit->Checked Then
				WLet(FbcExe, GetFullPath(*Compiler32Path))
			Else
				WLet(FbcExe, GetFullPath(*Compiler64Path))
			End If
			PipeCmd "", """" & *FbcExe & """" & GetFbcArchOption(*FbcExe, "", tbt32Bit->Checked) & " -b """ & TempFolder & "/FBTemp.bas"" -i """ & ExePath & "/" & *MFFPath & """ > """ & TempFolder & "/Compile1.log"" 2> """ & TempFolder & "/Compile2.log"""
			Dim As WString Ptr LogText
			Dim Buff As WString * 2048 ' for V1.07 Line Input not working fine
			Dim As WString Ptr ErrFileName, ErrTitle
			Dim As Integer nLen, nLen2
			WLet(LogText, "")
			Fn = FreeFile_
			Dim Result As Integer=-1 '
			Result = Open(TempFolder & "/Compile1.log" For Input As #Fn)
			If Result <> 0 Then Result = Open(TempFolder & "/Compile1.log" For Input Encoding "utf-16" As #Fn)
			If Result <> 0 Then Result = Open(TempFolder & "/Compile1.log" For Input Encoding "utf-32" As #Fn)
			If Result <> 0 Then Result =  Open(TempFolder & "/Compile1.log" For Input Encoding "utf-8" As #Fn)
			If Result = 0 Then
				While Not EOF(Fn)
					Line Input #Fn, Buff
					SplitError(Trim(Buff), ErrFileName, ErrTitle, iLine)
					WAdd(LogText, *ErrTitle & !"\r")
				Wend
			Else
				MsgBox ML("Open file failure!") & Chr(13, 10) & "  " & TempFolder & "/Compile1.log"
			End If
			CloseFile_(Fn)
			Fn = FreeFile_
			Result =-1
			Result = Open(TempFolder & "/Compile2.log" For Input Encoding "utf-8" As #Fn)
			If Result <> 0 Then Result = Open(TempFolder & "/Compile2.log" For Input Encoding "utf-16" As #Fn)
			If Result <> 0 Then Result = Open(TempFolder & "/Compile2.log" For Input Encoding "utf-32" As #Fn)
			If Result <> 0 Then Result = Open(TempFolder & "/Compile2.log" For Input As #Fn)
			If Result = 0 Then
				While Not EOF(Fn)
					Line Input #Fn, Buff
					SplitError(Trim(Buff), ErrFileName, ErrTitle, iLine)
					WAdd(LogText, Trim(Buff) & !"\r")
				Wend
			Else
				MsgBox ML("Open file failure!") & Chr(13, 10) & "  " & TempFolder & "/debug_compil2.log"
			End If
			CloseFile_(Fn)
			Key = 0
			If WGet(LogText) <> "" Then
				MsgBox !"Compile error:\r\r" & *LogText, , mtWarning
			Else
				#ifdef __USE_GTK__
					WLet(ExeName, TempFolder & "/FBTemp")
				#else
					WLet(ExeName, TempFolder & "\FBTemp.exe") ' > output.txt
				#endif
				PipeCmd "", """" & *ExeName & """"
				Fn = FreeFile_
				If Open Pipe("""" & *ExeName & """" For Input As #Fn) = 0 Then ' Encoding has no effect on a pipe
					Dim As Integer i
					Dim As String sBuff
					Dim As WString Ptr pBuff
					While Not EOF(Fn)
						Line Input #Fn, sBuff
						pBuff = 0
						If sBuff <> "" Then pBuff = FromUtf8(StrPtr(sBuff))
						i = txtImmediate.GetCharIndexFromLine(iLine) + txtImmediate.GetLineLength(iLine)
						txtImmediate.SetSel i, i
						txtImmediate.SelText = WChr(13,10) + Trim(WGet(pBuff))
						WDeAllocate(pBuff)
						ptabBottom->Update
						txtImmediate.Update
						frmMain.Update
					Wend
				Else
					MsgBox ML("Open file failure!") & Chr(13,10) & "  " & *ExeName
				End If
				CloseFile_(Fn)
				Kill *ExeName
			End If
			WDeAllocate(FbcExe)
			WDeAllocate(ExeName)
			WDeAllocate(LogText)
			WDeAllocate(ErrFileName)
			WDeAllocate(ErrTitle)
		End If
	End If
	WDeAllocate(sLine) '
	'If Not EndsWith(txtImmediate.Text, !"\r") Then txtImmediate.Text &= !"\r"
End Sub

txtImmediate.Align = DockStyle.alClient
txtImmediate.Multiline = True
txtImmediate.ScrollBars = ScrollBarsType.Both
txtImmediate.OnKeyDown = @txtImmediate_KeyDown
'
'txtImmediate.BackColor = NormalText.Background
'txtImmediate.Font.Color = NormalText.Foreground
txtImmediate.Text = "import #Include Once " + Chr(34) + "mff" + Slash + "SysUtils.bas" + Chr(34) & Chr(13, 10) & Chr(13, 10)
txtImmediate.SetSel txtImmediate.GetTextLength, txtImmediate.GetTextLength

Sub txtChangeLog_KeyDown(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer, Shift As Integer)
	Dim bCtrl As Boolean
	#ifdef __USE_GTK__
		bCtrl = Shift And GDK_CONTROL_MASK
	#else
		bCtrl = GetKeyState(VK_CONTROL) And 8000
	#endif
	If CInt(Not bCtrl) OrElse Shift <> 1 Then mChangeLogEdited = True
	If CInt(bCtrl) And Key =13 Then
		txtChangeLog.SelText = __DATE_ISO__ & " " & Time & !"\t" & !"\t"  'Format(Now, "yyyy/mm/dd hh:mm:ss") & !"\t" & !"\t"
		mChangeLogEdited = True
	ElseIf CInt(bCtrl) And Shift And (Key =108 Or Key =76) Then
		Dim As TabWindow Ptr tb= Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb <> 0 Then
			Dim As WString Ptr sTmp
			WLet(sTmp, " {" & Replace(tb->Caption, "*", ""))
			WAdd(sTmp, "|" & tb->cboFunction.Text & " Ln" & Val(Trim(Replace(pstBar->Panels[1]->Caption, ML("Row"), ""))) & "}")
			txtChangeLog.SelText = *sTmp
			WDeAllocate(sTmp)
			mChangeLogEdited = True
		End If
	ElseIf CInt(bCtrl) And Shift And (Key =99 Or Key =67) Then 'Ctrl+Shift+C
		Dim As TabWindow Ptr tb= Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb <> 0 Then
			Dim As WString Ptr txtChangeLogText =@txtChangeLog.Text
			Dim As Integer LStart = InStr(*txtChangeLogText, "{" & Replace(tb->Caption,"*",""))
			If LStart > 0 Then
				Dim As Integer LEnd = InStr(LStart,*txtChangeLogText, "|" & tb->cboFunction.Text)
				If LEnd > 0 Then LStart = LEnd
				txtChangeLog.SelStart = LStart
				txtChangeLog.SelEnd = LStart
				txtChangeLog.ScrollToCaret
			End If
		End If
	End If
End Sub
Sub txtChangeLog_DblClick(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	Dim As WString Ptr txtChangeLogText =@txtChangeLog.Text
	Dim As Integer LStart = txtChangeLog.SelStart
	Dim As Integer LEnd = InStr(LStart,*txtChangeLogText,"}")
	If LEnd < 1 Then Exit Sub
	Dim As WString Ptr FSelText
	LStart = InStrRev(*txtChangeLogText, "{", LEnd)
	LStart = Max(1,LStart)
	If LEnd > LStart Then
		Dim As WString * 255 CodeFileName = Mid(*txtChangeLogText, LStart, LEnd - LStart + 1)
		If Trim(CodeFileName) = "" Then Exit Sub
		Dim As Integer iPos = InStrRev(CodeFileName, " ")
		If iPos > 0 Then
			Dim As Integer iLine = Val(Mid(CodeFileName, iPos + 3))
			Dim As Integer iPos1 = InStr(iPos + 3, CodeFileName, Any !" }")
			'Clipboard.SetAsText Mid(CodeFileName,iPos+1,iPos1-ipos-1)
			'' Will Search With find Function
			'pfFind->txtFind.Text = Mid(CodeFileName,iPos+1,iPos1-ipos-1)
			Dim As Integer iPos2 = InStr(CodeFileName, "|")
			If iPos2 <= 0 Then Exit Sub
			Dim tn2 As TreeNode Ptr = FileNameInTreeNode(MainNode->Tag, Mid(CodeFileName, 2, iPos2 - 2))
			If tn2 = 0 Then Exit Sub
			If tn2->Tag <> 0 Then SelectError(*Cast(ExplorerElement Ptr, tn2->Tag)->FileName, iLine)
		End If
	End If
End Sub
'mChangeLogEdited
txtChangeLog.Align = DockStyle.alClient
txtChangeLog.Multiline = True
txtChangeLog.ScrollBars = ScrollBarsType.Both
txtChangeLog.OnKeyDown = @txtChangeLog_KeyDown
txtChangeLog.OnDblClick = @txtChangeLog_DblClick

Sub lvToDo_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByVal itemIndex As Integer)
	Dim Item As ListViewItem Ptr = lvToDo.ListItems.Item(itemIndex)
	SelectSearchResult(Item->Text(3), Val(Item->Text(1)), Val(Item->Text(2)), Len(lvToDo.Text), Item->Tag)
End Sub

lvToDo.Images = @imgList
'lvToDo.StateImages = @imgList
lvToDo.SmallImages = @imgList
lvToDo.Align = DockStyle.alClient
lvToDo.Columns.Add ML("Content"), , 500, cfLeft
lvToDo.Columns.Add ML("Line"), , 50, cfRight
lvToDo.Columns.Add ML("Column"), , 50, cfRight
lvToDo.Columns.Add ML("File"), , 700, cfLeft
lvToDo.OnItemActivate = @lvToDo_ItemActivate

Sub lvProblems_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByVal itemIndex As Integer)
	Dim Item As ListViewItem Ptr = lvProblems.ListItems.Item(itemIndex)
	SelectError(GetFullPath(Item->Text(2)), Val(Item->Text(1)), Item->Tag)
End Sub

'Sub lvErrors_KeyDown(ByRef Sender As Control, Key As Integer,Shift As Integer)
'    #IfNDef __USE_GTK__
'		If Key = VK_Return Then
'			Dim lvi As ListViewItem Ptr = lvErrors.SelectedItem
'			If lvi <> 0 Then lvErrors_ItemDblClick Sender, *lvi
'		End If
'	#EndIf
'End Sub

lvProblems.Images = @imgList
'lvErrors.StateImages = @imgList
lvProblems.SmallImages = @imgList
lvProblems.Align = DockStyle.alClient
lvProblems.Columns.Add ML("Content"), , 500, cfLeft
lvProblems.Columns.Add ML("Line"), , 50, cfRight
lvProblems.Columns.Add ML("File"), , 700, cfLeft
lvProblems.OnItemActivate = @lvProblems_ItemActivate
'lvProblems.OnKeyDown = @lvErrors_KeyDown

Sub lvSuggestions_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByVal itemIndex As Integer)
	Dim Item As ListViewItem Ptr = lvSuggestions.ListItems.Item(itemIndex)
	SelectSearchResult(Item->Text(3), Val(Item->Text(1)), Val(Item->Text(2)), Len(lvSuggestions.Text), Item->Tag)
End Sub

lvSuggestions.Images = @imgList
'lvErrors.StateImages = @imgList
lvSuggestions.SmallImages = @imgList
lvSuggestions.Align = DockStyle.alClient
lvSuggestions.Columns.Add ML("Content"), , 500, cfLeft
lvSuggestions.Columns.Add ML("Line"), , 50, cfRight
lvSuggestions.Columns.Add ML("Column"), , 50, cfRight
lvSuggestions.Columns.Add ML("File"), , 700, cfLeft
lvSuggestions.Columns.Add ML("Project"), , 500, cfLeft
lvSuggestions.OnItemActivate = @lvSuggestions_ItemActivate

Sub lvSearch_ItemActivate(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByVal itemIndex As Integer)
	Dim Item As ListViewItem Ptr = lvSearch.ListItems.Item(itemIndex)
	gSearchItemIndex = itemIndex
	SelectSearchResult(Item->Text(3), Val(Item->Text(1)), Val(Item->Text(2)), Len(lvSearch.Text), Item->Tag)
	If pfFind->Visible Then 'David Change
		pfFind->Caption = ML("Find")+": " + WStr(gSearchItemIndex+1) + " of " + WStr(lvSearch.ListItems.Count)
	End If
End Sub

'Sub lvSearch_KeyDown(ByRef Sender As Control, Key As Integer,Shift As Integer)
'    #IfNDef __USE_GTK__
'		If Key = VK_Return Then
'			Dim lvi As ListViewItem Ptr = lvSearch.SelectedItem
'			If lvi <> 0 Then lvSearch_ItemDblClick Sender, *lvi
'		End If
'	#EndIf
'End Sub

lvSearch.Align = DockStyle.alClient
lvSearch.Columns.Add ML("Line Text"), , 500, cfLeft
lvSearch.Columns.Add ML("Line"), , 50, cfRight
lvSearch.Columns.Add ML("Column"), , 50, cfRight
lvSearch.Columns.Add ML("File"), , 700, cfLeft
lvSearch.OnItemActivate = @lvSearch_ItemActivate
'lvSearch.OnKeyDown = @lvSearch_KeyDown

Sub RestoreStatusText
	pstBar->Panels[0]->Caption = ML("Press F1 for get more information")
End Sub

Function GetBottomClosedStyle As Boolean
	Return Not ptabBottom->TabPosition = tpTop
End Function

Sub SetBottomClosedStyle(Value As Boolean, WithClose As Boolean = True)
	If bClosing Then Exit Sub
	#ifdef __USE_JNI__
		'Android: there is no mouse leaving the panel, the not pinned panel is closed at once
		WithClose = True
	#endif
	bClosing = True
	With *tbBottom.Buttons.Item("PinBottom")
		If Value Then
			ptabBottom->TabPosition = tpBottom
			'			ptabBottom->SelectedTabIndex = -1
			'			#ifdef __USE_GTK__
			'				pnlBottom.Height = 25
			'			#else
			'				pnlBottom.Height = ptabBottom->ItemHeight(0) + 2
			'			#endif
			'			splBottom.Visible = False
			.ImageKey = "Pin"
			.Checked = False
			'tbBottom.Top = 2
			If WithClose Then CloseBottom
			'pnlBottom.RequestAlign
		Else
			#ifdef __USE_GTK__
				BottomPanelClosed = False
			#endif
			ptabBottom->TabPosition = tpTop
			ptabBottom->Height = tabBottomHeight
			pnlBottom.Height = tabBottomHeight
			pnlBottom.RequestAlign
			splBottom.Visible = True
			pnlBottomPin.Visible = True
			.ImageKey = "Pinned"
			.Checked = True
			'tbBottom.Top = 2
		End If
	End With
	'#IfNDef __USE_GTK__
	frmMain.RequestAlign
	'#EndIf
	bClosing = False
End Sub

Sub tabBottom_DblClick(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	SetBottomClosedStyle Not GetBottomClosedStyle
End Sub

Sub tabBottom_SelChange(ByRef Designer As My.Sys.Object, ByRef Sender As Control, newIndex As Integer)
	#ifdef __USE_GTK__
		If ptabBottom->TabPosition = tpBottom And BottomPanelClosed Then
	#else
		If ptabBottom->TabPosition = tpBottom And ptabBottom->SelectedTabIndex <> -1 Then
	#endif
		ShowBottom
		'		ptabBottom->SetFocus
		'		pnlBottom.Height = tabBottomHeight
		'		pnlBottom.RequestAlign
		'		splBottom.Visible = True
		'		frmMain.RequestAlign '<bp>
	End If
	' On GTK the event comes before the page is switched (SelectedTab is still the previous page)
	Dim As TabPage Ptr tp = IIf(newIndex >= 0 AndAlso newIndex < ptabBottom->TabCount, ptabBottom->Tabs[newIndex], ptabBottom->SelectedTab)
	tbBottom.Buttons.Item("EraseOutputWindow")->Visible = tp = tpOutput
	tbBottom.Buttons.Item("EraseImmediateWindow")->Visible = tp = tpImmediate
	tbBottom.Buttons.Item("AddWatch")->Visible = tp = tpWatches
	tbBottom.Buttons.Item("RemoveWatch")->Visible = tp = tpWatches
	tbBottom.Buttons.Item("Update")->Visible = tp = tpGlobals
	tbBottom.Buttons.Item("DebugListView")->Visible = DbgViewIsPanelTab(tp)
	tbBottom.Buttons.Item("ShowErrors")->Visible = tp = tpProblems OrElse tp = tpSuggestions
	tbBottom.Buttons.Item("ShowWarnings")->Visible = tp = tpProblems OrElse tp = tpSuggestions
	tbBottom.Buttons.Item("ShowMessages")->Visible = tp = tpProblems 'Suggestions has only errors and warnings
	#ifdef __USE_WINAPI__
		'The height of the toolbar for the visible buttons (one button in a row)
		If tbBottom.Handle Then SendMessage(tbBottom.Handle, TB_AUTOSIZE, 0, 0): pnlBottomPin.RequestAlign
	#endif
	If newIndex = 9 Then tbBottom.Buttons.Item("AddWatch")->State = Cast(ToolButtonState, tbBottom.Buttons.Item("AddWatch")->State Or ToolButtonState.tstWrap)
	If tp = tpProcedures Then
		proc_sh
		DbgViewDataChanging 'proc_sh made the nodes again: the copy is made again
	End If
	DbgViewShowTab tp
	If MainNode <> 0 AndAlso MainNode->Text <> "" AndAlso InStr(MainNode->Text, ".") Then
		If tp = tpChangeLog AndAlso CInt(Not mLoadLog) Then ' AndAlso CInt(Not mLoadToDo)
			If mChangeLogEdited AndAlso mChangelogName<> "" Then
				txtChangeLog.SaveToFile(mChangelogName)  ' David Change
				mChangeLogEdited = False
			End If
			mChangelogName = GetUserChangeLogPath(StringExtract(MainNode->Text, ".") & "_Change.log")
			txtChangeLog.Text = ML("Waiting") & "...... "
			If Dir(mChangelogName)<>"" AndAlso mChangelogName<> "" Then
				txtChangeLog.LoadFromFile(mChangelogName) ' David Change
				#ifndef __USE_GTK__
					If InStr(txtChangeLog.Text,Chr(13,10)) < 1 Then txtChangeLog.Text = Replace(txtChangeLog.Text,Chr(10),Chr(13,10))
				#endif
			Else
				txtChangeLog.Text = ""
			End If
			mLoadLog = True
		ElseIf tp = tpToDo AndAlso Not mLoadToDo Then
			WLet(gSearchSave, WChr(84) + "ODO")
			ThreadCounter(ThreadCreate_(@FindSubProj, MainNode))
			mLoadToDo = True
		End If
	End If
End Sub

Sub tabBottom_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control) '<...>
	#ifdef __USE_GTK__
		If ptabBottom->TabPosition = tpBottom And BottomPanelClosed Then
	#else
		If ptabBottom->TabPosition = tpBottom And ptabBottom->SelectedTabIndex <> -1 Then
	#endif
		ShowBottom
		'		ptabBottom->SetFocus
		'		pnlBottom.Height = tabBottomHeight
		'		pnlBottom.RequestAlign
		'		splBottom.Visible = True
		'		frmMain.RequestAlign '<bp>
	End If
End Sub

#ifdef __USE_GTK__
	'Output: the view goes to the last line, at the left. GTK places the empty line after the last CR LF (the caret) at the
	'right, at the width of the longest line: the scroll to the inserted text (TextBox.SelText) went to the right after the
	'command of the compiler, and a reset of the horizontal scroll was undone when GTK made the waiting scroll later.
	'This scroll (xalign 0) replaces the waiting one
	Sub OutputScrollToEnd
		Dim As GtkWidget Ptr w = txtOutput.Handle
		If w <> 0 AndAlso GTK_IS_SCROLLED_WINDOW(w) Then
			#ifdef __USE_GTK4__
				w = gtk_scrolled_window_get_child(GTK_SCROLLED_WINDOW(w))
			#else
				w = gtk_bin_get_child(GTK_BIN(w))
			#endif
		End If
		If w = 0 OrElse GTK_IS_TEXT_VIEW(w) = 0 Then Exit Sub
		Dim As GtkTextBuffer Ptr buffer = gtk_text_view_get_buffer(GTK_TEXT_VIEW(w))
		Dim As GtkTextIter iter
		gtk_text_buffer_get_end_iter(buffer, @iter)
		'The beginning of the last line with text: the empty line after it has its place at the right (its x is the
		'width of the text), a scroll to the end went to the right
		gtk_text_iter_set_line_offset(@iter, 0)
		If gtk_text_iter_ends_line(@iter) AndAlso gtk_text_iter_get_line(@iter) > 0 Then gtk_text_iter_backward_line(@iter)
		Dim As GtkTextMark Ptr EndMark = gtk_text_buffer_get_mark(buffer, "vfbe-output-end")
		If EndMark = 0 Then
			EndMark = gtk_text_buffer_create_mark(buffer, "vfbe-output-end", @iter, False)
		Else
			gtk_text_buffer_move_mark(buffer, EndMark, @iter)
		End If
		gtk_text_view_scroll_to_mark(GTK_TEXT_VIEW(w), EndMark, 0.0, True, 0.0, 1.0)
	End Sub
#endif

Sub ShowMessages(ByRef msg As WString, ChangeTab As Boolean = True)
	If ChangeTab Then
		tabBottom_SelChange(*ptabBottom->Designer, *ptabBottom, ptabBottom->IndexOfTab(tpOutput))
		tpOutput->SelectTab
	End If
	Dim As Integer AddingTextLength = Len(msg & WChr(13) & WChr(10))
	If txtOutput.GetTextLength + AddingTextLength > 64000 Then
		txtOutput.Text = Mid(txtOutput.Text, txtOutput.GetCharIndexFromLine(txtOutput.GetLineFromCharIndex(AddingTextLength) + 1))
	End If
	txtOutput.SetSel txtOutput.GetTextLength, txtOutput.GetTextLength
	txtOutput.SelText = msg & WChr(13) & WChr(10)
	#ifdef __USE_GTK__
		OutputScrollToEnd
	#endif
	tabBottom.Update
	txtOutput.Update
	frmMain.Update
	#ifdef __USE_GTK__
		'GTK3: gtk_events_pending and gtk_main_iteration take the lock of GDK at their end. Called by a timer (without the
		'lock: the end of the debugging) the main thread kept it, and its next ThreadsEnter waited for ever
		Dim As Boolean bThreadsHeld = ThreadsHeld()
		While gtk_events_pending()
			gtk_main_iteration()
		Wend
		If Not bThreadsHeld Then ThreadsLeave
	#endif
	'    txtOutput.ScrollToCaret
End Sub

Sub pnlBottom_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer = -1, NewHeight As Integer = -1)
	If tabBottom.TabCount = 0 Then
		tabBottomHeight = NewHeight
	Else
		#ifdef __USE_GTK__
			If Not BottomPanelClosed Then tabBottomHeight = NewHeight: ptabBottom->SetBounds 0, 0, NewWidth, tabBottomHeight
		#else
			If ptabBottom->SelectedTabIndex <> -1 Then tabBottomHeight = ptabBottom->Height
		#endif
	End If
End Sub

pnlBottom.Name = "pnlBottom"
pnlBottom.Align = DockStyle.alBottom
pnlBottom.Height = tabBottomHeight
pnlBottom.OnResize = @pnlBottom_Resize

tbBottom.ImagesList = @imgList
tbBottom.Align = DockStyle.alRight
tbBottom.Buttons.Add tbsCheck, "Pinned", , @mClick, "PinBottom", "", ML("Pin"), , Cast(ToolButtonState, tstEnabled Or tstChecked)
tbBottom.Buttons.Add tbsSeparator
tbBottom.Buttons.Add , "Eraser", , @mClick, "EraseOutputWindow", "", ML("Erase output window"), , tstEnabled
tbBottom.Buttons.Add , "Eraser", , @mClick, "EraseImmediateWindow", "", ML("Erase immediate window"), , tstEnabled
tbBottom.Buttons.Add tbsCheck, "List", , @mClick, "DebugListView", "", ML("List view (columns) / Tree view"), , Cast(ToolButtonState, tstEnabled Or tstWrap)
tbBottom.Buttons.Add , "Add", , @mClick, "AddWatch", "", ML("Add Watch"), , Cast(ToolButtonState, tstEnabled Or tstWrap)
tbBottom.Buttons.Add , "Remove", , @mClick, "RemoveWatch", "", ML("Remove Watch"), , tstEnabled
tbBottom.Buttons.Add tbsCheck, "Update", , @mClick, "Update", "", ML("Update"), , tstEnabled
ShowErrors = iniSettings.ReadBool("MainWindow", "ShowErrors", True)
ShowWarnings = iniSettings.ReadBool("MainWindow", "ShowWarnings", True)
ShowInfos = iniSettings.ReadBool("MainWindow", "ShowMessages", True)
tbBottom.Buttons.Add tbsCheck, "Error", , @mClick, "ShowErrors", "", ML("Errors"), , Cast(ToolButtonState, tstEnabled Or tstWrap Or IIf(ShowErrors, tstChecked, 0))
tbBottom.Buttons.Add tbsCheck, "Warning", , @mClick, "ShowWarnings", "", ML("Warnings"), , Cast(ToolButtonState, tstEnabled Or tstWrap Or IIf(ShowWarnings, tstChecked, 0))
tbBottom.Buttons.Add tbsCheck, "Info", , @mClick, "ShowMessages", "", ML("Messages"), , Cast(ToolButtonState, tstEnabled Or tstWrap Or IIf(ShowInfos, tstChecked, 0))
tbBottom.Buttons.Item("ShowErrors")->Visible = False
tbBottom.Buttons.Item("ShowWarnings")->Visible = False
tbBottom.Buttons.Item("ShowMessages")->Visible = False
tbBottom.Buttons.Item("EraseImmediateWindow")->Visible = False
tbBottom.Buttons.Item("AddWatch")->Visible = False
tbBottom.Buttons.Item("RemoveWatch")->Visible = False
tbBottom.Buttons.Item("Update")->Visible = False
tbBottom.Buttons.Item("DebugListView")->Visible = False
tbBottom.Flat = True
tbBottom.Wrapable = True
tbBottom.Width = tbBottom.Height
tbBottom.Parent = @pnlBottomPin
#ifdef __USE_GTK__
	gtk_orientable_set_orientation(GTK_ORIENTABLE(tbBottom.Handle), GTK_ORIENTATION_VERTICAL)
	gtk_toolbar_set_style(GTK_TOOLBAR(tbBottom.Handle), GTK_TOOLBAR_ICONS)
#endif

'ptabBottom->Images.AddIcon bmp
ptabBottom->Name = "tabBottom"
ptabBottom->GroupName = "ToolWindow"
ptabBottom->Height = tabBottomHeight
#ifdef __USE_GTK__
	ptabBottom->Align = DockStyle.alBottom
#else
	ptabBottom->Align = DockStyle.alClient
#endif
'ptabBottom->TabPosition = tpBottom
ptabBottom->Detachable = True
ptabBottom->Reorderable = True
tpOutput = AddToTabControl(ML("Output"), "Output", "tabBottom", 0)
tpProblems = AddToTabControl(ML("Problems"), "Problems", "tabBottom", 1)
tpSuggestions = AddToTabControl(ML("Suggestions"), "Suggestions", "tabBottom", 2)
tpFind = AddToTabControl(ML("Find"), "Find", "tabBottom", 3)
tpToDo = AddToTabControl(ML("ToDo"), "ToDo", "tabBottom", 4)
tpChangeLog = AddToTabControl(ML("Change Log"), "ChangeLog", "tabBottom", 5)
tpImmediate = AddToTabControl(ML("Immediate"), "Immediate", "tabBottom", 6)
tpLocals = AddToTabControl(ML("Locals"), "Locals", "tabBottom", 7)
tpGlobals = AddToTabControl(ML("Globals"), "Globals", "tabBottom", 8)
tpProcedures = AddToTabControl(ML("Procedures"), "Procedures", "tabBottom", 9)
tpThreads = AddToTabControl(ML("Threads"), "Threads", "tabBottom", 10)
tpWatches = AddToTabControl(ML("Watches"), "Watches", "tabBottom", 11)
tpMemory = AddToTabControl(ML("Memory"), "Memory", "tabBottom", 12)
tpProfiler = AddToTabControl(ML("Profiler"), "Profiler", "tabBottom", 13)
tpOutput->Add @txtOutput
tpProblems->Add @lvProblems
tpSuggestions->Add @lvSuggestions
tpFind->Add @lvSearch
tpToDo->Add @lvToDo
tpChangeLog->Add @txtChangeLog
tpImmediate->Add @txtImmediate
tpLocals->Add @lvLocals
tpLocals->Add @tvVar
tpGlobals->Add @lvGlobals
tpGlobals->Add @tvGlb
tpProcedures->Add @tvPrc
tpProcedures->Add @lvProcedures
tpThreads->Add @lvThreads
tpThreads->Add @tvThd
tpWatches->Add @lvWatches
tpWatches->Add @tvWch
tpMemory->Add @lvMemory
tpProfiler->Add @lvProfiler
ptabBottom->OnClick = @tabBottom_Click
ptabBottom->OnDblClick = @tabBottom_DblClick
ptabBottom->OnSelChange = @tabBottom_SelChange
ptabBottom->Parent = @pnlBottomTab

pnlBottomTab.Align = DockStyle.alClient
pnlBottomTab.Parent = @pnlBottom

'pnlBottom.Height = 153
'pnlBottom.Align = 4
'pnlBottom.AddRange 1, @tabBottom
pnlBottomPin.Align = DockStyle.alRight
#ifdef __USE_COCOA__
	'macOS: a toolbar has no height before it is shown (0): the width of a button column, as tbLeft
	pnlBottomPin.Width = tbLeft.Width
	tbBottom.Width = pnlBottomPin.Width
#else
	pnlBottomPin.Width = tbLeft.Height
#endif
pnlBottomPin.Parent = @pnlBottom

'pnlBottom.Add ptabBottom

#if defined(__USE_WINAPI__) OrElse defined(__USE_GTK__) OrElse defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
	'The margins of Page Setup on the page: Web and Android - the page is in pixels at 96 DPI (Printer.PrintableWidth),
	'the margins are millimeters
	#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
		#define PrintMargin(m) ((m) * 96 / 25.4)
	#else
		#define PrintMargin(m) (m)
	#endif
	Dim Shared As Integer iLine, iChar, CanvasHeight, CanvasWidth
	Sub Document_PrintPage(ByRef Designer As My.Sys.Object, ByRef Sender As PrintDocument, ByRef Canvas As My.Sys.Drawing.Canvas, ByRef HasMorePages As Boolean)
		Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
		If tb = 0 Then Return
		Canvas.Font = tb->txtCode.Font
		If iLine = 0 AndAlso iChar = 0 Then
			CanvasWidth = Sender.PrinterSettings.PrintableWidth
			CanvasHeight = Sender.PrinterSettings.PrintableHeight
		End If
		Dim As Integer CharHeight = Canvas.TextHeight("P")
		Dim As Integer CharWidth = Canvas.TextWidth("P")
		Dim As Integer CharsCount = (CanvasWidth - PrintMargin(PageSetupD.LeftMargin) - PrintMargin(PageSetupD.RightMargin)) / CharWidth, LinesCount = 0, LineCharsCount, SpacePos
		Dim As UString sLine, sLineToPrint
		For i As Integer = iLine To tb->txtCode.LinesCount - 1
			sLine = Replace(tb->txtCode.Lines(i), !"\t", Space(TabWidth))
			LineCharsCount = Len(sLine)
			Do
				LinesCount += 1
				If PrintMargin(PageSetupD.TopMargin) + PrintMargin(PageSetupD.BottomMargin) + LinesCount * CharHeight > CanvasHeight Then
					iLine = i
					HasMorePages = True
					Exit Sub
				End If
				sLineToPrint = Mid(sLine, iChar + 1, CharsCount)
				SpacePos = InStrRev(sLineToPrint, " ")
				If LineCharsCount > iChar + CharsCount AndAlso SpacePos > 0 Then
					sLineToPrint = Left(sLineToPrint, SpacePos) '& "_"
					iChar += SpacePos
				Else
					iChar += CharsCount
				End If
				Canvas.TextOut PrintMargin(PageSetupD.LeftMargin), PrintMargin(PageSetupD.TopMargin) + (LinesCount - 1) * CharHeight, sLineToPrint
			Loop While LineCharsCount > iChar
			iChar = 0
		Next
		'Canvas.Line 10, 10, 20, 20
		iLine = 0
	End Sub
	
	PrintPreviewD.Document->OnPrintPage = @Document_PrintPage
#endif

Function ControlInParent Overload(Ctrl As Control Ptr, Parent As Control Ptr) As Boolean
	If Ctrl = 0 Then
		Return False
	ElseIf Ctrl = Parent Then
		Return True
	Else
		Return ControlInParent(Ctrl->Parent, Parent)
	End If
End Function

Function ControlInParent Overload(Ctrl As Control Ptr, ByRef ParentName As WString) As Boolean
	If Ctrl = 0 Then
		Return False
	ElseIf Ctrl->Name = ParentName Then
		Return True
	Else
		Return ControlInParent(Ctrl->Parent, ParentName)
	End If
End Function

'The not pinned panels are closed when Ctrl out of them is activated (Android: also touched)
'The Pin toolbars are in the panels, not in the tabs (Web: the toolbar takes the focus when it is clicked)
Sub CloseUnpinnedPanels(Ctrl As Control Ptr)
	If tabLeft.TabPosition = tpLeft And tabLeft.SelectedTabIndex <> -1 Then
		If Not ControlInParent(Ctrl, @pnlLeft) Then
			CloseLeft
		End If
	End If
	If tabRight.TabPosition = tpRight And tabRight.SelectedTabIndex <> -1 Then
		If (Not ControlInParent(Ctrl, @pnlRight)) AndAlso (Not ControlInParent(Ctrl, "Designer")) Then
			CloseRight()
		End If
	End If
	If ptabBottom->TabPosition = tpBottom And ptabBottom->SelectedTabIndex <> -1 Then
		If Not ControlInParent(Ctrl, @pnlBottom) Then
			CloseBottom
		End If
	End If
End Sub

Sub frmMain_ActiveControlChanged(ByRef Designer As My.Sys.Object, ByRef sender As My.Sys.Object)
	'The IDE is closing: the destructors of the global controls (after End) move the focus, the tabs can be destroyed already
	If FormClosing Then Exit Sub
	If frmMain.ActiveControl = 0 Then Exit Sub
	CloseUnpinnedPanels frmMain.ActiveControl
	Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb Then
		If tb->txtCode.ToolTipShowed Then tb->txtCode.CloseToolTip
		If tb->txtCode.DropDownShowed Then tb->txtCode.CloseDropDownToolTip
		If tb->txtCode.MouseHoverToolTipShowed Then tb->txtCode.CloseMouseHoverToolTip
	End If
	Dim As Form Ptr ActiveForm = Cast(Form Ptr, pApp->ActiveForm)
	If ActiveForm = 0 OrElse ActiveForm->ActiveControl = 0 Then Exit Sub
	Dim As Boolean bEnabled, bEnabledEditControl, bEnabledPanel, bEnabledIndentAndOutdent
	Select Case ActiveForm->ActiveControl->ClassName
	Case "EditControl"
		bEnabled = True
		bEnabledEditControl = True
	Case "Panel"
		bEnabled = True
		bEnabledPanel = True
		bEnabledIndentAndOutdent = True
	Case "TextBox", "RichTextBox", "ComboBoxEdit", "ComboBoxEx"
		bEnabled = True
	End Select
	Select Case ActiveForm->ActiveControl
	Case @txtExplorer, @tvExplorer, @txtForm, @tbToolBox, @txtProperties, @lvProperties, @txtEvents, @lvEvents
		bEnabledIndentAndOutdent = True
	End Select
	If bEnabledIndentAndOutdent Then
		If miIndent->Caption <> ML("Move focus forward") & !"\tTab" Then
			miIndent->Caption = ML("Move focus forward") & !"\tTab"
			miOutdent->Caption = ML("Move focus backward") & !"\tShift+Tab"
		End If
	Else
		If miIndent->Caption <> ML("Indent") & !"\tTab" Then
			miIndent->Caption = ML("Indent") & !"\tTab"
			miOutdent->Caption = ML("Outdent") & !"\tShift+Tab"
		End If
	End If
	miUndo->Enabled = bEnabled
	tbtUndo->Enabled = bEnabled
	miRedo->Enabled = bEnabled
	tbtRedo->Enabled = bEnabled
	miCutCurrentLine->Enabled = bEnabledEditControl
	miCut->Enabled = bEnabled
	tbtCut->Enabled = bEnabled
	miCopy->Enabled = bEnabled
	tbtCopy->Enabled = bEnabled
	miPaste->Enabled = bEnabled
	tbtPaste->Enabled = bEnabled
	miSingleComment->Enabled = bEnabledEditControl
	tbtSingleComment->Enabled = bEnabledEditControl
	tbtBlockComment->Enabled = bEnabledEditControl
	miBlockComment->Enabled = bEnabledEditControl
	miUncommentBlock->Enabled = bEnabledEditControl
	tbtUncommentBlock->Enabled = bEnabledEditControl
	miDuplicate->Enabled = bEnabledEditControl Or bEnabledPanel
	miSelectAll->Enabled = bEnabled
	miIndent->Enabled = bEnabledEditControl OrElse bEnabledIndentAndOutdent
	miOutdent->Enabled = bEnabledEditControl OrElse bEnabledIndentAndOutdent
	miFormat->Enabled = bEnabledEditControl
	tbtFormat->Enabled = bEnabledEditControl
	miUnformat->Enabled = bEnabledEditControl
	tbtUnformat->Enabled = bEnabledEditControl
	miAddSpaces->Enabled = bEnabledEditControl
	miDeleteBlankLines->Enabled = bEnabledEditControl
	miCompleteWord->Enabled = bEnabledEditControl
	tbtCompleteWord->Enabled = bEnabledEditControl
	miParameterInfo->Enabled = bEnabledEditControl
	tbtParameterInfo->Enabled = bEnabledEditControl
	miNumbering->Enabled = bEnabledEditControl
	dmiNumbering->Enabled = bEnabledEditControl
	miMacroNumbering->Enabled = bEnabledEditControl
	dmiMacroNumbering->Enabled = bEnabledEditControl
	miRemoveNumbering->Enabled = bEnabledEditControl
	dmiRemoveNumbering->Enabled = bEnabledEditControl
	miProcedureNumbering->Enabled = bEnabledEditControl
	dmiProcedureNumbering->Enabled = bEnabledEditControl
	miProcedureMacroNumbering->Enabled = bEnabledEditControl
	dmiProcedureMacroNumbering->Enabled = bEnabledEditControl
	miRemoveProcedureNumbering->Enabled = bEnabledEditControl
	dmiRemoveProcedureNumbering->Enabled = bEnabledEditControl
	miPreprocessorNumbering->Enabled = bEnabledEditControl
	dmiPreprocessorNumbering->Enabled = bEnabledEditControl
	miRemovePreprocessorNumbering->Enabled = bEnabledEditControl
	dmiRemovePreprocessorNumbering->Enabled = bEnabledEditControl
	'miOnErrorResumeNext->Enabled = bEnabledEditControl
	'dmiOnErrorResumeNext->Enabled = bEnabledEditControl
	miOnErrorGoto->Enabled = bEnabledEditControl
	dmiOnErrorGoto->Enabled = bEnabledEditControl
	miOnErrorGotoResumeNext->Enabled = bEnabledEditControl
	dmiOnErrorGotoResumeNext->Enabled = bEnabledEditControl
	miOnLocalErrorGoto->Enabled = bEnabledEditControl
	dmiOnLocalErrorGoto->Enabled = bEnabledEditControl
	miOnLocalErrorGotoResumeNext->Enabled = bEnabledEditControl
	dmiOnLocalErrorGotoResumeNext->Enabled = bEnabledEditControl
	miRemoveErrorHandling->Enabled = bEnabledEditControl
	dmiRemoveErrorHandling->Enabled = bEnabledEditControl
	miCollapseCurrent->Enabled = bEnabledEditControl
	miCollapseAllProcedures->Enabled = bEnabledEditControl
	miCollapseAll->Enabled = bEnabledEditControl
	miUnCollapseCurrent->Enabled = bEnabledEditControl
	miUnCollapseAllProcedures->Enabled = bEnabledEditControl
	miUnCollapseAll->Enabled = bEnabledEditControl
	miSetNextStatement->Enabled = bEnabledEditControl AndAlso mnuEnd->Enabled AndAlso Not mnuBreak->Enabled
	miApplyCodeChanges->Enabled = mnuEnd->Enabled AndAlso Not mnuBreak->Enabled
	miRunToCursor->Enabled = bEnabledEditControl
	miToggleBookmark->Enabled = bEnabledEditControl
	miToggleBreakpoint->Enabled = bEnabledEditControl
End Sub

Sub frmMain_Resize(ByRef Designer As My.Sys.Object, ByRef sender As My.Sys.Object, NewWidth As Integer = -1, NewHeight As Integer = -1)
	#ifndef __USE_GTK__
		stBar.Panels[0]->Width = Max(stBar.Width - 50 - stBar.Panels[1]->Width - stBar.Panels[2]->Width - stBar.Panels[3]->Width  - stBar.Panels[4]->Width - stBar.Panels[5]->Width, 20)
		prProgress.Left = stBar.Panels[0]->Width + stBar.Panels[1]->Width
		frmMain.RequestAlign
	#endif
End Sub

Sub frmMain_KeyDown(ByRef Designer As My.Sys.Object, ByRef sender As My.Sys.Object, Key As Integer, Shift As Integer)
	#ifndef __USE_GTK__
		Select Case Key
		Case VK_TAB
			Dim As TabWindow Ptr tb = Cast(TabWindow Ptr, ptabCode->SelectedTab)
			If tb > 0 AndAlso tb->txtCode.DropDownShowed Then
				tb->txtCode.CloseDropDown
				If tb->txtCode.Carets.Count > 0 Then
					If Shift And ShiftMask Then
						tb->txtCode.Outdent
					Else
						tb->txtCode.Indent
					End If
				Else
					If tb->txtCode.LastItemIndex <> -1 AndAlso tb->txtCode.cboIntellisense.OnSelected Then tb->txtCode.cboIntellisense.OnSelected(*tb->txtCode.cboIntellisense.Designer, tb->txtCode.cboIntellisense, tb->txtCode.LastItemIndex)
				End If
			End If
		End Select
	#endif
End Sub

Sub frmMain_DropFile(ByRef Designer As My.Sys.Object, ByRef sender As My.Sys.Object, ByRef FileName As WString)
	OpenFiles FileName
End Sub

Sub ConnectAddIn(AddIn As String)
	Dim As Sub(VisualFBEditorApp As Any Ptr, ByRef AppPath As WString) OnConnection
	Dim As Any Ptr AddInDll
	Dim As String f
	#ifdef __FB_WIN32__
		f = Dir(ExePath & "/AddIns/" & AddIn & ".dll")
	#else
		f = Dir(ExePath & "/AddIns/" & AddIn & ".so")
	#endif
	AddInDll = DyLibLoad(ExePath & "/AddIns/" & f)
	If AddInDll <> 0 Then
		OnConnection = DyLibSymbol(AddInDll, "OnConnection")
		If OnConnection Then
			OnConnection(@VisualFBEditorApp, VisualFBEditorApp.FileName)
			AddIns.Add AddIn, AddInDll
		End If
	End If
End Sub

Sub DisConnectAddIn(AddIn As String)
	Dim As Sub(VisualFBEditorApp As Any Ptr) OnDisconnection
	Dim As Any Ptr AddInDll
	Dim i As Integer = AddIns.IndexOf(AddIn)
	If i <> -1 Then
		AddInDll = AddIns.Object(i)
		If AddInDll <> 0 Then
			OnDisconnection = DyLibSymbol(AddInDll, "OnDisconnection")
			If OnDisconnection Then
				OnDisconnection(@VisualFBEditorApp)
				DyLibFree(AddInDll)
			End If
		End If
		AddIns.Remove i
	End If
End Sub

Sub LoadAddIns
	Dim As String f, AddIn
	#ifdef __FB_WIN32__
		f = Dir(ExePath & "/AddIns/*.dll")
	#else
		f = Dir(ExePath & "/AddIns/*.so")
	#endif
	While f <> ""
		AddIn = Left(f, InStrRev(f, ".") - 1)
		If iniSettings.ReadBool("AddInsOnStartup", AddIn, False) Then
			ConnectAddIn AddIn
		End If
		f = Dir()
	Wend
End Sub

Sub UnLoadAddins
	Dim As Any Ptr AddInDll
	For i As Integer = 0 To AddIns.Count - 1
		DisConnectAddIn AddIns.Item(i)
	Next
	AddIns.Clear
End Sub

Sub LoadTools
	Dim As UserToolType Ptr Tool
	For i As Integer = 0 To Tools.Count - 1
		Tool = Tools.Item(i)
		If Tool->LoadType = LoadTypes.OnEditorStartup Then Tool->Execute
	Next
End Sub

Sub GetColors(ByRef cs As ECColorScheme, DefaultForeground As Integer = -1, DefaultBackground As Integer = -1, DefaultFrame As Integer = -1, DefaultIndicator As Integer = -1)
	cs.Foreground = IIf(cs.ForegroundOption = -1, DefaultForeground, cs.ForegroundOption)
	cs.Background = IIf(cs.BackgroundOption = -1, DefaultBackground, cs.BackgroundOption)
	cs.Frame = IIf(cs.FrameOption = -1, DefaultFrame, cs.FrameOption)
	cs.Indicator = IIf(cs.IndicatorOption = -1, DefaultIndicator, cs.IndicatorOption)
	GetColor cs.Foreground, cs.ForegroundRed, cs.ForegroundGreen, cs.ForegroundBlue
	GetColor cs.Background, cs.BackgroundRed, cs.BackgroundGreen, cs.BackgroundBlue
	GetColor cs.Frame, cs.FrameRed, cs.FrameGreen, cs.FrameBlue
	GetColor cs.Indicator, cs.IndicatorRed, cs.IndicatorGreen, cs.IndicatorBlue
End Sub

Sub SetAutoColors
	#ifdef __USE_GTK__
		GetColors NormalText, clBlack, clWhite
	#else
		GetColors NormalText, IIf(g_darkModeEnabled, darkTextColor, clBlack), IIf(g_darkModeEnabled, darkBkColor, clWhite)
	#endif
	GetColors Bookmarks, , , , clAqua
	GetColors Breakpoints, NormalText.Background, clMaroon, , clMaroon
	GetColors Comments, clGreen
	GetColors CurrentBrackets, , , clGreen
	GetColors CurrentLine, , clBtnFace
	GetColors CurrentWord, , clBtnFace
	GetColors ExecutionLine, NormalText.Foreground, clYellow, , clYellow
	GetColors FoldLines, clBtnShadow
	GetColors Identifiers, NormalText.Foreground
	GetColors ColorByRefParameters, Identifiers.Foreground
	GetColors ColorByValParameters, Identifiers.Foreground
	GetColors ColorCommonVariables, Identifiers.Foreground
	GetColors ColorComps, Identifiers.Foreground
	GetColors ColorConstants, Identifiers.Foreground
	GetColors ColorDefines, Identifiers.Foreground
	GetColors ColorFields, Identifiers.Foreground
	GetColors ColorGlobalFunctions, Identifiers.Foreground
	GetColors ColorEnumMembers, Identifiers.Foreground
	GetColors ColorGlobalEnums, Identifiers.Foreground
	GetColors ColorLineLabels, Identifiers.Foreground
	GetColors ColorLocalVariables, Identifiers.Foreground
	GetColors ColorMacros, Identifiers.Foreground
	GetColors ColorGlobalNamespaces, Identifiers.Foreground
	GetColors ColorProperties, Identifiers.Foreground
	GetColors ColorSharedVariables, Identifiers.Foreground
	GetColors ColorSubs, Identifiers.Foreground
	GetColors ColorGlobalTypes, Identifiers.Foreground
	GetColors IndicatorLines, Identifiers.Foreground
	For k As Integer = 0 To UBound(Keywords)
		GetColors Keywords(k), clBlue
	Next k
	GetColors LineNumbers, NormalText.Foreground
	GetColors Numbers, NormalText.Foreground
	GetColors RealNumbers, NormalText.Foreground
	GetColors ColorOperators, NormalText.Foreground
	GetColors Selection, clHighlightText, clHighlight
	GetColors SpaceIdentifiers, clLtGray
	GetColors Strings, clMaroon
End Sub

Sub tbToolBox_ButtonActivate(ByRef Designer As My.Sys.Object, ByRef Sender As ToolPalette, ByRef Button As ToolButton)
	Dim tb As TabWindow Ptr = Cast(TabWindow Ptr, ptabCode->SelectedTab)
	If tb = 0 Then Exit Sub
	If tb->Des = 0 Then Exit Sub
	Dim As String FName, FClass = SelectedClass
	If tb->Des->OnInsertingControl Then
		FName = SelectedClass
		tb->Des->OnInsertingControl(*(tb->Des), SelectedClass, FName)
	End If
	Dim As ..Rect R
	Dim ctr As Any Ptr
	'#IfDef __USE_GTK__
	ctr = tb->Des->DesignControl
	'#Else
	'	ctr = Cast(Any Ptr, GetWindowLongPtr(FSelControl, GWLP_USERDATA))
	'#EndIf
	Dim As Integer iLeft, iTop, iWidth, iHeight
	tb->Des->GetControlBounds(ctr, iLeft, iTop, iWidth, iHeight)
	If SelectedType = 3 Or SelectedType = 4 Then
		Dim cpnt As Any Ptr = tb->Des->CreateComponent(SelectedClass, FName, ctr, (iWidth - 16) / 2, (iHeight - 16) / 2)
		If tb->Des->OnInsertComponent Then tb->Des->OnInsertComponent(* (tb->Des), FClass, cpnt, 0, 0, (iWidth - 16) / 2, (iHeight - 16) / 2)
		If tb->Des->FSelControl Then
			tb->Des->SelectedControls.Clear
		End If
		#ifdef __USE_GTK__
			tb->Des->MoveDots(cpnt, , (iWidth - 16) / 2, (iHeight - 16) / 2, 16, 16)
		#else
			tb->Des->MoveDots(cpnt)
			'LockWindowUpdate(0)
		#endif
	Else
		tb->Des->CreateControl(SelectedClass, FName, FName, ctr, (iWidth - 78) / 2, (iHeight - 36) / 2, 78, 36)
		If tb->Des->FSelControl Then
			tb->Des->SelectedControls.Clear
			#ifdef __USE_GTK__
				Dim bTrue As Boolean = True
				If tb->Des->Symbols(tb->Des->SelectedControl) Then tb->Des->Symbols(tb->Des->SelectedControl)->WritePropertyFunc(tb->Des->SelectedControl, "Visible", @bTrue)
			#else
				LockWindowUpdate(tb->Des->FSelControl)
				BringWindowToTop(tb->Des->FSelControl)
			#endif
			If tb->Des->OnInsertControl Then tb->Des->OnInsertControl(* (tb->Des), FClass, tb->Des->SelectedControl, 0, 0, (iWidth - 78) / 2, (iHeight - 36) / 2, 78, 36)
			#ifdef __USE_GTK__
				tb->Des->MoveDots(tb->Des->SelectedControl, , (iWidth - 78) / 2, (iHeight - 36) / 2, 78, 36)
			#else
				tb->Des->MoveDots(tb->Des->SelectedControl)
				LockWindowUpdate(0)
			#endif
		Else
			Dim cpnt As Any Ptr = tb->Des->CreateComponent(FClass, FName, ctr, (iWidth - 16) / 2, (iHeight - 16) / 2)
			If cpnt Then
				If tb->Des->OnInsertComponent Then tb->Des->OnInsertComponent(* (tb->Des), FClass, cpnt, 0, 0, (iWidth - 16) / 2, (iHeight - 16) / 2)
				If tb->Des->FSelControl Then
					tb->Des->SelectedControls.Clear
				End If
				#ifdef __USE_GTK__
					tb->Des->MoveDots(cpnt, , (iWidth - 16) / 2, (iHeight - 16) / 2, 16, 16)
				#else
					tb->Des->MoveDots(cpnt)
					'LockWindowUpdate(0)
				#endif
			Else
				tb->Des->SelectedControl = tb->Des->DesignControl
				tb->Des->MoveDots(tb->Des->SelectedControl)
			End If
		End If
	End If
End Sub

#ifdef __USE_GTK__
	tbToolBox.Align = DockStyle.alClient
#else
	imgListTools.Add "DropDown", "DropDown"
	imgListTools.Add "DropRight", "DropRight"
	imgListTools.Add "Kursor", "Cursor"
#endif
tbToolBox.Top = tbForm.Height
tbToolBox.Flat = True
tbToolBox.Wrapable = True
tbToolBox.BorderStyle = BorderStyles.bsNone
tbToolBox.List = True
tbToolBox.Style = tpsBothHorizontal
#ifndef __USE_GTK__
	tbToolBox.OnMouseWheel = @tbToolBox_MouseWheel
#endif
tbToolBox.ImagesList = @imgListTools
tbToolBox.HotImagesList = @imgListTools
tbToolBox.OnButtonActivate = @tbToolBox_ButtonActivate

pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Help"): pApp->DoEvents
LoadHelp
pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Snippets"): pApp->DoEvents
LoadSnippets

pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Toolbox"): pApp->DoEvents
Dim As String it = "Cursor"
tbToolBox.Groups.Add ML("Controls")
tbToolBox.Groups.Add ML("Containers")
tbToolBox.Groups.Add ML("Components")
tbToolBox.Groups.Add ML("Dialogs")
tbToolBox.Groups.Add ML("Report Controls")
tbToolBox.Groups.Item(0)->Buttons.Add(tbsCheckGroup, it, , @ToolBoxClick, it, it, it, True, Cast(ToolButtonState, tstEnabled Or tstWrap Or tstChecked))
tbToolBox.Groups.Item(1)->Buttons.Add(tbsCheckGroup, it, , @ToolBoxClick, it, it, it, True, Cast(ToolButtonState, tstEnabled Or tstWrap Or tstChecked))
tbToolBox.Groups.Item(2)->Buttons.Add(tbsCheckGroup, it, , @ToolBoxClick, it, it, it, True, Cast(ToolButtonState, tstEnabled Or tstWrap Or tstChecked))
tbToolBox.Groups.Item(3)->Buttons.Add(tbsCheckGroup, it, , @ToolBoxClick, it, it, it, True, Cast(ToolButtonState, tstEnabled Or tstWrap Or tstChecked))
tbToolBox.Groups.Item(4)->Buttons.Add(tbsCheckGroup, it, , @ToolBoxClick, it, it, it, True, Cast(ToolButtonState, tstEnabled Or tstWrap Or tstChecked))

#if defined(__USE_GTK__) AndAlso Not defined(__FB_WIN32__)
	'Linux: the compiler of the settings is not on this computer (the settings of another computer, of the AppImage):
	'fbc of PATH (an installed FreeBASIC: /usr/bin/fbc, /usr/local/bin/fbc) becomes the compiler "fbc" of the IDE
	Function UseCompilerFromPath(ByRef CompilerPath As WString Ptr, ByRef DefaultCompiler As WString Ptr, ByRef CurrentCompiler As WString Ptr, ByRef DefaultKey As WString) As Boolean
		If CompilerPath <> 0 AndAlso *CompilerPath <> "" Then
			Dim As gchar Ptr pOld = g_find_program_in_path(ToUtf8(GetFullPath(*CompilerPath)))
			If pOld <> NULL Then g_free(pOld): Return False
		End If
		Dim As gchar Ptr pFound = g_find_program_in_path("fbc")
		If pFound = NULL Then Return False
		Dim As UString sPath = *Cast(ZString Ptr, pFound)
		g_free(pFound)
		Dim As UString sName = "fbc"
		Dim As Integer Idx = pCompilers->IndexOfKey(sName)
		If Idx = -1 Then
			Dim As ToolType Ptr Tool = _New(ToolType)
			Tool->Name = sName
			Tool->Path = sPath
			pCompilers->Add sName, sPath, Tool
		Else
			pCompilers->Item(Idx)->Text = sPath
			If pCompilers->Item(Idx)->Object Then Cast(ToolType Ptr, pCompilers->Item(Idx)->Object)->Path = sPath
		End If
		WLet(DefaultCompiler, sName)
		WLet(CurrentCompiler, sName)
		WLet(CompilerPath, sPath)
		'The settings: like Options (the list of the compilers again)
		iniSettings.WriteString "Compilers", DefaultKey, sName
		For i As Integer = 0 To pCompilers->Count - 1
			iniSettings.WriteString "Compilers", "Version_" & WStr(i), pCompilers->Item(i)->Key
			iniSettings.WriteString "Compilers", "Path_" & WStr(i), pCompilers->Item(i)->Text
			iniSettings.WriteString "Compilers", "Command_" & WStr(i), IIf(pCompilers->Item(i)->Object, Cast(ToolType Ptr, pCompilers->Item(i)->Object)->Parameters, "")
		Next
		Return True
	End Function
#endif

Function CheckCompilerPaths As Boolean
	Dim As Boolean bFind
	#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
		'Web and Android: there are no compilers to find or to run (the Web IDE Server compiles), the start of the IDE
		'(new project, default file) goes on
		Return True
	#endif
	#if defined(__USE_GTK__) AndAlso Not defined(__FB_WIN32__)
		'Linux: fbc of PATH when the compiler of the settings is not found (no question to the user)
		#ifdef __FB_64BIT__
			UseCompilerFromPath Compiler64Path, DefaultCompiler64, CurrentCompiler64, "DefaultCompiler64"
		#else
			UseCompilerFromPath Compiler32Path, DefaultCompiler32, CurrentCompiler32, "DefaultCompiler32"
		#endif
	#endif
	For i As Integer = 0 To pCompilers->Count - 1
		If FileExists(GetFullPath(pCompilers->Item(i)->Text)) Then
			bFind = True
			Exit For
		End If
	Next
	Dim As WString Ptr CompilerPath
	#ifdef __FB_64BIT__
		CompilerPath = Compiler64Path
	#else
		CompilerPath = Compiler32Path
	#endif
	If Not bFind Then
		If MsgBox(ML("Invalid defined compiler path.") & !"\r" & ML("Find Compilers from Computer?"), , mtQuestion, btYesNo) = mrYes Then
			pfOptions->Show *pfrmMain
			pfOptions->tvOptions.Nodes.Item(2)->SelectItem
			pfOptions->cmdFindCompilers_Click(pfOptions->cmdFindCompilers)
		End If
	Else
		If *CompilerPath = "" Then
			If MsgBox(ML("Invalid defined compiler path.") & !"\r" & ML("Do you want to choose from the available compilers?"), , mtQuestion, btYesNo) = mrYes Then
				pfOptions->Show *pfrmMain
				pfOptions->tvOptions.Nodes.Item(2)->SelectItem
			End If
			#ifdef __USE_GTK__
			ElseIf g_find_program_in_path(ToUtf8(GetFullPath(*CompilerPath))) = NULL Then
			#else
			ElseIf Not FileExists(GetFullPath(*CompilerPath)) Then
			#endif
			If MsgBox(ML("File") & " """ & *CompilerPath & """ " & ML("not found") & "." & !"\r" & ML("Do you want to choose from the available compilers?"), , mtQuestion, btYesNo) = mrYes Then
				pfOptions->Show *pfrmMain
				pfOptions->tvOptions.Nodes.Item(2)->SelectItem
			End If
		End If
	End If
	Return bFind
End Function

Dim Shared As Boolean bSharedFind
Sub frmMain_Create(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	#ifdef __USE_GTK__
		'gtk_window_set_icon_name(GTK_WINDOW(frmMain.widget), "VisualFBEditor1")
		'gtk_window_set_icon_name(GTK_WINDOW(frmMain.widget), ToUTF8("VisualFBEditor4"))
	#else
		tabItemHeight = tabLeft.ItemHeight(0) + 4
		#ifdef __USE_COCOA__
			'macOS: the strip of the tabs is the height of the item (28), the row of the toolbars begins right under it
			tabPinTop = tabLeft.ItemHeight(0)
		#else
			tabPinTop = tabItemHeight
		#endif
		If Not GetLeftClosedStyle Then pnlLeftPin.Top = tabPinTop
		If Not GetRightClosedStyle Then pnlRightPin.Top = tabPinTop
		#ifdef __USE_COCOA__
			'The margins of the tabs are known now (the handles are made): the pin panels are in their pages
			If GetLeftClosedStyle Then
				pnlLeftPin.Top = PinClosedTop(tabLeft)
				pnlLeftPin.Left = tabLeftWidth - pnlLeftPin.Width - PinClosedRightGap(tabLeft)
			Else
				pnlLeftPin.Left = tabLeftWidth - pnlLeftPin.Width - PinRightGap(tabLeft)
			End If
			If GetRightClosedStyle Then
				pnlRightPin.Top = PinClosedTop(tabRight)
				pnlRightPin.Left = tabRightWidth - pnlRightPin.Width - PinClosedRightGap(tabRight)
			Else
				pnlRightPin.Left = tabRightWidth - pnlRightPin.Width - PinRightGap(tabRight)
			End If
		#endif
		pnlPropertyValue.SendToBack
		pnlToolBox_Resize *pnlToolBox.Designer, pnlToolBox, pnlToolBox.Width, pnlToolBox.Height + 1
	#endif
	#ifdef __USE_WINAPI__
		SetProp(frmMain.Handle, "VisualFBEditorApp", @VisualFBEditorApp)
	#endif
	
	pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Toolbox"): pApp->DoEvents
	LoadToolBox
	
	pfTemplates->Visible = False: pfTemplates->Parent = @frmMain: pfTemplates->CreateWnd
	
	pnlRightPin.Height = tbRight.Height
	pnlLeftPin.Height = tbLeft.Height
	If Dir(ExePath & "/DebugInfo.log") <> "" Then
		#ifdef __USE_GTK__
			FileCopy ExePath & "/DebugInfo.log", ExePath & "/DebugInfo.bak"
		#else
			CopyFileW ExePath & "/DebugInfo.log", ExePath & "/DebugInfo.bak", False
		#endif
		Kill ExePath & "/DebugInfo.log"
	End If
	frmMain.Width = iniSettings.ReadInteger("MainWindow", "Width", 800)
	frmMain.Height = iniSettings.ReadInteger("MainWindow", "Height", 600)
	'Android, iOS: the panels which can be closed are closed at the start (the small screen is for the editor)
	#if defined(__USE_JNI__) OrElse defined(__USE_UIKIT__)
		#define PANELS_CLOSED True
	#else
		#define PANELS_CLOSED False
	#endif
	#ifndef __USE_UIKIT__
		tabLeftWidth = iniSettings.ReadInteger("MainWindow", "LeftWidth", tabLeftWidth)
	#endif
	SetLeftClosedStyle iniSettings.ReadBool("MainWindow", "LeftClosed", PANELS_CLOSED)
	#ifndef __USE_UIKIT__
		tabRightWidth = iniSettings.ReadInteger("MainWindow", "RightWidth", tabRightWidth)
	#endif
	SetRightClosedStyle iniSettings.ReadBool("MainWindow", "RightClosed", PANELS_CLOSED)
	tabBottomHeight = iniSettings.ReadInteger("MainWindow", "BottomHeight", tabBottomHeight)
	SetBottomClosedStyle iniSettings.ReadBool("MainWindow", "BottomClosed", PANELS_CLOSED)
	#undef PANELS_CLOSED
	ShowProjectFolders = iniSettings.ReadBool("MainWindow", "ProjectFolders", True)
	If ShowProjectFolders Then
		miShowWithFolders->RadioItem = True
	Else
		miShowWithoutFolders->RadioItem = True
	End If
	tbForm.Buttons.Item(0)->Checked = iniSettings.ReadBool("MainWindow", "ToolLabels", True)
	ChangeUseDebugger iniSettings.ReadBool("MainWindow", "UseDebugger", True)
	DbgViewListIntegrated = iniSettings.ReadBool("Debugger", "ListViewIntegrated", False)
	DbgViewListExternal = iniSettings.ReadBool("Debugger", "ListViewExternal", True)
	DbgViewApply
	WLet(RecentFiles, iniSettings.ReadString("MainWindow", "RecentFiles", ""))
	WLet(RecentFile, iniSettings.ReadString("MainWindow", "RecentFile", ""))
	WLet(RecentProject, iniSettings.ReadString("MainWindow", "RecentProject", ""))
	WLet(RecentFolder, iniSettings.ReadString("MainWindow", "RecentFolder", ""))
	WLet(RecentSession, iniSettings.ReadString("MainWindow", "RecentSession", ""))
	ShowStandardToolBar = iniSettings.ReadBool("MainWindow", "ShowStandardToolBar", True)
	ShowEditToolBar = iniSettings.ReadBool("MainWindow", "ShowEditToolBar", True)
	ShowProjectToolBar = iniSettings.ReadBool("MainWindow", "ShowProjectToolbar", True)
	ShowFormatToolBar = iniSettings.ReadBool("MainWindow", "ShowFormatToolbar", False)
	ShowBuildToolBar = iniSettings.ReadBool("MainWindow", "ShowBuildToolbar", True)
	ShowDebugToolBar = iniSettings.ReadBool("MainWindow", "ShowDebugToolbar", False)
	ShowRunToolBar = iniSettings.ReadBool("MainWindow", "ShowRunToolbar", True)
	ShowTipoftheDay = iniSettings.ReadBool("MainWindow", "ShowTipoftheDay", True)
	ShowTipoftheDayIndex = iniSettings.ReadInteger("MainWindow", "ShowTipoftheDayIndex", 0)
	MainReBar.Bands.Item(0)->Visible = ShowStandardToolBar
	MainReBar.Bands.Item(1)->Visible = ShowEditToolBar
	MainReBar.Bands.Item(2)->Visible = ShowProjectToolBar
	'rbBottom.Bands.Item(0)->Visible = ShowFormatToolBar
	MainReBar.Bands.Item(3)->Visible = ShowBuildToolBar
	MainReBar.Bands.Item(4)->Visible = ShowDebugToolBar
	MainReBar.Bands.Item(5)->Visible = ShowRunToolBar
	'MainReBar.Bands.Item(5)->FixedSize = True
	MainReBar.Bands.Item(6)->Visible = ShowFormatToolBar
	mnuStandardToolBar->Checked = ShowStandardToolBar
	mnuEditToolBar->Checked = ShowEditToolBar
	mnuProjectToolBar->Checked = ShowProjectToolBar
	mnuFormatToolBar->Checked = ShowFormatToolBar
	mnuBuildToolBar->Checked = ShowBuildToolBar
	mnuDebugToolBar->Checked = ShowDebugToolBar
	mnuRunToolBar->Checked = ShowRunToolBar
	'Dim As Integer Subsystem = iniSettings.ReadInteger("MainWindow", "Subsystem", 0)
	tbtNotSetted->Checked = True
	'Select Case Subsystem
	'Case 0: tbtNotSetted->Checked = True
	'Case 1: tbtConsole->Checked = True
	'Case 2: tbtGUI->Checked = True
	'End Select
	#ifndef __DBG_MFF_UI__
		windmain = frmMain.Handle
		htab2    = ptabCode->Handle
		tviewvar = tvVar.Handle
		tviewprc = tvPrc.Handle
		tviewthd = tvThd.Handle
		tviewwch = tvWch.Handle
		DragAcceptFiles(frmMain.Handle, True)
	#else
		#ifdef __USE_COCOA__
			DragAcceptFiles(frmMain.Handle, True)
		#endif
		windmain = frmMain.Handle
		'htab2    = ptabCode->Handle
		tviewvar = @tvVar
		tviewprc = @tvPrc
		tviewthd = @tvThd
		tviewwch = @tvWch
	#endif
	'#ifdef __USE_WINAPI__
	'	Dim As ..Size sz
	'	SendMessage(tbExplorer.Handle, TB_GETIDEALSIZE, 0, Cast(LPARAM, @sz))
	'	tbExplorer.Width = tbExplorer.UnScaleX(sz.cx)
	'	SendMessage(tbForm.Handle, TB_GETIDEALSIZE, 0, Cast(LPARAM, @sz))
	'	tbForm.Width = tbForm.UnScaleX(sz.cx)
	'#endif
	'	If MainNode <> 0 Then
	'		' Should have changelog file for every project
	'		If MainNode->Text<>"" AndAlso InStr(MainNode->Text,".") Then
	'			Dim As WString Ptr Changelog
	'			wlet Changelog, ExePath & Slash & StringExtract(MainNode->Text, ".") & "_Change.log", True
	'			If Dir(*Changelog)<>"" Then txtChangeLog.LoadFromFile(*Changelog) '
	'			wDeallocate Changelog
	'		End If
	'	End If
	AIMDtoRTFConverterPtr = New MarkdownStreamConverter(*EditorFontName, EditorFontSize, 9)
	#ifdef __FB_64BIT__
		App.Title = App.Title & " (" & ML("64-bit") & ")"
	#else
		App.Title = App.Title & " (" & ML("32-bit") & ")"
	#endif
	frmMain.Text = App.Title
	pfAbout->Label1.Text = App.Title
	#ifdef __FB_WIN32__
		pfAbout->Label11.Text = ML("Version") & " " & pApp->Version
	#else
		pfAbout->Label11.Text = ML("Version") & " " & WStr(Version)
	#endif
	#ifdef __USE_GTK__
		' The version of the GTK library loaded at runtime
		#ifdef __USE_GTK2__
			pfAbout->Label11.Text = pfAbout->Label11.Text & " (GTK " & gtk_major_version_ & "." & gtk_minor_version_ & "." & gtk_micro_version_ & ")"
		#else
			pfAbout->Label11.Text = pfAbout->Label11.Text & " (GTK " & gtk_get_major_version() & "." & gtk_get_minor_version() & "." & gtk_get_micro_version() & ")"
		#endif
	#endif
	pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Check compiler paths"): pApp->DoEvents
	
	pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Add-Ins"): pApp->DoEvents
	LoadAddIns
	pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Tools"): pApp->DoEvents
	LoadTools
	
	bSharedFind = CheckCompilerPaths
	
	gLocalProperties = True
	
	mStartLoadSession = False
	
	#ifdef __USE_WINAPI__
		For i As Integer = 0 To 5
			MainReBar.Bands.Item(i)->Maximize
		Next
	#endif
	#ifdef __USE_APPLE__
		'The test of Start of the IDE (.github/workflows/macos.yml): the file is opened, compiled and started like with the
		'button; the program saves its windows as VFBE_TEST_RUN_SNAPSHOT
		'VFBE_TEST_OPEN: the form is only opened in the designer
		If Environ("VFBE_TEST_TOOLBOX") <> "" Then tabLeft.SelectedTabIndex = 1
		If Environ("VFBE_TEST_OPEN") <> "" Then
			OpenFiles Environ("VFBE_TEST_OPEN")
			Exit Sub
		End If
		If Environ("VFBE_TEST_FILE") <> "" Then
			OpenFiles Environ("VFBE_TEST_FILE")
			ThreadCounter(ThreadCreate_(@CompileAndRun))
			Exit Sub
		End If
	#endif
	Select Case WhenVisualFBEditorStarts
	Case 3:
		Select Case LastOpenedFileType
		Case 0: OpenFiles GetFullPath(*RecentFiles)
		Case 1: OpenFiles GetFullPath(*RecentSession)
		Case 2: OpenFiles GetFullPath(*RecentFolder)
		Case 3: OpenFiles GetFullPath(*RecentProject)
		Case 4: OpenFiles GetFullPath(*RecentFile)
		End Select
	End Select
	'frmMain.RequestAlign
End Sub

Function utf16BeByte2wchars( ta() As UByte ) ByRef As WString
	Type mstring
		p As WString Ptr ' pointer to wstring buffer
		l As UInteger ' length of string
	End Type
	Dim a As UInteger = 0
	Dim tal As UInteger = UBound(ta)
	Dim mstr As mstring
	
	'this is never deallocated..
	mstr.p = _Allocate( 0.25 * (tal + 1) * Len(WString))
	
	' iterate array
	Do While a <= tal
		(*mstr.p)[mstr.l] = 256 * ta(a) + ta(a + 1)
		a += 2
		mstr.l += 1
	Loop
	
	(*mstr.p)[mstr.l] = 0
	Function = *mstr.p
End Function

Sub frmMain_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	#ifdef __USE_COCOA__
		'The test of Compile (mff/Apple/test-compile-server.py)
		If Environ("VFBE_WEB_SERVER") <> "" Then StartWebIDEServer(False)
	#endif
	Var MainMaximized = iniSettings.ReadBool("MainWindow", "Maximized", False)
	If MainMaximized Then frmMain.WindowState = WindowStates.wsMaximized
	#ifdef __USE_GTK__
		tabItemHeight = tabLeft.ItemHeight(0) + 4 + 5
		tabPinTop = tabItemHeight
		If Not GetLeftClosedStyle Then pnlLeftPin.Top = tabPinTop
		If Not GetRightClosedStyle Then pnlRightPin.Top = tabPinTop
		'The panels were closed in OnCreate, before the tabs were shown: the size of their strip is known now
		If LeftPanelClosed Then CloseLeft
		If RightPanelClosed Then CloseRight
		If BottomPanelClosed Then CloseBottom
		pnlBottomPin.Width = tabItemHeight
		#ifndef __USE_GTK2__
			' The buttons of GTK3 and GTK4 (with the padding of the toolbar) are wider than the tab height:
			' the toolbar aligned to the right of the narrower pin panel is cut off on the left
			Dim As gint tbBottomMinWidth
			gtk_widget_set_size_request(tbBottom.Handle, -1, -1)
			#ifdef __USE_GTK4__
				gtk_widget_measure(tbBottom.Handle, GTK_ORIENTATION_HORIZONTAL, -1, @tbBottomMinWidth, NULL, NULL, NULL)
			#else
				gtk_widget_get_preferred_width(tbBottom.Handle, @tbBottomMinWidth, NULL)
			#endif
			pnlBottomPin.Width = Max(tabItemHeight, tbBottom.UnScaleX(tbBottomMinWidth))
			tbBottom.Width = pnlBottomPin.Width
		#endif
		pnlPropertyValue.Visible = False
		tbBottom.Buttons.Item("EraseImmediateWindow")->Visible = False
		tbBottom.Buttons.Item("ShowErrors")->Visible = False
		tbBottom.Buttons.Item("ShowWarnings")->Visible = False
		tbBottom.Buttons.Item("ShowMessages")->Visible = False
		tbBottom.Buttons.Item("AddWatch")->Visible = False
		tbBottom.Buttons.Item("RemoveWatch")->Visible = False
		tbBottom.Buttons.Item("Update")->Visible = False
	#else
		
	#endif
	
	pfSplash->CloseForm
	
	Dim As UString File = CommandLineFiles()
	Dim As Boolean bFileOpening = File <> ""
	If bSharedFind Then
		Select Case WhenVisualFBEditorStarts
		Case 1: If (Not bFileOpening) AndAlso Environ("VFBE_TEST_FILE") = "" AndAlso Environ("VFBE_TEST_OPEN") = "" Then NewProject 'pfTemplates->ShowModal
		Case 2: If Not bFileOpening Then AddNew ExePath & Slash & "Templates" & Slash & WGet(DefaultProjectFile)
		Case 3:
			'Select Case LastOpenedFileType
			'Case 0: OpenFiles GetFullPath(*RecentFiles)
			'Case 1: OpenFiles GetFullPath(*RecentSession)
			'Case 2: OpenFiles GetFullPath(*RecentFolder)
			'Case 3: OpenFiles GetFullPath(*RecentProject)
			'Case 4: OpenFiles GetFullPath(*RecentFile)
			'End Select
		End Select
	End If
	If bFileOpening Then
		OpenCommandLineFiles File
	End If
	'	Var FILE = Command(-1)
	'	Var Pos1 = InStr(file, "2>CON")
	'	If Pos1 > 0 Then file = Left(file, Pos1 - 1)
	'	If FILE <> "" AndAlso Right(LCase(FILE), 4) <> ".exe" Then
	'		OpenFiles GetFullPath(FILE)
	'	ElseIf bFind Then
	'		WLet RecentFiles, iniSettings.ReadString("MainWindow", "RecentFiles", "")
	'		Select Case WhenVisualFBEditorStarts
	'		Case 1: NewProject 'pfTemplates->ShowModal
	'		Case 2: AddNew WGet(DefaultProjectFile)
	'		Case 3: WLet RecentFiles, iniSettings.ReadString("MainWindow", "RecentFiles", "")
	'			'Auto Load the last one.
	'			OpenFiles GetFullPath(*RecentFiles)
	'		End Select
	'	End If
	'iPhone: the tips of the desktop do not fit on the screen
	#ifndef __USE_UIKIT__
		If ShowTipoftheDay AndAlso Environ("VFBE_TEST_FILE") = "" AndAlso Environ("VFBE_TEST_OPEN") = "" Then frmTipOfDay.ShowModal *pfrmMain
	#endif
	
End Sub

#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__)
	Function FileTimeToVariantTime(ByRef FT As FILETIME) As DATE_
		Return FT
	End Function

	Function GetFileLastWriteTime(ByRef FileName As WString) As FILETIME
		If Not FileExists(FileName) Then Return 0
		Return FileDateTime(FileName)
	End Function
#elseif Not defined(__USE_GTK__)
	Function FileTimeToVariantTime(ByRef FT As FILETIME) As DATE_
		Dim dt As DATE_, ST As SYSTEMTIME
		FileTimeToSystemTime(@FT, @ST)
		SystemTimeToVariantTime @ST, @dt
		Return dt
	End Function
	
	Function GetFileLastWriteTime(ByRef FileName As WString) As FILETIME
		Dim fd As WIN32_FIND_DATAW
		Dim hFind As HANDLE = FindFirstFile(FileName, @fd)
		If hFind <> INVALID_HANDLE_VALUE Then
			FindClose hFind
			Return fd.ftLastWriteTime
		End If
	End Function
#endif

Sub frmMain_ActivateApp(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
	#ifndef __USE_GTK__
		Static bInActivateApp As Boolean
		If bInActivateApp Then Exit Sub
		bInActivateApp = True
		Dim tb As TabWindow Ptr
		For j As Integer = 0 To TabPanels.Count - 1
			Var ptabCode = @Cast(TabPanel Ptr, TabPanels.Item(j))->tabCode
			For i As Integer = 0 To ptabCode->TabCount - 1
				tb = Cast(TabWindow Ptr, ptabCode->Tab(i))
				If InStr(tb->FileName, "/") > 0 OrElse InStr(tb->FileName, "\") > 0 Then
					If FileTimeToVariantTime(GetFileLastWriteTime(tb->FileName)) <> FileTimeToVariantTime(tb->DateFileTime) Then
						If MsgBox(tb->FileName & !"\r" & ML("File was changed by another application. Reload it?"), ML("File Changed"), mtQuestion, btYesNo) = mrYes Then
							tb->txtCode.Changing "Reload"
							tb->txtCode.LoadFromFile(tb->FileName, tb->FileEncoding, tb->NewLineType)
							tb->txtCode.Changed "Reload"
						End If
					End If
					tb->DateFileTime = GetFileLastWriteTime(tb->FileName)
				End If
			Next i
		Next j
		bInActivateApp = False
	#endif
End Sub

Sub SaveMRU
	Dim As Integer i, MRUStart
	MRUStart = Max(MRUAIChat.Count - miRecentMax, 0)
	For i = MRUStart To MRUAIChat.Count - 1
		iniSettings.WriteString("MRUAIChat", "MRUAIChat_0" & WStr(i - MRUStart), MRUAIChat.Item(i))
	Next
	For i = i To miRecentMax
		iniSettings.KeyRemove("MRUAIChat", "MRUAIChat_0" & WStr(i))
	Next
	MRUStart = Max(MRUFiles.Count - miRecentMax, 0)
	For i = MRUStart To MRUFiles.Count - 1
		iniSettings.WriteString("MRUFiles", "MRUFile_0" & WStr(i - MRUStart), MRUFiles.Item(i))
	Next
	For i = i To miRecentMax
		iniSettings.KeyRemove("MRUFiles", "MRUFile_0" & WStr(i))
	Next
	MRUStart = Max(MRUFolders.Count - miRecentMax, 0)
	For i = MRUStart To MRUFolders.Count - 1
		iniSettings.WriteString("MRUFolders", "MRUFolder_0" & WStr(i - MRUStart), MRUFolders.Item(i))
	Next
	For i = i To miRecentMax
		iniSettings.KeyRemove("MRUFolders", "MRUFolder_0" & WStr(i))
	Next
	MRUStart = Max(MRUProjects.Count - miRecentMax, 0)
	For i = MRUStart To MRUProjects.Count - 1
		iniSettings.WriteString("MRUProjects", "MRUProject_0" & WStr(i - MRUStart), MRUProjects.Item(i))
	Next
	For i = i To miRecentMax
		iniSettings.KeyRemove("MRUProjects", "MRUProject_0" & WStr(i))
	Next
	MRUStart = Max(MRUSessions.Count - miRecentMax, 0)
	For i = MRUStart To MRUSessions.Count - 1
		iniSettings.WriteString("MRUSessions", "MRUSession_0" & WStr(i - MRUStart), MRUSessions.Item(i))
	Next
	For i = i To miRecentMax
		iniSettings.KeyRemove("MRUSessions", "MRUSession_0" & WStr(i))
	Next
End Sub

Sub frmMain_Close(ByRef Designer As My.Sys.Object, ByRef Sender As Form, ByRef Action As Integer)
	#ifndef __FB_JS__ 'WebAssembly has no computed gotos (fb_ErrorSetHandler)
		On Error Goto ErrorHandler
	#endif
	If AutoSaveSession AndAlso SessionOpened AndAlso Trim(*RecentSession) <> "" Then
		SaveSession(True)
	End If
	If Not CloseSession Then Action = 0: Return
	FormClosing = True
	EndSuggestions
	If AIMessages.Count > 0 Then
		Dim As WString * MAX_PATH FileName = IIf(RecentAIChat, *RecentAIChat, Mid(FormatFileName(Left(AIMessages.Item(0)->Key, 50)) & Format(Now, "yyyymmdd_hhmm") & ".md", 16))
		Dim As UString ChatDirectory = GetAIChatDirectory()
		If ChatDirectory = "" Then Action = 0: Return
		If Not MRUAIChat.Contains(FileName) Then
			MRUAIChat.Add FileName
			miRecentAIChat->Add(FileName, "", FileName, @mClickAIChat)
		End If
		AIMessages.SaveToFile(ChatDirectory & FileName)
		AIChatSaveSession(ChatDirectory & FileName)
		AIMessages.Clear
	End If
	If frmMain.WindowState <> WindowStates.wsMaximized Then
		iniSettings.WriteInteger("MainWindow", "Width", frmMain.Width)
		iniSettings.WriteInteger("MainWindow", "Height", frmMain.Height)
	End If
	iniSettings.WriteBool("MainWindow", "Maximized", frmMain.WindowState = WindowStates.wsMaximized)
	iniSettings.WriteBool("MainWindow", "LeftClosed", GetLeftClosedStyle)
	iniSettings.WriteInteger("MainWindow", "LeftWidth", tabLeftWidth)
	iniSettings.WriteBool("MainWindow", "RightClosed", GetRightClosedStyle)
	iniSettings.WriteInteger("MainWindow", "RightWidth", tabRightWidth)
	iniSettings.WriteBool("MainWindow", "BottomClosed", GetBottomClosedStyle)
	iniSettings.WriteInteger("MainWindow", "BottomHeight", tabBottomHeight)
	iniSettings.WriteBool("MainWindow", "ProjectFolders", ShowProjectFolders)
	iniSettings.WriteBool("MainWindow", "ToolLabels", tbForm.Buttons.Item(0)->Checked)
	iniSettings.WriteBool("MainWindow", "UseDebugger", UseDebugger)
	'iniSettings.WriteInteger("MainWindow", "Subsystem", IIf(tbtConsole->Checked, 1, IIf(tbtGUI->Checked, 2, 0)))
	iniSettings.WriteBool("MainWindow", "ShowMainToolBar", ShowMainToolBar)
	iniSettings.WriteBool("MainWindow", "ShowStandardToolBar", ShowStandardToolBar)
	iniSettings.WriteBool("MainWindow", "ShowEditToolBar", ShowEditToolBar)
	iniSettings.WriteBool("MainWindow", "ShowProjectToolBar", ShowProjectToolBar)
	iniSettings.WriteBool("MainWindow", "ShowBuildToolBar", ShowBuildToolBar)
	iniSettings.WriteBool("MainWindow", "ShowRunToolBar", ShowRunToolBar)
	iniSettings.WriteInteger("MainWindow", "MainHeight", frmMain.Height)
	iniSettings.WriteInteger("MainWindow", "ShowTipoftheDayIndex", ShowTipoftheDayIndex)
	iniSettings.WriteBool("MainWindow", "ShowTipoftheDay", ShowTipoftheDay)
	iniSettings.WriteString("MainWindow", "ProjectParent", tpProject->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ProjectIndex", tpProject->Parent->IndexOfTab(tpProject))
	iniSettings.WriteString("MainWindow", "ToolBoxParent", tpToolbox->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ToolBoxIndex", tpToolbox->Parent->IndexOfTab(tpToolbox))
	iniSettings.WriteString("MainWindow", "AIAgentParent", tpAIAgent->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "AIChatsWidth", pnlAIChatsSide.Width)
	iniSettings.WriteBool("MainWindow", "AIChatsVisible", AIChatsVisible)
	iniSettings.WriteInteger("MainWindow", "AIAgentIndex", tpAIAgent->Parent->IndexOfTab(tpAIAgent))
	iniSettings.WriteString("MainWindow", "PropertiesParent", tpProperties->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "PropertiesIndex", tpProperties->Parent->IndexOfTab(tpProperties))
	iniSettings.WriteString("MainWindow", "EventsParent", tpEvents->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "EventsIndex", tpEvents->Parent->IndexOfTab(tpEvents))
	iniSettings.WriteString("MainWindow", "OutputParent", tpOutput->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "OutputIndex", tpOutput->Parent->IndexOfTab(tpOutput))
	iniSettings.WriteString("MainWindow", "ProblemsParent", tpProblems->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ProblemsIndex", tpProblems->Parent->IndexOfTab(tpProblems))
	iniSettings.WriteBool("MainWindow", "ShowErrors", ShowErrors)
	iniSettings.WriteBool("MainWindow", "ShowWarnings", ShowWarnings)
	iniSettings.WriteBool("MainWindow", "ShowMessages", ShowInfos)
	iniSettings.WriteString("MainWindow", "SuggestionsParent", tpSuggestions->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "SuggestionsIndex", tpSuggestions->Parent->IndexOfTab(tpSuggestions))
	iniSettings.WriteString("MainWindow", "FindParent", tpFind->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "FindIndex", tpFind->Parent->IndexOfTab(tpFind))
	iniSettings.WriteString("MainWindow", "ToDoParent", tpToDo->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ToDoIndex", tpToDo->Parent->IndexOfTab(tpToDo))
	iniSettings.WriteString("MainWindow", "ChangeLogParent", tpChangeLog->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ChangeLogIndex", tpChangeLog->Parent->IndexOfTab(tpChangeLog))
	iniSettings.WriteString("MainWindow", "ImmediateParent", tpImmediate->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ImmediateIndex", tpImmediate->Parent->IndexOfTab(tpImmediate))
	iniSettings.WriteBool("Debugger", "ListViewIntegrated", DbgViewListIntegrated)
	iniSettings.WriteBool("Debugger", "ListViewExternal", DbgViewListExternal)
	iniSettings.WriteString("MainWindow", "LocalsParent", tpLocals->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "LocalsIndex", tpLocals->Parent->IndexOfTab(tpLocals))
	iniSettings.WriteString("MainWindow", "GlobalsParent", tpGlobals->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "GlobalsIndex", tpGlobals->Parent->IndexOfTab(tpGlobals))
	iniSettings.WriteString("MainWindow", "ProceduresParent", tpProcedures->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ProceduresIndex", tpProcedures->Parent->IndexOfTab(tpProcedures))
	iniSettings.WriteString("MainWindow", "ThreadsParent", tpThreads->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ThreadsIndex", tpThreads->Parent->IndexOfTab(tpThreads))
	iniSettings.WriteString("MainWindow", "WatchesParent", tpWatches->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "WatchesIndex", tpWatches->Parent->IndexOfTab(tpWatches))
	iniSettings.WriteString("MainWindow", "MemoryParent", tpMemory->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "MemoryIndex", tpMemory->Parent->IndexOfTab(tpMemory))
	iniSettings.WriteString("MainWindow", "ProfilerParent", tpProfiler->Parent->Name)
	iniSettings.WriteInteger("MainWindow", "ProfilerIndex", tpProfiler->Parent->IndexOfTab(tpProfiler))
	iniSettings.WriteInteger("Options", "HistoryCodeCleanDay", HistoryCodeCleanDay)
	
	SaveMRU
	
	iniSettings.WriteString("MainWindow", "RecentFiles", *RecentFiles)
	iniSettings.WriteString("MainWindow", "RecentFile", *RecentFile)
	iniSettings.WriteString("MainWindow", "RecentProject", *RecentProject)
	iniSettings.WriteString("MainWindow", "RecentFolder", *RecentFolder)
	iniSettings.WriteString("MainWindow", "RecentSession", *RecentSession)
	If mChangeLogEdited Then txtChangeLog.SaveToFile(GetUserChangeLogPath(StringExtract(MainNode->Text, ".") & "_Change.log")) '
	UnLoadAddins
	Exit Sub
	ErrorHandler:
	MsgBox ErrDescription(Err) & " (" & Err & ") " & _
	"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
	"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
	"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
End Sub

Sub frmMain_Message(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef Msg As Message)
	#ifdef __USE_WINAPI__
		Select Case Msg.Msg
		Case WM_COPYDATA
			Dim pCDS As COPYDATASTRUCT Ptr = Cast(COPYDATASTRUCT Ptr, Msg.lParam)
			Dim As ZString Ptr FileNameFromCmdLine = Cast(ZString Ptr, pCDS->lpData)
			If FileNameFromCmdLine <> 0 Then
				OpenCommandLineFiles WStr(*FileNameFromCmdLine)
				If frmMain.WindowState = WindowStates.wsMinimized Then ShowWindow frmMain.Handle, SW_RESTORE
				SetForegroundWindow frmMain.Handle
				SetFocus frmMain.Handle
				Msg.Result = -1
				Return
			End If
		#ifdef __USE_EXTERNAL_DEBUGGERS__
		Case WM_DBGCALL
			'A line or a message of lldb, gdb/MI or DAP (DbgCallInUIThread of DebugCommon.bas)
			DbgHandleCall Msg.lParam
			Msg.Result = -1
			Return
		#endif
		End Select
	#endif
End Sub

Sub ToolBar_MouseUp(ByRef Designer As My.Sys.Object, ByRef Sender As Control, MouseButton As Integer, x As Integer, y As Integer, Shift As Integer)
	If MouseButton <> 1 Then Exit Sub
	Sender.ContextMenu = miToolBars->SubMenu
End Sub

pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Command bars"): pApp->DoEvents
tbStandard.OnMouseUp = @ToolBar_MouseUp
tbEdit.OnMouseUp = @ToolBar_MouseUp
tbProject.OnMouseUp = @ToolBar_MouseUp
tbFormat.OnMouseUp = @ToolBar_MouseUp
tbBuild.OnMouseUp = @ToolBar_MouseUp
tbDebug.OnMouseUp = @ToolBar_MouseUp
tbRun.OnMouseUp = @ToolBar_MouseUp


MainReBar.Name = "MainReBar"
MainReBar.Align = DockStyle.alTop

rbLeft.Name = "LeftReBar"
rbLeft.Align = DockStyle.alLeft

rbRight.Name = "LeftReBar"
rbRight.Align = DockStyle.alRight

rbBottom.Name = "BottomReBar"
rbBottom.Align = DockStyle.alBottom

frmMain.Name = "frmMain"
frmMain.KeyPreview = True
#ifdef __USE_GTK__
	frmMain.Icon.LoadFromFile(ExePath & "/Resources/VisualFBEditor.ico")
#elseif defined(__USE_COCOA__)
	'macOS: the icon of the Dock (Resources/VisualFBEditor.ico)
	frmMain.Icon.LoadFromResourceName("VisualFBEditor")
#else
	frmMain.Icon.LoadFromResourceID(1)
#endif
'frmMain.StartPosition = FormStartPosition.DefaultBounds
frmMain.MainForm = True
#ifdef __FB_64BIT__
	frmMain.Text = "Visual FB Editor (x64)"
#else
	frmMain.Text = "Visual FB Editor (x32)"
#endif
frmMain.OnActiveControlChange = @frmMain_ActiveControlChanged
frmMain.OnActivateApp = @frmMain_ActivateApp
frmMain.OnKeyDown = @frmMain_KeyDown
frmMain.OnResize = @frmMain_Resize
frmMain.OnCreate = @frmMain_Create
frmMain.OnShow = @frmMain_Show
frmMain.OnClose = @frmMain_Close
frmMain.OnDropFile = @frmMain_DropFile
frmMain.OnMessage = @frmMain_Message
frmMain.Menu = @mnuMain
'#ifndef __USE_GTK__
MainReBar.Add @tbStandard
MainReBar.Add @tbEdit
MainReBar.Add @tbProject
MainReBar.Add @tbBuild
MainReBar.Add @tbDebug
MainReBar.Add @tbRun
MainReBar.Add @tbFormat
'rbBottom.Add @tbFormat
frmMain.Add @MainReBar
'frmMain.Add @rbLeft
'frmMain.Add @rbRight
'#else
'	tbStandard.Align = DockStyle.alTop
'	frmMain.Add @tbStandard
'#endif
pfSplash->lblProcess.Text = ML("Load On Startup") & ": " & ML("Main Form"): pApp->DoEvents
frmMain.Add @stBar
'frmMain.Add @rbBottom
frmMain.Add @pnlLeft
frmMain.Add @splLeft
frmMain.Add @pnlRight
frmMain.Add @splRight
frmMain.Add @pnlBottom
frmMain.Add @splBottom
frmMain.Add ptabPanel
frmMain.Show

Sub OnProgramStart() Constructor
	'	pfSplash = @fSplash
	'	pfSplash->Show
End Sub

#ifdef __USE_WINAPI__
	'Waits until the end of the thread, but not after WaitEnd (Timer). ThreadCreate returns a pointer to FBTHREAD
	'of the runtime library, not a handle: the handle of Windows is its first field
	Sub WaitThreadEnd(Thread As Any Ptr, WaitEnd As Double)
		If Thread = 0 Then Exit Sub
		Dim As HANDLE hThread = *Cast(HANDLE Ptr, Thread)
		Do
			Dim As Double Remaining = WaitEnd - Timer
			'The messages are handled: the thread can send them to the controls and wait for the answer
			If MsgWaitForMultipleObjects(1, @hThread, False, IIf(Remaining > 0, CInt(Remaining * 1000), 0), QS_ALLINPUT) <> WAIT_OBJECT_0 + 1 Then Exit Do
			pApp->DoEvents
		Loop While Timer < WaitEnd
	End Sub
#endif

Sub OnProgramQuit() Destructor
	If bQuitting Then Exit Sub
	#ifdef __USE_WINAPI__
		'等待仍在运行的后台工作线程结束后再继续退出：
		'进程退出时 LdrShutdownProcess 会逐一卸载 DLL（如 ntmarta），若仍有线程（文件加载、
		'智能提示加载、AI 请求等）在使用这些 DLL，DLL 卸载会与线程竞争导致退出时崩溃
		'All together at most 3 seconds: a thread can wait for a program that is still running (RunProgram, RunCmd)
		Dim As Double WaitEnd = Timer + 3
		For i As Integer = 0 To Threads.Count - 1
			WaitThreadEnd Threads.Item(i), WaitEnd
		Next
		WaitThreadEnd AIThread, WaitEnd
		AIThread = 0
	#endif
	WDeAllocate(ProjectsPath)
	WDeAllocate(LastOpenPath)
	WDeAllocate(DefaultMakeTool)
	WDeAllocate(CurrentMakeTool1)
	WDeAllocate(CurrentMakeTool2)
	WDeAllocate(MakeToolPath1)
	WDeAllocate(MakeToolPath2)
	WDeAllocate(DefaultAIAgent)
	WDeAllocate(CurrentAIAgent)
	WDeAllocate(DefaultDebugger32)
	WDeAllocate(DefaultDebugger64)
	WDeAllocate(GDBDebugger32)
	WDeAllocate(GDBDebugger64)
	WDeAllocate(CurrentDebugger32)
	WDeAllocate(CurrentDebugger64)
	WDeAllocate(Debugger32Path)
	WDeAllocate(Debugger64Path)
	WDeAllocate(GDBDebugger32Path)
	WDeAllocate(GDBDebugger64Path)
	WDeAllocate(LLDBDebugger32)
	WDeAllocate(LLDBDebugger64)
	WDeAllocate(LLDBDebugger32Path)
	WDeAllocate(LLDBDebugger64Path)
	WDeAllocate(DefaultTerminal)
	WDeAllocate(CurrentTerminal)
	WDeAllocate(TerminalPath)
	WDeAllocate(DefaultCompiler32)
	WDeAllocate(CurrentCompiler32)
	WDeAllocate(DefaultCompiler64)
	WDeAllocate(CurrentCompiler64)
	WDeAllocate(Compiler32Path)
	WDeAllocate(Compiler64Path)
	WDeAllocate(Compiler32Arguments)
	WDeAllocate(Compiler64Arguments)
	WDeAllocate(Make1Arguments)
	WDeAllocate(Make2Arguments)
	WDeAllocate(RunArguments)
	WDeAllocate(Debug32Arguments)
	WDeAllocate(Debug64Arguments)
	WDeAllocate(RecentAIChat)
	WDeAllocate(RecentFiles)
	WDeAllocate(RecentFile)
	WDeAllocate(RecentProject)
	WDeAllocate(RecentFolder)
	WDeAllocate(RecentSession)
	If AISystem_PromoptPtr Then _Deallocate(AISystem_PromoptPtr)
	If AIPostDataPtr_1st Then _Deallocate(AIPostDataPtr_1st)
	If AIPostDataPtr_2nd Then _Deallocate(AIPostDataPtr_2nd)
	If AIBodyWStringPtr Then _Deallocate(AIBodyWStringPtr)
	If AIBodyWStringSavePtr Then _Deallocate(AIBodyWStringSavePtr )
	If AIAssistantsAnswersPtr Then _Deallocate(AIAssistantsAnswersPtr)
	WDeAllocate(DefaultHelp)
	WDeAllocate(HelpPath)
	WDeAllocate(DefaultBuildConfiguration)
	WDeAllocate(KeywordsHelpPath)
	WDeAllocate(AsmKeywordsHelpPath)
	WDeAllocate(CurrentInterfaceTheme)
	WDeAllocate(CurrentTheme)
	WDeAllocate(DefaultProjectFile)
	WDeAllocate(EditorFontName)
	WDeAllocate(InterfaceFontName)
	WDeAllocate(MFFPath)
	WDeAllocate(MFFDll)
	WDeAllocate(gSearchSave)
	WDeAllocate(EnvironmentVariables)
	WDeAllocate(CommandPromptFolder)
	_Deallocate(filenumbers)
	'For i As Integer = 0 To Threads.Count - 1
	'	If Threads.Item(i) <> 0 Then ThreadWait Threads.Item(i)
	'Next
	MutexDestroy tlockToDo
	MutexDestroy tlock
	MutexDestroy tlockCount
	MutexDestroy tlockIncludeFiles
	MutexDestroy tlockLoadPaths
	MutexDestroy tlockSave
	MutexDestroy tlockGDB
	MutexDestroy tlockSuggestions
	#ifdef __USE_WINAPI__
		UnloadD2D1
	#endif
	Dim As UserToolType Ptr tt
	#ifndef __USE_GTK__
		For i As Integer = 0 To Tools.Count - 1
			_Delete(Cast(UserToolType Ptr, Tools.Item(i)))
		Next
	#endif
	Dim As ToolType Ptr Tool
	For i As Integer = 0 To pCompilers->Count - 1
		Tool = pCompilers->Item(i)->Object
		_Delete(Tool)
	Next i
	For i As Integer = 0 To pMakeTools->Count - 1
		Tool = pMakeTools->Item(i)->Object
		_Delete(Tool)
	Next i
	For i As Integer = 0 To pDebuggers->Count - 1
		Tool = pDebuggers->Item(i)->Object
		_Delete(Tool)
	Next i
	For i As Integer = 0 To pTerminals->Count - 1
		Tool = pTerminals->Item(i)->Object
		_Delete(Tool)
	Next i
	For i As Integer = 0 To pOtherEditors->Count - 1
		Tool = pOtherEditors->Item(i)->Object
		_Delete(Tool)
	Next i
	Dim As ModelInfo Ptr Model
	For i As Integer = 0 To pAIAgents->Count - 1
		Model = pAIAgents->Item(i)->Object
		_Delete(Model)
	Next i
	Dim As WStringOrStringList Ptr keywordlist
	For i As Integer = 0 To KeywordLists.Count - 1
		keywordlist = KeywordLists.Object(i)
		_Delete(keywordlist)
	Next i
	Dim As TabPanel Ptr tp
	#ifndef __USE_GTK__
		For i As Integer = 0 To TabPanels.Count - 1
			tp = TabPanels.Item(i)
			_Delete(tp)
		Next i
	#endif
	Dim As EditControlContent Ptr File
	For i As Integer = IncludeFiles.Count - 1 To 0 Step -1
		File = IncludeFiles.Object(i)
		If File Then _Delete(File)
	Next
	IncludeFiles.Clear
	#ifndef __USE_GTK__
		Dim As Library Ptr CtlLibrary
		For i As Integer = 0 To ControlLibraries.Count - 1
			CtlLibrary = ControlLibraries.Item(i)
			_Delete(CtlLibrary)
		Next
	#endif
	Dim As TypeElement Ptr te, te1
	For i As Integer = pGlobalNamespaces->Count - 1 To 0 Step -1
		te = pGlobalNamespaces->Object(i)
		For j As Integer = te->Elements.Count - 1 To 0 Step -1
			te1 = te->Elements.Object(j)
			te->Elements.Remove j
		Next
		_Delete( Cast(TypeElement Ptr, pGlobalNamespaces->Object(i)))
	Next
	For i As Integer = Snippets.Count - 1 To 0 Step -1
		te = Snippets.Object(i)
		For j As Integer = te->Elements.Count - 1 To 0 Step -1
			_Delete( Cast(TypeElement Ptr, te->Elements.Object(j)))
		Next
		te->Elements.Clear
		_Delete( Cast(TypeElement Ptr, Snippets.Object(i)))
	Next
	For i As Integer = pComps->Count - 1 To 0 Step -1
		DeleteFromTypeElement(pComps->Object(i))
		'te = pComps->Object(i)
		'For j As Integer = te->Elements.Count - 1 To 0 Step -1
		'	_Delete( Cast(TypeElement Ptr, te->Elements.Object(j)))
		'Next
		'te->Elements.Clear
		'_Delete( Cast(TypeElement Ptr, pComps->Object(i)))
		''pComps->Remove i
	Next
	For i As Integer = pGlobalTypes->Count - 1 To 0 Step -1
		DeleteFromTypeElement(pGlobalTypes->Object(i))
		'te = pGlobalTypes->Object(i)
		'For j As Integer = te->Elements.Count - 1 To 0 Step -1
		'	_Delete( Cast(TypeElement Ptr, te->Elements.Object(j)))
		'Next
		'te->Elements.Clear
		'_Delete( Cast(TypeElement Ptr, pGlobalTypes->Object(i)))
		''pGlobalTypes->Remove i
	Next
	For i As Integer = TypesInFunc.Count - 1 To 0 Step -1
		te = TypesInFunc.Object(i)
		For j As Integer = te->Elements.Count - 1 To 0 Step -1
			_Delete( Cast(TypeElement Ptr, te->Elements.Object(j)))
		Next
		te->Elements.Clear
		_Delete( Cast(TypeElement Ptr, TypesInFunc.Object(i)))
	Next
	For i As Integer = pGlobalEnums->Count - 1 To 0 Step -1
		te = pGlobalEnums->Object(i)
		For j As Integer = te->Elements.Count - 1 To 0 Step -1
			_Delete( Cast(TypeElement Ptr, te->Elements.Object(j)))
		Next
		te->Elements.Clear
		_Delete( Cast(TypeElement Ptr, pGlobalEnums->Object(i)))
		'pGlobalEnums->Remove i
	Next
	For i As Integer = EnumsInFunc.Count - 1 To 0 Step -1
		te = EnumsInFunc.Object(i)
		For j As Integer = te->Elements.Count - 1 To 0 Step -1
			_Delete( Cast(TypeElement Ptr, te->Elements.Object(j)))
		Next
		te->Elements.Clear
		_Delete( Cast(TypeElement Ptr, EnumsInFunc.Object(i)))
	Next
	For i As Integer = pGlobalFunctions->Count - 1 To 0 Step -1
		te = pGlobalFunctions->Object(i)
		_Delete( Cast(TypeElement Ptr, pGlobalFunctions->Object(i)))
		'pGlobalFunctions->Remove i
	Next
	For i As Integer = GlobalFunctionsHelp.Count - 1 To 0 Step -1
		te = GlobalFunctionsHelp.Object(i)
		_Delete( Cast(TypeElement Ptr, GlobalFunctionsHelp.Object(i)))
		'GlobalFunctionsHelp.Remove i
	Next
	For i As Integer = GlobalAsmFunctionsHelp.Count - 1 To 0 Step -1
		te = GlobalAsmFunctionsHelp.Object(i)
		_Delete( Cast(TypeElement Ptr, GlobalAsmFunctionsHelp.Object(i)))
		'GlobalAsmFunctionsHelp.Remove i
	Next
	For i As Integer = pGlobalTypeProcedures->Count - 1 To 0 Step -1
		te = pGlobalTypeProcedures->Object(i)
		_Delete( Cast(TypeElement Ptr, pGlobalTypeProcedures->Object(i)))
		'pGlobalFunctions->Remove i
	Next
	For i As Integer = pGlobalArgs->Count - 1 To 0 Step -1
		te = pGlobalArgs->Object(i)
		_Delete( Cast(TypeElement Ptr, pGlobalArgs->Object(i)))
		'pGlobalArgs->Remove i
	Next
End Sub