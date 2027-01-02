'#########################################################
'#  Main.bi                                              #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#           Liu XiaLin (LiuZiQi.HK@hotmail.com)         #
'#########################################################

#ifdef __FB_WIN32__
	#define UNICODE
	#include once "windows.bi"
	#include once "win/shlobj.bi"
#endif
#include once "mff/WStringList.bi"
#include once "mff/Dictionary.bi"
#include once "mff/Form.bi"
#include once "mff/ComboBoxEdit.bi"
#include once "mff/CommandButton.bi"
#include once "mff/Dialogs.bi"
'macOS: NSSavePanel of SaveFileDialog asks itself whether to replace an existing file (the IDE asked a second time)
'GTK4: the file chooser always asks it, it cannot be turned off as in GTK3 (gtk_file_chooser_set_do_overwrite_confirmation)
#if defined(__USE_COCOA__) OrElse defined(__USE_GTK4__)
	Const SaveDialogAsksOverwrite = True
#else
	Const SaveDialogAsksOverwrite = False
#endif
#include once "mff/TreeView.bi"
#include once "mff/TreeListView.bi"
#include once "mff/ProgressBar.bi"
#include once "mff/TabControl.bi"
#include once "mff/ToolPalette.bi"
#include once "mff/TextBox.bi"
#include once "mff/StatusBar.bi" 'David Change
#include once "mff/IniFile.bi"
#include once "mff/HTTP.bi"
#include once "mff/PageSetupDialog.bi"
#include once "mff/PrintDialog.bi"
#include once "mff/PrintPreviewDialog.bi"
#include once "mff/Printer.bi"

#ifdef __USE_JNI__
	'Android: the settings of a small screen (the asset mffapp.zip of the APK has no settings of Windows / Linux)
	#define SettingsPath ExePath & "/Settings/VisualFBEditorAndroid.ini"
#elseif defined(__USE_UIKIT__)
	'iOS: the settings of a small screen (the panels are closed at the start, like on Android)
	#define SettingsPath ExePath & "/Settings/VisualFBEditoriOS.ini"
#elseif Not defined(__USE_GTK__)
	#ifdef __FB_64BIT__
		#define SettingsPath ExePath & "/Settings/VisualFBEditor64.ini"
	#else
		#define SettingsPath ExePath & "/Settings/VisualFBEditor32.ini"
	#endif
#else
	#ifndef __USE_GTK2__
		#ifdef __FB_WIN32__
			#ifdef __FB_64BIT__
				#ifdef __USE_GTK4__
					#define SettingsPath ExePath & "/Settings/VisualFBEditor64_gtk4.ini"
				#else
					#define SettingsPath ExePath & "/Settings/VisualFBEditor64_gtk3.ini"
				#endif
			#else
				#define SettingsPath ExePath & "/Settings/VisualFBEditor32_gtk3.ini"
			#endif
		#else
			#ifdef __FB_64BIT__
				#ifdef __USE_GTK4__
					#define SettingsPath ExePath & "/Settings/VisualFBEditorX64_gtk4.ini"
				#else
					#define SettingsPath ExePath & "/Settings/VisualFBEditorX64_gtk3.ini"
				#endif
			#else
				#define SettingsPath ExePath & "/Settings/VisualFBEditorX32_gtk3.ini"
			#endif
		#endif
	#else
		#ifdef __FB_WIN32__
			#ifdef __FB_64BIT_
				#define SettingsPath ExePath & "/Settings/VisualFBEditor64_gtk2.ini"
			#else
				#define SettingsPath ExePath & "/Settings/VisualFBEditor32_gtk2.ini"
			#endif
		#else
			#ifdef __FB_64BIT__
				#define SettingsPath ExePath & "/Settings/VisualFBEditorX64_gtk2.ini"
			#else
				#define SettingsPath ExePath & "/Settings/VisualFBEditorX32_gtk2.ini"
			#endif
		#endif
	#endif
#endif

#ifdef __FB_WIN32__
	#define Slash "\"
	#define BackSlash "/"
#else
	#define Slash "/"
	#define BackSlash "\"
	#define MAX_PATH 260
#endif

#if 0
	Type WStringOrStringList As StringList
	Type WStringOrStringListItem As StringListItem
#else
	Type WStringOrStringList As WStringList
	Type WStringOrStringListItem As WStringListItem
#endif

Extern "rtlib"
	Declare Function LineInputWstr Alias "fb_FileLineInputWstr"(ByVal filenumber As Long, ByVal dst As WString Ptr, ByVal maxchars As Integer) As Long
End Extern

Using My.Sys.Forms

Namespace VisualFBEditor
	Type Application Extends My.Application
		Declare Virtual Function ReadProperty(ByRef PropertyName As String) As Any Ptr
		Declare Virtual Function WriteProperty(ByRef PropertyName As String, Value As Any Ptr) As Boolean
	End Type
End Namespace

'#if defined(__FB_WIN32__) AndAlso defined(__USE_GTK__)
'	#define MAX_PATH 260
'#endif

Type HelpOptions
	CurrentPath As WString * MAX_PATH
	CurrentWord As WString * MAX_PATH
End Type
Common Shared As HelpOptions HelpOption

'SetEnviron of fbc calls putenv with the string, which is freed after it, on Linux: the environment
'pointed to freed memory. SetEnvVar takes "Name=Value" like SetEnviron and copies it
Declare Sub SetEnvVar(ByRef NameValue As String)

Declare Function MS cdecl(ByRef V As WString, ...) As UString
Declare Function HK(Key As String, Default As String = "", WithSpace As Boolean = False) As String
Declare Function MP(ByRef V As WString) ByRef As WString
Declare Function MLCompilerFun(ByRef V As WString) ByRef As WString
Declare Function MC(ByRef V As WString) ByRef As WString
Declare Function GetLineWithoutComments(ByRef sLine As WString, ByRef sComment As UString) As UString
Declare Function GetParametersComments(ByRef sText As WString) As UString
Declare Function AIAgentShortName(ByRef Key As WString) As UString
Declare Function AIMaskAPIKey(ByRef APIKey As WString) As UString
Declare Function AIComboKey(ByRef Cbo As ComboBoxEdit, Index As Integer) As UString
Declare Function AIComboIndexOf(ByRef Cbo As ComboBoxEdit, ByRef Key As WString) As Integer
Declare Sub AIComboInsert(ByRef Cbo As ComboBoxEdit, Index As Integer, ByRef Key As WString)
Declare Sub AIComboAdd(ByRef Cbo As ComboBoxEdit, ByRef Key As WString)
Declare Sub AIComboRemove(ByRef Cbo As ComboBoxEdit, Index As Integer)
Declare Sub AIComboSet(ByRef Cbo As ComboBoxEdit, Index As Integer, ByRef Key As WString)
Declare Sub AIComboClear(ByRef Cbo As ComboBoxEdit)
Declare Sub AIChatsFill()
Declare Sub AIChatsSelectOpened()
Declare Sub AIChatOpenName(ByRef ChatName As WString)
Declare Sub AIStateRepaint()
Declare Sub AILoadClaudeSettings()
Declare Sub AIAccountsLoad()
Declare Function AIAccountConfigDir() As UString
Declare Sub AIChatSaveCurrent(ClearAfter As Boolean = True)
Declare Sub AIChatSaveSession(ByRef ChatFile As WString)
Declare Sub AIChatLoadSession(ByRef ChatFile As WString)
Declare Function AIChatLoadFile(ByRef FileName As WString) As Boolean
Declare Function GetVariableParameters(ByRef sName As WString, ByRef sTypeName As WString, ByRef sValue As WString, bConstant As Boolean) As UString
Declare Sub AIResetContext()
Declare Sub AIChatsShow()
Declare Function AIPasteImages() As Boolean
Declare Sub AIRequest(Param As Any Ptr)
Declare Function EscapeJsonForPrompt(ByRef iText As WString) As String
Declare Function EscapeFromJson(ByRef iText As WString) As WString Ptr
Declare Sub SplitAIText(ByRef iText As String, Chunks() As String, chunkSize As Integer = 4000, Overlap As Integer = 0)
Declare Sub PopupClick(ByRef Designer As My.Sys.Object, ByRef Sender As My.Sys.Object)
Declare Sub mClick(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub mClickAIChat(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub mClickMRU(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub mClickHelp(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub mClickTool(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub mClickWindow(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub mClickUseDefine(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub mClickUseGen(ByRef Designer As My.Sys.Object, Sender As My.Sys.Object)
Declare Sub LoadSettings
Declare Sub LoadLanguageTexts

Common Shared As Form Ptr pfrmMain
Common Shared As ComboBoxEdit Ptr pcboBuildConfiguration
Common Shared As SaveFileDialog Ptr pSaveD
Common Shared As ListView Ptr plvSearch, plvToDo
Common Shared As StatusBar Ptr pstBar 'David Changed
Common Shared As TreeListView Ptr plvProperties, plvEvents
Common Shared As ImageList Ptr pimgList, pimgListTools, pimgListAIProviders32, pimgListAIModels32
Common Shared As ProgressBar Ptr pprProgress
Common Shared As CommandButton Ptr pbtnPropertyValue
Common Shared As TextBox Ptr ptxtPropertyValue, ptxtAIRequest
Common Shared As ToolBar Ptr ptbStandard
Common Shared As ToolButton Ptr SelectedTool, tbtUseDefine, tbtUseGen
Common Shared As TabControl Ptr ptabCode, ptabLeft, ptabBottom, ptabRight
Common Shared As TreeView Ptr ptvExplorer
Common Shared As IniFile Ptr piniSettings, piniTheme
Common Shared As MenuItem Ptr mnuUseDebugger, mnuUseProfiler, miHelps, miXizmat, miWindow
Common Shared As MenuItem Ptr miPlainText, miUtf8, miUtf8BOM, miUtf16BOM, miUtf32BOM, miWindowsCRLF, miLinuxLF, miMacOSCR, miUseDefine, miUseGen
Common Shared As HTTPConnection Ptr pHTTPAIAgent
Common Shared As FileEncodings DefaultFileFormat
Common Shared As NewLineTypes DefaultNewLineFormat
Common Shared As Boolean AutoIncrement
Common Shared As Boolean AutoComplete
Common Shared As Boolean AutoSuggestions, ProjectAutoSuggestions
Common Shared As Boolean AutoCreateRC
Common Shared As Boolean AutoCreateBakFiles, gLocalProperties
Common Shared As Boolean AutoSaveSession, SessionOpened
Common Shared As Boolean AddRelativePathsToRecent
Common Shared As Boolean UseMakeOnStartWithCompile
Common Shared As Boolean CreateNonStaticEventHandlers, CreateFormTypesWithoutTypeWord
'Delete and Backspace: with the procedure of an event also its Declare and the line that sets the event are removed
Common Shared As Boolean RemoveBindingsOfDeletedEventHandlers
Common Shared As Boolean PlaceStaticEventHandlersAfterTheConstructor, CreateStaticEventHandlersWithAnUnderscoreAtTheBeginning, CreateEventHandlersWithoutStaticEventHandlerIfEventAllowsIt
Common Shared As Boolean LimitDebug, DisplayWarningsInDebug, TurnOnEnvironmentVariables
Common Shared As Boolean UseDebugger, ParameterInfoShow, LockControls
Common Shared As Boolean CompileGUI, bAIAgentFirstRun
Common Shared As Boolean mFormFindInFile
Common Shared As Boolean InDebug, FormClosing, Restarting, FastRunning, RunningToCursor
'Stop at the first line (Options): Start stops the program at its first line; SkipFirstLineStop: this start runs to the first breakpoint
Common Shared As Boolean StopAtFirstLine, SkipFirstLineStop, ApplyCodeChangesAutomatically
'Edit and Continue (DebugEnc.bas): the last command of fbc of Compile and its folder
Common Shared As WString Ptr EncFbcCommand, EncFbcFolder
Common Shared As Boolean HighlightCurrentLine, HighlightCurrentWord, HighlightBrackets
Common Shared As Boolean mTabSelChangeByError
'The compilation in progress: End stops it (CompileStopped), on Windows the job of its processes is terminated, on
'Linux and macOS its process group (CompilePid)
Common Shared As Boolean CompileRunning, CompileStopped
'The number of the starts with compile: a start whose program was ended by the next one does not change its buttons
Common Shared As Integer CompileAndRunCount
#ifdef __USE_WINAPI__
	Declare Sub SetProgramRunning(ProcessId As ULong, bRunning As Boolean, hProcess As Any Ptr = 0)
	'The process that End terminates after the last started one has ended, 0 - there is none
	Declare Function LastRunningProcess() As Any Ptr
#endif
'The buttons after a program has ended: End stays while another program started by the IDE runs
Declare Sub ChangeEnabledAfterRun()
'The tab whose code was compiled as Untitled.bas of the temporary folder (GetMainFile of TabWindow.bas: a file not saved
'or a modified main file of a project): the debuggers find its breakpoints and its lines with TabOfSourceFile
Common Shared As Any Ptr UntitledCompiledTab
'GetMainFile with saving: the Save As of a new file was cancelled (the compilation is not done)
Common Shared As Boolean MainFileSaveCancelled
Declare Function TabOfSourceFile(ByRef FileName As WString) As Any Ptr
'The tabs opened by a debugger (TabWindow.OpenedByDebugger, #45): not compiled as the main file, closed after the end of
'the debugging (Options). DebugStartTab: the tab which was selected when the debugger opened or selected its first tab
Common Shared As Boolean CloseTabsOpenedByDebugger
Common Shared As Any Ptr DebugStartTab
Declare Function SelectDebuggerTab(ByRef FileName As WString) As Any Ptr
Declare Function TabToCompile() As Any Ptr
Declare Function IsDebuggerNode(tn As TreeNode Ptr) As Boolean
Common Shared As Any Ptr CompileJob
Common Shared As Long CompilePid
#ifdef __USE_COCOA__
	'The output of the compilation is read with popen (Compile of Main.bas), End terminates the group of its processes
	#include once "crt/stdio.bi"
	Declare Function kill_ Alias "kill" (ByVal pid As Long, ByVal sig As Long) As Long
#endif
'Web IDE server (WebCompile of TabWindow.bas): Compile compiles this file with these options (of the Web IDE). For the
'Android IDE the program is compiled with Use > JNI and the Gradle project WebCompileAndroidFolder
Common Shared As WString Ptr WebCompileMainFile, WebCompileOptions, WebCompileAndroidFolder
'A program without an Android project: an executable which the console of the Android IDE runs (Android/ConsoleHost)
Common Shared As Boolean WebCompileAndroidConsole
#ifdef __USE_WASM__
	'Web: Start and Restart open the page of the program of the main file (its last compilation on the server,
	'WebIDE_lib.js); 0 - the main file was not compiled
	Declare Function RunWebPage Alias "WEBRUNPAGE"(MainFile As String) As Long
#endif
Declare Sub ApplyToolBarSeparators
Common Shared As Boolean DisplayMenuIcons, ShowMainToolBar, ExpandToolBarsByDblClick, LockToolBars, ShortTitle, DarkMode, ShowStandardToolBar, ShowEditToolBar, ShowProjectToolBar, ShowFormatToolBar, ShowBuildToolBar, ShowDebugToolBar, ShowRunToolBar
Common Shared As Boolean ShowKeywordsToolTip, ShowTooltipsAtTheTop, ShowHorizontalSeparatorLines, ShowHolidayFrame, ShowTipoftheDay
'The picture of the holiday frame ("" - Resources/Frame.png) and its opacity in percent (1-100)
Common Shared As WString Ptr HolidayFrameImage
Common Shared As Integer HolidayFrameOpacity
Declare Function LoadHolidayFrame() As Boolean
Common Shared As Boolean OpenCommandPromptInMainFileFolder, ShowProjectFolders
Common Shared As Integer WhenVisualFBEditorStarts, ShowTipoftheDayIndex
Common Shared As Integer AutoSaveBeforeCompiling, HistoryCodeDays
Common Shared As Double  HistoryCodeCleanDay
Common Shared As Integer IncludeMFFPath
Common Shared As Integer gSearchItemIndex
Common Shared As Integer InterfaceFontSize
Common Shared As Integer LastOpenedFileType
Common Shared As Integer LoadFunctionsVersion 'the threads of LoadFunctions came to the end so many times
Common Shared As Integer LoadFunctionsCount, AIAgentPort, AIAgentContentSize
Common Shared As Boolean AIAgentStream
Common Shared As Double  AIAgentTop_P, AIAgentTemperature '介于 0 和 2 之间.
Common Shared As String  UseDefine, UseGen, AIAgentHost, AIAgentAddress, AIAgentAPIKey, AIAgentModelName, AIAgentProvider, AIAgentName, AIRTF_HEADER, AIEditorFontName
Common Shared As WString Ptr DefaultProjectFile
Common Shared As WString Ptr InterfaceFontName
Common Shared As WString Ptr gSearchSave, EnvironmentVariables
Common Shared As WString Ptr ProjectsPath, LastOpenPath, CommandPromptFolder
Common Shared As WString Ptr DefaultHelp, HelpPath, KeywordsHelpPath, AsmKeywordsHelpPath, DefaultBuildConfiguration
Common Shared As WString Ptr DefaultMakeTool, CurrentMakeTool1, CurrentMakeTool2, DefaultAIAgent, CurrentAIAgent
Common Shared As WString Ptr DefaultDebugger32, DefaultDebugger64, GDBDebugger32, GDBDebugger64, CurrentDebugger32, CurrentDebugger64, DefaultTerminal, CurrentTerminal
Common Shared As WString Ptr DefaultCompiler32, CurrentCompiler32, DefaultCompiler64, CurrentCompiler64
Common Shared As WString Ptr MakeToolPath1, MakeToolPath2, Debugger32Path, Debugger64Path, GDBDebugger32Path, GDBDebugger64Path, TerminalPath, Compiler32Path, Compiler64Path
'lldb of Integrated LLDB Debugger (Debugger Paths), the interfaces of gdb and lldb (DebuggerInterfaces of Debug.bi)
Common Shared As WString Ptr LLDBDebugger32, LLDBDebugger64, LLDBDebugger32Path, LLDBDebugger64Path
Common Shared As Integer GDBInterface, LLDBInterface
Common Shared As WString Ptr Compiler32Arguments, Compiler64Arguments, Make1Arguments, Make2Arguments, RunArguments, Debug32Arguments, Debug64Arguments
Common Shared As Any Ptr tlock, tlockSave, tlockToDo, tlockGDB, tlockSuggestions, tlockLoadPaths
'IncludeFiles and the lists Includes and IncludeLines of its files: the threads of LoadFunctions add to them while the
'main thread and AnalyzeTab read them (a list reallocated during a read, heap corruption, #749). Held only for the lists
Common Shared As Any Ptr tlockIncludeFiles
Common Shared As Any Ptr tlockMacroFiles

Type Library
	Name As UString
	Tips As UString
	Path As UString
	HeadersFolder As UString
	SourcesFolder As UString
	IncludeFolder As UString
	Lib32Folder As UString
	Lib64Folder As UString
	Lib64ArmFolder As UString
	LibX32Folder As UString
	LibX64Folder As UString
	Enabled As Boolean
	Handle As Any Ptr
End Type

Type ToolType
	Name As UString
	Path As UString
	Parameters As UString
	Extensions As UString
	Declare Function GetCommand(ByRef FileName As WString = "", WithoutProgram As Boolean = False) As UString
End Type

Type ModelInfo
	Name As String
	Host As String
	Address As String
	APIKey As String
	ModelName As String
	Provider As String
	Port As Integer
	Stream As Boolean
	ContentSize As Integer
	Temperature As Single '介于 0 和 2 之间.
	Top_P As Single ' 《=1
	Response_Format As String 'json_object
End Type
'Type FileType
'	FileName As UString
'	DateChanged As Double
'	Includes As WStringList
'	IncludeLines As IntegerList
'	Namespaces As WStringOrStringList
'	Types As WStringOrStringList
'	Enums As WStringOrStringList
'	Procedures As WStringOrStringList
'	Args As WStringOrStringList
'	LineLabels As WStringOrStringList
'	Lines As List
'	InProcess As Boolean
'End Type

Common Shared As List Ptr pTools, pControlLibraries
Common Shared As WStringOrStringList Ptr pComps, pGlobalNamespaces, pGlobalTypes, pGlobalEnums, pGlobalDefines, pGlobalFunctions, pGlobalTypeProcedures, pGlobalArgs
Common Shared As WStringList Ptr pAddIns, pIncludeFiles, pLoadPaths, pIncludePaths, pLibraryPaths
'Common Shared As WStringList Ptr pLocalTypes, pLocalEnums, pLocalProcedures, pLocalFunctions, pLocalFunctionsOthers, pLocalArgs,
Common Shared As Dictionary Ptr pHelps, pCompilers, pMakeTools, pDebuggers, pTerminals, pOtherEditors, pOtherDesigners, pAIAgents

Enum LoadParam
	OnlyFilePath
	OnlyFilePathOverwrite
	OnlyFilePathOverwriteWithContent
	OnlyIncludeFiles
	FilePathAndIncludeFiles
End Enum

Enum ProjectFolderTypes
	ShowWithFolders
	ShowWithoutFolders
	ShowAsFolder
End Enum

Declare Sub NewProject
Declare Sub OpenProject
Declare Sub AddNew(ByRef Template As WString = "")
Declare Sub AddMRUFile(ByRef FileName As WString)
Declare Sub AddMRUProject(ByRef FileName As WString) '
Declare Sub AddMRUFolder(ByRef FolderName As WString)
Declare Sub AddMRUSession(ByRef FileName As WString) '
Declare Sub AddFromTemplates
Declare Sub AddFilesToProject
Declare Function GetNodeFile(tn As TreeNode Ptr) As UString
Declare Sub DeleteFileFromDisk
Declare Sub RemoveFileFromProject
Declare Sub SaveMRU
Declare Sub RestoreStatusText
#if Not defined(__USE_WASM__) AndAlso Not defined(__USE_JNI__)
	'Web and Android: OpenURL of MyFbFramework opens the link
	Declare Sub OpenUrl(ByVal url As String)
	Declare Function StartWebIDEServer(OpenBrowser As Boolean) As Boolean
#endif
Declare Function AddProject(ByRef FileName As WString = "", pFilesList As WStringList Ptr = 0, tn As TreeNode Ptr = 0, bNew As Boolean = False, Index As Integer = -1) As TreeNode Ptr
Declare Function SaveProject(ByRef tn As TreeNode Ptr, bWithQuestion As Boolean = False) As Boolean
Declare Function CloseProject(tn As TreeNode Ptr, WithoutMessage As Boolean = False) As Boolean
Declare Sub SetMainNode(tn As TreeNode Ptr)
Declare Sub OpenProjectFolder
Declare Sub OpenFiles(ByRef sFileName As WString)
Declare Sub OpenSession
Declare Sub OpenProgram()
Declare Sub PrintThis()
Declare Sub PrintPreview()
Declare Sub PageSetup()
Declare Sub ReloadHistoryCode
Declare Sub SetAsMain(IsTab As Boolean)
Declare Sub SetAutoColors
Declare Sub StartProgress()
Declare Sub StopProgress()
Declare Sub ThreadCounter(Id As Any Ptr)

'A line of Problems or Suggestions. The lists have all lines, the ListViews only the kinds whose buttons are pressed
'(Errors, Warnings, Messages)
Type MessageRow
	Texts(4) As UString
	ImageKey As String 'Error, Warning, Info
	Tag As Any Ptr 'the tab of the line
	Target As Any Ptr 'the analyzed project or tab
End Type

Common Shared As Boolean ShowErrors, ShowWarnings, ShowInfos

Declare Sub AddProblem(ByRef Text As WString, ByRef ImageKey As WString, ByRef LineNumber As WString, ByRef FileName As WString)
Declare Sub ClearProblems
#ifdef __USE_WINAPI__
	Declare Sub AddComReference 'frmReferences.frm
#endif
Declare Function GetIncludeHint(ByRef sName As WString) As UString 'IncludeHints.bas
Declare Function GetErrorIncludeHint(ByRef ErrorText As WString) As UString
Declare Function ProblemsCount As Integer
Declare Function ProblemRow(Index As Integer) As MessageRow Ptr
Declare Sub ShowProblems
Declare Sub ShowSuggestions
Declare Function AddLoadPath(ByRef Path As WString, ByRef bAdded As Boolean = False) As WString Ptr
Declare Function EqualPaths(ByRef a As WString, ByRef b As WString) As Boolean
Declare Sub ChangeEnabledDebug(bStart As Boolean, bBreak As Boolean, bEnd As Boolean)
Declare Sub ShowExecutedLine(pEC As Any Ptr, iLine As Integer)
Declare Sub DbgViewInvalidate()
Declare Sub DbgViewDataChanging()
Declare Sub DbgViewIntegratedStopped(bStopped As Boolean)
Declare Sub DbgViewAddWatch(ByRef sName As WString)
Declare Sub DbgViewRemoveWatch()
Declare Sub DbgViewSetDebugger(bIntegrated As Boolean)
Declare Sub DbgViewSetList(bList As Boolean)
Declare Sub ChangeLockControls(bLockControls As Boolean, ChangeObject As Integer = -1)
Declare Sub ChangeUseDebugger(bUseDebugger As Boolean, ChangeObject As Integer = -1)
Declare Sub ChangeFileEncoding(FileEncoding As FileEncodings)
Declare Sub ChangeNewLineType(NewLineType As NewLineTypes)
#ifdef __FB_WIN32__
	Common Shared As UINT_PTR CurrentTimer, CurrentTimerData
	Declare Sub TimerProc(hwnd As HWND, uMsg As UINT, idEvent As UINT_PTR, dwTime As DWORD)
#else
	Common Shared As Long CurrentTimer, CurrentTimerData
	Declare Sub TimerProc()
#endif
Declare Function WithoutPointers(ByRef e As String) As String
Declare Function TakeTypeSuffix(ByRef sName As WString) As String
Declare Function IsSuffixDeclaration(ByRef s As String) As Boolean
Declare Function WithoutQuotes(ByRef e As UString) As UString
Declare Sub ChangeFolderType(Value As ProjectFolderTypes)
Declare Function FolderCopy(FromDir As UString, ToDir As UString) As Integer
Declare Sub Save
Declare Function SaveAllBeforeCompile() As Boolean
Declare Function SaveSession(WithoutQuestion As Boolean = False) As Boolean
Declare Sub CompileProgram(Param As Any Ptr)
Declare Sub CompileWithDebugger(Param As Any Ptr)
Declare Sub CompileAndRun(Param As Any Ptr)
Declare Sub MakeExecute(Param As Any Ptr)
Declare Sub MakeClean(Param As Any Ptr)
Declare Sub SyntaxCheck(Param As Any Ptr)
Declare Sub NextBookmark(iTo As Integer = 1)
Declare Sub ClearAllBookmarks
Declare Sub SaveAll()
Declare Sub FormatProject(UnFormat As Any Ptr)
Declare Sub SetSaveDialogParameters(ByRef FileName As WString)
Declare Function IfNegative(Value As Integer, NonNegative As Integer) As Integer
Declare Function GetChangedCommas(ByRef Value As WString, FromSecond As Boolean = False) As String
Declare Function GetFileName(ByRef FileName As WString, WithExtension As Boolean = True) As UString
Declare Function GetExeFileName(ByRef FileName As WString, ByRef sLine As WString) As UString
Declare Function GetCompileTarget(ByRef CompileWith As WString) As String
#ifdef __USE_WINAPI__
	Declare Function GetForeignSystem(ByRef ExeFileName As WString, ByRef Arguments As WString) As String
#endif
Declare Function IsExeTarget(ByRef TargetName As String) As Boolean

'The programs of the NT native subsystem of Windows (Project Properties > Subsystem): fbc -c, then ld of the compiler
Enum NativeSubsystems
	NativeNone
	NativeDriver      'a kernel-mode driver: .sys, ntoskrnl, DriverEntry
	NativeApplication 'a native application (like autochk.exe): ntdll, NtProcessStartup
End Enum

Declare Sub GetOptionValues(ByRef Args As WString, ByRef OptionName As String, Values As WStringList)
Declare Function GetNativeLinkCommand(ByRef FbcExe As WString, ByRef CompileWith As WString, ByVal Bit32 As Boolean, NativeKind As NativeSubsystems, ByRef ExeName As WString, ByRef ObjectFiles As WString, ByRef ErrorText As UString) As UString
Declare Function GetExecutableBitness(ByRef FileName As WString) As Integer
Declare Function GetFbcArchOption(ByRef FbcExe As WString, ByRef Arguments As WString, Bit32 As Boolean) As String
Declare Function GetBakFileName(ByRef FileName As WString) As UString
Declare Function GetShortFileName(ByRef FileName As WString, ByRef FilePath As WString) As UString
Declare Function GetFolderName(ByRef FileName As WString, WithSlash As Boolean = True) As UString
Declare Function GetOSPath(ByRef Path As WString) As UString
Declare Function GetFullPathInSystem(ByRef Path As WString) As UString
Declare Function GetFullPath(ByRef Path As WString, ByRef FromFile As WString = "") As UString
Declare Function MakeRelativePath(ByRef FileName As WString, ByRef FromFolder As WString) As UString
Declare Function ResolvePath(ByRef Path As WString, ByRef FromFile As WString = "") As UString
Declare Function GetSpecialPath(ByRef key As WString) As UString
Declare Function GetFilePath(ByRef source As WString) As UString
Declare Function EnsureFolderExists(ByRef FolderName As WString) As Boolean
Declare Function CopyFileToPath(ByRef SourcePath As WString, ByRef DestinationPath As WString, ByVal Overwrite As Boolean = False) As Boolean
Declare Function DeleteFileFromPath(ByRef FilePath As WString) As Boolean
Declare Function GetUserDataPath(ByRef RelativePath As WString = "") As UString
Declare Function GetUserDocumentsPath(ByRef RelativePath As WString = "") As UString
Declare Function GetUserTempPath(ByRef RelativePath As WString = "") As UString
'The items of the views of the chat of the AI Agent in its menu (AIChatView.bas)
Declare Sub AIChatAddViewMenu()
Declare Function GetAIChatDirectory() As UString
Declare Function GetUserChangeLogPath(ByRef FileName As WString) As UString
Declare Function GetUserThemePath(ByRef ThemeName As WString, IsInterfaceTheme As Boolean = False) As UString
Declare Function GetXY(XorY As Integer) As Integer
#if defined(__USE_WASM__) OrElse defined(__USE_JNI__) OrElse defined(__USE_APPLE__) OrElse (defined(__USE_GTK__) AndAlso Not defined(__FB_WIN32__))
	'Not Windows: the time of a file is the one of FileDateTime
	Type FILETIME As Double
	Type DATE_ As Double
	Declare Function FileTimeToVariantTime(ByRef FT As FILETIME) As DATE_
	Declare Function GetFileLastWriteTime(ByRef FileName As WString) As FILETIME
#else
	Declare Function FileTimeToVariantTime(ByRef FT As FILETIME) As DATE_
	Declare Function GetFileLastWriteTime(ByRef FileName As WString) As FILETIME
#endif
Declare Function FolderExists(ByRef FolderName As WString) As Boolean
Declare Function Compile(Parameter As String = "", bAll As Boolean = False) As Integer
Declare Sub LoadFunctions(ByRef Path As WString, LoadParameter As LoadParam = FilePathAndIncludeFiles, ByRef Types As WStringOrStringList, ByRef Enums As WStringOrStringList, ByRef Functions As WStringOrStringList, ByRef Args As WStringOrStringList, ByRef TypeProcedures As WStringOrStringList, ec As Control Ptr = 0, CtlLibrary As Library Ptr = 0, CurFile As Any Ptr = 0, OldFile As Any Ptr = 0)
Declare Sub LoadFunctionsSub(Param As Any Ptr)
'The macros of a file and the files that it includes, for the macros and the #defines that declare the members of a type
Type MacroDefinition
	Name As UString 'in lower case
	Parameters As UString
	HasParameters As Boolean
	StartLine As Integer 'the line of the first line of the body
	Body As WStringList
End Type
Type MacroFile
	FileName As UString
	Loaded As Boolean
	FileTime As Double
	Checked As Double
	MacroCount As Integer
	Macros(Any) As MacroDefinition
	Includes As WStringList
End Type
'The call of a macro in a type: adds the members that the macro declares to the type. File is read from Lines (the lines
'of FileName) at the first call, the macro is searched in it and in its includes. Visibility is changed by Public: in the macro
Declare Function IsMacroCall(ByRef sStatement As WString) As Boolean
Declare Sub AddMacroMembers(typ As Any Ptr, ByRef sCall As WString, ByRef File As MacroFile, ByRef FileName As WString, ByRef Lines As WStringList, ByRef Visibility As Integer, CtlLibrary As Any Ptr = 0)
'IncludeFiles with tlockIncludeFiles: the file of Path (0 - none) and whether Path is in it
Declare Function IncludeFilesObject(ByRef Path As WString) As Any Ptr
Declare Function IncludeFilesContains(ByRef Path As WString) As Boolean
'A copy of Includes and IncludeLines of the file (EditControlContent Ptr) with tlockIncludeFiles
Declare Sub CopyIncludes(File As Any Ptr, ByRef Incs As WStringList, ByRef IncLines As IntegerList, ByRef IncConditions As WStringList)
'The stack of the threads which parse files with LoadFunctions: a call of it takes about 150 KB of the stack and
'calls itself for each #include, the headers of GTK (gtk/gtk.bi) overflowed 1 MB and the IDE crashed (issue #886).
'Linux, macOS: only the address space is reserved, the memory is taken when it is used
#ifdef __FB_WIN32__
	Const LoadThreadStack = 0
#else
	Const LoadThreadStack = 16 * 1024 * 1024
#endif
'A thread for LoadFunctions (@LoadFunctionsSub, @LoadOnly...) and LoadSuggestions. Android: ThreadCreate_ runs the procedure
'in the main thread for the controls of it, these do not use them: a real thread, the IDE answers while the files are read
#ifdef __USE_JNI__
	#define LoadThreadCreate ThreadCreate
#else
	#define LoadThreadCreate ThreadCreate_
#endif
Declare Sub UpdateLoadFunctionsStatus(Finished As Boolean)
Declare Sub LoadOnlyFilePath(Param As Any Ptr)
Declare Sub LoadOnlyFilePathOverwrite(Param As Any Ptr)
Declare Sub LoadOnlyFilePathOverwriteWithContent(Param As Any Ptr)
Declare Sub LoadOnlyIncludeFiles(Param As Any Ptr)
Declare Sub LoadFromTabWindow(Param As Any Ptr)
Declare Sub LoadToolBox(ForLibrary As Library Ptr = 0)
Declare Sub CloseAllTabs(WithoutCurrent As Boolean = False)
Declare Sub UpdateAllTabWindows
Declare Sub RunHelp(Param As Any Ptr)

Common Shared As Integer tabLeftWidth, tabRightWidth, tabBottomHeight
Declare Sub SetLeftClosedStyle(Value As Boolean, WithClose As Boolean = True)
Declare Sub SetRightClosedStyle(Value As Boolean, WithClose As Boolean = True)
Declare Sub SetBottomClosedStyle(Value As Boolean, WithClose As Boolean = True)
Declare Sub CloseUnpinnedPanels(Ctrl As Control Ptr)
Declare Sub pnlToolBox_Resize(ByRef Designer As My.Sys.Object, ByRef Sender As Control, NewWidth As Integer = -1, NewHeight As Integer = -1)

Dim Shared symbols(0 To 15) As UByte
Const plus  As UByte = 43
Const minus As UByte = 45
Const dot   As UByte = 46
Declare Function utf16BeByte2wchars( ta() As UByte ) ByRef As WString

#ifndef __USE_MAKE__
	#include once "Main.bas"
#endif