'#########################################################
'#  frmOptions.bi                                        #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#           Liu XiaLin (LiuZiQi.HK@hotmail.com)         #
'#########################################################

#include once "mff/Form.bi"
#include once "mff/TreeView.bi"
#include once "mff/CommandButton.bi"
#include once "mff/Label.bi"
#include once "mff/Panel.bi"
#include once "mff/TextBox.bi"
#include once "mff/ComboBoxEdit.bi"
#include once "mff/IniFile.bi"
#include once "mff/CheckBox.bi"
#include once "mff/ListControl.bi"
#include once "mff/CommandButton.bi"
#include once "mff/CheckBox.bi"
#include once "mff/GroupBox.bi"
#include once "mff/Label.bi"
#include once "mff/Panel.bi"
#include once "mff/TextBox.bi"
#include once "mff/Picture.bi"
#include once "mff/ComboBoxEdit.bi"
#include once "mff/Dialogs.bi"
#include once "Main.bi"
#include once "EditControl.bi"
#include once "frmTheme.bi"
#include once "frmPath.bi"
#include once "mff/ListView.bi"
#include once "mff/RadioButton.bi"
#include once "mff/HotKey.bi"
#include once "mff/TimerComponent.bi"
#include once "mff/ScrollControl.bi"
#include once "mff/VerticalBox.bi"
#include once "mff/HorizontalBox.bi"
#include once "mff/PagePanel.bi"
#include once "mff/NumericUpDown.bi"

Using My.Sys.Forms

Common Shared As Integer oldIndex, newIndex

'#Region "Form"
	Type frmOptions Extends Form
		Declare Static Sub cmdOK_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdCancel_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub Form_Create(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdApply_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub Form_Destroy(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		Declare Static Sub Form_Close(ByRef Designer As My.Sys.Object, ByRef Sender As Form, ByRef Action As Integer)
		Declare Static Sub Form_Show(ByRef Designer As My.Sys.Object, ByRef Sender As Form)
		Declare Static Sub cmdForeground_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdInterfaceFont_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub TreeView1_SelChange(ByRef Designer As My.Sys.Object, ByRef Sender As TreeView, ByRef Item As TreeNode)
		Declare Static Sub pnlIncludes_ActiveControlChange(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdMFFPath_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdFont_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub lstColorKeys_Change(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdBackground_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdIndicator_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cboTheme_Change(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub chkForeground_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub chkBackground_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub chkIndicator_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub chkBold_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub chkItalic_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub chkUnderline_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub cmdAdd_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemove_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdAddCompiler_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemoveCompiler_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdClearCompilers_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdAddMakeTool_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemoveMakeTool_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdClearMakeTools_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdAddDebugger_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemoveDebugger_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdClearDebuggers_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdAddTerminal_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemoveTerminal_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdClearTerminals_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdFrame_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub chkFrame_Click(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Static Sub cmdChangeCompiler_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdChangeTerminal_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdChangeDebugger_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdChangeMakeTool_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdAddHelp_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdChangeHelp_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemoveHelp_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdClearHelps_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub LoadSettings()
		Declare Static Sub cmdAddInclude_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdAddLibrary_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemoveInclude_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdRemoveLibrary_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdProjectsPath_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub lvShortcuts_SelectedItemChanged(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub cmdSetShortcut_Click(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Static Sub cmdAddEditor_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdAddEditor_Click(ByRef Sender As Control)
		Declare Static Sub cmdChangeEditor_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdChangeEditor_Click(ByRef Sender As Control)
		Declare Static Sub cmdRemoveEditor_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdRemoveEditor_Click(ByRef Sender As Control)
		Declare Static Sub cmdClearEditor_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdClearEditor_Click(ByRef Sender As Control)
		Declare Static Sub cmdAddDesigner_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdAddDesigner_Click(ByRef Sender As Control)
		Declare Static Sub cmdChangeDesigner_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdChangeDesigner_Click(ByRef Sender As Control)
		Declare Static Sub cmdRemoveDesigner_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdRemoveDesigner_Click(ByRef Sender As Control)
		Declare Static Sub cmdClearDesigner_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdClearDesigner_Click(ByRef Sender As Control)
		Declare Static Sub optPromptForProjectAndFiles_Click(ByRef Designer As My.Sys.Object, ByRef Sender As RadioButton)
		Declare Static Sub optCreateProjectFile_Click(ByRef Designer As My.Sys.Object, ByRef Sender As RadioButton)
		Declare Static Sub optOpenLastSession_Click(ByRef Designer As My.Sys.Object, ByRef Sender As RadioButton)
		Declare Static Sub optDoNotNothing_Click(ByRef Designer As My.Sys.Object, ByRef Sender As RadioButton)
		Declare Static Sub cmdFindCompilers_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdFindCompilers_Click(ByRef Sender As Control)
		Declare Static Sub lvOtherEditors_ItemActivate_(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub lvOtherEditors_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub lvOtherDesigners_ItemActivate_(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub lvOtherDesigners_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub lvTerminalPaths_ItemActivate_(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub lvTerminalPaths_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub lvDebuggerPaths_ItemActivate_(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub lvDebuggerPaths_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub lvHelpPaths_ItemActivate_(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub lvHelpPaths_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub lvMakeToolPaths_ItemActivate_(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub lvMakeToolPaths_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub lvCompilerPaths_ItemActivate_(ByRef Designer As My.Sys.Object, ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub lvCompilerPaths_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Static Sub cmdInFolder_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdInFolder_Click(ByRef Sender As Control)
		Declare Static Sub chkCreateNonStaticEventHandlers_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As CheckBox)
		Declare Sub chkCreateNonStaticEventHandlers_Click(ByRef Sender As CheckBox)
		Declare Static Sub cmdUpdateLng_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
		Declare Sub cmdUpdateLng_Click(ByRef Sender As Control)
		Declare Static Sub _txtColorForeground_KeyPress(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer)
		Declare Sub txtColorForeground_KeyPress(ByRef Sender As Control, Key As Integer)
		Declare Static Sub _txtColorBackground_KeyPress(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer)
		Declare Sub txtColorBackground_KeyPress(ByRef Sender As Control, Key As Integer)
		Declare Static Sub _txtColorFrame_KeyPress(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer)
		Declare Sub txtColorFrame_KeyPress(ByRef Sender As Control, Key As Integer)
		Declare Static Sub _txtColorIndicator_KeyPress(ByRef Designer As My.Sys.Object, ByRef Sender As Control, Key As Integer)
		Declare Sub txtColorIndicator_KeyPress(ByRef Sender As Control, Key As Integer)
		Declare Sub cmdAddConfiguration_Click(ByRef Sender As Control)
		Declare Sub cmdChangeConfiguration_Click(ByRef Sender As Control)
		Declare Sub cmdRemoveConfiguration_Click(ByRef Sender As Control)
		Declare Sub cmdClearConfigurations_Click(ByRef Sender As Control)
		Declare Sub lvConfigurations_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub cmdAddAIAgent_Click(ByRef Sender As Control)
		Declare Sub cmdRemoveAIAgent_Click(ByRef Sender As Control)
		Declare Sub cmdChangeAIAgent_Click(ByRef Sender As Control)
		Declare Sub cmdClearAIAgent_Click(ByRef Sender As Control)
		Declare Sub cboAIAgent_Selected(ByRef Sender As ComboBoxEdit, ItemIndex As Integer)
		Declare Sub lvAIAgentTypes_ItemActivate(ByRef Sender As ListView, ByVal ItemIndex As Integer)
		Declare Sub cboInterfaceTheme_Change(ByRef Sender As ComboBoxEdit)
		Declare Sub lstInterfaceColorKeys_Change(ByRef Sender As ListControl)
		Declare Sub cmdInterfaceThemeAdd_Click(ByRef Sender As Control)
		Declare Sub cmdInterfaceThemeRemove_Click(ByRef Sender As Control)
		Declare Sub cmdInterfaceColor_Click(ByRef Sender As Control)
		Declare Sub chkInterfaceColor_Click(ByRef Sender As CheckBox)
		Declare Sub cmdHolidayFrameImage_Click(ByRef Sender As Control)
		Declare Sub cmdExportSettings_Click(ByRef Sender As Control)
		Declare Sub cmdImportSettings_Click(ByRef Sender As Control)
		Declare Sub cmdExportSettingsPath_Click(ByRef Sender As Control)
		Declare Sub cmdImportSettingsPath_Click(ByRef Sender As Control)
		Declare Constructor
		Declare Destructor
		
		Dim As TreeView tvOptions
		Dim As CommandButton cmdOK, cmdCancel, cmdApply, cmdAddCompiler, cmdMFFPath, cmdAddInclude, cmdRemoveInclude, cmdAddLibrary, cmdRemoveLibrary, cmdChangeDebugger, cmdChangeTerminal, cmdChangeMakeTool, cmdAdd, cmdRemove, cmdForeground, cmdFont, cmdProjectsPath, cmdBackground, cmdIndicator, cmdRemoveCompiler, cmdClearCompilers, cmdAddDebugger, cmdRemoveDebugger, cmdClearDebuggers, cmdAddMakeTool, cmdRemoveMakeTool, cmdClearMakeTools, cmdAddTerminal, cmdRemoveTerminal, cmdClearTerminals, cmdSetShortcut
		Dim As Label lblBlack, lblCompiler32, lblCompiler64, lblTabSize, lblHistoryLimit, lblGridSize, lblFont, lblProjectsPath, lblForeground, lblBackground, lblIndicator, lblOthers, lblShortcut, lblDefaultFileFormat
		Dim As ScrollControl pnlGeneral, pnlCodeEditor, pnlDesigner, sccColors, sccInterfaceColors
		Dim As Panel pnlLocalization, pnlThemes, pnlShortcuts, pnlColorsAndFonts, pnlCompiler, pnlMake, pnlDebugger, pnlTerminal, pnlDebugging, pnlHelp, pnlIncludes, pnlIncludeMFFPath, pnlInterfaceFont, pnlGrid, pnlOtherEditors, pnlOtherDesigners, pnlLine, pnlLanguage, pnlProjectsPath, pnlSelectShortcut, pnlAutoSaveCharMax, pnlBuildConfigurations, pnlAIAgent, pnlDefaults
		Dim As HorizontalBox hbxEditors, hbxDesigners, hbxCompilers, hbxHelp, hbxTerminal, hbxDebugger, hbxMakeTool, hbxColors, hbxThemeCommands, hbxForeground, hbxBackground, hbxFrame, hbxIndicator, pnlCommands, hbxConfigurations, hbxAIAgent, hbxIncludePaths, hbxLibraryPaths, hbxInterfaceColors, hbxInterfaceThemeCommands, hbxInterfaceColor
		Dim As Panel pnlChangeKeywordsCase, pnlChangeIdentifiersCase, pnlTreatTabAsSpaces, pnlTabSize, pnlHistoryLimit, pnlIntellisenseLimit, pnlHistoryFileSavingDays, hbxDefaultFileFormat, hbxDefaultNewLineFormat, pnlChangeEndingType, pnlCodeEditorHoverTime
		Dim As TextBox txtColorForeground, txtColorBackground, txtColorIndicator, txtColorFrame
		Dim As TextBox txtMFFpath, txtTabSize, txtHistoryLimit, txtGridSize, txtProjectsPath, txtInFolder, txtIntellisenseLimit, txtEnvironmentVariables, txtHistoryCodeDays,  txtFoldsHtml(0), txtFoldsLng, txtAutoSaveCharMax, txtCodeEditorHoverTime, txtInterfaceColor
		Dim As ComboBoxEdit cboLanguage, cboIdentifiersCase, cboCase, cboTabStyle, cboTheme, cboCompiler32, cboCompiler64, cboDebugger32, cboMakeTool, cboTerminal, cboHelp, cboDebugger64, cboDefaultProjectFile, cboDefaultFileFormat, cboDefaultNewLineFormat, cboOpenedFile, cboGDBDebugger32, cboGDBDebugger64, cboLLDBDebugger32, cboLLDBDebugger64, cboGDBInterface, cboLLDBInterface, cboConfiguration, cboAIAgent, cboConstructions, cboInterfaceTheme
		Dim As CheckBox CheckBox1, chkAutoCreateRC, chkAutoSaveCurrentFileBeforeCompiling, chkEnableAutoComplete, chkTabAsSpaces, chkAutoIndentation, chkShowSpaces, chkShowAlignmentGrid, chkSnapToGrid, chkChangeKeywordsCase, chkBold, chkItalic, chkUnderline, chkUseMakeOnStartWithCompile
		Dim As HotKey hkShortcut
		Dim OpenD As OpenFileDialog
		Dim BrowsD As FolderBrowserDialog
		Dim ColorD As ColorDialog
		Dim FontD As FontDialog
		Dim As WString Ptr EditFontName, InterfFontName, oldInterfFontName
		Dim As Boolean oldDarkMode
		Dim As Integer EditFontSize, InterfFontSize, oldInterfFontSize
		Dim InterfaceColors(Any) As Integer
		Dim InterfaceColorsCount As Integer
		Dim Colors(Any, Any) As Integer
		Dim ColorsCount As Integer
		Dim As Boolean FDisposing
		Dim As WStringList HotKeysPriv, Templates
		Dim As Boolean HotKeysChanged
		Dim As Integer LibraryPathsCount
		Dim As ListControl lstIncludePaths, lstLibraryPaths, lstColorKeys, lstInterfaceColorKeys
		Dim As GroupBox grbGrid, grbColors, grbThemes, grbFont, grbDefaultCompilers, grbCompilerPaths, grbDefaultDebuggers, grbDebuggerPaths, grbMakeToolPaths, grbDefaultMakeTool, grbDefaultTerminal, grbTerminalPaths, grbIncludePaths, grbLibraryPaths, grbLanguage, grbDefaultHelp, grbHelpPaths, grbWhenCompiling, grbShortcuts, grbOtherEditors, grbOtherDesigners, grbWhenVFBEStarts, grbCommandPromptOptions, grbDefaultConfiguration, grbConfigurations, grbAIAgent, grbAIAgentType, grbDefaultAIAgent, grbDefaults
		Dim As ListView lvCompilerPaths, lvDebuggerPaths, lvMakeToolPaths, lvTerminalPaths, lvHelpPaths, lvShortcuts, lvOtherEditors, lvOtherDesigners, lvConfigurations, lvAIAgentTypes
		Dim As Label lblInterfaceFont
		Dim As CommandButton cmdInterfaceFont
		Dim As Label lblInterfaceFontLabel
		Dim As CheckBox chkDisplayIcons, chkShowMainToolbar, chkExpandToolBarsByDblClick, chkLockToolBars, chkShortTitle, chkAutoCreateBakFiles, chkShowToolBoxLocal, chkShowPropLocal
		Dim As Label lblFrame, lblDebugger32, lblDebugger64, lblFindCompilersFromComputer, lblOpenCommandPromptIn, lblIntellisenseLimit, lblDebugger321, lblDebugger641, lblLLDBDebugger32, lblLLDBDebugger64, lblGDBInterface, lblLLDBInterface, lblHistoryDay, lblShowMsg, lbAutoSaveCharMax, lblCodeEditorHoverTime, lblDefaultNewLineFormat, lblInterfaceColor
		Dim As CommandButton cmdFrame, cmdChangeCompiler, cmdAddHelp, cmdChangeHelp, cmdRemoveHelp, cmdClearHelps, cmdAddEditor, cmdChangeEditor, cmdRemoveEditor, cmdClearEditor, cmdAddDesigner, cmdChangeDesigner, cmdRemoveDesigner, cmdClearDesigner, cmdFindCompilers, cmdInFolder, cmdUpdateLng,  cmdUpdateLngHTMLFolds(0),  cmdReplaceInFiles(0), cmdClearConfigurations, cmdRemoveConfiguration, cmdChangeConfiguration, cmdAddConfiguration, cmdClearAIAgent, cmdRemoveAIAgent, cmdChangeAIAgent, cmdAddAIAgent, cmdInterfaceThemeAdd, cmdInterfaceThemeRemove, cmdInterfaceColor
		Dim As CheckBox chkAllLNG, chkFrame, chkForeground, chkBackground, chkIndicator
		Dim As CheckBox chkHighlightCurrentWord
		Dim As CheckBox chkHighlightCurrentLine
		Dim As CheckBox chkHighlightBrackets, chkIncludeMFFPath, chkLimitDebug, chkDisplayWarningsInDebug, chkStopAtFirstLine, chkApplyCodeChangesAutomatically, chkCloseTabsOpenedByDebugger, chkCreateNonStaticEventHandlers, chkShowKeywordsTooltip, chkShowSymbolsTooltipsOnMouseHover, chkShowClassesExplorerOnOpenWindow, chkAddSpacesToOperators, chkCreateFormTypesWithoutTypeWord, chkRemoveBindingsOfDeletedEventHandlers, chkTurnOnEnvironmentVariables, chkDarkMode, chkPlaceStaticEventHandlersAfterTheConstructor, chkCreateStaticEventHandlersWithAnUnderscoreAtTheBeginning, chkAddRelativePathsToRecent, chkShowTooltipsAtTheTop, chkChangeIdentifiersCase, chkSyntaxHighlightingIdentifiers, chkEnableAutoSuggestions, chkShowHorizontalSeparatorLines, chkCreateEventHandlersWithoutStaticEventHandlerIfEventAllowsIt, chkAutoSaveSession, chkAssociateVfp, chkShowHolidayFrame, ShowClassesExplorerOnOpenWindow, chkChangeEndingType, chkUseDirect2D, chkInterfaceColor
		Dim As Boolean oldDisplayMenuIcons
		Dim As RadioButton optSaveCurrentFile, optDoNotSave, optSaveAllFiles, optPromptForProjectAndFile, optCreateProjectFile, optOpenLastSession, optDoNotNothing, optPromptToSave, optMainFileFolder, optInFolder
		Dim As VerticalBox vbxCodeEditor, vbxGeneral, vbxColors
		Dim As VerticalBox vbxTheme, vbxDefaults, vbxIncludePaths, vbxLibraryPaths, vbxInterfaceTheme, vbxInterfaceColors
		Dim As PagePanel pplGeneral
		Dim As Panel pnlHolidayFrameImage, pnlHolidayFrameOpacity
		Dim As Label lblHolidayFrameImage, lblHolidayFrameOpacity
		Dim As TextBox txtHolidayFrameImage, txtHolidayFrameOpacity
		Dim As CommandButton cmdHolidayFrameImage
		Dim As Panel pnlImportExport, pnlExportSettingsPath, pnlImportSettingsPath, pnlExportSettings, pnlImportSettings
		Dim As GroupBox grbExportSettings, grbImportSettings
		Dim As Label lblExportSettingsPath, lblImportSettingsPath, lblImportSettingsNote
		Dim As TextBox txtExportSettingsPath, txtImportSettingsPath
		Dim As CommandButton cmdExportSettings, cmdImportSettings, cmdExportSettingsPath, cmdImportSettingsPath
	End Type
'#End Region

Declare Sub FindCompilersSub(Param As Any Ptr)

Declare Sub cboDefaultProjectFileCheckEnable
Declare Sub HistoryCodeClean()
Common Shared pfOptions As frmOptions Ptr

Declare Sub SetAIAgentItem(lvi As ListViewItem Ptr, ByRef Key As WString, ByRef APIKey As WString)
Declare Function AIAgentItemKey(lvi As ListViewItem Ptr) As UString
Declare Function AIAgentItemAPIKey(lvi As ListViewItem Ptr) As UString
Declare Sub FreeAIAgentItems(ByRef lv As ListView)

#ifndef __USE_MAKE__
	#include once "frmOptions.frm"
#endif
