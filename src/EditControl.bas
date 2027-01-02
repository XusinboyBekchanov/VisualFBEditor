'#########################################################
'#  EditControl.bas                                      #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#           Liu XiaLin (LiuZiQi.HK@hotmail.com)         #
'#########################################################

#include once "EditControl.bi"
#ifdef __USE_WINAPI__
	#include once "win/mmsystem.bi"
	#include once "mff/D2D1/D2D1_MFF.bi"
	#include once "crt/limits.bi"
#endif

Dim Shared As WStringList KeywordLists 'keywords0, keywords1, keywords2, keywords3

Namespace My.Sys.Forms
	Destructor ExplorerElement
		If FileName Then _Deallocate( FileName)
		If TemplateFileName Then _Deallocate( TemplateFileName)
	End Destructor
	
	Destructor EditControlHistory
		If Comment Then _Deallocate( Comment)
		For i As Integer = Lines.Count - 1 To 0 Step -1
			_Delete( Cast(EditControlLine Ptr, Lines.Items[i]))
		Next i
		Lines.Clear
	End Destructor
	
	Destructor EditControlStatement
		If This.Text <> 0 Then _Deallocate( This.Text)
	End Destructor
	
	Constructor EditControlLine
		'WLet(This.Text, "")
		Visible = True
	End Constructor
	
	Destructor EditControlLine
		If This.Text <> 0 Then _Deallocate( This.Text)
		For i As Integer = Statements.Count - 1 To 0 Step -1
			_Delete(Cast(EditControlStatement Ptr, Statements.Item(i)))
		Next
	End Destructor
End Namespace

' Add Try End_Try
ReDim Constructions(C_Count - 1) As Construction
Constructions(C_If)                 = Type<Construction>("If",            "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "ElseIf",   "Else",       "",        "End If",          "Then ", True,  False)
Constructions(C_P_If)               = Type<Construction>("#If",           "#IfDef",             "#IfNDef",             "",                   "",                          "",                           "",                "",                       "",                        "#ElseIf",  "#Else",      "",        "#EndIf",          "",      True,  False)
Constructions(C_P_Macro)            = Type<Construction>("#Macro",        "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "#EndMacro",       "",      True,  True)
Constructions(C_Extern)             = Type<Construction>("Extern",        "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End Extern",      "As ",   True,  False)
Constructions(C_Try)                = Type<Construction>("Try",           "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "Catch",    "Finally",    "",        "EndTry",          "",      True,  False)
Constructions(C_Asm)                = Type<Construction>("Asm",           "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End Asm",         " ",     True,  False)
Constructions(C_Select_Case)        = Type<Construction>("Select",        "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "Case",     "",           "",        "End Select",      "",      True,  False)
Constructions(C_For)                = Type<Construction>("For",           "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "Next",            "",      True,  False)
Constructions(C_Do)                 = Type<Construction>("Do",            "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "Loop",            "",      True,  False)
Constructions(C_While)              = Type<Construction>("While",         "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "Wend",            "",      True,  False)
Constructions(C_With)               = Type<Construction>("With",          "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End With",        "",      True,  False)
Constructions(C_Scope)              = Type<Construction>("Scope",         "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End Scope",       "",      True,  False)
Constructions(C_P_Region)           = Type<Construction>("'#Region",      "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "'#End Region",    "",      True,  False)
Constructions(C_Namespace)          = Type<Construction>("Namespace",     "",                   "",                    "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End Namespace",   "",      True,  False)
Constructions(C_Enum)               = Type<Construction>("Enum",          "Public Enum",        "Private Enum",        "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End Enum",        "",      True,  True)
Constructions(C_Class)              = Type<Construction>("Class",         "Public Class",       "Private Class",       "",                   "",                          "",                           "",                "",                       "",                        "Private:", "Protected:", "Public:", "End Class",       " As ",  True,  True)
Constructions(C_Type)               = Type<Construction>("Type",          "Public Type",        "Private Type",        "",                   "",                          "",                           "",                "",                       "",                        "Private:", "Protected:", "Public:", "End Type",        " As ",  True,  True)
Constructions(C_Union)              = Type<Construction>("Union",         "Public Union",       "Private Union",       "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End Union",       "",      True,  True)
Constructions(C_Sub)                = Type<Construction>("Sub",           "Public Sub",         "Private Sub",         "Virtual Sub",        "Public Virtual Sub",        "Private Virtual Sub",        "Static Sub",      "Public Static Sub",      "Private Static Sub",      "",         "",           "",        "End Sub",         "",      True,  True)
Constructions(C_Function)           = Type<Construction>("Function",      "Public Function",    "Private Function",    "Virtual Function",   "Public Virtual Function",   "Private Virtual Function",   "Static Function", "Public Static Function", "Private Static Function", "",         "",           "",        "End Function",    "",      True,  True)
Constructions(C_Property)           = Type<Construction>("Property",      "Public Property",    "Private Property",    "Virtual Property",   "Public Virtual Property",   "Private Virtual Property",   "",                "",                       "",                        "",         "",           "",        "End Property",    "",      True,  True)
Constructions(C_Operator)           = Type<Construction>("Operator",      "Public Operator",    "Private Operator",    "Virtual Operator",   "Public Virtual Operator",   "Private Virtual Operator",   "",                "",                       "",                        "",         "",           "",        "End Operator",    "",      True,  True)
Constructions(C_Constructor)        = Type<Construction>("Constructor",   "Public Constructor", "Private Constructor", "",                   "",                          "",                           "",                "",                       "",                        "",         "",           "",        "End Constructor", "",      True,  True)
Constructions(C_Destructor)         = Type<Construction>("Destructor",    "Public Destructor",  "Private Destructor",  "Virtual Destructor", "Public Virtual Destructor", "Private Virtual Destructor", "",                "",                       "",                        "",         "",           "",        "End Destructor",  "",      True,  True)

ReDim ElementTypeNames(E_Count - 1) As ElementType
ElementTypeNames(E_ByRefParameter)     = Type<ElementType>("ByRef Parameters", ML("ByRef Parameters"), "Property", @ColorByRefParameters)
ElementTypeNames(E_ByValParameter)     = Type<ElementType>("ByVal Parameters", ML("ByVal Parameters"), "Property", @ColorByValParameters)
ElementTypeNames(E_Class)              = Type<ElementType>("Classes", ML("Classes"), "Type", @ColorGlobalTypes)
ElementTypeNames(E_CommonVariable)     = Type<ElementType>("Common Variables", ML("Common Variables"), "Property", @ColorLocalVariables)
ElementTypeNames(E_Constant)           = Type<ElementType>("Constants", ML("Constants"), "Property", @ColorConstants)
ElementTypeNames(E_Constructor)        = Type<ElementType>("Constructors", ML("Constructors"), "Sub", @ColorSubs)
ElementTypeNames(E_Define)             = Type<ElementType>("Defines", ML("Defines"), "Sub", @ColorDefines)
ElementTypeNames(E_Destructor)         = Type<ElementType>("Destructors", ML("Destructors"), "Sub", @ColorSubs)
ElementTypeNames(E_Enum)               = Type<ElementType>("Enums", ML("Enums"), "Enum", @ColorGlobalEnums)
ElementTypeNames(E_EnumItem)           = Type<ElementType>("Enum Items", ML("Enum Items"), "EnumItem", @ColorEnumMembers)
ElementTypeNames(E_Event)              = Type<ElementType>("Events", ML("Events"), "Event", @ColorFields)
ElementTypeNames(E_ExternVariable)     = Type<ElementType>("Extern Variables", ML("Extern Variables"), "Property", @ColorCommonVariables)
ElementTypeNames(E_Field)              = Type<ElementType>("Fields", ML("Fields"), "Property", @ColorProperties)
ElementTypeNames(E_Function)           = Type<ElementType>("Functions", ML("Functions"), "Function", @ColorGlobalFunctions)
ElementTypeNames(E_Keyword)            = Type<ElementType>("Keywords", ML("Keywords"), "Keyword", @ColorGlobalFunctions)
ElementTypeNames(E_KeywordFunction)    = Type<ElementType>("Keyword Functions", ML("Keyword Functions"), "Keyword", @ColorGlobalFunctions)
ElementTypeNames(E_KeywordOperator)    = Type<ElementType>("Keyword Operators", ML("Keyword Operators"), "Operator", @ColorGlobalFunctions)
ElementTypeNames(E_KeywordSub)         = Type<ElementType>("Keyword Subs", ML("Keyword Subs"), "Sub", @ColorGlobalFunctions)
ElementTypeNames(E_LineLabel)          = Type<ElementType>("Line Labels", ML("Line Labels"), "Sub", @ColorLineLabels)
ElementTypeNames(E_LocalVariable)      = Type<ElementType>("Local Variables", ML("Local Variables"), "Property", @ColorLocalVariables)
ElementTypeNames(E_Macro)              = Type<ElementType>("Macros", ML("Macros"), "Sub", @ColorMacros)
ElementTypeNames(E_Namespace)          = Type<ElementType>("Namespaces", ML("Namespaces"), "Sub", @ColorGlobalNamespaces)
ElementTypeNames(E_Operator)           = Type<ElementType>("Operators", ML("Operators"), "Sub", @ColorOperators)
ElementTypeNames(E_Property)           = Type<ElementType>("Properties", ML("Properties"), "Property", @ColorProperties)
ElementTypeNames(E_SharedVariable)     = Type<ElementType>("Shared Variables", ML("Shared Variables"), "Property", @ColorSharedVariables)
ElementTypeNames(E_Snippet)            = Type<ElementType>("Snippets", ML("Snippets"), "Sub", @ColorSubs)
ElementTypeNames(E_Sub)                = Type<ElementType>("Subs", ML("Subs"), "Sub", @ColorSubs)
ElementTypeNames(E_Type)               = Type<ElementType>("Types", ML("Types"), "Type", @ColorGlobalTypes)
ElementTypeNames(E_TypeCopy)           = Type<ElementType>("Type Copies", ML("Type Copies"), "Type", @ColorGlobalTypes)
ElementTypeNames(E_Union)              = Type<ElementType>("Unions", ML("Unions"), "Type", @ColorGlobalTypes)

Namespace My.Sys.Forms
	Function EditControl.deltaToScrollAmount(lDelta As Integer) As Integer
		If Abs(lDelta) < 12 Then
			deltaToScrollAmount = 0
		ElseIf Abs(lDelta) < 32 Then
			deltaToScrollAmount = Sgn(lDelta)
		ElseIf Abs(lDelta) < 56 Then
			deltaToScrollAmount = Sgn(lDelta) * 2
		ElseIf Abs(lDelta) < 80 Then
			deltaToScrollAmount = Sgn(lDelta) * 4
		ElseIf Abs(lDelta) < 104 Then
			deltaToScrollAmount = Sgn(lDelta) * 8
		ElseIf Abs(lDelta) < 128 Then
			deltaToScrollAmount = Sgn(lDelta) * 32
		Else
			deltaToScrollAmount = Sgn(lDelta) * 80
		End If
	End Function
	
	Sub EditControl.MiddleScroll()
		#ifndef __USE_GTK__
			GetCursorPos @tP
			lXOffset = tP.X - m_tP.X
			lYOffset = tP.Y - m_tP.Y
			Dim As Boolean bChanged, bDoIt
			si.cbSize = Len(si)
			si.fMask = SIF_RANGE Or SIF_PAGE Or SIF_POS Or SIF_TRACKPOS
			Var sbScrollBarh = IIf(MiddleScrollIndexX = 0, sbScrollBarhLeft, sbScrollBarhRight)
			Dim As Integer Ptr pHScrollPos
			If MiddleScrollIndexX = 0 Then
				pHScrollPos = @HScrollPosLeft
			Else
				pHScrollPos = @HScrollPosRight
			End If
			GetScrollInfo sbScrollBarh, SB_CTL, @si
			'GetScrollInfo FHandle, SB_HORZ, @si
			lHorzOffset = deltaToScrollAmount(lXOffset)
			If Not (lHorzOffset = 0) Then
				bDoIt = True
				If (lHorzOffset < 32) Then
					If (timeGetTime() - m_lLastHorzTime) < 100 Then
						bDoIt = False
					Else
						m_lLastHorzTime = timeGetTime()
					End If
				End If
				If bDoIt Then
					si.fMask = SIF_POS Or SIF_TRACKPOS
					Var lNewPos = si.nPos + lHorzOffset
					If (lNewPos < 0) Then lNewPos = 0
					If (lNewPos > si.nMax + si.nPage) Then lNewPos = si.nMax + si.nPage
					si.nPos = lNewPos
					si.nTrackPos = lNewPos
					SetScrollInfo sbScrollBarh, SB_CTL, @si, True
					'SetScrollInfo FHandle, SB_HORZ, @si, True
					GetScrollInfo(sbScrollBarh, SB_CTL, @si)
					'GetScrollInfo(FHandle, SB_HORZ, @si)
					If (Not si.nPos = *pHScrollPos) Then
						*pHScrollPos = si.nPos
						bChanged = True
					End If
				End If
			End If
			si.cbSize = Len(si)
			si.fMask = SIF_RANGE Or SIF_PAGE Or SIF_POS Or SIF_TRACKPOS
			Var sbScrollBarv = IIf(MiddleScrollIndexY = 0, sbScrollBarvTop, sbScrollBarvBottom)
			Dim As Integer Ptr pVScrollPos
			If MiddleScrollIndexY = 0 Then
				pVScrollPos = @VScrollPosTop
			Else
				pVScrollPos = @VScrollPosBottom
			End If
			GetScrollInfo sbScrollBarv, SB_CTL, @si
			'GetScrollInfo FHandle, SB_VERT, @si
			lVertOffset = deltaToScrollAmount(lYOffset)
			If Not (lVertOffset = 0) Then
				bDoIt = True
				If (lVertOffset < 32) Then
					If (timeGetTime() - m_lLastVertTime) < 100 Then
						bDoIt = False
					Else
						m_lLastVertTime = timeGetTime()
					End If
				End If
				If (bDoIt) Then
					si.fMask = SIF_POS Or SIF_TRACKPOS
					Var lNewPos = si.nPos + lVertOffset
					If (lNewPos < 0) Then lNewPos = 0
					If (lNewPos > si.nMax + si.nPage) Then lNewPos = si.nMax + si.nPage
					si.nPos = lNewPos
					si.nTrackPos = lNewPos
					SetScrollInfo(sbScrollBarv, SB_CTL, @si, True)
					'SetScrollInfo(FHandle, SB_VERT, @si, True)
					GetScrollInfo(sbScrollBarv, SB_CTL, @si)
					'GetScrollInfo(FHandle, SB_VERT, @si)
					If (Not si.nPos = *pVScrollPos) Then
						*pVScrollPos = si.nPos
						bChanged = True
					End If
				End If
			End If
			If bChanged Then
				ShowCaretPos False
				PaintControl
			End If
		#endif
	End Sub
	
	#ifdef __USE_GTK__
		Function EditControl.Blink_cb(ByVal user_data As gpointer) As gboolean
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			If ec->InFocus Then
				ec->CaretPosShowed += 1
				ec->CaretOn = Not ec->CaretOn
				If GTK_IS_WIDGET(ec->widget) Then gtk_widget_queue_draw(ec->widget)
				'gdk_threads_add_timeout(ec->BlinkTime, @Blink_cb, ec)
				If ec->CaretPosShowed < 4 Then Return True
				ec->FBlinkTimerId = 0
				Return False
			Else
				ec->CaretOn = False
				If GTK_IS_WIDGET(ec->widget) Then gtk_widget_queue_draw(ec->widget)
				ec->FBlinkTimerId = 0
				Return False
			End If
		End Function
	#else
		Sub EditControl.EC_TimerProc(hwnd As HWND, uMsg As UINT, idEvent As UINT_PTR, dwTime As DWORD)
			If ScrEC Then
				If ScrEC->bInMiddleScroll Then
					ScrEC->MiddleScroll
				Else
					KillTimer ScrEC->Handle, 1
				End If
			End If
		End Sub
		
		Sub EditControl.EC_TimerProcBlink(hwnd As HWND, uMsg As UINT, idEvent As UINT_PTR, dwTime As DWORD)
			If FocusEC Then
				FocusEC->CaretPosShowed += 1
				FocusEC->CaretOn = Not FocusEC->CaretOn
				If FocusEC->CaretPosShowed < 4 Then
					FocusEC->PaintControl
				Else
					FocusEC->PaintControl False, True
				End If
			End If
		End Sub
	#endif
	
	Sub EditControl.Breakpoint
		FECLine = Content.Lines.Items[FSelEndLine]
		If CInt(Trim(*FECLine->Text, Any !"\t ") = "") OrElse CInt(StartsWith(LTrim(*FECLine->Text, Any !"\t "), "'")) OrElse _
			CInt(StartsWith(LTrim(LCase(*FECLine->Text), Any !"\t ") & " ", "rem ")) Then
			MsgBox ML("Don't set breakpoint to this line"), "VisualFBEditor", mtWarning
			This.SetFocus
		Else
			FECLine->Breakpoint = Not FECLine->Breakpoint
			PaintControl
		End If
	End Sub
	
	Sub EditControl.Bookmark
		Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Bookmark = Not Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Bookmark
		PaintControl
	End Sub
	
	Sub EditControl.ClearAllBookmarks
		For i As Integer = 0 To Content.Lines.Count - 1
			FECLine = Content.Lines.Items[i]
			If FECLine->Bookmark Then
				FECLine->Bookmark = False
			End If
		Next
		PaintControl
	End Sub
	
	Private Property EditControl.SplittedVertically As Boolean
		Return bDividedX
	End Property
	
	Private Property EditControl.SplittedVertically(Value As Boolean)
		Var iOffset = 0
		#ifdef __USE_GTK2__
			iOffset = 2
		#endif
		If Not Value Then
			bDividedX = False
			bInDivideX = False
			iDivideX = 0
			iDividedX = 0
			ActiveCodePane = 1
			#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
				ShowWindow sbScrollBarvTop, SW_HIDE
				ShowWindow sbScrollBarhLeft, SW_HIDE
				MoveWindow sbScrollBarhRight, ScaleX(7), ScaleY(dwClientY - 17), ScaleX(dwClientX - 17 - 7), ScaleY(17), True
			#else
				gtk_widget_hide(scrollbarvTop)
				gtk_widget_hide(scrollbarhLeft)
				gtk_layout_move(GTK_LAYOUT(FHandle), scrollbarhRight, 7, dwClientY - horizontalScrollBarHeight + iOffset)
				gtk_widget_set_size_request(scrollbarhRight, dwClientX - verticalScrollBarWidth - 7, horizontalScrollBarHeight)
			#endif
		Else
			If bDividedY Then SplittedHorizontally = False
			If Not bDividedX Then
				HScrollPosLeft = HScrollPosRight
			End If
			bDividedX = True
			If iDivideX <= 0 Then iDivideX = (dwClientX - 17) / 2: iDividedX = iDivideX
			#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
				MoveWindow sbScrollBarvTop, ScaleX(iDivideX - 17), 0, ScaleX(17), ScaleY(dwClientY - 17), True
				MoveWindow sbScrollBarhLeft, 0, ScaleY(dwClientY - 17), ScaleX(iDivideX - 17), ScaleY(17), True
				MoveWindow sbScrollBarhRight, ScaleX(iDivideX + 7), ScaleY(dwClientY - 17), ScaleX(dwClientX - iDivideX - 7 - 17), ScaleY(17), True
				ShowWindow sbScrollBarvTop, SW_SHOW
				ShowWindow sbScrollBarhLeft, SW_SHOW
			#else
				gtk_layout_move(GTK_LAYOUT(FHandle), scrollbarvTop, iDividedX - verticalScrollBarWidth + iOffset, 0)
				gtk_widget_set_size_request(scrollbarvTop, verticalScrollBarWidth, dwClientY - horizontalScrollBarHeight)
				gtk_layout_move(GTK_LAYOUT(FHandle), scrollbarhLeft, 0, dwClientY - horizontalScrollBarHeight + iOffset)
				gtk_widget_set_size_request(scrollbarhLeft, iDivideX - verticalScrollBarWidth, horizontalScrollBarHeight)
				gtk_layout_move(GTK_LAYOUT(FHandle), scrollbarhRight, iDivideX + 7, dwClientY - horizontalScrollBarHeight + iOffset)
				gtk_widget_set_size_request(scrollbarhRight, dwClientX - iDivideX - 7 - verticalScrollBarWidth, horizontalScrollBarHeight)
				gtk_widget_show(scrollbarvTop)
				gtk_widget_show(scrollbarhLeft)
			#endif
		End If
		If OnSplitVerticallyChange Then OnSplitVerticallyChange(*Designer, This, Value)
	End Property
	
	Private Property EditControl.SplittedHorizontally As Boolean
		Return bDividedY
	End Property
	
	Private Property EditControl.SplittedHorizontally(Value As Boolean)
		Var iOffset = 0
		#ifdef __USE_GTK2__
			iOffset = 2
		#endif
		If Not Value Then
			bDividedY = False
			bInDivideY = False
			iDivideY = 0
			iDividedY = 0
			ActiveCodePane = 1
			#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
				ShowWindow sbScrollBarvTop, SW_HIDE
				MoveWindow sbScrollBarvBottom, ScaleX(dwClientX - 17), ScaleY(7), ScaleX(17), ScaleY(dwClientY - 17 - 7), True
			#else
				gtk_widget_hide(scrollbarvTop)
				gtk_layout_move(GTK_LAYOUT(FHandle), scrollbarvBottom, dwClientX - verticalScrollBarWidth + iOffset, 7)
				gtk_widget_set_size_request(scrollbarvBottom, verticalScrollBarWidth, dwClientY - horizontalScrollBarHeight - 7)
			#endif
		Else
			If bDividedX Then SplittedVertically = False
			If Not bDividedY Then
				VScrollPosTop = VScrollPosBottom
			End If
			bDividedY = True
			If iDivideY <= 0 Then iDivideY = (dwClientY - 17) / 2: iDividedY = iDivideY
			#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
				ShowWindow sbScrollBarvTop, SW_SHOW
				MoveWindow sbScrollBarvTop, ScaleX(dwClientX - 17), 0, ScaleX(17), ScaleY(iDivideY), True
				MoveWindow sbScrollBarvBottom, ScaleX(dwClientX - 17), ScaleY(iDivideY + 7), ScaleX(17), ScaleY(dwClientY - iDivideY - 7 - 17), True
			#else
				gtk_widget_show(scrollbarvTop)
				gtk_layout_move(GTK_LAYOUT(FHandle), scrollbarvTop, dwClientX - verticalScrollBarWidth + iOffset, 0)
				gtk_widget_set_size_request(scrollbarvTop, verticalScrollBarWidth, iDivideY)
				gtk_layout_move(GTK_LAYOUT(FHandle), scrollbarvBottom, dwClientX - verticalScrollBarWidth + iOffset, iDivideY + 7)
				gtk_widget_set_size_request(scrollbarvBottom, verticalScrollBarWidth, dwClientY - iDivideY - 7 - horizontalScrollBarHeight)
			#endif
		End If
		If OnSplitHorizontallyChange Then OnSplitHorizontallyChange(*Designer, This, Value)
	End Property
	
	Property EditControl.TopLine As Integer
		If ActiveCodePane = 0 Then
			Return VScrollPosTop
		Else
			Return VScrollPosBottom
		End If
	End Property
	
	Property EditControl.TopLine(Value As Integer)
		Dim As Integer Ptr pVScrollPos
		If ActiveCodePane = 0 Then
			pVScrollPos = @VScrollPosTop
		Else
			pVScrollPos = @VScrollPosBottom
		End If
		*pVScrollPos = Min(GetCaretPosY(Value), Max(0, IIf(ActiveCodePane = 0, VScrollMaxTop, VScrollMaxBottom) - VisibleLinesCount(ActiveCodePane)))
		#ifdef __USE_GTK__
			If ActiveCodePane = 0 Then
				gtk_adjustment_set_value(adjustmentvTop, *pVScrollPos)
			Else
				gtk_adjustment_set_value(adjustmentvBottom, *pVScrollPos)
			End If
		#else
			si.cbSize = SizeOf (si)
			si.fMask = SIF_POS
			si.nPos = *pVScrollPos
			If ActiveCodePane = 0 Then
				SetScrollInfo(sbScrollBarvTop, SB_CTL, @si, True)
			Else
				SetScrollInfo(sbScrollBarvBottom, SB_CTL, @si, True)
			End If
		#endif
		PaintControl
	End Property
	
	Sub EditControl._LoadFromHistory(ByRef HistoryItem As EditControlHistory Ptr, bToBack As Boolean, ByRef oldItem As EditControlHistory Ptr, bWithoutPaint As Boolean = False)
		If HistoryItem = 0 OrElse oldItem = 0 Then Return
		If HistoryItem->Lines.Count < 1 Then Return
		For i As Integer = Content.Lines.Count - 1 To 0 Step -1
			_Delete(Cast(EditControlLine Ptr, Content.Lines.Items[i]))
			Content.Lines.Remove i
		Next i
		'Content.Lines.Clear
		Dim As EditControlStatement Ptr srcStmtPtr
		Dim As EditControlLine Ptr srcLinePtr
		For i As Integer = 0 To HistoryItem->Lines.Count - 1
			FECLine = _New( EditControlLine)
			If FECLine = 0 Then Return
			OlddwClientX = 0
			srcLinePtr = Cast(EditControlLine Ptr, HistoryItem->Lines.Item(i))
			If srcLinePtr = 0 Then Continue For
			With *srcLinePtr
				If .Text = 0 Then Continue For
				WLet(FECLine->Text, * (.Text))
				If FECLine->Text = 0 Then Return
				FECLine->Breakpoint = .Breakpoint
				FECLine->BreakpointCount = .BreakpointCount
				FECLine->BreakpointCondition = .BreakpointCondition
				FECLine->Bookmark = .Bookmark
				FECLine->CommentIndex = .CommentIndex
				FECLine->ConstructionIndex = .ConstructionIndex
				FECLine->ConstructionPart = .ConstructionPart
				FECLine->ConstructionPartCount = .ConstructionPartCount
				FECLine->ConstructionNextCount = .ConstructionNextCount
				FECLine->InAsm = .InAsm
				FECLine->InConstructionIndex = .InConstructionIndex
				FECLine->InConstructionPart = .InConstructionPart
				FECLine->InCondition = .InCondition
				FECLine->Collapsible = .Collapsible
				FECLine->Collapsed = .Collapsed
				FECLine->CollapsedFully = .CollapsedFully
				FECLine->LineContinues = .LineContinues
				FECLine->Visible = .Visible
			End With
			For ii As Integer = 0 To srcLinePtr->Statements.Count - 1
				srcStmtPtr = Cast(EditControlStatement Ptr, srcLinePtr->Statements.Item(ii))
				If srcStmtPtr = 0 Then Continue For
				With *srcStmtPtr
					FECStatement = _New( EditControlStatement)
					If .Text = 0 OrElse FECStatement = 0 Then Continue For
					WLet(FECStatement->Text, * (.Text))
					FECStatement->ConstructionIndex = .ConstructionIndex
					FECStatement->ConstructionPart = .ConstructionPart
					FECStatement->ConstructionPartCount = .ConstructionPartCount
					FECStatement->ConstructionNextCount = .ConstructionNextCount
					FECStatement->InAsm = .InAsm
					FECStatement->InConstructionIndex = .InConstructionIndex
					FECStatement->InConstructionPart = .InConstructionPart
					If srcLinePtr->MainStatement = srcStmtPtr Then
						FECLine->MainStatement = FECStatement
					End If
					FECLine->Statements.Add FECStatement
				End With
			Next
			Content.Lines.Add FECLine
		Next i
		If Content.Lines.Count = 0 Then
			FECLine = _New( EditControlLine)
			If FECLine = 0 Then Return
			OlddwClientX = 0
			WLet(FECLine->Text, "")
			Content.Lines.Add FECLine
		End If
		If bToBack Then
			FSelStartLine = oldItem->OldSelStartLine
			FSelStartChar = oldItem->OldSelStartChar
			FSelEndLine = oldItem->OldSelEndLine
			FSelEndChar = oldItem->OldSelEndChar
		Else
			FSelStartLine = HistoryItem->SelStartLine
			FSelStartChar = HistoryItem->SelStartChar
			FSelEndLine = HistoryItem->SelEndLine
			FSelEndChar = HistoryItem->SelEndChar
		End If
		bOldCommented = True
		#ifdef __USE_GTK__
			If cr Then
		#else
			If Handle Then
		#endif
			If Not bWithoutPaint Then ScrollToCaret
		End If
		OldnCaretPosX = nCaretPosX
		OldCharIndex = GetOldCharIndex
		If OnChange Then OnChange(*Designer, This)
		ModifiedLine = True
		Modified = True
	End Sub
	
	Sub EditControl._FillHistory(ByRef item As EditControlHistory Ptr, ByRef Comment As WString)
		If item = 0 Then Return
		WLet(item->Comment, Comment)
		Dim As EditControlStatement Ptr srcStmtPtr
		Dim As EditControlLine Ptr srcLinePtr
		For i As Integer = 0 To Content.Lines.Count - 1
			srcLinePtr = Cast(EditControlLine Ptr, Content.Lines.Items[i])
			If srcLinePtr = 0 Then Continue For
			With *srcLinePtr
				FECLine = _New( EditControlLine)
				If .Text = 0 OrElse FECLine = 0 Then  Continue For
				WLet(FECLine->Text, * (.Text))
				If FECLine->Text = 0 Then Return
				FECLine->Breakpoint = .Breakpoint
				FECLine->BreakpointCount = .BreakpointCount
				FECLine->BreakpointCondition = .BreakpointCondition
				FECLine->Bookmark = .Bookmark
				FECLine->CommentIndex = .CommentIndex
				FECLine->ConstructionIndex = .ConstructionIndex
				FECLine->ConstructionPart = .ConstructionPart
				FECLine->ConstructionPartCount = .ConstructionPartCount
				FECLine->ConstructionNextCount = .ConstructionNextCount
				FECLine->InAsm = .InAsm
				FECLine->InConstructionIndex = .InConstructionIndex
				FECLine->InConstructionPart = .InConstructionPart
				FECLine->InCondition = .InCondition
				FECLine->Collapsed = .Collapsed
				FECLine->CollapsedFully = .CollapsedFully
				FECLine->Collapsible = .Collapsible
				FECLine->LineContinues = .LineContinues
				FECLine->Visible = .Visible
			End With
			For ii As Integer = 0 To srcLinePtr->Statements.Count - 1
				srcStmtPtr = Cast(EditControlStatement Ptr, srcLinePtr->Statements.Item(ii))
				If srcStmtPtr = 0 Then Continue For
				With *srcStmtPtr
					FECStatement = _New( EditControlStatement)
					If .Text = 0 OrElse FECStatement = 0 Then Continue For
					WLet(FECStatement->Text, * (.Text))
					FECStatement->ConstructionIndex = .ConstructionIndex
					FECStatement->ConstructionPart = .ConstructionPart
					FECStatement->ConstructionPartCount = .ConstructionPartCount
					FECStatement->ConstructionNextCount = .ConstructionNextCount
					FECStatement->InAsm = .InAsm
					FECStatement->InConstructionIndex = .InConstructionIndex
					FECStatement->InConstructionPart = .InConstructionPart
					If srcLinePtr->MainStatement = srcStmtPtr  Then
						FECLine->MainStatement = FECStatement
					End If
					FECLine->Statements.Add FECStatement
				End With
			Next
			item->Lines.Add FECLine
		Next i
	End Sub
	
	Sub EditControl._ClearHistory(Index As Integer = 0)
		For i As Integer = FHistory.Count - 1 To Index Step -1
			_Delete( Cast(EditControlHistory Ptr, FHistory.Items[i]))
			FHistory.Remove i
		Next i
		If Index < 1 Then FHistory.Clear
	End Sub
	
	'Function TextWithoutQuotesAndComments(subject As String, OldCommentIndex As Integer = 0, WithoutComments As Boolean = True, WithoutBracket As Boolean = False, WithoutDoubleSpaces As Boolean = False) As String
	'	Dim As String Result, ch, sLine = subject
	'	Dim As Integer cc, iPos = -1, n = Len(subject)
	'	Dim As Boolean q, c
	'	For i As Integer = 1 To OldCommentIndex
	'		iPos = InStr(iPos + 1, sLine, "'/")
	'	Next
	'	If iPos = 0 Then Return Space(n) Else sLine = Space(iPos + 1) & Mid(sLine, iPos + 2)
	'	For i As Integer = 0 To Len(sLine)
	'		ch = Mid(sLine, i, 1)
	'		If Not c AndAlso ch = """" Then
	'			q = Not q
	'			Result += """"
	'		ElseIf Not q AndAlso ch = "/" AndAlso Mid(sLine, i + 1, 1) = "'" Then
	'			c = True
	'			cc += 1
	'			Result += " "
	'		ElseIf Not q AndAlso ch = "/" AndAlso Mid(sLine, i - 1, 1) = "'" Then
	'			cc -= 1
	'			If cc = 0 Then
	'				c = False
	'			ElseIf cc < 0 Then
	'				Result += Space(n - i + 1)
	'				Exit For
	'			End If
	'			Result += " "
	'		ElseIf c OrElse q Then
	'			Result += " "
	'		ElseIf CInt(WithoutComments) AndAlso CInt(ch = "'" OrElse LCase(Mid(sLine, i, 4)) = "rem ") Then
	'			Result += Space(n - i + 1)
	'			Exit For
	'		ElseIf WithoutBracket AndAlso ch = "(" Then
	'			Result += " "
	'		ElseIf ch = !"\t" Then
	'			Result += " "
	'		ElseIf WithoutDoubleSpaces AndAlso CBool(ch = " ") AndAlso EndsWith(Result, " ") Then
	'			Result += ""
	'		Else
	'			Result += ch
	'		End If
	'	Next
	'	Return Result
	'End Function
	
	Function TextWithoutQuotesAndComments(subject As String, _
		OldCommentIndex As Integer = 0, _
		WithoutComments As Boolean = True, _
		WithoutBracket As Boolean = False, _
		WithoutDoubleSpaces As Boolean = False) As String
		Dim As Integer n = Len(subject)
		If n = 0 Then Return ""
		
		' Preallocate result buffer
		Dim As String result = Space(n)
		Dim As UByte Ptr src = StrPtr(subject)
		Dim As UByte Ptr dst = StrPtr(result)
		If src = 0 OrElse dst = 0 Then Return ""
		
		Dim As Integer i = 0, w = 0
		Dim As Boolean q = False         ' inside string ""
		Dim As Boolean c = False         ' inside block comment /' ... '/
		Dim As Integer cc = 0            ' depth of nested block comments
		Dim As Integer iPos = -1         ' for OldCommentIndex
		Dim As Integer lastSpace = 0     ' for removing double spaces
		
		' ---------------------------
		' 1. Process OldCommentIndex
		' ---------------------------
		If OldCommentIndex > 0 Then
			For j As Integer = 1 To OldCommentIndex
				iPos = InStr(iPos + 1, subject, "'/")
				If iPos = 0 Then Exit For
			Next
			If iPos = 0 Then Return Space(n)
			' Replace all characters up to OldCommentIndex with spaces
			For j As Integer = 1 To iPos
				dst[w] = 32
				w += 1
			Next
			i = iPos
		End If
		
		' ---------------------------
		' 2. Main loop
		' ---------------------------
		While i < n
			Dim As UByte ch = src[i]
			
			' ---------------------------
			' 2.1 String handling ""
			' ---------------------------
			If Not c AndAlso Not q AndAlso ch = 34 Then
				q = True
				dst[w] = 34
				lastSpace = 0
				
			ElseIf q AndAlso ch = 34 Then
				q = False
				dst[w] = 34
				lastSpace = 0
				
				' ---------------------------
				' 2.2 Start of block comment /'
				' ---------------------------
			ElseIf Not q AndAlso ch = 47 AndAlso i < n - 1 AndAlso src[i + 1] = 39 Then
				c = True
				cc += 1
				dst[w] = 32
				dst[w + 1] = 32
				lastSpace = 1
				i += 1  ' skip the next char of /'
				If Not WithoutDoubleSpaces Then w += 1  ' both chars became spaces, the positions stay the same
				
				' ---------------------------
				' 2.3 End of block comment '/
				' ---------------------------
			ElseIf Not q AndAlso ch = 39 AndAlso i < n - 1 AndAlso src[i + 1] = 47 Then
				cc -= 1
				dst[w] = 32
				dst[w + 1] = 32
				lastSpace = 1
				If cc <= 0 Then c = False
				i += 1  ' skip the next char of '/
				If Not WithoutDoubleSpaces Then w += 1  ' both chars became spaces, the positions stay the same
				
				' ---------------------------
				' 2.4 Inside string or block comment
				' ---------------------------
			ElseIf q OrElse c Then
				dst[w] = 32
				lastSpace = 1
				
				' ---------------------------
				' 2.5 Single-line comment ' or REM
				' ---------------------------
			ElseIf WithoutComments AndAlso ch = 39 Then
				' rest of the line -> spaces
				For j As Integer = w To n - 1
					dst[j] = 32
				Next
				Exit While
				
			ElseIf WithoutComments AndAlso CBool((ch = 82 OrElse ch = 114) AndAlso _
				i <= n - 4 AndAlso _
				(src[i + 1] = 69 OrElse src[i + 1] = 101) AndAlso _
				(src[i + 2] = 77 OrElse src[i + 2] = 109) AndAlso _
				src[i + 3] = 32) Then
				
				' Fill rest of line with spaces (same length behaviour)
				For j As Integer = w To n - 1
					dst[j] = 32
				Next
				Exit While
				
				' ---------------------------
				' 2.6 Remove '(' if requested
				' ---------------------------
			ElseIf WithoutBracket AndAlso ch = 40 Then
				dst[w] = 32
				lastSpace = 1
				
				' ---------------------------
				' 2.7 Tab character
				' ---------------------------
			ElseIf ch = 9 Then
				dst[w] = 32
				lastSpace = 1
				
				' ---------------------------
				' 2.8 Remove double spaces
				' ---------------------------
			ElseIf WithoutDoubleSpaces AndAlso ch = 32 Then
				If lastSpace = 0 Then
					dst[w] = 32
					lastSpace = 1
				Else
					w -= 1  ' skip repeated space
				End If
				
				' ---------------------------
				' 2.9 Normal character
				' ---------------------------
			Else
				dst[w] = ch
				lastSpace = 0
			End If
			
			i += 1
			w += 1
		Wend
		
		Return Left(result, w)
	End Function
	
	Function EditControlContent.GetConstruction(ByRef wLine As WString, ByRef iType As Integer = 0, OldCommentIndex As Integer = 0, InAsm As Boolean = False, TextIsWithoutQuotesAndComments As Boolean = False) As Integer
		#ifndef __FB_JS__ 'WebAssembly has no computed gotos (fb_ErrorSetHandler)
			On Error Goto ErrorHandler
		#endif
		If Trim(wLine, Any !"\t ") = "" Then Return -1
		Dim As String sLine = wLine
		Dim As String sLineTrim
		If InAsm AndAlso CBool(InStr(LCase(wLine), "asm") = 0) Then Return -1
		If CStyle Then Return -1
		If Trim(sLine, Any !"\t ") = "" Then Return -1
		'		iPos = -1
		'		For i As Integer = 1 To OldCommentIndex
		'			iPos = InStr(iPos + 1, sLine, "'/")
		'		Next
		'		If iPos = 0 Then Return -1 Else sLine = Mid(sLine, iPos + 2)
		'		iPos = InStr(sLine, "/'")
		If Not TextIsWithoutQuotesAndComments Then sLine = TextWithoutQuotesAndComments(sLine, OldCommentIndex, False, True, True)
		iPos = InStr(sLine, "'")
		If iPos = 0 Then iPos = Len(sLine) Else iPos -= 1
		For i As Integer = 0 To UBound(Constructions)
			sLineTrim = Trim(LCase(sLine), Any !"\t ") & " "
			With Constructions(i)
				If CInt(CInt(StartsWith(sLineTrim, LCase(.Name0 & " "))) OrElse _
					CInt(CInt(CInt(.Name01 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name01 & " "))) OrElse _
					CInt(.Name02 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name02 & " "))) OrElse _
					CInt(.Name03 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name03 & " "))) OrElse _
					CInt(.Name04 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name04 & " "))) OrElse _
					CInt(.Name05 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name05 & " "))) OrElse _
					CInt(.Name06 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name06 & " "))) OrElse _
					CInt(.Name07 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name07 & " "))) OrElse _
					CInt(.Name08 <> "" AndAlso StartsWith(sLineTrim, LCase(.Name08 & " ")))))) AndAlso _
					CInt(CInt(.Exception = "") OrElse CInt(InStr(LCase(Trim(..Left(Replace(sLine, !"\t", " "), iPos), Any !"\t ")), LCase(.Exception)) = 0)) AndAlso _
					CInt(..Left(LTrim(Mid(sLineTrim, Len(Trim(.Name0)) + 1), Any !"\t "), 1) <> "=") AndAlso _
					CInt(LCase(..Left(LTrim(Mid(sLineTrim, Len(Trim(.Name0)) + 1), Any !"\t "), 3)) <> "as " OrElse InStr(Trim(.Name0), " ") > 0) Then
					iType = 0
					Return i
				ElseIf CInt(CInt(CInt(.Name1 <> "") AndAlso (CInt(StartsWith(sLineTrim, LCase(.Name1) & " ")) OrElse CInt(StartsWith(Trim(sLineTrim), LCase(.Name1))))) OrElse _
					CInt(CInt(.Name2 <> "") AndAlso (CInt(StartsWith(sLineTrim, LCase(.Name2) & " ")) OrElse CInt(StartsWith(Trim(sLineTrim) & ":", LCase(.Name2))))) OrElse _
					CInt(CInt(.Name3 <> "") AndAlso (CInt(StartsWith(sLineTrim, LCase(.Name3) & " ")) OrElse CInt(StartsWith(Trim(sLineTrim) & ":", LCase(.Name3)))))) AndAlso _
					CInt(CInt(.Exception = "") OrElse CInt(InStr(LCase(Trim(..Left(sLine, iPos), Any !"\t ")), LCase(.Exception)) = 0)) Then
					iType = 1
					Return i
				ElseIf CInt(StartsWith(sLineTrim, LCase(.EndName & " "))) OrElse _
					CInt(CInt(i = 0) AndAlso CInt(StartsWith(sLineTrim, "endif "))) Then
					iType = 2
					Return i
				End If
			End With
		Next i
		Return -1
		Exit Function
		ErrorHandler:
		MsgBox ErrDescription(Err) & " (" & Err & ") " & _
		"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
		"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
		"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
	End Function
	
	Function IsArg(j As Integer) As Boolean
		Return j >= Asc("A") And j <= Asc("Z") OrElse _
		j >= Asc("a") And j <= Asc("z") OrElse _
		j >= Asc("0") And j <= Asc("9") OrElse _
		j = Asc("_")
	End Function
	
	Function FindCommentIndex(ByRef Value As WString, ByRef OldiC As Integer) As Integer
		Dim As Boolean bQ
		Dim As Integer j = 1, l = Len(Value)
		Dim As Integer iC = OldiC
		Var Slash_ = Asc("/"), Apostrophe = Asc("'"), Quotes = Asc("""")
		Do While j <= l
			If iC = 0 AndAlso Value[j - 1] = Quotes Then
				bQ = Not bQ
			ElseIf Not bQ Then
				If Value[j - 1] = Slash_ AndAlso Value[j] = Apostrophe Then
					iC = iC + 1
					j = j + 1
				ElseIf iC > 0 AndAlso Value[j - 1] = Apostrophe AndAlso Value[j] = Slash_ Then
					iC = iC - 1
					j = j + 1
				ElseIf iC = 0 AndAlso Value[j - 1] = Apostrophe Then
					Exit Do
				End If
			End If
			j = j + 1
		Loop
		Return iC
	End Function
	
	Sub EditControl.ChangeCollapseState(LineIndex As Integer, Value As Boolean)
		If LineIndex < 0 OrElse LineIndex > Content.Lines.Count - 1 Then Exit Sub
		Dim As Integer j, Idx
		Dim FECLine As EditControlLine Ptr = Content.Lines.Items[LineIndex]
		Dim As EditControlLine Ptr FECLine2
		Dim As EditControlStatement Ptr FECStatement
		OlddwClientX = 0
		If FECLine = 0 OrElse FECLine->Text = 0 Then Return
		If OnTextChanging Then OnTextChanging(*Designer, This)
		FECLine->Collapsed = Value
		If FECLine->Collapsed Then
			FECLine->CollapsedFully = True
			If Not EndsWith(*FECLine->Text, "'...'") Then
				WAdd(FECLine->Text, " '...'")
				FECLine->Ends.Clear
				FECLine->EndsCompleted = False
			End If
			For i As Integer = LineIndex To Content.Lines.Count - 1
				FECLine2 = Content.Lines.Items[i]
				If i > LineIndex Then FECLine2->Visible = False
				For iii As Integer = IIf(i = LineIndex, FECLine->Statements.IndexOf(FECLine->MainStatement) + 1, 0) To FECLine2->Statements.Count - 1
					FECStatement = FECLine2->Statements.Item(iii)
					If FECStatement->ConstructionIndex = FECLine->ConstructionIndex OrElse (FECLine->ConstructionPart = 1 AndAlso FECLine->ConstructionIndex = C_Class AndAlso FECStatement->ConstructionIndex = C_Type) Then
						If FECStatement->ConstructionPart = 2 Then
							j -= 1 - FECStatement->ConstructionPartCount
							If j = -1 Then
								If (FECLine->ConstructionPart = 1) OrElse FECLine2->Collapsible Then
									If FECLine2->Statements.IndexOf(FECLine2->MainStatement) > iii Then FECLine->CollapsedFully = False
									FECLine2->Visible = True
								End If
								Exit For, For
							End If
						ElseIf FECStatement->ConstructionPart = 0 Then
							j += 1
						ElseIf FECStatement->ConstructionPart = 1 Then
							j -= FECStatement->ConstructionPartCount
							If FECLine->ConstructionPart = 1 Then
								If j = 0 Then
									FECLine2->Visible = True
									Exit For, For
								End If
							End If
						End If
					End If
				Next iii
			Next i
		Else
			If EndsWith(*FECLine->Text, "'...'") Then
				FECLine->CollapsedFully = False
				WLetEx(FECLine->Text, RTrim(.Left(*FECLine->Text, Len(*FECLine->Text) - 5)))
				FECLine->Ends.Clear
				FECLine->EndsCompleted = False
			End If
			Dim As EditControlLine Ptr OldCollapsed
			Dim As Boolean bSetVisible
			For i As Integer = LineIndex + 1 To Content.Lines.Count - 1
				FECLine2 = Content.Lines.Items[i]
				If FECLine2->Visible Then Exit For
				FECLine2->Visible = True
				If CInt(OldCollapsed = 0) AndAlso CInt(FECLine2->Collapsed) Then
					OldCollapsed = FECLine2
					j = 0
				ElseIf OldCollapsed <> 0 Then
					bSetVisible = True
					If FECLine2->ConstructionIndex = OldCollapsed->ConstructionIndex OrElse (OldCollapsed->ConstructionPart = 1 AndAlso OldCollapsed->ConstructionIndex = C_Class AndAlso FECLine2->ConstructionIndex = C_Type) Then
						If FECLine2->ConstructionPart = 2 Then
							j -= 1
							If j = -1 Then
								If OldCollapsed->ConstructionPart = 1 Then bSetVisible = False
								OldCollapsed = 0
							End If
						ElseIf FECLine2->ConstructionPart = 0 Then
							j += 1
						ElseIf FECLine2->ConstructionPart = 1 Then
							If j = 0 Then
								bSetVisible = False
								If FECLine2->Collapsed Then
									OldCollapsed = FECLine2
								Else
									OldCollapsed = 0
								End If
							End If
						End If
					End If
					If bSetVisible Then FECLine2->Visible = False
				End If
				If FECLine2->Visible Then
					'					Idx = VisibleLines.IndexOf(FECLine2)
					'					If Idx = -1 Then VisibleLines.Insert VisibleLines.IndexOf(FECLine) + 1, FECLine2
					FECLine = FECLine2
				End If
			Next i
		End If
	End Sub
	
	Sub EditControl.ChangeInConstruction(LineIndex As Integer, OldConstructionIndex As Integer, OldConstructionPart As Integer)
		'		If LineIndex < 0 OrElse LineIndex > Content.Lines.Count - 1 Then Exit Sub
		'		Dim As Integer j, Idx
		'		Dim FECLine As EditControlLine Ptr = Content.Lines.Items[LineIndex]
		'		Dim As EditControlLine Ptr FECLine2
		'		If FECLine->Construction Then
		'			If Not EndsWith(*FECLine->Text, "'...'") Then
		'				WLetEx(FECLine->Text, *FECLine->Text & " '...'", True)
		'			End If
		'			For i As Integer = LineIndex + 1 To Content.Lines.Count - 1
		'				FECLine2 = Content.Lines.Items[i]
		'				FECLine2->Visible = False
		''				Idx = VisibleLines.IndexOf(FECLine2)
		''				If Idx > -1 Then VisibleLines.Remove Idx
		'				If FECLine2->ConstructionIndex = FECLine->ConstructionIndex Then
		'					If FECLine2->ConstructionPart = 2 Then
		'						j -= 1
		'						If j = -1 Then
		'							Exit For
		'						End If
		'					ElseIf FECLine2->ConstructionPart = 0 Then
		'						j += 1
		'					End If
		'				End If
		'			Next i
		'		Else
		'			If EndsWith(*FECLine->Text, "'...'") Then
		'				WLetEx(FECLine->Text, RTrim(.Left(*FECLine->Text, Len(*FECLine->Text) - 5)), True)
		'			End If
		'			Dim As EditControlLine Ptr OldCollapsed
		'			For i As Integer = LineIndex + 1 To Content.Lines.Count - 1
		'				FECLine2 = Content.Lines.Items[i]
		'				If FECLine2->Visible Then Exit For
		'				FECLine2->Visible = True
		'				If CInt(OldCollapsed = 0) AndAlso CInt(FECLine2->Collapsed) Then
		'					OldCollapsed = FECLine2
		'					j = 0
		'				ElseIf OldCollapsed <> 0 Then
		'					If FECLine2->ConstructionIndex = OldCollapsed->ConstructionIndex Then
		'						If FECLine2->ConstructionPart = 2 Then
		'							j -= 1
		'							If j = -1 Then
		'								OldCollapsed = 0
		'							End If
		'						ElseIf FECLine2->ConstructionPart = 0 Then
		'							j += 1
		'						End If
		'					End If
		'					FECLine2->Visible = False
		'				End If
		'				If FECLine2->Visible Then
		''					Idx = VisibleLines.IndexOf(FECLine2)
		''					If Idx = -1 Then VisibleLines.Insert VisibleLines.IndexOf(FECLine) + 1, FECLine2
		'					FECLine = FECLine2
		'				End If
		'			Next i
		'		End If
	End Sub
	
	Sub EditControl.CollapseAll
		For i As Integer = 0 To Content.Lines.Count - 1
			With *Cast(EditControlLine Ptr, Content.Lines.Items[i])
				If .Collapsible AndAlso Not .Collapsed Then ChangeCollapseState i, True
			End With
		Next
		PaintControl
	End Sub
	
	Sub EditControl.UnCollapseAll
		For i As Integer = 0 To Content.Lines.Count - 1
			With *Cast(EditControlLine Ptr, Content.Lines.Items[i])
				If .Collapsible AndAlso .Collapsed Then ChangeCollapseState i, False
			End With
		Next
		PaintControl
	End Sub
	
	Sub EditControl.CollapseAllProcedures
		For i As Integer = 0 To Content.Lines.Count - 1
			With *Cast(EditControlLine Ptr, Content.Lines.Items[i])
				If .Collapsible AndAlso CBool(.ConstructionIndex >= C_P_Region) AndAlso Not .Collapsed Then ChangeCollapseState i, True
			End With
		Next
		PaintControl
	End Sub
	
	Sub EditControl.UnCollapseAllProcedures
		For i As Integer = 0 To Content.Lines.Count - 1
			With *Cast(EditControlLine Ptr, Content.Lines.Items[i])
				If .Collapsible AndAlso CBool(.ConstructionIndex >= C_P_Region) AndAlso .Collapsed Then ChangeCollapseState i, False
			End With
		Next
		PaintControl
	End Sub
	
	Sub EditControl.CollapseCurrent
		With *Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])
			If .Collapsible AndAlso Not .Collapsed Then ChangeCollapseState FSelEndLine, True
		End With
		PaintControl
	End Sub
	
	Sub EditControl.UnCollapseCurrent
		With *Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])
			If .Collapsible AndAlso .Collapsed Then ChangeCollapseState FSelEndLine, False
		End With
		PaintControl
	End Sub
	
	'There is a text after the statement in its line: "If a Then b = 1" has no End If. The statements are split after Then
	Private Function IsTextAfterStatement(ecl As EditControlLine Ptr, StatementIndex As Integer, OldCommentIndex As Integer) As Boolean
		Dim As String sLine = RTrim(TextWithoutQuotesAndComments(*ecl->Text, OldCommentIndex))
		Dim As Integer iPosSymbol = -1
		For i As Integer = 0 To StatementIndex
			iPosSymbol += Len(*Cast(EditControlStatement Ptr, ecl->Statements.Item(i))->Text) + 1
		Next
		Return Len(sLine) > iPosSymbol AndAlso Mid(sLine, iPosSymbol + 1, 1) = " "
	End Function
	
	'The colon before the number of bits (a : 1 As ULong, As ULong a : 1, b : 2) does not separate statements: it is replaced
	'with Chr(1). sLine: in lower case, without strings and comments
	Private Sub HideColonsOfBitFields(ByRef sLine As WString)
		Dim As Integer iStart = 1, iColon = InStr(sLine, ":")
		Do While iColon > 0
			Dim As Integer i = iColon + 1, iDigits
			Do While Mid(sLine, i, 1) = " " OrElse Mid(sLine, i, 1) = !"\t"
				i += 1
			Loop
			iDigits = i
			Do While Mid(sLine, i, 1) >= "0" AndAlso Mid(sLine, i, 1) <= "9"
				i += 1
			Loop
			Dim As Boolean bBits
			If i > iDigits Then
				Dim As String sBefore = Trim(Replace(Mid(sLine, iStart, iColon - iStart), !"\t", " "))
				Dim As String sAfter = Replace(Mid(sLine, i), !"\t", " ")
				If StartsWith(sBefore, "dim ") Then sBefore = LTrim(Mid(sBefore, 5))
				If StartsWith(sBefore, "as ") Then
					sAfter = Left(LTrim(sAfter), 1)
					bBits = CBool(sAfter = "") OrElse CBool(sAfter = ",") OrElse CBool(sAfter = ":")
				Else
					bBits = CBool(sBefore <> "") AndAlso CBool(InStr(sBefore, " ") = 0) AndAlso StartsWith(sAfter, " ") AndAlso StartsWith(LTrim(sAfter), "as ")
				End If
			End If
			If bBits Then sLine[iColon - 1] = 1 Else iStart = iColon + 1
			iColon = InStr(iColon + 1, sLine, ":")
		Loop
	End Sub
	
	Sub EditControlContent.ChangeCollapsibility(LineIndex As Integer, ByRef LineText As WString = "", EC As Any Ptr = 0)
		If LineIndex < 0 OrElse LineIndex >= Lines.Count Then Exit Sub
		Dim As EditControlLine Ptr ecl = Lines.Items[LineIndex], eclOld, eclOld_
		Dim As Integer i, j, OldLineIndex = LineIndex - 1
		If OldLineIndex > -1 Then
			eclOld = Lines.Items[OldLineIndex]
		End If
		If ecl = 0 OrElse ecl->Text = 0 Then Exit Sub
		For ii As Integer = ecl->Statements.Count - 1 To 0 Step -1
			_Delete(Cast(EditControlStatement Ptr, ecl->Statements.Item(ii)))
		Next
		ecl->Statements.Clear
		Dim As WString Ptr LineTextOld, LineText_
		'If LineText <> "" Then
		'	*LineText_ = LineText
		'Else
		WLet(LineTextOld, LCase(TextWithoutQuotesAndComments(*ecl->Text, IIf(eclOld = 0, 0, eclOld->CommentIndex))))
		'End If
		Dim As Boolean Collapsible
		Dim As List Statements
		Dim As WString Ptr res(Any)
		WLet(LineText_, *LineTextOld)
		*LineText_ = Replace(*LineText_, " then ", " then:")
		*LineText_ = Replace(*LineText_, ")then ", ")then:")
		*LineText_ = Replace(*LineText_, " else ", " else:")
		*LineText_ = Replace(*LineText_, ":else ", ":else:")
		If StartsWith(*LineText_, "else ") Then WLetEx(LineText_, "else:" & Mid(*LineText_, 6))
		If InStr(*LineText_, ":") Then HideColonsOfBitFields *LineText_
		Split(*LineText_, ":", res())
		Dim As Integer iPosSymbol = -1
		Dim As EditControlStatement Ptr ecs, ecs_, ecsOld_
		For ii As Integer = 0 To UBound(res)
			ecs = _New(EditControlStatement)
			If InStr(*res(ii), Chr(1)) Then WLet(ecs->Text, Replace(*res(ii), Chr(1), ":")) Else WLet(ecs->Text, *res(ii))
			ecl->Statements.Add ecs
			WLet(LineText_, *ecs->Text)
			If LineText_ = 0 Then Return
			If LCase(Trim(*LineText_)) = "private" OrElse LCase(Trim(*LineText_)) = "protected" OrElse LCase(Trim(*LineText_)) = "public" Then
				WAdd(LineText_, ":")
			End If
			iPosSymbol = iPosSymbol + Len(*LineText_) + 1
			If ii = 0 Then
				ecsOld_ = 0
				If eclOld > 0 AndAlso eclOld->Statements.Count > 0 Then
					ecsOld_ = eclOld->Statements.Item(eclOld->Statements.Count - 1)
				End If
				If (ecsOld_ > 0) AndAlso EndsWith(Trim(*ecsOld_->Text), " _") Then
					Dim iii As Integer
					For iii = LineIndex - 1 To 0 Step -1
						eclOld_ = Lines.Items[iii]
						For iiii As Integer = eclOld_->Statements.Count - 1 To 0 Step -1
							ecs_ = eclOld_->Statements.Items[iiii]
							If Not EndsWith(Trim(*ecs_->Text), " _") Then
								Exit For, For
							End If
							WLetEx(LineText_, ..Left(Trim(*ecs_->Text), Len(Trim(*ecs_->Text)) - 1) & *LineText_)
							ecsOld_ = ecs_
						Next iiii
					Next
					If IsTextAfterStatement(ecl, 0, eclOld->CommentIndex) Then WAdd(LineText_, " 1")
					i = GetConstruction(*LineText_, j, 0, ecsOld_->InAsm, True)
					If ecsOld_->ConstructionIndex <> i OrElse ecsOld_->ConstructionPart <> j Then
						ecsOld_->ConstructionIndex = i
						ecsOld_->ConstructionPart = j
						If EC Then
							Cast(EditControl Ptr, EC)->ChangeCollapsibility iii + 1, *LineText_
						Else
							ChangeCollapsibility iii + 1, *LineText_
						End If
					End If
					WLet(LineText_, "")
					ecs->ConstructionIndex = -1
					ecs->ConstructionPart = -1
					WDeAllocate(res(ii))
					Continue For
				End If
			End If
			If (*LineText_ <> "") AndAlso EndsWith(Trim(*LineText_), " _") AndAlso (ii = UBound(res)) Then
				For iii As Integer = LineIndex + 1 To Lines.Count - 1
					eclOld_ = Lines.Items[iii]
					For iiii As Integer = 0 To eclOld_->Statements.Count - 1
						ecs_ = eclOld_->Statements.Items[iiii]
						WLetEx(LineText_, ..Left(*LineText_, Len(*LineText_) - IIf(EndsWith(Trim(*LineText_), " _"), 1, 0)) & Trim(*ecs_->Text))
						If Not EndsWith(Trim(*ecs_->Text), " _") Then
							If IsTextAfterStatement(eclOld_, iiii, Cast(EditControlLine Ptr, Lines.Items[iii - 1])->CommentIndex) Then WAdd(LineText_, " 1")
							Exit For, For
						End If
					Next iiii
				Next
			End If
			If StartsWith(Trim(LCase(*ecl->Text), Any !"\t "), "'#region") Then
				i = C_P_Region
				j = 0
			ElseIf StartsWith(Trim(LCase(*ecl->Text), Any !"\t "), "'#end region") Then
				i = C_P_Region
				j = 2
			Else
				If Len(RTrim(*LineTextOld)) > iPosSymbol AndAlso Mid(RTrim(*LineTextOld), iPosSymbol + 1, 1) = " " Then
					WAdd(LineText_, " 1")
				End If
				i = GetConstruction(*LineText_, j, IIf(eclOld = 0, 0, eclOld->CommentIndex), ecl->InAsm, True)
			End If
			ecs->ConstructionIndex = i
			ecs->ConstructionPart = j
			If ecs->ConstructionIndex = C_For AndAlso ecs->ConstructionPart = 2 Then
				ecs->ConstructionNextCount = InStrCount(*LineText_, ",")
				ecs->ConstructionPartCount = ecs->ConstructionNextCount
			End If
			If i > -1 Then
				If j = 0 OrElse j = 1 Then
					Statements.Add ecs
				Else
					Dim bFind As Boolean
					For iii As Integer = Statements.Count - 1 To 0 Step -1
						ecsOld_ = Statements.Items[iii]
						If ecsOld_->ConstructionPart = 1 Then
							Statements.Remove iii
						ElseIf ecsOld_->ConstructionPart = 0 Then
							bFind = True
							Statements.Remove iii
							Exit For
						End If
					Next
					If Not bFind Then
						Statements.Add ecs
					End If
				End If
			End If
			WDeAllocate(res(ii))
		Next
		WDeAllocate(LineText_)
		WDeAllocate(LineTextOld)
		Erase res
		'i = Content.GetConstruction(*ecl->Text, j, IIf(eclOld = 0, 0, eclOld->CommentIndex), ecl->InAsm)
		ecl->MainStatement = 0
		For iii As Integer = 0 To Statements.Count - 1
			ecsOld_ = Statements.Items[iii]
			If ecsOld_->ConstructionPart = 0 OrElse ecsOld_->ConstructionPart = 1 Then
				ecl->MainStatement = ecsOld_
				Exit For
			Else
				ecl->MainStatement = ecsOld_
			End If
		Next
		If ecl->MainStatement = 0 Then ecl->MainStatement = ecl->Statements.Items[0]
		i = ecl->MainStatement->ConstructionIndex
		j = ecl->MainStatement->ConstructionPart
		ecl->ConstructionIndex = i
		ecl->ConstructionPart = j
		ecl->ConstructionPartCount = ecl->MainStatement->ConstructionPartCount
		ecl->ConstructionNextCount = ecl->MainStatement->ConstructionNextCount
	End Sub
	
	Sub EditControl.ChangeCollapsibility(LineIndex As Integer, ByRef LineText As WString = "")
		Dim As Integer i, j, k, Idx
		Dim OldCollapsed As Boolean, OldConstructionIndex As Integer = -1, OldConstructionPart As Integer = 0, OldLineIndex As Integer = LineIndex - 1
		If LineIndex < 0 OrElse LineIndex > Content.Lines.Count - 1 Then Exit Sub
		Dim As EditControlLine Ptr ecl = Content.Lines.Items[LineIndex], eclOld, eclOld_
		If OldLineIndex > -1 Then
			eclOld = Content.Lines.Items[OldLineIndex]
		End If
		If ecl = 0 OrElse ecl->Text = 0 Then Exit Sub
		OldConstructionIndex = ecl->ConstructionIndex
		OldConstructionPart = ecl->ConstructionPart
		'For ii As Integer = ecl->Statements.Count - 1 To 0 Step -1
		'	Delete_(Cast(EditControlStatement Ptr, ecl->Statements.Item(ii)))
		'Next
		'ecl->Statements.Clear
		'Dim As UString LineText_
		''If LineText <> "" Then
		''	LineText_ = LineText
		''Else
		'	LineText_ = TextWithoutQuotesAndComments(*ecl->Text, IIf(eclOld = 0, 0, eclOld->CommentIndex))
		''End If
		'Dim As Boolean Collapsible
		'Dim As List Statements
		'Dim As UString res()
		'Split(LineText_, ":", res())
		'Dim As EditControlStatement Ptr ecs, ecs_, ecsOld_
		'For ii As Integer = 0 To UBound(res)
		'	ecs = New_(EditControlStatement)
		'	WLet(ecs->Text, res(ii))
		'	ecl->Statements.Add ecs
		'	LineText_ = *ecs->Text
		'	If ii = 0 Then
		'		ecsOld_ = 0
		'		If eclOld > 0 AndAlso eclOld->Statements.Count > 0 Then
		'			ecsOld_ = eclOld->Statements.Item(eclOld->Statements.Count - 1)
		'		End If
		'		If (ecsOld_ > 0) AndAlso EndsWith(Trim(*ecsOld_->Text), " _") Then
		'			Dim iii As Integer
		'			For iii = LineIndex - 1 To 0 Step -1
		'				eclOld_ = Content.Lines.Items[iii]
		'				For iiii As Integer = eclOld_->Statements.Count - 1 To 0 Step -1
		'					ecs_ = eclOld_->Statements.Items[iiii]
		'					If Not EndsWith(Trim(*ecs_->Text), " _") Then
		'						Exit For, For
		'					End If
		'					LineText_ = ..Left(Trim(*ecs_->Text), Len(Trim(*ecs_->Text)) - 1) & LineText_
		'					ecsOld_ = ecs_
		'				Next iiii
		'			Next
		'			i = Content.GetConstruction(LineText_, j, 0, ecsOld_->InAsm)
		'			If ecsOld_->ConstructionIndex <> i OrElse ecsOld_->ConstructionPart <> j Then
		'				ecsOld_->ConstructionIndex = i
		'				ecsOld_->ConstructionPart = j
		'				ChangeCollapsibility iii + 1, LineText_
		'			End If
		'			LineText_ = ""
		'			ecs->ConstructionIndex = -1
		'			ecs->ConstructionPart = -1
		'			Continue For
		'		End If
		'	End If
		'	If (LineText_ <> "") AndAlso EndsWith(Trim(LineText_), " _") AndAlso (ii = UBound(res)) Then
		'		For iii As Integer = LineIndex + 1 To Content.Lines.Count - 1
		'			eclOld_ = Content.Lines.Items[iii]
		'			For iiii As Integer = 0 To eclOld_->Statements.Count - 1
		'				ecs_ = eclOld_->Statements.Items[iiii]
		'				LineText_ = ..Left(LineText_, Len(LineText_) - IIf(EndsWith(Trim(LineText_), " _"), 1, 0)) & Trim(*ecs_->Text)
		'				If Not EndsWith(Trim(*ecs_->Text), " _") Then
		'					Exit For, For
		'				End If
		'			Next iiii
		'		Next
		'	End If
		'	If StartsWith(Trim(LCase(*ecl->Text), Any !"\t "), "'#region") Then
		'		i = C_P_Region
		'		j = 0
		'	ElseIf StartsWith(Trim(LCase(*ecl->Text), Any !"\t "), "'#end region") Then
		'		i = C_P_Region
		'		j = 2
		'	Else
		'		i = Content.GetConstruction(LineText_, j, IIf(eclOld = 0, 0, eclOld->CommentIndex), ecl->InAsm)
		'	End If
		'	ecs->ConstructionIndex = i
		'	ecs->ConstructionPart = j
		'	If i > -1 Then
		'		If j = 0 OrElse j = 1 Then
		'			Statements.Add ecs
		'		Else
		'			Dim bFind As Boolean
		'			For iii As Integer = Statements.Count - 1 To 0 Step -1
		'				ecsOld_ = Statements.Items[iii]
		'				If ecsOld_->ConstructionPart = 1 Then
		'					Statements.Remove iii
		'				ElseIf ecsOld_->ConstructionPart = 0 Then
		'					bFind = True
		'					Statements.Remove iii
		'					Exit For
		'				End If
		'			Next
		'			If Not bFind Then
		'				Statements.Add ecs
		'			End If
		'		End If
		'	End If
		'Next
		''i = Content.GetConstruction(*ecl->Text, j, IIf(eclOld = 0, 0, eclOld->CommentIndex), ecl->InAsm)
		'ecl->MainStatement = 0
		'For iii As Integer = 0 To Statements.Count - 1
		'	ecsOld_ = Statements.Items[iii]
		'	If ecsOld_->ConstructionPart = 0 OrElse ecsOld_->ConstructionPart = 1 Then
		'		ecl->MainStatement = ecsOld_
		'		Exit For
		'	Else
		'		ecl->MainStatement = ecsOld_
		'	End If
		'Next
		'If ecl->MainStatement = 0 Then ecl->MainStatement = ecl->Statements.Items[0]
		Content.ChangeCollapsibility LineIndex, LineText, @This
		i = ecl->MainStatement->ConstructionIndex
		j = ecl->MainStatement->ConstructionPart
		ecl->ConstructionIndex = i
		ecl->ConstructionPart = j
		ecl->Ends.Clear
		ecl->EndsCompleted = False
		OldCollapsed = ecl->Collapsed
		If i > -1 And (j = 0 OrElse j = 1) Then
			ecl->Collapsible = Constructions(i).Collapsible
			If EndsWith(*ecl->Text, "'...'") Then
				ecl->Collapsed = ecl->Collapsible
				ecl->CollapsedFully = ecl->Collapsible
			Else
				ecl->Collapsed = False
			End If
		Else
			ecl->Collapsible = False
			ecl->Collapsed = False
		End If
		If OldCollapsed <> ecl->Collapsed Then
			ChangeCollapseState LineIndex, ecl->Collapsed
		End If
		If OldConstructionIndex <> ecl->ConstructionIndex OrElse OldConstructionPart <> ecl->ConstructionPart Then
			ChangeInConstruction LineIndex, OldConstructionIndex, OldConstructionPart
		End If
		If OldLineIndex > -1 Then
			Dim As EditControlLine Ptr FECLine2
			If Not eclOld->Visible Then
				k = GetLineIndex(OldLineIndex, 0)
				Dim FECLine As EditControlLine Ptr = Content.Lines.Items[k]
				j = 0
				Var OldVisibleLineIndex = k
				For k = OldVisibleLineIndex To OldLineIndex + 1
					'For k = k + 1 To OldLineIndex
					FECLine2 = Content.Lines.Items[k]
					For iii As Integer = IIf(k = OldVisibleLineIndex, FECLine->Statements.IndexOf(FECLine->MainStatement) + 1, 0) To IIf(k = OldLineIndex + 1, ecl->Statements.IndexOf(ecl->MainStatement), FECLine2->Statements.Count - 1)
						FECStatement = FECLine2->Statements.Item(iii)
						If FECStatement->ConstructionIndex = FECLine->ConstructionIndex OrElse (FECLine->ConstructionPart = 1 AndAlso FECLine->ConstructionIndex = C_Class AndAlso FECStatement->ConstructionIndex = C_Type) Then
							If FECStatement->ConstructionPart = 2 Then
								j -= 1 - FECStatement->ConstructionPartCount
								If j = -1 Then
									If (FECLine->ConstructionPart = 1) OrElse FECLine2->Collapsible Then
										If FECLine2->Statements.IndexOf(FECLine2->MainStatement) > iii Then FECLine->CollapsedFully = False
										j = -1
									ElseIf (k = OldLineIndex + 1) AndAlso (iii = ecl->Statements.IndexOf(ecl->MainStatement)) Then
										j = 0
									End If
									Exit For, For
								End If
							ElseIf FECStatement->ConstructionPart = 0 Then
								j += 1
							ElseIf FECStatement->ConstructionPart = 1 Then
								j -= FECStatement->ConstructionPartCount
								If FECLine->ConstructionPart = 1 Then
									If j = 0 Then
										j = -1
										Exit For, For
									End If
								End If
							End If
						End If
					Next
				Next
				ecl->Visible = j = -1
				'If ecl->Visible AndAlso ecl->Collapsible AndAlso CBool(ecl = FECLine2) Then FECLine->CollapsedFully = False
			ElseIf eclOld->Collapsed Then
				ecl->Visible = False
			End If
			'			Idx = VisibleLines.IndexOf(ecl)
			'			If ecl->Visible AndAlso Idx = -1 Then
			'				If eclOld->Visible Then VisibleLines.Insert VisibleLines.IndexOf(eclOld) + 1, ecl
			'			ElseIf (Not ecl->Visible) AndAlso Idx > -1 Then
			'				VisibleLines.Remove Idx
			'			End If
		End If
	End Sub
	
	Sub EditControl.ChangeSelPos(bLeft As Boolean)
		If bLeft Then
			If FSelStartLine < FSelEndLine Then
				FSelEndLine = FSelStartLine
				FSelEndChar = FSelStartChar
			ElseIf FSelStartLine > FSelEndLine Then
				FSelStartLine = FSelEndLine
				FSelStartChar = FSelEndChar
			Else
				FSelStartChar = Min(FSelStartChar, FSelEndChar)
				FSelEndChar = FSelStartChar
			End If
		Else
			If FSelStartLine > FSelEndLine Then
				FSelEndLine = FSelStartLine
				FSelEndChar = FSelStartChar
			ElseIf FSelStartLine < FSelEndLine Then
				FSelStartLine = FSelEndLine
				FSelStartChar = FSelEndChar
			Else
				FSelStartChar = Max(FSelStartChar, FSelEndChar)
				FSelEndChar = FSelStartChar
			End If
		End If
	End Sub
	
	Sub EditControl.ChangePos(CharTo As Integer = 0)
		Var LengthEndLine = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
		FSelEndChar += CharTo
		If FSelEndChar < 0 Then
			If FSelEndLine > 0 Then
				FSelEndLine = GetLineIndex(FSelEndLine, -1)
				FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
			Else
				FSelEndChar = 0
			End If
		ElseIf FSelEndChar > LengthEndLine Then
			If FSelEndLine < GetLineIndex(Content.Lines.Count - 1) Then
				FSelEndLine = GetLineIndex(FSelEndLine, +1)
				FSelEndChar = 0
			Else
				FSelEndChar = LengthEndLine
			End If
		End If
	End Sub
	
	Sub EditControl.GetSelection(ByRef iSelStartLine As Integer, ByRef iSelEndLine As Integer, ByRef iSelStartChar As Integer, ByRef iSelEndChar As Integer, iCurrProcedure As Boolean = False)
		If FSelStartLine < 0 OrElse Content.Lines.Count<1 OrElse FSelStartLine>Content.Lines.Count - 1 Then Exit Sub
		If iCurrProcedure  Then ' For get the top line and bottom line of tne current procedure
			Dim As Integer lLineCount
			iSelStartLine = 0
			For lLineCount = FSelStartLine To 0 Step -1
				FECLine = Content.Lines.Items[lLineCount]
				If FECLine->ConstructionIndex >= C_Sub Then
					If FECLine->ConstructionPart = 0 Then
						iSelStartLine = lLineCount
						Exit For
					End If
				End If
			Next
			
			iSelEndLine = Content.Lines.Count - 1
			For lLineCount = FSelStartLine To Content.Lines.Count - 1
				FECLine = Content.Lines.Items[lLineCount]
				If FECLine->ConstructionIndex >= C_Sub Then
					If FECLine->ConstructionPart = 2 Then
						iSelEndLine = lLineCount
						Exit For
					End If
				End If
			Next
			iSelStartChar=1
			iSelEndChar=1
		Else
			If FSelStartLine < FSelEndLine Then
				iSelStartChar = FSelStartChar
				iSelEndChar = FSelEndChar
				iSelStartLine = FSelStartLine
				iSelEndLine = FSelEndLine
			ElseIf FSelStartLine > FSelEndLine Then
				iSelStartChar = FSelEndChar
				iSelEndChar = FSelStartChar
				iSelStartLine = FSelEndLine
				iSelEndLine = FSelStartLine
			Else
				iSelStartChar = Min(FSelStartChar, FSelEndChar)
				iSelEndChar = Max(FSelStartChar, FSelEndChar)
				iSelStartLine = FSelStartLine
				iSelEndLine = FSelEndLine
			End If
		End If
	End Sub
	
	Function EditControl.GetOldCharIndex() As Integer
		If FSelEndLine >= 0 AndAlso FSelEndLine <= Content.Lines.Count - 1 Then
			Return Len(GetTabbedText(.Left(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text, FSelEndChar)))
		Else
			Return FSelEndChar
		End If
	End Function
	
	Function EditControl.GetCharIndexFromOld() As Integer
		If FSelEndLine >= 0 AndAlso FSelEndLine <= Content.Lines.Count - 1 Then
			WLet(FLine, *Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
			Dim As Integer p, i
			For i = 1 To Len(*FLine)
				If Mid(*FLine, i, 1) = !"\t" Then
					p += TabWidth
				Else
					p += 1
				End If
				If p > OldCharIndex Then Return i - 1
			Next
			Return i - 1
		Else
			Return OldCharIndex
		End If
	End Function
	
	Sub EditControl.SetSelection(iSelStartLine As Integer, iSelEndLine As Integer, iSelStartChar As Integer, iSelEndChar As Integer, WithoutShow As Boolean = False)
		FSelStartChar = Max(0, iSelStartChar)
		FSelEndChar = Max(0, iSelEndChar)
		FSelStartLine = Min(Content.Lines.Count - 1, Max(0, iSelStartLine))
		FSelEndLine = Min(Content.Lines.Count - 1, Max(0, iSelEndLine))
		If Not WithoutShow Then
			#ifdef __USE_GTK__
				If Handle Then
			#else
				If Handle Then
			#endif
				ScrollToCaret
			End If
		End If
		OldnCaretPosX = nCaretPosX
		OldCharIndex = GetOldCharIndex
	End Sub
	
	Sub EditControl.Changing(ByRef Comment As WString = "")
		If OnTextChanging Then OnTextChanging(*Designer, This)
		ChangingStarted = True
		FOldSelStartLine = FSelStartLine
		FOldSelEndLine = FSelEndLine
		FOldSelStartChar = FSelStartChar
		FOldSelEndChar = FSelEndChar
		Dim As EditControlHistory Ptr item
		If Comment = "" Then
			If bOldCommented Then
				_ClearHistory curHistory + 1
				item = _New( EditControlHistory)
				item->OldSelStartLine = FSelStartLine
				item->OldSelEndLine = FSelEndLine
				item->OldSelStartChar = FSelStartChar
				item->OldSelEndChar = FSelEndChar
				FHistory.Add item
				If HistoryLimit > -1 AndAlso FHistory.Count > HistoryLimit Then
					_Delete( Cast(EditControlHistory Ptr, FHistory.Items[0]))
					FHistory.Remove 0
				End If
				curHistory = FHistory.Count - 1
			End If
		ElseIf CInt(Not bOldCommented) AndAlso CInt(FHistory.Count > 0) Then
			item = FHistory.Items[FHistory.Count - 1]
			_FillHistory item, "Matn kiritildi"
			item->SelStartLine = FSelStartLine
			item->SelEndLine = FSelEndLine
			item->SelStartChar = FSelStartChar
			item->SelEndChar = FSelEndChar
		End If
		bOldCommented = Comment <> ""
		OldLinesCount = LinesCount
	End Sub
	
	Sub EditControl.Changed(ByRef Comment As WString = "")
		OldnCaretPosX = nCaretPosX
		OldCharIndex = GetOldCharIndex
		If WithHistory Then
			If Comment <> "" Then
				Var item = _New( EditControlHistory)
				If item = 0 Then Return
				_FillHistory item, Comment
				item->OldSelStartLine = FOldSelStartLine
				item->OldSelEndLine = FOldSelEndLine
				item->OldSelStartChar = FOldSelStartChar
				item->OldSelEndChar = FOldSelEndChar
				item->SelStartLine = FSelStartLine
				item->SelEndLine = FSelEndLine
				item->SelStartChar = FSelStartChar
				item->SelEndChar = FSelEndChar
				_ClearHistory curHistory + 1
				FHistory.Add item
				If HistoryLimit > -1 AndAlso FHistory.Count > HistoryLimit Then
					_Delete( Cast(EditControlHistory Ptr, FHistory.Items[0]))
					FHistory.Remove 0
				End If
				curHistory = FHistory.Count - 1
			End If
		End If
		If OnChange Then OnChange(*Designer, This)
		Modified = True
		If OldLinesCount <> LinesCount Then
			If OnLineChange Then OnLineChange(*Designer, This, FSelEndLine, IIf(Abs(LinesCount - OldLinesCount) = 1, OldLine, -1))
		End If
		#ifdef __USE_GTK__
			If widget AndAlso cr Then
		#else
			If Handle Then
		#endif
			ScrollToCaret
		End If
		ChangingStarted = False
	End Sub
	
	Sub EditControl.ChangeText(ByRef Value As WString, CharTo As Integer = 0, ByRef Comment As WString = "", SelStartLine As Integer = -1, SelStartChar As Integer = -1, WithoutShow As Boolean = False)
		If Not WithoutShow Then
			Changing Comment
		ElseIf OnTextChanging Then
			OnTextChanging(*Designer, This)
		End If
		ChangePos CharTo
		Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		'If iSelStartLine <> iSelEndLine Or iSelStartChar <> iSelEndChar Then AddHistory
		If Carets.Count > 0 Then
			Dim As TypeElement Ptr teCurrent, te
			Dim bFind As Boolean
			Dim As Integer LineCountDelta = InStrCount(Value, !"\r" ) - (iSelEndLine - iSelStartLine)
			Dim As Integer LenValue = Len(Value)
			Dim As Integer OldStartChar, OldStartLine, OldEndChar, OldEndLine, Pos1
			Dim As Integer OldFSelStartChar, OldFSelStartLine, OldFSelEndChar = FSelEndChar, OldFSelEndLine = FSelEndLine
			For i As Integer = 0 To Carets.Count - 1
				teCurrent = Carets.Object(i)
				If teCurrent = 0 Then Continue For
				'If iSelStartLine < teCurrent->StartLine OrElse iSelStartLine > teCurrent->EndLine OrElse _
				'	iSelEndLine < teCurrent->StartLine OrElse iSelEndLine > teCurrent->EndLine OrElse _
				'	iSelStartChar > teCurrent->EndChar OrElse iSelEndChar < teCurrent->StartChar OrElse _
				'	iSelEndChar > teCurrent->EndChar Then Continue For
				If iSelStartLine >= teCurrent->StartLine AndAlso iSelStartLine <= teCurrent->EndLine AndAlso iSelEndLine >= teCurrent->StartLine AndAlso iSelEndLine <= teCurrent->EndLine AndAlso _
					IIf(CharTo < 0, iSelStartChar > teCurrent->StartChar, iSelStartChar >= teCurrent->StartChar) AndAlso iSelStartChar <= teCurrent->EndChar AndAlso iSelEndChar >= teCurrent->StartChar AndAlso iSelEndChar <= teCurrent->EndChar Then
					'If CharTo < 0 Then
					'	If iSelStartChar <= teCurrent->StartChar Then Continue For
					'Else
					'	If iSelStartChar < teCurrent->StartChar Then Continue For
					'End If
					
					OldStartChar = teCurrent->StartChar
					OldStartLine = teCurrent->StartLine
					OldEndChar = teCurrent->EndChar
					OldEndLine = teCurrent->EndLine
					
					teCurrent->EndLine += LineCountDelta
					If LineCountDelta = 0 Then
						teCurrent->EndChar += LenValue - (iSelEndChar - iSelStartChar)
					Else
						Pos1 = InStrRev(Value, !"\r")
						teCurrent->EndChar = LenValue - Pos1 + teCurrent->EndChar - iSelEndChar
					End If
					bFind = True
					For j As Integer = 0 To Carets.Count - 1
						te = Carets.Object(j)
						If te= 0 Then Continue For
						If te->StartLine > OldStartLine OrElse (te->StartLine = OldStartLine AndAlso te->StartChar > OldStartChar) Then
							If te->Name = teCurrent->Name Then
								OldFSelStartChar = FSelStartChar
								OldFSelStartLine = FSelStartLine
								OldFSelEndChar = FSelEndChar
								OldFSelEndLine = FSelEndLine
								FSelStartChar += te->StartChar - OldStartChar
								FSelStartLine += te->StartLine - OldStartLine
								FSelEndChar += te->EndChar - OldEndChar
								FSelEndLine += te->EndLine - OldEndLine
								ChangeText Value, , , , , True
								FSelStartChar = OldFSelStartChar
								FSelStartLine = OldFSelStartLine
								FSelEndChar = OldFSelEndChar
								FSelEndLine = OldFSelEndLine
							End If
							If te->StartLine = OldStartLine AndAlso te->StartChar > OldStartChar Then
								te->StartChar += teCurrent->EndChar - OldEndChar
								te->StartLine += LineCountDelta
								If te->EndLine = OldStartLine Then te->EndChar += teCurrent->EndChar - OldEndChar
								te->EndLine += LineCountDelta
							ElseIf te->StartLine > OldStartLine Then
								te->StartLine += LineCountDelta
								te->EndLine += LineCountDelta
							End If
						End If
					Next
				End If
			Next
			If Not bFind Then ClearCarets
		End If
		Dim As EditControlLine Ptr ecStartLine = Content.Lines.Item(iSelStartLine)
		Dim As EditControlLine Ptr ecEndLine = Content.Lines.Item(iSelEndLine)
		Dim As EditControlLine Ptr ecOldLine, ecRemovingLine
		If ecStartLine = 0 OrElse ecEndLine = 0 Then Return
		'If ecStartLine->Text = 0  OrElse ecEndLine->Text Then Return
		FECLine = ecStartLine
		WLetEx(FLine, Mid(*ecEndLine->Text, iSelEndChar + 1))
		WLetEx(FECLine->Text, Mid(*ecStartLine->Text, 1, iSelStartChar))
		Var iC = 0, OldiC = ecEndLine->CommentIndex, OldPreviC = 0, PreviC = 0, InAsm = False, OldInAsm = ecEndLine->InAsm, Pos1 = 0, p = 1, LineIdx = 0, LineLen  = 0
		If iSelStartLine > 0 Then ecOldLine = Content.Lines.Item(iSelStartLine - 1): PreviC = ecOldLine->CommentIndex: OldPreviC = PreviC: InAsm = ecOldLine->InAsm
		For i As Integer = iSelEndLine To iSelStartLine + 1 Step -1
			ecRemovingLine = Content.Lines.Items[i]
			If OnLineRemoving Then OnLineRemoving(*Designer, This, i)
			Content.Lines.Remove i
			If OnLineRemoved Then OnLineRemoved(*Designer, This, i)
			_Delete(ecRemovingLine)
			OlddwClientX = 0
		Next i
		If iSelStartLine > 0 Then
			Dim As EditControlLine Ptr ecStartLineTmp = Cast(EditControlLine Ptr, Content.Lines.Item(iSelStartLine - 1))
			If ecStartLineTmp = 0 Then Return
			iC = ecStartLineTmp->CommentIndex
		End If
		Dim As Integer Capacity
		Do
			Pos1 = InStr(p, Value, Chr(13))
			LineIdx += 1
			If Pos1 = 0 Then
				LineLen = Len(Value) - p + 1
			Else
				LineLen = Pos1 - p
			End If
			FECLine->InAsm = InAsm
			If LineIdx = 1 Then
				WAdd(FECLine->Text, Mid(Value, p, LineLen), , Capacity)
				FECLine->Ends.Clear
				FECLine->EndsCompleted = False
				ChangeCollapsibility iSelStartLine
			Else
				If OnLineAdding Then OnLineAdding(*Designer, This, iSelStartLine + LineIdx - 1)
				FECLine = _New( EditControlLine)
				If FECLine = 0 Then Return
				WLet(FECLine->Text, Mid(Value, p, LineLen))
				If FECLine->Text = 0 Then Return
				OlddwClientX = 0
				'ecItem->CharIndex = p - 1
				'ecItem->LineIndex = LineIdx - 1
			End If
			'item->Length = Len(*item->Text)
			iC = FindCommentIndex(*FECLine->Text, PreviC)
			FECLine->CommentIndex = iC
			FECLine->InAsm = InAsm
			If LineIdx > 1 Then
				Content.Lines.Insert iSelStartLine + LineIdx - 1, FECLine
				If OnLineAdded Then OnLineAdded(*Designer, This, iSelStartLine + LineIdx - 1)
				ChangeCollapsibility iSelStartLine + LineIdx - 1
			End If
			If FECLine->ConstructionIndex = C_Asm Then
				InAsm = FECLine->ConstructionPart = 0
			End If
			FECLine->InAsm = InAsm
			If Pos1 < 1 Then Exit Do
			p = Pos1 + 1  ' 如果是 Windows 的 \r\n 换行，此处可能需要改为 Pos1 + 2
			PreviC = iC
		Loop
		FSelStartLine = iSelStartLine + LineIdx - 1
		FSelStartChar = Len(*FECLine->Text)
		WLet(Cast(EditControlLine Ptr, Content.Lines.Item(FSelStartLine))->Text, *FECLine->Text & *FLine)
		iC = FindCommentIndex(*FECLine->Text, PreviC)
		FECLine->CommentIndex = iC
		ChangeCollapsibility FSelStartLine
		'item->Length = Len(*item->Text)
		'p = item->CharIndex + item->Length + 1
		If OldiC <> iC Then
			iC = OldPreviC
			For i As Integer = iSelStartLine To Content.Lines.Count - 1 ' + 1
				FECLine = Cast(EditControlLine Ptr, Content.Lines.Item(i))
				If FECLine = 0 Then Continue For
				'Item->CharIndex = p - 1
				'Item->LineIndex = i
				iC = FindCommentIndex(*FECLine->Text, iC)
				FECLine->CommentIndex = iC
				'p = p + ecItem->Length
			Next i
		End If
		If OldInAsm <> InAsm Then
			For i As Integer = iSelStartLine To Content.Lines.Count - 1
				FECLine = Cast(EditControlLine Ptr, Content.Lines.Item(i))
				If FECLine = 0 Then Continue For
				If FECLine->ConstructionIndex = C_Asm Then
					InAsm = FECLine->ConstructionPart = 0
				End If
				FECLine->InAsm = InAsm
			Next i
		End If
		If SelStartLine <> -1 Then FSelStartLine = SelStartLine
		If SelStartChar <> -1 Then FSelStartChar = SelStartChar
		FSelEndLine = FSelStartLine
		FSelEndChar = FSelStartChar
		If Not WithoutShow Then Changed Comment
	End Sub
	
	Sub EditControl.SelectAll
		FSelStartLine = 0
		FSelStartChar = 0
		FSelEndLine = Content.Lines.Count - 1
		FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
		ShowCaretPos True
	End Sub
	
	Sub EditControl.CutCurrentLineToClipboard
		If FSelEndLine = Content.Lines.Count - 1 AndAlso Lines(FSelEndLine) = "" Then Exit Sub
		CopyCurrentLineToClipboard
		Changing "Current line was cut"
		If FSelEndLine = Content.Lines.Count - 1 Then ReplaceLine FSelEndLine, "" Else DeleteLine
		ModifiedLine = True
		Changed "Current line was cut"
	End Sub
	
	Sub EditControl.CutToClipboard
		CopyToClipboard
		ChangeText "", 0, "Belgilangan matn qirqib olindi"
	End Sub
	
	Sub EditControl.CopyCurrentLineToClipboard
		Clipboard.SetAsText Lines(FSelEndLine) & Chr(13, 10)
	End Sub
	
	Sub EditControl.CopyToClipboard
		Clipboard.SetAsText SelText
	End Sub
	
	Sub EditControl.PasteFromClipboard
		Dim Value As WString Ptr
		WLet(Value, Clipboard.GetAsText)
		If Value Then
			WLetEx(Value, Replace(Replace(*Value, Chr(13, 10), Chr(13)), Chr(10), Chr(13)))
			'WLetEx(Value, Replace(*Value, Chr(10), Chr(13)))
			ChangeText *Value, 0, "Paste From Clipboard"
			WDeAllocate(Value)
		End If
	End Sub
	
	Sub EditControl.ClearUndo
		#ifndef __FB_JS__ 'WebAssembly has no computed gotos (fb_ErrorSetHandler)
			On Error Goto ErrL
		#endif
		For i As Integer = curHistory To 0 Step -1
			If FHistory.Count > curHistory Then
				_Delete( Cast(EditControlHistory Ptr, FHistory.Items[i]))
			End If
			FHistory.Remove i
		Next i
		FHistory.Clear
		curHistory = 0
		'Changed "Matn almashtirildi"
		If Content.Lines.Count = 0 Then
			FECLine = _New( EditControlLine)
			If FECLine = 0 Then Return
			OlddwClientX = 0
			WLet(FECLine->Text, "")
			Content.Lines.Add(FECLine)
		End If
		ChangeText "", 0, "Matn almashtirildi"
		Exit Sub
		ErrL:
		MsgBox ErrDescription(Err) & " (" & Err & ") " & _
		"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
		"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
		"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
	End Sub
	
	Property EditControl.Text ByRef As WString
		WLet(FText, "")
		Dim As Integer Capacity
		For i As Integer = 0 To Content.Lines.Count - 1
			If i <> Content.Lines.Count - 1 Then
				WAdd(FText, Lines(i) + Chr(13) + Chr(10), , Capacity)
			Else
				Capacity = 0
				WAdd(FText, Lines(i), , Capacity)
			End If
		Next i
		If FText = 0 Then Return "" Else Return *FText
	End Property
	
	Property EditControl.Text(ByRef Value As WString)
		WLet(FText, "")
		For i As Integer = Content.Lines.Count - 1 To 0 Step -1
			_Delete( Cast(EditControlLine Ptr, Content.Lines.Items[i]))
			Content.Lines.Remove i
		Next i
		Dim As Integer j, LenValue = Len(Value) - 1, Capacity
		For i As Integer = 0 To LenValue
			If i = LenValue Then Capacity = 0
			WAdd(FText, WChr(Value[i]), , Capacity)
			If Value[i] = 10 Or Value[i] = 0 Then
				InsertLine(j, Trim(Mid(*FText, 1, Len(*FText) - 1), Any WChr(13)))
				j = j + 1
				WLet(FText, "")
				Capacity = 0
			End If
		Next i
	End Property
	
	Property EditControl.HintDropDown ByRef As WString
		If FHintDropDown = 0 Then Return "" Else Return *FHintDropDown
	End Property
	
	Property EditControl.HintDropDown(ByRef Value As WString)
		WLet(FHintDropDown, Value)
	End Property
	
	Property EditControl.HintMouseHover ByRef As WString
		If FHintMouseHover = 0 Then Return "" Else Return *FHintMouseHover
	End Property
	
	Property EditControl.HintMouseHover(ByRef Value As WString)
		WLet(FHintMouseHover, Value)
	End Property
	
	Property EditControl.HintWord ByRef As WString
		If FHintWord = 0 Then Return "" Else Return *FHintWord
	End Property
	
	Property EditControl.HintWord(ByRef Value As WString)
		WLet(FHintWord, Value)
	End Property
	
	Property EditControl.SelText ByRef As WString
		Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar, Capacity
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		WLet(FLine, "")
		For i As Integer = iSelStartLine To iSelEndLine
			If i = iSelStartLine And i = iSelEndLine Then
				WLet(FLine, Mid(Lines(i), iSelStartChar + 1, iSelEndChar - iSelStartChar))
				Capacity = 0
			ElseIf i = iSelStartLine Then
				WLet(FLine, Mid(Lines(i), iSelStartChar + 1))
				Capacity = 0
			ElseIf i = iSelEndLine Then
				Capacity = 0
				WAdd(FLine, Chr(13, 10) & Mid(Lines(i), 1, iSelEndChar), , Capacity)
			Else
				WAdd(FLine, Chr(13, 10) & Lines(i), , Capacity)
			End If
		Next i
		If FLine Then Return *FLine Else Return ""
	End Property
	
	Property EditControl.SelText(ByRef Value As WString)
		ChangeText Value, 0, "Matn qo`shildi"
	End Property
	
	Function EditControl.SelTextLength As Integer
		Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar,  iSelLen
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		For i As Integer = iSelStartLine To iSelEndLine
			If i = iSelStartLine And i = iSelEndLine Then
				iSelLen = iSelEndChar - iSelStartChar
			ElseIf i = iSelStartLine Then
				iSelLen = iSelStartChar + 1
			ElseIf i = iSelEndLine Then
				iSelLen += iSelEndChar
			Else
				iSelLen += Len(Lines(i))
			End If
		Next i
		Return iSelLen
	End Function
	
	Sub EditControl.CalculateLeftMargin
		LeftMargin = Len(Str(LinesCount)) * dwCharX + dwCharY + 30 '5 * dwCharX
	End Sub
	
	Sub EditControl.LoadFromFile(ByRef FileName As WString, ByRef FileEncoding As FileEncodings, ByRef NewLineType As NewLineTypes, WithoutScroll As Boolean = False)
		Dim As WString Ptr pBuff
		Dim As String Buff, EncodingStr, NewLineStr, InContinueStr, InContinueStrOld, InContinueStrTmp
		Dim As WString Ptr BuffRead
		Dim As Integer Result = -1, Fn, FileSize
		Dim As FileEncodings OldFileEncoding
		Dim As Integer iC = 0, OldiC = 0, i = 0, OldConsIndex, OldConsPart, OldConsNextCount
		Dim As Boolean InAsm = False, FileLoaded
		'check the Newlinetype again for missing Cr in AsicII file
		Fn = FreeFile_
		If Not FileExists(FileName) Then
			MsgBox ML("File not found") & ": " & FileName
			Exit Sub
		End If
		ModifiedLine = False
		#ifdef __USE_WINAPI__
			Buff = FileName
			If True OrElse Buff <> FileName Then
				FileLoaded = True
				Dim As .HANDLE hFile
				Dim As DWORD dwBytesToRead, dwBytesRead
				Dim As String sFileContents
				Dim As WString Ptr wsFileContents
				Dim As Integer BOMSymbolsCount
				'The file is read only: other programs can have it open (lldb maps the source files of the stops)
				hFile = CreateFile(@FileName, GENERIC_READ, FILE_SHARE_READ Or FILE_SHARE_WRITE Or FILE_SHARE_DELETE, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0)
				If hFile = INVALID_HANDLE_VALUE Then
					MsgBox ML("Open file failure!") &  " " & ML("in function") & " EditControl.LoadFromFile" & Chr(13, 10) & " " & FileName
				Else
					dwBytesToRead = GetFileSize(hFile, 0)
					If dwBytesToRead <> 0 Then
						sFileContents = Space(dwBytesToRead)
						ReadFile(hFile, @sFileContents[0], dwBytesToRead, @dwBytesRead, 0)
						Buff = .Left(sFileContents, 4)
						If Buff[0] = &HFF AndAlso Buff[1] = &HFE AndAlso Buff[2] = 0 AndAlso Buff[3] = 0 Then 'Little Endian
							FileEncoding = FileEncodings.Utf32BOM
							BOMSymbolsCount = 4
						ElseIf Buff[0] = 0 AndAlso Buff[1] = 0 AndAlso Buff[2] = &HFE AndAlso Buff[3] = &HFF Then 'Big Endian
							FileEncoding = FileEncodings.Utf32BOM
							BOMSymbolsCount = 4
						ElseIf Buff[0] = &HFF AndAlso Buff[1] = &HFE Then 'Little Endian
							FileEncoding = FileEncodings.Utf16BOM
							BOMSymbolsCount = 2
						ElseIf Buff[0] = &HFE AndAlso Buff[1] = &HFF Then 'Big Endian
							FileEncoding = FileEncodings.Utf16BOM
							BOMSymbolsCount = 2
						ElseIf Buff[0] = &HEF AndAlso Buff[1] = &HBB AndAlso Buff[2] = &HBF Then
							FileEncoding = FileEncodings.Utf8BOM
							BOMSymbolsCount = 3
						Else
							If (CheckUTF8NoBOM(sFileContents)) Then
								FileEncoding = FileEncodings.Utf8
								BOMSymbolsCount = 0
							Else
								FileEncoding = FileEncodings.PlainText
								BOMSymbolsCount = 0
							End If
						End If
					End If
					CloseHandle(hFile)
					For i As Integer = Content.Lines.Count - 1 To 0 Step -1
						_Delete( Cast(EditControlLine Ptr, Content.Lines.Items[i]))
						Content.Lines.Remove i
					Next i
					i = 0
					OldFileEncoding = FileEncoding
					If FileEncoding = FileEncodings.PlainText Then
						WLet(wsFileContents, sFileContents)
					ElseIf FileEncoding = FileEncodings.Utf16BOM Then
						WLet(wsFileContents, Mid(*Cast(WString Ptr, @sFileContents[0]), 2))
					ElseIf FileEncoding = FileEncodings.Utf32BOM Then
						Dim As Integer charCount = dwBytesToRead / 4 - 1
						Dim As UInteger Ptr dwordPtr = Cast(UInteger Ptr, @sFileContents[4])
						WReAllocate(wsFileContents, charCount * 2)
						Dim wi As Integer = 0
						For i As Integer = 0 To charCount - 1
							Dim codepoint As UInteger = dwordPtr[i]
							If codepoint <= &HFFFF Then
								wsFileContents[wi] = codepoint
								wi += 1
							Else
								' surrogate pair
								codepoint -= &H10000
								wsFileContents[wi]     = &HD800 + (codepoint Shr 10)
								wsFileContents[wi + 1] = &HDC00 + (codepoint And &H3FF)
								wi += 2
							End If
						Next
						wsFileContents[wi] = 0
					Else
						If BOMSymbolsCount Then
							sFileContents = Mid(sFileContents, BOMSymbolsCount + 1)
						End If
						Dim As Integer wcharCount
						wcharCount = MultiByteToWideChar(CP_UTF8, 0, StrPtr(sFileContents), dwBytesRead, 0, 0)
						WReAllocate(wsFileContents, wcharCount)
						MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, StrPtr(sFileContents), dwBytesRead, wsFileContents, wcharCount)
						wsFileContents[wcharCount] = 0
					End If
					Dim As WString Ptr FText
					Dim As EditControlLine Ptr FECLine
					WLet(FText, "")
					InContinueStrOld = " "
					Dim As Integer j = 0, jCount = Len(*wsFileContents)
					If InStr(*wsFileContents, Chr(13, 10)) Then
						NewLineType= NewLineTypes.WindowsCRLF
						NewLineStr = Chr(10)
					ElseIf InStr(*wsFileContents, Chr(10)) Then
						NewLineType= NewLineTypes.LinuxLF
						NewLineStr = Chr(10)
					ElseIf InStr(*wsFileContents, Chr(13)) Then
						NewLineType= NewLineTypes.MacOSCR
						NewLineStr = Chr(13)
					Else
						NewLineType= NewLineTypes.WindowsCRLF
						NewLineStr = Chr(10)
					End If
					Do While j <= jCount
						WAdd(FText, WChr((*wsFileContents)[j]))
						If (*wsFileContents)[j] = 13 OrElse (*wsFileContents)[j] = 10 OrElse (*wsFileContents)[j] = 0 Then
							FECLine = _New( EditControlLine)
							OlddwClientX = 0
							If FECLine = 0 Then Return
							pBuff = 0
							WLet(pBuff, Trim(Trim(Mid(*FText, 1, Len(*FText)), Any WChr(10)), Any WChr(13)))
							If pBuff = 0 Then Return
							FECLine->Text = pBuff 'Do not Deallocate the pointer. transffer the point to FECLine->Text already.
							Content.Lines.Add(FECLine)
							iC = FindCommentIndex(*pBuff, OldiC)
							FECLine->CommentIndex = iC
							If FECLine->ConstructionIndex = C_Asm Then
								InAsm = FECLine->ConstructionPart = 0
							End If
							FECLine->InAsm = InAsm
							OldiC = iC
							'InContinueStr = Trim(*pBuff, Any !"\t ")
							'InContinueStrTmp = Right(InContinueStr, 2)
							'If InContinueStrTmp = " _" Then
							'	InContinueStr = InContinueStrTmp
							'Else
							'	InContinueStrTmp = LCase(..Left(InContinueStr, 5))
							'	If InContinueStrTmp = "data " Then InContinueStr = InContinueStrTmp Else InContinueStr = ""
							'End If
							'If InContinueStr = InContinueStrOld Then
							'	FECLine->ConstructionIndex = -1 ' OldConsIndex
							'	FECLine->ConstructionPart = OldConsPart
							'	FECLine->ConstructionNextCount = OldConsNextCount
							'Else
							ChangeCollapsibility i
							'OldConsIndex = FECLine->ConstructionIndex
							'OldConsPart = FECLine->ConstructionPart
							'OldConsNextCount = FECLine->ConstructionNextCount
							'InContinueStrOld = IIf(InContinueStr = "",  Str("  "), InContinueStr)
							'End If
							i += 1
							WLet(FText, "")
							If (*wsFileContents)[j] = 13 AndAlso (*wsFileContents)[j + 1] = 10 Then j += 1
						End If
						j += 1
					Loop
					CalculateLeftMargin
					If Not WithoutScroll Then ScrollToCaret
					WDeAllocate(FText)
				End If
				WDeAllocate(wsFileContents)
			End If
		#endif
		If Not FileLoaded Then
			If Open(FileName For Binary Access Read As #Fn) = 0 Then
				FileSize = LOF(Fn) + 1
				Buff = String(4, 0)
				Get #Fn, , Buff
				If Buff[0] = &HFF AndAlso Buff[1] = &HFE AndAlso Buff[2] = 0 AndAlso Buff[3] = 0 Then 'Little Endian
					FileEncoding = FileEncodings.Utf32BOM
					EncodingStr = "utf-32"
					Buff = String(1024, 0)
					Get #Fn, 0, Buff
					'ElseIf (Buff[0] = = OxFE && Buff[1] = = 0xFF) 'Big Endian
				ElseIf Buff[0] = &HFF AndAlso Buff[1] = &HFE Then 'Little Endian
					FileEncoding = FileEncodings.Utf16BOM
					EncodingStr = "utf-16"
					Buff = String(1024, 0)
					Get #Fn, 0, Buff
				ElseIf Buff[0] = &HEF AndAlso Buff[1] = &HBB AndAlso Buff[2] = &HBF Then
					FileEncoding = FileEncodings.Utf8BOM
					EncodingStr = "utf-8"
					Buff = String(1024, 0)
					Get #Fn, , Buff
				Else
					Buff = String(FileSize, 0)
					Get #Fn, 0, Buff
					If (CheckUTF8NoBOM(Buff)) Then
						FileEncoding = FileEncodings.Utf8
						EncodingStr = "ascii"
					Else
						FileEncoding = FileEncodings.PlainText
						EncodingStr = "ascii"
					End If
				End If
				If InStr(Buff, Chr(13, 10)) Then
					NewLineType= NewLineTypes.WindowsCRLF
					NewLineStr = Chr(10)
				ElseIf InStr(Buff, Chr(10)) Then
					NewLineType= NewLineTypes.LinuxLF
					NewLineStr = Chr(10)
				ElseIf InStr(Buff, Chr(13)) Then
					NewLineType= NewLineTypes.MacOSCR
					NewLineStr = Chr(13)
				Else
					NewLineType= NewLineTypes.WindowsCRLF
					NewLineStr = Chr(10)
				End If
			Else
				MsgBox ML("Open file failure!") &  " " & ML("in function") & " EditControl.LoadFromFile" & Chr(13, 10) & " " & FileName
				CloseFile_(Fn)
				Exit Sub
			End If
			CloseFile_(Fn)
			For i As Integer = Content.Lines.Count - 1 To 0 Step -1
				_Delete( Cast(EditControlLine Ptr, Content.Lines.Items[i]))
				Content.Lines.Remove i
			Next i
			'VisibleLines.Clear
			i = 0
			InContinueStrOld = " "
			Fn = FreeFile_
			Result = Open(FileName For Input Encoding EncodingStr As #Fn)
			If Result = 0 Then
				OldFileEncoding = FileEncoding
				Dim As Integer MaxChars = LOF(Fn)
				WReAllocate(BuffRead, MaxChars)
				Do Until EOF(Fn)
					FECLine = _New(EditControlLine)
					OlddwClientX = 0
					If FECLine = 0 Then
						CloseFile_(Fn)
						Return
					End If
					pBuff = 0
					If OldFileEncoding = FileEncodings.Utf8 Then
						Line Input #Fn, Buff
						Dim As WString Ptr Temp = FromUtf8(StrPtr(Buff))
						WLet(pBuff, *Temp)
						WDeAllocate(Temp)
					Else
						LineInputWstr Fn, BuffRead, MaxChars
						WLet(pBuff, *BuffRead)
					End If
					If pBuff = 0 Then Return
					FECLine->Text = pBuff 'Do not Deallocate the pointer. transffer the point to FECLine->Text already.
					Content.Lines.Add(FECLine)
					iC = FindCommentIndex(*pBuff, OldiC)
					FECLine->CommentIndex = iC
					If FECLine->ConstructionIndex = C_Asm Then
						InAsm = FECLine->ConstructionPart = 0
					End If
					FECLine->InAsm = InAsm
					OldiC = iC
					InContinueStr = Trim(*pBuff, Any !"\t ")
					InContinueStrTmp = Right(InContinueStr, 2)
					If InContinueStrTmp = " _" Then
						InContinueStr = InContinueStrTmp
					Else
						InContinueStrTmp = LCase(..Left(InContinueStr, 5))
						If InContinueStrTmp = "data " Then InContinueStr = InContinueStrTmp Else InContinueStr = ""
					End If
					If InContinueStr = InContinueStrOld Then
						FECLine->ConstructionIndex = -1 ' OldConsIndex
						FECLine->ConstructionPart = OldConsPart
						FECLine->ConstructionNextCount = OldConsNextCount
					Else
						ChangeCollapsibility i
						OldConsIndex = FECLine->ConstructionIndex
						OldConsPart = FECLine->ConstructionPart
						OldConsNextCount = FECLine->ConstructionNextCount
						InContinueStrOld = IIf(InContinueStr = "",  Str("  "), InContinueStr)
					End If
					i += 1
				Loop
				CalculateLeftMargin
				If Not WithoutScroll Then ScrollToCaret
			End If
			WDeAllocate(BuffRead)
			CloseFile_(Fn)
		End If
		If Content.Lines.Count = 0 Then
			FECLine = _New( EditControlLine)
			If FECLine = 0 Then Return
			OlddwClientX = 0
			WLet(FECLine->Text, "")
			Content.Lines.Add(FECLine)
		End If
	End Sub
	
	Sub EditControl.SaveToFile(ByRef FileName As WString, FileEncoding As FileEncodings, NewLineType As NewLineTypes)
		Dim As Integer Fn = FreeFile_
		Dim As Integer Result
		Dim As String FileEncodingText, NewLine, FileEncodingSymbols
		Dim As Boolean FileSaved
		If FileEncoding = FileEncodings.Utf8 Then
			'#ifdef __USE_WINAPI__
			'	FileEncodingText = "utf-8"
			'	FileEncodingSymbols = Chr(&HEF, &HBB, &HBF)
			'#else
			FileEncodingText = "ascii"
			FileEncodingSymbols = ""
			'#endif
		ElseIf FileEncoding = FileEncodings.Utf8BOM Then
			FileEncodingText = "utf-8"
			FileEncodingSymbols = Chr(&HEF, &HBB, &HBF)
		ElseIf FileEncoding = FileEncodings.Utf16BOM Then
			FileEncodingText = "utf-16"
			FileEncodingSymbols = Chr(&HFF, &HFE)
		ElseIf FileEncoding = FileEncodings.Utf32BOM Then
			FileEncodingText = "utf-32"
			FileEncodingSymbols = Chr(&HFF, &HFE, 0, 0)
		Else
			FileEncodingText = "ascii"
			FileEncodingSymbols = ""
		End If
		If NewLineType = NewLineTypes.LinuxLF Then
			NewLine = Chr(10)
		ElseIf NewLineType = NewLineTypes.MacOSCR Then
			NewLine = Chr(13)
		Else
			NewLine = Chr(13, 10)
		End If
		#ifdef __USE_WINAPI__
			Dim Buff As String
			Buff = FileName
			If Buff <> FileName Then
				FileSaved = True
				Dim As .HANDLE hFile
				Dim As DWORD dwBytesToWrite, dwBytesWrite
				Dim As String sFileContents = FileEncodingSymbols
				hFile = CreateFile(@FileName, GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0)
				If hFile = INVALID_HANDLE_VALUE Then
					MsgBox ML("Save file failure!") & Chr(13, 10) & FileName
				Else
					If FileEncoding = FileEncodings.PlainText  Then
						For i As Integer = 0 To Content.Lines.Count - 1
							sFileContents &= *Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text & IIf(i = Content.Lines.Count - 1, "", WStr(NewLine))
						Next
					Else
						For i As Integer = 0 To Content.Lines.Count - 1
							sFileContents &= ToUtf8(*Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text) & IIf(i = Content.Lines.Count - 1, "", WStr(NewLine))
						Next
					End If
					dwBytesToWrite = Len(sFileContents)
					WriteFile(hFile, @sFileContents[0], dwBytesToWrite, @dwBytesWrite, NULL)
					CloseHandle(hFile)
				End If
			End If
		#endif
		If Not FileSaved Then
			If Open(FileName For Output Encoding FileEncodingText As #Fn) = 0 Then
				Var iCount = Content.Lines.Count - 1
				If FileEncoding = FileEncodings.Utf8 Then
					For i As Integer = 0 To iCount
						If i = iCount Then
							Print #Fn, ToUtf8(*Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text);
						Else
							Print #Fn, ToUtf8(*Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text) & NewLine;
						End If
					Next
				ElseIf FileEncoding = FileEncodings.PlainText  Then
					For i As Integer = 0 To iCount
						If i = iCount Then
							Print #Fn, *Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text;
						Else
							Print #Fn, *Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text & NewLine;
						End If
					Next
				Else
					For i As Integer = 0 To iCount
						If i = iCount Then
							Print #Fn, *Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text;
						Else
							Print #Fn, *Cast(EditControlLine Ptr, Content.Lines.Item(i))->Text & NewLine;
						End If
					Next
				End If
			Else
				MsgBox ML("Save file failure!") & Chr(13, 10) & FileName
			End If
			CloseFile_(Fn)
		End If
	End Sub
	
	Sub EditControl.Clear
		ChangeText "", 0, "Matn tozalandi"
	End Sub
	
	Function EditControl.LinesCount As Integer
		Return Content.Lines.Count
	End Function
	
	Sub EditControl.InsertLine(Index As Integer, ByRef sLine As WString)
		Var iC = 0, OldiC = 0, InAsm = False
		If Index > 0 AndAlso Index < Content.Lines.Count - 1 Then
			OldiC = Cast(EditControlLine Ptr, Content.Lines.Items[Index])->CommentIndex
			InAsm = Cast(EditControlLine Ptr, Content.Lines.Items[Index])->InAsm
		End If
		FECLine = _New( EditControlLine)
		If FECLine = 0 Then Return
		WLet(FECLine->Text, sLine)
		If FECLine->Text = 0 Then Return
		OlddwClientX = 0
		iC = FindCommentIndex(sLine, OldiC)
		FECLine->CommentIndex = iC
		FECLine->InAsm = InAsm
		If OnLineAdding Then OnLineAdding(*Designer, This, Index)
		Content.Lines.Insert Index, FECLine
		ChangeCollapsibility Index
		Modified = True
		ModifiedLine = True
		If FECLine->ConstructionIndex = C_Asm Then
			InAsm = FECLine->ConstructionPart = 0
		End If
		FECLine->InAsm = InAsm
		If Index <= FSelEndLine Then FSelEndLine += 1
		If Index <= FSelStartLine Then FSelStartLine += 1
		If OnLineAdded Then OnLineAdded(*Designer, This, Index)
	End Sub
	
	Sub EditControl.ReplaceLine(Index As Integer, ByRef sLine As WString)
		Var iC = 0, OldiC = 0, InAsm = False
		If Index > 0 AndAlso Index < Content.Lines.Count - 1 Then
			OldiC = Cast(EditControlLine Ptr, Content.Lines.Items[Index - 1])->CommentIndex
			InAsm = Cast(EditControlLine Ptr, Content.Lines.Items[Index - 1])->InAsm
		End If
		FECLine = Content.Lines.Items[Index]
		Dim As Integer Pos1, p = 1, c
		Do
			Pos1 = InStr(p, sLine, Chr(13))
			c = c + 1
			If Pos1 = 0 Then
				l = Len(sLine) - p + 1
			Else
				l = Pos1 - p
			End If
			FECLine->InAsm = InAsm
			If c = 1 Then
				WLet(FECLine->Text, Mid(sLine, p, l))
				FECLine->Ends.Clear
				FECLine->EndsCompleted = False
				ChangeCollapsibility Index
			Else
				FECLine = _New( EditControlLine)
				If FECLine = 0 Then Return
				WLet(FECLine->Text, Mid(sLine, p, l))
				If FECLine->Text = 0 Then Return
				OlddwClientX = 0
			End If
			iC = FindCommentIndex(*FECLine->Text, OldiC)
			FECLine->CommentIndex = iC
			FECLine->InAsm = InAsm
			If c > 1 Then
				If OnLineAdding Then OnLineAdding(*Designer, This, Index + c - 1)
				Content.Lines.Insert Index + c - 1, FECLine
				If OnLineAdded Then OnLineAdded(*Designer, This, Index + c - 1)
				ChangeCollapsibility Index + c - 1
			End If
			If FECLine->ConstructionIndex = C_Asm Then
				InAsm = FECLine->ConstructionPart = 0
			End If
			FECLine->InAsm = InAsm
			p = Pos1 + 1
			OldiC = iC
		Loop While Pos1 > 0
		Modified = True
		ModifiedLine = True
		'WLet(Cast(EditControlLine Ptr, Content.Lines.Item(FSelStartLine))->Text, *FECLine->Text & *FLine)
		'WLet(FECLine->Text, sLine)
		'FECLine->Ends.Clear
		'FECLine->EndsCompleted = False
		'iC = FindCommentIndex(sLine, OldiC)
		'FECLine->CommentIndex = iC
		'FECLine->InAsm = InAsm
		'ChangeCollapsibility Index
		'If FECLine->ConstructionIndex = C_Asm Then
		'	InAsm = FECLine->ConstructionPart = 0
		'End If
		'FECLine->InAsm = InAsm
	End Sub
	
	Sub EditControl.DuplicateLine(Index As Integer = -1)
		Changing "Duplicate line"
		Var iC = 0, OldiC = 0, InAsm = False
		Var Idx = IIf(Index = -1, FSelEndLine, Index)
		If Idx > 0 AndAlso Idx < Content.Lines.Count - 1 Then
			OldiC = Cast(EditControlLine Ptr, Content.Lines.Items[Idx])->CommentIndex
			InAsm = Cast(EditControlLine Ptr, Content.Lines.Items[Idx])->InAsm
		End If
		FECLine = _New( EditControlLine)
		If FECLine = 0 Then Return
		OlddwClientX = 0
		WLet(FECLine->Text, *Cast(EditControlLine Ptr, Content.Lines.Items[Idx])->Text)
		If FECLine->Text = 0 Then Return
		iC = FindCommentIndex(*FECLine->Text, OldiC)
		FECLine->CommentIndex = iC
		FECLine->InAsm = InAsm
		If OnLineAdding Then OnLineAdding(*Designer, This, Idx + 1)
		Content.Lines.Insert Idx + 1, FECLine
		ChangeCollapsibility Idx + 1
		If FECLine->ConstructionIndex = C_Asm Then
			InAsm = FECLine->ConstructionPart = 0
		End If
		Modified = True
		ModifiedLine = True
		FECLine->InAsm = InAsm
		If FSelStartLine = FSelEndLine Then FSelStartLine += 1
		FSelEndLine += 1
		If OnLineAdded Then OnLineAdded(*Designer, This, Idx + 1)
		Changed "Duplicate line"
	End Sub
	
	Sub EditControl.DeleteLine(Index As Integer = -1)
		Dim As Integer i = IIf(Index = -1, FSelEndLine, Index)
		If OnLineRemoving Then OnLineRemoving(*Designer, This, i)
		Dim As EditControlLine Ptr ecRemovingLine = Content.Lines.Items[i]
		Content.Lines.Remove i
		If OnLineRemoved Then OnLineRemoved(*Designer, This, i)
		_Delete(ecRemovingLine)
		If Index <= FSelEndLine Then FSelEndLine -= 1
		If Index <= FSelStartLine Then FSelStartLine -= 1
		OlddwClientX = 0
		Modified = True
		ModifiedLine = True
	End Sub
	
	Sub EditControl.UnformatCode(WithoutUpdate As Boolean = False)
		If Not WithoutUpdate Then UpdateLock
		Changing("UnFormat")
		For i As Integer = 0 To Content.Lines.Count - 1
			FECLine = Content.Lines.Items[i]
			WLetEx(FECLine->Text, LTrim(*FECLine->Text, Any !"\t "))
			FECLine->Ends.Clear
			FECLine->EndsCompleted = False
		Next i
		Changed("UnFormat")
		If Not WithoutUpdate Then
			UpdateUnLock
			ShowCaretPos True
			PaintControl True
		End If
	End Sub
	
	Sub EditControl.FormatCode(WithoutUpdate As Boolean = False)
		Dim As Integer iIndents, CurIndents, iCount, iComment, ConstructionIndex, ConstructionPart
		Dim As EditControlLine Ptr ECLine2
		Dim As WString Ptr LineParts(Any), LineQuotes(Any)
		Dim As Integer iType = -1, ch, Capacity
		If Not WithoutUpdate Then UpdateLock
		Changing("Format")
		For i As Integer = 0 To Content.Lines.Count - 1
			FECLine = Content.Lines.Items[i]
			If FECLine= 0 OrElse FECLine->Text = 0 Then Continue For
			FECLine->Ends.Clear
			FECLine->EndsCompleted = False
			If Trim(*FECLine->Text, Any !"\t ") <> "" Then WLetEx(FECLine->Text, Trim(*FECLine->Text, Any !"\t "))
			If .Left(Trim(LCase(*FECLine->Text), Any !"\t "), 3) = "if(" Then WLetEx(FECLine->Text, "If (" & Mid(*FECLine->Text, 4))
			If LCase(Trim(*FECLine->Text, Any !"\t ")) = "endif" Then WLet(FECLine->Text, "End If")
			If iComment = 0 Then
				If FECLine->Statements.Count > 1 Then
					Split(*FECLine->Text, """", LineQuotes())
					WLet(FLine, "")
					Capacity = 0
					For k As Integer = 0 To UBound(LineQuotes) Step 2
						WAdd(FLine, *LineQuotes(k), , Capacity)
						_Deallocate(LineQuotes(k))
					Next
					Erase LineQuotes
					iPos = InStr(*FLine, "'") - 1
					If iPos = -1 Then iPos = Len(*FLine)
					Split(.Left(*FLine, iPos), ":", LineParts())
					ConstructionIndex = Content.GetConstruction(*LineParts(0), ConstructionPart, 0, FECLine->InAsm)
					If ConstructionIndex > -1 AndAlso ConstructionPart > 0 Then
						iIndents = Max(0, iIndents - 1)
					End If
				Else
					If FECLine->ConstructionIndex > -1 AndAlso FECLine->ConstructionPart > 0 Then
						iIndents = Max(0, iIndents - 1)
					End If
				End If
				CurIndents = iIndents
				If FECLine->ConstructionIndex = C_P_If AndAlso FECLine->ConstructionPart > 0 Then
					iCount = 0
					For j As Integer = i - 1 To 0 Step -1
						ECLine2 = Content.Lines.Items[j]
						If ECLine2 = 0 OrElse ECLine2->Text = 0 Then Continue For
						If ECLine2->ConstructionIndex = C_P_If Then
							If ECLine2->ConstructionPart = 2 Then
								iCount += 1
							ElseIf ECLine2->ConstructionPart = 0 Then
								If iCount = 0 Then
									'CurIndents = (Len(Replace(*ECLine2->Text, !"\t", WSpace(TabWidth))) - Len(LTrim(*ECLine2->Text, Any !"\t"))) / TabWidth
									Dim As Integer leadingSpaces = 0
									For z As Integer = 0 To Len(*ECLine2->Text) - 1
										ch = (*ECLine2->Text)[z]
										If ch = 9 Then ' Tab
											leadingSpaces += TabWidth
										ElseIf ch = 32 Then ' Space
											leadingSpaces += 1
										Else
											Exit For
										End If
									Next z
									CurIndents = leadingSpaces / TabWidth
									If FECLine->ConstructionPart = 1 Then iIndents = CurIndents
									Exit For
								Else
									iCount -= 1
								End If
							End If
						End If
					Next
				ElseIf FECLine->ConstructionIndex = C_For AndAlso FECLine->ConstructionPart = 2 Then
					iPos = InStr(*FECLine->Text, "'") - 1
					If iPos = -1 Then iPos = Len(*FECLine->Text)
					iPos = InStrCount(.Left(*FECLine->Text, iPos), ",")
					iIndents -= iPos
					CurIndents = iIndents
				End If
			End If
			WLetEx(FECLine->Text, IIf(TabAsSpaces AndAlso ChoosedTabStyle = 0, WSpace(CurIndents * TabWidth), WString(CurIndents, !"\t")) & LTrim(*FECLine->Text, Any !"\t "))
			If iComment = 0 Then
				If FECLine->Statements.Count > 1 Then
					For k As Integer = 0 To UBound(LineParts)
						ConstructionIndex = Content.GetConstruction(*LineParts(k), ConstructionPart, 0, FECLine->InAsm)
						If k > 0 AndAlso ConstructionIndex > -1 AndAlso ConstructionPart > 0 Then
							iIndents = Max(0, iIndents - 1)
						End If
						If ConstructionIndex > -1 AndAlso ConstructionPart < 2 Then
							iIndents += 1
						End If
						_Deallocate(LineParts(k))
					Next k
					Erase LineParts
				Else
					If FECLine->ConstructionIndex > -1 AndAlso FECLine->ConstructionPart < 2 Then
						iIndents += 1
					End If
				End If
			End If
			CurIndents = iIndents
			iComment = FECLine->CommentIndex
		Next i
		Changed("Format")
		If Not WithoutUpdate Then
			UpdateUnLock
			ShowCaretPos True
			PaintControl True
		End If
	End Sub
	
	Function EditControl.CountOfVisibleLines() As Integer
		Dim As Integer cCount
		For i As Integer = 0 To Content.Lines.Count - 1
			If Cast(EditControlLine Ptr, Content.Lines.Item(i))->Visible Then cCount += 1
		Next
		Return cCount
	End Function
	
	Function EditControl.VisibleLinesCount(CodePane As Integer = -1) As Integer
		'Only the whole lines (\): with / the half line at the bottom was counted, the line of the caret
		'(the current line of the debugger) was shown there, under the horizontal scroll bar
		If dwCharY <= 0 Then Return 1
		Dim As Integer iScrollBarHeight = 17
		#ifdef __USE_GTK__
			If horizontalScrollBarHeight > 0 Then iScrollBarHeight = horizontalScrollBarHeight
		#endif
		If bDividedY Then
			If IIf(CodePane = -1, ActiveCodePane, CodePane) = 1 Then
				Return (dwClientY - iDividedY - 7 - iScrollBarHeight) \ dwCharY
			Else
				Return (iDividedY) \ dwCharY
			End If
		Else
			Return (dwClientY - iScrollBarHeight) \ dwCharY
		End If
	End Function
	
	Function EditControl.CharIndexFromPoint(X As Integer, Y As Integer, CodePane As Integer = -1) As Integer
		WLet(FLine, *Cast(EditControlLine Ptr, Content.Lines.Item(LineIndexFromPoint(X, Y, CodePane)))->Text)
		Var CurCodePane = IIf(CodePane = -1, ActiveCodePane, CodePane)
		Dim As Integer nCaretPosX = X - LeftMargin + IIf(CurCodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX - IIf(bDividedX AndAlso CurCodePane = 1, iDividedX + 7, 0)
		Dim As Integer w = TextWidth(GetTabbedText(*FLine))
		Dim As Integer Idx = Len(*FLine)
		If w - 2 > nCaretPosX Then
			Idx = 0
			For i As Integer = 0 To Len(*FLine)
				w = TextWidth(GetTabbedText(Mid(*FLine, 1, i)))
				If w - 2 > nCaretPosX Then Exit For
				Idx = i
			Next i
		End If
		Return Idx
	End Function
	
	Function EditControl.LineIndexFromPoint(X As Integer, Y As Integer, CodePane As Integer = -1) As Integer
		If bDividedY Then
			If IIf(CodePane = -1, ActiveCodePane, CodePane) = 1 Then
				Return GetLineIndex(0, Max(0, Min(Fix((Y - iDividedY - 7) / dwCharY) + VScrollPosBottom, LinesCount - 1)))
			Else
				Return GetLineIndex(0, Max(0, Min(Fix(Y / dwCharY) + VScrollPosTop, LinesCount - 1)))
			End If
		Else
			Return GetLineIndex(0, Max(0, Min(Fix(Y / dwCharY) + IIf(bDividedX AndAlso IIf(CodePane = -1, ActiveCodePane, CodePane) = 0, VScrollPosTop, VScrollPosBottom), LinesCount - 1)))
		End If
	End Function
	
	Function EditControl.Lines(Index As Integer) ByRef As WString
		If Index >= 0 And Index < Content.Lines.Count Then Return *Cast(EditControlLine Ptr, Content.Lines.Item(Index))->Text Else Return ""
	End Function
	
	Function EditControl.LineLength(Index As Integer) As Integer
		If Index >= 0 And Index < Content.Lines.Count Then Return Len(*Cast(EditControlLine Ptr, Content.Lines.Item(Index))->Text) Else Return 0
	End Function
	
	Function EditControl.GetCaretPosY(LineIndex As Integer) As Integer
		Static As Integer i, j
		j = 0
		For i = 1 To Min(Content.Lines.Count - 1, LineIndex)
			If Cast(EditControlLine Ptr, Content.Lines.Items[i])->Visible Then j = j + 1
		Next
		Return j
	End Function
	
	Sub EditControl.ShowLine(LineIndex As Integer)
		Do
			ChangeCollapseState GetLineIndex(LineIndex, 0), False
		Loop While Not Cast(EditControlLine Ptr, Content.Lines.Items[LineIndex])->Visible
	End Sub
	
	Function IsArg2(ByRef sLine As WString) As Boolean
		If sLine = "" Then Return False
		For i As Integer = 1 To Len(sLine)
			If Not IsArg(Asc(Mid(sLine, i, 1))) Then Return False
		Next
		Return True
	End Function
	
	Function GetNextCharIndex(ByRef sLine As WString, iEndChar As Integer, WithDot As Boolean = False) As Integer
		Dim i As Integer
		Dim s As String
		For i = iEndChar + 1 To Len(sLine)
			s = Mid(sLine, i, 1)
			If Not CInt(CInt(IsArg(Asc(s))) OrElse CInt(CInt(i = iEndChar + 1) AndAlso CInt(s = "#" OrElse s = "$")) OrElse CInt(WithDot AndAlso s = ".")) Then
				Return i - 1
			End If
		Next
		Return i - 1
	End Function
	
	Function EditControl.GetWordAt(LineIndex As Integer, CharIndex As Integer, WithDot As Boolean = False, WithQuestion As Boolean = False, ByRef StartChar As Integer = 0, ByRef EndChar As Integer = 0) As String
		If LineIndex < 0 OrElse Content.Lines.Item(LineIndex) = 0 Then Return ""
		Dim As Integer i
		Dim As String s, sWord
		Dim As WString Ptr sLine = Cast(EditControlLine Ptr, Content.Lines.Item(LineIndex))->Text
		If sLine = 0 OrElse Trim(*sLine, Any !"\t ") = "" Then Return ""
		StartChar = CharIndex
		For i = CharIndex To 1 Step -1
			s = Mid(*sLine, i, 1)
			If CInt(CInt(IsArg(Asc(s))) OrElse CInt(CInt(s = "#" OrElse s = "$"))) OrElse IIf(WithDot, s = ".", 0) OrElse IIf(WithQuestion, s = "?", 0) Then sWord = s & sWord: StartChar = i - 1 Else Exit For
		Next
		For i = CharIndex + 1 To Len(*sLine)
			s = Mid(*sLine, i, 1)
			If CInt(CInt(IsArg(Asc(s))) OrElse CInt(CInt(s = "#" OrElse s = "$"))) OrElse IIf(WithDot, s = ".", 0) OrElse IIf(WithQuestion, s = "?", 0) Then sWord = sWord & s Else Exit For
		Next
		EndChar = StartChar + Len(sWord)
		Return sWord
	End Function
	
	Function EditControl.GetWordAtCursor(WithDot As Boolean = False, WithQuestion As Boolean = False, ByRef StartChar As Integer = 0, ByRef EndChar As Integer = 0) As String
		Return GetWordAt(FSelEndLine, FSelEndChar, WithDot, WithQuestion, StartChar, EndChar)
	End Function
	
	Function EditControl.GetWordAtPoint(X As Integer, Y As Integer, WithDot As Boolean = False, WithQuestion As Boolean = False, ByRef StartChar As Integer = 0, ByRef EndChar As Integer = 0) As String
		If X <= LeftMargin OrElse Content.Lines.Count < 1 Then Return ""
		Dim As Integer LineIndex
		If Y <= iDividedY AndAlso bDividedY Then
			LineIndex = Fix(Y / dwCharY) + VScrollPosTop
		Else
			LineIndex = Fix((Y - IIf(bDividedY, iDividedY + 7, 0)) / dwCharY) + VScrollPosBottom
		End If
		Var j = -1, k = -1
		For i As Integer = 0 To Content.Lines.Count - 1
			If Cast(EditControlLine Ptr, Content.Lines.Items[i])->Visible Then
				j = j + 1
				If j = LineIndex Then k = i: Exit For
			End If
		Next
		If k = -1 OrElse Content.Lines.Item(k) = 0 Then Return ""
		WLet(FLine, *Cast(EditControlLine Ptr, Content.Lines.Item(k))->Text)
		Dim As Integer nCaretPosX = X - LeftMargin + IIf(X <= iDividedX AndAlso bDividedX, HScrollPosLeft, HScrollPosRight - IIf(bDividedX, iDividedX + 7, 0)) * dwCharX
		Dim As Integer w = TextWidth(GetTabbedText(*FLine))
		Dim As Integer Idx = Len(*FLine)
		If w - 2 <= nCaretPosX Then Return ""
		Idx = 0
		For i As Integer = 0 To Len(*FLine)
			w = TextWidth(GetTabbedText(Mid(*FLine, 1, i)))
			If w - 2 > nCaretPosX Then Exit For
			Idx = i
		Next i
		Return GetWordAt(k, Idx, WithDot, WithQuestion, StartChar, EndChar)
	End Function
	
	Function EditControl.GetTabbedLength(ByRef SourceText As WString) As Integer
		lText = Len(SourceText)
		iPos = 0
		ii = 1
		Do While ii <= lText
			sChar = Mid(SourceText, ii, 1)
			If sChar = !"\t" Then
				iPP = TabWidth - (iPos + TabWidth) Mod TabWidth
				iPos += iPP
			Else
				iPos += 1
			End If
			ii += 1
		Loop
		Return iPos
	End Function
	
	Function EditControl.GetTabbedText(ByRef SourceText As WString, ByRef PosText As Integer = 0, ForPrint As Boolean = False) ByRef As WString
		lText = Len(SourceText)
		WReAllocate(FLineTab, lText * TabWidth + 1)
		*FLineTab = ""
		iPos = PosText
		ii = 1
		Do While ii <= lText
			sChar = Mid(SourceText, ii, 1)
			If sChar = !"\t" Then
				iPP = TabWidth - ((iPos + TabWidth) Mod TabWidth)
				If ForPrint Then
					*FLineTab &= String(iPP - 1, 1) & Chr(2)
				Else
					*FLineTab &= Space(iPP)
				End If
				iPos += iPP
			Else
				*FLineTab &= sChar
				iPos += 1
			End If
			ii += 1
		Loop
		PosText = iPos
		Return *FLineTab
	End Function
	
	Sub EditControl.ShowCaretPos(Scroll As Boolean = False)
		If FSelStartLine < 0 OrElse  FSelStartLine >= Content.Lines.Count Then Return
		If FSelEndLine < 0 OrElse  FSelEndLine >= Content.Lines.Count Then Return
		nCaretPosY = GetCaretPosY(FSelEndLine)
		FCurLineCharIdx = FSelEndChar
		nCaretPosX = TextWidth(GetTabbedText(.Left(Lines(FSelEndLine), FCurLineCharIdx)))
		Dim As EditControlLine Ptr pEndLine = Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])
		Dim As EditControlLine Ptr pStartLine = Cast(EditControlLine Ptr, Content.Lines.Items[FSelStartLine])
		If DropDownShowed AndAlso CBool(FSelEndChar < DropDownChar OrElse CBool(FSelEndChar > GetNextCharIndex(*pEndLine->Text, DropDownChar) AndAlso Not FileDropDown)) Then
			CloseDropDown()
		End If
		If ToolTipShowed AndAlso CBool(FSelEndChar < ToolTipChar OrElse CBool(Mid(*pEndLine->Text, FSelEndChar + 1, 1) = ":") OrElse CInt(GetWordAt(FSelEndLine, ToolTipChar) <> HintWord AndAlso Mid(Lines(FSelEndLine), ToolTipChar + 1, 1) <> "?")) Then
			CloseToolTip()
		End If
		If OldLine <> FSelEndLine OrElse OldChar <> FSelEndChar Then
			If This.OnSelChange Then This.OnSelChange(*Designer, This, FSelEndLine, FSelEndChar)
		End If
		If OldLine <> FSelEndLine Then
			If ToolTipShowed Then CloseToolTip()
			If DropDownToolTipShowed Then CloseDropDownToolTip
			If MouseHoverToolTipShowed Then CloseMouseHoverToolTip
			If Not bOldCommented Then Changing "Matn kiritildi"
			If This.OnLineChange Then This.OnLineChange(*Designer, This, FSelEndLine, OldLine)
		End If
		If Not pStartLine->Visible Then ShowLine FSelStartLine
		If Not pEndLine->Visible Then ShowLine FSelEndLine
		SetScrollsInfo
		Dim As Integer Ptr pHScrollPos
		If bDividedX AndAlso ActiveCodePane = 0 Then
			pHScrollPos = @HScrollPosLeft
		Else
			pHScrollPos = @HScrollPosRight
		End If
		Dim As Integer Ptr pVScrollPos
		If ActiveCodePane = 0 Then
			pVScrollPos = @VScrollPosTop
		Else
			pVScrollPos = @VScrollPosBottom
		End If
		Dim As Integer HScrollMax = IIf(bDividedX AndAlso ActiveCodePane = 0, HScrollMaxLeft, HScrollMaxRight)
		Dim As Integer VScrollMax = IIf(ActiveCodePane = 0, VScrollMaxTop, VScrollMaxBottom)
		'Before the font is measured (Android: the view is made later) there is no width of a character to divide by
		If Scroll AndAlso dwCharX > 0 Then
			Var OldHScrollPos = *pHScrollPos, OldVScrollPos = *pVScrollPos
			If nCaretPosX < *pHScrollPos * dwCharX Then
				*pHScrollPos = nCaretPosX / dwCharX
			ElseIf LeftMargin + nCaretPosX > *pHScrollPos * dwCharX + (IIf(bDividedX, IIf(ActiveCodePane = 0, iDividedX, dwClientX - iDividedX - 7), dwClientX) - dwCharX - 17) Then
				*pHScrollPos = (LeftMargin + nCaretPosX - (IIf(bDividedX, IIf(ActiveCodePane = 0, iDividedX, dwClientX - iDividedX - 7), dwClientX) - dwCharX - 17)) / dwCharX
			ElseIf *pHScrollPos > HScrollMax Then
				*pHScrollPos = HScrollMax
			End If
			If nCaretPosY < *pVScrollPos Then
				*pVScrollPos = nCaretPosY
			ElseIf nCaretPosY > *pVScrollPos + (VisibleLinesCount - 2) Then
				*pVScrollPos = nCaretPosY - (VisibleLinesCount - 2)
			ElseIf *pVScrollPos > VScrollMax Then
				*pVScrollPos = VScrollMax
			End If
			
			If OldHScrollPos <> *pHScrollPos Then
				#ifdef __USE_GTK__
					If bDividedX AndAlso ActiveCodePane = 0 Then
						gtk_adjustment_set_value(adjustmenthLeft, *pHScrollPos)
					Else
						gtk_adjustment_set_value(adjustmenthRight, *pHScrollPos)
					End If
				#else
					si.cbSize = SizeOf (si)
					si.fMask = SIF_POS
					si.nPos = *pHScrollPos
					If bDividedX AndAlso ActiveCodePane = 0 Then
						SetScrollInfo(sbScrollBarhLeft, SB_CTL, @si, True)
					Else
						SetScrollInfo(sbScrollBarhRight, SB_CTL, @si, True)
					End If
					'SetScrollInfo(FHandle, SB_HORZ, @si, True)
				#endif
			End If
			If OldVScrollPos <> *pVScrollPos Then
				#ifdef __USE_GTK__
					If ActiveCodePane = 0 Then
						gtk_adjustment_set_value(adjustmentvTop, *pVScrollPos)
					Else
						gtk_adjustment_set_value(adjustmentvBottom, *pVScrollPos)
					End If
				#else
					si.cbSize = SizeOf (si)
					si.fMask = SIF_POS
					si.nPos = *pVScrollPos
					If ActiveCodePane = 0 Then
						SetScrollInfo(sbScrollBarvTop, SB_CTL, @si, True)
					Else
						SetScrollInfo(sbScrollBarvBottom, SB_CTL, @si, True)
					End If
					'SetScrollInfo(FHandle, SB_VERT, @si, True)
				#endif
			End If
			'If OldHScrollPos <> HScrollPos Or OldVScrollPos <> VScrollPos Then PaintControl
			#ifndef __USE_GTK__
				PaintControl
			#endif
		End If
		
		HCaretPos = LeftMargin + nCaretPosX - *pHScrollPos * dwCharX
		VCaretPos = (nCaretPosY - *pVScrollPos) * dwCharY
		If ActiveCodePane = 1 Then
			If bDividedX AndAlso HCaretPos >= 0 Then HCaretPos += iDividedX + 7
			If bDividedY AndAlso VCaretPos >= 0 Then VCaretPos += iDividedY + 7
		End If
		If HCaretPos < LeftMargin + IIf(bDividedX AndAlso ActiveCodePane = 1, iDividedX + 7, 0) OrElse FSelStartLine <> FSelEndLine OrElse FSelStartChar <> FSelEndChar _
			OrElse (ActiveCodePane = 0 AndAlso ((bDividedX AndAlso (HCaretPos > iDividedX - dwCharX)) OrElse (bDividedY AndAlso (VCaretPos > iDividedY - dwCharY)))) Then
			HCaretPos = -1
		End If
		#ifdef __USE_GTK__
			If Scroll Then
				CaretOn = True
				PaintControl
			End If
			'gtk_render_insertion_cursor(gtk_widget_get_style_context(widget), cr, 10, 10, layout, 0, PANGO_DIRECTION_LTR)
		#else
			If pRenderTarget <> 0 Then
				If Scroll Then
					CaretOn = True
					PaintControl
				End If
			End If
			'			If OldCaretVisible <> CaretVisible Then
			'				If CaretVisible Then
			'					ShowCaret FHandle
			'				Else
			'					HideCaret FHandle
			'				End If
			'			End If
			'If CaretVisible Then
			'HCaretPos = -1 - the caret is hidden: it is put far to the left, otherwise a caret wider than 1 pixel (Web, Android) is seen at the left edge
			SetCaretPos(IIf(HCaretPos < 0, ScaleX(-100), ScaleX(HCaretPos)), ScaleY(VCaretPos))
			'End If
		#endif
		OldLine = FSelEndLine
		OldChar = FSelEndChar
		#ifdef __USE_GTK__
			If CaretPosShowed >= 4 AndAlso FBlinkTimerId = 0 Then FBlinkTimerId = gdk_threads_add_timeout(This.BlinkTime, Cast(GSourceFunc, @Blink_cb), @This)
		#endif
		CaretPosShowed = 0
	End Sub
	
	Sub EditControl.ClearCarets
		Dim te As TypeElement Ptr
		For i As Integer = Carets.Count - 1 To 0 Step -1
			te = Carets.Object(i)
			_Delete(te)
		Next
		Carets.Clear
		CurrentCaret = 0
	End Sub
	
	Sub EditControl.Indent
		Dim n As Integer
		Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		If Carets.Count > 0 Then
			Dim te As TypeElement Ptr
			CurrentCaret += 1
			Var Idx = Carets.IndexOf(CurrentCaret)
			If Idx > -1 Then
				te = Carets.Object(Idx)
				SetSelection te->StartLine, te->EndLine, te->StartChar, te->EndChar
			Else
				ClearCarets
				PaintControl True
			End If
		Else
			If FSelStartLine = FSelEndLine Then
				n = Len(GetTabbedText(.Left(Lines(FSelStartLine), Min(FSelStartChar, FSelEndChar))))
				If TabAsSpaces AndAlso (ChoosedTabStyle = 0 OrElse Trim(.Left(Lines(iSelStartLine), iSelStartChar), Any !"\t ") <> "") Then
					SelText = Space(TabWidth - (n Mod TabWidth))
				Else
					SelText = !"\t"
				End If
			Else
				UpdateLock
				Changing("Oldga surish")
				For i As Integer = iSelStartLine To iSelEndLine - IIf(iSelEndChar = 0, 1, 0)
					FECLine = Content.Lines.Items[i]
					If TabAsSpaces AndAlso ChoosedTabStyle = 0 Then
						n = Len(*FECLine->Text) - Len(LTrim(*FECLine->Text))
						n = TabWidth - (n Mod TabWidth)
						WLetEx(FECLine->Text, Space(n) & *FECLine->Text)
					Else
						n = 1
						WLetEx(FECLine->Text, !"\t" & *FECLine->Text)
					End If
					If i = FSelEndLine And FSelEndChar <> 0 Then FSelEndChar += n
					If i = FSelStartLine And FSelStartChar <> 0 Then FSelStartChar += n
					FECLine->Ends.Clear
					FECLine->EndsCompleted = False
				Next i
				Changed("Oldga surish")
				UpdateUnLock
			End If
		End If
		ShowCaretPos True
	End Sub
	
	Sub EditControl.Outdent
		If Carets.Count > 0 Then
			Dim te As TypeElement Ptr
			CurrentCaret -= 1
			Var Idx = Carets.IndexOf(CurrentCaret)
			If Idx > -1 Then
				te = Carets.Object(Idx)
				SetSelection te->StartLine, te->EndLine, te->StartChar, te->EndChar
			Else
				ClearCarets
				PaintControl True
			End If
		Else
			UpdateLock
			Dim n As Integer
			Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
			GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
			Changing("Ortga surish")
			For i As Integer = iSelStartLine To iSelEndLine - IIf(iSelEndChar = 0, 1, 0)
				FECLine = Content.Lines.Items[i]
				n = Len(*FECLine->Text) - Len(LTrim(*FECLine->Text))
				n = Min(n, TabWidth - (n Mod TabWidth))
				If n = 0 AndAlso .Left(*FECLine->Text, 1) = !"\t" Then n = 1
				WLetEx(FECLine->Text, Mid(*FECLine->Text, n + 1))
				If i = FSelEndLine And FSelEndChar <> 0 Then FSelEndChar -= n
				If i = FSelStartLine And FSelStartChar <> 0 Then FSelStartChar -= n
				FECLine->Ends.Clear
				FECLine->EndsCompleted = False
			Next i
			Changed("Ortga surish")
			UpdateUnLock
		End If
		ShowCaretPos True
	End Sub
	
	Sub EditControl.CommentSingle
		UpdateLock
		Dim As Integer n, nStart
		Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		Changing("Izoh qilish")
		For i As Integer = iSelStartLine To iSelEndLine - IIf(iSelEndChar = 0, 1, 0)
			FECLine = Content.Lines.Items[i]
			If i = iSelStartLine Then
				nStart = Len(*FECLine->Text) - Len(LTrim(*FECLine->Text, Any !"\t "))
			End If
			n = Min(nStart, Len(*FECLine->Text) - Len(LTrim(*FECLine->Text, Any !"\t ")))
			WLetEx(FECLine->Text, Mid(*FECLine->Text, 1, n) & "'" & Mid(*FECLine->Text, n + 1))
			If i = FSelEndLine And FSelEndChar <> 0 Then FSelEndChar += 1
			If i = FSelStartLine And FSelStartChar <> 0 Then FSelStartChar += 1
			ChangeCollapsibility i
		Next i
		Changed("Izoh qilish")
		UpdateUnLock
		ShowCaretPos True
	End Sub
	
	Sub EditControl.CommentBlock
		UpdateLock
		Dim As Integer n, Capacity
		Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		Changing("Blokli izoh qilish")
		iSelEndLine = iSelEndLine - IIf(iSelEndChar = 0, 1, 0)
		For i As Integer = iSelStartLine To iSelEndLine
			FECLine = Content.Lines.Items[i]
			If i = iSelStartLine Or i = iSelEndLine Then
				If i = iSelStartLine Then
					n = Len(*FECLine->Text) - Len(LTrim(*FECLine->Text, Any !"\t "))
					WLetEx(FECLine->Text, Mid(*FECLine->Text, 1, n) & "/'" & Mid(*FECLine->Text, n + 1))
					Capacity = 0
					If i = FSelEndLine And FSelEndChar <> 0 Then FSelEndChar += 2
					If i = FSelStartLine And FSelStartChar <> 0 Then FSelStartChar += 2
					If i = iSelEndLine Then WAdd(FECLine->Text, " '/", , Capacity) 'Support working with one line
				ElseIf i = iSelEndLine Then
					WAdd(FECLine->Text, "'/", , Capacity)
				End If
			End If
		Next i
		UpdateCommentIndexes iSelStartLine, iSelEndLine
		Changed("Blokli izoh qilish")
		UpdateUnLock
		ShowCaretPos True
	End Sub
	
	Sub EditControl.UnComment
		UpdateLock
		Dim As Integer n, CommentFlag
		Dim As Integer iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		Changing("Izohni olish")
		iSelEndLine = iSelEndLine - IIf(iSelEndChar = 0, 1, 0)
		For i As Integer = iSelStartLine To iSelEndLine
			FECLine = Content.Lines.Items[i]
			If .Left(Trim(*FECLine->Text, Any !"\t "), 2) = "/'" Then
				CommentFlag = 2
				n = Len(*FECLine->Text) - Len(LTrim(*FECLine->Text, Any !"\t "))
				WLet(FLineTemp, Mid(*FECLine->Text, 1, n))
				WLetEx(FECLine->Text, *FLineTemp & Mid(*FECLine->Text, n + 3))
				If i = FSelEndLine And FSelEndChar > n Then FSelEndChar -= 2
				If i = FSelStartLine And FSelStartChar > n Then FSelStartChar -= 2
				If Right(RTrim(*FECLine->Text, Any !"\t "), 2) = "'/" Then
					'Single line block comment: remove the end with the space added by CommentBlock
					n = Len(RTrim(*FECLine->Text, Any !"\t ")) - 2
					If n > 0 AndAlso Mid(*FECLine->Text, n, 1) = " " Then n -= 1
					WLetEx(FECLine->Text, Mid(*FECLine->Text, 1, n))
					CommentFlag = 0
				End If
			ElseIf Right(RTrim(*FECLine->Text, Any !"\t "), 2) = "'/" Then
				CommentFlag = 0
				WLetEx(FECLine->Text, Mid(*FECLine->Text, 1, Len(RTrim(*FECLine->Text, Any !"\t ")) - 2))
			ElseIf .Left(Trim(*FECLine->Text, Any !"\t "), 1) = "'" AndAlso CommentFlag <> 2 Then
				CommentFlag = 1
				n = Len(*FECLine->Text) - Len(LTrim(*FECLine->Text, Any !"\t "))
				WLet(FLineTemp, Mid(*FECLine->Text, 1, n))
				WLetEx(FECLine->Text, *FLineTemp & Mid(*FECLine->Text, n + 2))
				If i = FSelEndLine And FSelEndChar > n Then FSelEndChar -= 1
				If i = FSelStartLine And FSelStartChar > n Then FSelStartChar -= 1
			End If
			If i = FSelEndLine AndAlso FSelEndChar > Len(*FECLine->Text) Then FSelEndChar = Len(*FECLine->Text)
			If i = FSelStartLine AndAlso FSelStartChar > Len(*FECLine->Text) Then FSelStartChar = Len(*FECLine->Text)
		Next i
		UpdateCommentIndexes iSelStartLine, iSelEndLine
		Changed("Izohni olish")
		UpdateUnLock
		ShowCaretPos True
	End Sub
	
	Sub EditControl.UpdateCommentIndexes(FromLine As Integer, ToLine As Integer)
		Dim As Integer iC, OldiC
		If FromLine < 0 Then FromLine = 0
		If FromLine > 0 AndAlso FromLine <= Content.Lines.Count Then iC = Cast(EditControlLine Ptr, Content.Lines.Items[FromLine - 1])->CommentIndex
		For i As Integer = FromLine To Content.Lines.Count - 1
			FECLine = Content.Lines.Items[i]
			OldiC = FECLine->CommentIndex
			iC = FindCommentIndex(*FECLine->Text, iC)
			FECLine->CommentIndex = iC
			ChangeCollapsibility i
			If i > ToLine AndAlso OldiC = iC Then Exit For
		Next i
	End Sub

	Sub EditControl.ScrollToCaret
		ShowCaretPos True
	End Sub
	
	Function EditControl.MaxLineWidth() As Integer
		If FText = 0 Then Return 0
		Dim As Integer Pos1 = InStr(*FText, Chr(13)), l = Len(Chr(13)), c = 0, p = 1, MaxLW = 0, lw = 0
		While Pos1 > 0
			c = c + 1
			lw = TextWidth(Mid(*FText, p, Pos1 - p))
			If lw > MaxLW Then MaxLW = lw
			p = Pos1 + l
			Pos1 = InStr(p, *FText, Chr(13))
		Wend
		lw = TextWidth(Mid(*FText, p, Len(*FText) - p + 1))
		If lw > MaxLW Then MaxLW = lw
		Return MaxLW
	End Function
	
	Sub EditControl.SetScrollsInfo(WithChange As Boolean = False)
		
		Var OldHScrollEnabledRight = CBool(HScrollMaxRight)
		Var OldHScrollMaxRight = HScrollMaxRight
		Var OldHScrollVCRight = HScrollVCRight
		HScrollMaxRight = 1024 'Max(0, (MaxLineWidth - (dwClientX - LeftMargin - dwCharX))) \ dwCharX
		HScrollVCRight = 10
		If CBool(OldHScrollMaxRight <> HScrollMaxRight) OrElse CBool(OldHScrollVCRight <> HScrollVCRight) OrElse WithChange Then
			#ifdef __USE_GTK__
				gtk_adjustment_set_upper(adjustmenthRight, HScrollMaxRight)
				'gtk_adjustment_configure(adjustmenth, gtk_adjustment_get_value(adjustmenth), 0, HScrollMax, 1, 10, HScrollMax)
			#else
				'If HScrollEnabledRight Then
				si.cbSize = SizeOf(si)
				si.fMask  = SIF_RANGE Or SIF_PAGE
				si.nMin   = 0
				si.nMax   = HScrollMaxRight
				si.nPage  = HScrollVCRight
				SetScrollInfo(sbScrollBarhRight, SB_CTL, @si, True)
				'End If
				'EnableWindow sbScrollBarhRight, HScrollEnabledRight
				'SetScrollInfo(FHandle, SB_HORZ, @si, True)
			#endif
		End If
		
		If bDividedX Then
			Var OldHScrollEnabledLeft = CBool(HScrollMaxLeft)
			Var OldHScrollMaxLeft = HScrollMaxLeft
			Var OldHScrollVCLeft = HScrollVCLeft
			HScrollMaxLeft = 1024 'Max(0, (MaxLineWidth - (dwClientX - LeftMargin - dwCharX))) \ dwCharX
			HScrollVCLeft = 10
			Var HScrollEnabledLeft = CBool(HScrollMaxLeft)
			
			If CBool(OldHScrollMaxLeft <> HScrollMaxLeft) OrElse CBool(OldHScrollVCLeft <> HScrollVCLeft) OrElse WithChange Then
				#ifdef __USE_GTK__
					gtk_adjustment_set_upper(adjustmenthLeft, HScrollMaxRight)
					'gtk_adjustment_configure(adjustmentv, gtk_adjustment_get_value(adjustmentv), 0, VScrollMax, 1, 10, VScrollMax / 10)
				#else
					If HScrollEnabledLeft Then
						si.cbSize = SizeOf(si)
						si.fMask  = SIF_RANGE Or SIF_PAGE
						si.nMin   = 0
						si.nMax   = HScrollMaxLeft
						si.nPage  = HScrollVCLeft
						SetScrollInfo(sbScrollBarhLeft, SB_CTL, @si, True)
					End If
					'If OldHScrollEnabled <> HScrollEnabled Then
					'EnableWindow sbScrollBarhTop, HScrollEnabledLeft
					'End If
					'SetScrollInfo(FHandle, SB_VERT, @si, True)
				#endif
			End If
		End If
		
		Var LinesCount_ = CountOfVisibleLines
		Var OldVScrollEnabledBottom = CBool(VScrollMaxBottom)
		Var OldVScrollMaxBottom = VScrollMaxBottom
		Var OldVScrollVCBottom = VScrollVCBottom
		VScrollMaxBottom = LinesCount_ 'Max(0, LinesCount - VisibleLinesCount(1) + 1)
		VScrollVCBottom = VisibleLinesCount(1)
		CalculateLeftMargin
		Var VScrollEnabledBottom = CBool(VScrollMaxBottom)
		
		If CBool(OldVScrollMaxBottom <> VScrollMaxBottom) OrElse CBool(OldVScrollVCBottom <> VScrollVCBottom) OrElse WithChange Then
			#ifdef __USE_GTK__
				' Like nPage of SetScrollInfo: the page size is the count of visible lines, so the value stops when the
				' last line is at the bottom (upper - page_size) instead of scrolling the text out of the editor
				gtk_adjustment_configure(adjustmentvBottom, gtk_adjustment_get_value(adjustmentvBottom), 0, VScrollMaxBottom, 1, Max(1, VScrollVCBottom), Max(1, VScrollVCBottom))
				'gtk_adjustment_configure(adjustmentv, gtk_adjustment_get_value(adjustmentv), 0, VScrollMax, 1, 10, VScrollMax / 10)
			#else
				If VScrollEnabledBottom Then
					si.cbSize = SizeOf(si)
					si.fMask  = SIF_RANGE Or SIF_PAGE
					si.nMin   = 0
					si.nMax   = VScrollMaxBottom
					si.nPage  = VScrollVCBottom
					SetScrollInfo(sbScrollBarvBottom, SB_CTL, @si, True)
				End If
				'If OldVScrollEnabled <> VScrollEnabled Then
				EnableWindow sbScrollBarvBottom, VScrollEnabledBottom
				'End If
				'SetScrollInfo(FHandle, SB_VERT, @si, True)
			#endif
		End If
		
		If bDividedY OrElse bDividedX Then
			Var OldVScrollEnabledTop = CBool(VScrollMaxTop)
			Var OldVScrollMaxTop = VScrollMaxTop
			Var OldVScrollVCTop = VScrollVCTop
			VScrollMaxTop = LinesCount_ 'Max(0, LinesCount - VisibleLinesCount(0) + 1)
			VScrollVCTop = VisibleLinesCount(0)
			CalculateLeftMargin
			Var VScrollEnabledTop = CBool(VScrollMaxTop)
			
			If CBool(OldVScrollMaxTop <> VScrollMaxTop) OrElse CBool(OldVScrollVCTop <> VScrollVCTop) OrElse WithChange Then
				#ifdef __USE_GTK__
					gtk_adjustment_configure(adjustmentvTop, gtk_adjustment_get_value(adjustmentvTop), 0, VScrollMaxTop, 1, Max(1, VScrollVCTop), Max(1, VScrollVCTop))
					'gtk_adjustment_configure(adjustmentv, gtk_adjustment_get_value(adjustmentv), 0, VScrollMax, 1, 10, VScrollMax / 10)
				#else
					If VScrollEnabledTop Then
						si.cbSize = SizeOf(si)
						si.fMask  = SIF_RANGE Or SIF_PAGE
						si.nMin   = 0
						si.nMax   = VScrollMaxTop
						si.nPage  = VScrollVCTop
						SetScrollInfo(sbScrollBarvTop, SB_CTL, @si, True)
					End If
					'If OldVScrollEnabled <> VScrollEnabled Then
					EnableWindow sbScrollBarvTop, VScrollEnabledTop
					'End If
					'SetScrollInfo(FHandle, SB_VERT, @si, True)
				#endif
			End If
		End If
		
	End Sub
	
	'Sub PaintGliphs(x As Integer, y As Integer, ByRef utf8 As WString)
	'	Dim As cairo_status_t status
	'	'	Dim As cairo_glyph_t Ptr glyphs = NULL
	'	Dim As Integer num_glyphs
	'	Dim As cairo_text_cluster_t Ptr clusters = NULL
	'	Dim As Integer num_clusters
	'	Dim As cairo_text_cluster_flags_t cluster_flags
	
	'	status = cairo_scaled_font_text_to_glyphs (scaled_font, _
	'                                      x, y, _
	'                                     utf8, utf8_len, _
	'                                    @glyphs, @num_glyphs, _
	''                                   @clusters, @num_clusters, @cluster_flags)
	
	'if (status == CAIRO_STATUS_SUCCESS) Then
	'	cairo_show_text_glyphs (cr, _
	'							utf8, utf8_len, _
	'							glyphs, num_glyphs, _
	'							clusters, num_clusters, cluster_flags)
	'
	'			cairo_glyph_free (glyphs)
	'			cairo_text_cluster_free (clusters)
	'		End If
	'	End Sub
	
	Function EditControl.TextWidth(ByRef sText As WString) As Integer
		#ifdef __USE_GTK__
			If sText = "" Then
				pango_layout_set_text(layout, !"\0", 0)
			Else
				pango_layout_set_text(layout, ToUtf8(sText), Len(ToUtf8(sText)))
			End If
			If cr Then
				pango_cairo_update_layout(cr, layout)
			End If
			#ifdef pango_version
				Dim As PangoLayoutLine Ptr pll = pango_layout_get_line_readonly(layout, 0)
			#else
				Dim As PangoLayoutLine Ptr pll = pango_layout_get_line(layout, 0)
			#endif
			Dim As PangoRectangle extend
			pango_layout_line_get_pixel_extents(pll, NULL, @extend)
			Return UnScaleX(extend.width)
		#else
			If pRenderTarget <> 0 Then
				Dim pLayout As IDWriteTextLayout Ptr = 0
				Dim Metrics As DWRITE_TEXT_METRICS
				pDWriteFactory->lpVtbl->CreateTextLayout(pDWriteFactory, @sText, Len(sText), pFormat, FLT_MAX, FLT_MAX, @pLayout)
				If pLayout <> 0 Then
					pLayout->lpVtbl->GetMetrics(pLayout, @Metrics)
					pLayout->lpVtbl->Release(pLayout): pLayout = 0
					Return UnScaleX(Metrics.widthIncludingTrailingWhitespace)
				End If
			Else
				Return Canvas.TextWidth(sText)
			End If
		#endif
	End Function
	
	Sub GetColor(iColor As Long, ByRef iRED As Double, ByRef iGREEN As Double, ByRef iBLUE As Double)
		Select Case iColor
			'		Case clBlack:	iRed = 0: iGreen = 0: iBlue = 0
			'		Case clRed:		iRed = 0.8: iGreen = 0: iBlue = 0
			'		Case clGreen:	iRed = 0: iGreen = 0.8: iBlue = 0
			'		Case clBlue:	iRed = 0: iGreen = 0: iBlue = 1
			'		Case clWhite:	iRed = 1: iGreen = 1: iBlue = 1
			'		Case clOrange:	iRed = 1: iGreen = 83 / 255.0: iBlue = 0
		Case Else: iRED = Abs(GetRed(iColor) / 255.0): iGREEN = Abs(GetGreen(iColor) / 255.0): iBLUE = Abs(GetBlue(iColor) / 255.0)
		End Select
	End Sub
	
	#ifdef __USE_GTK__
		Sub cairo_rectangle(cr As cairo_t Ptr, x As Double, y As Double, x1 As Double, y1 As Double, z As Boolean)
			.cairo_rectangle(cr, x, y, x1 - x, y1 - y)
		End Sub
	#endif
	
	#ifdef __USE_GTK__
		Sub cairo_rectangle_(cr As cairo_t Ptr, x As Double, y As Double, x1 As Double, y1 As Double, z As Boolean)
			'.cairo_rectangle(cr, x, y, x1 - x, y1 - y)
			cairo_move_to (cr, x, y)
			cairo_line_to (cr, x1, y)
			cairo_line_to (cr, x1, y1)
			cairo_line_to (cr, x, y1)
			cairo_line_to (cr, x, y)
		End Sub
	#endif
	
	Sub EditControl.PaintText(CodePane As Integer, iLine As Integer, ByRef sText As WString, iStart As Integer, iEnd As Integer, ByRef Colors As ECColorScheme, ByRef addit As WString = "", Bold As Boolean = False, Italic As Boolean = False, Underline As Boolean = False, ByRef CameOut As Boolean = False)
		'Dim s As WString Ptr
		'WLet s, sText 'Mid(sText, 1, HScrollPos + This.Width / dwCharX)
		'		If LeftMargin + (-HScrollPos + iStart) * dwCharX > dwClientX Then
		'			Exit Sub
		'		End If
		'		'ElseIf LeftMargin + (-HScrollPos + InStrCount(Left(sText, iEnd), !"\t") * TabWidth) * dwCharX < 0 Then
		'		If LeftMargin + (-HScrollPos + iEnd + InStrCount(Left(sText, iEnd), !"\t") * (TabWidth - 1)) * dwCharX < 0 Then
		'			Exit Sub
		'		End If
		iPPos = 0
		WLet(FLineLeft, GetTabbedText(.Left(sText, iStart), iPPos))
		WLet(FLineRight, GetTabbedText(Mid(sText, iStart + 1, iEnd - iStart) & addit, iPPos))
		#ifdef __USE_GTK__
			Dim As PangoRectangle extend, extend2
			Dim As Double iRED, iGREEN, iBLUE
			extend.width = TextWidth(*FLineLeft)
			If *FLineRight = "" Then
				pango_layout_set_text(layout, !"\0", 0)
			Else
				pango_layout_set_text(layout, ToUtf8(*FLineRight), Len(ToUtf8(*FLineRight)))
			End If
			Dim As PangoAttrList Ptr attribs = pango_attr_list_new()
			If Underline Then
				Dim As PangoAttribute Ptr pUnderline = pango_attr_underline_new(PANGO_UNDERLINE_SINGLE)
				pango_attr_list_insert(attribs, pUnderline)
			End If
			pango_layout_set_attributes(layout, attribs)
			pango_attr_list_unref(attribs)
			pango_cairo_update_layout(cr, layout)
			#ifdef pango_version
				Dim As PangoLayoutLine Ptr pl = pango_layout_get_line_readonly(layout, 0)
			#else
				Dim As PangoLayoutLine Ptr pl = pango_layout_get_line(layout, 0)
			#endif
			pango_layout_line_get_pixel_extents(pl, NULL, @extend2)
			If HighlightCurrentWord AndAlso @Colors <> @Selection AndAlso CurWord = Trim(*FLineRight) AndAlso CurWord <> "" Then
				'GetColor BKColor, iRed, iGreen, iBlue
				cairo_set_source_rgb(cr, CurrentWord.BackgroundRed, CurrentWord.BackgroundGreen, CurrentWord.BackgroundBlue)
				.cairo_rectangle (cr, ScaleX(LeftMargin - IIf(bDividedX AndAlso CodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + extend.width + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0)), ScaleY((iLine - IIf(CodePane = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + IIf(bDividedY AndAlso CodePane = 1, iDividedY + 7, 0)), extend2.width, ScaleY(dwCharY))
				cairo_fill (cr)
			ElseIf Colors.Background <> -1 AndAlso Colors.Background <> NormalText.Background Then
				pango_layout_line_get_pixel_extents(pl, NULL, @extend2)
				'GetColor BKColor, iRed, iGreen, iBlue
				cairo_set_source_rgb(cr, Colors.BackgroundRed, Colors.BackgroundGreen, Colors.BackgroundBlue)
				.cairo_rectangle (cr, ScaleX(LeftMargin - IIf(bDividedX AndAlso CodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + extend.width + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0)), ScaleY((iLine - IIf(CodePane = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + IIf(bDividedY AndAlso CodePane = 1, iDividedY + 7, 0)), extend2.width, ScaleY(dwCharY))
				cairo_fill (cr)
			End If
			Var x = ScaleX(LeftMargin - IIf(bDividedX AndAlso CodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0) + extend.width - 0.5)
			Var y = ScaleY((iLine - IIf(CodePane = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + dwCharY - 5 - 0.5 + IIf(bDividedY AndAlso CodePane = 1, iDividedY + 7, 0))
			cairo_move_to(cr, x, y)
			'GetColor TextColor, iRed, iGreen, iBlue
			cairo_set_source_rgb(cr, Colors.ForegroundRed, Colors.ForegroundGreen, Colors.ForegroundBlue)
			pango_cairo_show_layout_line(cr, pl)
			CameOut = x + extend2.width + 1 > ScaleX(dwClientX)
		#else
			If HighlightCurrentWord AndAlso @Colors <> @Selection AndAlso CurWord = Trim(*FLineRight) AndAlso CurWord <> "" Then
				If StartsWith(*FLineRight, " ") Then
					Var n = Len(*FLineRight) - Len(Trim(*FLineRight))
					PaintText(CodePane, iLine, sText, iStart + n, iEnd, Colors, addit, Bold, Italic, Underline, CameOut)
					Exit Sub
				End If
				SetBkColor(bufDC, CurrentWord.Background)
				'ElseIf @Colors = @NormalText Then
				'	SetBKMode(bufDC, TRANSPARENT)
			Else
				If Colors.Background = -1 OrElse Colors.Background = NormalText.Background Then
					SetBkMode(bufDC, TRANSPARENT)
				Else
					SetBkColor(bufDC, Colors.Background)
				End If
			End If
			If pRenderTarget <> 0 Then
				pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @Type<D2D1_COLOR_F>(Colors.ForegroundRed, Colors.ForegroundGreen, Colors.ForegroundBlue, 1.0), 0, @pBrushForeground)
				pDWriteFactory->lpVtbl->CreateTextLayout(pDWriteFactory, FLineLeft, Len(*FLineLeft), pFormat, FLT_MAX, FLT_MAX, @pLayout)
				If pLayout <> 0 Then
					pLayout->lpVtbl->GetMetrics(pLayout, @Metrics)
					sz.cx = Metrics.widthIncludingTrailingWhitespace
					sz.cy = Metrics.height
					pLayout->lpVtbl->Release(pLayout): pLayout = 0
				End If
				Var x = ScaleX(LeftMargin - IIf(bDividedX AndAlso CodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0)) + IIf(iStart = 0, 0, sz.cx)
				Var y = ScaleY((iLine - IIf(CodePane = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + IIf(bDividedY AndAlso CodePane = 1, iDividedY + 7, 0)) + 1
				SetRect(@rc, IIf(bDividedX And CodePane = 1, ScaleX(iDividedX + 7), 0), y - 1, _
				ScaleX(IIf(bDividedX AndAlso CodePane = 0, iDividedX, dwClientX)), y - 1 + ScaleY(dwCharY))
				pDWriteFactory->lpVtbl->CreateTextLayout(pDWriteFactory, FLineRight, Len(*FLineRight), pFormat, FLT_MAX, FLT_MAX, @pLayout)
				If pLayout <> 0 Then
					pRenderTarget->lpVtbl->PushAxisAlignedClip(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), D2D1_ANTIALIAS_MODE_PER_PRIMITIVE)
					pLayout->lpVtbl->GetMetrics(pLayout, @Metrics)
					sz.cx = Metrics.widthIncludingTrailingWhitespace
					sz.cy = Metrics.height + 1
					If HighlightCurrentWord AndAlso @Colors <> @Selection AndAlso CurWord = Trim(*FLineRight) AndAlso CurWord <> "" Then
						Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(CurrentWord.BackgroundRed, CurrentWord.BackgroundGreen, CurrentWord.BackgroundBlue, 1.0)
						If pBrushBackground = 0 Then
							pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
						Else
							pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
						End If
						pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(x - 1, y - 1, x + sz.cx + 1, y + sz.cy - 1 - (sz.cy - ScaleY(dwCharY))), Cast(ID2D1Brush Ptr, pBrushBackground))
					ElseIf Colors.Background <> -1 AndAlso Colors.Background <> NormalText.Background Then
						Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(Colors.BackgroundRed, Colors.BackgroundGreen, Colors.BackgroundBlue, 1.0)
						If pBrushBackground = 0 Then
							pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
						Else
							pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
						End If
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
						pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(x - 1, y - 1, x + sz.cx + 1, y + sz.cy - 1 - (sz.cy - ScaleY(dwCharY))), Cast(ID2D1Brush Ptr, pBrushBackground))
					End If
					pRenderTarget->lpVtbl->DrawTextLayout(pRenderTarget, Type<D2D1_POINT_2F>(x, y - (sz.cy - ScaleY(dwCharY))), pLayout, Cast(ID2D1Brush Ptr, pBrushForeground), D2D1_DRAW_TEXT_OPTIONS_ENABLE_COLOR_FONT)
					pRenderTarget->lpVtbl->PopAxisAlignedClip(pRenderTarget)
					pLayout->lpVtbl->Release(pLayout): pLayout = 0
					CameOut = x + sz.cx + 1 > ScaleX(dwClientX)
				End If
			Else
				GetTextExtentPoint32(Canvas.Handle, FLineLeft, Len(*FLineLeft), @sz)
				Var x = ScaleX(LeftMargin - IIf(bDividedX AndAlso CodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0)) + IIf(iStart = 0, 0, sz.cx)
				Var y = ScaleY((iLine - IIf(CodePane = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + IIf(bDividedY AndAlso CodePane = 1, iDividedY + 7, 0))
				SetRect(@rc, IIf(bDividedX And CodePane = 1, ScaleX(iDividedX + 7), 0), y, _
				ScaleX(IIf(bDividedX AndAlso CodePane = 0, iDividedX, dwClientX)), y + ScaleY(dwCharY))
				GetTextExtentPoint32(bufDC, FLineRight, Len(*FLineRight), @sz)
				SetTextColor(bufDC, Colors.Foreground)
				If Bold Or Italic Or Underline Then
					Canvas.Font.Bold = Bold
					Canvas.Font.Italic = Italic
					Canvas.Font.Underline = Underline
					SelectObject(bufDC, This.Canvas.Font.Handle)
				End If
				'TextOut(bufDC, ScaleX(LeftMargin - IIf(bDividedX AndAlso CodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0)) + IIf(iStart = 0, 0, Sz.cx), ScaleY((iLine - IIf(CodePane = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + IIf(bDividedY AndAlso CodePane = 1, iDividedY + 7, 0)), FLineRight, Len(*FLineRight))
				'Dim As POLYTEXT ppt
				'ppt.lpstr = FLineRight
				'ppt.n = Len(*FLineRight)
				'ppt.uiFlags = ETO_CLIPPED Or ETO_OPAQUE
				'DrawText(bufDC, FLineRight, Len(*FLineRight), @rc, DT_SINGLELINE Or DT_NOPREFIX)
				ExtTextOut bufDC, x, y, ETO_CLIPPED, @rc, FLineRight, Len(*FLineRight), 0
				'PolyTextOut bufDC, @ppt, 1
				If Colors.Background = -1 OrElse Colors.Background = NormalText.Background Then SetBkMode(bufDC, OPAQUE)
				If Bold Or Italic Or Underline Then
					Canvas.Font.Bold = False
					Canvas.Font.Italic = False
					Canvas.Font.Underline = False
					SelectObject(bufDC, This.Canvas.Font.Handle)
				End If
				CameOut = x + sz.cx + 1 > ScaleX(dwClientX)
			End If
		#endif
		If CBool(CurExecutedLine <> iLine) AndAlso CBool(OldExecutedLine <> iLine) AndAlso CBool(Not FECLine->EndsCompleted) Then
			FECLine->Ends.Add iEnd, @Colors
		End If
	End Sub
	
	#ifdef __USE_WINAPI__
		Private Sub EditControl.ReleaseDirect2D
			If pRenderTarget <> 0 Then pRenderTarget->lpVtbl->SetTarget(pRenderTarget, 0)
			If pTargetBitmap Then pTargetBitmap->lpVtbl->Release(pTargetBitmap): pTargetBitmap = 0
			If pFormat Then pFormat->lpVtbl->Release(pFormat): pFormat = 0
			If pSurface Then pSurface->lpVtbl->Release(pSurface): pSurface = 0
			If pRenderTarget <> 0 Then pRenderTarget->lpVtbl->Release(pRenderTarget): pRenderTarget = 0
			If pD3D11DeviceContext Then
				pD3D11DeviceContext->lpVtbl->ClearState(pD3D11DeviceContext)
				pD3D11DeviceContext->lpVtbl->Flush(pD3D11DeviceContext)
			End If
			If pSwapChain Then
				pSwapChain->lpVtbl->SetFullscreenState(pSwapChain, False, NULL)
				pSwapChain->lpVtbl->Release(pSwapChain): pSwapChain = 0
			End If
			If pTexture Then pTexture->lpVtbl->Release(pTexture): pTexture = 0
		End Sub
		
		'A new size of the editor: only the buffers of the swap chain get the new size. Creating the swap chain,
		'the device context and the text format again at every WM_SIZE made a step of a splitter slow
		Sub EditControl.ResizeDirect2D()
			If g_Direct2DEnabled AndAlso UseDirect2D AndAlso pSwapChain <> 0 AndAlso pRenderTarget <> 0 AndAlso pFormat <> 0 Then
				pRenderTarget->lpVtbl->SetTarget(pRenderTarget, 0)
				If pTargetBitmap Then pTargetBitmap->lpVtbl->Release(pTargetBitmap): pTargetBitmap = 0
				If pSurface Then pSurface->lpVtbl->Release(pSurface): pSurface = 0
				If pTexture Then pTexture->lpVtbl->Release(pTexture): pTexture = 0
				If pSwapChain->lpVtbl->ResizeBuffers(pSwapChain, 0, 0, 0, DXGI_FORMAT_UNKNOWN, 0) = 0 AndAlso _
					pSwapChain->lpVtbl->GetBuffer(pSwapChain, 0, @IID_IDXGISurface, @pSurface) = 0 Then
					Dim bmpProps As D2D1_BITMAP_PROPERTIES1
					With bmpProps
						.bitmapOptions = D2D1_BITMAP_OPTIONS_TARGET Or D2D1_BITMAP_OPTIONS_CANNOT_DRAW
						.pixelFormat.format = DXGI_FORMAT_B8G8R8A8_UNORM
						.pixelFormat.alphaMode = D2D1_ALPHA_MODE_IGNORE
						.dpiX = 96
						.dpiY = 96
						.colorContext = 0
					End With
					If pRenderTarget->lpVtbl->CreateBitmapFromDxgiSurface(pRenderTarget, pSurface, @bmpProps, @pTargetBitmap) = 0 Then
						pRenderTarget->lpVtbl->SetTarget(pRenderTarget, Cast(ID2D1Image Ptr, pTargetBitmap))
						Exit Sub
					End If
				End If
			End If
			'No swap chain yet, or the buffers could not get the new size: everything is created again
			SetClientSize
		End Sub
		
		Sub EditControl.SetClientSize()
			If g_Direct2DEnabled AndAlso UseDirect2D Then
				ReleaseDirect2D
				If FHandle <> 0 AndAlso pD2D1Device <> 0 Then
					Var hr = pD2D1Device->lpVtbl->CreateDeviceContext(pD2D1Device, D2D1_DEVICE_CONTEXT_OPTIONS_NONE, @pRenderTarget)
					If hr = 0 Then
						pRenderTarget->lpVtbl->SetUnitMode(pRenderTarget, 1)  'D2D1_UNIT_MODE_PIXELS
						
						Dim As DXGI_SWAP_CHAIN_DESC1 swapChainDesc
						swapChainDesc.Width = 0                           ' use automatic sizing
						swapChainDesc.Height = 0
						swapChainDesc.Format = DXGI_FORMAT_B8G8R8A8_UNORM ' This Is the most Common swapchain Format
						swapChainDesc.Stereo = False
						swapChainDesc.SampleDesc.Count = 1                 ' don't use multi-sampling
						swapChainDesc.SampleDesc.Quality = 0
						swapChainDesc.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT
						' The bit-block transfer model: Present copies the picture into the window, and it is shown
						'with the bounds of the window at once, like a picture of GDI. With the flip model the picture
						'came to the screen later than the new bounds: when a splitter moved the editor, the parts
						'aligned to the right (the picture of the Holiday Frame) trembled
						swapChainDesc.BufferCount = 1
						swapChainDesc.Scaling = DXGI_SCALING_STRETCH
						swapChainDesc.SwapEffect = DXGI_SWAP_EFFECT_DISCARD
						swapChainDesc.Flags = 0
						
						pD3D11DeviceContext->lpVtbl->ClearState(pD3D11DeviceContext)
						pD3D11DeviceContext->lpVtbl->Flush(pD3D11DeviceContext)
						
						Var hr = pDXGIFactory2->lpVtbl->CreateSwapChainForHwnd(pDXGIFactory2, Cast(IUnknown Ptr, pD3D11Device), FHandle, @swapChainDesc, 0, 0, @pSwapChain)
						
						If pSwapChain = 0 Then
							ReleaseDirect2D
							KillTimer FHandle, 2
							Var b = Focused
							DestroyWindow(sbScrollBarvTop)
							DestroyWindow(sbScrollBarvBottom)
							DestroyWindow(sbScrollBarhLeft)
							DestroyWindow(sbScrollBarhRight)
							hwndTT = 0
							hwndTTDropDown = 0
							hwndTTMouseHover = 0
							Var pmnuCode = ContextMenu
							ContextMenu = 0
							RecreateWnd
							ContextMenu = pmnuCode
							Width = Width - 1
							Width = Width + 1
							SetScrollsInfo True
						End If
						hr = pSwapChain->lpVtbl->GetBuffer(pSwapChain, 0, @IID_ID3D11Texture2D, @pTexture)
						'If hr = 0 Then Print __FUNCTION__ & " Line:" & __LINE__ & ". ERROR in function GetBuffer. pTexture = " & pTexture
						hr = pSwapChain->lpVtbl->GetBuffer(pSwapChain, 0, @IID_IDXGISurface, @pSurface)
						'If hr = 0 Then Print __FUNCTION__ & " Line:" & __LINE__ & ". ERROR in function GetBuffer. pSurface = " &  pSurface & " pTexture = " & pTexture
						Dim bmpProps As D2D1_BITMAP_PROPERTIES1
						
						With bmpProps
							.bitmapOptions = D2D1_BITMAP_OPTIONS_TARGET Or D2D1_BITMAP_OPTIONS_CANNOT_DRAW
							.pixelFormat.format = DXGI_FORMAT_B8G8R8A8_UNORM
							.pixelFormat.alphaMode = D2D1_ALPHA_MODE_IGNORE
							.dpiX = 96
							.dpiY = 96
							.colorContext = 0
						End With
						
						pRenderTarget->lpVtbl->CreateBitmapFromDxgiSurface(pRenderTarget, pSurface, @bmpProps, @pTargetBitmap)
						pRenderTarget->lpVtbl->SetTarget(pRenderTarget, Cast(ID2D1Image Ptr, pTargetBitmap))
						pRenderTarget->lpVtbl->SetAntialiasMode(pRenderTarget, D2D1_ANTIALIAS_MODE_ALIASED)
						pDWriteFactory->lpVtbl->CreateTextFormat(pDWriteFactory, CurrentFontName, 0, DWRITE_FONT_WEIGHT_THIN, DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, Font.Size * ydpi / 72 * 96, @"en-us", @pFormat)
						'pRenderTarget->lpVtbl->SetDpi(pRenderTarget, 96.0f, 96.0f)
						'Dim identity As D2D1_MATRIX_3X2_F
						'identity.m11 = 1 : identity.m12 = 0
						'identity.m21 = 0 : identity.m22 = 1
						'identity.dx  = 0 : identity.dy  = 0
						'pRenderTarget->lpVtbl->SetTransform(pRenderTarget, @identity)
					End If
				End If
			End If
		End Sub
	#endif
	
	Sub EditControl.FontSettings()
		This.Canvas.Font = This.Font
		WLet(CurrentFontName, *EditorFontName)
		CurrentFontSize = EditorFontSize
		#ifdef __USE_GTK__
			cairo_select_font_face(cr, *EditorFontName, CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
			cairo_set_font_size(cr, EditorFontSize)
			
			Dim As PangoFontDescription Ptr desc
			desc = pango_font_description_from_string (*EditorFontName & " " & Trim(Str(EditorFontSize)))
			pango_layout_set_font_description(layout, desc)
			pango_font_description_free(desc)
			
			Dim As PangoRectangle extend
			pango_layout_set_text(layout, ToUtf8("|"), 1)
			pango_cairo_update_layout(cr, layout)
			#ifdef pango_version
				Dim As PangoLayoutLine Ptr pl = pango_layout_get_line_readonly(layout, 0)
			#else
				Dim As PangoLayoutLine Ptr pl = pango_layout_get_line(layout, 0)
			#endif
			pango_layout_line_get_pixel_extents(pl, NULL, @extend)
			dwCharX = UnScaleX(extend.width)
			dwCharY = UnScaleY(extend.height)
		#else
			Dim As HDC hd = GetDC(FHandle)
			SelectObject(hd, This.Font.Handle)
			GetTextMetrics(hd, @tm)
			ReleaseDC(FHandle, hd)
			If bufDC <> 0 Then SelectObject(bufDC, This.Font.Handle)
			dwCharX = UnScaleX(tm.tmAveCharWidth)
			dwCharY = UnScaleY(tm.tmHeight)
			CreateCaret(FHandle, 0, 0, ScaleY(dwCharY))
			ShowCaret FHandle
		#endif
		CalculateLeftMargin
		
		dwClientX = ClientWidth
		dwClientY = ClientHeight
		
		#ifdef __USE_WINAPI__
			SetClientSize()
		#endif
	End Sub
	
	Function EditControlContent.ContainsIn(ByRef ClassName As String, ByRef ItemText As String, pList As WStringOrStringList Ptr, pFiles As WStringList Ptr, pFileLines As IntegerList Ptr, bLocal As Boolean = False, bAll As Boolean = False, TypesOnly As Boolean = False, ByRef te As TypeElement Ptr = 0, LineIndex As Integer = -1, pList2 As WStringOrStringList Ptr = 0, ByRef teOld As TypeElement Ptr = 0, CheckFile As Boolean = True, ByRef sChain As String = "") As Boolean
		If ClassName = "" OrElse pList = 0 Then Return False
		Var Index = -1
		If pList = @Types OrElse pList = @Enums OrElse pList = @Namespaces OrElse pList = pList2 OrElse CInt(CheckFile = False) Then
			Index = pList->IndexOf(ClassName)
		Else
			Index = IndexOfInListFiles(pList, ClassName, pFiles, pFileLines)
		End If
		If Index = -1 Then Return False
		Dim tbi As TypeElement Ptr = pList->Object(Index)
		te = 0
		If tbi Then
			'The line is a line of this file: a type of another file is declared before it
			If LineIndex <> -1 AndAlso tbi->StartLine > LineIndex AndAlso tbi->FileName = FileName Then Return False
			Index = -1
			'The types from the first one to this one: types that lead to each other must not be searched for ever
			Dim As String sNewChain = sChain & "|" & LCase(ClassName) & "|"
			If tbi->Elements.Contains(ItemText, , , , Index) Then
				teOld = tbi
				te = tbi->Elements.Object(Index)
				'ElseIf ContainsIn(tbi->TypeName, ItemText, pList, bLocal, bAll, TypesOnly, te, -1, , , , sNewChain) Then
			ElseIf InStr(sNewChain, "|" & LCase(tbi->TypeName) & "|") > 0 Then
			ElseIf ContainsIn(tbi->TypeName, ItemText, @Types, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, LineIndex, , , , sNewChain) Then
			ElseIf ContainsIn(tbi->TypeName, ItemText, @Enums, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, LineIndex, , , , sNewChain) Then
			ElseIf ContainsIn(tbi->TypeName, ItemText, @Namespaces, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, LineIndex, , , , sNewChain) Then
			ElseIf CBool(Globals <> 0) AndAlso ContainsIn(tbi->TypeName, ItemText, @Globals->Types, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, LineIndex, , , , sNewChain) Then
			ElseIf CBool(Globals <> 0) AndAlso ContainsIn(tbi->TypeName, ItemText, @Globals->Enums, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, LineIndex, , , , sNewChain) Then
			ElseIf ContainsIn(tbi->TypeName, ItemText, pComps, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, -1, , , , sNewChain) Then
			ElseIf ContainsIn(tbi->TypeName, ItemText, pGlobalTypes, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, -1, , , , sNewChain) Then
			ElseIf ContainsIn(tbi->TypeName, ItemText, pGlobalEnums, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, -1, , , , sNewChain) Then
			ElseIf ContainsIn(tbi->TypeName, ItemText, pGlobalNamespaces, pFiles, pFileLines, bLocal, bAll, TypesOnly, te, -1, , , , sNewChain) Then
			End If
		End If
		If te > 0 Then Return True Else Return False
	End Function
	
	Function GetFromConstructionBlock(cb As ConstructionBlock Ptr, ByRef Text As String, z As Integer, TypesOnly As Boolean = False) As TypeElement Ptr
		If cb = 0 Then Return 0
		If TypesOnly Then
			Var tIndexT = cb->Types.IndexOf(Text)
			Var tIndexE = cb->Enums.IndexOf(Text)
			If tIndexT <> -1 Then
				Dim te As TypeElement Ptr = cb->Types.Object(tIndexT)
				If (te->StartLine <= z) OrElse te->ElementType = E_LineLabel Then
					Return te
				End If
			ElseIf tIndexE <> -1 Then
				Dim te As TypeElement Ptr = cb->Enums.Object(tIndexE)
				If (te->StartLine <= z) OrElse te->ElementType = E_LineLabel Then
					Return te
				End If
			ElseIf cb->Construction Then
				tIndexT = cb->Construction->Types.IndexOf(Text)
				tIndexE = cb->Construction->Enums.IndexOf(Text)
				If tIndexT <> -1 Then
					Dim te As TypeElement Ptr = cb->Construction->Types.Object(tIndexT)
					If (te->StartLine <= z) OrElse te->ElementType = E_LineLabel Then
						Return te
					End If
				ElseIf tIndexE <> -1 Then
					Dim te As TypeElement Ptr = cb->Construction->Enums.Object(tIndexE)
					If (te->StartLine <= z) OrElse te->ElementType = E_LineLabel Then
						Return te
					End If
				End If
			End If
		Else
			Var tIndex = cb->Elements.IndexOf(Text)
			If tIndex <> -1 Then
				Dim te As TypeElement Ptr = cb->Elements.Object(tIndex)
				If (te->StartLine <= z) OrElse te->ElementType = E_LineLabel Then
					Return te
				End If
			ElseIf cb->Construction Then
				tIndex = cb->Construction->Elements.IndexOf(Text)
				If tIndex <> -1 Then
					Dim te As TypeElement Ptr = cb->Construction->Elements.Object(tIndex)
					If (te->StartLine <= z) OrElse te->ElementType = E_LineLabel Then
						Return te
					End If
				End If
			End If
		End If
		Return GetFromConstructionBlock(cb->InConstructionBlock, Text, z, TypesOnly)
	End Function
	
	Function EditControlContent.GetTypeFromValue(ByRef Value As String, iSelEndLine As Integer, ByRef teCur As TypeElement Ptr = 0, ByRef teOld As TypeElement Ptr = 0) As String
		Dim As TypeElement Ptr Oldte, OldTypete
		If Value = "" Then Return ""
		Dim As String sTemp
		If (StartsWith(LCase(Value), "cast(") OrElse StartsWith(LCase(Value), "@cast(") OrElse StartsWith(LCase(Value), "*cast(") OrElse StartsWith(LCase(Value), "(*cast(")) AndAlso EndsWith(LCase(Value), ")") Then
			Var Pos1 = InStr(2, Value, "(")
			Var Pos2 = InStr(Value, ",")
			If Pos2 > 0 Then
				sTemp = WithoutPointers(Trim(Mid(Value, Pos1 + 1, Pos2 - Pos1 - 1)))
			End If
		ElseIf StartsWith(LCase(Value), "new_(") OrElse StartsWith(LCase(Value), "_new(") Then
			Var Pos1 = InStr(Value, "(")
			Var Pos2 = InStr(Value, ")")
			If Pos2 > 0 Then
				sTemp = Trim(Mid(Value, Pos1 + 1, Pos2 - Pos1 - 1))
			End If
		Else
			Dim As String TypeName
			Dim As Integer j, iCount
			Dim As String ch
			Dim As Boolean b
			For i As Integer = Len(Value) To 1 Step -1
				ch = Chr(Value[i - 1]) 'Mid(Value, i, 1)
				If ch = ")" Then
					iCount += 1
					b = True
				ElseIf b AndAlso ch = "(" Then
					iCount -= 1
					If iCount = 0 Then b = False
				ElseIf Not b Then
					If IsArg(Asc(ch)) Then
						sTemp = ch & sTemp
					ElseIf sTemp <> "" Then
						If ch = "." Then
							If Trim(..Left(Value, i - 1)) = "" Then
								Dim As String OldTypeName
								TypeName = GetLeftArgTypeName(iSelEndLine, 0, teOld, Oldte, OldTypete, OldTypeName, , )
							Else
								TypeName = GetTypeFromValue(..Left(Value, i - 1), iSelEndLine, teOld, Oldte)
							End If
						ElseIf ch = ">" AndAlso i > 0 AndAlso Mid(Value, i - 1, 1) = "-" Then
							TypeName = GetTypeFromValue(..Left(Value, i - 2), iSelEndLine, teOld, Oldte)
						End If
						Exit For
					Else
						Exit For
					End If
				End If
			Next
			Dim As String TypeNameFromLine
			Var teC = Cast(EditControlLine Ptr, Lines.Item(iSelEndLine))->InConstruction
			If teC > 0 Then
				TypeNameFromLine = teC->OwnerTypeName
				'Var Pos1 = InStr(teC->FullName, ".")
				'If Pos1 > 0 Then
				'	TypeNameFromLine = ..Left(teC->FullName, Pos1 - 1)
				'Else
				'	TypeNameFromLine = teC->Name
				'End If
				If CInt(LCase(sTemp) = "this") Then
					sTemp = TypeNameFromLine
				End If
			End If
			Dim As EditControlLine Ptr ECLine = Lines.Item(iSelEndLine)
			Dim As WStringList Ptr pFiles
			Dim As IntegerList Ptr pFileLines
			If ECLine Then
				pFiles = ECLine->FileList
				pFileLines = ECLine->FileListLines
			End If
			Dim As TypeElement Ptr te, te1
			Dim As Integer Pos1
			Dim As Integer Idx = -1
			If TypeName <> "" Then
				If ContainsIn(TypeName, sTemp, @Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teOld) Then
				ElseIf ContainsIn(TypeName, sTemp, @Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teOld) Then
				ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Types, pFiles, pFileLines, True, , , te, iSelEndLine, @Oldte->Types, teOld) Then
				ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Enums, pFiles, pFileLines, True, , , te, iSelEndLine, @Oldte->Enums, teOld) Then
				ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Types, pFiles, pFileLines, True, , , te, , , teOld) Then
				ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Enums, pFiles, pFileLines, True, , , te, , , teOld) Then
				ElseIf ContainsIn(TypeName, sTemp, pComps, pFiles, pFileLines, True, , , te, , , teOld) Then
				ElseIf ContainsIn(TypeName, sTemp, pGlobalTypes, pFiles, pFileLines, True, , , te, , , teOld) Then
				ElseIf ContainsIn(TypeName, sTemp, pGlobalEnums, pFiles, pFileLines, True, , , te, , , teOld) Then
				End If
			Else
				If ECLine AndAlso ECLine->InConstructionBlock Then
					te = GetFromConstructionBlock(ECLine->InConstructionBlock, sTemp, iSelEndLine)
					If te Then
						If te->TypeName = "" AndAlso te->Value <> "" Then
							Return GetTypeFromValue(te->Value, iSelEndLine)
						Else
							teCur = te
							Return te->TypeName
						End If
					End If
				End If
				te1 = teC
				If teC > 0 Then TypeName = TypeNameFromLine
				If te1 <> 0 AndAlso te1->Elements.Contains(sTemp, , , , Idx) AndAlso Cast(TypeElement Ptr, te1->Elements.Object(Idx))->StartLine <= iSelEndLine Then
					te = te1->Elements.Object(Idx)
				ElseIf Procedures.Contains(sTemp, , , , Idx) AndAlso Cast(TypeElement Ptr, Procedures.Object(Idx))->StartLine <= iSelEndLine Then
					te = Procedures.Object(Idx)
				ElseIf Args.Contains(sTemp, , , , Idx) AndAlso Cast(TypeElement Ptr, Args.Object(Idx))->StartLine <= iSelEndLine Then
					te = Args.Object(Idx)
				ElseIf Types.Contains(sTemp, , , , Idx) AndAlso Cast(TypeElement Ptr, Types.Object(Idx))->StartLine <= iSelEndLine Then
					te = Types.Object(Idx)
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Functions, sTemp, Idx, pFiles, pFileLines) Then
					te = Globals->Functions.Object(Idx)
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Args, sTemp, Idx, pFiles, pFileLines) Then
					te = Globals->Args.Object(Idx)
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Types, sTemp, Idx, pFiles, pFileLines) Then
					te = Globals->Types.Object(Idx)
				ElseIf ContainsInListFiles(pGlobalFunctions, sTemp, Idx, pFiles, pFileLines) Then
					te = pGlobalFunctions->Object(Idx)
				ElseIf ContainsInListFiles(pGlobalArgs, sTemp, Idx, pFiles, pFileLines) Then
					te = pGlobalArgs->Object(Idx)
				ElseIf ContainsInListFiles(pComps, sTemp, Idx, pFiles, pFileLines) Then
					te = pComps->Object(Idx)
				ElseIf ContainsInListFiles(pGlobalTypes, sTemp, Idx, pFiles, pFileLines) Then
					te = pGlobalTypes->Object(Idx)
				ElseIf TypeName <> "" Then
					If ContainsIn(TypeName, sTemp, @Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teOld) Then
					ElseIf ContainsIn(TypeName, sTemp, @Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teOld) Then
					ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Types, pFiles, pFileLines, True, , , te, iSelEndLine, @Oldte->Types, teOld) Then
					ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Enums, pFiles, pFileLines, True, , , te, iSelEndLine, @Oldte->Enums, teOld) Then
					ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Types, pFiles, pFileLines, True, , , te, , , teOld) Then
					ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Enums, pFiles, pFileLines, True, , , te, , , teOld) Then
					ElseIf ContainsIn(TypeName, sTemp, pComps, pFiles, pFileLines, True, , , te, , , teOld) Then
					ElseIf ContainsIn(TypeName, sTemp, pGlobalTypes, pFiles, pFileLines, True, , , te, , , teOld) Then
					ElseIf ContainsIn(TypeName, sTemp, pGlobalEnums, pFiles, pFileLines, True, , , te, , , teOld) Then
					End If
				End If
			End If
			If te > 0 Then
				sTemp = te->TypeName
				If te->ElementType = E_Namespace OrElse te->ElementType = E_Type OrElse te->ElementType = E_TypeCopy OrElse te->ElementType = E_Union OrElse te->ElementType = E_Enum Then
					sTemp = te->Name
				End If
				If sTemp = "" AndAlso te->Value <> "" AndAlso te->Value <> Value Then
					sTemp = GetTypeFromValue(te->Value, iSelEndLine, , teOld)
				End If
			End If
			teCur = te
		End If
		Return sTemp
	End Function
	
	Function EditControlContent.GetLeftArgTypeName(iSelEndLine As Integer, iSelEndChar As Integer, ByRef teEnum As TypeElement Ptr = 0, ByRef teEnumOld As TypeElement Ptr = 0, ByRef teTypeOld As TypeElement Ptr = 0, ByRef OldTypeName As String = "", ByRef bTypes As Boolean = False, ByRef bWithoutWith As Boolean = False) As String
		Dim As String sTemp, sTemp2, TypeName, sOldTypeName, BaseTypeName
		Dim sLine As WString Ptr
		Dim As TypeElement Ptr Oldte, OldTypete
		Dim As Integer j, iCount, Pos1
		Dim As String ch
		Dim As Boolean b, OneDot, TwoDots, bArg, bArgEnded
		For j = iSelEndLine To 0 Step -1
			sLine = Cast(EditControlLine Ptr, Lines.Item(j))->Text
			If j < iSelEndLine AndAlso Not EndsWith(RTrim(*sLine, Any !"\t "), " _") Then Exit For
			For i As Integer = IIf(j = iSelEndLine, Min(Len(RTrim(*sLine, Any !"\t ")), iSelEndChar), Len(RTrim(*sLine, Any !"\t "))) To 1 Step -1
				ch = Chr((*sLine)[i - 1])
				If ch = ")" OrElse ch = "]" Then
					iCount += 1
					b = True
				ElseIf CInt(b) AndAlso CInt(ch = "(" OrElse ch = "[") Then
					iCount -= 1
					If iCount = 0 Then b = False
				ElseIf Not b Then
					If IsArg(Asc(ch)) Then 'AndAlso Not bArgEnded Then
						sTemp = ch & sTemp
						bArg = True
						'ElseIf (ch = " " OrElse ch = !"\t") Then
						'	If bArg Then bArgEnded = True
						'	Continue For
					ElseIf sTemp <> "" Then
						If ch = "." Then
							If i > 0 AndAlso Mid(*sLine, i - 1, 1) = "." Then
								TwoDots = True
							Else
								OneDot = True
								TypeName = GetLeftArgTypeName(j, i - 1, teEnumOld, , Oldte, sOldTypeName, bTypes, bWithoutWith)
							End If
						ElseIf ch = ">" AndAlso i > 0 AndAlso Mid(*sLine, i - 1, 1) = "-" Then
							OneDot = True
							TypeName = GetLeftArgTypeName(j, i - 2, teEnumOld, , Oldte, sOldTypeName, bTypes)
						ElseIf CBool(CBool(ch = " ") OrElse CBool(ch = !"\t")) AndAlso CBool(i > 0) AndAlso EndsWith(RTrim(LCase(..Left(*sLine, i - 1)), Any "\t "), " as") Then
							bTypes = True
						End If
						Exit For, For
					Else
						Exit For, For
					End If
				End If
				sTemp2 = ch & sTemp2
			Next
		Next
		If StartsWith(LCase(sTemp2), "cast") Then
			Return GetTypeFromValue(sTemp2, iSelEndLine)
		End If
		If CInt(sTemp = "") AndAlso CInt(StartsWith(sTemp2, "(")) AndAlso CInt(EndsWith(sTemp2, ")")) Then
			Return GetTypeFromValue(..Left(sTemp2, Len(sTemp2) - 1), iSelEndLine)
		ElseIf sTemp = "" AndAlso sTemp2 = "" Then
			'			If Cast(EditControlLine Ptr, Content.Lines.Items[j])->InWithConstruction = WithOldI Then
			'				teEnum = WithTeEnumOld
			'				Return WithOldTypeName
			'			End If
			Var WithCount = 1
			Dim As EditControlLine Ptr ECLine
			For i As Integer = j - 1 To 0 Step -1
				ECLine = Lines.Items[i]
				'With can be opened in more than one branch of #if: the compiled one
				If ECLine->NotCompiled AndAlso Not Cast(EditControlLine Ptr, Lines.Item(iSelEndLine))->NotCompiled Then Continue For
				If ECLine->ConstructionIndex > C_P_Region Then
					bWithoutWith = True
					Return ""
				ElseIf ECLine->ConstructionIndex = C_With Then
					If ECLine->ConstructionPart = 2 Then
						WithCount += 1
					ElseIf ECLine->ConstructionPart = 0 Then
						WithCount -= 1
						If WithCount < 0 Then
							bWithoutWith = True
							Return ""
						ElseIf WithCount = 0 Then
							Pos1 = InStr(*ECLine->Text, "'")
							If Pos1 Then
								Pos1 -= Len(Left(*ECLine->Text, Pos1 - 1)) - Len(RTrim(Left(*ECLine->Text, Pos1 - 1), Any !"\t "))
							Else
								Pos1 = Len(*ECLine->Text) + 1
							End If
							TypeName = GetLeftArgTypeName(i, Pos1 - 1, teEnumOld, , OldTypete, sOldTypeName, bTypes)
							WithOldI = i
							WithOldTypeName = TypeName
							WithTeEnumOld = teEnumOld
							teEnum = teEnumOld
							Return TypeName
						End If
					End If
				End If
			Next
		End If
		Dim As String TypeNameFromLine
		Dim teC As TypeElement Ptr = Cast(EditControlLine Ptr, Lines.Item(iSelEndLine))->InConstruction
		If teC > 0 Then
			TypeNameFromLine = teC->OwnerTypeName
			'Var Pos1 = InStr(teC->FullName, ".")
			'Var Pos2 = InStr(teC->DisplayName, "[")
			'If Pos1 > 0 Then
			'	TypeNameFromLine = Trim(..Left(teC->FullName, Pos1 - 1), Any !"\t ")
			'ElseIf Pos2 > 0 Then
			'	TypeNameFromLine = Trim(..Left(teC->DisplayName, Pos2 - 1), Any !"\t ")
			'Else
			'	TypeNameFromLine = teC->Name
			'End If
			If CInt(LCase(sTemp) = "this") Then
				teEnum = teC
				Return TypeNameFromLine
			End If
		End If
		Var Idx = -1
		Dim As TypeElement Ptr te, te1, te2
		Dim As String InCondition
		Dim As EditControlLine Ptr ECLine = Lines.Item(iSelEndLine)
		Dim As WStringList Ptr pFiles
		Dim As IntegerList Ptr pFileLines
		If ECLine Then
			pFiles = ECLine->FileList
			pFileLines = ECLine->FileListLines
			InCondition = ECLine->InCondition
			For i As Integer = 0 To ECLine->Args.Count - 1
				te2 = ECLine->Args.Item(i)
				If te2->Elements.Contains(sTemp, , , , Idx) Then
					te = te2->Elements.Object(Idx)
					teEnum = te
					teEnumOld = te2
					Return te->TypeName
				End If
			Next
		End If
		If TypeName <> "" Then
			If LCase(sTemp) = "base" Then
				If Types.Contains(TypeName, , , , Idx) AndAlso Cast(TypeElement Ptr, Types.Object(Idx))->StartLine <= iSelEndLine Then
					te2 = Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf CBool(ECLine <> 0) AndAlso CBool(ECLine->InConstructionBlock <> 0) AndAlso ECLine->InConstructionBlock->Types.Contains(TypeName, , , , Idx) AndAlso Cast(TypeElement Ptr, ECLine->InConstructionBlock->Types.Object(Idx))->StartLine <= iSelEndLine Then
					te2 = ECLine->InConstructionBlock->Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf CBool(ECLine <> 0) AndAlso CBool(ECLine->InConstructionBlock <> 0) AndAlso CBool(ECLine->InConstructionBlock->Construction <> 0) AndAlso ECLine->InConstructionBlock->Construction->Types.Contains(TypeName, , , , Idx) AndAlso Cast(TypeElement Ptr, ECLine->InConstructionBlock->Construction->Types.Object(Idx))->StartLine <= iSelEndLine Then
					te2 = ECLine->InConstructionBlock->Construction->Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf (Oldte <> 0) AndAlso Oldte->Types.Contains(TypeName, , , , Idx) Then
					te2 = Oldte->Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Types, TypeName, Idx, pFiles, pFileLines) Then
					te2 = Globals->Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf ContainsInListFiles(pComps, TypeName, Idx, pFiles, pFileLines) Then
					te2 = pComps->Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf ContainsInListFiles(pGlobalTypes, TypeName, Idx, pFiles, pFileLines) Then
					te2 = pGlobalTypes->Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				End If
				If BaseTypeName <> "" Then
					If Types.Contains(BaseTypeName, , , , Idx) AndAlso Cast(TypeElement Ptr, Types.Object(Idx))->StartLine <= iSelEndLine Then
						teEnum = Types.Object(Idx)
					ElseIf (Oldte <> 0) AndAlso Oldte->Types.Contains(BaseTypeName, , , , Idx) Then
						te2 = Oldte->Types.Object(Idx)
						If te2 <> 0 Then BaseTypeName = te2->TypeName
					ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Types, BaseTypeName, Idx, pFiles, pFileLines) Then
						teEnum = Globals->Types.Object(Idx)
					ElseIf ContainsInListFiles(pComps, BaseTypeName, Idx, pFiles, pFileLines) Then
						teEnum = pComps->Object(Idx)
					ElseIf ContainsInListFiles(pGlobalTypes, BaseTypeName, Idx, pFiles, pFileLines) Then
						teEnum = pGlobalTypes->Object(Idx)
					End If
					teEnumOld = 0
					OldTypeName = ""
					Return BaseTypeName
				End If
			End If
			If ContainsIn(TypeName, sTemp, @Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
			ElseIf ContainsIn(TypeName, sTemp, @Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
			ElseIf ContainsIn(TypeName, sTemp, @Namespaces, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
			ElseIf (ECLine <> 0) AndAlso (ECLine->InConstructionBlock <> 0) AndAlso CInt(ContainsIn(TypeName, sTemp, @ECLine->InConstructionBlock->Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld, False)) Then
			ElseIf (ECLine <> 0) AndAlso (ECLine->InConstructionBlock <> 0) AndAlso CInt(ContainsIn(TypeName, sTemp, @ECLine->InConstructionBlock->Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld, False)) Then
			ElseIf (ECLine <> 0) AndAlso (ECLine->InConstructionBlock <> 0) AndAlso (ECLine->InConstructionBlock->Construction <> 0) AndAlso CInt(ContainsIn(TypeName, sTemp, @ECLine->InConstructionBlock->Construction->Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld, False) ) Then
			ElseIf (ECLine <> 0) AndAlso (ECLine->InConstructionBlock <> 0) AndAlso (ECLine->InConstructionBlock->Construction <> 0) AndAlso CInt(ContainsIn(TypeName, sTemp, @ECLine->InConstructionBlock->Construction->Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld, False)) Then
			ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Types, pFiles, pFileLines, True, , , te, iSelEndLine, @Oldte->Types, teEnumOld) Then
			ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Enums, pFiles, pFileLines, True, , , te, iSelEndLine, @Oldte->Enums, teEnumOld) Then
			ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
			ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
			ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Namespaces, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
			ElseIf ContainsIn(TypeName, sTemp, pComps, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
			ElseIf ContainsIn(TypeName, sTemp, pGlobalTypes, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
			ElseIf ContainsIn(TypeName, sTemp, pGlobalEnums, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
			ElseIf ContainsIn(TypeName, sTemp, pGlobalNamespaces, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
			End If
			If te Then
				OldTypeName = TypeName
			End If
		Else
			te1 = teC
			If teC > 0 Then TypeName = TypeNameFromLine
			If LCase(sTemp) = "this" Then
				Return TypeName
			ElseIf LCase(sTemp) = "base" Then
				If Types.Contains(TypeName, , , , Idx) AndAlso Cast(TypeElement Ptr, Types.Object(Idx))->StartLine <= iSelEndLine Then
					te2 = Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf (Oldte <> 0) AndAlso Oldte->Types.Contains(TypeName, , , , Idx) Then
					te2 = Oldte->Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Types, TypeName, Idx, pFiles, pFileLines) Then
					te2 = Globals->Types.Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf ContainsInListFiles(pComps, TypeName, Idx, pFiles, pFileLines) Then
					te2 = pComps->Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				ElseIf ContainsInListFiles(pGlobalTypes, TypeName, Idx, pFiles, pFileLines) Then
					te2 = pGlobalTypes->Object(Idx)
					If te2 <> 0 Then BaseTypeName = te2->TypeName
				End If
				If BaseTypeName <> "" Then
					If Types.Contains(BaseTypeName, , , , Idx) AndAlso Cast(TypeElement Ptr, Types.Object(Idx))->StartLine <= iSelEndLine Then
						teEnum = Types.Object(Idx)
					ElseIf (Oldte <> 0) AndAlso Oldte->Types.Contains(BaseTypeName, , , , Idx) Then
						teEnum = Oldte->Types.Object(Idx)
					ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Types, BaseTypeName, Idx, pFiles, pFileLines) Then
						teEnum = Globals->Types.Object(Idx)
					ElseIf ContainsInListFiles(pComps, BaseTypeName, Idx, pFiles, pFileLines) Then
						teEnum = pComps->Object(Idx)
					ElseIf ContainsInListFiles(pGlobalTypes, BaseTypeName, Idx, pFiles, pFileLines) Then
						teEnum = pGlobalTypes->Object(Idx)
					End If
					teEnumOld = 0
					OldTypeName = ""
					Return BaseTypeName
				End If
			End If
			Var tIndex = -1
			If (Not TwoDots) AndAlso tIndex = -1 AndAlso teC > 0 AndAlso teC->StartLine <> iSelEndLine Then 'AndAlso LCase(OldMatn) <> "as"
				Var tIndex = teC->Elements.IndexOf(LCase(sTemp))
				If tIndex <> -1 Then
					Var pkeywords = @teC->Elements
					teEnum = pkeywords->Object(tIndex)
					teEnumOld = teC
					OldTypeName = "" 'teC->DisplayName
					sTemp = teEnum->TypeName
					If teEnum->ElementType = E_Namespace OrElse teEnum->ElementType = E_Type OrElse teEnum->ElementType = E_TypeCopy OrElse teEnum->ElementType = E_Union OrElse teEnum->ElementType = E_Enum Then
						sTemp = teEnum->Name
						teTypeOld = teEnumOld
					End If
					If sTemp = "" AndAlso teEnum->Value <> "" Then
						sTemp = GetTypeFromValue(teEnum->Value, iSelEndLine)
					End If
					Return sTemp
				Else
					TypeName = teC->OwnerTypeName
					'Pos1 = InStr(TypeName, ".")
					'If CBool(Pos1 > 0) OrElse EndsWith(teC->DisplayName, "[Constructor]") OrElse EndsWith(teC->DisplayName, "[Destructor]") Then
					If Len(TypeName) > 0 Then
						'If Pos1 > 0 Then
						'	TypeName = ..Left(TypeName, Pos1 - 1)
						'Else
						'	TypeName = teC->Name
						'End If
						If ContainsIn(TypeName, sTemp, @Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
						ElseIf ContainsIn(TypeName, sTemp, @Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
						ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Types, pFiles, pFileLines, True, , , te, , @Oldte->Types, teEnumOld) Then
						ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Enums, pFiles, pFileLines, True, , , te, , @Oldte->Enums, teEnumOld) Then
						ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Types, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
						ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Enums, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
						ElseIf ContainsIn(TypeName, sTemp, pComps, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
						ElseIf ContainsIn(TypeName, sTemp, pGlobalTypes, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
						ElseIf ContainsIn(TypeName, sTemp, pGlobalEnums, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
						End If
						If te > 0 Then
							tIndex = 0
							teEnum = te
							'teEnumOld = teC
							OldTypeName = TypeName
							sTemp = teEnum->TypeName
							If teEnum->ElementType = E_Namespace OrElse teEnum->ElementType = E_Type OrElse teEnum->ElementType = E_TypeCopy OrElse teEnum->ElementType = E_Union OrElse teEnum->ElementType = E_Enum Then
								sTemp = teEnum->Name
								teTypeOld = teEnumOld
							End If
							Return sTemp
						End If
					End If
				End If
			End If
			If tIndex = -1 Then
				If ECLine->InConstructionBlock Then
					te = GetFromConstructionBlock(ECLine->InConstructionBlock, sTemp, iSelEndLine)
					If te Then
						If te->TypeName = "" AndAlso te->Value <> "" Then
							Return GetTypeFromValue(te->Value, iSelEndLine)
						Else
							teEnum = te
							teEnumOld = 0
							OldTypeName = "" 'teC->DisplayName
							sTemp = teEnum->TypeName
							If teEnum->ElementType = E_Namespace OrElse teEnum->ElementType = E_Type OrElse teEnum->ElementType = E_TypeCopy OrElse teEnum->ElementType = E_Union OrElse teEnum->ElementType = E_Enum Then
								sTemp = teEnum->Name
							End If
							Return sTemp
						End If
					End If
				End If
				If te1 <> 0 AndAlso te1->Elements.Contains(sTemp, , , , Idx) AndAlso Cast(TypeElement Ptr, te1->Elements.Object(Idx))->StartLine <= iSelEndLine Then
					te = te1->Elements.Object(Idx)
				ElseIf Procedures.Contains(sTemp, , , , Idx) AndAlso Cast(TypeElement Ptr, Procedures.Object(Idx))->StartLine <= iSelEndLine Then
					te = Procedures.Object(Idx)
				ElseIf ContainsInList(Args, sTemp, iSelEndLine, InCondition, Idx) Then
					te = Args.Object(Idx)
				ElseIf Namespaces.Contains(sTemp, , , , Idx) AndAlso Cast(TypeElement Ptr, Namespaces.Object(Idx))->StartLine <= iSelEndLine Then
					te = Namespaces.Object(Idx)
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Functions, sTemp, Idx, pFiles, pFileLines) Then
					te = Globals->Functions.Object(Idx)
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Args, sTemp, Idx, pFiles, pFileLines) Then
					te = Globals->Args.Object(Idx)
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Types, sTemp, Idx, pFiles, pFileLines) Then
					te = Globals->Types.Object(Idx)
				ElseIf (Globals <> 0) AndAlso ContainsInListFiles(@Globals->Namespaces, sTemp, Idx, pFiles, pFileLines) Then
					te = Globals->Namespaces.Object(Idx)
				ElseIf ContainsInListFiles(pGlobalFunctions, sTemp, Idx, pFiles, pFileLines) Then
					te = pGlobalFunctions->Object(Idx)
				ElseIf ContainsInListFiles(pGlobalArgs, sTemp, Idx, pFiles, pFileLines) Then
					te = pGlobalArgs->Object(Idx)
				ElseIf ContainsInListFiles(pGlobalTypes, sTemp, Idx, pFiles, pFileLines) Then
					te = pGlobalTypes->Object(Idx)
				ElseIf ContainsInListFiles(pGlobalNamespaces, sTemp, Idx, pFiles, pFileLines) Then
					te = pGlobalNamespaces->Object(Idx)
				ElseIf TypeName <> "" Then
					If ContainsIn(TypeName, sTemp, @Types, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
					ElseIf ContainsIn(TypeName, sTemp, @Enums, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
					ElseIf ContainsIn(TypeName, sTemp, @Namespaces, pFiles, pFileLines, True, , , te, iSelEndLine, , teEnumOld) Then
					ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Types, pFiles, pFileLines, True, , , te, , @Oldte->Types, teEnumOld) Then
					ElseIf (Oldte <> 0) AndAlso ContainsIn(TypeName, sTemp, @Oldte->Enums, pFiles, pFileLines, True, , , te, , @Oldte->Enums, teEnumOld) Then
					ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Types, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
					ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Enums, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
					ElseIf (Globals <> 0) AndAlso ContainsIn(TypeName, sTemp, @Globals->Namespaces, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
					ElseIf ContainsIn(TypeName, sTemp, pComps, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
					ElseIf ContainsIn(TypeName, sTemp, pGlobalTypes, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
					ElseIf ContainsIn(TypeName, sTemp, pGlobalEnums, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
					ElseIf ContainsIn(TypeName, sTemp, pGlobalNamespaces, pFiles, pFileLines, True, , , te, , , teEnumOld) Then
					End If
					If te Then
						OldTypeName = TypeName
					End If
				End If
			End If
		End If
		If te <> 0 Then
			sTemp = te->TypeName
			If te->ElementType = E_Namespace OrElse te->ElementType = E_Type OrElse te->ElementType = E_TypeCopy OrElse te->ElementType = E_Union OrElse te->ElementType = E_Enum Then
				sTemp = te->Name
				teTypeOld = teEnumOld
			Else
				Pos1 = InStrRev(sTemp, ".")
				If Pos1 > 0 Then sTemp = GetTypeFromValue(sTemp, iSelEndLine, , teTypeOld) 'sTemp = Mid(sTemp, Pos1 + 1)
			End If
			If sTemp = "" AndAlso te->Value <> "" Then
				sTemp = GetTypeFromValue(te->Value, iSelEndLine, , teEnumOld)
			End If
		End If
		teEnum = te
		Return sTemp
	End Function
	
	Function EditControlContent.IndexOfInList(List As WStringOrStringList, ByRef Matn As String, SelEndLine As Integer, ByRef InCondition As String) As Integer
		Dim As Integer tIndex = List.IndexOf(Matn)
		If tIndex > -1 Then
			Dim As TypeElement Ptr te = List.Object(tIndex)
			For i As Integer = tIndex To List.Count - 1
				te = List.Object(i)
				If te->StartLine > SelEndLine Then Return -1
				If LCase(te->Name) <> LCase(Matn) Then Return -1
				If InCondition <> "" Then
					If (LCase(te->InCondition) = LCase("Not " & InCondition)) OrElse (LCase(InCondition) = LCase("Not " & te->InCondition)) Then Continue For
				End If
				Return i
			Next
		End If
		Return -1
	End Function
	
	Function EditControlContent.ContainsInList(List As WStringOrStringList, ByRef Matn As String, SelEndLine As Integer, ByRef InCondition As String, ByRef Index As Integer) As Boolean
		Index = IndexOfInList(List, Matn, SelEndLine, InCondition)
		Return Index <> -1
	End Function
	
	Function EditControlContent.IndexOfInListFiles(pList As WStringOrStringList Ptr, ByRef Matn As String, Files As WStringList Ptr, FileLines As IntegerList Ptr) As Integer
		If pList = 0 OrElse Files = 0 OrElse FileLines = 0 OrElse Trim(Matn, Any !"\t ") = "" Then Return -1
		Dim As Integer tIndex = pList->IndexOf(Matn)
		Var Idx = -1, iLine = -1, iNotCompiled = -1
		If tIndex > -1 Then
			Dim As TypeElement Ptr te = pList->Object(tIndex)
			If te->ElementType = E_Namespace Then Return tIndex
			For i As Integer = tIndex To pList->Count - 1
				te = pList->Object(i)
				If LCase(te->Name) <> LCase(Matn) Then Exit For
				If Not Files->Contains(te->FileName, , , , Idx) Then Continue For
				iLine = FileLines->Item(Idx)
				'The file is included only in a branch of #if that is not compiled (FileNotCompiled): another file is better
				If iLine = -2 Then
					If iNotCompiled = -1 Then iNotCompiled = i
					Continue For
				End If
				If iLine <> -1 AndAlso te->StartLine > iLine Then Continue For
				Return i
			Next
		End If
		Return iNotCompiled
	End Function
	
	Function EditControlContent.ContainsInListFiles(pList As WStringOrStringList Ptr, ByRef Matn As String, ByRef Index As Integer, Files As WStringList Ptr, FileLines As IntegerList Ptr) As Boolean
		Index = IndexOfInListFiles(pList, Matn, Files, FileLines)
		Return Index <> -1
	End Function
	
	Constructor EditControlContent
		Types.Sorted = True
		Enums.Sorted = True
		Functions.Sorted = True
		Procedures.Sorted = True
		TypeProcedures.Sorted = True
		Args.Sorted = True
		CheckedFiles.Sorted = True
	End Constructor
	
	Constructor GlobalTypeElements
		Namespaces.Sorted = True
		Types.Sorted = True
		Enums.Sorted = True
		Functions.Sorted = True
		TypeProcedures.Sorted = True
		Args.Sorted = True
	End Constructor
	
	#ifdef __USE_WINAPI__
		Sub FillPolygon(points() As D2D1_POINT_2F, ByVal pRT As ID2D1DeviceContext Ptr, ByVal brush As ID2D1Brush Ptr)
			Dim pGeometry As ID2D1PathGeometry Ptr
			If pD2D1Factory1->lpVtbl->CreatePathGeometry1(pD2D1Factory1, @pGeometry) = S_OK Then
				Dim pSink As ID2D1GeometrySink Ptr
				If pGeometry->lpVtbl->Open(pGeometry, @pSink) = S_OK Then
					Dim pD2DPoints As D2D1_POINT_2F Ptr
					Dim BeginD2DPoint As D2D1_POINT_2F
					BeginD2DPoint.x = points(0).x
					BeginD2DPoint.y = points(0).y
					pD2DPoints = _CAllocate((UBound(points) + 1) * SizeOf(D2D1_POINT_2F))
					For i As Integer = 0 To UBound(points)
						pD2DPoints[i].x = points(i).x
						pD2DPoints[i].y = points(i).y
					Next
					pSink->lpVtbl->BeginFigure(pSink, BeginD2DPoint, D2D1_FIGURE_BEGIN_FILLED)
					If UBound(points) >= 1 Then
						pSink->lpVtbl->AddLines(pSink, pD2DPoints, UBound(points) + 1)
					End If
					pSink->lpVtbl->EndFigure(pSink, D2D1_FIGURE_END_CLOSED)
					pSink->lpVtbl->Close(pSink)
					pSink->lpVtbl->Release(pSink)
					_Deallocate((pD2DPoints))
				End If
				pRT->lpVtbl->FillGeometry(pRT, Cast(ID2D1Geometry Ptr, pGeometry), brush, NULL)
				pGeometry->lpVtbl->Release(pGeometry)
			End If
		End Sub
	#endif
	
	Sub EditControl.PaintControlPriv(Full As Boolean = False, OnlyCursor As Boolean = False)
		'	On Error Goto ErrHandler
		#ifdef __USE_WINAPI__
			If OnlyCursor AndAlso pRenderTarget <> 0 Then
				pRenderTarget->lpVtbl->BeginDraw(pRenderTarget)
				pRenderTarget->lpVtbl->EndDraw(pRenderTarget, 0, 0)
				pp.DirtyRectsCount = 0
				pp.pDirtyRects = 0
				pp.pScrollRect = 0
				pp.pScrollOffset = 0
				pSwapChain->lpVtbl->Present1(pSwapChain, 1, 0, @pp)
				Exit Sub
			End If
		#endif
		Dim As Boolean bFull = Full
		If ShowHolidayFrame AndAlso WithFrame Then bFull = True
		bFull = True
		If FHoverTime <> CodeEditorHoverTime Then FHoverTime = CodeEditorHoverTime
		#ifdef __USE_GTK__
			If cr = 0 Then Exit Sub
			If CurrentFontSize <> EditorFontSize OrElse *CurrentFontName <> *EditorFontName Then
				This.Font.Name = *EditorFontName
				This.Font.Size = EditorFontSize
				FontSettings
			End If
		#else
			Dim As Boolean bFontChanged
			If pRenderTarget <> 0 AndAlso Not UseDirect2D Then
				ReleaseDirect2D
				KillTimer FHandle, 2
				Var b = Focused
				DestroyWindow(sbScrollBarvTop)
				DestroyWindow(sbScrollBarvBottom)
				DestroyWindow(sbScrollBarhLeft)
				DestroyWindow(sbScrollBarhRight)
				hwndTT = 0
				hwndTTDropDown = 0
				hwndTTMouseHover = 0
				Var pmnuCode = ContextMenu
				ContextMenu = 0
				RecreateWnd
				ContextMenu = pmnuCode
				Width = Width - 1
				Width = Width + 1
				SetScrollsInfo True
			ElseIf CBool(pRenderTarget = 0) AndAlso g_Direct2DEnabled AndAlso UseDirect2D AndAlso bPainted Then
				SetClientSize
				If Focused Then
					KillTimer FHandle, 2
					SetTimer FHandle, 2, BlinkTime, @EC_TimerProcBlink
				End If
			End If
			If CurrentFontSize <> EditorFontSize OrElse *CurrentFontName <> *EditorFontName Then
				This.Font.Name = *EditorFontName
				This.Font.Size = EditorFontSize
				FontSettings
				bFull = True
			End If
			If pRenderTarget = 0 Then
				hd = GetDC(FHandle)
				#ifdef __USE_WIN32_COMPAT__
					'Web and Android: the canvas is drawn at once in its paint, without a memory bitmap
					bufDC = hd
				#endif
				If bufDC = 0 Then
					bufDC = CreateCompatibleDC(hd)
					bufBMP = CreateCompatibleBitmap(hd, ScaleX(dwClientX), ScaleY(dwClientY))
					This.Canvas.Handle = bufDC
					This.Canvas.HandleSetted = True
					SelectObject(bufDC, This.Font.Handle)
					SelectObject(bufDC, bufBMP)
				ElseIf CBool(OlddwClientX <> dwClientX OrElse OlddwClientY <> dwClientY) AndAlso CBool(bufDC <> hd) Then
					DeleteDC bufDC
					DeleteObject bufBMP
					bufDC = CreateCompatibleDC(hd)
					bufBMP = CreateCompatibleBitmap(hd, ScaleX(dwClientX), ScaleY(dwClientY))
					This.Canvas.Handle = bufDC
					This.Canvas.HandleSetted = True
					SelectObject(bufDC, This.Font.Handle)
					SelectObject(bufDC, bufBMP)
				End If
				This.Canvas.Handle = bufDC
				This.Canvas.HandleSetted = True
			Else
				SelectObject(Canvas.Handle, This.Font.Handle)
			End If
			HideCaret(FHandle)
			If pRenderTarget <> 0 Then
				pRenderTarget->lpVtbl->BeginDraw(pRenderTarget)
			End If
		#endif
		GetSelection iSelStartLine, iSelEndLine, iSelStartChar, iSelEndChar
		iCount = 0
		BracketsStart = -1
		BracketsStartLine = -1
		BracketsEnd = -1
		BracketsEndLine = -1
		'WithOldI = -1
		If HighlightBrackets Then
			Symb = Mid(Lines(iSelEndLine), iSelEndChar + 1, 1)
			If InStr(OpenBrackets, Symb) Then
				iStartBS = iSelEndChar + 1
				iStartBE = iSelEndChar + 2
				SymbOpenBrackets = Symb
				SymbCloseBrackets = Mid(CloseBrackets, InStr(OpenBrackets, Symb), 1)
			ElseIf InStr(CloseBrackets, Symb) Then
				iStartBS = iSelEndChar
				iStartBE = iSelEndChar + 1
				SymbOpenBrackets = Mid(OpenBrackets, InStr(CloseBrackets, Symb), 1)
				SymbCloseBrackets = Symb
			ElseIf InStr(CloseBrackets, Mid(Lines(iSelEndLine), iSelEndChar, 1)) Then
				iStartBS = iSelEndChar - 1
				iStartBE = iSelEndChar
				Symb = Mid(Lines(iSelEndLine), iSelEndChar, 1)
				SymbOpenBrackets = Mid(OpenBrackets, InStr(CloseBrackets, Symb), 1)
				SymbCloseBrackets = Symb
			Else
				iStartBS = iSelEndChar + 1
				iStartBE = iSelEndChar + 1
				SymbOpenBrackets = ""
				SymbCloseBrackets = ""
			End If
			bFinded = False
			For j As Integer = iSelEndLine To 0 Step -1
				BracketsLine = TextWithoutQuotesAndComments(Lines(j))
				For i As Integer = IIf(j = iSelEndLine, iStartBS, Len(BracketsLine)) To 1 Step -1
					Symb = Mid(BracketsLine, i, 1)
					If Symb = SymbOpenBrackets OrElse SymbOpenBrackets = "" AndAlso InStr(OpenBrackets, Symb) Then
						If iCount = 0 Then
							BracketsStart = i - 1
							BracketsStartLine = j
							SymbOpenBrackets = Symb
							SymbCloseBrackets = Mid(CloseBrackets, InStr(OpenBrackets, Symb), 1)
							bFinded = True
							Exit For
						Else
							iCount -= 1
						End If
					ElseIf Symb = SymbCloseBrackets OrElse SymbCloseBrackets = "" AndAlso InStr(CloseBrackets, Symb) Then
						iCount += 1
					End If
				Next
				If CInt(bFinded) OrElse CInt(j > 0 AndAlso Not EndsWith(Lines(j - 1), " _")) Then Exit For
			Next
			bFinded = False
			For j As Integer = iSelEndLine To Content.Lines.Count - 1
				BracketsLine = TextWithoutQuotesAndComments(Lines(j))
				For i As Integer = IIf(j = iSelEndLine, iStartBE, 1) To Len(BracketsLine)
					Symb = Mid(BracketsLine, i, 1)
					If Symb = SymbCloseBrackets OrElse SymbCloseBrackets = "" AndAlso InStr(CloseBrackets, Symb) Then
						If iCount = 0 Then
							BracketsEnd = i - 1
							BracketsEndLine = j
							SymbOpenBrackets = Mid(OpenBrackets, InStr(CloseBrackets, Symb), 1)
							SymbCloseBrackets = Symb
							bFinded = True
							Exit For
						Else
							iCount -= 1
						End If
					ElseIf Symb = SymbOpenBrackets OrElse SymbOpenBrackets = "" AndAlso InStr(OpenBrackets, Symb) Then
						iCount += 1
					End If
				Next
				If bFinded OrElse Not EndsWith(Lines(j), " _") Then Exit For
			Next
		End If
		If CInt(HighlightCurrentWord) AndAlso iSelStartLine = iSelEndLine AndAlso iSelStartChar = iSelEndChar Then CurWord = GetWordAtCursor Else CurWord = ""
		For zz As Integer = 0 To 1
			Dim As Integer HScrollPos, VScrollPos, CodePaneX, CodePaneY
			If CBool(zz = 0) AndAlso (Not bDividedX) AndAlso (Not bDividedY) Then
				Continue For
			End If
			HScrollPos = IIf(bDividedX AndAlso zz = 0, HScrollPosLeft, HScrollPosRight)
			VScrollPos = IIf(zz = 0, VScrollPosTop, VScrollPosBottom)
			If zz = 1 Then
				If bDividedY Then
					CodePaneY = iDividedY + 7
				ElseIf bDividedX Then
					CodePaneX = iDividedX + 7
				End If
			End If
			iC = 0
			vlc = Min(LinesCount, VScrollPos + VisibleLinesCount(zz) + 2)
			vlc1 = VisibleLinesCount(zz)
			IzohBoshi = 0
			QavsBoshi = 0
			MatnBoshi = 0
			Matn = ""
			#ifdef __USE_GTK__
				Dim As Double iRED, iGREEN, iBLUE
				If bDividedY Then
					If zz = 0 Then
						#ifndef __USE_GTK2__
							cairo_rectangle (cr, ScaleX(LeftMargin), 0.0, ScaleX(gtk_widget_get_allocated_width (widget)), ScaleY(iDividedY), True)
						#else
							cairo_rectangle (cr, ScaleX(LeftMargin), 0.0, ScaleX(widget->allocation.Width), ScaleY(iDividedY), True)
						#endif
					Else
						#ifndef __USE_GTK2__
							cairo_rectangle (cr, ScaleX(LeftMargin), ScaleY(iDividedY + 7), ScaleX(gtk_widget_get_allocated_width (widget)), ScaleY(gtk_widget_get_allocated_height(widget)), True)
						#else
							cairo_rectangle (cr, ScaleX(LeftMargin), ScaleY(iDividedY + 7), ScaleX(widget->allocation.Width), ScaleY(widget->allocation.Height), True)
						#endif
					End If
				ElseIf bDividedX Then
					If zz = 0 Then
						#ifndef __USE_GTK2__
							cairo_rectangle (cr, ScaleX(LeftMargin), 0, ScaleX(iDividedX), ScaleY(gtk_widget_get_allocated_height(widget)), True)
						#else
							cairo_rectangle (cr, ScaleX(LeftMargin), 0, ScaleX(iDividedX), ScaleY(widget->allocation.Height), True)
						#endif
					Else
						#ifndef __USE_GTK2__
							cairo_rectangle (cr, ScaleX(iDividedX + 7 + LeftMargin), 0, ScaleX(gtk_widget_get_allocated_width (widget)), ScaleY(gtk_widget_get_allocated_height(widget)), True)
						#else
							cairo_rectangle (cr, ScaleX(iDividedX + 7 + LeftMargin), 0, ScaleX(widget->allocation.Width), ScaleY(widget->allocation.Height), True)
						#endif
					End If
				Else
					#ifndef __USE_GTK2__
						cairo_rectangle (cr, ScaleX(LeftMargin), 0.0, ScaleX(gtk_widget_get_allocated_width (widget)), ScaleY(gtk_widget_get_allocated_height (widget)), True)
					#else
						cairo_rectangle (cr, ScaleX(LeftMargin), 0.0, ScaleX(widget->allocation.Width), ScaleY(widget->allocation.height), True)
					#endif
				End If
				cairo_set_source_rgb(cr, NormalText.BackgroundRed, NormalText.BackgroundGreen, NormalText.BackgroundBlue)
				cairo_fill (cr)
			#else
				'			This.Canvas.Font.Name = *EditorFontName
				'			This.Canvas.Font.Size = EditorFontSize
				If pRenderTarget = 0 Then
					This.Canvas.Brush.Color = NormalText.Background
					This.Canvas.Pen.Color = FoldLines.Foreground
				Else
					Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(FoldLines.ForegroundRed, FoldLines.ForegroundGreen, FoldLines.ForegroundBlue, 1.0)
					If pBrushForeground = 0 Then
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
					Else
						pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
					End If
					Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(NormalText.BackgroundRed, NormalText.BackgroundGreen, NormalText.BackgroundBlue, 1.0)
					If pBrushBackground= 0 Then
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
					Else
						pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
					End If
				End If
				If bDividedY Then
					If zz = 0 Then
						SetRect(@rc, ScaleX(LeftMargin), 0, ScaleX(dwClientX), ScaleY(iDividedY))
					Else
						SetRect(@rc, ScaleX(LeftMargin), ScaleY(iDividedY + 7), ScaleX(dwClientX), ScaleY(dwClientY))
					End If
				ElseIf bDividedX Then
					If zz = 0 Then
						SetRect(@rc, ScaleX(LeftMargin), 0, ScaleX(iDividedX), ScaleY(dwClientY))
					Else
						SetRect(@rc, ScaleX(iDividedX + 7 + LeftMargin), 0, ScaleX(dwClientX), ScaleY(dwClientY))
					End If
				Else
					SetRect(@rc, ScaleX(LeftMargin), 0, ScaleX(dwClientX), ScaleY(dwClientY))
				End If
				If bFull OrElse OlddwClientX <> dwClientX OrElse OlddwClientY <> dwClientY OrElse OldPaintedVScrollPos(zz) <> VScrollPos OrElse OldPaintedHScrollPos(zz) <> HScrollPos OrElse iOldDivideY <> iDivideY OrElse iOldDividedY <> iDividedY OrElse iOldDivideX <> iDivideX OrElse iOldDividedX <> iDividedX OrElse CInt(bOldDividedX <> bDividedX) OrElse CInt(bOldDividedY <> bDividedY) Then
					If pRenderTarget = 0 Then
						FillRect bufDC, @rc, This.Canvas.Brush.Handle
					Else
						pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
					End If
				End If
			#endif
			i = -1
			Var OldI = i
			If VScrollPos > 0 AndAlso VScrollPos <= Content.Lines.Count Then iC = Cast(EditControlLine Ptr, Content.Lines.Items[VScrollPos - 1])->CommentIndex
			CollapseIndex = 0
			OldCollapseIndex = 0
			'ChangeCase = False
			OldMatnLCase = ""
			If ShowHolidayFrame AndAlso WithFrame AndAlso HolidayFrame->Handle <> 0 Then
				Dim As Integer FrameOpacity = Max(1, Min(100, HolidayFrameOpacity))
				#ifdef __USE_WINAPI__
					If pRenderTarget <> 0 Then
						Dim bmp As ID2D1Bitmap Ptr
						If Canvas.CreateD2DBitmapFromHBITMAP(pRenderTarget, HolidayFrame->Handle, bmp) = 0 Then
							Dim As BITMAP Bitmap01
							GetObject(HolidayFrame->Handle, SizeOf(Bitmap01), @Bitmap01)
							
							Dim destRect As D2D1_RECT_F
							destRect.left   = ScaleX(dwClientX - 10) - HolidayFrame->Width
							destRect.top    = 0
							destRect.right  = ScaleX(dwClientX - 10)
							destRect.bottom = HolidayFrame->Height
							
							pRenderTarget->lpVtbl->DrawBitmap(pRenderTarget, bmp, @destRect, FrameOpacity / 100, D2D1_BITMAP_INTERPOLATION_MODE_LINEAR, 0)
							'The bitmap is in the list of the bitmaps of Canvas (CreateD2DBitmapFromHBITMAP), Canvas releases it:
							'releasing it here made the next painting use the released bitmap (the crash on the first days of December)
						End If
					Else
						Canvas.DrawAlpha ScaleX(dwClientX - 10) - HolidayFrame->Width, 0, HolidayFrame->Width, HolidayFrame->Height, *HolidayFrame, FrameOpacity * 255 \ 100
					End If
				#elseif defined(__USE_GTK4__)
					'GTK4: the frame is in the context of this drawing (cr): Canvas drew it in the buffer of the widget
					'(mff_widget_begin_paint), over the text and in its old places
					Dim As Any Ptr OldCanvasHandle = Canvas.Handle
					Dim As Boolean OldHandleSetted = Canvas.HandleSetted
					Canvas.Handle = cr
					Canvas.HandleSetted = True
					Canvas.DrawAlpha ScaleX(dwClientX - 10) - HolidayFrame->Width, 0, HolidayFrame->Width, HolidayFrame->Height, *HolidayFrame, FrameOpacity * 255 \ 100
					Canvas.Handle = OldCanvasHandle
					Canvas.HandleSetted = OldHandleSetted
				#else
					Canvas.DrawAlpha ScaleX(dwClientX - 10) - HolidayFrame->Width, 0, HolidayFrame->Width, HolidayFrame->Height, *HolidayFrame, FrameOpacity * 255 \ 100
				#endif
			End If
			For z As Integer = 0 To Content.Lines.Count - 1
				FECLine = Content.Lines.Items[z]
				Dim As WStringList Ptr pFiles = FECLine->FileList
				Dim As IntegerList Ptr pFileLines = FECLine->FileListLines
				If z < Content.Lines.Count - 1 Then
					FECLineNext = Content.Lines.Items[z + 1]
				Else
					FECLineNext = 0
				End If
				For ii As Integer = 0 To FECLine->Statements.Count - 1
					FECStatement = FECLine->Statements.Items[ii]
					If FECStatement->ConstructionIndex >= 0 AndAlso Constructions(FECStatement->ConstructionIndex).Collapsible Then
						If FECStatement->ConstructionPart = 0 Then
							CollapseIndex += 1
						ElseIf FECStatement->ConstructionPart = 1 Then
							CollapseIndex -= FECStatement->ConstructionPartCount
						ElseIf FECStatement->ConstructionPart = 2 Then
							CollapseIndex = Max(0, CollapseIndex - 1 - FECStatement->ConstructionPartCount)
						End If
					End If
				Next ii
				If Not FECLine->Visible Then OldCollapseIndex = CollapseIndex: iC = FECLine->CommentIndex: Continue For
				i = i + 1
				If i < VScrollPos Then OldCollapseIndex = CollapseIndex: iC = FECLine->CommentIndex: Continue For
				If i - VScrollPos > vlc1 - 1 Then Exit For
				OldI = i
				#ifdef __USE_WINAPI__
					If bFull = False AndAlso OlddwClientX = dwClientX AndAlso OlddwClientY = dwClientY AndAlso OldPaintedVScrollPos(zz) = VScrollPos AndAlso OldPaintedHScrollPos(zz) = HScrollPos AndAlso iOldDivideY = iDivideY AndAlso iOldDividedY = iDividedY AndAlso iOldDivideX = iDivideX AndAlso iOldDividedX = iDividedX AndAlso CInt(bOldDividedX = bDividedX) AndAlso CInt(bOldDividedY = bDividedY) Then
						If (z < iSelStartLine OrElse z > iSelEndLine) AndAlso (z < iOldSelStartLine OrElse z > iOldSelEndLine) AndAlso BracketsStartLine <> z AndAlso BracketsEndLine <> z AndAlso OldBracketsStartLine <> z AndAlso OldBracketsEndLine <> z AndAlso OldExecutedLine <> z AndAlso CInt(bInIncludeFileRectOld = bInIncludeFileRect) Then
							' AndAlso (z <> FSelEndLine + 1)
							If CurWord <> "" OrElse OldCurWord <> "" Then
								If (CurWord = "" OrElse CurWord <> "" AndAlso InStr(LCase(*FECLine->Text), LCase(CurWord)) = 0) AndAlso (OldCurWord = "" OrElse OldCurWord <> "" AndAlso InStr(LCase(*FECLine->Text), LCase(OldCurWord)) = 0) Then
									OldCollapseIndex = CollapseIndex: iC = FECLine->CommentIndex: Continue For
								End If
							Else
								OldCollapseIndex = CollapseIndex: iC = FECLine->CommentIndex: Continue For
							End If
						End If
						rc = Type(ScaleX(Max(-1, LeftMargin + -HScrollPos * dwCharX) + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, This.Width)), ScaleY((i - VScrollPos) * dwCharY + dwCharY + 1 + CodePaneY))
						If pRenderTarget = 0 Then
							This.Canvas.Brush.Color = NormalText.Background
							This.Canvas.Pen.Color = FoldLines.Foreground
							FillRect bufDC, @rc, This.Canvas.Brush.Handle
						Else
							Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(FoldLines.ForegroundRed, FoldLines.ForegroundGreen, FoldLines.ForegroundBlue, 1.0)
							If pBrushForeground = 0 Then
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
							Else
								pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
							End If
							Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(NormalText.BackgroundRed, NormalText.BackgroundGreen, NormalText.BackgroundBlue, 1.0)
							If pBrushBackground= 0 Then
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
							Else
								pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
							End If
							pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
						End If
					End If
				#endif
				If z > 0 Then iC = Cast(EditControlLine Ptr, Content.Lines.Items[z - 1])->CommentIndex
				s = FECLine->Text 'FLine
				If s = 0 Then Return
				l = Len(*s) 'FECLine->Length 'Len(*s)
				bQ = False
				j = 1
				IzohBoshi = 0
				QavsBoshi = 0
				MatnBoshi = 0
				Matn = ""
				Dim As WString Ptr PaddedLCasePtr, TrimmedLCasePtr
				WLet(PaddedLCasePtr, LCase(" " & *s & " " ))
				If PaddedLCasePtr = 0 Then Return
				WLet(TrimmedLCasePtr, LCase(Trim(*s, Any !"\t " )))
				If TrimmedLCasePtr = 0 Then Return
				If i < VScrollPos Then
					Do While j <= l
						If iC = 0 AndAlso (*s)[j - 1] = 34 Then ' Mid(*s, j, 1) = """" Then
							bQ = Not bQ
						ElseIf Not bQ Then
							If (*s)[j - 1] = 47 AndAlso (*s)[j] = 39 Then    'Mid(*s, j, 2) = "/'" Then
								iC = iC + 1
								If iC = 1 Then
									IzohBoshi = j
								End If
								j = j + 1
							ElseIf iC > 0 AndAlso (*s)[j - 1] = 39 AndAlso (*s)[j] = 47 Then    'Mid(*s, j, 2) = "'/" Then
								iC = iC - 1
								j = j + 1
							ElseIf iC = 0 AndAlso ((*s)[j - 1] = 39 OrElse Mid(*PaddedLCasePtr, j, 5) = " rem " OrElse Mid(*PaddedLCasePtr, j, 6) = " @rem " OrElse Mid(*PaddedLCasePtr, j - 1, 5) = !"\trem ") Then
								Exit Do
							End If
						End If
						j = j + 1
					Loop
				Else
					LinePrinted = False
					If FECLine->Breakpoint Then
						PaintText zz, i, *s, 0, Len(*s), Breakpoints, "", Breakpoints.Bold, Breakpoints.Italic, Breakpoints.Underline
						LinePrinted = True
					End If
					If CurExecutedLine = z AndAlso CurEC <> 0 Then
						PaintText zz, i, *s, Len(*s) - Len(LTrim(*s, Any !"\t ")), Len(*s), IIf(CurEC = @This, ExecutionLine, CurrentLine), ""
						LinePrinted = True
					End If
					If Not SyntaxEdit Then
						PaintText zz, i, *s, 0, Len(*s), NormalText, "", NormalText.Bold, NormalText.Italic, NormalText.Underline
						LinePrinted = True
					End If
					If Not LinePrinted Then
						If FECLine->EndsCompleted Then
							Var OldJ = 0
							Dim As ECColorScheme Ptr ecc
							Dim As Boolean CameOut
							For j As Integer = 0 To FECLine->Ends.Count - 1
								ecc = FECLine->Ends.Object(j)
								PaintText zz, i, *s, OldJ, FECLine->Ends.Item(j), *ecc, , ecc->Bold, ecc->Italic, CBool(ecc->Underline) OrElse CBool(ecc = @Strings) AndAlso CBool(bInIncludeFileRect) AndAlso CBool(iCursorLine = z), CameOut
								OldJ = FECLine->Ends.Item(j)
								If CameOut Then Exit For
							Next
						Else
							IzohBoshi = 1
							OddiyMatnBoshi = 0
							Do While j <= l
								If iC = 0 AndAlso (*s)[j - 1] = 34 Then  '""""
									bQ = Not bQ
									If bQ Then
										If OddiyMatnBoshi > 0 Then
											PaintText zz, i, *s, OddiyMatnBoshi - 1, j - 1, NormalText
											OddiyMatnBoshi = 0
										End If
										QavsBoshi = j
									Else
										PaintText zz, i, *s, QavsBoshi - 1, j, Strings, , Strings.Bold, Strings.Italic, CBool(Strings.Underline) Or CBool(bInIncludeFileRect) And CBool(iCursorLine = z)
									End If
								ElseIf Not bQ Then
									If Mid(*s, j, 2) = IIf(Content.CStyle, "/*", "/'") Then
										iC = iC + 1
										If iC = 1 Then
											If OddiyMatnBoshi > 0 Then
												PaintText zz, i, *s, OddiyMatnBoshi - 1, j - 1, NormalText
												OddiyMatnBoshi = 0
											End If
											IzohBoshi = j
										End If
										j = j + 1
									ElseIf iC > 0 AndAlso Mid(*s, j, 2) = IIf(Content.CStyle, "*/", "'/") Then
										iC = iC - 1
										j = j + 1
										If iC = 0 Then
											PaintText zz, i, *s, IzohBoshi - 1, j, Comments, , Comments.Bold, Comments.Italic, Comments.Underline
										End If
									ElseIf iC = 0 Then
										t = (*s)[j - 1]
										u = (*s)[j]
										If Mid(*PaddedLCasePtr, j, 5) = " rem " OrElse Mid(*PaddedLCasePtr, j, 6) = " @rem " OrElse Mid(*PaddedLCasePtr, j, 5) = !"\trem " Then
											If OddiyMatnBoshi > 0 Then
												PaintText zz, i, *s, OddiyMatnBoshi - 1, j - 1, NormalText
												OddiyMatnBoshi = 0
											End If
											If CInt(ChangeKeyWordsCase) AndAlso CInt(FSelEndLine <> z) AndAlso pkeywords2 <> 0 Then
												If Not Content.CStyle Then
													KeyWord = GetKeyWordCase("rem", pkeywords2)
													If KeyWord <> Mid(*s, j, 3) Then Mid(*s, j, 3) = KeyWord
												End If
											End If
											PaintText zz, i, *s, j - 1, l, Comments, , Comments.Bold, Comments.Italic, Comments.Underline
											Exit Do
										ElseIf t >= 48 AndAlso t <= 57 OrElse t >= 65 AndAlso t <= 90 OrElse t >= 97 AndAlso t <= 122 OrElse (CInt(FECLine->InAsm = False) AndAlso t = 35) OrElse t = 36 OrElse t = 38 OrElse t = 95 Then
											If OddiyMatnBoshi > 0 Then
												PaintText zz, i, *s, OddiyMatnBoshi - 1, j - 1, NormalText
												OddiyMatnBoshi = 0
											End If
											If MatnBoshi = 0 Then MatnBoshi = j
											If Not (u >= 48 AndAlso u <= 57 OrElse u >= 65 AndAlso u <= 90 OrElse u >= 97 AndAlso u <= 122 OrElse u >= 127 OrElse u = 35 OrElse u = 36 OrElse u = 38 OrElse u = 95) Then
												'a& = 1, a&"text": & is not a part of the name, but of &hFF and 5&
												If t = 38 AndAlso j > MatnBoshi AndAlso (*s)[MatnBoshi - 1] <> 38 AndAlso ((*s)[MatnBoshi - 1] < 48 OrElse (*s)[MatnBoshi - 1] > 57) Then j -= 1
												Matn = Mid(*s, MatnBoshi, j - MatnBoshi + 1)
												MatnLCase = LCase(Matn)
												If Trim(MatnLCase, Any !"\t ") = "" Then
													If PaddedLCasePtr Then _Deallocate(PaddedLCasePtr)
													If TrimmedLCasePtr Then _Deallocate(TrimmedLCasePtr)
													Exit Sub
												End If
												'# or $ before the name: Print #f, !"", $"". The first word of a line is a directive (#define)
												Dim As Integer iFirst = (*s)[MatnBoshi - 1]
												If CBool(iFirst = 35 OrElse iFirst = 36) AndAlso (CBool(Len(Matn) = 1) OrElse CBool(Trim(..Left(*s, MatnBoshi - 1), Any !"\t ") <> "")) Then
													MatnLCaseWithoutOldSymbol = Mid(MatnLCase, 2)
													MatnWithoutOldSymbol = Mid(Matn, 2)
													WithOldSymbol = True
												Else
													MatnLCaseWithoutOldSymbol = MatnLCase
													MatnWithoutOldSymbol = Matn
													WithOldSymbol = False
												End If
												bTypeAs = StartsWith(*TrimmedLCasePtr, "type ") AndAlso OldMatnLCase = "as"
												sc = @Identifiers
												OriginalCaseWord = "":   TypeName = "" : te = 0
												If MatnBoshi > 2 Then    ' "->"=45-62
													r = (*s)[MatnBoshi - 2]
													q = (*s)[MatnBoshi - 3]
												ElseIf MatnBoshi > 1 Then
													r = (*s)[MatnBoshi - 2]
													q = 0
												Else
													r = 0: q = 0
												End If
												pkeywords = 0
												If Content.CStyle Then
													If MatnLCase = "#define" OrElse MatnLCase = "#include" OrElse MatnLCase = "#macro" Then
														If pkeywords0 <> 0 Then
															sc = @Keywords(KeywordLists.IndexOfObject(pkeywords0)) '@Preprocessors
														End If
													End If
												Else
													bKeyWord = False
													tIndex  = -1
													OriginalCaseWord = ""
													bInAsm = (FECLine->InAsm OrElse StartsWith(*TrimmedLCasePtr, "asm")) AndAlso CBool(MatnLCase <> "asm")
													If bInAsm Then
														tIndex = pkeywordsAsm->IndexOf(MatnLCase)
														If tIndex > -1 Then
															sc = @Keywords(KeywordLists.IndexOfObject(pkeywordsAsm)) '@Asm
															OriginalCaseWord = pkeywordsAsm->Item(tIndex)
															bKeyWord = True
														End If
													End If
													TwoDots = CBool(r = 46 AndAlso q = 46)
													OneDot = False
													bWithoutWith = False
													
													'Membership
													If ChangeIdentifiersCase OrElse SyntaxHighlightingIdentifiers Then
														If Not bInAsm Then
															If CBool(tIndex = -1) AndAlso (Not TwoDots) AndAlso (CBool(r = 46) OrElse CBool(q = 45 AndAlso r = 62)) Then
																OneDot = True
																Content.GetLeftArgTypeName(z, j, te, , , OldTypeName, , bWithoutWith)
																If bWithoutWith Then
																	TwoDots = True
																	OneDot = False
																ElseIf te > 0 Then
																	tIndex = 0
																	OriginalCaseWord = te->Name
																	If SyntaxHighlightingIdentifiers Then
																		Select Case te->ElementType
																		Case E_EnumItem
																			sc = @ColorEnumMembers
																		Case E_Sub
																			sc = @ColorSubs
																		Case E_Function
																			sc = @ColorGlobalFunctions
																		Case E_Property
																			sc = @ColorProperties
																		Case E_Field, E_Event
																			sc = @ColorFields
																		Case E_Namespace
																			sc = @ColorGlobalNamespaces
																		Case E_Type, E_TypeCopy, E_Union, E_Class
																			sc = @ColorGlobalTypes
																		Case E_Enum
																			sc = @ColorGlobalEnums
																		Case E_Define
																			sc = @ColorDefines
																		Case E_Macro
																			sc = @ColorMacros
																		Case E_Constant
																			sc = @ColorConstants
																		Case Else
																			sc = @ColorLocalVariables
																		End Select
																	End If
																End If
																
																If tIndex = -1 Then
																	tIndex = Content.Defines.IndexOf(MatnLCase)
																	If tIndex <> -1 Then
																		If Cast(TypeElement Ptr, Content.Defines.Object(tIndex))->StartLine > z Then
																			tIndex = -1
																		Else
																			OriginalCaseWord = Content.Defines.Item(tIndex)
																			pkeywords = @Content.Defines
																			te = Content.Defines.Object(tIndex)
																			If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																				sc = @ColorDefines
																			End If
																		End If
																	End If
																End If
																
																If tIndex = -1 Then
																	tIndex = Content.IndexOfInListFiles(pGlobalDefines, MatnLCase, pFiles, pFileLines)
																	If tIndex <> -1 Then
																		te = pGlobalDefines->Object(tIndex)
																		OriginalCaseWord = pGlobalDefines->Item(tIndex)
																		pkeywords = pGlobalDefines
																		If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																			sc = @ColorDefines
																		End If
																	End If
																End If
															End If
														End If
														
														If Not OneDot Then
															If Not bInAsm Then
																If tIndex = -1 AndAlso OldMatnLCase <> "as" Then
																	For i As Integer = 0 To FECLine->Args.Count - 1
																		tIndex = Cast(TypeElement Ptr, FECLine->Args.Item(i))->Elements.IndexOf(MatnLCase)
																		If tIndex <> -1 Then
																			pkeywords = @Cast(TypeElement Ptr, FECLine->Args.Item(i))->Elements
																			OriginalCaseWord = pkeywords->Item(tIndex)
																			te = pkeywords->Object(tIndex)
																			If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																				Select Case te->ElementType
																				Case E_ByRefParameter
																					sc = @ColorByRefParameters
																				Case E_ByValParameter
																					sc = @ColorByValParameters
																				Case E_Field, E_Event
																					sc = @ColorFields
																				Case Else
																					sc = @ColorLocalVariables
																				End Select
																			End If
																			Exit For
																		End If
																	Next
																End If
															End If
															
															'Procedure
															If (Not TwoDots) AndAlso (tIndex = -1) AndAlso (FECLine->InConstructionBlock > 0) Then 'AndAlso ((OldMatnLCase <> "as") OrElse WithOldSymbol)
																te = GetFromConstructionBlock(FECLine->InConstructionBlock, MatnLCaseWithoutOldSymbol, z, (OldMatnLCase = "as") AndAlso Not WithOldSymbol)
																If te > 0 Then
																	tIndex = 0
																	pkeywords = @Cast(ConstructionBlock Ptr, FECLine->InConstructionBlock)->Elements
																	OriginalCaseWord = te->Name
																	If SyntaxHighlightingIdentifiers Then
																		Select Case te->ElementType
																		Case E_Sub
																			sc = @ColorSubs
																		Case E_Function
																			sc = @ColorGlobalFunctions
																		Case E_Property
																			sc = @ColorProperties
																		Case E_ByRefParameter
																			sc = @ColorByRefParameters
																		Case E_ByValParameter
																			sc = @ColorByValParameters
																		Case E_Field, E_Event
																			sc = @ColorFields
																		Case E_EnumItem
																			sc = @ColorEnumMembers
																		Case E_LineLabel
																			sc = @ColorLineLabels
																		Case E_Define, E_Macro
																			sc = @ColorDefines
																		Case E_Macro
																			sc = @ColorMacros
																		Case E_Type, E_TypeCopy, E_Union, E_Class
																			sc = @ColorGlobalTypes
																		Case E_Enum
																			sc = @ColorGlobalEnums
																		Case E_Constant
																			sc = @ColorConstants
																		Case Else
																			sc = @ColorLocalVariables
																		End Select
																	End If
																End If
															End If
															
															If (Not TwoDots) AndAlso tIndex = -1 AndAlso FECLine->InConstruction > 0 AndAlso ((OldMatnLCase <> "as") OrElse WithOldSymbol) Then
																tIndex = Cast(TypeElement Ptr, FECLine->InConstruction)->Elements.IndexOf(MatnLCaseWithoutOldSymbol)
																If tIndex <> -1 Then
																	If Cast(TypeElement Ptr, Cast(TypeElement Ptr, FECLine->InConstruction)->Elements.Object(tIndex))->StartLine > z AndAlso Cast(TypeElement Ptr, Cast(TypeElement Ptr, FECLine->InConstruction)->Elements.Object(tIndex))->ElementType <> E_LineLabel Then
																		tIndex = -1
																	Else
																		pkeywords = @Cast(TypeElement Ptr, FECLine->InConstruction)->Elements
																		OriginalCaseWord = pkeywords->Item(tIndex)
																		te = pkeywords->Object(tIndex)
																		If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																			Select Case te->ElementType
																			Case E_Sub
																				sc = @ColorSubs
																			Case E_Function
																				sc = @ColorGlobalFunctions
																			Case E_Property
																				sc = @ColorProperties
																			Case E_ByRefParameter
																				sc = @ColorByRefParameters
																			Case E_ByValParameter
																				sc = @ColorByValParameters
																			Case E_Field, E_Event
																				sc = @ColorFields
																			Case E_EnumItem
																				sc = @ColorEnumMembers
																			Case E_LineLabel
																				sc = @ColorLineLabels
																			Case E_Type, E_TypeCopy, E_Union, E_Class
																				sc = @ColorGlobalTypes
																			Case E_Enum
																				sc = @ColorGlobalEnums
																			Case E_Constant
																				sc = @ColorConstants
																			Case Else
																				sc = @ColorLocalVariables
																			End Select
																		End If
																	End If
																End If
																
																If tIndex = -1 Then
																	te = FECLine->InConstruction
																	TypeName = te->OwnerTypeName
																	'Pos1 = InStr(TypeName, ".")
																	'If (CBool(Pos1 > 0) OrElse EndsWith(te->DisplayName, "[Constructor]") OrElse EndsWith(te->DisplayName, "[Destructor]")) AndAlso (CBool(FECLine->InConstruction->StartLine <> z) OrElse FECLine->InConstruction->Declaration) Then
																	If Len(TypeName) > 0 Then
																		'If Pos1 > 0 Then
																		'	TypeName = ..Left(TypeName, Pos1 - 1)
																		'Else
																		'	TypeName = te->Name
																		'End If
																		te = 0
																		If Content.ContainsIn(TypeName, MatnLCaseWithoutOldSymbol, @Content.Types, pFiles, pFileLines, True, , , te, z) Then
																		ElseIf Content.ContainsIn(TypeName, MatnLCaseWithoutOldSymbol, @Content.Enums, pFiles, pFileLines, True, , , te, z) Then
																		ElseIf Content.ContainsIn(TypeName, MatnLCaseWithoutOldSymbol, pComps, pFiles, pFileLines, True, , , te) Then
																		ElseIf Content.ContainsIn(TypeName, MatnLCaseWithoutOldSymbol, pGlobalTypes, pFiles, pFileLines, True, , , te) Then
																		ElseIf Content.ContainsIn(TypeName, MatnLCaseWithoutOldSymbol, pGlobalEnums, pFiles, pFileLines, True, , , te) Then
																		End If
																		If te > 0 Then
																			OriginalCaseWord = te->Name
																			tIndex = 0
																			If SyntaxHighlightingIdentifiers Then
																				Select Case te->ElementType
																				Case E_Sub
																					sc = @ColorSubs
																				Case E_Function
																					sc = @ColorGlobalFunctions
																				Case E_Property
																					sc = @ColorProperties
																				Case E_Field, E_Event
																					sc = @ColorFields
																				Case E_Type, E_TypeCopy, E_Union, E_Class
																					sc = @ColorGlobalTypes
																				Case E_Enum
																					sc = @ColorGlobalEnums
																				Case E_Constant
																					sc = @ColorConstants
																				Case Else
																					sc = @ColorLocalVariables
																				End Select
																			End If
																		End If
																	End If
																End If
															End If
														End If
													End If
													
													If Not bInAsm Then
														If Not OneDot Then
															' Keywords
															If tIndex = -1 Then
																For k As Integer = 1 To KeywordLists.Count - 1
																	pkeywords = KeywordLists.Object(k)
																	tIndex = pkeywords->IndexOf(MatnLCase)
																	If tIndex > -1 Then
																		OriginalCaseWord = pkeywords->Item(tIndex)
																		sc = @Keywords(k)
																		bKeyWord = True
																		Exit For
																	End If
																	pkeywords = 0
																	tIndex = -1
																Next
															End If
														End If
													End If
													
													If WithOldSymbol AndAlso Not bKeyWord Then MatnLCase = MatnLCaseWithoutOldSymbol
													
													If ChangeIdentifiersCase OrElse SyntaxHighlightingIdentifiers Then
														If Not OneDot Then
															'Module
															If tIndex = -1 AndAlso ((OldMatnLCase <> "as") OrElse WithOldSymbol) Then
																tIndex = Content.Args.IndexOf(MatnLCase)
																If tIndex <> -1 Then
																	If Cast(TypeElement Ptr, Content.Args.Object(tIndex))->StartLine > z Then
																		tIndex = -1
																	Else
																		OriginalCaseWord = Content.Args.Item(tIndex)
																		pkeywords = @Content.Args
																		te = Content.Args.Object(tIndex)
																		If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																			Select Case te->ElementType
																			Case E_EnumItem
																				sc = @ColorEnumMembers
																			Case E_CommonVariable
																				sc = @ColorCommonVariables
																			Case E_Constant
																				sc = @ColorConstants
																			Case E_SharedVariable
																				sc = @ColorSharedVariables
																			Case Else
																				sc = @ColorLocalVariables
																			End Select
																		End If
																	End If
																End If
															End If
															
															If tIndex = -1 AndAlso ((OldMatnLCase <> "as") OrElse WithOldSymbol) Then
																tIndex = Content.IndexOfInListFiles(pGlobalArgs, MatnLCase, pFiles, pFileLines)
																If tIndex <> -1 Then
																	te = pGlobalArgs->Object(tIndex)
																	OriginalCaseWord = pGlobalArgs->Item(tIndex)
																	pkeywords = pGlobalArgs
																	If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																		Select Case te->ElementType
																		Case E_EnumItem
																			sc = @ColorEnumMembers
																		Case E_CommonVariable
																			sc = @ColorCommonVariables
																		Case E_Constant
																			sc = @ColorConstants
																		Case E_SharedVariable
																			sc = @ColorSharedVariables
																		Case Else
																			sc = @ColorLocalVariables
																		End Select
																	End If
																End If
															End If
															
															If Not bInAsm Then
																If tIndex = -1 Then
																	tIndex = Content.Procedures.IndexOf(MatnLCase)
																	If tIndex <> -1 Then
																		If Cast(TypeElement Ptr, Content.Procedures.Object(tIndex))->StartLine > z Then
																			tIndex = -1
																		Else
																			OriginalCaseWord = Content.Procedures.Item(tIndex)
																			pkeywords = @Content.Procedures
																			te = Content.Procedures.Object(tIndex)
																			If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																				Select Case te->ElementType
																				Case E_Constructor, E_Destructor
																					sc = @ColorGlobalTypes
																				Case E_Function
																					sc = @ColorGlobalFunctions
																				Case E_Sub
																					sc = @ColorSubs
																				Case E_Define
																					sc = @ColorDefines
																				Case E_Macro
																					sc = @ColorMacros
																				Case E_Property
																					sc = @ColorProperties
																				End Select
																			End If
																		End If
																	End If
																End If
																
																If tIndex = -1 Then
																	tIndex = Content.Types.IndexOf(MatnLCase)
																	If tIndex <> -1 Then
																		If (Not bTypeAs) AndAlso Cast(TypeElement Ptr, Content.Types.Object(tIndex))->StartLine > z Then
																			tIndex = -1
																		Else
																			If SyntaxHighlightingIdentifiers Then sc = @ColorGlobalTypes
																			OriginalCaseWord = Content.Types.Item(tIndex)
																			pkeywords = @Content.Types
																		End If
																	End If
																End If
																
																If tIndex = -1 Then
																	tIndex = Content.Enums.IndexOf(MatnLCase)
																	If tIndex <> -1 Then
																		If (Not bTypeAs) AndAlso Cast(TypeElement Ptr, Content.Enums.Object(tIndex))->StartLine > z Then
																			tIndex = -1
																		Else
																			If SyntaxHighlightingIdentifiers Then sc = @ColorGlobalEnums
																			OriginalCaseWord = Content.Enums.Item(tIndex)
																			pkeywords = @Content.Enums
																		End If
																	End If
																End If
																
																If tIndex = -1 Then
																	tIndex = Content.Namespaces.IndexOf(MatnLCase)
																	If tIndex <> -1 Then
																		If Cast(TypeElement Ptr, Content.Namespaces.Object(tIndex))->StartLine > z Then
																			tIndex = -1
																		Else
																			If SyntaxHighlightingIdentifiers Then sc = @ColorGlobalNamespaces
																			OriginalCaseWord = Content.Namespaces.Item(tIndex)
																			pkeywords = @Content.Namespaces
																		End If
																	End If
																End If
																
																'Global
																If tIndex = -1 Then
																	If bTypeAs Then
																		tIndex = pComps->IndexOf(MatnLCase)
																	Else
																		tIndex = Content.IndexOfInListFiles(pComps, MatnLCase, pFiles, pFileLines)
																	End If
																	If tIndex <> -1 Then
																		If SyntaxHighlightingIdentifiers Then sc = @ColorComps
																		OriginalCaseWord = pComps->Item(tIndex)
																		pkeywords = pComps
																	End If
																End If
																
																If tIndex = -1 Then
																	If bTypeAs Then
																		tIndex = pGlobalTypes->IndexOf(MatnLCase)
																	Else
																		tIndex = Content.IndexOfInListFiles(pGlobalTypes, MatnLCase, pFiles, pFileLines)
																	End If
																	If tIndex <> -1 Then
																		If SyntaxHighlightingIdentifiers Then sc = @ColorGlobalTypes
																		OriginalCaseWord = pGlobalTypes->Item(tIndex)
																		pkeywords = pGlobalTypes
																	End If
																End If
																
																If tIndex = -1 Then
																	If bTypeAs Then
																		tIndex = pGlobalEnums->IndexOf(MatnLCase)
																	Else
																		tIndex = Content.IndexOfInListFiles(pGlobalEnums, MatnLCase, pFiles, pFileLines)
																	End If
																	If tIndex <> -1 Then
																		If SyntaxHighlightingIdentifiers Then sc = @ColorGlobalEnums
																		OriginalCaseWord = pGlobalEnums->Item(tIndex)
																		pkeywords = pGlobalEnums
																	End If
																End If
															End If
															
															If Not bInAsm Then
																If tIndex = -1 Then
																	tIndex = Content.IndexOfInListFiles(pGlobalFunctions, MatnLCase, pFiles, pFileLines)
																	If tIndex <> -1 Then
																		te = pGlobalFunctions->Object(tIndex)
																		OriginalCaseWord = pGlobalFunctions->Item(tIndex)
																		pkeywords = pGlobalFunctions
																		If te > 0 AndAlso SyntaxHighlightingIdentifiers Then
																			Select Case te->ElementType
																			Case E_Constructor, E_Destructor
																				sc = @ColorGlobalTypes
																			Case E_Keyword
																				sc = @ColorGlobalFunctions
																			Case E_Function
																				sc = @ColorGlobalFunctions
																			Case E_Sub
																				sc = @ColorSubs
																			Case E_Define
																				sc = @ColorDefines
																			Case E_Macro
																				sc = @ColorMacros
																			Case E_Property
																				sc = @ColorProperties
																			End Select
																		End If
																	End If
																End If
																
																If tIndex = -1 Then
																	tIndex = Content.IndexOfInListFiles(pGlobalNamespaces, MatnLCase, pFiles, pFileLines)
																	If tIndex <> -1 Then
																		If SyntaxHighlightingIdentifiers Then sc = @ColorGlobalNamespaces
																		OriginalCaseWord = pGlobalNamespaces->Item(tIndex)
																		pkeywords = pGlobalNamespaces
																	End If
																End If
															End If
															
															If tIndex = -1 Then
																tIndex = Content.LineLabels.IndexOf(MatnLCase)
																If tIndex <> -1 Then
																	If SyntaxHighlightingIdentifiers Then sc = @ColorLineLabels
																	OriginalCaseWord = Content.LineLabels.Item(tIndex)
																	pkeywords = @Content.LineLabels
																End If
															End If
														End If
													End If
													'Chr$, Left$: the old names of the functions of strings
													If CBool(tIndex = -1) AndAlso (Not OneDot) AndAlso (Not bInAsm) AndAlso IsStringFunction(MatnLCase) Then
														For k As Integer = 1 To KeywordLists.Count - 1
															Dim As WStringOrStringList Ptr pList = KeywordLists.Object(k)
															tIndex = pList->IndexOf(..Left(MatnLCase, Len(MatnLCase) - 1))
															If tIndex > -1 Then
																OriginalCaseWord = pList->Item(tIndex)
																sc = @Keywords(k)
																bKeyWord = True
																If ChangeKeyWordsCase AndAlso FSelEndLine <> z Then
																	KeyWord = GetKeyWordCase(..Left(Matn, Len(Matn) - 1), 0, OriginalCaseWord) & "$"
																	If KeyWord <> Matn Then Mid(*FECLine->Text, MatnBoshi, Len(KeyWord)) = KeyWord
																End If
																Exit For
															End If
														Next
													End If
													If bKeyWord AndAlso ChangeKeyWordsCase AndAlso MatnLCase = LCase(OriginalCaseWord) AndAlso FSelEndLine <> z Then
														KeyWord = GetKeyWordCase(Matn, 0, OriginalCaseWord)
														If KeyWord <> Matn Then
															Mid(*FECLine->Text, MatnBoshi, j - MatnBoshi + 1) = KeyWord
														End If
													ElseIf (Not bKeyWord) AndAlso ChangeIdentifiersCase AndAlso MatnLCase = LCase(OriginalCaseWord) AndAlso tIndex <> -1 AndAlso FSelEndLine <> z Then
														IdentifierWord = GetIdentifierCase(MatnWithoutOldSymbol, OriginalCaseWord)
														If IdentifierWord <> MatnWithoutOldSymbol Then
															Mid(*FECLine->Text, MatnBoshi + IIf(WithOldSymbol, 1, 0), j - MatnBoshi + 1) = IdentifierWord
														End If
													ElseIf tIndex = -1 Then
														If IsNumeric(Matn) OrElse IsNumeric(MatnWithoutOldSymbol) OrElse .Left(MatnLCase, 2) = "&h" Then
															If InStr(Matn, ".") Then
																sc = @RealNumbers
															Else
																sc = @Numbers
															End If
														Else
															sc = @Identifiers
														End If
													End If
												End If
												OldMatnLCase = MatnLCase: Oldte = te
												If (Not bKeyWord) AndAlso WithOldSymbol Then
													PaintText zz, i, *s, MatnBoshi - 1, MatnBoshi, NormalText
													PaintText zz, i, *s, MatnBoshi, j, *sc
												Else
													PaintText zz, i, *s, MatnBoshi - 1, j, *sc
												End If
												'End If
												MatnBoshi = 0
											End If
										ElseIf IIf(Content.CStyle, (*s)[j - 1] = 47 AndAlso (*s)[j] = 47, IIf(FECLine->InAsm, t = 35 OrElse t = 39, t = 39)) Then
											If OddiyMatnBoshi > 0 Then
												PaintText zz, i, *s, OddiyMatnBoshi - 1, j - 1, NormalText
												OddiyMatnBoshi = 0
											End If
											PaintText zz, i, *s, j - 1, l, Comments, , Comments.Bold, Comments.Italic, Comments.Underline
											'txtCode.SetSel ss + j - 1, ss + l
											'txtCode.SelColor = clGreen
											Exit Do
											'ElseIf CharType(Mid(*s, j, 1)) = 2 Then
											'	If OddiyMatnBoshi > 0 Then
											'		PaintText zz, i, *s, OddiyMatnBoshi - 1, j - 1, NormalText
											'		OddiyMatnBoshi = 0
											'	End If
											'	PaintText zz, i, *s, j - 1, j, ColorOperators
										ElseIf t <> 32 AndAlso OddiyMatnBoshi = 0 Then
											OddiyMatnBoshi = j
										End If
									End If
								End If
								j = j + 1
							Loop
							If iC > 0 Then
								PaintText zz, i, *s, Max(0, IzohBoshi - 1), l, Comments, , Comments.Bold, Comments.Italic, Comments.Underline
								'txtCode.SetSel IzohBoshi - 1, ss + l
								'txtCode.SelColor = clGreen
								'If i = EndLine Then k = txtCode.LinesCount
							ElseIf bQ Then
								'						If StringsBold Then Canvas.Font.Bold = True
								'						If StringsItalic Then Canvas.Font.Italic = True
								'						If StringsUnderline OrElse bInIncludeFileRect AndAlso iCursorLine = z Then Canvas.Font.Underline = True: SelectObject(bufDC, This.Canvas.Font.Handle)
								PaintText zz, i, *s, QavsBoshi - 1, j, Strings, , Strings.Bold, Strings.Italic, Strings.Underline Or bInIncludeFileRect And CBool(iCursorLine = z)
							ElseIf OddiyMatnBoshi > 0 Then
								PaintText zz, i, *s, OddiyMatnBoshi - 1, j, NormalText
							End If
							If CurExecutedLine <> i AndAlso OldExecutedLine <> i Then FECLine->EndsCompleted = True
						End If
					End If
					If zz = ActiveCodePane AndAlso CInt(HighlightCurrentLine) AndAlso CInt(CInt(z = FSelEndLine + 1) OrElse CInt(z = FSelEndLine)) Then ' AndAlso z = Content.Lines.Count - 1
						Dim As ..Rect rec
						If z = FSelEndLine + 1 Then
							rec = Type(ScaleX(Max(-1, LeftMargin + -HScrollPos * dwCharX) + CodePaneX), ScaleY((i - VScrollPos - 1) * dwCharY + dwCharY + 1 + CodePaneY), ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, This.Width)), ScaleY((i - VScrollPos - 1) * dwCharY + dwCharY + 1 + CodePaneY))
							#ifdef __USE_GTK__
								cairo_set_source_rgb(cr, CurrentLine.FrameRed, CurrentLine.FrameGreen, CurrentLine.FrameBlue)
								cairo_rectangle (cr, rec.Left, rec.Top, rec.Right, rec.Bottom, True)
								cairo_stroke(cr)
							#else
								If pRenderTarget = 0 Then
									This.Canvas.Pen.Color = CurrentLine.Frame
									'SelectObject bufDC, This.Canvas.Pen.Handle
									MoveToEx bufDC, rec.Left, rec.Top - 1, 0
									LineTo bufDC, rec.Right, rec.Top - 1
								Else
									pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @Type<D2D1_COLOR_F>(CurrentLine.FrameRed, CurrentLine.FrameGreen, CurrentLine.FrameBlue, 1.0), 0, @pBrushForeground)
									pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(rec.Left + 1, rec.Top), Type<D2D1_POINT_2F>(rec.Right, rec.Top), pBrushForeground, 1)
									If pBrushForeground Then pBrushForeground->lpVtbl->Release(pBrushForeground): pBrushForeground = 0
								End If
							#endif
						Else
							rec = Type(ScaleX(Max(-1, LeftMargin + -HScrollPos * dwCharX) + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, This.Width)), ScaleY((i - VScrollPos) * dwCharY + dwCharY + 1 + CodePaneY))
							#ifdef __USE_GTK__
								cairo_set_source_rgb(cr, CurrentLine.FrameRed, CurrentLine.FrameGreen, CurrentLine.FrameBlue)
								cairo_rectangle (cr, rec.Left, rec.Top, rec.Right, rec.Bottom, True)
								cairo_stroke(cr)
							#else
								If pRenderTarget = 0 Then
									This.Canvas.Brush.Color = CurrentLine.Frame
									FrameRect bufDC, @rec, This.Canvas.Brush.Handle
								Else
									pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @Type<D2D1_COLOR_F>(CurrentLine.FrameRed, CurrentLine.FrameGreen, CurrentLine.FrameBlue, 1.0), 0, @pBrushForeground)
									pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rec.Left + 1, rec.Top + 1, rec.Right, rec.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
									If pBrushForeground Then pBrushForeground->lpVtbl->Release(pBrushForeground): pBrushForeground = 0
								End If
							#endif
						End If
					End If
					If zz = ActiveCodePane AndAlso (FSelStartLine <> FSelEndLine Or FSelStartChar <> FSelEndChar) Then
						'If iMin <> iMax Then
						If z >= iSelStartLine And z <= iSelEndLine Then
							'    If iMin >= ss And iMin <= ss + l Or iMax >= ss And iMax <= ss + l Or iMin <= ss And iMax >= ss + l Then
							'iStart = Max(iMin - j, 0)
							'iEnd = Min(iMax - j, l)
							'						#ifdef __USE_GTK__
							'							Dim As GdkRGBA colorHighlightText, colorHighlight
							'							Dim As Integer colHighlightText, colHighlight
							'							gtk_style_context_get_color(scontext, GTK_STATE_FLAG_SELECTED, @colorHighlightText)
							'							gtk_style_context_get_background_color(scontext, GTK_STATE_FLAG_SELECTED, @colorHighlight)
							'							colHighlight = clOrange 'rgb(colorHighlight.red * 255, colorHighlight.green * 255, colorHighlight.blue * 255)
							'							colHighlightText = clWhite 'clWhite 'rgb(colorHighlightText.red * 255, colorHighlightText.green * 255, colorHighlightText.blue * 255)
							'							?clBlue, getred(clBlue), getgreen(clBlue), getblue(clBlue)
							'							PaintText i, *s, IIf(iSelStartLine = z, iSelStartChar, 0), IIf(iSelEndLine = z, iSelEndChar, Len(*s)), SelectionBackground, SelectionForeground, IIf(z <> iSelEndLine, " ", "")
							'						#else
							PaintText zz, i, *s, IIf(iSelStartLine = z, iSelStartChar, 0), IIf(iSelEndLine = z, iSelEndChar, Len(*s)), Selection, IIf(z <> iSelEndLine, " ", "")
							'						#endif
							'WLet n, Left(*s, iStart)
							'WLet h, Mid(*s, iStart + 1, iEnd - iStart) & IIF(iLineIndex <> i, " ", "")
							'SetBKColor(bufDC, clHighlight)
							'SetTextColor(bufDC, clHighlightText)
							'GetTextExtentPoint32(bufDC, n, Len(*n), @Sz)
							'TextOut(bufDC, LeftMargin + -HScrollPos * dwCharX + IIF(iStart = 0, 0, Sz.cx), (i - VScrollPos - 1) * dwCharY, h, Len(*h))
						End If
					End If
					If Carets.Count > 0 Then
						For pp As Integer = 0 To Carets.Count - 1
							te = Carets.Object(pp)
							If z >= te->StartLine And z <= te->EndLine Then
								iPPos = 0
								Var iStart = IIf(te->StartLine = z, te->StartChar, 0), iEnd = IIf(te->EndLine = z, te->EndChar, Len(*s))
								WLet(FLineLeft, GetTabbedText(..Left(*s, iStart), iPPos))
								WLet(FLineRight, GetTabbedText(Mid(*s, iStart + 1, iEnd - iStart) & IIf(z <> te->EndLine, " ", ""), iPPos))
								#ifdef __USE_GTK__
									Dim As PangoRectangle extend, extend2
									extend.width = TextWidth(*FLineLeft)
									If *FLineRight = "" Then
										pango_layout_set_text(layout, !"\0", 0)
									Else
										pango_layout_set_text(layout, ToUtf8(*FLineRight), Len(ToUtf8(*FLineRight)))
									End If
									pango_cairo_update_layout(cr, layout)
									#ifdef pango_version
										Dim As PangoLayoutLine Ptr pl = pango_layout_get_line_readonly(layout, 0)
									#else
										Dim As PangoLayoutLine Ptr pl = pango_layout_get_line(layout, 0)
									#endif
									pango_layout_line_get_pixel_extents(pl, NULL, @extend2)
									cairo_set_source_rgb(cr, FoldLines.ForegroundRed, FoldLines.ForegroundGreen, FoldLines.ForegroundBlue)
									.cairo_rectangle (cr, LeftMargin - IIf(bDividedX AndAlso zz = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + extend.width + IIf(bDividedX AndAlso zz = 1, iDividedX + 7, 0), (i - IIf(zz = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + IIf(bDividedY AndAlso zz = 1, iDividedY + 7, 0), extend2.width, dwCharY)
									cairo_stroke(cr)
								#else
									'The frame is at the place of the text: TextWidth like the text (also with Direct2D), the coordinates are scaled
									Var xLeft = LeftMargin - IIf(bDividedX AndAlso zz = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso zz = 1, iDividedX + 7, 0) + IIf(iStart = 0, 0, TextWidth(*FLineLeft))
									Var x = ScaleX(xLeft)
									Var y = ScaleY((i - IIf(zz = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY + IIf(bDividedY AndAlso zz = 1, iDividedY + 7, 0))
									Dim As ..Rect rec = Type(x, y, ScaleX(xLeft + Max(TextWidth(*FLineRight), 1)), y + ScaleY(dwCharY))
									If pRenderTarget = 0 Then
										This.Canvas.Brush.Color = FoldLines.Foreground
										FrameRect bufDC, @rec, This.Canvas.Brush.Handle
									Else
										pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @Type<D2D1_COLOR_F>(FoldLines.ForegroundRed, FoldLines.ForegroundGreen, FoldLines.ForegroundBlue, 1.0), 0, @pBrushForeground)
										pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rec.Left + 1, rec.Top + 1, rec.Right, rec.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
										If pBrushForeground Then pBrushForeground->lpVtbl->Release(pBrushForeground): pBrushForeground = 0
									End If
								#endif
							End If
						Next
					End If
					If HighlightBrackets Then
						If z = BracketsStartLine AndAlso BracketsStart > -1 Then
							Dim As ..Rect rec = Type(ScaleX(LeftMargin + -HScrollPos * dwCharX + TextWidth(GetTabbedText(..Left(*s, BracketsStart))) + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 1 + CodePaneY), ScaleX(LeftMargin + -HScrollPos * dwCharX + TextWidth(GetTabbedText(..Left(*s, BracketsStart))) + dwCharX + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY))
							#ifdef __USE_GTK__
								cairo_set_source_rgb(cr, CurrentBrackets.FrameRed, CurrentBrackets.FrameGreen, CurrentBrackets.FrameBlue)
								cairo_rectangle (cr, rec.Left, rec.Top, rec.Right, rec.Bottom, True)
								cairo_stroke(cr)
							#else
								If pRenderTarget = 0 Then
									This.Canvas.Brush.Color = CurrentBrackets.Frame
									FrameRect bufDC, @rec, This.Canvas.Brush.Handle
								Else
									pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @Type<D2D1_COLOR_F>(CurrentBrackets.FrameRed, CurrentBrackets.FrameGreen, CurrentBrackets.FrameBlue, 1.0), 0, @pBrushForeground)
									pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rec.Left + 1, rec.Top + 1, rec.Right, rec.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
									If pBrushForeground Then pBrushForeground->lpVtbl->Release(pBrushForeground): pBrushForeground = 0
								End If
							#endif
						End If
						If z = BracketsEndLine AndAlso BracketsEnd > -1 Then
							Dim As ..Rect rec = Type(ScaleX(LeftMargin + -HScrollPos * dwCharX + TextWidth(GetTabbedText(..Left(*s, BracketsEnd))) + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 1 + CodePaneY), ScaleX(LeftMargin + -HScrollPos * dwCharX + TextWidth(GetTabbedText(..Left(*s, BracketsEnd))) + dwCharX + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY))
							#ifdef __USE_GTK__
								cairo_set_source_rgb(cr, CurrentBrackets.FrameRed, CurrentBrackets.FrameGreen, CurrentBrackets.FrameBlue)
								cairo_rectangle (cr, rec.Left, rec.Top, rec.Right, rec.Bottom, True)
								cairo_stroke(cr)
							#else
								If pRenderTarget = 0 Then
									This.Canvas.Brush.Color = CurrentBrackets.Frame
									FrameRect bufDC, @rec, This.Canvas.Brush.Handle
								Else
									pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @Type<D2D1_COLOR_F>(CurrentBrackets.FrameRed, CurrentBrackets.FrameGreen, CurrentBrackets.FrameBlue, 1.0), 0, @pBrushForeground)
									pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rec.Left + 1, rec.Top + 1, rec.Right, rec.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
									If pBrushForeground Then pBrushForeground->lpVtbl->Release(pBrushForeground): pBrushForeground = 0
								End If
							#endif
						End If
					End If
					#ifdef __USE_GTK__
						cairo_set_line_width (cr, 1)
					#endif
					If ShowSpaces Then
						#ifdef __USE_GTK__
							cairo_set_source_rgb(cr, SpaceIdentifiers.ForegroundRed, SpaceIdentifiers.ForegroundGreen, SpaceIdentifiers.ForegroundBlue)
						#else
							If pRenderTarget = 0 Then
								This.Canvas.Pen.Color = SpaceIdentifiers.Foreground 'rgb(100, 100, 100) 'clLtGray
								'SelectObject(bufDC, This.Canvas.Pen.Handle)
							Else
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @Type<D2D1_COLOR_F>(SpaceIdentifiers.ForegroundRed, SpaceIdentifiers.ForegroundGreen, SpaceIdentifiers.ForegroundBlue, 1.0), 0, @pBrushForeground)
							End If
						#endif
						'WLet FLineLeft, GetTabbedText(*s, 0)
						jj = 1
						jPos = 0
						lLen = Len(*s)
						Do While jj <= lLen
							sChar = Mid(*s, jj, 1)
							If sChar = " " Then
								jPos += 1
								If LeftMargin + -HScrollPos * dwCharX + (jPos - 1) * (dwCharX) + dwCharX / 2 > 0 Then
									'WLet FLineLeft, GetTabbedText(Left(*s, jj - 1))
									#ifdef __USE_GTK__
										.cairo_rectangle(cr, ScaleX(LeftMargin + -HScrollPos * dwCharX + (jPos - 1) * (dwCharX) + dwCharX / 2 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY), 1, 1)
										cairo_fill(cr)
									#else
										If pRenderTarget = 0 Then
											'GetTextExtentPoint32(bufDC, @Wstr(Left(*FLineLeft, jj - 1)), jj - 1, @Sz) 'Len(*FLineLeft)
											'SetPixel bufDC, LeftMargin + -HScrollPos * dwCharX + IIF(jPos = 0, 0, Sz.cx) + dwCharX / 2, (i - VScrollPos) * dwCharY + dwCharY / 2, clBtnShadow
											SetPixel bufDC, ScaleX(LeftMargin + -HScrollPos * dwCharX + (jPos - 1) * (dwCharX) + dwCharX / 2 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY), SpaceIdentifiers.Foreground
										Else
											pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(ScaleX(LeftMargin + -HScrollPos * dwCharX + (jPos - 1) * (dwCharX) + dwCharX / 2 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY) + 1, ScaleX(LeftMargin + -HScrollPos * dwCharX + (jPos - 1) * (dwCharX) + dwCharX / 2 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY) + 1), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
										End If
									#endif
								End If
							ElseIf sChar = !"\t" Then
								jPP = TabWidth - (jPos + TabWidth) Mod TabWidth
								If LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX > 0 Then
									'WLet FLineLeft, GetTabbedText(Left(*s, jj - 1))
									#ifdef __USE_GTK__
										cairo_move_to(cr, ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + 2 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) - 0.5)
										cairo_line_to(cr, ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 3 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) - 0.5)
										cairo_move_to(cr, ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 7 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 - 3 + CodePaneY) - 0.5)
										cairo_line_to(cr, ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 4 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) - 0.5)
										cairo_move_to(cr, ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 7 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + 3 + CodePaneY) - 0.5)
										cairo_line_to(cr, ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 4 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) - 0.5)
										cairo_stroke (cr)
									#else
										If pRenderTarget = 0 Then
											'GetTextExtentPoint32(bufDC, FLineLeft, Len(*FLineLeft), @Sz)
											MoveToEx bufDC,   ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + 2 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY), 0
											LineTo bufDC,     ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 3 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY)
											MoveToEx bufDC,   ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 7 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) - 3 + CodePaneY), 0
											LineTo bufDC,     ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 4 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY)
											MoveToEx bufDC,   ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 7 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + 3 + CodePaneY), 0
											LineTo bufDC,     ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 4 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY)
										Else
											pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + 2 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY) + 1), Type<D2D1_POINT_2F>(ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 3 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY) + 1), pBrushForeground, 1)
											pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 7 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) - 3 + CodePaneY)), Type<D2D1_POINT_2F>(ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 4 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY)), pBrushForeground, 1)
											pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 7 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + 3 + CodePaneY) + 1), Type<D2D1_POINT_2F>(ScaleX(LeftMargin + -HScrollPos * dwCharX + jPos * (dwCharX) + jPP * dwCharX - 4 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + Int(dwCharY / 2) + CodePaneY) + 1), pBrushForeground, 1)
										End If
									#endif
								End If
								jPos += jPP
							Else
								jPos += 1
							End If
							jj += 1
						Loop
						#ifdef __USE_WINAPI__
							If pRenderTarget <> 0 Then
								If pBrushForeground Then pBrushForeground->lpVtbl->Release(pBrushForeground): pBrushForeground = 0
							End If
						#endif
					End If
				End If
				If PaddedLCasePtr Then _Deallocate(PaddedLCasePtr)
				If TrimmedLCasePtr Then _Deallocate(TrimmedLCasePtr)
				'If c >= vlc Then Exit Do
				'p = Pos1 + 1
				'Loop While Pos1 > 0
				'Canvas.Font.Bold = False
				#ifdef __USE_GTK__
					cairo_rectangle (cr, ScaleX(CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), ScaleX(LeftMargin - 25 + CodePaneX), ScaleY((i - VScrollPos + 1) * dwCharY + CodePaneY), True)
					cairo_set_source_rgb(cr, LineNumbers.BackgroundRed, LineNumbers.BackgroundGreen, LineNumbers.BackgroundBlue)
					cairo_fill (cr)
					WLet(FLineLeft, WStr(z + 1))
					'Dim extend As cairo_text_extents_t
					'cairo_text_extents (cr, *FLineLeft, @extend)
					cairo_move_to(cr, ScaleX(LeftMargin - 30 - TextWidth(ToUtf8(*FLineLeft)) + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY - 5 + CodePaneY))
					cairo_set_source_rgb(cr, LineNumbers.ForegroundRed, LineNumbers.ForegroundGreen, LineNumbers.ForegroundBlue)
					If *FLineLeft = "" Then
						pango_layout_set_text(layout, !"\0", 0)
					Else
						pango_layout_set_text(layout, ToUtf8(*FLineLeft), Len(ToUtf8(*FLineLeft)))
					End If
					pango_cairo_update_layout(cr, layout)
					#ifdef pango_version
						Dim As PangoLayoutLine Ptr pl = pango_layout_get_line_readonly(layout, 0)
					#else
						Dim As PangoLayoutLine Ptr pl = pango_layout_get_line(layout, 0)
					#endif
					pango_cairo_show_layout_line(cr, pl)
					'cairo_show_text(cr, *FLineLeft)
				#else
					WLet(FLineLeft, WStr(z + 1))
					If pRenderTarget = 0 Then
						GetTextExtentPoint32(bufDC, FLineLeft, Len(*FLineLeft), @sz)
						SetRect(@rc, ScaleX(CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), ScaleX(LeftMargin - 25 + CodePaneX), ScaleY((i - VScrollPos + 1) * dwCharY + CodePaneY))
						'SelectObject(bufDC, This.Canvas.Font.Handle)
						This.Canvas.Brush.Color = LineNumbers.Background
						'SelectObject(bufDC, This.Canvas.Brush.Handle)
						FillRect bufDC, @rc, This.Canvas.Brush.Handle
						SetBkMode(bufDC, TRANSPARENT)
						SetTextColor(bufDC, LineNumbers.Foreground)
						TextOut(bufDC, ScaleX(LeftMargin - 25 + CodePaneX) - sz.cx, ScaleY((i - VScrollPos) * dwCharY + CodePaneY), FLineLeft, Len(*FLineLeft))
						SetBkMode(bufDC, OPAQUE)
					Else
						Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(LineNumbers.ForegroundRed, LineNumbers.ForegroundGreen, LineNumbers.ForegroundBlue, 1.0)
						If pBrushForeground = 0 Then
							pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
						Else
							pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
						End If
						Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(LineNumbers.BackgroundRed, LineNumbers.BackgroundGreen, LineNumbers.BackgroundBlue, 1.0)
						If pBrushBackground= 0 Then
							pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
						Else
							pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
						End If
						pDWriteFactory->lpVtbl->CreateTextLayout(pDWriteFactory, FLineLeft, Len(*FLineLeft), pFormat, sz.cx + 100, sz.cy + 100, @pLayout)
						If pLayout <> 0 Then
							pLayout->lpVtbl->GetMetrics(pLayout, @Metrics)
							sz.cx = Metrics.widthIncludingTrailingWhitespace
							sz.cy = Metrics.height + 1
							SetRect(@rc, ScaleX(CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), ScaleX(LeftMargin - 25 + CodePaneX), ScaleY((i - VScrollPos + 1) * dwCharY + CodePaneY))
							pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
							pRenderTarget->lpVtbl->DrawTextLayout(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 25 + CodePaneX) - sz.cx, ScaleY((i - VScrollPos) * dwCharY + CodePaneY) + 1), pLayout, Cast(ID2D1Brush Ptr, pBrushForeground), D2D1_DRAW_TEXT_OPTIONS_ENABLE_COLOR_FONT)
							pLayout->lpVtbl->Release(pLayout): pLayout = 0
						End If
					End If
				#endif
				#ifdef __USE_GTK__
					cairo_rectangle(cr, ScaleX(LeftMargin - 25 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), ScaleX(LeftMargin + CodePaneX), ScaleY((i - VScrollPos + 1) * dwCharY + CodePaneY), True)
					cairo_set_source_rgb(cr, NormalText.BackgroundRed, NormalText.BackgroundGreen, NormalText.BackgroundBlue)
					cairo_fill (cr)
				#else
					SetRect(@rc, ScaleX(LeftMargin - 25 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), ScaleX(LeftMargin + CodePaneX), ScaleY(Min(IIf(bDividedY AndAlso zz = 0, iDividedY, (i - VScrollPos + 1) * dwCharY), (i - VScrollPos + 1) * dwCharY) + CodePaneY))
					If pRenderTarget = 0 Then
						This.Canvas.Brush.Color = NormalText.Background
						FillRect bufDC, @rc, This.Canvas.Brush.Handle
					Else
						Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(NormalText.BackgroundRed, NormalText.BackgroundGreen, NormalText.BackgroundBlue, 1.0)
						If pBrushBackground= 0 Then
							pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
						Else
							pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
						End If
						pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
					End If
				#endif
				If FECLine->Breakpoint Then
					#ifdef __USE_GTK__
						'like Windows: at the left of the line numbers, filled with the color of the breakpoint
						cairo_save(cr)
						cairo_new_path(cr)
						cairo_arc(cr, ScaleX(2 + CodePaneX + (dwCharY - 4) / 2), ScaleY((i - VScrollPos) * dwCharY + 2 + CodePaneY + (dwCharY - 4) / 2), ScaleX((dwCharY - 4) / 2), 0, 2 * G_PI)
						cairo_set_source_rgb(cr, Breakpoints.IndicatorRed, Breakpoints.IndicatorGreen, Breakpoints.IndicatorBlue)
						cairo_fill_preserve(cr)
						cairo_set_source_rgb(cr, IndicatorLines.ForegroundRed, IndicatorLines.ForegroundGreen, IndicatorLines.ForegroundBlue)
						cairo_set_line_width(cr, 1)
						cairo_stroke(cr)
						cairo_restore(cr)
					#else
						If pRenderTarget = 0 Then
							This.Canvas.Pen.Color = IndicatorLines.Foreground
							This.Canvas.Brush.Color = Breakpoints.Indicator
							SelectObject(bufDC, This.Canvas.Brush.Handle)
							SelectObject(bufDC, This.Canvas.Pen.Handle)
							Ellipse bufDC, ScaleX(2 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 2 + CodePaneY), ScaleX(dwCharY - 2 + CodePaneX), ScaleY((i - VScrollPos + 1) * dwCharY - 2 + CodePaneY)
						Else
							Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(IndicatorLines.ForegroundRed, IndicatorLines.ForegroundGreen, IndicatorLines.ForegroundBlue, 1.0)
							If pBrushForeground = 0 Then
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
							Else
								pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
							End If
							Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(Breakpoints.BackgroundRed, Breakpoints.BackgroundGreen, Breakpoints.BackgroundBlue, 1.0)
							If pBrushBackground= 0 Then
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
							Else
								pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
							End If
							pRenderTarget->lpVtbl->FillEllipse(pRenderTarget, @Type<D2D1_ELLIPSE>(Type<D2D1_POINT_2F>(ScaleX(2 + CodePaneX + (dwCharY - 4) / 2), ScaleY((i - VScrollPos) * dwCharY + 2 + CodePaneY + (dwCharY - 4) / 2)), ScaleX((dwCharY - 4) / 2), ScaleY((dwCharY - 4) / 2)), Cast(ID2D1Brush Ptr, pBrushBackground))
							pRenderTarget->lpVtbl->DrawEllipse(pRenderTarget, @Type<D2D1_ELLIPSE>(Type<D2D1_POINT_2F>(ScaleX(2 + CodePaneX + (dwCharY - 4) / 2), ScaleY((i - VScrollPos) * dwCharY + 2 + CodePaneY + (dwCharY - 4) / 2)), ScaleX((dwCharY - 4) / 2), ScaleY((dwCharY - 4) / 2)), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
						End If
					#endif
				End If
				If FECLine->Bookmark Then
					#ifdef __USE_GTK__
						'like Windows: at the left of the line numbers
						Var x = 2, y = (i - VScrollPos) * dwCharY + 4
						Var width1 = dwCharY - 4, height1 = dwCharY - 8, radius = 2
						cairo_set_source_rgb(cr, Bookmarks.IndicatorRed, Bookmarks.IndicatorGreen, Bookmarks.IndicatorBlue)
						cairo_move_to cr, ScaleX(x + CodePaneX) - 0.5, ScaleY(y + radius + CodePaneY) - 0.5
						cairo_arc (cr, ScaleX(x + radius + CodePaneX) - 0.5, ScaleY(y + radius + CodePaneY) - 0.5, ScaleX(radius), G_PI, -G_PI / 2)
						cairo_line_to (cr, ScaleX(x + width1 - radius + CodePaneX) - 0.5, ScaleY(y + CodePaneY) - 0.5)
						cairo_arc (cr, ScaleX(x + width1 - radius + CodePaneX) - 0.5, ScaleY(y + radius + CodePaneY) - 0.5, ScaleX(radius), -G_PI / 2, 0)
						cairo_line_to (cr, ScaleX(x + width1 + CodePaneX) - 0.5, ScaleY(y + height1 - radius + CodePaneY) - 0.5)
						cairo_arc (cr, ScaleX(x + width1 - radius + CodePaneX) - 0.5, ScaleY(y + height1 - radius + CodePaneY) - 0.5, ScaleX(radius), 0, G_PI / 2)
						cairo_line_to (cr, ScaleX(x + radius + CodePaneX) - 0.5, ScaleY(y + height1 + CodePaneY) - 0.5)
						cairo_arc (cr, ScaleX(x + radius + CodePaneX) - 0.5, ScaleY(y + height1 - radius + CodePaneY) - 0.5, ScaleX(radius), G_PI / 2, G_PI)
						cairo_close_path cr
						cairo_fill_preserve(cr)
						cairo_set_source_rgb(cr, IndicatorLines.ForegroundRed, IndicatorLines.ForegroundGreen, IndicatorLines.ForegroundBlue)
						cairo_stroke(cr)
					#else
						If pRenderTarget = 0 Then
							This.Canvas.Pen.Color = IndicatorLines.Foreground
							This.Canvas.Brush.Color = Bookmarks.Indicator
							'					SelectObject(bufDC, This.Canvas.Brush.Handle)
							'					SelectObject(bufDC, This.Canvas.Pen.Handle)
							RoundRect bufDC, ScaleX(2 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 4 + CodePaneY), ScaleX(dwCharY - 2 + CodePaneX), ScaleY((i - VScrollPos + 1) * dwCharY - 4 + CodePaneY), ScaleX(5), ScaleY(5)
						Else
							Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(IndicatorLines.ForegroundRed, IndicatorLines.ForegroundGreen, IndicatorLines.ForegroundBlue, 1.0)
							If pBrushForeground = 0 Then
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
							Else
								pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
							End If
							Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(Bookmarks.BackgroundRed, Bookmarks.BackgroundGreen, Bookmarks.BackgroundBlue, 1.0)
							If pBrushBackground= 0 Then
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
							Else
								pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
							End If
							pRenderTarget->lpVtbl->FillRoundedRectangle(pRenderTarget, @Type<D2D1_ROUNDED_RECT>(Type<D2D1_RECT_F>(ScaleX(2 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 4 + CodePaneY) + 1, ScaleX(dwCharY - 2 + CodePaneX) - 1, ScaleY((i - VScrollPos + 1) * dwCharY - 4 + CodePaneY) - 1), ScaleX(2.5), ScaleY(2.5)), Cast(ID2D1Brush Ptr, pBrushBackground))
						End If
					#endif
				End If
				#ifdef __USE_GTK__
					cairo_set_source_rgb(cr, FoldLines.ForegroundRed, FoldLines.ForegroundGreen, FoldLines.ForegroundBlue)
				#endif
				If SyntaxEdit AndAlso Not Content.CStyle Then
					#ifdef __USE_WINAPI__
						If pRenderTarget <> 0 Then
							Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(FoldLines.ForegroundRed, FoldLines.ForegroundGreen, FoldLines.ForegroundBlue, 1.0)
							If pBrushForeground = 0 Then
								pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
							Else
								pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
							End If
						End If
					#endif
					If ShowHorizontalSeparatorLines AndAlso CBool(FECLineNext <> 0) AndAlso FECLineNext->Visible Then
						For ii As Integer = 0 To FECLineNext->Statements.Count - 1
							FECStatement = FECLineNext->Statements.Items[ii]
							If (FECStatement->ConstructionIndex >= C_P_Region) AndAlso (FECStatement->ConstructionPart = 0) Then
								#ifdef __USE_GTK__
									cairo_move_to(cr, ScaleX(LeftMargin + CodePaneX) - 0.5, ScaleY((i + 1 - VScrollPos) * dwCharY + CodePaneY) - 0.5)
									cairo_line_to(cr, ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, dwClientX)) - 0.5, ScaleY((i + 1 - VScrollPos) * dwCharY + CodePaneY) - 0.5)
									cairo_stroke (cr)
								#else
									If pRenderTarget = 0 Then
										This.Canvas.Pen.Color = FoldLines.Foreground
										MoveToEx bufDC, ScaleX(LeftMargin + CodePaneX), ScaleY((i + 1 - VScrollPos) * dwCharY + CodePaneY), 0
										LineTo bufDC, ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, dwClientX)), ScaleY((i + 1 - VScrollPos) * dwCharY + CodePaneY)
									Else
										pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin + CodePaneX), ScaleY((i + 1 - VScrollPos) * dwCharY + CodePaneY) + 1), Type<D2D1_POINT_2F>(ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, dwClientX)), ScaleY((i + 1 - VScrollPos) * dwCharY + CodePaneY) + 1), pBrushForeground, 1)
									End If
								#endif
								Exit For
							End If
						Next ii
					End If
					If FECLine->Collapsible Then
						#ifdef __USE_GTK__
							'cairo_set_source_rgb(cr, abs(GetRed(clGray) / 255.0), abs(GetGreen(clGray) / 255.0), abs(GetBlue(clGray) / 255.0))
							cairo_rectangle(cr, ScaleX(LeftMargin - 15 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 4 + CodePaneY) - 0.5, ScaleX(LeftMargin - 7 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 12 + CodePaneY) - 0.5, True)
							cairo_move_to(cr, ScaleX(LeftMargin - 13 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 8 + CodePaneY) - 0.5)
							cairo_line_to(cr, ScaleX(LeftMargin - 9 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 8 + CodePaneY) - 0.5)
							If ShowHorizontalSeparatorLines Then
								For ii As Integer = 0 To FECLine->Statements.Count - 1
									FECStatement = FECLine->Statements.Items[ii]
									If (FECStatement->ConstructionIndex >= C_P_Region) AndAlso (FECStatement->ConstructionPart = 0) Then
										cairo_move_to(cr, ScaleX(LeftMargin + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + CodePaneY) - 0.5)
										cairo_line_to(cr, ScaleX(dwClientX + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + CodePaneY) - 0.5)
										Exit For
									End If
								Next ii
							End If
							cairo_stroke (cr)
						#else
							If pRenderTarget = 0 Then
								This.Canvas.Pen.Color = FoldLines.Foreground
								This.Canvas.Brush.Color = NormalText.Background
								'						SelectObject(bufDC, This.Canvas.Brush.Handle)
								'						SelectObject(bufDC, This.Canvas.Pen.Handle)
								Rectangle bufDC, ScaleX(LeftMargin - 15 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 3 + CodePaneY), ScaleX(LeftMargin - 6 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 12 + CodePaneY)
								MoveToEx bufDC, ScaleX(LeftMargin - 13 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 7 + CodePaneY), 0
								LineTo bufDC, ScaleX(LeftMargin - 8 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 7 + CodePaneY)
							Else
								pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(CInt(ScaleX(LeftMargin - 15 + CodePaneX)) + 1, CInt(ScaleY((i - VScrollPos) * dwCharY + 3 + CodePaneY)) + 1, CInt(ScaleX(LeftMargin - 6 + CodePaneX)), CInt(ScaleY((i - VScrollPos) * dwCharY + 12 + CodePaneY))), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
								pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(CInt(ScaleX(LeftMargin - 13 + CodePaneX)), CInt(ScaleY((i - VScrollPos) * dwCharY + 7 + CodePaneY)) + 1), Type<D2D1_POINT_2F>(CInt(ScaleX(LeftMargin - 8 + CodePaneX)), CInt(ScaleY((i - VScrollPos) * dwCharY + 7 + CodePaneY)) + 1), pBrushForeground, 1, NULL)
							End If
							If ShowHorizontalSeparatorLines Then
								For ii As Integer = 0 To FECLine->Statements.Count - 1
									FECStatement = FECLine->Statements.Items[ii]
									If (FECStatement->ConstructionIndex >= C_P_Region) AndAlso (FECStatement->ConstructionPart = 0) Then
										If pRenderTarget = 0 Then
											MoveToEx bufDC, ScaleX(LeftMargin + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + CodePaneY), 0
											LineTo bufDC, ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, dwClientX)), ScaleY((i - VScrollPos) * dwCharY + CodePaneY)
										Else
											pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(CInt(ScaleX(LeftMargin + CodePaneX)), CInt(ScaleY((i - VScrollPos) * dwCharY + CodePaneY)) + 1), Type<D2D1_POINT_2F>(CInt(ScaleX(IIf(bDividedX AndAlso zz = 0, iDividedX, dwClientX))), CInt(ScaleY((i - VScrollPos) * dwCharY + CodePaneY)) + 1), pBrushForeground, 1)
										End If
										Exit For
									End If
								Next ii
							End If
						#endif
						If OldCollapseIndex > 0 Then
							#ifdef __USE_GTK__
								cairo_move_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 0 + CodePaneY) - 0.5)
								cairo_line_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 4 + CodePaneY) - 0.5)
								cairo_stroke (cr)
							#else
								If pRenderTarget = 0 Then
									MoveToEx bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 0 + CodePaneY), 0
									LineTo bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 3 + CodePaneY)
								Else
									pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 0 + CodePaneY)), Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 3 + CodePaneY) + 1), pBrushForeground, 1)
								End If
							#endif
						End If
						If FECLine->Collapsed Then
							#ifdef __USE_GTK__
								cairo_move_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 6 + CodePaneY) - 0.5)
								cairo_line_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 10 + CodePaneY) - 0.5)
								cairo_stroke (cr)
							#else
								If pRenderTarget = 0 Then
									MoveToEx bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 5 + CodePaneY), 0
									LineTo bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 10 + CodePaneY)
								Else
									pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 5 + CodePaneY)), Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 10 + CodePaneY)), pBrushForeground, 1)
								End If
							#endif
						End If
						For ii As Integer = 0 To FECLine->Statements.IndexOf(FECLine->MainStatement) - 1
							FECStatement = FECLine->Statements.Items[ii]
							If FECStatement->ConstructionIndex >= 0 AndAlso Constructions(FECStatement->ConstructionIndex).Collapsible Then
								If FECStatement->ConstructionPart = 0 Then
									OldCollapseIndex += 1
								ElseIf FECStatement->ConstructionPart = 1 Then
									OldCollapseIndex -= FECStatement->ConstructionPart
								ElseIf FECStatement->ConstructionPart = 2 Then
									OldCollapseIndex = Max(0, OldCollapseIndex - 1 - FECStatement->ConstructionPart)
								End If
							End If
						Next ii
						If ((Not FECLine->Collapsed) AndAlso CBool(CollapseIndex > 0)) OrElse (FECLine->Collapsed AndAlso (CBool(OldCollapseIndex > 0) OrElse Not FECLine->CollapsedFully)) Then 'CBool(OldCollapseIndex = 0) AndAlso
							#ifdef __USE_GTK__
								cairo_move_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 12 + CodePaneY) - 0.5)
								cairo_line_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY) - 0.5)
								cairo_stroke (cr)
							#else
								If pRenderTarget = 0 Then
									MoveToEx bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 12 + CodePaneY), 0
									LineTo bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY)
								Else
									pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 12 + CodePaneY)), Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY) + 1), pBrushForeground, 1)
								End If
							#endif
						End If
					ElseIf OldCollapseIndex > 0 Then
						#ifdef __USE_GTK__
							cairo_set_source_rgb(cr, FoldLines.ForegroundRed, FoldLines.ForegroundGreen, FoldLines.ForegroundBlue)
							cairo_move_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + 0 + CodePaneY) - 0.5)
						#else
							If pRenderTarget = 0 Then
								This.Canvas.Pen.Color = FoldLines.Foreground
								This.Canvas.Brush.Color = NormalText.Background
								'						SelectObject(bufDC, This.Canvas.Brush.Handle)
								'						SelectObject(bufDC, This.Canvas.Pen.Handle)
								MoveToEx bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + 0 + CodePaneY), 0
							End If
						#endif
						If CollapseIndex = 0 Then
							#ifdef __USE_GTK__
								cairo_line_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) - 0.5)
								cairo_stroke (cr)
							#else
								If pRenderTarget = 0 Then
									LineTo bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY)
								Else
									pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 0 + CodePaneY)), Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) + 1), pBrushForeground, 1)
								End If
							#endif
						Else
							#ifdef __USE_GTK__
								cairo_line_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY) - 0.5)
								cairo_stroke (cr)
							#else
								If pRenderTarget = 0 Then
									LineTo bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY)
								Else
									pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + 0 + CodePaneY)), Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + dwCharY + CodePaneY) + 1), pBrushForeground, 1)
								End If
							#endif
						End If
						If FECLine->ConstructionIndex >= 0 AndAlso CInt(Constructions(FECLine->ConstructionIndex).Collapsible) And CInt(FECLine->ConstructionPart = 2) Then
							#ifdef __USE_GTK__
								cairo_move_to(cr, ScaleX(LeftMargin - 11 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) - 0.5)
								cairo_line_to(cr, ScaleX(LeftMargin - 6 + CodePaneX) - 0.5, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) - 0.5)
								cairo_stroke (cr)
							#else
								If pRenderTarget = 0 Then
									MoveToEx bufDC, ScaleX(LeftMargin - 11 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY), 0
									LineTo bufDC, ScaleX(LeftMargin - 6 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY)
								Else
									pRenderTarget->lpVtbl->DrawLine(pRenderTarget, Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 11 + CodePaneX) + 1, ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) + 1), Type<D2D1_POINT_2F>(ScaleX(LeftMargin - 6 + CodePaneX), ScaleY((i - VScrollPos) * dwCharY + dwCharY / 2 + CodePaneY) + 1), pBrushForeground, 1)
								End If
							#endif
						End If
					End If
					#ifdef __USE_WINAPI__
						If pRenderTarget <> 0 Then
							If pBrushForeground Then pBrushForeground->lpVtbl->Release(pBrushForeground): pBrushForeground = 0
						End If
					#endif
				End If
				'If i - VScrollPos > vlc1 Then Exit For 'AndAlso Not ChangeCase
				OldCollapseIndex = CollapseIndex
			Next z
			#ifdef __USE_GTK__
				cairo_rectangle (cr, ScaleX(CodePaneX), ScaleY(Min(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY), (OldI - VScrollPos + 1) * dwCharY + CodePaneY)), ScaleX(LeftMargin - 25 + CodePaneX), ScaleY(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY)), True)
				cairo_set_source_rgb(cr, LineNumbers.BackgroundRed, LineNumbers.BackgroundGreen, LineNumbers.BackgroundBlue)
				cairo_fill (cr)
				cairo_rectangle (cr, ScaleX(LeftMargin - 25 + CodePaneX), ScaleY(Min(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY), (Max(0, OldI - VScrollPos + 1)) * dwCharY + CodePaneY)), ScaleX(LeftMargin + CodePaneX), ScaleY(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY)), True)
				cairo_set_source_rgb(cr, NormalText.BackgroundRed, NormalText.BackgroundGreen, NormalText.BackgroundBlue)
				cairo_fill (cr)
				If CaretOn AndAlso HCaretPos >= 0 Then
					'#ifdef __USE_GTK3__
					'	cairo_set_source_rgb(cr, NormalText.ForegroundRed, NormalText.ForegroundGreen, NormalText.ForegroundBlue)
					'	gtk_render_insertion_cursor(gtk_widget_get_style_context(widget), cr, HCaretPos, VCaretPos, layout, 0, PANGO_DIRECTION_LTR)
					'#else
					'2 pixels and the inverted background: with 0.5 pixels in the color of the text the caret was hardly seen,
					'on the colored lines (breakpoint, current line of the debugger, highlighted text) also not
					cairo_save(cr)
					cairo_rectangle (cr, ScaleX(HCaretPos), ScaleY(VCaretPos), ScaleX(HCaretPos) + 2, ScaleY(VCaretPos + dwCharY), True)
					cairo_set_source_rgb(cr, 1, 1, 1)
					cairo_set_operator(cr, CAIRO_OPERATOR_DIFFERENCE)
					cairo_fill (cr)
					cairo_restore(cr)
					'#endif
				End If
				'cairo_paint(cr)
			#else
				SetRect(@rc, ScaleX(CodePaneX), ScaleY(Min(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY), (Max(0, OldI - VScrollPos + 1)) * dwCharY + CodePaneY)), ScaleX(LeftMargin - 25 + CodePaneX), ScaleY(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY)))
				If pRenderTarget = 0 Then
					This.Canvas.Brush.Color = LineNumbers.Background
					FillRect bufDC, @rc, This.Canvas.Brush.Handle
				Else
					Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(LineNumbers.BackgroundRed, LineNumbers.BackgroundGreen, LineNumbers.BackgroundBlue, 1.0)
					If pBrushBackground= 0 Then
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
					Else
						pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
					End If
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
				End If
				SetRect(@rc, ScaleX(LeftMargin - 25 + CodePaneX), ScaleY(Min(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY), (Max(0, OldI - VScrollPos + 1)) * dwCharY + CodePaneY)), ScaleX(LeftMargin + CodePaneX), ScaleY(IIf(bDividedY AndAlso zz = 0, iDividedY, dwClientY)))
				If pRenderTarget = 0 Then
					This.Canvas.Brush.Color = NormalText.Background
					FillRect bufDC, @rc, This.Canvas.Brush.Handle
				Else
					Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(NormalText.ForegroundRed, NormalText.ForegroundGreen, NormalText.ForegroundBlue, 1.0)
					If pBrushForeground = 0 Then
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
					Else
						pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
					End If
					Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(NormalText.BackgroundRed, NormalText.BackgroundGreen, NormalText.BackgroundBlue, 1.0)
					If pBrushBackground= 0 Then
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
					Else
						pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
					End If
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
					If CaretOn AndAlso HCaretPos >= 0 Then
						pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(ScaleX(HCaretPos) + 1, ScaleY(VCaretPos) + 1, ScaleX(HCaretPos) + 1, ScaleY(VCaretPos + dwCharY)), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
					End If
				End If
			#endif
			OldPaintedVScrollPos(zz) = VScrollPos
			OldPaintedHScrollPos(zz) = HScrollPos
		Next zz
		#ifdef __USE_WINAPI__
			If pRenderTarget <> 0 Then
				Dim As D2D1_COLOR_F clr, clrFG
				If g_darkModeEnabled Then
					clrFG = Type<D2D1_COLOR_F>(23 / 255.0, 23 / 255.0, 23 / 255.0, 1.0)
					clr = Type<D2D1_COLOR_F>(Abs(GetRed(darkBkColor) / 255.0), Abs(GetGreen(darkBkColor) / 255.0), Abs(GetBlue(darkBkColor) / 255.0), 1.0)
				Else
					clrFG = Type<D2D1_COLOR_F>(217 / 255.0, 217 / 255.0, 217 / 255.0, 1.0)
					clr = Type<D2D1_COLOR_F>(Abs(GetRed(clBtnFace) / 255.0), Abs(GetGreen(clBtnFace) / 255.0), Abs(GetBlue(clBtnFace) / 255.0), 1.0)
				End If
				If pBrushForeground = 0 Then
					pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clrFG, 0, @pBrushForeground)
				Else
					pBrushForeground->lpVtbl->SetColor(pBrushForeground, @clrFG)
				End If
				If pBrushBackground = 0 Then
					pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
				Else
					pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
				End If
			End If
		#endif
		If Not bDividedX Then
			#ifdef __USE_GTK__
				cairo_rectangle(cr, 0, ScaleY(dwClientY - horizontalScrollBarHeight), ScaleX(7), ScaleY(dwClientY), True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, Abs(GetRed(darkBkColor) / 255.0), Abs(GetGreen(darkBkColor) / 255.0), Abs(GetBlue(darkBkColor) / 255.0))
				Else
					cairo_set_source_rgb(cr, Abs(GetRed(clBtnFace) / 255.0), Abs(GetGreen(clBtnFace) / 255.0), Abs(GetBlue(clBtnFace) / 255.0))
				End If
				cairo_fill (cr)
				cairo_rectangle(cr, 0 + 0.5, ScaleY(dwClientY - horizontalScrollBarHeight) + 0.5, ScaleX(7) - 0.5, ScaleY(dwClientY) - 0.5, True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, 23 / 255.0, 23 / 255.0, 23 / 255.0)
				Else
					cairo_set_source_rgb(cr, 217 / 255.0, 217 / 255.0, 217 / 255.0)
				End If
				cairo_stroke (cr)
			#else
				SetRect(@rc, 0, ScaleY(dwClientY - 17), ScaleX(7), ScaleY(dwClientY))
				If pRenderTarget = 0 Then
					If g_darkModeEnabled Then
						This.Canvas.Pen.Color = BGR(23, 23, 23)
						This.Canvas.Brush.Color = darkBkColor
					Else
						This.Canvas.Pen.Color = BGR(217, 217, 217)
						This.Canvas.Brush.Color = clBtnFace
					End If
					Rectangle bufDC, rc.Left, rc.Top, rc.Right, rc.Bottom
				Else
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
					pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
				End If
			#endif
		End If
		If Not bDividedY Then
			#ifdef __USE_GTK__
				cairo_rectangle(cr, ScaleX(dwClientX - verticalScrollBarWidth), 0, ScaleX(dwClientX), ScaleY(7), True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, Abs(GetRed(darkBkColor) / 255.0), Abs(GetGreen(darkBkColor) / 255.0), Abs(GetBlue(darkBkColor) / 255.0))
				Else
					cairo_set_source_rgb(cr, Abs(GetRed(clBtnFace) / 255.0), Abs(GetGreen(clBtnFace) / 255.0), Abs(GetBlue(clBtnFace) / 255.0))
				End If
				cairo_fill (cr)
				cairo_rectangle(cr, ScaleX(dwClientX - verticalScrollBarWidth) + 0.5, 0 + 0.5, ScaleX(dwClientX) - 0.5, ScaleY(7) - 0.5, True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, 23 / 255.0, 23 / 255.0, 23 / 255.0)
				Else
					cairo_set_source_rgb(cr, 217 / 255.0, 217 / 255.0, 217 / 255.0)
				End If
				cairo_stroke (cr)
			#else
				SetRect(@rc, ScaleX(dwClientX - 17), 0, ScaleX(dwClientX), ScaleY(7))
				If pRenderTarget = 0 Then
					If g_darkModeEnabled Then
						This.Canvas.Pen.Color = BGR(23, 23, 23)
						This.Canvas.Brush.Color = darkBkColor
					Else
						This.Canvas.Pen.Color = BGR(217, 217, 217)
						This.Canvas.Brush.Color = clBtnFace
					End If
					Rectangle bufDC, rc.Left, rc.Top, rc.Right, rc.Bottom
				Else
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
					pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
				End If
			#endif
		End If
		#ifdef __USE_GTK__
			cairo_rectangle(cr, ScaleX(dwClientX - verticalScrollBarWidth), ScaleY(dwClientY - horizontalScrollBarHeight), ScaleX(dwClientX), ScaleY(dwClientY), True)
			If g_darkModeEnabled Then
				cairo_set_source_rgb(cr, 23 / 255.0, 23 / 255.0, 23 / 255.0)
			Else
				cairo_set_source_rgb(cr, 217 / 255.0, 217 / 255.0, 217 / 255.0)
			End If
			cairo_fill (cr)
		#else
			'FillRect bufDC, @rc, This.Canvas.Brush.Handle
			SetRect(@rc, ScaleX(dwClientX - 17), ScaleY(dwClientY - 17), ScaleX(dwClientX), ScaleY(dwClientY))
			If pRenderTarget = 0 Then
				FillRect bufDC, @rc, This.Canvas.Brush.Handle
			Else
				pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
			End If
		#endif
		If bDividedX Then
			#ifdef __USE_GTK__
				cairo_rectangle(cr, ScaleX(iDividedX - verticalScrollBarWidth), ScaleY(dwClientY - horizontalScrollBarHeight), ScaleX(iDividedX), ScaleY(dwClientY), True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, 23 / 255.0, 23 / 255.0, 23 / 255.0)
				Else
					cairo_set_source_rgb(cr, 217 / 255.0, 217 / 255.0, 217 / 255.0)
				End If
				cairo_fill (cr)
			#else
				SetRect(@rc, ScaleX(iDividedX - 17), ScaleY(dwClientY - 17), ScaleX(iDividedX), ScaleY(dwClientY))
				If pRenderTarget = 0 Then
					FillRect bufDC, @rc, This.Canvas.Brush.Handle
				Else
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
				End If
			#endif
		End If
		If bDividedX Then
			#ifdef __USE_GTK__
				cairo_rectangle(cr, ScaleX(iDividedX), ScaleY(-1), ScaleX(iDividedX + 7), ScaleY(dwClientY + 1), True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, Abs(GetRed(darkBkColor) / 255.0), Abs(GetGreen(darkBkColor) / 255.0), Abs(GetBlue(darkBkColor) / 255.0))
				Else
					cairo_set_source_rgb(cr, Abs(GetRed(clBtnFace) / 255.0), Abs(GetGreen(clBtnFace) / 255.0), Abs(GetBlue(clBtnFace) / 255.0))
				End If
				cairo_fill (cr)
				cairo_rectangle(cr, ScaleX(iDividedX) + 0.5, ScaleY(-1) + 0.5, ScaleX(iDividedX + 7) - 0.5, ScaleY(dwClientY + 1) - 0.5, True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, 23 / 255.0, 23 / 255.0, 23 / 255.0)
				Else
					cairo_set_source_rgb(cr, 217 / 255.0, 217 / 255.0, 217 / 255.0)
				End If
				cairo_stroke (cr)
			#else
				SetRect(@rc, ScaleX(iDividedX), -1, ScaleX(iDividedX + 7), ScaleY(dwClientY) + 1)
				If pRenderTarget = 0 Then
					If g_darkModeEnabled Then
						This.Canvas.Pen.Color = BGR(130, 135, 144)
						This.Canvas.Brush.Color = darkBkColor
					Else
						This.Canvas.Pen.Color = BGR(217, 217, 217)
						This.Canvas.Brush.Color = clBtnFace
					End If
					Rectangle bufDC, rc.Left, rc.Top, rc.Right, rc.Bottom
				Else
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
					pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
				End If
			#endif
		ElseIf bDividedY Then
			#ifdef __USE_GTK__
				cairo_rectangle(cr, ScaleX(-1), ScaleY(iDividedY), ScaleX(dwClientX + 1), ScaleY(iDividedY + 7), True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, Abs(GetRed(darkBkColor) / 255.0), Abs(GetGreen(darkBkColor) / 255.0), Abs(GetBlue(darkBkColor) / 255.0))
				Else
					cairo_set_source_rgb(cr, Abs(GetRed(clBtnFace) / 255.0), Abs(GetGreen(clBtnFace) / 255.0), Abs(GetBlue(clBtnFace) / 255.0))
				End If
				cairo_fill (cr)
				cairo_rectangle(cr, ScaleX(-1) + 0.5, ScaleY(iDividedY) + 0.5, ScaleX(dwClientX + 1) - 0.5, ScaleY(iDividedY + 7) - 0.5, True)
				If g_darkModeEnabled Then
					cairo_set_source_rgb(cr, 23 / 255.0, 23 / 255.0, 23 / 255.0)
				Else
					cairo_set_source_rgb(cr, 217 / 255.0, 217 / 255.0, 217 / 255.0)
				End If
				cairo_stroke (cr)
			#else
				SetRect(@rc, -1, ScaleY(iDividedY), ScaleX(dwClientX) + 1, ScaleY(iDividedY + 7))
				If pRenderTarget = 0 Then
					If g_darkModeEnabled Then
						This.Canvas.Pen.Color = BGR(130, 135, 144)
						This.Canvas.Brush.Color = darkBkColor
					Else
						This.Canvas.Pen.Color = BGR(217, 217, 217)
						This.Canvas.Brush.Color = clBtnFace
					End If
					Rectangle bufDC, rc.Left, rc.Top, rc.Right, rc.Bottom
				Else
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
					pRenderTarget->lpVtbl->DrawRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushForeground), 1, NULL)
				End If
			#endif
		End If
		
		If bInDivideX Then
			#ifdef __USE_GTK__
				cairo_rectangle(cr, ScaleX(iDivideX), 0, ScaleX(iDivideX + 5), ScaleY(dwClientY), True)
				cairo_set_source_rgb (cr, 1.0, 1.0, 1.0)
				cairo_set_operator (cr, CAIRO_OPERATOR_DIFFERENCE)
				cairo_fill(cr)
			#else
				SetRect(@rc, ScaleX(iDivideX), 0, ScaleX(iDivideX + 5), ScaleY(dwClientY))
				If pRenderTarget = 0 Then
					InvertRect bufDC, @rc
				Else
					Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(0.0, 0.0, 0.0, 1.0)
					If pBrushBackground= 0 Then
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
					Else
						pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
					End If
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
				End If
			#endif
		ElseIf bInDivideY Then
			#ifdef __USE_GTK__
				cairo_rectangle(cr, 0, ScaleY(iDivideY), ScaleX(dwClientX), ScaleY(iDivideY + 5), True)
				cairo_set_source_rgb (cr, 1.0, 1.0, 1.0)
				cairo_set_operator (cr, CAIRO_OPERATOR_DIFFERENCE)
				cairo_fill(cr)
			#else
				SetRect(@rc, 0, ScaleY(iDivideY), ScaleX(dwClientX), ScaleY(iDivideY + 5))
				If pRenderTarget = 0 Then
					InvertRect bufDC, @rc
				Else
					Dim clr As D2D1_COLOR_F = Type<D2D1_COLOR_F>(0.0, 0.0, 0.0, 1.0)
					If pBrushBackground= 0 Then
						pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @clr, 0, @pBrushBackground)
					Else
						pBrushBackground->lpVtbl->SetColor(pBrushBackground, @clr)
					End If
					pRenderTarget->lpVtbl->FillRectangle(pRenderTarget, @Type<D2D1_RECT_F>(rc.Left, rc.Top, rc.Right, rc.Bottom), Cast(ID2D1Brush Ptr, pBrushBackground))
				End If
			#endif
		End If
		#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
			If bInMiddleScroll Then
				#ifdef __USE_GTK__
					'					cairo_set_source_rgb(cr, Abs(GetRed(clMaroon) / 255.0), Abs(GetGreen(clMaroon) / 255.0), Abs(GetBlue(clMaroon) / 255.0))
					'					cairo_arc(cr, LeftMargin - 11 - 0.5, (i - VScrollPos) * dwCharY + 8 - 0.5, 5, 0, 2 * G_PI)
					'					cairo_fill_preserve(cr)
					'					cairo_set_source_rgb(cr, 0.0, 0.0, 0.0)
					'					cairo_stroke(cr)
				#else
					If pRenderTarget = 0 Then
						This.Canvas.Pen.Color = SpaceIdentifiers.Foreground
						This.Canvas.Brush.Color = SpaceIdentifiers.Foreground
						'					SelectObject(bufDC, This.Canvas.Pen.Handle)
						'					SelectObject(bufDC, This.Canvas.Brush.Handle)
						Ellipse bufDC, ScaleX(MButtonX + 10), ScaleY(MButtonY + 10), ScaleX(MButtonX + 14), ScaleY(MButtonY + 14)
						Dim pPoint1(3) As ..Point = {(ScaleX(MButtonX + 11), ScaleY(MButtonY + 1)), (ScaleX(MButtonX + 7), ScaleY(MButtonY + 5)), (ScaleX(MButtonX + 16), ScaleY(MButtonY + 5)), (ScaleX(MButtonX + 12), ScaleY(MButtonY + 1))}
						Polygon(bufDC, @pPoint1(0), 4)
						Dim pPoint2(3) As ..Point = {(ScaleX(MButtonX + 11), ScaleY(MButtonY + 22)), (ScaleX(MButtonX + 7), ScaleY(MButtonY + 18)), (ScaleX(MButtonX + 16), ScaleY(MButtonY + 18)), (ScaleX(MButtonX + 12), ScaleY(MButtonY + 22))}
						Polygon(bufDC, @pPoint2(0), 4)
						Dim pPoint3(3) As ..Point = {(ScaleX(MButtonX + 1), ScaleY(MButtonY + 11)), (ScaleX(MButtonX + 5), ScaleY(MButtonY + 7)), (ScaleX(MButtonX + 5), ScaleY(MButtonY + 16)), (ScaleX(MButtonX + 1), ScaleY(MButtonY + 12))}
						Polygon(bufDC, @pPoint3(0), 4)
						Dim pPoint4(3) As ..Point = {(ScaleX(MButtonX + 22), ScaleY(MButtonY + 11)), (ScaleX(MButtonX + 18), ScaleY(MButtonY + 7)), (ScaleX(MButtonX + 18), ScaleY(MButtonY + 16)), (ScaleX(MButtonX + 22), ScaleY(MButtonY + 12))}
						Polygon(bufDC, @pPoint4(0), 4)
					Else
						Dim ClrFG As D2D1_COLOR_F = Type<D2D1_COLOR_F>(SpaceIdentifiers.ForegroundRed, SpaceIdentifiers.ForegroundGreen, SpaceIdentifiers.ForegroundBlue, 1.0)
						If pBrushForeground = 0 Then
							pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrFG, 0, @pBrushForeground)
						Else
							pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrFG)
						End If
						pRenderTarget->lpVtbl->FillEllipse(pRenderTarget, @Type<D2D1_ELLIPSE>(Type<D2D1_POINT_2F>(ScaleX(MButtonX + 10 + 2), ScaleY(MButtonY + 10 + 2)), ScaleX(2), ScaleY(2)), Cast(ID2D1Brush Ptr, pBrushForeground))
						Dim pPoint1(3) As D2D1_POINT_2F = { _
						(ScaleX(MButtonX + 11), ScaleY(MButtonY + 1)), _
						(ScaleX(MButtonX + 7),  ScaleY(MButtonY + 5)), _
						(ScaleX(MButtonX + 16), ScaleY(MButtonY + 5)), _
						(ScaleX(MButtonX + 11), ScaleY(MButtonY + 1)) }
						
						Dim pPoint2(3) As D2D1_POINT_2F = { _
						(ScaleX(MButtonX + 11), ScaleY(MButtonY + 22)), _
						(ScaleX(MButtonX + 7),  ScaleY(MButtonY + 18)), _
						(ScaleX(MButtonX + 16), ScaleY(MButtonY + 18)), _
						(ScaleX(MButtonX + 11), ScaleY(MButtonY + 22)) }
						
						Dim pPoint3(3) As D2D1_POINT_2F = { _
						(ScaleX(MButtonX + 1),  ScaleY(MButtonY + 11)), _
						(ScaleX(MButtonX + 5),  ScaleY(MButtonY + 7)), _
						(ScaleX(MButtonX + 5),  ScaleY(MButtonY + 16)), _
						(ScaleX(MButtonX + 1),  ScaleY(MButtonY + 11)) }
						
						Dim pPoint4(3) As D2D1_POINT_2F = { _
						(ScaleX(MButtonX + 22), ScaleY(MButtonY + 11)), _
						(ScaleX(MButtonX + 18), ScaleY(MButtonY + 7)), _
						(ScaleX(MButtonX + 18), ScaleY(MButtonY + 16)), _
						(ScaleX(MButtonX + 22), ScaleY(MButtonY + 11)) }
						FillPolygon(pPoint1(), pRenderTarget, Cast(ID2D1Brush Ptr, pBrushForeground))
						FillPolygon(pPoint2(), pRenderTarget, Cast(ID2D1Brush Ptr, pBrushForeground))
						FillPolygon(pPoint3(), pRenderTarget, Cast(ID2D1Brush Ptr, pBrushForeground))
						FillPolygon(pPoint4(), pRenderTarget, Cast(ID2D1Brush Ptr, pBrushForeground))
					End If
				#endif
			End If
		#endif
		#ifdef __USE_GTK__
			If FDropIndicatorActive AndAlso FDropIndicatorLine >= 0 AndAlso FDropIndicatorLine < Content.Lines.Count AndAlso FDropIndicatorPane = ActiveCodePane Then
				Dim As Integer diCapY = GetCaretPosY(FDropIndicatorLine)
				Dim As Integer diCapX = TextWidth(GetTabbedText(.Left(Lines(FDropIndicatorLine), FDropIndicatorChar)))
				Dim As Integer diX = LeftMargin + diCapX - IIf(bDividedX AndAlso FDropIndicatorPane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX
				Dim As Integer diY = (diCapY - IIf(FDropIndicatorPane = 0, VScrollPosTop, VScrollPosBottom)) * dwCharY
				If FDropIndicatorPane = 1 Then
					If bDividedX AndAlso diX >= 0 Then diX += iDividedX + 7
					If bDividedY AndAlso diY >= 0 Then diY += iDividedY + 7
				End If
				If diY >= 0 AndAlso diY <= dwClientY - dwCharY AndAlso diX >= LeftMargin AndAlso diX <= dwClientX Then
					cairo_set_source_rgb(cr, SpaceIdentifiers.ForegroundRed, SpaceIdentifiers.ForegroundGreen, SpaceIdentifiers.ForegroundBlue)
					.cairo_rectangle(cr, ScaleX(diX), ScaleY(diY), 2, ScaleY(dwCharY))
					cairo_fill(cr)
				End If
			End If
		#else
			If FDropIndicatorActive AndAlso FDropIndicatorLine >= 0 AndAlso FDropIndicatorLine < Content.Lines.Count AndAlso FDropIndicatorPane = ActiveCodePane Then
				Dim As Integer diCapY = GetCaretPosY(FDropIndicatorLine)
				Dim As Integer diCapX = TextWidth(GetTabbedText(.Left(Lines(FDropIndicatorLine), FDropIndicatorChar)))
				
				Dim As Integer Ptr pDIHScrollPos, pDIVScrollPos
				If bDividedX AndAlso FDropIndicatorPane = 0 Then
					pDIHScrollPos = @HScrollPosLeft
				Else
					pDIHScrollPos = @HScrollPosRight
				End If
				If FDropIndicatorPane = 0 Then
					pDIVScrollPos = @VScrollPosTop
				Else
					pDIVScrollPos = @VScrollPosBottom
				End If
				
				Dim As Integer diX = LeftMargin + diCapX - *pDIHScrollPos * dwCharX
				Dim As Integer diY = (diCapY - *pDIVScrollPos) * dwCharY
				If FDropIndicatorPane = 1 Then
					If bDividedX AndAlso diX >= 0 Then diX += iDividedX + 7
					If bDividedY AndAlso diY >= 0 Then diY += iDividedY + 7
				End If
				
				If diY >= 0 AndAlso diY <= dwClientY - dwCharY AndAlso diX >= LeftMargin AndAlso diX <= dwClientX Then
					If pRenderTarget = 0 Then
						This.Canvas.Pen.Color = SpaceIdentifiers.Foreground
						This.Canvas.Brush.Color = SpaceIdentifiers.Foreground
						Dim As Rect rcDrop
						rcDrop.Left = ScaleX(diX)
						rcDrop.Right = ScaleX(diX) + 2
						rcDrop.Top = ScaleY(diY)
						rcDrop.Bottom = ScaleY(diY + dwCharY)
						FillRect bufDC, @rcDrop, This.Canvas.Brush.Handle
					Else
						Dim ClrDrop As D2D1_COLOR_F = Type<D2D1_COLOR_F>(SpaceIdentifiers.ForegroundRed, SpaceIdentifiers.ForegroundGreen, SpaceIdentifiers.ForegroundBlue, 1.0)
						If pBrushForeground = 0 Then
							pRenderTarget->lpVtbl->CreateSolidColorBrush(pRenderTarget, @ClrDrop, 0, @pBrushForeground)
						Else
							pBrushForeground->lpVtbl->SetColor(pBrushForeground, @ClrDrop)
						End If
						pRenderTarget->lpVtbl->DrawLine(pRenderTarget, _
						Type<D2D1_POINT_2F>(ScaleX(diX) + 1, ScaleY(diY)), _
						Type<D2D1_POINT_2F>(ScaleX(diX) + 1, ScaleY(diY + dwCharY)), _
						Cast(ID2D1SolidColorBrush Ptr, pBrushForeground), 2)
					End If
				End If
			End If
		#endif
		#ifdef __USE_WINAPI__
			If pRenderTarget <> 0 Then
				pRenderTarget->lpVtbl->EndDraw(pRenderTarget, 0, 0)
				pp.DirtyRectsCount = 0
				pp.pDirtyRects = 0
				pp.pScrollRect = 0
				pp.pScrollOffset = 0
				pSwapChain->lpVtbl->Present1(pSwapChain, 1, 0, @pp)
			Else
				BitBlt(hd, 0, 0, ScaleX(dwClientX), ScaleY(dwClientY), bufDC, 0, 0, SRCCOPY)
				'DeleteDC bufDC
				'DeleteObject bufBMP
				ReleaseDC FHandle, hd
				ShowCaret(FHandle)
			End If
		#elseif defined(__USE_WIN32_COMPAT__)
			'Web and Android: the caret hidden for the drawing (HideCaret above) is shown again, otherwise the count of
			'ShowCaret falls to 0 and the caret is not drawn (it does not blink)
			ShowCaret(FHandle)
		#endif
		This.Canvas.HandleSetted = False
		OlddwClientX = dwClientX
		OlddwClientY = dwClientY
		iOldSelStartLine = iSelStartLine
		iOldSelEndLine = iSelEndLine
		OldBracketsStartLine = BracketsStartLine
		OldBracketsEndLine = BracketsEndLine
		OldExecutedLine = CurExecutedLine
		OldCurWord = CurWord
		iOldDivideY = iDivideY
		iOldDividedY = iDividedY
		iOldDivideX = iDivideX
		iOldDividedX = iDividedX
		bOldDividedX = bDividedX
		bOldDividedY = bDividedY
		Exit Sub
		ErrHandler:
		MsgBox ErrDescription(Err) & " (" & Err & ") " & _
		"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
		"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
		"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
	End Sub
	
	Sub EditControl.PaintControl(bFull As Boolean = False, OnlyCursor As Boolean = False)
		#ifdef __USE_GTK__
			'PaintControlPriv
			bChanged = True
			If GTK_IS_WIDGET(widget) Then gtk_widget_queue_draw(widget)
		#elseif defined(__USE_WIN32_COMPAT__)
			'Web and Android: the canvas is drawn in its paint (CM_PAINT, then WM_PAINT), which calls PaintControlPriv
			'The window is the handle (Web: the address of the control, Android: the view)
			If Win32CompatPaintingWnd = This.Handle Then
				PaintControlPriv(bFull, OnlyCursor)
			Else
				Repaint
			End If
		#else
			PaintControlPriv(bFull, OnlyCursor)
		#endif
	End Sub
	
	Sub EditControl.Undo
		If curHistory <= 0 Then Exit Sub
		If OnUndoing Then OnUndoing(*Designer, This)
		curHistory = curHistory - 1
		_LoadFromHistory FHistory.Item(curHistory), True, FHistory.Item(curHistory + 1), True
		If OnUndo Then OnUndo(*Designer, This)
		ScrollToCaret
	End Sub
	
	Sub EditControl.Redo
		If curHistory >= FHistory.Count - 1 Then Exit Sub
		If OnRedoing Then OnRedoing(*Designer, This)
		curHistory = curHistory + 1
		_LoadFromHistory FHistory.Item(curHistory), False, FHistory.Item(curHistory - 1), True
		If OnRedo Then OnRedo(*Designer, This)
		ScrollToCaret
	End Sub
	
	Function EditControl.CharType(ByRef ch As WString) As Integer
		If ch = " " Then: Return 0
		ElseIf ch = Chr(13) Or ch = "" Then: Return 1
		ElseIf InStr(Symbols, ch) > 0 Then: Return 2
		Else: Return 3
		End If
	End Function
	
	Sub EditControl.WordLeft()
		Dim f As Integer
		Var item = Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))
		If FSelEndChar = 0 Then
			f = 1
		Else
			f = CharType(Mid(*item->Text, FSelEndChar - 1 + 1, 1))
		End If
		Dim c As Integer, i As Integer, j As Integer, k As Integer
		For i = FSelEndLine To 0 Step -1
			item = Cast(EditControlLine Ptr, Content.Lines.Item(i))
			If i = FSelEndLine Then k = FSelEndChar Else k = Len(*item->Text)
			For j = k - 1 To -1 Step -1
				If j = -1 Then
					c = CharType(Chr(13))
				Else
					c = CharType(Mid(*item->Text, j + 1, 1))
				End If
				If f = 0 Then f = c
				If c <> f Then FSelEndChar = j + 1: FSelEndLine = i: Exit Sub
			Next j
		Next i
		FSelEndChar = 0
		FSelEndLine = 0
	End Sub
	
	Sub EditControl.WordRight()
		Dim f As Integer
		Var item = Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))
		If FSelEndChar = Len(*item->Text) Then
			f = 1
		Else
			f = CharType(Mid(*item->Text, FSelEndChar + 1, 1))
		End If
		Dim c As Integer, i As Integer, j As Integer, k As Integer
		For i = FSelEndLine To Content.Lines.Count - 1
			item = Cast(EditControlLine Ptr, Content.Lines.Item(i))
			If i = FSelEndLine Then k = FSelEndChar + 1 Else k = -1
			For j = k To Len(*item->Text)
				If j = -1 Then
					c = CharType(Chr(13))
				Else
					c = CharType(Mid(*item->Text, j + 1, 1))
				End If
				If c = 0 Then f = 0
				If c <> f Then FSelEndChar = j: FSelEndLine = i: Exit Sub
			Next j
		Next i
		FSelEndChar = Len(*item->Text)
		FSelEndLine = i - 1
	End Sub
	
	Function GetLeftSpace(ByRef Value As WString) As Integer
		Return Len(Value) - Len(LTrim(Value, " "))
	End Function
	
	Function EditControl.InCollapseRect(i As Integer, X As Integer, Y As Integer) As Boolean
		Var CodePaneX = IIf(bDividedX AndAlso X > iDividedX, iDividedX + 7, 0)
		Return CInt(X >= LeftMargin - 15 + CodePaneX AndAlso X <= LeftMargin - 6 + CodePaneX) AndAlso _
		CInt(Cast(EditControlLine Ptr, Content.Lines.Items[i])->Collapsible)
		'Y >= (i - VScrollPos) * dwCharY + 3 AndAlso Y <= (i - VScrollPos) * dwCharY + 12) AndAlso _
	End Function
	
	'Over the "'...'" at the end of a collapsed line
	Function EditControl.InCollapsedMark(i As Integer, X As Integer, Y As Integer) As Boolean
		Dim As EditControlLine Ptr ECLine = Content.Lines.Items[i]
		If Not ECLine->Collapsed OrElse Not EndsWith(*ECLine->Text, "'...'") Then Return False
		Dim As Integer CodePane = IIf((bDividedX AndAlso X < iDividedX) OrElse (bDividedY AndAlso Y < iDividedY), 0, 1)
		Dim As Integer iLeft = LeftMargin - IIf(CodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0)
		If X < LeftMargin + IIf(bDividedX AndAlso CodePane = 1, iDividedX + 7, 0) Then Return False
		Return X >= iLeft + TextWidth(GetTabbedText(.Left(*ECLine->Text, Len(*ECLine->Text) - 5))) AndAlso X <= iLeft + TextWidth(GetTabbedText(*ECLine->Text))
	End Function
	
	'The line of the "'#Region" whose "'#Region" or "'#End Region" (without the name) is at the point, -1 - another place
	Function EditControl.RegionLineFromPoint(i As Integer, X As Integer, Y As Integer) As Integer
		Dim As EditControlLine Ptr ECLine = Content.Lines.Items[i]
		If ECLine->ConstructionIndex <> C_P_Region OrElse X < LeftMargin + IIf(bDividedX AndAlso X > iDividedX, iDividedX + 7, 0) Then Return -1
		Dim As Integer iIndent = Len(*ECLine->Text) - Len(LTrim(*ECLine->Text, Any !"\t ")), iNested
		Dim As Integer CharIdx = CharIndexFromPoint(X, Y)
		If CharIdx < iIndent OrElse CharIdx >= iIndent + Len(IIf(ECLine->ConstructionPart = 2, "'#End Region", "'#Region")) Then Return -1
		If ECLine->ConstructionPart = 0 Then Return i
		For j As Integer = i - 1 To 0 Step -1
			ECLine = Content.Lines.Items[j]
			If ECLine->ConstructionIndex <> C_P_Region Then Continue For
			If ECLine->ConstructionPart = 2 Then
				iNested += 1
			ElseIf iNested = 0 Then
				Return j
			Else
				iNested -= 1
			End If
		Next
		Return -1
	End Function
	
	Sub EditControl.DeleteSelectedText(ByRef Comment As WString)
		Dim As Boolean Handled
		If OnDeletingSelection Then OnDeletingSelection(*Designer, This, Comment, Handled)
		If Not Handled Then ChangeText "", 0, Comment
	End Sub
	
	Function EditControl.InStartOfLine(i As Integer, X As Integer, Y As Integer) As Boolean
		Var CodePaneX = IIf(bDividedX AndAlso X > iDividedX, iDividedX + 7, 0)
		Return CInt(X > CodePaneX AndAlso X <= dwCharY + CodePaneX)
	End Function
	
	Function EditControl.InIncludeFileRect(i As Integer, X As Integer, Y As Integer) As Boolean
		Dim As WString Ptr ECText = Cast(EditControlLine Ptr, Content.Lines.Items[i])->Text
		Dim As Integer CodePane = IIf((bDividedX AndAlso X < iDividedX) OrElse (bDividedY AndAlso Y < iDividedY), 0, 1)
		If StartsWith(LTrim(LCase(*ECText), Any !"\t "), "#include ") Then
			Var CharIdx = CharIndexFromPoint(X, Y, CodePane)
			Var Pos1 = InStr(*ECText, """")
			If Pos1 > 0 Then
				Var Pos2 = InStr(Pos1 + 1, *ECText, """")
				Return CharIdx >= Pos1 AndAlso CharIdx < Pos2
			End If
		End If
		Return False
	End Function
	
	Function EditControl.HasRealSelection() As Boolean
		Return (FSelStartLine <> FSelEndLine) OrElse (FSelStartChar <> FSelEndChar)
	End Function
	
	Function EditControl.PointIsInsideSelection(X As Integer, Y As Integer) As Boolean
		Dim As Integer ln = LineIndexFromPoint(X, Y)
		Dim As Integer ch = CharIndexFromPoint(X, Y)
		Dim As Integer sL, eL, sC, eC
		GetSelection sL, eL, sC, eC
		If ln < sL OrElse ln > eL Then Return False
		If ln = sL AndAlso ch < sC Then Return False
		If ln = eL AndAlso ch > eC Then Return False
		Return True
	End Function
	
	#ifdef __USE_GTK__
		Sub EditControl.EC_HandleGtkDragDataGet(seldata As GtkSelectionData Ptr)
			#ifndef __USE_GTK4__
				Dim As WString Ptr pSelText
				WLet(pSelText, SelText)
				If pSelText <> 0 AndAlso Len(*pSelText) > 0 Then
					Dim As String pUtf8 = ToUtf8(*pSelText)
					gtk_selection_data_set_text(seldata, StrPtr(pUtf8), Len(pUtf8))
				End If
				WDeAllocate(pSelText)
			#endif
		End Sub
		
		Sub EditControl.EC_HandleGtkDrop(CONTEXT As GdkDragContext Ptr, X As gint, Y As gint, seldata As GtkSelectionData Ptr, Time_ As guint)
			#ifndef __USE_GTK4__
				If seldata = 0 OrElse gtk_selection_data_get_length(seldata) < 0 Then
					gtk_drag_finish(CONTEXT, False, False, Time_)
					Return
				End If

				Dim As gchar Ptr pUtf8Text = gtk_selection_data_get_text(seldata)
				If pUtf8Text = 0 Then
					gtk_drag_finish(CONTEXT, False, False, Time_)
					Return
				End If
				Dim As Boolean bIsMove = (gdk_drag_context_get_selected_action(CONTEXT) = GDK_ACTION_MOVE)
				Dim As Boolean bResult = EC_InsertDroppedText(pUtf8Text, X, Y, bIsMove)
				g_free(pUtf8Text)
				' Eski matn allaqachon o'chirilgan bo'lgani uchun, "drag-data-delete" ni chaqirtirmaymiz
				gtk_drag_finish(CONTEXT, bResult, False, Time_)
			#endif
		End Sub

		' Inserts the dropped text at the point (GTK3 and GTK4)
		Function EditControl.EC_InsertDroppedText(pUtf8Text As gchar Ptr, X As gint, Y As gint, bIsMove As Boolean) As Boolean
			Dim As WString Ptr pText = FromUtf8(pUtf8Text)
			
			Dim As WString Ptr pNormText
			WLet(pNormText, Replace(Replace(*pText, Chr(13, 10), Chr(13)), Chr(10), Chr(13)))
			WDeAllocate(pText)
			
			Dim As Integer dropLine = LineIndexFromPoint(UnScaleX(X), UnScaleY(Y))
			Dim As Integer dropChar = CharIndexFromPoint(UnScaleX(X), UnScaleY(Y))
			
			Dim As Boolean bSelfDrag = (DragSourceECPtr = @This)
			
			If bSelfDrag Then
				Dim As Boolean bInsideOrig = (dropLine > DragOrigStartLine OrElse (dropLine = DragOrigStartLine AndAlso dropChar >= DragOrigStartChar)) AndAlso _
					(dropLine < DragOrigEndLine   OrElse (dropLine = DragOrigEndLine   AndAlso dropChar <= DragOrigEndChar))
				If bInsideOrig Then
					WDeAllocate(pNormText)
					Return False
				End If
			End If
			
			If Not EC_GetDroppedInclude(pNormText, dropChar) Then
				EC_ClearDropIndicator()
				WDeAllocate(pNormText)
				Return False
			End If

			Changing "Drag && Drop: matn qo`yildi"
			
			If bSelfDrag AndAlso bIsMove Then
				' 1) Avval eski (manba) matnni o'chiramiz
				Dim As Integer origSL = DragOrigStartLine, origSC = DragOrigStartChar
				Dim As Integer origEL = DragOrigEndLine,   origEC = DragOrigEndChar
				
				FSelStartLine = origSL : FSelStartChar = origSC
				FSelEndLine   = origEL : FSelEndChar   = origEC
				ChangeText "", 0, "Drag && Drop: matn qo`yildi", , , True
				
				' 2) Drop nuqtasini o'chirilgan matnga nisbatan moslashtiramiz
				Dim As Integer adjDropLine = dropLine, adjDropChar = dropChar
				Dim As Boolean bDropAfter = (dropLine > origEL) OrElse (dropLine = origEL AndAlso dropChar > origEC)
				If bDropAfter Then
					Dim As Integer removedLines = origEL - origSL
					adjDropLine -= removedLines
					If dropLine = origEL Then
						adjDropChar = dropChar - (origEC - origSC)
					End If
				End If
				
				' 3) Yangi matnni to'g'ridan-to'g'ri moslashtirilgan joyga qo'yamiz
				FSelStartLine = adjDropLine : FSelStartChar = adjDropChar
				FSelEndLine   = adjDropLine : FSelEndChar   = adjDropChar
				ChangeText *pNormText, 0, "Drag && Drop: matn qo`yildi", , , True
				
				FGtkPendingDelete = False
			Else
				' Oddiy holat: boshqa dastur/controldan, yoki Copy
				FSelStartLine = dropLine : FSelStartChar = dropChar
				FSelEndLine   = dropLine : FSelEndChar   = dropChar
				ChangeText *pNormText, 0, "Drag && Drop: matn qo`yildi", , , True
			End If
			
			Changed "Drag && Drop: matn qo`yildi"
			
			WDeAllocate(pNormText)
			EC_ClearDropIndicator()
			PaintControl
			
			' Eski matn allaqachon o'chirilgan bo'lgani uchun, "drag-data-delete" ni chaqirtirmaymiz
			Return True
		End Function
		
		Sub EditControl.EC_HandleGtkDragDataDelete()
			If Not FGtkPendingDelete Then Return
			FGtkPendingDelete = False
			Dim As Integer OldSelStartLine = FSelStartLine, OldSelEndLine = FSelEndLine, OldSelStartChar = FSelStartChar, OldSelEndChar = FSelEndChar
			FSelStartLine = FGtkPendingDeleteStartLine : FSelStartChar = FGtkPendingDeleteStartChar
			FSelEndLine   = FGtkPendingDeleteEndLine   : FSelEndChar   = FGtkPendingDeleteEndChar
			ChangeText "", 0, "Drag && Drop: matn ko`chirildi", , , True
			'FSelStartLine = OldSelStartLine: FSelStartChar = OldSelStartChar
			'FSelEndLine   = OldSelEndLine: FSelEndChar   = OldSelEndChar
			DragSourceECPtr = 0
		End Sub
	#endif
	
	#ifdef __USE_WINAPI__
		Sub EditControl.EC_BeginTextDrag()
			Dim As Integer origSL, origSC, origEL, origEC
			GetSelection origSL, origEL, origSC, origEC
			
			Dim As WString Ptr pSelText
			WLet(pSelText, SelText)
			
			If pSelText = 0 OrElse Len(*pSelText) = 0 Then Return
			
			DragSourceECPtr   = @This
			DragOrigStartLine = origSL : DragOrigStartChar = origSC
			DragOrigEndLine   = origEL : DragOrigEndChar   = origEC
			
			Dim As DataObject oData
			oData.SetData(dfUnicodeText, pSelText)
			
			Dim As DragDropEffects Effect
			Effect = This.DoDragDrop(oData, deCopy Or deMove)
			
			DownButton = -1
			DragSourceECPtr = 0
			WDeAllocate(pSelText)
			
		End Sub
	#endif
	
	'The file from the project tree is dropped: the text is the line with #include before the line of the drop.
	'False: there is nothing to insert (the file is dropped into itself)
	Function EditControl.EC_GetDroppedInclude(ByRef pText As WString Ptr, ByRef dropChar As Integer) As Boolean
		If DragIncludeFile = "" Then Return True
		Dim As UString IncludeLine = GetIncludeLine(DragIncludeFile, Content.FileName)
		If IncludeLine = "" Then Return False
		WLet(pText, IncludeLine & Chr(13))
		dropChar = 0
		Return True
	End Function

	Const DRAG_SCROLL_MARGIN = 24   ' pikselda - chetdan qancha yaqin bo`lsa autoscroll boshlanadi
	Const DRAG_SCROLL_TIMER_ID = 3
	
	Sub EditControl.EC_UpdateDropIndicator(X As Integer, Y As Integer)
		'A file which cannot be included here (the file itself): the place of the drop is not shown
		If DragIncludeFile <> "" AndAlso GetIncludeLine(DragIncludeFile, Content.FileName) = "" Then
			If FDropIndicatorActive Then EC_ClearDropIndicator()
			Return
		End If
		FDropIndicatorActive = True
		FDropIndicatorLine   = LineIndexFromPoint(X, Y)
		FDropIndicatorChar   = IIf(DragIncludeFile = "", CharIndexFromPoint(X, Y), 0)
		FDropIndicatorPane   = ActiveCodePane
		
		FDragScrollDY = 0
		If Y < DRAG_SCROLL_MARGIN Then
			FDragScrollDY = -1
		ElseIf dwClientY - Y < DRAG_SCROLL_MARGIN Then
			FDragScrollDY = 1
		End If
		
		FDragScrollDX = 0
		If X - LeftMargin < DRAG_SCROLL_MARGIN Then
			FDragScrollDX = -1
		ElseIf dwClientX - X < DRAG_SCROLL_MARGIN Then
			FDragScrollDX = 1
		End If
		
		#ifdef __USE_WINAPI__
			If FDragScrollDY <> 0 OrElse FDragScrollDX <> 0 Then
				DragEC = @This
				SetTimer FHandle, DRAG_SCROLL_TIMER_ID, 60, @EC_TimerProcDragScroll
			Else
				KillTimer FHandle, DRAG_SCROLL_TIMER_ID
			End If
		#endif
		
		PaintControl
	End Sub
	
	Sub EditControl.EC_ClearDropIndicator()
		FDropIndicatorActive = False
		FDragScrollDX = 0
		FDragScrollDY = 0
		
		#ifdef __USE_WINAPI__
			KillTimer FHandle, DRAG_SCROLL_TIMER_ID
		#endif
		
		PaintControl
	End Sub
	
	#ifdef __USE_WINAPI__
		Sub EditControl.EC_TimerProcDragScroll(HWND As HWND, uMsg As UINT, idEvent As UINT_PTR, dwTime As DWORD)
			If DragEC = 0 OrElse Not DragEC->FDropIndicatorActive Then
				KillTimer HWND, idEvent
				Return
			End If
			
			Dim As Integer Ptr pVScrollPos, pHScrollPos
			Dim As .HWND sbV, sbH
			
			If DragEC->FDropIndicatorPane = 0 Then
				pVScrollPos = @DragEC->VScrollPosTop
				sbV = DragEC->sbScrollBarvTop
			Else
				pVScrollPos = @DragEC->VScrollPosBottom
				sbV = DragEC->sbScrollBarvBottom
			End If
			If DragEC->bDividedX AndAlso DragEC->FDropIndicatorPane = 0 Then
				pHScrollPos = @DragEC->HScrollPosLeft
				sbH = DragEC->sbScrollBarhLeft
			Else
				pHScrollPos = @DragEC->HScrollPosRight
				sbH = DragEC->sbScrollBarhRight
			End If
			
			Dim As Integer VScrollMax = IIf(DragEC->FDropIndicatorPane = 0, DragEC->VScrollMaxTop, DragEC->VScrollMaxBottom)
			Dim As Integer HScrollMax = IIf(DragEC->bDividedX AndAlso DragEC->FDropIndicatorPane = 0, DragEC->HScrollMaxLeft, DragEC->HScrollMaxRight)
			
			Dim As Boolean bChanged = False
			Dim As SCROLLINFO si
			
			If DragEC->FDragScrollDY <> 0 Then
				Dim As Integer NewPos = Max(0, Min(VScrollMax, *pVScrollPos + DragEC->FDragScrollDY))
				If NewPos <> *pVScrollPos Then
					*pVScrollPos = NewPos
					si.cbSize = SizeOf(si)
					si.fMask  = SIF_POS
					si.nPos   = NewPos
					SetScrollInfo(sbV, SB_CTL, @si, True)
					bChanged = True
				End If
			End If
			
			If DragEC->FDragScrollDX <> 0 Then
				Dim As Integer NewPos = Max(0, Min(HScrollMax, *pHScrollPos + DragEC->FDragScrollDX))
				If NewPos <> *pHScrollPos Then
					*pHScrollPos = NewPos
					si.cbSize = SizeOf(si)
					si.fMask  = SIF_POS
					si.nPos   = NewPos
					SetScrollInfo(sbH, SB_CTL, @si, True)
					bChanged = True
				End If
			End If
			
			If bChanged Then
				DragEC->PaintControl
			End If
		End Sub
		
		Sub EditControl.EC_OnDragEnterOver(ByRef Sender As Control, ByRef DataObject As DataObject, AllowedEffect As DragDropEffects, Effect As DragDropEffects, KeyState As ULong, X As Integer, Y As Integer)
			If Not DataObject.GetDataPresent(dfUnicodeText) Then Return
			Var pt = Type<My.Sys.Drawing.Point>(X, Y)
			ScreenToClient(pt)
			EC_UpdateDropIndicator(pt.X, pt.Y)
		End Sub
		
		Sub EditControl.EC_OnDragLeave(ByRef Sender As Control)
			EC_ClearDropIndicator()
		End Sub
		
		Sub EditControl.EC_OnDragDrop(ByRef Sender As Control, ByRef DataObject As DataObject, AllowedEffect As DragDropEffects, Effect As DragDropEffects, KeyState As ULong, X As Integer, Y As Integer)
			If Not DataObject.GetDataPresent(dfUnicodeText) Then Return
			
			Var pt = Type<My.Sys.Drawing.Point>(X, Y)
			ScreenToClient(pt)
			
			Dim As Integer dropLine = LineIndexFromPoint(pt.X, pt.Y)
			Dim As Integer dropChar = CharIndexFromPoint(pt.X, pt.Y)
			
			Dim As Boolean bSelfDrag = (DragSourceECPtr = @This)
			
			Dim As WString Ptr pText = Cast(WString Ptr, DataObject.GetData(dfUnicodeText))
			If pText = 0 Then Return
			Dim As WString Ptr pNormText
			WLet(pNormText, Replace(Replace(*pText, Chr(13, 10), Chr(13)), Chr(10), Chr(13)))
			
			If bSelfDrag Then
				' Drop nuqtasi asl tanlov ICHIDA bo`lsa - hech narsa qilmaymiz
				Dim As Boolean bInsideOrig = (dropLine > DragOrigStartLine OrElse (dropLine = DragOrigStartLine AndAlso dropChar >= DragOrigStartChar)) AndAlso _
				(dropLine < DragOrigEndLine   OrElse (dropLine = DragOrigEndLine   AndAlso dropChar <= DragOrigEndChar))
				If bInsideOrig Then
					Effect = deNone
					WDeAllocate(pNormText)
					Return
				End If
			End If
			
			If Not EC_GetDroppedInclude(pNormText, dropChar) Then
				EC_ClearDropIndicator()
				WDeAllocate(pNormText)
				Return
			End If

			Changing "Drag && Drop: matn ko`chirildi"
			
			If bSelfDrag AndAlso Effect = deMove Then
				Dim As Boolean bDropAfter = (dropLine > DragOrigEndLine) OrElse (dropLine = DragOrigEndLine AndAlso dropChar > DragOrigEndChar)
				Dim As Integer adjDropLine = dropLine, adjDropChar = dropChar
				
				'' 1) asl (manba) matnni o`chiramiz
				'FSelStartLine = DragOrigStartLine : FSelStartChar = DragOrigStartChar
				'FSelEndLine   = DragOrigEndLine   : FSelEndChar   = DragOrigEndChar
				ChangeText "", 0, "Drag && Drop: matn ko`chirildi", , , True
				
				' 2) agar drop nuqtasi o`chirilgan matndan KEYIN bo`lsa - manzilni moslashtiramiz
				If bDropAfter Then
					Dim As Integer removedLines = DragOrigEndLine - DragOrigStartLine
					adjDropLine -= removedLines
					If dropLine = DragOrigEndLine Then
						adjDropChar = dropChar - (DragOrigEndChar - DragOrigStartChar)
					End If
				End If
				
				' 3) tashlangan matnni moslashtirilgan joyga qo`shamiz
				FSelStartLine = adjDropLine : FSelStartChar = adjDropChar
				FSelEndLine   = adjDropLine : FSelEndChar   = adjDropChar
				ChangeText *pNormText, 0, "Drag && Drop: matn qo`yildi", , , True
			Else
				' oddiy COPY, yoki boshqa control/ilovadan MOVE - faqat qo`shib qo`yamiz
				FSelStartLine = dropLine : FSelStartChar = dropChar
				FSelEndLine   = dropLine : FSelEndChar   = dropChar
				ChangeText *pNormText, 0, "Drag && Drop: matn qo`yildi", , , True
			End If
			
			Changed "Drag && Drop: matn ko`chirildi"
			
			DownButton = -1
			WDeAllocate(pNormText)
			EC_ClearDropIndicator()
			PaintControl
		End Sub
	#endif
	
	Function EditControl.GetLineIndex(Index As Integer, iTo As Integer = 0) As Integer
		Var j = -1, iStep = IIf(iTo <= 0, -1, 1), k = Index
		Var iEnd = IIf(iTo <= 0, 0, Content.Lines.Count - 1)
		For i As Integer = Index To iEnd Step iStep
			If Cast(EditControlLine Ptr, Content.Lines.Items[i])->Visible Then
				j = j + 1
				k = i
				If j = Abs(iTo) Then Return i
			End If
		Next
		Return k
	End Function
	
	Sub EditControl.ShowDropDownAt(iSelEndLine As Integer, iSelEndChar As Integer)
		Var nCaretPosY = GetCaretPosY(iSelEndLine)
		Var nCaretPosX = TextWidth(GetTabbedText(..Left(Lines(iSelEndLine), iSelEndChar)))
		Var HCaretPos = LeftMargin + nCaretPosX - IIf(bDividedX AndAlso ActiveCodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso ActiveCodePane = 1, iDividedX + 7, 0)
		Var VCaretPos = (nCaretPosY - IIf(ActiveCodePane = 0, VScrollPosTop, VScrollPosBottom) + 1) * dwCharY + IIf(bDividedY AndAlso ActiveCodePane = 1, iDividedY + 7, 0)
		If DropDownShowed Then CloseDropDown
		DropDownChar = iSelEndChar
		DropDownShowed = True
		#ifdef __USE_GTK__
			Dim As gint x, y
			gdk_window_get_origin(gtk_widget_get_window(widget), @x, @y)
			gtk_window_move(GTK_WINDOW(winIntellisense), ScaleX(HCaretPos) + x, ScaleY(VCaretPos) + y)
			gtk_widget_show_all(winIntellisense)
			ShowDropDownToolTipAt HCaretPos + 250 + UnScaleX(x), VCaretPos + UnScaleY(y)
		#elseif defined(__USE_WIN32_COMPAT__)
			'Web and Android: the list is a list box under the caret (ComboBoxEdit.ShowDropDown), over the caret when
			'there is no place under it. Without place for all of it (the editor is low: the soft keyboard of Android) it is
			'on the side with more place and is lower
			Dim As Integer iListHeight = 8 * 16 + 4
			Dim As Integer SpaceBelow = Max(0, dwClientY - VCaretPos), SpaceAbove = Max(0, VCaretPos - dwCharY)
			Dim As Integer iListTop
			If iListHeight <= SpaceBelow OrElse (iListHeight > SpaceAbove AndAlso SpaceBelow >= SpaceAbove) Then
				iListHeight = Max(Min(iListHeight, SpaceBelow), Min(iListHeight, 2 * 16 + 4))
				iListTop = VCaretPos
			Else
				iListHeight = Max(Min(iListHeight, SpaceAbove), Min(iListHeight, 2 * 16 + 4))
				iListTop = VCaretPos - dwCharY - iListHeight
			End If
			DropDownLineTop = VCaretPos - dwCharY
			DropDownLineBottom = VCaretPos
			#ifdef __USE_APPLE__
				'All of its width in the editor (a narrow one beside the designer)
				pnlIntellisense.SetBounds Max(0, Min(HCaretPos, dwClientX - 250)), iListTop, 250, iListHeight
			#else
				pnlIntellisense.SetBounds HCaretPos, iListTop, 250, iListHeight
			#endif
			cboIntellisense.SetBounds 0, 0, 250, iListHeight
			pnlIntellisense.Visible = True
			pnlIntellisense.BringToFront
			cboIntellisense.ShowDropDown True
			If LastItemIndex = -1 Then cboIntellisense.ItemIndex = -1
			ShowDropDownToolTipAt HCaretPos + 250, iListTop
		#else
			pnlIntellisense.SetBounds HCaretPos, VCaretPos, 250, 0
			cboIntellisense.ShowDropDown True
			If LastItemIndex = -1 Then cboIntellisense.ItemIndex = -1
			ShowDropDownToolTipAt HCaretPos + 250, VCaretPos
		#endif
		If OnShowDropDown Then OnShowDropDown(*Designer, This)
	End Sub
	
	#ifdef __USE_WINAPI__
		Private Sub EditControl.SetDark(Value As Boolean)
			Base.SetDark Value
			If Value Then
				SetWindowTheme(hwndTT, "DarkMode_Explorer", nullptr)
				SetWindowTheme(sbScrollBarvTop, "DarkMode_Explorer", nullptr)
				SetWindowTheme(sbScrollBarvBottom, "DarkMode_Explorer", nullptr)
				SetWindowTheme(sbScrollBarhLeft, "DarkMode_Explorer", nullptr)
				SetWindowTheme(sbScrollBarhRight, "DarkMode_Explorer", nullptr)
			Else
				SetWindowTheme(hwndTT, NULL, NULL)
				SetWindowTheme(sbScrollBarvTop, NULL, NULL)
				SetWindowTheme(sbScrollBarvBottom, NULL, NULL)
				SetWindowTheme(sbScrollBarhLeft, NULL, NULL)
				SetWindowTheme(sbScrollBarhRight, NULL, NULL)
			End If
			cboIntellisense.SetDark Value
			'SendMessage FHandle, WM_THEMECHANGED, 0, 0
		End Sub
	#endif
	
	#ifdef __USE_WIN32_COMPAT__
		'Web and Android: a tooltip is a label over the editor at X, Y (units of the editor), sized to its text (SysLink markup)
		Sub EditControl.ShowWebToolTip(ByRef lbl As LinkLabel, ByRef sHint As WString, X As Integer, Y As Integer, AtTheTop As Boolean = False)
			'One tooltip at a time: they are at the same place (the caret, the touch), the other ones are closed
			If @lbl <> @lblToolTip AndAlso ToolTipShowed Then CloseToolTip
			If @lbl <> @lblDropDownToolTip AndAlso DropDownToolTipShowed Then CloseDropDownToolTip
			If @lbl <> @lblMouseHoverToolTip AndAlso MouseHoverToolTipShowed Then CloseMouseHoverToolTip
			Dim As UString sPlain = sHint, sLine
			Dim As Integer Pos1, Pos2, MaxWidth, nLines
			'The size is the one of the text without the tags
			Do
				Pos1 = InStr(sPlain, "<")
				If Pos1 = 0 Then Exit Do
				Pos2 = InStr(Pos1, sPlain, ">")
				If Pos2 = 0 Then Exit Do
				sPlain = ..Left(sPlain, Pos1 - 1) & Mid(sPlain, Pos2 + 1)
			Loop
			'The lines of a hint are separated by CR (GetParameters, like the tooltips of Windows), CR LF or LF
			sPlain = Replace(Replace(sPlain, Chr(13, 10), Chr(10)), Chr(13), Chr(10))
			Pos1 = 1
			Do
				Pos2 = InStr(Pos1, sPlain, Chr(10))
				sLine = Mid(sPlain, Pos1, IIf(Pos2 = 0, Len(sPlain) + 1, Pos2) - Pos1)
				MaxWidth = Max(MaxWidth, Canvas.TextWidth(sLine))
				nLines += 1
				Pos1 = Pos2 + 1
			Loop While Pos2 > 0
			If lbl.Parent = 0 Then
				lbl.BackColor = &hE1FFFF
				lbl.Font = This.Font
				lbl.Designer = @This
				lbl.OnLinkClicked = @WebToolTip_LinkClicked
				This.Add @lbl
			End If
			'The colors of a tooltip of Windows, dark in the dark mode
			lbl.BackColor = IIf(g_darkModeEnabled, BGR(43, 43, 43), &hE1FFFF)
			lbl.ForeColor = IIf(g_darkModeEnabled, BGR(224, 224, 224), clBlack)
			Dim As Integer iHeight = nLines * dwCharY + 6
			lbl.Text = Replace(Replace(Replace(sHint, Chr(13, 10), "<br>"), Chr(13), "<br>"), Chr(10), "<br>")
			#ifdef __USE_WASM__
				'The size of the text in the font of the label (the Canvas of the editor measures with the font of the
				'code, which is wider: the tooltip was too wide and was moved to the left side)
				lbl.Visible = True
				Dim As Integer NaturalWidth = UnScaleX(ElementNaturalSize(lbl.Handle, 1))
				If NaturalWidth > 0 Then MaxWidth = NaturalWidth
				'Not wider than the editor (a long line of the parameters made the page wider): the lines wrap, the height is
				'the one in that width
				MaxWidth = Max(50, Min(MaxWidth, dwClientX - 10))
				lbl.Width = MaxWidth + 10
				Dim As Integer NaturalHeight = UnScaleY(ElementNaturalSize(lbl.Handle, 0))
				If NaturalHeight > 0 Then iHeight = NaturalHeight + 4
				'Not higher than the editor: the rest is scrolled
				iHeight = Min(iHeight, Max(dwCharY + 6, dwClientY - 4))
				SetStyle(lbl.Handle, "overflow", "auto")
			#endif
			If @lbl = @lblToolTip Then
				ToolTipX = X: ToolTipY = Y: ToolTipAtTheTop = AtTheTop
			ElseIf @lbl = @lblMouseHoverToolTip Then
				MouseHoverToolTipX = X: MouseHoverToolTipY = Y
			End If
			Dim As Integer iTop
			Dim As Integer iLeft = Max(0, Min(X, dwClientX - MaxWidth - 10))
			'The tooltip of the IntelliSense list is beside the list like on Windows: at its right, at its left when there is
			'no place, under it or over it when the editor is too narrow (moved to the left it covered the list)
			If @lbl = @lblDropDownToolTip AndAlso pnlIntellisense.Visible Then
				Dim As Integer ListLeft = pnlIntellisense.Left, ListTop = pnlIntellisense.Top
				Dim As Integer ListRight = ListLeft + pnlIntellisense.Width, ListBottom = ListTop + pnlIntellisense.Height
				If ListRight + MaxWidth + 10 <= dwClientX OrElse ListLeft - MaxWidth - 10 >= 0 Then
					iLeft = IIf(ListRight + MaxWidth + 10 <= dwClientX, ListRight, ListLeft - MaxWidth - 10)
					iHeight = Min(iHeight, dwClientY)
					iTop = Max(0, Min(ListTop, dwClientY - iHeight))
				Else
					'Under or over the list and the line of the caret (it covered them in a low editor), on the side with more
					'place; without place for a line it is not shown
					Dim As Integer SpaceBelow = Max(0, dwClientY - Max(ListBottom, DropDownLineBottom))
					Dim As Integer SpaceAbove = Max(0, Min(ListTop, DropDownLineTop))
					If Max(SpaceBelow, SpaceAbove) < Min(iHeight, dwCharY + 6) Then
						lbl.Visible = False
						Exit Sub
					End If
					If iHeight <= SpaceBelow OrElse (iHeight > SpaceAbove AndAlso SpaceBelow >= SpaceAbove) Then
						iHeight = Min(iHeight, SpaceBelow)
						iTop = Max(ListBottom, DropDownLineBottom)
					Else
						iHeight = Min(iHeight, SpaceAbove)
						iTop = Min(ListTop, DropDownLineTop) - iHeight
					End If
				End If
			Else
				'The tooltip is in the editor (Windows: a window over the screen): it is over or under the line, where it has
				'place, and does not cover the line. Without place for all of it (the editor is low: the soft keyboard of
				'Android) it is on the side with more place and is lower: the rest of the text is scrolled
				Dim As Integer LineTop = IIf(AtTheTop, Y, Y - dwCharY - 5), LineBottom = IIf(AtTheTop, Y + dwCharY + 5, Y)
				Dim As Integer SpaceAbove = Max(0, LineTop), SpaceBelow = Max(0, dwClientY - LineBottom)
				Dim As Boolean bAbove
				If AtTheTop Then
					bAbove = iHeight <= SpaceAbove OrElse (iHeight > SpaceBelow AndAlso SpaceAbove >= SpaceBelow)
				Else
					bAbove = iHeight > SpaceBelow AndAlso (iHeight <= SpaceAbove OrElse SpaceAbove > SpaceBelow)
				End If
				Dim As Integer iMinHeight = Min(iHeight, dwCharY + 6)
				If bAbove Then
					iHeight = Max(iMinHeight, Min(iHeight, SpaceAbove))
					iTop = LineTop - iHeight
				Else
					iHeight = Max(iMinHeight, Min(iHeight, SpaceBelow))
					iTop = LineBottom
				End If
			End If
			iTop = Max(0, Min(iTop, dwClientY - iHeight))
			lbl.SetBounds iLeft, iTop, MaxWidth + 10, iHeight
			lbl.Visible = True
			lbl.BringToFront
		End Sub
		
		'A link of a tooltip like TTN_LINKCLICK of Windows
		Sub EditControl.WebToolTip_LinkClicked(ByRef Designer As My.Sys.Object, ByRef Sender As LinkLabel, ByVal ItemIndex As Integer, ByRef Link As WString, ByRef Action As Integer)
			Dim As EditControl Ptr ec = Cast(EditControl Ptr, @Designer)
			If ec->OnToolTipLinkClicked Then ec->OnToolTipLinkClicked(*ec->Designer, *ec, Link)
			Action = 0
		End Sub
		
		'The text is dragged with the mouse only on Windows (OLE)
		Sub EditControl.EC_BeginTextDrag()
		End Sub
		
		'Direct2D and the dark theme of the scroll bars are the ones of Windows
		Sub EditControl.SetClientSize()
		End Sub
		
		Sub EditControl.ResizeDirect2D()
		End Sub
		
		Sub EditControl.ReleaseDirect2D
		End Sub
		
		Sub EditControl.SetDark(Value As Boolean)
		End Sub
	#endif
	
	#ifdef __USE_GTK__
		'The hints are written for the SysLink of Windows (<a href>, <br>, comments of the code): Pango markup has no <br>
		'and needs the <, > and & of the text as entities, otherwise GTK shows nothing ("Failed to set text ... from markup").
		'The tags of Pango stay, <br> is a new line, <code> is <tt>; a markup that is still not valid is shown as text.
		Private Function HintToMarkup(ByRef Hint As WString) As String
			Dim As UString Result, sCheck, sTag, sTagLCase
			Dim As Integer i = 1, n = Len(Hint), p
			Dim As WString * 2 ch
			While i <= n
				ch = Mid(Hint, i, 1)
				Select Case ch
				Case "<"
					p = InStr(i, Hint, ">")
					If p > 0 Then sTag = Mid(Hint, i, p - i + 1) Else sTag = ""
					sTagLCase = LCase(sTag)
					If sTagLCase = "<br>" OrElse sTagLCase = "<br/>" OrElse sTagLCase = "<br />" Then
						Result &= WChr(10): sCheck &= WChr(10)
					ElseIf sTagLCase = "<code>" Then
						Result &= "<tt>": sCheck &= "<tt>"
					ElseIf sTagLCase = "</code>" Then
						Result &= "</tt>": sCheck &= "</tt>"
					ElseIf StartsWith(sTagLCase, "<a ") OrElse sTagLCase = "</a>" Then
						'the links are of GtkLabel, pango_parse_markup does not know them (not in sCheck)
						Result &= sTag
					ElseIf StartsWith(sTagLCase, "<span ") OrElse sTagLCase = "</span>" OrElse _
						sTagLCase = "<b>" OrElse sTagLCase = "</b>" OrElse sTagLCase = "<i>" OrElse sTagLCase = "</i>" OrElse _
						sTagLCase = "<u>" OrElse sTagLCase = "</u>" OrElse sTagLCase = "<s>" OrElse sTagLCase = "</s>" OrElse _
						sTagLCase = "<tt>" OrElse sTagLCase = "</tt>" OrElse sTagLCase = "<sub>" OrElse sTagLCase = "</sub>" OrElse _
						sTagLCase = "<sup>" OrElse sTagLCase = "</sup>" OrElse sTagLCase = "<big>" OrElse sTagLCase = "</big>" OrElse _
						sTagLCase = "<small>" OrElse sTagLCase = "</small>" Then
						Result &= sTag: sCheck &= sTag
					Else
						Result &= "&lt;": sCheck &= "&lt;"
						i += 1
						Continue While
					End If
					i = p + 1
					Continue While
				Case ">"
					Result &= "&gt;": sCheck &= "&gt;"
				Case "&"
					Dim As UString sNext = LCase(Mid(Hint, i + 1, 5))
					If StartsWith(sNext, "lt;") OrElse StartsWith(sNext, "gt;") OrElse StartsWith(sNext, "amp;") OrElse StartsWith(sNext, "quot;") OrElse StartsWith(sNext, "apos;") OrElse StartsWith(sNext, "#") Then
						Result &= "&": sCheck &= "&"
					Else
						Result &= "&amp;": sCheck &= "&amp;"
					End If
				Case WChr(13)
					If Mid(Hint, i + 1, 1) <> WChr(10) Then Result &= WChr(10): sCheck &= WChr(10)
				Case Else
					Result &= ch: sCheck &= ch
				End Select
				i += 1
			Wend
			'an empty string is a null pointer for GTK: a space
			Dim As String sMarkup = ToUtf8(Result), sMarkupCheck = ToUtf8(sCheck)
			If sMarkup = "" Then Return " "
			If sMarkupCheck <> "" AndAlso pango_parse_markup(Cast(Any Ptr, StrPtr(sMarkupCheck)), -1, 0, NULL, NULL, NULL, NULL) = 0 Then
				Dim As gchar Ptr sEscaped = g_markup_escape_text(Cast(Any Ptr, StrPtr(sMarkup)), -1)
				If sEscaped Then sMarkup = *Cast(ZString Ptr, sEscaped): g_free(sEscaped)
			End If
			Return sMarkup
		End Function
	#endif

	Sub EditControl.ShowDropDownToolTipAt(X As Integer, Y As Integer)
		#ifdef __USE_GTK__
			DropDownToolTipItemIndex = lvIntellisense.SelectedItemIndex
		#else
			DropDownToolTipItemIndex = cboIntellisense.ItemIndex
		#endif
		If *FHintDropDown = "" Then WLet(FHintDropDown, " ")
		#ifdef __USE_GTK__
			gtk_label_set_markup(GTK_LABEL(lblDropDownTooltip), HintToMarkup(*FHintDropDown))
			gtk_window_move(GTK_WINDOW(winDropDownTooltip), ScaleX(X), ScaleY(Y))
			gtk_window_resize(GTK_WINDOW(winDropDownTooltip), ScaleX(100), ScaleY(25))
			gtk_widget_show_all(winDropDownTooltip)
		#elseif defined(__USE_WIN32_COMPAT__)
			ShowWebToolTip lblDropDownToolTip, *FHintDropDown, X, Y
		#else
			Dim As TOOLINFO    ti
			ZeroMemory(@ti, SizeOf(ti))
			
			ti.cbSize = SizeOf(ti)
			ti.hwnd   = FHandle
			'ti.uId    = Cast(UINT, FHandle)
			
			If hwndTTDropDown = 0 Then
				TTDropDown.CreateWnd
				hwndTTDropDown = TTDropDown.Handle 'CreateWindowW(TOOLTIPS_CLASS, "", WS_POPUP, CW_USEDEFAULT, CW_USEDEFAULT, CW_USEDEFAULT, CW_USEDEFAULT, NULL, Cast(HMENU, NULL), GetModuleHandle(NULL), NULL)
				If g_darkModeEnabled Then
					SetWindowTheme(hwndTTDropDown, "DarkMode_Explorer", nullptr)
				End If
				ti.uFlags = TTF_IDISHWND Or TTF_TRACK Or TTF_ABSOLUTE Or TTF_PARSELINKS Or TTF_TRANSPARENT
				ti.hinst  = GetModuleHandle(NULL)
				ti.lpszText  = FHintDropDown
				
				SendMessage(hwndTTDropDown, TTM_ADDTOOL, 0, Cast(LPARAM, @ti))
			Else
				SendMessage(hwndTTDropDown, TTM_GETTOOLINFO, 0, CInt(@ti))
				
				ti.lpszText = FHintDropDown
				
				SendMessage(hwndTTDropDown, TTM_UPDATETIPTEXT, 0, CInt(@ti))
			End If
			
			SendMessage(hwndTTDropDown, TTM_SETMAXTIPWIDTH, 0, 1000)
			SendMessage(hwndTTDropDown, TTM_TRACKACTIVATE, True, Cast(LPARAM, @ti))
			
			Var Result = SendMessage(hwndTTDropDown, TTM_GETBUBBLESIZE, 0, Cast(LPARAM, @ti))
			
			Dim As ..Rect rc, rc2
			GetWindowRect(FHandle, @rc)
			SendMessage(hwndTTDropDown, TTM_TRACKPOSITION, 0, MAKELPARAM(rc.Left + ScaleX(X), rc.Top + ScaleY(Y)))
		#endif
		This.SetFocus
		DropDownToolTipShowed = True
	End Sub
	
	Sub EditControl.ShowMouseHoverToolTipAt(X As Integer, Y As Integer)
		Dim As Boolean IsFocused = Focused
		If *FHintMouseHover = "" Then WLet(FHintMouseHover, " ")
		#ifdef __USE_GTK__
			Dim As gint xorigin, yorigin
			gtk_label_set_markup(GTK_LABEL(lblMouseHoverTooltip), HintToMarkup(*FHintMouseHover))
			gdk_window_get_origin(gtk_layout_get_bin_window(GTK_LAYOUT(widget)), @xorigin, @yorigin)
			gtk_window_move(GTK_WINDOW(winMouseHoverTooltip), X + xorigin, Y + yorigin)
			gtk_window_resize(GTK_WINDOW(winMouseHoverTooltip), 100, 25)
			gtk_widget_show_all(winMouseHoverTooltip)
		#elseif defined(__USE_WIN32_COMPAT__)
			ShowWebToolTip lblMouseHoverToolTip, *FHintMouseHover, X, Y
		#else
			Dim As TOOLINFO    ti
			ZeroMemory(@ti, SizeOf(ti))
			
			ti.cbSize = SizeOf(ti)
			ti.hwnd   = FHandle
			'ti.uId    = Cast(UINT, FHandle)
			
			If hwndTTMouseHover = 0 Then
				TTMouseHover.CreateWnd
				hwndTTMouseHover = TTMouseHover.Handle 'CreateWindowW(TOOLTIPS_CLASS, "", WS_POPUP, CW_USEDEFAULT, CW_USEDEFAULT, CW_USEDEFAULT, CW_USEDEFAULT, NULL, Cast(HMENU, NULL), GetModuleHandle(NULL), NULL)
				If g_darkModeEnabled Then
					SetWindowTheme(hwndTTMouseHover, "DarkMode_Explorer", nullptr)
				End If
				ti.uFlags = TTF_IDISHWND Or TTF_TRACK Or TTF_ABSOLUTE Or TTF_PARSELINKS Or TTF_TRANSPARENT
				ti.hinst  = GetModuleHandle(NULL)
				ti.lpszText  = FHintMouseHover
				
				SendMessage(hwndTTMouseHover, TTM_ADDTOOL, 0, Cast(LPARAM, @ti))
			Else
				SendMessage(hwndTTMouseHover, TTM_GETTOOLINFO, 0, CInt(@ti))
				
				ti.lpszText = FHintMouseHover
				
				SendMessage(hwndTTMouseHover, TTM_UPDATETIPTEXT, 0, CInt(@ti))
			End If
			
			SendMessage(hwndTTMouseHover, TTM_SETMAXTIPWIDTH, 0, 1000)
			SendMessage(hwndTTMouseHover, TTM_TRACKACTIVATE, True, Cast(LPARAM, @ti))
			
			Var Result = SendMessage(hwndTTMouseHover, TTM_GETBUBBLESIZE, 0, Cast(LPARAM, @ti))
			
			Dim As ..Rect rc, rc2
			GetWindowRect(FHandle, @rc)
			SendMessage(hwndTTMouseHover, TTM_TRACKPOSITION, 0, MAKELPARAM(rc.Left + ScaleX(X), rc.Top + ScaleY(Y)))
		#endif
		If IsFocused Then This.SetFocus
		MouseHoverToolTipShowed = True
	End Sub
	
	Sub EditControl.ShowToolTipAt(iSelEndLine As Integer, iSelEndChar As Integer)
		Var nCaretPosY = GetCaretPosY(iSelEndLine)
		Var nCaretPosX = TextWidth(GetTabbedText(..Left(Lines(iSelEndLine), iSelEndChar)))
		Var HCaretPos = LeftMargin + nCaretPosX - IIf(bDividedX AndAlso ActiveCodePane = 0, HScrollPosLeft, HScrollPosRight) * dwCharX + IIf(bDividedX AndAlso ActiveCodePane = 1, iDividedX + 7, 0)
		Var VCaretPos = (nCaretPosY - IIf(ActiveCodePane = 0, VScrollPosTop, VScrollPosBottom) + 1) * dwCharY + IIf(bDividedY AndAlso ActiveCodePane = 1, iDividedY + 7, 0)
		ToolTipChar = iSelEndChar
		#ifdef __USE_GTK__
			Dim As gint x, y
			gtk_label_set_markup(GTK_LABEL(lblTooltip), HintToMarkup(*FHint))
			gdk_window_get_origin(gtk_widget_get_window(widget), @x, @y)
			gtk_window_move(GTK_WINDOW(winTooltip), ScaleX(HCaretPos) + x, ScaleY(VCaretPos) + y)
			gtk_window_resize(GTK_WINDOW(winTooltip), ScaleX(100), ScaleY(25))
			gtk_widget_show_all(winTooltip)
		#elseif defined(__USE_WIN32_COMPAT__)
			If ShowTooltipsAtTheTop Then
				ShowWebToolTip lblToolTip, *FHint, HCaretPos, VCaretPos - dwCharY, True
			Else
				ShowWebToolTip lblToolTip, *FHint, HCaretPos, VCaretPos + UnScaleY(5)
			End If
		#else
			Dim As TOOLINFO    ti
			ZeroMemory(@ti, SizeOf(ti))
			
			ti.cbSize = SizeOf(ti)
			ti.hwnd   = FHandle
			'ti.uId    = Cast(UINT, FHandle)
			
			If hwndTT = 0 Then
				TT.CreateWnd
				hwndTT = TT.Handle 'CreateWindowW(TOOLTIPS_CLASS, "", WS_POPUP, CW_USEDEFAULT, CW_USEDEFAULT, CW_USEDEFAULT, CW_USEDEFAULT, NULL, Cast(HMENU, NULL), GetModuleHandle(NULL), NULL)
				If g_darkModeEnabled Then
					SetWindowTheme(hwndTT, "DarkMode_Explorer", nullptr)
				End If
				ti.uFlags = TTF_IDISHWND Or TTF_TRACK Or TTF_ABSOLUTE Or TTF_PARSELINKS Or TTF_TRANSPARENT
				ti.hinst  = GetModuleHandle(NULL)
				ti.lpszText  = FHint
				
				SendMessage(hwndTT, TTM_ADDTOOL, 0, Cast(LPARAM, @ti))
			Else
				SendMessage(hwndTT, TTM_GETTOOLINFO, 0, CInt(@ti))
				
				ti.lpszText = FHint
				
				SendMessage(hwndTT, TTM_UPDATETIPTEXT, 0, CInt(@ti))
			End If
			
			SendMessage(hwndTT, TTM_SETMAXTIPWIDTH, 0, 1000)
			SendMessage(hwndTT, TTM_TRACKACTIVATE, True, Cast(LPARAM, @ti))
			
			Var Result = SendMessage(hwndTT, TTM_GETBUBBLESIZE, 0, Cast(LPARAM, @ti))
			
			Dim As ..Rect rc, rc2
			GetWindowRect(FHandle, @rc)
			SendMessage(hwndTT, TTM_TRACKPOSITION, 0, MAKELPARAM(rc.Left + ScaleX(HCaretPos), rc.Top + IIf(ShowTooltipsAtTheTop, ScaleY(VCaretPos - dwCharY) - HiWord(Result), ScaleY(VCaretPos + 5))))
		#endif
		ToolTipShowed = True
	End Sub
	
	Sub EditControl.UpdateDropDownToolTip()
		#ifdef __USE_GTK__
			gtk_label_set_markup(GTK_LABEL(lblDropDownTooltip), HintToMarkup(*FHintDropDown))
		#elseif defined(__USE_WIN32_COMPAT__)
			If lblDropDownToolTip.Visible Then ShowWebToolTip lblDropDownToolTip, *FHintDropDown, lblDropDownToolTip.Left, lblDropDownToolTip.Top
		#else
			If hwndTTDropDown <> 0 Then
				Dim As TOOLINFO    ti
				ZeroMemory(@ti, SizeOf(ti))
				
				ti.cbSize = SizeOf(ti)
				ti.hwnd   = FHandle
				
				SendMessage(hwndTTDropDown, TTM_GETTOOLINFO, 0, CInt(@ti))
				
				If *FHintDropDown = "" Then WLet(FHintDropDown, " ")
				
				ti.lpszText = FHintDropDown
				
				SendMessage(hwndTTDropDown, TTM_UPDATETIPTEXT, 0, CInt(@ti))
			End If
		#endif
	End Sub
	
	Sub EditControl.UpdateMouseHoverToolTip()
		#ifdef __USE_GTK__
			gtk_label_set_markup(GTK_LABEL(lblMouseHoverTooltip), HintToMarkup(*FHintMouseHover))
		#elseif defined(__USE_WIN32_COMPAT__)
			If lblMouseHoverToolTip.Visible Then ShowWebToolTip lblMouseHoverToolTip, *FHintMouseHover, MouseHoverToolTipX, MouseHoverToolTipY
		#else
			If hwndTTMouseHover <> 0 Then
				Dim As TOOLINFO    ti
				ZeroMemory(@ti, SizeOf(ti))
				
				ti.cbSize = SizeOf(ti)
				ti.hwnd   = FHandle
				
				SendMessage(hwndTTMouseHover, TTM_GETTOOLINFO, 0, CInt(@ti))
				
				If *FHintMouseHover = "" Then WLet(FHintMouseHover, " ")
				
				ti.lpszText = FHintMouseHover
				
				SendMessage(hwndTTMouseHover, TTM_UPDATETIPTEXT, 0, CInt(@ti))
			End If
		#endif
	End Sub
	
	Sub EditControl.UpdateToolTip()
		#ifdef __USE_GTK__
			gtk_label_set_markup(GTK_LABEL(lblTooltip), HintToMarkup(*FHint))
		#elseif defined(__USE_WIN32_COMPAT__)
			If lblToolTip.Visible Then ShowWebToolTip lblToolTip, *FHint, ToolTipX, ToolTipY, ToolTipAtTheTop
		#else
			If hwndTT <> 0 Then
				Dim As TOOLINFO    ti
				ZeroMemory(@ti, SizeOf(ti))
				
				ti.cbSize = SizeOf(ti)
				ti.hwnd   = FHandle
				
				SendMessage(hwndTT, TTM_GETTOOLINFO, 0, CInt(@ti))
				
				ti.lpszText = FHint
				
				SendMessage(hwndTT, TTM_UPDATETIPTEXT, 0, CInt(@ti))
			End If
		#endif
	End Sub
	
	Sub EditControl.CloseDropDown()
		DropDownShowed = False
		#ifdef __USE_GTK__
			gtk_widget_hide(GTK_WIDGET(winIntellisense))
		#else
			cboIntellisense.ShowDropDown False
			#ifdef __USE_WIN32_COMPAT__
				pnlIntellisense.Visible = False
			#endif
		#endif
		CloseDropDownToolTip
		If OnDropDownCloseUp Then OnDropDownCloseUp(*Designer, This)
	End Sub
	
	Sub EditControl.CloseDropDownToolTip()
		DropDownToolTipShowed = False
		#ifdef __USE_GTK__
			gtk_widget_hide(GTK_WIDGET(winDropDownTooltip))
		#elseif defined(__USE_WIN32_COMPAT__)
			lblDropDownToolTip.Visible = False
		#else
			Dim As TOOLINFO    ti
			ZeroMemory(@ti, SizeOf(ti))
			
			ti.cbSize = SizeOf(ti)
			ti.hwnd   = FHandle
			'ti.uId    = Cast(UINT, FHandle)
			
			SendMessage(hwndTTDropDown, TTM_TRACKACTIVATE, False, Cast(LPARAM, @ti))
		#endif
	End Sub
	
	Sub EditControl.CloseMouseHoverToolTip()
		MouseHoverToolTipShowed = False
		#ifdef __USE_GTK__
			gtk_widget_hide(GTK_WIDGET(winMouseHoverTooltip))
		#elseif defined(__USE_WIN32_COMPAT__)
			lblMouseHoverToolTip.Visible = False
		#else
			Dim As TOOLINFO    ti
			ZeroMemory(@ti, SizeOf(ti))
			
			ti.cbSize = SizeOf(ti)
			ti.hwnd   = FHandle
			'ti.uId    = Cast(UINT, FHandle)
			
			SendMessage(hwndTTMouseHover, TTM_TRACKACTIVATE, False, Cast(LPARAM, @ti))
		#endif
	End Sub
	
	Sub EditControl.CloseToolTip()
		ToolTipShowed = False
		#ifdef __USE_GTK__
			gtk_widget_hide(GTK_WIDGET(winTooltip))
		#elseif defined(__USE_WIN32_COMPAT__)
			lblToolTip.Visible = False
		#else
			Dim As TOOLINFO    ti
			ZeroMemory(@ti, SizeOf(ti))
			
			ti.cbSize = SizeOf(ti)
			ti.hwnd   = FHandle
			'ti.uId    = Cast(UINT, FHandle)
			
			SendMessage(hwndTT, TTM_TRACKACTIVATE, False, Cast(LPARAM, @ti))
		#endif
	End Sub
	
	Function GetIdentifierCase(ByRef IdentifierWord As String, ByRef OriginalCaseWord As String) As String
		If ChangeIdentifiersCase Then
			Select Case ChoosedIdentifiersCase
			Case IdentifiersCase.OriginalCase: Return OriginalCaseWord
			Case IdentifiersCase.CapitalizedCase: Return UCase(Left(IdentifierWord, 1)) & LCase(Mid(IdentifierWord, 2))
			Case IdentifiersCase.LowerCase: Return LCase(IdentifierWord)
			Case IdentifiersCase.UpperCase: Return UCase(IdentifierWord)
			End Select
		End If
		Return IdentifierWord
	End Function
	
	'The functions that can be written with $ at the end, in lower case. name$ is a variable, though Name is a keyword
	Function IsStringFunction(ByRef sName As String) As Boolean
		If Not EndsWith(sName, "$") Then Return False
		Return CBool(InStr("|bin$|chr$|command$|curdir$|date$|dir$|environ$|exepath$|format$|hex$|inkey$|input$|lcase$|left$|ltrim$|mid$|mkd$|mki$|mkl$|mklongint$|mks$|mkshort$|oct$|right$|rtrim$|space$|str$|string$|time$|trim$|ucase$|", "|" & sName & "|") > 0)
	End Function
	
	Function GetKeyWordCase(ByRef KeyWord As String, KeyWordsList As WStringOrStringList Ptr = 0, OriginalCaseWord As String = "") As String
		If ChangeKeyWordsCase Then
			Select Case ChoosedKeyWordsCase
			Case KeyWordsCase.OriginalCase
				If OriginalCaseWord <> "" Then Return OriginalCaseWord
				If KeyWordsList <> 0 Then
					Var Idx = KeyWordsList->IndexOf(LCase(KeyWord))
					If Idx <> -1 Then Return KeyWordsList->Item(Idx)
					If StartsWith(KeyWord, "..") Then
						Idx = KeyWordsList->IndexOf(LCase(Mid(KeyWord, 3)))
						If Idx <> -1 Then Return ".." & KeyWordsList->Item(Idx)
					End If
				End If
			Case KeyWordsCase.LowerCase: Return LCase(KeyWord) ': Return *TempString
			Case KeyWordsCase.UpperCase: Return UCase(KeyWord) ': Return *TempString
			End Select
		End If
		Return KeyWord
	End Function
	
	#ifdef __USE_GTK__
		Function EditControl.ActivateLink(label As GtkLabel Ptr, uri As gchar Ptr, user_data As gpointer) As Boolean
			Dim As EditControl Ptr ec = user_data
			If ec <> 0 Then
				If ec->OnToolTipLinkClicked Then ec->OnToolTipLinkClicked(*ec->Designer, *ec, *uri)
			End If
			Return True
		End Function
		
		#ifdef __USE_GTK2__
			Const GDK_KEY_dead_grave = &hfe50
			Const GDK_KEY_dead_greek = &hfe8c
		#endif
	#endif
	
	Sub EditControl.ProcessMessage(ByRef msg As Message)
		'?GetMessageName(msg.msg)
		Static bShifted As Boolean
		Static bCtrl As Boolean
		Static scrStyle As Integer, scrDirection As Integer
		#ifdef __USE_WIN32_COMPAT__
			'Web and Android: the CM_* messages of MyFbFramework come back as the WM_* messages of Windows (Win32Compat.bi)
			If Win32CompatDispatch(@This, msg) Then Exit Sub
		#endif
		#ifdef __USE_GTK__
			#ifdef __USE_GTK4__
				' Pseudo events (map, unmap, destroy) have no GdkEvent
				If msg.Event Then bShifted = gdk_event_get_modifier_state(msg.Event) And GDK_SHIFT_MASK
			#else
				bShifted = msg.Event->button.state And GDK_SHIFT_MASK
			#endif
			#ifdef __USE_GTK4__
				If msg.Event Then bCtrl = gdk_event_get_modifier_state(msg.Event) And GDK_CONTROL_MASK
			#else
				bCtrl = msg.Event->button.state And GDK_CONTROL_MASK
			#endif
		#else
			bShifted = GetKeyState(VK_SHIFT) And 8000
			bCtrl = GetKeyState(VK_CONTROL) And 8000
		#endif
		'Base.ProcessMessage(msg)
		#ifdef __USE_GTK__
			Dim As GdkEvent Ptr e = msg.Event
			#ifdef __USE_GTK4__
				Select Case gtk4compat_event_type(msg.Event)
			#else
				Select Case msg.Event->type
			#endif
		#else
			Select Case msg.Msg
			Case CM_CREATE
				'FontSettings()
				
				PaintControl
		#endif
			#ifdef __USE_GTK__
			Case GDK_CONFIGURE
				dwClientX = ClientWidth
				dwClientY = ClientHeight
				'Msg.result = True
			Case GDK_EXPOSE
				#ifndef __USE_GTK__
					PaintControl
				#endif
			#else
			Case WM_SIZE
				Var dDividedX = iDividedX / dwClientX
				Var dDividedY = iDividedY / dwClientY
				dwClientX = UnScaleX(LoWord(msg.lParam))
				dwClientY = UnScaleY(HiWord(msg.lParam))
				If Not bDividedX Then
					MoveWindow sbScrollBarhRight, ScaleX(7), ScaleY(dwClientY - 17), ScaleX(dwClientX - 17 - 7), ScaleY(17), False
				Else
					iDividedX = dwClientX * dDividedX
					iDivideX = iDividedX
					MoveWindow sbScrollBarvTop, ScaleX(iDividedX - 17), 0, ScaleX(17), ScaleY(dwClientY - 17), False
					MoveWindow sbScrollBarhLeft, 0, ScaleY(dwClientY - 17), ScaleX(iDivideX - 17), ScaleY(17), False
					MoveWindow sbScrollBarhRight, ScaleX(iDivideX + 7), ScaleY(dwClientY - 17), ScaleX(dwClientX - iDivideX - 7 - 17), ScaleY(17), False
					RedrawWindow sbScrollBarhLeft, 0, 0, RDW_INVALIDATE
				End If
				If Not bDividedY Then
					MoveWindow sbScrollBarvBottom, ScaleX(dwClientX - 17), ScaleY(7), ScaleX(17), ScaleY(dwClientY - 17 - 7), False
				Else
					iDividedY = dwClientY * dDividedY
					iDivideY = iDividedY
					MoveWindow sbScrollBarvTop, ScaleX(dwClientX - 17), 0, ScaleX(17), ScaleY(iDivideY), False
					MoveWindow sbScrollBarvBottom, ScaleX(dwClientX - 17), ScaleY(iDivideY + 7), ScaleX(17), ScaleY(dwClientY - iDivideY - 7 - 17), False
					RedrawWindow sbScrollBarvTop, 0, 0, RDW_INVALIDATE
				End If
				RedrawWindow sbScrollBarhRight, 0, 0, RDW_INVALIDATE
				RedrawWindow sbScrollBarvBottom, 0, 0, RDW_INVALIDATE
				ResizeDirect2D
			#endif
			SetScrollsInfo
			#if defined(__USE_UIKIT__) OrElse defined(__USE_JNI__)
				'The keyboard of the screen made the window smaller: the line of the caret stays visible
				If GetFocus = FHandle Then ShowCaretPos True
			#endif
			#ifdef __USE_GTK__
			Case GDK_SCROLL
			#else
			Case WM_MOUSEWHEEL
			#endif
			If ToolTipShowed Then CloseToolTip
			#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
				If DropDownToolTipShowed AndAlso GetFocus = FHandle Then CloseDropDownToolTip
			#else
				If DropDownToolTipShowed Then CloseDropDownToolTip
			#endif
			If MouseHoverToolTipShowed Then CloseMouseHoverToolTip
			If DropDownShowed Then
				#ifdef __USE_WINAPI__
					Dim As HWND cmbHandle = Cast(HWND, SendMessageW(cboIntellisense.Handle, CBEM_GETCOMBOCONTROL, 0, 0))
					Dim As COMBOBOXINFO cbINFO
					cbINFO.cbSize = SizeOf(COMBOBOXINFO)
					GetComboBoxInfo(cmbHandle, @cbINFO)
					Dim As HWND lstHandle = cbINFO.hwndList
					SendMessage(lstHandle, WM_MOUSEWHEEL, msg.wParam, msg.lParam)
				#endif
			Else
				bInMiddleScroll = False
				Dim As Integer VScrollMax
				Dim As Integer Ptr pVScrollPos, pHScrollPos
				#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
					Dim As HWND sbScrollBarV, sbScrollBarH
				#else
					Dim As GtkAdjustment Ptr adjustmentv, adjustmenth
				#endif
				If bShifted Then
					VScrollMax = IIf(ActiveCodePane = 0, HScrollMaxLeft, HScrollMaxRight)
					If ActiveCodePane = 0 Then
						pHScrollPos = @HScrollPosLeft
					Else
						pHScrollPos = @HScrollPosRight
					End If
					#ifdef __USE_GTK__
						adjustmenth = IIf(ActiveCodePane = 0, adjustmenthLeft, adjustmenthRight)
						OldPos = gtk_adjustment_get_value(adjustmenth)
						#ifndef __USE_GTK2__
							#ifdef __USE_GTK4__
								scrDirection = gtk4compat_event_delta_y(e)
							#else
								scrDirection = e->scroll.delta_y
							#endif
						#else
							scrDirection = IIf(e->scroll.direction = GDK_SCROLL_UP, -1, 1)
						#endif
					#else
						sbScrollBarH = IIf(ActiveCodePane = 0, sbScrollBarhLeft, sbScrollBarhRight)
						#ifdef __FB_64BIT__
							If msg.wParam < 4000000000 Then
								scrDirection = 1
							Else
								scrDirection = -1
							End If
						#else
							scrDirection = Sgn(msg.wParam)
						#endif
						si.cbSize = SizeOf (si)
						si.fMask  = SIF_ALL
						GetScrollInfo (sbScrollBarH, SB_CTL, @si)
						'GetScrollInfo (FHandle, SB_VERT, @si)
						OldPos = si.nPos
					#endif
				Else
					VScrollMax = IIf(ActiveCodePane = 0, VScrollMaxTop, VScrollMaxBottom)
					If ActiveCodePane = 0 Then
						pVScrollPos = @VScrollPosTop
					Else
						pVScrollPos = @VScrollPosBottom
					End If
					#ifdef __USE_GTK__
						adjustmentv = IIf(ActiveCodePane = 0, adjustmentvTop, adjustmentvBottom)
						OldPos = gtk_adjustment_get_value(adjustmentv)
						#ifndef __USE_GTK2__
							#ifdef __USE_GTK4__
								scrDirection = gtk4compat_event_delta_y(e)
							#else
								scrDirection = e->scroll.delta_y
							#endif
						#else
							scrDirection = IIf(e->scroll.direction = GDK_SCROLL_UP, -1, 1)
						#endif
					#else
						sbScrollBarV = IIf(ActiveCodePane = 0, sbScrollBarvTop, sbScrollBarvBottom)
						#ifdef __FB_64BIT__
							If msg.wParam < 4000000000 Then
								scrDirection = 1
							Else
								scrDirection = -1
							End If
						#else
							scrDirection = Sgn(msg.wParam)
						#endif
						si.cbSize = SizeOf (si)
						si.fMask  = SIF_ALL
						GetScrollInfo (sbScrollBarV, SB_CTL, @si)
						'GetScrollInfo (FHandle, SB_VERT, @si)
						OldPos = si.nPos
					#endif
				End If
				If bCtrl Then
					EditorFontSize = Max(1, EditorFontSize + scrDirection)
					PaintControl
				ElseIf VScrollMax <> 0 Then
					If bShifted Then
						#ifdef __USE_GTK__
							If scrDirection > 0 Then
								gtk_adjustment_set_value(adjustmenth, Min(OldPos + 3, gtk_adjustment_get_upper(adjustmenth)))
							ElseIf scrDirection < 0 Then
								gtk_adjustment_set_value(adjustmenth, Max(OldPos - 3, gtk_adjustment_get_lower(adjustmenth)))
							End If
							'If Not gtk_adjustment_get_value(adjustmentv) = OldPos Then
							*pHScrollPos = gtk_adjustment_get_value(adjustmenth)
							ShowCaretPos False
							'PaintControl
							If GTK_IS_WIDGET(widget) Then gtk_widget_queue_draw(widget)
							'End If
						#else
							If scrDirection = -1 Then
								si.nPos = Min(si.nPos + 3, si.nMax)
							Else
								si.nPos = Max(si.nPos - 3, si.nMin)
							End If
							si.fMask = SIF_POS
							SetScrollInfo(sbScrollBarH, SB_CTL, @si, True)
							'SetScrollInfo(FHandle, SB_HORZ, @si, True)
							GetScrollInfo(sbScrollBarH, SB_CTL, @si)
							'GetScrollInfo(FHandle, SB_HORZ, @si)
							If (Not si.nPos = OldPos) Then
								*pHScrollPos = si.nPos
								ShowCaretPos False
								If DownButton = 0 Then
									#ifdef __USE_GTK__
										#ifdef __USE_GTK4__
											FSelEndLine = LineIndexFromPoint(IIf(gtk4compat_event_x(e) > 60000, 0, gtk4compat_event_x(e)), IIf(gtk4compat_event_y(e) > 60000, 0, gtk4compat_event_y(e)))
										#else
											FSelEndLine = LineIndexFromPoint(IIf(e->button.x > 60000, 0, e->button.x), IIf(e->button.y > 60000, 0, e->button.y))
										#endif
										#ifdef __USE_GTK4__
											FSelEndChar = CharIndexFromPoint(IIf(gtk4compat_event_x(e) > 60000, 0, gtk4compat_event_x(e)), IIf(gtk4compat_event_y(e) > 60000, 0, gtk4compat_event_y(e)))
										#else
											FSelEndChar = CharIndexFromPoint(IIf(e->button.x > 60000, 0, e->button.x), IIf(e->button.y > 60000, 0, e->button.y))
										#endif
										#ifdef __USE_GTK4__
											If gtk4compat_event_x(e) < LeftMargin Then
										#else
											If e->button.x < LeftMargin Then
										#endif
									#else
										dwTemp = GetMessagePos
										psPoints = MAKEPOINTS(dwTemp)
										poPoint.X = psPoints.x
										poPoint.Y = psPoints.y
										..ScreenToClient(Handle, @poPoint)
										FSelEndLine = LineIndexFromPoint(UnScaleX(poPoint.X), UnScaleY(poPoint.Y))
										FSelEndChar = CharIndexFromPoint(UnScaleX(poPoint.X), UnScaleY(poPoint.Y))
										If poPoint.X < LeftMargin Then
									#endif
									End If
								End If
								PaintControl
							End If
						#endif
					Else
						#ifdef __USE_GTK__
							If scrDirection > 0 Then
								gtk_adjustment_set_value(adjustmentv, Min(OldPos + 3, gtk_adjustment_get_upper(adjustmentv)))
							ElseIf scrDirection < 0 Then
								gtk_adjustment_set_value(adjustmentv, Max(OldPos - 3, gtk_adjustment_get_lower(adjustmentv)))
							End If
							'If Not gtk_adjustment_get_value(adjustmentv) = OldPos Then
							*pVScrollPos = gtk_adjustment_get_value(adjustmentv)
							ShowCaretPos False
							'PaintControl
							If GTK_IS_WIDGET(widget) Then gtk_widget_queue_draw(widget)
							'End If
						#else
							If scrDirection = -1 Then
								si.nPos = Min(si.nPos + 3, si.nMax)
							Else
								si.nPos = Max(si.nPos - 3, si.nMin)
							End If
							si.fMask = SIF_POS
							SetScrollInfo(sbScrollBarV, SB_CTL, @si, True)
							'SetScrollInfo(FHandle, SB_VERT, @si, True)
							GetScrollInfo(sbScrollBarV, SB_CTL, @si)
							'GetScrollInfo(FHandle, SB_VERT, @si)
							If (Not si.nPos = OldPos) Then
								*pVScrollPos = si.nPos
								ShowCaretPos False
								If DownButton = 0 Then
									#ifdef __USE_GTK__
										#ifdef __USE_GTK4__
											FSelEndLine = LineIndexFromPoint(IIf(gtk4compat_event_x(e) > 60000, 0, gtk4compat_event_x(e)), IIf(gtk4compat_event_y(e) > 60000, 0, gtk4compat_event_y(e)))
										#else
											FSelEndLine = LineIndexFromPoint(IIf(e->button.x > 60000, 0, e->button.x), IIf(e->button.y > 60000, 0, e->button.y))
										#endif
										#ifdef __USE_GTK4__
											FSelEndChar = CharIndexFromPoint(IIf(gtk4compat_event_x(e) > 60000, 0, gtk4compat_event_x(e)), IIf(gtk4compat_event_y(e) > 60000, 0, gtk4compat_event_y(e)))
										#else
											FSelEndChar = CharIndexFromPoint(IIf(e->button.x > 60000, 0, e->button.x), IIf(e->button.y > 60000, 0, e->button.y))
										#endif
										#ifdef __USE_GTK4__
											If gtk4compat_event_x(e) < LeftMargin Then
										#else
											If e->button.x < LeftMargin Then
										#endif
									#else
										dwTemp = GetMessagePos
										psPoints = MAKEPOINTS(dwTemp)
										poPoint.X = psPoints.x
										poPoint.Y = psPoints.y
										..ScreenToClient(Handle, @poPoint)
										FSelEndLine = LineIndexFromPoint(UnScaleX(poPoint.X), UnScaleY(poPoint.Y))
										FSelEndChar = CharIndexFromPoint(UnScaleX(poPoint.X), UnScaleY(poPoint.Y))
										If poPoint.X < LeftMargin Then
									#endif
										If FSelEndLine < FSelStartLine Then
											'FSelStart = LineFromCharIndex(FSelStart)
											'FSelStart = CharIndexFromLine(FSelStart) + LineLength(FSelStart)
											FSelStartChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelStartLine))->Text)
										Else
											FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
										End If
									End If
								End If
								PaintControl
							End If
						#endif
					End If
				End If
			End If
			#ifdef __USE_WINAPI__
			Case WM_NOTIFY
				Dim As LPNMHDR lp = Cast(LPNMHDR, msg.lParam)
				Select Case lp->code
				Case TTN_LINKCLICK
					Dim As PNMLINK pNMLink1 = Cast(PNMLINK, msg.lParam)
					Dim As LITEM item = pNMLink1->item
					If OnToolTipLinkClicked Then OnToolTipLinkClicked(*Designer, This, item.szUrl)
				End Select
			Case WM_DPICHANGED
				Canvas.xdpi = xdpi
				Canvas.ydpi = ydpi
				Font.xdpi = xdpi
				Font.ydpi = ydpi
				Font.Size = Font.Size
				FontSettings
			Case WM_IME_STARTCOMPOSITION ', WM_IME_COMPOSITION
				Dim hIMC As HIMC = ImmGetContext(FHandle)
				If hIMC <> NULL Then
					Dim pt As ..Point
					pt.X = ScaleX(HCaretPos)
					pt.Y = ScaleY(VCaretPos)
					
					Dim cf As COMPOSITIONFORM
					cf.dwStyle = CFS_POINT
					cf.ptCurrentPos = pt
					ImmSetCompositionWindow(hIMC, @cf)
					
					Dim candf As CANDIDATEFORM
					candf.dwIndex = 0
					candf.dwStyle = CFS_CANDIDATEPOS
					candf.ptCurrentPos = pt
					ImmSetCandidateWindow(hIMC, @candf)
					
					ImmReleaseContext(FHandle, hIMC)
				End If
			#endif
			#ifndef __USE_GTK__
			Case WM_SETCURSOR
				dwTemp = GetMessagePos
				psPoints = MAKEPOINTS(dwTemp)
				poPoint.X = psPoints.x
				poPoint.Y = psPoints.y
				..ScreenToClient(Handle, @poPoint)
				iCursorLine = LineIndexFromPoint(UnScaleX(poPoint.X), UnScaleY(poPoint.Y), IIf((bDividedY AndAlso UnScaleY(poPoint.Y) <= iDividedY) OrElse (bDividedX AndAlso UnScaleX(poPoint.X) <= iDividedX), 0, 1))
				'The hand over the box of a fold, the start of a line and an include file; the Web has no cursor of a
				'resource (crHand_.Handle is 0): the hand of the browser
				Dim As HCURSOR hHand = crHand_.Handle
				#ifndef __USE_WINAPI__
					hHand = LoadCursor(NULL, IDC_HAND)
				#endif
				'If Cast(EditControlLine Ptr, Content.Lines.Items[i])->Collapsible Then
				'If p.X < LeftMargin AndAlso p.X > LeftMargin - 15 Then
				If bDividedX AndAlso UnScaleX(poPoint.X) >= iDividedX AndAlso UnScaleX(poPoint.X) <= iDividedX + 7 Then
					msg.Result = Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_SIZEWE)))
					Return
				ElseIf bDividedY AndAlso UnScaleY(poPoint.Y) >= iDividedY AndAlso UnScaleY(poPoint.Y) <= iDividedY + 7 Then
					msg.Result = Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_SIZENS)))
					Return
				ElseIf bDividedX AndAlso UnScaleX(poPoint.X) >= iDividedX - 17 AndAlso UnScaleX(poPoint.X) <= iDividedX Then
					msg.Result = Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_ARROW)))
					Return
				ElseIf UnScaleX(poPoint.X) > dwClientX - 17 OrElse UnScaleY(poPoint.Y) > dwClientY - 17 Then
					If UnScaleX(poPoint.X) < 7 AndAlso Not bDividedX Then
						msg.Result = Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_SIZEWE)))
					ElseIf UnScaleY(poPoint.Y) < 7 AndAlso Not bDividedY Then
						msg.Result = Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_SIZENS)))
					Else
						msg.Result = Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_ARROW)))
					End If
					Return
				ElseIf bInMiddleScroll Then
					If Abs(UnScaleX(poPoint.X) - MButtonX) < 12 AndAlso Abs(UnScaleY(poPoint.Y) - MButtonY) < 12 Then
						msg.Result = Cast(LRESULT, SetCursor(crScroll.Handle))
					ElseIf UnScaleX(poPoint.X) < MButtonX AndAlso Abs(UnScaleY(poPoint.Y) - MButtonY) <= Abs(UnScaleX(poPoint.X) - MButtonX) Then
						msg.Result = Cast(LRESULT, SetCursor(crScrollLeft.Handle))
					ElseIf UnScaleX(poPoint.X) > MButtonX AndAlso Abs(UnScaleY(poPoint.Y) - MButtonY) <= Abs(UnScaleX(poPoint.X) - MButtonX) Then
						msg.Result = Cast(LRESULT, SetCursor(crScrollRight.Handle))
					ElseIf UnScaleY(poPoint.Y) < MButtonY AndAlso Abs(UnScaleX(poPoint.X) - MButtonX) <= Abs(UnScaleY(poPoint.Y) - MButtonY) Then
						msg.Result = Cast(LRESULT, SetCursor(crScrollUp.Handle))
					ElseIf UnScaleY(poPoint.Y) > MButtonY AndAlso Abs(UnScaleX(poPoint.X) - MButtonX) <= Abs(UnScaleY(poPoint.Y) - MButtonY) Then
						msg.Result = Cast(LRESULT, SetCursor(crScrollDown.Handle))
					End If
					If bScrollStarted Then
						bScrollStarted = False
						PaintControl
					End If
					Return
				ElseIf InStartOfLine(iCursorLine, UnScaleX(poPoint.X), UnScaleY(poPoint.Y)) Then
					msg.Result = Cast(LRESULT, SetCursor(hHand))
					Return
				ElseIf InCollapseRect(iCursorLine, UnScaleX(poPoint.X), UnScaleY(poPoint.Y)) OrElse InCollapsedMark(iCursorLine, UnScaleX(poPoint.X), UnScaleY(poPoint.Y)) Then
					msg.Result = Cast(LRESULT, SetCursor(hHand))
					Return
				ElseIf Not bShifted AndAlso HasRealSelection() AndAlso PointIsInsideSelection(UnScaleX(poPoint.X), UnScaleY(poPoint.Y)) Then
					msg.Result = Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_ARROW)))
					Return
				Else
					bInIncludeFileRect = bCtrl AndAlso InIncludeFileRect(iCursorLine, UnScaleX(poPoint.X), UnScaleY(poPoint.Y))
					If bInIncludeFileRectOld <> bInIncludeFileRect OrElse iCursorLineOld <> iCursorLine Then PaintControl
					iCursorLineOld = iCursorLine
					bInIncludeFileRectOld = bInIncludeFileRect
					If bInIncludeFileRect Then
						msg.Result = Cast(LRESULT, SetCursor(hHand))
						Return
					End If
				End If
				'End If
				'If LoWord(msg.lParam) = HTCLIENT Then
				'    'msg.Result = Cast(LResult, SetCursor(crHand_.Handle))
				'    SetCursor(crHand_.Handle)
				'    Return
				'End If
			Case WM_HSCROLL, WM_VSCROLL
				Dim As HWND ScrollBarHandle
				Dim As Integer Ptr pVScrollPos, pHScrollPos
				If msg.Msg = WM_HSCROLL Then
					scrStyle = SB_HORZ
					If bDividedX Then
						Dim As Point pt
						GetCursorPos @pt
						..ScreenToClient FHandle, @pt
						If pt.X <= iDividedX Then
							pHScrollPos = @HScrollPosLeft
							ScrollBarHandle = sbScrollBarhLeft
						Else
							pHScrollPos = @HScrollPosRight
							ScrollBarHandle = sbScrollBarhRight
						End If
					Else
						pHScrollPos = @HScrollPosRight
						ScrollBarHandle = sbScrollBarhRight
					End If
				Else
					If ToolTipShowed Then CloseToolTip()
					If DropDownToolTipShowed Then CloseDropDownToolTip
					If MouseHoverToolTipShowed Then CloseMouseHoverToolTip
					scrStyle = SB_VERT
					If bDividedY OrElse bDividedX Then
						Dim As Point pt
						GetCursorPos @pt
						..ScreenToClient FHandle, @pt
						If (bDividedY AndAlso pt.Y <= iDividedY) OrElse (bDividedX AndAlso pt.X <= iDividedX + (dwClientX - iDividedX) / 2) Then
							pVScrollPos = @VScrollPosTop
							ScrollBarHandle = sbScrollBarvTop
						Else
							pVScrollPos = @VScrollPosBottom
							ScrollBarHandle = sbScrollBarvBottom
						End If
					Else
						pVScrollPos = @VScrollPosBottom
						ScrollBarHandle = sbScrollBarvBottom
					End If
				End If
				si.cbSize = SizeOf (si)
				si.fMask  = SIF_ALL
				GetScrollInfo(ScrollBarHandle, SB_CTL, @si)
				'GetScrollInfo(FHandle, scrStyle, @si)
				OldPos = si.nPos
				Select Case msg.wParamLo
				Case SB_TOP, SB_LEFT
					si.nPos = si.nMin
				Case SB_BOTTOM, SB_RIGHT
					si.nPos = si.nMax
				Case SB_LINEUP, SB_LINELEFT
					si.nPos -= 1
				Case SB_LINEDOWN, SB_LINERIGHT
					si.nPos += 1
				Case SB_PAGEUP, SB_PAGELEFT
					si.nPos -= si.nPage
				Case SB_PAGEDOWN, SB_PAGERIGHT
					si.nPos += si.nPage
				Case SB_ENDSCROLL
					'si.nPos = si.nTrackPos
				Case SB_THUMBPOSITION
					si.nPos = si.nTrackPos
				Case SB_THUMBTRACK
					si.nPos = si.nTrackPos
				End Select
				si.fMask = SIF_POS Or SIF_TRACKPOS
				si.nPos = Min(Max(si.nPos, si.nMin), si.nMax)
				'si.nTrackPos = si.nTrackPos
				'If msg.wParamLo <> SB_THUMBTRACK Then
				'?msg.wParamLo
				'SetScrollInfo(ScrollBarHandle, SB_CTL, @si, True)
				'End If
				'SetScrollInfo(FHandle, scrStyle, @si, True)
				'GetScrollInfo(ScrollBarHandle, SB_CTL, @si)
				'GetScrollInfo(FHandle, scrStyle, @si)
				If (Not si.nPos = OldPos) Then
					'SetScrollPos ScrollBarHandle, SB_CTL, si.nPos, False
					SetScrollInfo(ScrollBarHandle, SB_CTL, @si, False)
					If scrStyle = SB_HORZ Then
						*pHScrollPos = si.nPos
					Else
						*pVScrollPos = si.nPos
					End If
					ShowCaretPos False
					PaintControl
				End If
			#endif
			#ifdef __USE_GTK__
			Case GDK_FOCUS_CHANGE
				#ifdef __USE_GTK4__
					InFocus = gtk4compat_event_focus_in(e)
				#else
					InFocus = Cast(GdkEventFocus Ptr, e)->in
				#endif
				If InFocus Then
					If FBlinkTimerId = 0 Then FBlinkTimerId = gdk_threads_add_timeout(This.BlinkTime, Cast(GSourceFunc, @Blink_cb), @This)
				Else
					If DropDownShowed Then CloseDropDown
					If ToolTipShowed Then CloseToolTip
				End If
			#else
			Case WM_SETFOCUS
				CreateCaret(FHandle, 0, 0, ScaleY(dwCharY))
				'ScrollToCaret
				ShowCaret(FHandle)
				FocusEC = @This
				If pRenderTarget <> 0 Then
					SetTimer FHandle, 2, BlinkTime, @EC_TimerProcBlink
				End If
			Case WM_KILLFOCUS
				HideCaret(FHandle)
				DestroyCaret()
				If LCase(GetClassNameOf(Cast(HWND, msg.wParam))) <> "tooltips" Then
					If ToolTipShowed Then CloseToolTip
					If DropDownToolTipShowed Then CloseDropDownToolTip
					If MouseHoverToolTipShowed Then CloseMouseHoverToolTip
				End If
				KillTimer FHandle, 2
				CaretOn = False
				If pRenderTarget <> 0 Then
					PaintControl
				End If
			Case WM_UNDO
				Undo
				'Case WM_REDO
			Case WM_CUT
				CutToClipboard
			Case WM_COPY
				CopyToClipboard
			Case WM_PASTE
				PasteFromClipboard
			Case WM_GETDLGCODE: msg.Result = DLGC_HASSETSEL Or DLGC_WANTCHARS Or DLGC_WANTALLKEYS Or DLGC_WANTARROWS Or DLGC_WANTMESSAGE Or DLGC_WANTTAB
			#endif
			#ifdef __USE_GTK__
			Case GDK_KEY_PRESS
				'bInMButtonClicked = False
				#ifdef __USE_GTK4__
					bCtrl = gdk_event_get_modifier_state(msg.Event) And GDK_CONTROL_MASK
				#else
					bCtrl = msg.Event->key.state And GDK_CONTROL_MASK
				#endif
				#ifdef __USE_GTK4__
					bShifted = gdk_event_get_modifier_state(msg.Event) And GDK_SHIFT_MASK
				#else
					bShifted = msg.Event->key.state And GDK_SHIFT_MASK
				#endif
				#ifdef __USE_GTK4__
					If dead_key <> 0 OrElse (GDK_KEY_dead_grave <= gtk4compat_event_keyval(msg.Event)) AndAlso (gtk4compat_event_keyval(msg.Event) <= GDK_KEY_dead_greek) Then
				#else
					If dead_key <> 0 OrElse (GDK_KEY_dead_grave <= msg.Event->key.keyval) AndAlso (msg.Event->key.keyval <= GDK_KEY_dead_greek) Then
				#endif
					#ifdef __USE_GTK4__
						If gtk_im_context_filter_keypress(im_context, e) Then
					#else
						If gtk_im_context_filter_keypress(im_context, @e->key) Then
					#endif
						Return
					End If
				End If
				#ifdef __USE_GTK4__
					Select Case gtk4compat_event_keyval(e)
				#else
					Select Case e->key.keyval
				#endif
			#else
			Case WM_KEYDOWN
				bInMiddleScroll = False
				Select Case msg.wParam
			#endif
				#ifdef __USE_GTK__
				Case GDK_KEY_Cut
					CutToClipboard
				Case GDK_KEY_Copy
					CopyToClipboard
				Case GDK_KEY_Paste
					PasteFromClipboard
				Case GDK_KEY_Redo
					Redo
				Case GDK_KEY_Undo
					Undo
				#endif
				#ifdef __USE_GTK__
				Case GDK_KEY_Home
				#else
				Case VK_HOME
				#endif
				Dim As WString Ptr sTmpLine = Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text '
				Dim As Integer lChar = Len(*sTmpLine) - Len(LTrim(*sTmpLine, Any !"\t ")) ' Skip the space oe TABs.
				If FSelEndChar = lChar Then FSelEndChar = 0 Else FSelEndChar = lChar
				If bCtrl Then FSelEndLine = 0
				If Not bShifted Then
					FSelStartChar = FSelEndChar
					FSelStartLine = FSelEndLine
				End If
				ScrollToCaret
				OldnCaretPosX = nCaretPosX
				OldCharIndex = GetOldCharIndex
				#ifdef __USE_GTK__
				Case GDK_KEY_End
				#else
				Case VK_END
				#endif
				If bCtrl Then FSelEndLine = Content.Lines.Count - 1
				FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
				If Not bShifted Then
					FSelStartLine = FSelEndLine
					FSelStartChar = FSelEndChar
				End If
				ScrollToCaret
				OldnCaretPosX = nCaretPosX
				OldCharIndex = GetOldCharIndex
				#ifdef __USE_GTK__
				Case GDK_KEY_Escape
					If DropDownShowed Then CloseDropDown()
					If ToolTipShowed Then CloseToolTip()
				#else
				Case VK_ESCAPE
					If DropDownShowed Then CloseDropDown()
					If ToolTipShowed Then CloseToolTip()
				#endif
				#ifdef __USE_GTK__
				Case GDK_KEY_Delete
				#else
				Case VK_DELETE
				#endif
				If bShifted Then
					CutToClipboard
				Else
					If FSelEndLine = Content.Lines.Count - 1 And FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(Content.Lines.Count - 1))->Text) And FSelStartLine = FSelEndLine And FSelStartChar = FSelEndChar Then
						Return
					ElseIf FSelStartLine <> FSelEndLine Or FSelStartChar <> FSelEndChar Then
						DeleteSelectedText "Belgilangan matnni o`chirish"
					ElseIf bCtrl Then
						WordRight
						ChangeText "", 0, "Olddagi so`zni o`chirish"
					Else
						ChangeText "", 1, "Olddagi belgini o`chirish"
					End If
				End If
				#ifdef __USE_GTK__
				Case GDK_KEY_BACKSPACE
					If FSelStartLine = 0 And FSelEndLine = 0 And FSelStartChar = 0 And FSelEndChar = 0 Then
						Return
					ElseIf FSelStartLine <> FSelEndLine Or FSelStartChar <> FSelEndChar Then
						DeleteSelectedText "Belgilangan matn o`chirildi"
					ElseIf bCtrl Then
						WordLeft
						ChangeText "", 0, "Ortdagi so`z o`chirildi"
					Else
						WLet(FLine, Lines(FSelEndLine))
						Var n = Len(*FLine) - Len(LTrim(*FLine))
						If n > 0 AndAlso n = FSelEndChar AndAlso Mid(*FLine, FSelEndChar + 1, 1) <> " " Then
							Var d = Min(n, TabWidth - (n Mod TabWidth))
							bAddText = True
							ChangeText "", -d
						Else
							If FSelEndChar = 0 And FSelStartChar = 0 And FSelStartLine = FSelEndLine Then
								If CInt(FSelEndLine > 0) AndAlso CInt(Not Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine - 1])->Visible) Then
									ShowLine FSelEndLine - 1
								End If
							End If
							bAddText = True
							ChangeText "", -1
						End If
					End If
				#endif
				#ifdef __USE_GTK__
				Case GDK_KEY_Left
					msg.Result = True
				#else
				Case VK_LEFT
				#endif
				If CInt(FSelEndLine <> FSelStartLine Or FSelEndChar <> FSelStartChar) AndAlso CInt(Not bShifted) Then
					ChangeSelPos True
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex = GetOldCharIndex
				ElseIf FSelEndChar > 0 Or (FSelEndChar = 0 And FSelEndLine > 0) Then
					If CInt(bCtrl) Then
						WordLeft
					Else
						ChangePos -1
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex = GetOldCharIndex
				End If
				#ifdef __USE_GTK__
				Case GDK_KEY_Right
					msg.Result = True
				#else
				Case VK_RIGHT
				#endif
				If CInt(FSelEndLine <> FSelStartLine Or FSelEndChar <> FSelStartChar) And CInt(Not bShifted) Then
					ChangeSelPos False
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex = GetOldCharIndex
				ElseIf FSelEndChar < Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text) Or (FSelEndLine < Content.Lines.Count - 1) Then
					If CInt(bCtrl) Then
						WordRight
					Else
						ChangePos 1
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex = GetOldCharIndex
				End If
				#ifdef __USE_GTK__
				Case GDK_KEY_Up
					msg.Result = True
				#else
				Case VK_UP
				#endif
				If DropDownShowed Then
					#ifdef __USE_GTK__
						If Max(FocusedItemIndex, lvIntellisense.SelectedItemIndex) > 0 Then
							LastItemIndex = Max(FocusedItemIndex, lvIntellisense.SelectedItemIndex) - 1
							FocusedItemIndex = LastItemIndex
							lvIntellisense.SelectedItemIndex = LastItemIndex
						End If
					#else
						If Max(FocusedItemIndex, cboIntellisense.ItemIndex) > 0 Then
							LastItemIndex = Max(FocusedItemIndex, cboIntellisense.ItemIndex) - 1
							FocusedItemIndex = LastItemIndex
							cboIntellisense.ItemIndex = LastItemIndex
						End If
					#endif
				ElseIf bCtrl Then
					Dim bFind As Boolean
					For i As Integer = FSelEndLine - 1 To 1 Step -1
						With *Cast(EditControlLine Ptr, Content.Lines.Item(i - 1))
							If .ConstructionIndex > C_Enum AndAlso .ConstructionPart = 0 Then
								FSelEndLine = i
								'FSelEndChar = Len(*(.Text))
								bFind = True
								Exit For
							End If
						End With
					Next
					If Not bFind Then
						FSelEndLine = 0
						'FSelEndChar = 0
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					This.TopLine = FSelEndLine - 1
					ScrollToCaret
				ElseIf FSelEndLine = 0 Then
					If bShifted Then
						FSelEndChar = 0
						ScrollToCaret
					ElseIf FSelEndLine <> FSelStartLine Or FSelEndChar <> FSelStartChar Then
						ChangeSelPos True
						ScrollToCaret
					End If
				Else
					If FSelEndLine > 0 Then
						FSelEndLine = GetLineIndex(FSelEndLine, -1)
						FSelEndChar = GetCharIndexFromOld
						Var LengthOf = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
						If FSelEndChar > LengthOf Then FSelEndChar = LengthOf
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					ScrollToCaret
				End If
				#ifdef __USE_GTK__
				Case GDK_KEY_Down
					msg.Result = True
				#else
				Case VK_DOWN
				#endif
				If DropDownShowed Then
					'keybd_event(VK_DOWN, 0, KEYEVENTF_EXTENDEDKEY, 0)
					'                    SendMessage(cboIntellisense.Handle, WM_KEYDOWN, Cast(WPAram, VK_DOWN), 0)
					'Dim As ComboBoxInfo Info
					'Info.cbSize = SizeOf(ComboBoxInfo)
					'If GetComboBoxInfo(cboIntellisense.Handle,  @Info) AndAlso (Info.hwndList <> 0) Then
					'    PostMessage(Info.hwndList, LB_SETCURSEL, cboIntellisense.ItemIndex + 1, 0)
					'End If
					'?Info.hwndList
					#ifdef __USE_GTK__
						If Max(FocusedItemIndex, lvIntellisense.SelectedItemIndex) < lvIntellisense.ListItems.Count - 1 Then
							LastItemIndex = Max(FocusedItemIndex, lvIntellisense.SelectedItemIndex + 1)
							FocusedItemIndex = LastItemIndex
							lvIntellisense.SelectedItemIndex = LastItemIndex
						End If
					#else
						If Max(FocusedItemIndex, cboIntellisense.ItemIndex) < cboIntellisense.Items.Count - 1 Then
							LastItemIndex = Max(FocusedItemIndex, cboIntellisense.ItemIndex + 1)
							FocusedItemIndex = LastItemIndex
							cboIntellisense.ItemIndex = LastItemIndex
						End If
					#endif
				ElseIf bCtrl Then
					Dim bFind As Boolean
					For i As Integer = FSelEndLine + 1 To GetLineIndex(Content.Lines.Count - 1) - 1
						With *Cast(EditControlLine Ptr, Content.Lines.Item(i))
							If .ConstructionIndex > C_Enum AndAlso .ConstructionPart = 0 Then
								FSelEndLine = i + 1
								'FSelEndChar = Len(*(.Text))
								bFind = True
								Exit For
							End If
						End With
					Next
					If Not bFind Then
						FSelEndLine = GetLineIndex(Content.Lines.Count - 1)
						'FSelEndChar = 0
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					This.TopLine = FSelEndLine - 1
					ScrollToCaret
				ElseIf FSelEndLine = GetLineIndex(Content.Lines.Count - 1) Then
					If bShifted Then
						Var LengthOf = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
						FSelEndChar = LengthOf
						ScrollToCaret
					ElseIf FSelEndLine <> FSelStartLine Or FSelEndChar <> FSelStartChar Then
						ChangeSelPos False
						ScrollToCaret
					End If
				Else
					If FSelEndLine < GetLineIndex(Content.Lines.Count - 1) Then
						FSelEndLine = GetLineIndex(FSelEndLine, +1)
						FSelEndChar = GetCharIndexFromOld
						Var LengthOf = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
						If FSelEndChar > LengthOf Then FSelEndChar = LengthOf
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					ScrollToCaret
				End If
				#ifdef __USE_GTK__
				Case GDK_KEY_Page_Up
				#else
				Case VK_PRIOR
				#endif
				If DropDownShowed Then
					#ifdef __USE_GTK__
						If lvIntellisense.SelectedItemIndex > 1 Then LastItemIndex = Max(0, lvIntellisense.SelectedItemIndex - 6): lvIntellisense.SelectedItemIndex = LastItemIndex
					#else
						If cboIntellisense.ItemIndex > 1 Then LastItemIndex = Max(0, cboIntellisense.ItemIndex - 6): cboIntellisense.ItemIndex = LastItemIndex
					#endif
				ElseIf bCtrl Then
					Dim bFind As Boolean
					For i As Integer = FSelEndLine - 1 To 0 Step -1
						With *Cast(EditControlLine Ptr, Content.Lines.Item(i))
							If .ConstructionIndex > C_Enum AndAlso .ConstructionPart = 0 Then
								FSelEndLine = i
								bFind = True
								Exit For
							End If
						End With
					Next
					If Not bFind Then
						FSelEndLine = 0
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					This.TopLine = FSelEndLine
					ScrollToCaret
				ElseIf FSelEndLine < GetLineIndex(0, +VisibleLinesCount) Then
					FSelEndLine = 0
					FSelEndChar = 0
				Else
					FSelEndLine = GetLineIndex(FSelEndLine, -VisibleLinesCount)
					FSelEndChar = GetCharIndexFromOld
					Var LengthOf = LineLength(FSelEndLine)
					If FSelEndChar > LengthOf Then FSelEndChar = LengthOf
				End If
				If Not bShifted Then
					FSelStartLine = FSelEndLine
					FSelStartChar = FSelEndChar
				End If
				ScrollToCaret
				#ifdef __USE_GTK__
				Case GDK_KEY_Page_Down
				#else
				Case VK_NEXT
				#endif
				If DropDownShowed Then
					#ifdef __USE_GTK__
						If lvIntellisense.SelectedItemIndex < lvIntellisense.ListItems.Count - 1 Then LastItemIndex = Min(lvIntellisense.SelectedItemIndex + 6, lvIntellisense.ListItems.Count - 1): lvIntellisense.SelectedItemIndex = LastItemIndex
					#else
						If cboIntellisense.ItemIndex < cboIntellisense.Items.Count - 1 Then LastItemIndex = Min(cboIntellisense.ItemIndex + 6, cboIntellisense.Items.Count - 1): cboIntellisense.ItemIndex = LastItemIndex
					#endif
				ElseIf bCtrl Then
					Dim bFind As Boolean
					For i As Integer = FSelEndLine + 1 To GetLineIndex(Content.Lines.Count - 1)
						With *Cast(EditControlLine Ptr, Content.Lines.Item(i))
							If .ConstructionIndex > C_Enum AndAlso .ConstructionPart = 0 Then
								FSelEndLine = i
								bFind = True
								Exit For
							End If
						End With
					Next
					If Not bFind Then
						FSelEndLine = GetLineIndex(Content.Lines.Count - 1)
					End If
					If Not bShifted Then
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
					End If
					This.TopLine = FSelEndLine
					ScrollToCaret
				ElseIf FSelEndLine > GetLineIndex(Content.Lines.Count - 1, -VisibleLinesCount) Then
					FSelEndLine = GetLineIndex(Content.Lines.Count - 1)
					FSelEndChar = LineLength(FSelEndLine)
				Else
					FSelEndLine = GetLineIndex(FSelEndLine, +VisibleLinesCount)
					FSelEndChar = GetCharIndexFromOld
					Var LengthOf = LineLength(FSelEndLine)
					If FSelEndChar > LengthOf Then FSelEndChar = LengthOf
				End If
				If Not bShifted Then
					FSelStartLine = FSelEndLine
					FSelStartChar = FSelEndChar
				End If
				ScrollToCaret
				#ifdef __USE_GTK__
				Case GDK_KEY_Insert
				#else
				Case VK_INSERT
				#endif
				If bCtrl Then
					CopyToClipboard
				ElseIf bShifted Then
					PasteFromClipboard
				End If
				#ifdef __USE_GTK__
				Case GDK_KEY_F9
				#else
				Case VK_F9
				#endif
				Breakpoint
				#ifdef __USE_GTK__
				Case GDK_KEY_F6
				#else
				Case VK_F6
				#endif
				Bookmark
				#ifdef __USE_GTK__
				Case GDK_KEY_Tab
					If Carets.Count > 0 Then
						If DropDownShowed Then CloseDropDown()
						If bShifted Then
							Outdent
						Else
							Indent
						End If
					Else
						If DropDownShowed Then
							CloseDropDown()
							#ifdef __USE_GTK__
								If LastItemIndex <> -1 AndAlso lvIntellisense.OnItemActivate Then lvIntellisense.OnItemActivate(*lvIntellisense.Designer, lvIntellisense, LastItemIndex)
							#else
								If LastItemIndex <> -1 AndAlso cboIntellisense.OnSelected Then cboIntellisense.OnSelected(cboIntellisense, LastItemIndex)
							#endif
						End If
						'If TabAsSpaces Then
						'                                Var d = 4 - (FSelEndChar Mod 4)
						'                                for i As Integer = 0 to d - 1
						'                                    SendMessage(FHandle, WM_CHAR, 32, 0)
						'                                Next i
						'                                Return
						'Else
						bAddText = True
						If FSelStartLine <> FSelEndLine Then
							Indent
						Else
							#ifdef __USE_GTK__
								#ifdef __USE_GTK4__
									ChangeText !"\t" 'gtk4compat_event_string(e)
								#else
									ChangeText !"\t" '*e->Key.string
								#endif
							#else
								ChangeText WChr(msg.wParam)
							#endif
						End If
					End If
					'End If
					msg.Result = True
				Case GDK_KEY_ISO_Left_Tab ', 65056
					Outdent
					msg.Result = True
				#endif
				#ifdef __USE_GTK__
				Case Else
					#ifdef __USE_GTK4__
						Select Case (Asc(gtk4compat_event_string(e)))
					#else
						Select Case (Asc(*e->key.string))
					#endif
				#else
				End Select
			Case WM_CHAR
				Select Case (msg.wParam)
				#endif
			Case 8:  ' backspace
				If FSelStartLine = 0 And FSelEndLine = 0 And FSelStartChar = 0 And FSelEndChar = 0 Then
					Return
				ElseIf FSelStartLine <> FSelEndLine Or FSelStartChar <> FSelEndChar Then
					DeleteSelectedText "Belgilangan matn o`chirildi"
				ElseIf bCtrl Then
					WordLeft
					ChangeText "", 0, "Ortdagi so`z o`chirildi"
				Else
					WLet(FLine, Lines(FSelEndLine))
					Var n = Len(*FLine) - Len(LTrim(*FLine))
					If n > 0 AndAlso n = FSelEndChar AndAlso Mid(*FLine, FSelEndChar + 1, 1) <> " " Then
						Var d = Min(n, TabWidth - (n Mod TabWidth))
						bAddText = True
						ChangeText "", -d
					Else
						If FSelEndChar = 0 And FSelStartChar = 0 And FSelStartLine = FSelEndLine Then
							If CInt(FSelEndLine > 0) AndAlso CInt(Not Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine - 1])->Visible) Then
								ShowLine FSelEndLine - 1
							End If
						End If
						bAddText = True
						ChangeText "", -1
					End If
				End If
			Case 10:  ' перевод строки
			Case 27:  ' esc
				#ifndef __USE_GTK__
					MessageBeep(-1)
				#endif
				msg.Result = 0
			Case 9:  ' tab
				If Carets.Count > 0 Then
					If DropDownShowed Then CloseDropDown()
					If bShifted Then
						Outdent
					Else
						Indent
					End If
				Else
					If DropDownShowed Then
						CloseDropDown()
						#ifdef __USE_GTK__
							If LastItemIndex <> -1 AndAlso lvIntellisense.OnItemActivate Then lvIntellisense.OnItemActivate(*lvIntellisense.Designer, lvIntellisense, LastItemIndex)
						#else
							If LastItemIndex <> -1 AndAlso cboIntellisense.OnSelected Then cboIntellisense.OnSelected(*cboIntellisense.Designer, cboIntellisense, LastItemIndex)
						#endif
					End If
					'If TabAsSpaces Then
					'                                Var d = 4 - (FSelEndChar Mod 4)
					'                                for i As Integer = 0 to d - 1
					'                                    SendMessage(FHandle, WM_CHAR, 32, 0)
					'                                Next i
					'                                Return
					'Else
					bAddText = True
					If FSelStartLine <> FSelEndLine Then
						Indent
					Else
						#ifdef __USE_GTK__
							#ifdef __USE_GTK4__
								ChangeText gtk4compat_event_string(e)
							#else
								ChangeText *e->key.string
							#endif
						#else
							ChangeText WChr(msg.wParam)
						#endif
					End If
				End If
				'End If
				msg.Result = True
			Case 13:  ' возврат каретки
				If ToolTipShowed Then CloseToolTip
				If DropDownShowed Then
					CloseDropDown()
					#ifdef __USE_GTK__
						If LastItemIndex <> -1 AndAlso lvIntellisense.OnItemActivate Then lvIntellisense.OnItemActivate(*lvIntellisense.Designer, lvIntellisense, LastItemIndex)
					#else
						If LastItemIndex <> -1 AndAlso cboIntellisense.OnSelected Then cboIntellisense.OnSelected(*cboIntellisense.Designer, cboIntellisense, LastItemIndex)
					#endif
					Exit Sub
				End If
				If CInt(FSelEndLine = FSelStartLine) AndAlso CInt(FSelEndChar = FSelStartChar) AndAlso CInt(FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Text)) Then
					Var iEndLine = GetLineIndex(FSelEndLine, 1)
					If iEndLine = FSelEndLine Then FSelEndLine = Content.Lines.Count - 1 Else FSelEndLine = iEndLine - 1
					FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Text)
					FSelStartLine = FSelEndLine
					FSelStartChar = FSelEndChar
				End If
				WLet(FLine, Mid(*Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Text, 1, FSelEndChar))
				If FSelEndLine > 0 AndAlso EndsWith(RTrim(*Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine - 1])->Text), " _") Then
					WLetEx(FLine, *Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine - 1])->Text & *FLine)
				End If
				WLet(FLineLeft, "")
				WLet(FLineRight, "")
				WLet(FLineTemp, "")
				Var c = IIf(FSelEndLine <= 0, 0, Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine - 1])->CommentIndex)
				Dim j As Integer = 0
				Dim i As Integer = Content.GetConstruction(RTrim(*FLine, Any !"\t "), j, c, Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->InAsm)
				Var d = Len(*FLine) - Len(LTrim(*FLine, Any !"\t "))
				WLet(FLineSpace, Mid(*FLine,1, d))
				Var k = 0
				Var p = 0
				Var z = 0
				If CInt(AutoIndentation) AndAlso ((InStr(*FLine, ":") = 0) OrElse (i = C_Class)) AndAlso CInt(i > -1) Then
					If j > 0 Then
						Dim y As Integer = Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->ConstructionPartCount
						For o As Integer = FSelEndLine - 1 To 0 Step -1
							With *Cast(EditControlLine Ptr, Content.Lines.Items[o])
								If .ConstructionIndex = i OrElse (j = 1 AndAlso i = C_Class AndAlso .ConstructionIndex = C_Type) Then
									If .ConstructionPart = 2 Then
										y = y + 1 + .ConstructionPartCount
									ElseIf .ConstructionPart = 0 Then
										If y = 0 Then
											Var ltt0 = Len(GetTabbedText(* (.Text)))
											Var ltt1 = Len(GetTabbedText(*FLine))
											If ltt0 <> ltt1 Then
												d = Len(* (.Text)) - Len(LTrim(* (.Text), Any !"\t "))
												FSelEndChar = FSelEndChar - (Len(*FLineSpace) - d)
												FSelStartChar = FSelEndChar
												WLet(FLineSpace, Mid(* (.Text), 1, d))
												WLetEx(Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Text, *FLineSpace & LTrim(*Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Text, Any !"\t "))
											End If
											Exit For
										Else
											y = y - 1
										End If
									End If
								End If
							End With
						Next
					End If
					If CInt(j < 2) Then
						If TabAsSpaces AndAlso ChoosedTabStyle = 0 Then
							k = TabWidth
						Else
							k = 1
						End If
						If j = 0 Then
							If FSelEndLine < Content.Lines.Count - 1 Then WLetEx(FLineTemp, GetTabbedText(*Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine + 1])->Text))
							Dim n As Integer
							Dim m As Integer = Content.GetConstruction(*FLineTemp, n, IIf(FSelEndLine <= 0, 0, Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine - 1])->CommentIndex), Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->InAsm)
							Var e = Len(*FLineTemp) - Len(LTrim(*FLineTemp, Any !"\t "))
							WLetEx(FLineTemp, GetTabbedText(*FLine))
							Var r = Len(*FLineTemp) - Len(LTrim(*FLineTemp, Any !"\t "))
							If e > r OrElse (e = r And m = i And n > 0) Then
							Else
								WLet(FLineTemp,  Mid(*Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Text, FSelEndChar + 1))
								WLet(FLineRight, LTrim(*FLineTemp, Any !"\t ") & Chr(13) & *FLineSpace & GetKeyWordCase(Constructions(i).EndName))
								p = Len(*FLineTemp)
							End If
						End If
						If i = 0 And (j = 0 Or j = 1) Then
							WLet(FLineTemp,  Trim(LCase(TextWithoutQuotesAndComments(*FLine, c, True, True, True)), Any !"\t "))
							If (StartsWith(*FLineTemp, "if ") Or StartsWith(*FLineTemp, "elseif ")) And (Not EndsWith(*FLineTemp, "then")) And (Not EndsWith(*FLineTemp, "_")) Then
								p = Len(RTrim(*FLine, Any !"\t ")) - Len(*FLine)
								WLet(FLineLeft, GetKeyWordCase(" Then"))
							End If
						End If
					End If
				End If
				If CInt(TabAsSpaces AndAlso ChoosedTabStyle = 0) OrElse CInt(k = 0) Then
					WAdd(FLineSpace, WSpace(k))
				Else
					WAdd(FLineSpace, !"\t")
				End If
				ModifiedLine = True
				ChangeText *FLineLeft & WChr(13) & *FLineSpace & *FLineRight, p, "Enter bosildi", Min(FSelStartLine, FSelEndLine) + 1, d + k
				'Var n = Min(FSelStart, FSelEnd)
				'Var x = Max(FSelStart, FSelEnd)
				'Var l = LineFromCharIndex(n)
				'Var c = CharIndexFromLine(l)
				'Var l1 = LineFromCharIndex(x)
				'If l1 + 1 < Content.Lines.Count Then
				'    WLet FLineRight, *Cast(EditControlLine Ptr, Content.Lines.Item(l1 + 1))->Text
				'Else
				'    WLet FLineRight, ""
				'End If
				'WLet FLine, Mid(*FText, c + 1, n - c + 1)
				'Var d = GetLeftSpace(*FLine)
				'Var k = 0
				'WLet FLineLeft, ""
				'For i As Integer = 0 To Ubound(Constructions)
				'    If Constructions(i).Name0 <> "" AndAlso Instr(" " & LCase(*FLine), " " & LCase(Constructions(i).Name0) & " ") AndAlso _
				'    (Constructions(i).Exception = "" OrElse Instr(LCase(*FLine), LCase(Constructions(i).Exception)) = 0) Then
				'        Var e = GetLeftSpace(*FLineRight)
				'        If e > d OrElse (e = d AndAlso ((Constructions(i).Name1 <> "" AndAlso Instr(" " & LCase(*FLineRight) & " ", " " & LCase(Constructions(i).Name1) & " ")) OrElse _
				'           (Constructions(i).Name2 <> "" AndAlso Instr(" " & LCase(*FLineRight) & " ", " " & LCase(Constructions(i).Name2) & " ")) OrElse _
				'           (Constructions(i).EndName <> "" AndAlso Instr(" " & LCase(*FLineRight) & " ", " " & LCase(Constructions(i).EndName) & " "))) AndAlso _
				'           (Constructions(i).Exception = "" OrElse Instr(LCase(*FLineRight), LCase(Constructions(i).Exception)) = 0)) Then
				'
				'        Else
				'            WLet FLineLeft, Chr(13) & Space(d) & Constructions(i).EndName
				'        End If
				'        k = 4
				'        Exit For
				'    ElseIf ((Constructions(i).Name1 <> "" AndAlso Instr(" " & LCase(*FLine) & " ", " " & LCase(Constructions(i).Name1) & " ")) OrElse _
				'           (Constructions(i).Name2 <> "" AndAlso Instr(" " & LCase(*FLine) & " ", " " & LCase(Constructions(i).Name2) & " "))) AndAlso _
				'           (Constructions(i).Exception = "" OrElse Instr(LCase(*FLine), LCase(Constructions(i).Exception)) = 0) Then
				'        k = 4
				'        Exit For
				'    End If
				'Next i
				'ChangeText Left(*FText, n) & Chr(13) & Space(d) & Space(k) & *FLineLeft & Mid(*FText, x + 1), "Enter bosildi", n + 1 + d + k
				'ChangeText Chr(13), 0, "Enter bosildi", FSelStartLine + 1, 0
				'End If
			Case Else:    ' отображаемые символы
				#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						If CInt(Not bCtrl) AndAlso CInt(WChr(gdk_keyval_to_unicode(gtk4compat_event_keyval(e))) <> "") Then
					#else
						If CInt(Not bCtrl) AndAlso CInt(WChr(gdk_keyval_to_unicode(e->key.keyval)) <> "") Then
					#endif
				#else
					If GetKeyState(VK_CONTROL) >= 0 OrElse GetKeyState(VK_RMENU) < 0 Then
				#endif
					'#ifdef __USE_GTK__
					'	If *e->key.string = " " Then
					'#else
					'	If msg.wParam = Asc(" ") Then
					'#endif
					'	If DropDownShowed Then
					'		CloseDropDown()
					'		#ifdef __USE_GTK__
					'			If LastItemIndex <> -1 AndAlso lvIntellisense.OnItemActivate Then lvIntellisense.OnItemActivate(lvIntellisense, LastItemIndex)
					'		#else
					'			If LastItemIndex <> -1 AndAlso cboIntellisense.OnSelected Then cboIntellisense.OnSelected(cboIntellisense, LastItemIndex)
					'		#endif
					'	End If
					'End If
					bAddText = True
					#ifdef __USE_GTK__
						#ifdef __USE_GTK4__
							ChangeText WChr(gdk_keyval_to_unicode(gtk4compat_event_keyval(e)))
						#else
							ChangeText WChr(gdk_keyval_to_unicode(e->key.keyval))
						#endif
					#else
						ChangeText WChr(msg.wParam)
					#endif
					#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						ElseIf Asc(gtk4compat_event_string(e)) = 26 Then
					#else
						ElseIf Asc(*e->key.string) = 26 Then
					#endif
					#else
					ElseIf msg.wParam = 26 Then
					#endif
					Undo
					#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						ElseIf Asc(gtk4compat_event_string(e)) = 25 Then
					#else
						ElseIf Asc(*e->key.string) = 25 Then
					#endif
					#else
					ElseIf msg.wParam = 25 Then
					#endif
					Redo
					#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						ElseIf Asc(gtk4compat_event_string(e)) = 24 Then
					#else
						ElseIf Asc(*e->key.string) = 24 Then
					#endif
					#else
					ElseIf msg.wParam = 24 Then
					#endif
					CutToClipboard
					#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						ElseIf Asc(gtk4compat_event_string(e)) = 3 Then
					#else
						ElseIf Asc(*e->key.string) = 3 Then
					#endif
					#else
					ElseIf msg.wParam = 3 Then
					#endif
					CopyToClipboard
					#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						ElseIf Asc(gtk4compat_event_string(e)) = 22 Then
					#else
						ElseIf Asc(*e->key.string) = 22 Then
					#endif
					#else
					ElseIf msg.wParam = 22 Then
					#endif
					PasteFromClipboard
					#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						ElseIf Asc(gtk4compat_event_string(e)) = 127 Then
					#else
						ElseIf Asc(*e->key.string) = 127 Then
					#endif
					#else
					ElseIf msg.wParam = 127 Then
					#endif
					WordLeft
					ChangeText "", 0, "Ortdagi so`z o`chirildi"
				End If
			End Select
			#ifdef __USE_GTK__
			End Select
		Case GDK_KEY_RELEASE
			#ifdef __USE_GTK4__
				bCtrl = gdk_event_get_modifier_state(msg.Event) And GDK_CONTROL_MASK
			#else
				bCtrl = msg.Event->key.state And GDK_CONTROL_MASK
			#endif
			#ifdef __USE_GTK4__
				bShifted = gdk_event_get_modifier_state(msg.Event) And GDK_SHIFT_MASK
			#else
				bShifted = msg.Event->key.state And GDK_SHIFT_MASK
			#endif
			Dim As Integer OldDeadKey = dead_key
			#ifdef __USE_GTK4__
				If (GDK_KEY_dead_grave <= gtk4compat_event_keyval(msg.Event)) AndAlso (gtk4compat_event_keyval(msg.Event) <= GDK_KEY_dead_greek) Then
			#else
				If (GDK_KEY_dead_grave <= msg.Event->key.keyval) AndAlso (msg.Event->key.keyval <= GDK_KEY_dead_greek) Then
			#endif
				#ifdef __USE_GTK4__
					dead_key = gtk4compat_event_keyval(msg.Event)
				#else
					dead_key = msg.Event->key.keyval
				#endif
			Else
				dead_key = 0
			End If
			If OldDeadKey <> 0 OrElse dead_key <> 0 Then
				#ifdef __USE_GTK4__
					If gtk_im_context_filter_keypress(im_context, e) Then
				#else
					If gtk_im_context_filter_keypress(im_context, @e->key) Then
				#endif
					Return
				End If
			End If
			#else
			Case WM_KEYUP
			#endif
			bInMiddleScroll = False
			#ifdef __USE_GTK__
			Case GDK_2BUTTON_PRESS ', GDK_DOUBLE_BUTTON_PRESS
			#else
			Case WM_LBUTTONDBLCLK
			#endif
			bInMiddleScroll = False
			#ifdef __USE_GTK__
				#ifdef __USE_GTK4__
					Var X = UnScaleX(gtk4compat_event_x(e)), y = UnScaleY(gtk4compat_event_y(e))
				#else
					Var X = UnScaleX(e->button.x), y = UnScaleY(e->button.y)
				#endif
			#else
				Var X = UnScaleX(msg.lParamLo), y = UnScaleY(msg.lParamHi)
			#endif
			FSelEndLine = LineIndexFromPoint(X, y)
			If bDividedX AndAlso X >= iDividedX AndAlso X <= iDividedX + 7 Then
				SplittedVertically = False
			ElseIf bDividedY AndAlso y >= iDividedY AndAlso y <= iDividedY + 7 Then
				SplittedHorizontally = False
			ElseIf (Not bDividedX) AndAlso y >= dwClientY - 17 AndAlso X <= 7 Then
				SplittedVertically = True
			ElseIf (Not bDividedY) AndAlso X >= dwClientX - 17 AndAlso y <= 7 Then
				SplittedHorizontally = True
			ElseIf InCollapseRect(FSelEndLine, X, y) Then
			ElseIf RegionLineFromPoint(FSelEndLine, X, y) <> -1 Then
				'A double click on "'#Region" or "'#End Region" collapses and expands the region
				FSelEndLine = RegionLineFromPoint(FSelEndLine, X, y)
				FSelStartLine = FSelEndLine
				FSelStartChar = 0
				FSelEndChar = 0
				ChangeCollapseState FSelEndLine, Not Cast(EditControlLine Ptr, Content.Lines.Items[FSelEndLine])->Collapsed
				ScrollToCaret
				OldnCaretPosX = nCaretPosX
				OldCharIndex = GetOldCharIndex
			Else
				FSelEndChar = CharIndexFromPoint(X, y)
				FECLine = Content.Lines.Items[FSelEndLine]
				If CInt(Not bShifted) AndAlso CInt(FSelEndLine <> FSelStartLine OrElse FSelEndChar <> FSelStartChar) Then
					FSelStartLine = FSelEndLine
					FSelStartChar = FSelEndChar
				Else
					If Not bShifted Then
						WordLeft
						FSelStartLine = FSelEndLine
						FSelStartChar = FSelEndChar
						'FSelEndChar = FSelEndChar + 1
						WordRight
					End If
				End If
				ScrollToCaret
			End If
			#ifdef __USE_GTK__
			Case GDK_BUTTON_PRESS
				gtk_widget_grab_focus(widget)
				#ifdef __USE_GTK4__
					If gtk4compat_event_button(e) - 1 <> 0 Then Exit Select
				#else
					If e->button.button - 1 <> 0 Then Exit Select
				#endif
			#else
			Case WM_LBUTTONDOWN
			#endif
			bInMiddleScroll = False
			#ifdef __USE_GTK__
				#ifdef __USE_GTK4__
					Var X = UnScaleX(gtk4compat_event_x(e)), Y = UnScaleY(gtk4compat_event_y(e))
				#else
					Var X = UnScaleX(e->button.x), Y = UnScaleY(e->button.y)
				#endif
			#else
				Var X = UnScaleX(msg.lParamLo), Y = UnScaleY(msg.lParamHi)
			#endif
			#ifdef __USE_WIN32_COMPAT__
				'The pressed button like Control.ProcessMessage of Windows: the moves divide the window too (WM_MOUSEMOVE)
				DownButton = 0
			#endif
			If (X > dwClientX - 17 AndAlso Y < 7) OrElse (bDividedY AndAlso Y >= iDividedY AndAlso Y <= iDividedY + 7) Then
				bInDivideY = True
				#ifndef __USE_GTK__
					SetCapture FHandle
				#endif
			ElseIf (Y > dwClientY - 17 AndAlso X < 7) OrElse (bDividedX AndAlso X >= iDividedX AndAlso X <= iDividedX + 7) Then
				bInDivideX = True
				#ifndef __USE_GTK__
					SetCapture FHandle
				#endif
			Else
				If bDividedX Then
					ActiveCodePane = IIf(X <= iDividedX, 0, 1)
				ElseIf bDividedY Then
					ActiveCodePane = IIf(Y <= iDividedY, 0, 1)
				Else
					ActiveCodePane = 1
				End If
				DownButton = 0
				'A click on the "'...'" of a collapsed line expands it
				LineIndex = LineIndexFromPoint(X, Y)
				If InCollapsedMark(LineIndex, X, Y) Then
					ChangeCollapseState LineIndex, False
					FSelStartLine = LineIndex
					FSelEndLine = LineIndex
					FSelStartChar = LineLength(LineIndex)
					FSelEndChar = FSelStartChar
					If Not Focused Then This.SetFocus
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex = GetOldCharIndex
					Exit Select
				End If
				#ifdef __USE_GTK__
					If Not bShifted AndAlso HasRealSelection() Then
						If PointIsInsideSelection(X, Y) Then
							FDragPending = True
							#ifdef __USE_GTK4__
								FDragStartX = gtk4compat_event_x(e)
							#else
								FDragStartX = e->button.x
							#endif
							#ifdef __USE_GTK4__
								FDragStartY = gtk4compat_event_y(e)
							#else
								FDragStartY = e->button.y
							#endif
							Exit Select
						End If
					End If
				#else
					If Not bShifted AndAlso HasRealSelection() Then
						If PointIsInsideSelection(X, Y) Then
							FDragPending = True
							Dim As Point pt
							pt.X = msg.lParamLo : pt.Y = msg.lParamHi
							.ClientToScreen(FHandle, @pt)
							If DragDetect(FHandle, pt) Then
								EC_BeginTextDrag()
								EC_ClearDropIndicator
								ReleaseCapture
								FDragPending = False
								Exit Sub
							End If
						End If
					End If
				#endif
				FSelEndLine = LineIndexFromPoint(X, Y)
				If InCollapseRect(FSelEndLine, X, Y) Then
					FSelStartLine = FSelEndLine
					FSelEndLine = FSelEndLine
					FSelStartChar = 0
					FSelEndChar = 0
					FECLine = Content.Lines.Items[FSelEndLine]
					ChangeCollapseState FSelEndLine, Not FECLine->Collapsed
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex = GetOldCharIndex
				Else
					Dim As Integer OldSelEndChar = FSelEndChar
					FSelEndChar = CharIndexFromPoint(X, Y)
					If Not bShifted Then
						If FSelStartLine = FSelEndLine AndAlso FSelEndChar > FSelStartChar AndAlso FSelEndChar < OldSelEndChar Then
							FSelStartChar = 0
							FSelEndLine = FSelStartLine + 1
							FSelEndChar = 0
						Else
							FSelStartLine = FSelEndLine
							FSelStartChar = FSelEndChar
						End If
					End If
					If X < LeftMargin Then
						FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
					End If
					If Not Focused Then This.SetFocus
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex = GetOldCharIndex
					#ifndef __USE_GTK__
						SetCapture FHandle
					#endif
				End If
				#ifdef __USE_WINAPI__
					If FDragPending Then
						FDragPending = False
						DownButton = -1
						LineIndex = FSelStartLine
						ReleaseCapture
						Exit Sub
					End If
				#endif
			End If
			#ifdef __USE_GTK__
			Case GDK_BUTTON_RELEASE
			#else
			Case WM_LBUTTONUP
				ReleaseCapture
			#endif
			#ifdef __USE_GTK__
				#ifdef __USE_GTK4__
					Var X = UnScaleX(gtk4compat_event_x(e)), y = UnScaleY(gtk4compat_event_y(e))
				#else
					Var X = UnScaleX(e->button.x), y = UnScaleY(e->button.y)
				#endif
			#else
				Var X = UnScaleX(msg.lParamLo), y = UnScaleY(msg.lParamHi)
			#endif
			#ifdef __USE_GTK__
				If FDragPending Then
					FDragPending = False
					FSelEndLine   = LineIndexFromPoint(X, y)
					FSelEndChar   = CharIndexFromPoint(X, y)
					FSelStartLine = FSelEndLine
					FSelStartChar = FSelEndChar
					ScrollToCaret
					OldnCaretPosX = nCaretPosX
					OldCharIndex  = GetOldCharIndex
				End If
			#endif
			If bInDivideY Then
				bInDivideY = False
				iDividedY = iDivideY
				If iDivideY <= 7 OrElse iDivideY > (dwClientY - 17 - 7) Then
					SplittedHorizontally = False
				Else
					SplittedHorizontally = True
				End If
				PaintControl
			ElseIf bInDivideX Then
				bInDivideX = False
				iDividedX = iDivideX
				If iDivideX <= 7 OrElse iDivideX > (dwClientX - 17 - 7) Then
					SplittedVertically = False
				Else
					SplittedVertically = True
				End If
				PaintControl
			End If
			If DownButton <> -1 Then
				If bInIncludeFileRect Then
					FECLine = Content.Lines.Items[FSelEndLine]
					Var Pos1 = InStr(*FECLine->Text, """")
					If Pos1 > 0 Then
						Var Pos2 = InStr(Pos1 + 1, *FECLine->Text, """")
						If Pos2 > 0 Then
							If OnLinkClicked Then OnLinkClicked(*Designer, This, Mid(*FECLine->Text, Pos1 + 1, Pos2 - Pos1 - 1))
						End If
					End If
				ElseIf InStartOfLine(FSelEndLine, X, y) AndAlso FSelEndLine = FSelStartLine Then
					Breakpoint
				End If
			End If
			#ifdef __USE_GTK__
				FDragPending = False
			#endif
			DownButton = -1
			#ifdef __USE_GTK__
			Case GDK_BUTTON_PRESS
				'				gtk_widget_grab_focus(widget)
				'				If e->button.button - 1 <> 0 Then Exit Select
			#else
			Case WM_MBUTTONDOWN
				bInMiddleScroll = Not bInMiddleScroll
				bScrollStarted = True
				ScrEC = @This
				MButtonX = UnScaleX(msg.lParamLo)
				MButtonY = UnScaleY(msg.lParamHi)
				If bDividedY Then
					MiddleScrollIndexY = IIf(MButtonY < iDividedY, 0, 1)
				ElseIf bDividedX Then
					MiddleScrollIndexX = IIf(MButtonX < iDividedX, 0, 1)
				Else
					MiddleScrollIndexX = 1
					MiddleScrollIndexY = 1
				End If
				GetCursorPos @m_tP
				SetTimer Handle, 1, 25, @EC_TimerProc
			Case WM_RBUTTONDOWN, WM_CONTEXTMENU
				'The tooltip of the mouse hover is topmost: it covered the items of the context menu and took their clicks (#790)
				If MouseHoverToolTipShowed Then CloseMouseHoverToolTip
			#endif
			#ifdef __USE_GTK__
			Case GDK_MOTION_NOTIFY
			#else
			Case WM_MOUSEMOVE
			#endif
			#ifdef __USE_GTK__
				If FDragPending Then
					#ifdef __USE_GTK4__
						If gtk_drag_check_threshold(widget, CInt(FDragStartX), CInt(FDragStartY), CInt(gtk4compat_event_x(e)), CInt(gtk4compat_event_y(e))) Then
					#else
						If gtk_drag_check_threshold(widget, CInt(FDragStartX), CInt(FDragStartY), CInt(e->button.x), CInt(e->button.y)) Then
					#endif
						FDragPending = False
						DownButton = -1
			
						DragSourceECPtr = @This
						Dim As Integer origSL, origSC, origEL, origEC
						GetSelection origSL, origEL, origSC, origEC
						DragOrigStartLine = origSL : DragOrigStartChar = origSC
						DragOrigEndLine   = origEL : DragOrigEndChar   = origEC
			
						#ifdef __USE_GTK4__
							' Starts the drag of the selected text from the surface
							Dim As String SelUtf8 = ToUtf8(SelText)
							Dim As GValue TextValue
							g_value_init(@TextValue, G_TYPE_STRING)
							g_value_set_string(@TextValue, StrPtr(SelUtf8))
							Dim As GdkContentProvider Ptr content = gdk_content_provider_new_for_value(@TextValue)
							g_value_unset(@TextValue)
							Dim As gdouble sx, sy
							gdk_event_get_position(e, @sx, @sy)
							Dim As GdkDrag Ptr drag = gdk_drag_begin(gtk_native_get_surface(gtk_widget_get_native(widget)), gdk_event_get_device(e), content, GDK_ACTION_COPY Or GDK_ACTION_MOVE, 0, 0)
							g_object_unref(content)
							If drag Then
								g_signal_connect(drag, "dnd-finished", G_CALLBACK(@EditControl_OnGtk4DragFinished), @This)
								g_signal_connect(drag, "cancel", G_CALLBACK(@EditControl_OnGtk4DragFinished), @This)
								g_object_unref(drag)
							Else
								DragSourceECPtr = 0
							End If
						#else
							Dim As GtkTargetList Ptr tlist = gtk_target_list_new(@ECDragTargets(0), 1)
							#ifndef __USE_GTK2__
								gtk_drag_begin_with_coordinates(widget, tlist, GDK_ACTION_COPY Or GDK_ACTION_MOVE, 1, e, -1, -1)
							#else
								gtk_drag_begin(widget, tlist, GDK_ACTION_COPY Or GDK_ACTION_MOVE, 1, e)
							#endif
							gtk_target_list_unref(tlist)
						#endif
					End If
					Exit Select
				End If
				#ifdef __USE_GTK4__
					iCursorLine = LineIndexFromPoint(gtk4compat_event_x(e), gtk4compat_event_y(e), IIf((bDividedY AndAlso gtk4compat_event_y(e) <= iDividedY) OrElse (bDividedX AndAlso gtk4compat_event_x(e) <= iDividedX), 0, 1))
				#else
					iCursorLine = LineIndexFromPoint(e->button.x, e->button.y, IIf((bDividedY AndAlso e->button.y <= iDividedY) OrElse (bDividedX AndAlso e->button.x <= iDividedX), 0, 1))
				#endif
				#ifdef __USE_GTK4__
					If bDividedX AndAlso gtk4compat_event_x(e) >= iDividedX AndAlso gtk4compat_event_x(e) <= iDividedX + 7 Then
				#else
					If bDividedX AndAlso e->button.x >= iDividedX AndAlso e->button.x <= iDividedX + 7 Then
				#endif
					gdk_window_set_cursor(win, gdkCursorSIZEWE)
				#ifdef __USE_GTK4__
					ElseIf bDividedY AndAlso gtk4compat_event_y(e) >= iDividedY AndAlso gtk4compat_event_y(e) <= iDividedY + 7 Then
				#else
					ElseIf bDividedY AndAlso e->button.y >= iDividedY AndAlso e->button.y <= iDividedY + 7 Then
				#endif
					gdk_window_set_cursor(win, gdkCursorSIZENS)
				#ifdef __USE_GTK4__
					ElseIf bDividedX AndAlso gtk4compat_event_x(e) >= iDividedX - verticalScrollBarWidth AndAlso gtk4compat_event_x(e) <= iDividedX Then
				#else
					ElseIf bDividedX AndAlso e->button.x >= iDividedX - verticalScrollBarWidth AndAlso e->button.x <= iDividedX Then
				#endif
					gdk_window_set_cursor(win, gdkCursorARROW)
				#ifdef __USE_GTK4__
					ElseIf gtk4compat_event_x(e) > dwClientX - verticalScrollBarWidth OrElse gtk4compat_event_y(e) > dwClientY - horizontalScrollBarHeight Then
				#else
					ElseIf e->button.x > dwClientX - verticalScrollBarWidth OrElse e->button.y > dwClientY - horizontalScrollBarHeight Then
				#endif
					#ifdef __USE_GTK4__
						If gtk4compat_event_x(e) < 7 AndAlso Not bDividedX Then
					#else
						If e->button.x < 7 AndAlso Not bDividedX Then
					#endif
						gdk_window_set_cursor(win, gdkCursorSIZEWE)
					#ifdef __USE_GTK4__
						ElseIf gtk4compat_event_y(e) < 7 AndAlso Not bDividedY Then
					#else
						ElseIf e->button.y < 7 AndAlso Not bDividedY Then
					#endif
						gdk_window_set_cursor(win, gdkCursorSIZENS)
					Else
						gdk_window_set_cursor(win, gdkCursorARROW)
					End If
				#ifdef __USE_GTK4__
					ElseIf InCollapseRect(iCursorLine, gtk4compat_event_x(e), gtk4compat_event_y(e)) OrElse InCollapsedMark(iCursorLine, gtk4compat_event_x(e), gtk4compat_event_y(e)) Then
				#else
					ElseIf InCollapseRect(iCursorLine, e->button.x, e->button.y) OrElse InCollapsedMark(iCursorLine, e->button.x, e->button.y) Then
				#endif
					gdk_window_set_cursor(win, gdkCursorHand)
				#ifdef __USE_GTK4__
					ElseIf CBool(DownButton = -1) AndAlso (Not bShifted) AndAlso HasRealSelection() AndAlso PointIsInsideSelection(gtk4compat_event_x(e), gtk4compat_event_y(e)) Then
				#else
					ElseIf CBool(DownButton = -1) AndAlso (Not bShifted) AndAlso HasRealSelection() AndAlso PointIsInsideSelection(e->button.x, e->button.y) Then
				#endif
					gdk_window_set_cursor(win, gdkCursorARROW)
				Else
					#ifdef __USE_GTK4__
						bInIncludeFileRect = bCtrl AndAlso InIncludeFileRect(iCursorLine, gtk4compat_event_x(e), gtk4compat_event_y(e))
					#else
						bInIncludeFileRect = bCtrl AndAlso InIncludeFileRect(iCursorLine, e->button.x, e->button.y)
					#endif
					If bInIncludeFileRectOld <> bInIncludeFileRect OrElse iCursorLineOld <> iCursorLine Then PaintControl
					iCursorLineOld = iCursorLine
					bInIncludeFileRectOld = bInIncludeFileRect
					If bInIncludeFileRect Then
						gdk_window_set_cursor(win, gdkCursorHand)
					Else
						gdk_window_set_cursor(win, gdkCursorIBeam)
					End If
				End If
			#endif
			'			#ifdef __USE_GTK__
			'				bInIncludeFileRect = bCtrl AndAlso InIncludeFileRect(iCursorLine, e->button.x, e->button.y)
			'			#else
			'				bInIncludeFileRect = bCtrl AndAlso InIncludeFileRect(iCursorLine, msg.lParamLo, msg.lParamHi)
			'			#endif
			'			If bInIncludeFileRectOld <> bInIncludeFileRect Then PaintControl
			'			bInIncludeFileRectOld = bInIncludeFileRect
			If DownButton = 0 Then
				#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						lParamLo = IIf(gtk4compat_event_x(e) > 60000, gtk4compat_event_x(e) - 65535, gtk4compat_event_x(e))
					#else
						lParamLo = IIf(e->button.x > 60000, e->button.x - 65535, e->button.x)
					#endif
					#ifdef __USE_GTK4__
						lParamHi = IIf(gtk4compat_event_y(e) > 60000, gtk4compat_event_y(e) - 65535, gtk4compat_event_y(e))
					#else
						lParamHi = IIf(e->button.y > 60000, e->button.y - 65535, e->button.y)
					#endif
				#else
					lParamLo = IIf(msg.lParamLo > 60000, msg.lParamLo - 65535, msg.lParamLo)
					lParamHi = IIf(msg.lParamHi > 60000, msg.lParamHi - 65535, msg.lParamHi)
				#endif
				If bInDivideX Then
					iDivideX = UnScaleX(lParamLo)
					PaintControl
				ElseIf bInDivideY Then
					iDivideY = UnScaleY(lParamHi)
					PaintControl
				Else
					FSelEndLine = LineIndexFromPoint(UnScaleX(lParamLo), UnScaleY(lParamHi), ActiveCodePane)
					FSelEndChar = CharIndexFromPoint(UnScaleX(lParamLo), UnScaleY(lParamHi), ActiveCodePane)
					If lParamLo < LeftMargin Then
						If FSelEndLine < FSelStartLine Then
							FSelStartChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelStartLine))->Text)
						Else
							FSelEndChar = Len(*Cast(EditControlLine Ptr, Content.Lines.Item(FSelEndLine))->Text)
						End If
					End If
					ScrollToCaret
				End If
			End If
			#ifndef __USE_GTK__
			Case WM_CTLCOLORSCROLLBAR: Return
			Case WM_CTLCOLORMSGBOX To WM_CTLCOLORSTATIC: PaintControl ': Message.Result = -1
			Case WM_ERASEBKGND
				PaintControl
				ShowCaretPos False: msg.Result = -1
			#endif
			#ifdef __USE_GTK__
			Case GDK_EXPOSE
			#else
			Case WM_PAINT
				If Not bPainted Then
					bPainted = True
				End If
				If g_darkModeSupported AndAlso g_darkModeEnabled Then
					If Not FDarkMode Then
						SetDark True
						'						FDarkMode = True
						'						SetWindowTheme(FHandle, "DarkMode_Explorer", nullptr)
						'						This.Brush.Handle = hbrBkgnd
						'						SendMessageW(FHandle, WM_THEMECHANGED, 0, 0)
						'						_AllowDarkModeForWindow(FHandle, g_darkModeEnabled)
						Repaint
					End If
				Else
					If FDarkMode Then
						SetDark False
						'						FDarkMode = False
						'						SetWindowTheme(FHandle, NULL, NULL)
						'						If FBackColor = -1 Then
						'							This.Brush.Handle = 0
						'						Else
						'							This.Brush.Color = FBackColor
						'						End If
						'						SendMessageW(FHandle, WM_THEMECHANGED, 0, 0)
						'						_AllowDarkModeForWindow(FHandle, g_darkModeEnabled)
						Repaint
					End If
				End If
			#endif
			PaintControl
			ShowCaretPos False
			#ifdef __USE_WINAPI__
				' The whole editor is painted: the BeginPaint of the default WM_PAINT sent WM_ERASEBKGND,
				'which painted it once more (a step of a splitter painted the editor twice)
				ValidateRect FHandle, 0
			#endif
		Case Else
		End Select
		LineIndex = FSelStartLine
		Base.ProcessMessage(msg)
	End Sub
	
	Sub EditControl.HandleIsAllocated(ByRef Sender As Control)
		If Sender.Child Then
			With QEditControl(Sender.Child)
				#if defined(__USE_WINAPI__) OrElse defined(__USE_WIN32_COMPAT__)
					.sbScrollBarvTop = CreateWindowEx(0, "ScrollBar", "", WS_CHILD Or WS_CLIPSIBLINGS Or WS_CLIPCHILDREN Or SB_VERT, 0, 0, .ScaleX(17), .ScaleY(Sender.Height - 5), Sender.Handle, 0, Instance, 0)
					.sbScrollBarvBottom = CreateWindowEx(0, "ScrollBar", "", WS_CHILD Or WS_CLIPSIBLINGS Or WS_CLIPCHILDREN Or SB_VERT, .ScaleX(Sender.ClientWidth - 17), 5, .ScaleX(17), .ScaleY(Sender.Height - 5), Sender.Handle, 0, Instance, 0)
					.sbScrollBarhLeft = CreateWindowEx(0, "ScrollBar", "", WS_CHILD Or WS_CLIPSIBLINGS Or WS_CLIPCHILDREN Or SB_HORZ, 0, .ScaleY(Sender.ClientHeight - 17), .ScaleX(Sender.ClientWidth - 17), .ScaleY(17), Sender.Handle, 0, Instance, 0)
					.sbScrollBarhRight = CreateWindowEx(0, "ScrollBar", "", WS_CHILD Or WS_CLIPSIBLINGS Or WS_CLIPCHILDREN Or SB_HORZ, 0, .ScaleY(Sender.ClientHeight - 17), .ScaleX(Sender.ClientWidth - 17), .ScaleY(17), Sender.Handle, 0, Instance, 0)
					ShowWindow .sbScrollBarvTop, SW_HIDE
					ShowWindow .sbScrollBarvBottom, SW_SHOW
					ShowWindow .sbScrollBarhLeft, SW_HIDE
					ShowWindow .sbScrollBarhRight, SW_SHOW
					If g_darkModeEnabled Then
						SetWindowTheme(.sbScrollBarvTop, "DarkMode_Explorer", nullptr)
						SetWindowTheme(.sbScrollBarvBottom, "DarkMode_Explorer", nullptr)
						SetWindowTheme(.sbScrollBarhLeft, "DarkMode_Explorer", nullptr)
						SetWindowTheme(.sbScrollBarhRight, "DarkMode_Explorer", nullptr)
						'						.FDarkMode = True
						'						SetWindowTheme(.FHandle, "DarkMode_Explorer", nullptr)
						'						SendMessageW(.FHandle, WM_THEMECHANGED, 0, 0)
						'						AllowDarkModeForWindow(.FHandle, g_darkModeEnabled)
						'						UpdateWindow(.FHandle)
					End If
					If g_Direct2DEnabled Then
					End If
				#endif
				'Var s1Pos = 100, s1Min = 1, s1Max = 100
				'SetScrollRange(.FHandle, SB_CTL, s1Min, s1Max, TRUE)
				'SetScrollPos(.FHandle, SB_CTL, s1Pos, TRUE)
			End With
		End If
	End Sub
	
	#ifdef __USE_GTK__
		' Places the scroll bars when the size of the editor changed
		Sub EditControl.UpdateClientSize(AllocatedWidth As Integer, AllocatedHeight As Integer)
			Dim As EditControl Ptr ec = @This
			If AllocatedWidth <> ec->dwClientX Or AllocatedHeight <> ec->dwClientY Then
				Var dDividedX = ec->iDividedX / ec->dwClientX
				Var dDividedY = ec->iDividedY / ec->dwClientY
				
				ec->dwClientX = AllocatedWidth
				ec->dwClientY = AllocatedHeight
				
				Var iOffset = 0
				#ifdef __USE_GTK2__
					iOffset = 2
				#endif
				If Not ec->bDividedX Then
					gtk_layout_move(GTK_LAYOUT(ec->FHandle), ec->scrollbarhRight, 7, ec->dwClientY - ec->horizontalScrollBarHeight + iOffset)
					gtk_widget_set_size_request(ec->scrollbarhRight, ec->dwClientX - ec->verticalScrollBarWidth - 7, ec->horizontalScrollBarHeight)
				Else
					ec->iDividedX = ec->dwClientX * dDividedX
					ec->iDivideX = ec->iDividedX
					gtk_layout_move(GTK_LAYOUT(ec->FHandle), ec->scrollbarvTop, ec->iDividedX - ec->verticalScrollBarWidth + iOffset, 0)
					gtk_widget_set_size_request(ec->scrollbarvTop, ec->verticalScrollBarWidth, ec->dwClientY - ec->horizontalScrollBarHeight)
					gtk_layout_move(GTK_LAYOUT(ec->FHandle), ec->scrollbarhLeft, 0, ec->dwClientY - ec->horizontalScrollBarHeight + iOffset)
					gtk_widget_set_size_request(ec->scrollbarhLeft, ec->iDivideX - ec->verticalScrollBarWidth, ec->horizontalScrollBarHeight)
					gtk_layout_move(GTK_LAYOUT(ec->FHandle), ec->scrollbarhRight, ec->iDivideX + 7, ec->dwClientY - ec->horizontalScrollBarHeight + iOffset)
					gtk_widget_set_size_request(ec->scrollbarhRight, ec->dwClientX - ec->iDivideX - 7 - ec->verticalScrollBarWidth, ec->horizontalScrollBarHeight)
				End If
				If Not ec->bDividedY Then
					gtk_layout_move(GTK_LAYOUT(ec->FHandle), ec->scrollbarvBottom, ec->dwClientX - ec->verticalScrollBarWidth + iOffset, 7)
					gtk_widget_set_size_request(ec->scrollbarvBottom, ec->verticalScrollBarWidth, ec->dwClientY - ec->horizontalScrollBarHeight - 7)
				Else
					ec->iDividedY = ec->dwClientY * dDividedY
					ec->iDivideY = ec->iDividedY
					gtk_layout_move(GTK_LAYOUT(ec->FHandle), ec->scrollbarvTop, ec->dwClientX - ec->verticalScrollBarWidth + iOffset, 0)
					gtk_widget_set_size_request(ec->scrollbarvTop, ec->verticalScrollBarWidth, ec->iDivideY)
					gtk_layout_move(GTK_LAYOUT(ec->FHandle), ec->scrollbarvBottom, ec->dwClientX - ec->verticalScrollBarWidth + iOffset, ec->iDivideY + 7)
					gtk_widget_set_size_request(ec->scrollbarvBottom, ec->verticalScrollBarWidth, ec->dwClientY - ec->iDivideY - 7 - ec->horizontalScrollBarHeight)
				End If
				
				'Ctrl->RequestAlign AllocatedWidth, AllocatedHeight
				ec->SetScrollsInfo
			End If
		End Sub
		
		Function EditControl.EditControl_OnDraw(widget As GtkWidget Ptr, cr As cairo_t Ptr, data1 As gpointer) As Boolean
			Dim As EditControl Ptr ec = Cast(Any Ptr, data1)
			If ec->cr = 0 Then
				ec->cr = cr
				#ifdef __FB_WIN32__
					cairo_select_font_face(cr, "Courier", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
				#else
					cairo_select_font_face(cr, "Noto Mono", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD)
				#endif
				cairo_set_font_size(cr, 11)
				
				Dim As PangoRectangle extend
				pango_layout_set_text(ec->layout, ToUtf8("|"), 1)
				pango_cairo_update_layout(cr, ec->layout)
				#ifdef pango_version
					Dim As PangoLayoutLine Ptr pl = pango_layout_get_line_readonly(ec->layout, 0)
				#else
					Dim As PangoLayoutLine Ptr pl = pango_layout_get_line(ec->layout, 0)
				#endif
				pango_layout_line_get_pixel_extents(pl, NULL, @extend)
				ec->dwCharX = ec->UnScaleX(extend.width)
				ec->dwCharY = ec->UnScaleY(extend.height)
				
				'Dim extend As cairo_text_extents_t
				'cairo_text_extents (cr, "|", @extend)
				
				ec->CalculateLeftMargin
				
				ec->pdisplay = gtk_widget_get_display(widget)
				ec->gdkCursorIBeam = gdk_cursor_new_for_display(ec->pdisplay, GDK_XTERM)
				#ifndef __USE_GTK2__
					#ifdef __USE_GTK4__
						ec->gdkCursorHand = gdk_cursor_new_from_name("pointer", NULL)
					#else
						ec->gdkCursorHand = gdk_cursor_new_from_name(ec->pdisplay, "pointer")
					#endif
					#ifdef __USE_GTK4__
						ec->gdkCursorSIZENS = gdk_cursor_new_from_name(crSizeNS, NULL)
					#else
						ec->gdkCursorSIZENS = gdk_cursor_new_from_name(ec->pdisplay, crSizeNS)
					#endif
					#ifdef __USE_GTK4__
						ec->gdkCursorSIZEWE = gdk_cursor_new_from_name(crSizeWE, NULL)
					#else
						ec->gdkCursorSIZEWE = gdk_cursor_new_from_name(ec->pdisplay, crSizeWE)
					#endif
					#ifdef __USE_GTK4__
						ec->gdkCursorARROW = gdk_cursor_new_from_name(crArrow, NULL)
					#else
						ec->gdkCursorARROW = gdk_cursor_new_from_name(ec->pdisplay, crArrow)
					#endif
				#else
					' GTK2 looks names up in the X cursor theme, CSS names like "default"/"pointer"
					' are often missing there (NULL cursor), the core X cursors always exist
					ec->gdkCursorHand = gdk_cursor_new_for_display(ec->pdisplay, GDK_HAND2)
					ec->gdkCursorSIZENS = gdk_cursor_new_for_display(ec->pdisplay, GDK_SB_V_DOUBLE_ARROW)
					ec->gdkCursorSIZEWE = gdk_cursor_new_for_display(ec->pdisplay, GDK_SB_H_DOUBLE_ARROW)
					ec->gdkCursorARROW = gdk_cursor_new_for_display(ec->pdisplay, GDK_LEFT_PTR)
				#endif
				' The text is drawn on the bin window of the layout, the cursor belongs there
				ec->win = gtk_layout_get_bin_window(GTK_LAYOUT(widget))
				gdk_window_set_cursor(ec->win, ec->gdkCursorIBeam)
				
				ec->ShowCaretPos False
				ec->HScrollPosRight = 0
				If ec->VScrollPosBottom <> 0 Then
					ec->ShowCaretPos True
				End If
				'ec->VScrollPos = 0
				
				#ifdef __USE_GTK4__
					' The popovers get their parent in the constructor
				#else
					gtk_window_set_transient_for(GTK_WINDOW(ec->winIntellisense), GTK_WINDOW(pfrmMain->Handle))
					gtk_window_set_transient_for(GTK_WINDOW(ec->winTooltip), GTK_WINDOW(pfrmMain->Handle))
					gtk_window_set_transient_for(GTK_WINDOW(ec->winDropDownTooltip), GTK_WINDOW(pfrmMain->Handle))
					gtk_window_set_transient_for(GTK_WINDOW(ec->winMouseHoverTooltip), GTK_WINDOW(pfrmMain->Handle))
				#endif
				
			End If
			' The context belongs to this drawing only (GTK destroys it afterwards, GTK3 and GTK4 too): the first one
			' kept and used in the next drawings was freed and its memory was given to the context of another window
			' (the text of the editor was drawn on the Menu Editor, the editor stayed white)
			ec->cr = cr
			'If ec->bChanged Then
			'ec->bChanged = False
			#ifndef __USE_GTK2__
				Dim As Integer AllocatedWidth = gtk_widget_get_allocated_width(widget), AllocatedHeight = gtk_widget_get_allocated_height(widget)
			#else
				Dim As Integer AllocatedWidth = widget->allocation.width, AllocatedHeight = widget->allocation.height
			#endif
			#ifndef __USE_GTK4__
				ec->UpdateClientSize AllocatedWidth, AllocatedHeight
			#endif
			
			ec->PaintControlPriv

			' Outside of drawing cr is used for measuring the text (and as a sign of the first drawing):
			' a context of its own instead of the destroyed one
			Static As cairo_t Ptr crMeasure
			If crMeasure = 0 Then
				Dim As cairo_surface_t Ptr MeasureSurface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 1, 1)
				crMeasure = cairo_create(MeasureSurface)
				cairo_surface_destroy(MeasureSurface)
			End If
			ec->cr = crMeasure

			Return False
		End Function
		
		Function EditControl.EditControl_OnExposeEvent(widget As GtkWidget Ptr, Event As GdkEventExpose Ptr, data1 As gpointer) As Boolean
			Dim As EditControl Ptr ec = Cast(Any Ptr, data1)
			#ifdef __USE_GTK4__
				Dim As cairo_t Ptr cr = gdk_cairo_create(NULL)
			#else
				Dim As cairo_t Ptr cr = gdk_cairo_create(Event->window)
			#endif
			' Event->window can also be the outer window of the layout, keep the cursor on the bin window
			ec->win = gtk_layout_get_bin_window(GTK_LAYOUT(widget))
			ec->EditControl_OnDraw widget, cr, data1
			cairo_destroy(cr)
			Return False
		End Function
		
		Sub EditControl_SizeAllocate(widget As GtkWidget Ptr, allocation As GdkRectangle Ptr, user_data As Any Ptr)
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			#ifdef __USE_GTK4__
				' GTK4: moving the scroll bars while drawing left them without an allocation, the size callback
				' runs after the allocation (in idle)
				ec->UpdateClientSize allocation->width, allocation->height
				gtk_widget_queue_draw(widget)
			#endif
			
			'	ec->PaintControl
			'	'gtk_fixed_move(gtk_fixed(ec->fixedwidget), ec->scrollbarv, ec->dwClientX - ec->verticalScrollBarWidth, 0)
			'	'gtk_widget_set_size_request(ec->scrollbarv, ec->verticalScrollBarWidth, ec->dwClientY - ec->horizontalScrollBarHeight)
			'	'gtk_fixed_move(gtk_fixed(ec->fixedwidget), ec->scrollbarh, 0, ec->dwClientY - ec->horizontalScrollBarHeight)
			'	'gtk_widget_set_size_request(ec->scrollbarh, ec->dwClientX - ec->verticalScrollBarWidth, ec->horizontalScrollBarHeight)
			'	'gtk_widget_set_size_request(ec->wText, ec->dwClientX - ec->verticalScrollBarWidth, ec->dwClientY - ec->horizontalScrollBarHeight)
			'	'Ctrl->RequestAlign
			'	'?Ctrl->ClassName
		End Sub
		
		Sub EditControl_ScrollValueChanged(widget As GtkAdjustment Ptr, user_data As Any Ptr)
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			Select Case widget
			Case ec->adjustmenthLeft: ec->HScrollPosLeft = gtk_adjustment_get_value(ec->adjustmenthLeft)
			Case ec->adjustmentvTop: ec->VScrollPosTop = gtk_adjustment_get_value(ec->adjustmentvTop)
			Case ec->adjustmenthRight: ec->HScrollPosRight = gtk_adjustment_get_value(ec->adjustmenthRight)
			Case ec->adjustmentvBottom: ec->VScrollPosBottom = gtk_adjustment_get_value(ec->adjustmentvBottom)
			End Select
			#ifndef __USE_GTK2__
				ec->ShowCaretPos False
				ec->PaintControl
			#endif
		End Sub
		
		Sub EditControl_Commit(imcontext As GtkIMContext Ptr, sStr As ZString Ptr, ec As EditControl Ptr)
			#ifdef __FB_WIN32__
				Dim As WString Ptr Temp = FromUtf8(*sStr)
				ec->ChangeText *Temp
				WDeAllocate(Temp)
			#else
				ec->ChangeText *sStr
			#endif
		End Sub
		
		Function EditControl.EC_GtkDragScrollTimer(user_data As gpointer) As gboolean
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			If ec = 0 OrElse Not ec->FDropIndicatorActive Then
				ec->FDragScrollTimerId = 0
				Return False
			End If
			Dim As GtkAdjustment Ptr adjv, adjh
			If ec->FDropIndicatorPane = 0 Then adjv = ec->adjustmentvTop Else adjv = ec->adjustmentvBottom
			If ec->bDividedX AndAlso ec->FDropIndicatorPane = 0 Then adjh = ec->adjustmenthLeft Else adjh = ec->adjustmenthRight
			If ec->FDragScrollDY <> 0 Then
				gtk_adjustment_set_value(adjv, Max(gtk_adjustment_get_lower(adjv), Min(gtk_adjustment_get_upper(adjv), gtk_adjustment_get_value(adjv) + ec->FDragScrollDY)))
			End If
			If ec->FDragScrollDX <> 0 Then
				gtk_adjustment_set_value(adjh, Max(gtk_adjustment_get_lower(adjh), Min(gtk_adjustment_get_upper(adjh), gtk_adjustment_get_value(adjh) + ec->FDragScrollDX)))
			End If
			ec->PaintControl
			Return True
		End Function
		
		Function EditControl.EditControl_OnDragMotion(widget As GtkWidget Ptr, context As GdkDragContext Ptr, X As gint, Y As gint, time_ As guint, user_data As Any Ptr) As gboolean
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			ec->EC_UpdateDropIndicator(ec->UnScaleX(X), ec->UnScaleY(Y))
			If ec->FDragScrollTimerId = 0 AndAlso (ec->FDragScrollDX <> 0 OrElse ec->FDragScrollDY <> 0) Then
				ec->FDragScrollTimerId = g_timeout_add(60, Cast(GSourceFunc, @EC_GtkDragScrollTimer), ec)
			ElseIf ec->FDragScrollTimerId <> 0 AndAlso ec->FDragScrollDX = 0 AndAlso ec->FDragScrollDY = 0 Then
				g_source_remove_(ec->FDragScrollTimerId)
				ec->FDragScrollTimerId = 0
			End If
			Dim As GdkDragAction da = IIf(DragSourceECPtr = ec, GDK_ACTION_MOVE, GDK_ACTION_COPY)
			#ifdef __USE_GTK4__
			#elseif Not defined(__USE_GTK2__)
				GDK_DRAG_STATUS(context, da, time_)
			#else
				GDK_DRAG_STATUS_(context, da, time_)
			#endif
			Return True
		End Function
		
		Sub EditControl.EditControl_OnDragLeave_(widget As GtkWidget Ptr, CONTEXT As GdkDragContext Ptr, Time_ As guint, user_data As Any Ptr)
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			If ec->FDragScrollTimerId <> 0 Then
				g_source_remove_(ec->FDragScrollTimerId)
				ec->FDragScrollTimerId = 0
			End If
			ec->EC_ClearDropIndicator()
		End Sub
		
		Function EditControl_OnDragDrop_(widget As GtkWidget Ptr, context As GdkDragContext Ptr, X As gint, Y As gint, time_ As guint, user_data As Any Ptr) As gboolean
			#ifndef __USE_GTK4__
				Dim As GdkAtom target = gtk_drag_dest_find_target(widget, context, NULL)
				If target = GDK_NONE Then Return False
				gtk_drag_get_data(widget, context, target, time_)
				?45454
				Return True
			#else
				Return False
			#endif
		End Function
		
		Sub EditControl.EditControl_OnDragDataReceived(widget As GtkWidget Ptr, CONTEXT As GdkDragContext Ptr, X As gint, Y As gint, seldata As GtkSelectionData Ptr, Info As guint, Time_ As guint, user_data As Any Ptr)
			#ifndef __USE_GTK4__
				Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
				?5454545, *Cast(gchar Ptr, gtk_selection_data_get_data(seldata))
				ec->EC_HandleGtkDrop(CONTEXT, X, Y, seldata, Time_)
			#endif
		End Sub
		
		Sub EditControl.EditControl_OnDragDataGet(widget As GtkWidget Ptr, CONTEXT As GdkDragContext Ptr, seldata As GtkSelectionData Ptr, Info As guint, Time_ As guint, user_data As Any Ptr)
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			ec->EC_HandleGtkDragDataGet(seldata)
		End Sub
		
		Sub EditControl.EditControl_OnDragDataDelete(widget As GtkWidget Ptr, CONTEXT As GdkDragContext Ptr, user_data As Any Ptr)
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			ec->EC_HandleGtkDragDataDelete()
		End Sub
		
		Sub EditControl.EditControl_OnDragEnd(widget As GtkWidget Ptr, CONTEXT As GdkDragContext Ptr, user_data As Any Ptr)
			Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
			If ec->FDragScrollTimerId <> 0 Then
				g_source_remove_(ec->FDragScrollTimerId)
				ec->FDragScrollTimerId = 0
			End If
			ec->EC_ClearDropIndicator()
			DragSourceECPtr = 0
		End Sub

		#ifdef __USE_GTK4__
			' GtkDropTarget: text dropped into the editor
			Function EditControl.EditControl_OnGtk4Drop(target As GtkDropTarget Ptr, value As Const GValue Ptr, x As gdouble, y As gdouble, user_data As Any Ptr) As Boolean
				Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
				If ec->FDragScrollTimerId <> 0 Then
					g_source_remove_(ec->FDragScrollTimerId)
					ec->FDragScrollTimerId = 0
				End If
				If G_VALUE_HOLDS(value, G_TYPE_STRING) = 0 Then ec->EC_ClearDropIndicator(): Return False
				Dim As Const gchar Ptr pUtf8Text = g_value_get_string(value)
				If pUtf8Text = 0 Then ec->EC_ClearDropIndicator(): Return False
				' Inside the same editor the text is moved
				Dim As Boolean bResult = ec->EC_InsertDroppedText(Cast(gchar Ptr, pUtf8Text), x, y, DragSourceECPtr = ec)
				ec->EC_ClearDropIndicator()
				Return bResult
			End Function

			Function EditControl.EditControl_OnGtk4DropMotion(target As GtkDropTarget Ptr, x As gdouble, y As gdouble, user_data As Any Ptr) As GdkDragAction
				Dim As EditControl Ptr ec = Cast(Any Ptr, user_data)
				ec->EC_UpdateDropIndicator(ec->UnScaleX(x), ec->UnScaleY(y))
				If ec->FDragScrollTimerId = 0 AndAlso (ec->FDragScrollDX <> 0 OrElse ec->FDragScrollDY <> 0) Then
					ec->FDragScrollTimerId = g_timeout_add(60, Cast(GSourceFunc, @EC_GtkDragScrollTimer), ec)
				ElseIf ec->FDragScrollTimerId <> 0 AndAlso ec->FDragScrollDX = 0 AndAlso ec->FDragScrollDY = 0 Then
					g_source_remove_(ec->FDragScrollTimerId)
					ec->FDragScrollTimerId = 0
				End If
				Return IIf(DragSourceECPtr = ec, GDK_ACTION_MOVE, GDK_ACTION_COPY)
			End Function

			Sub EditControl.EditControl_OnGtk4DropLeave(target As GtkDropTarget Ptr, user_data As Any Ptr)
				EditControl_OnDragLeave_(NULL, NULL, 0, user_data)
			End Sub

			' GdkDrag "dnd-finished" and "cancel" of a drag from the editor
			Sub EditControl.EditControl_OnGtk4DragFinished(drag As GdkDrag Ptr, user_data As Any Ptr)
				EditControl_OnDragEnd(NULL, NULL, user_data)
				g_signal_handlers_disconnect_matched(drag, G_SIGNAL_MATCH_DATA, 0, 0, NULL, NULL, user_data)
			End Sub
		#endif
	#endif
	
	Constructor EditControl
		Child       = @This
		#ifdef __USE_GTK__
			widget = gtk_layout_new(NULL, NULL)
			layoutwidget = widget
			'tooltip = gtk_tooltip_new()
			#ifndef __USE_GTK2__
				scontext = gtk_widget_get_style_context (widget)
			#endif
			'gtk_layout_set_size(gtk_layout(widget), 1000, 1000)
			'g_object_set (gtk_widget_get_settings(widget), "gtk-keynav-use-caret", true, NULL)
			'gtk_scrolled_window_set_policy(gtk_scrolled_window(widget), GTK_POLICY_EXTERNAL, GTK_POLICY_EXTERNAL)
			This.RegisterClass "EditControl", @This
			'gtk_container_add(GTK_CONTAINER(widget), fixedwidget)
			'EditControlObject = @This
			'wText = mycustomwidget_new()
			'gtk_widget_set_parent(wText, widget)
			'gtk_fixed_put(gtk_fixed(fixedwidget), wText, 0, 0)
			'gtk_widget_set_size_request(wText, 100, 100)
			'gtk_scrolled_window_set_policy(gtk_scrolled_window(widget), GTK_POLICY_EXTERNAL, GTK_POLICY_EXTERNAL)
			'gtk_widget_show(wText)
			'gtk_widget_set_events(wText, GDK_EXPOSURE_MASK)
			gtk_widget_set_can_focus(widget, True)
			#ifdef __USE_GTK4__
				' can-focus only allows the focus inside the widget, the editor itself takes the keyboard focus
				gtk_widget_set_focusable(widget, True)
			#endif
			'gtk_widget_set_focus_on_click(widget, True)
			'gtk_widget_set_events(widget, _
			'            GDK_EXPOSURE_MASK Or _
			'              GDK_SCROLL_MASK Or _
			'             GDK_STRUCTURE_MASK Or _
			'              GDK_KEY_PRESS_MASK Or _
			'            GDK_KEY_RELEASE_MASK Or _
			'              GDK_FOCUS_CHANGE_MASK Or _
			'              GDK_LEAVE_NOTIFY_MASK Or _
			'              GDK_BUTTON_PRESS_MASK Or _
			'              GDK_BUTTON_RELEASE_MASK Or _
			'              GDK_POINTER_MOTION_MASK Or _
			'              GDK_POINTER_MOTION_HINT_MASK)
			gtk_widget_set_events(widget, _
			GDK_EXPOSURE_MASK Or _
			GDK_SCROLL_MASK Or _
			GDK_STRUCTURE_MASK Or _
			GDK_KEY_PRESS_MASK Or _
			GDK_KEY_RELEASE_MASK Or _
			GDK_FOCUS_CHANGE_MASK Or _
			GDK_LEAVE_NOTIFY_MASK Or _
			GDK_BUTTON_PRESS_MASK Or _
			GDK_BUTTON_RELEASE_MASK Or _
			GDK_POINTER_MOTION_MASK Or _
			GDK_POINTER_MOTION_HINT_MASK)
			#ifdef __USE_GTK4__
				gtk4compat_signal_connect(widget, "size-allocate", G_CALLBACK(@EditControl_SizeAllocate), @This)
			#else
				g_signal_connect(widget, "size-allocate", G_CALLBACK(@EditControl_SizeAllocate), @This)
			#endif
			'g_signal_connect(widget, "event", G_CALLBACK(@EventProc), @This)
			'g_signal_connect(widget, "event-after", G_CALLBACK(@EventAfterProc), @This)
			'g_signal_connect(wText, "draw", G_CALLBACK(@EditControl_OnDraw), @This)
			#ifndef __USE_GTK2__
				#ifdef __USE_GTK4__
					gtk4compat_signal_connect(widget, "draw", G_CALLBACK(@EditControl_OnDraw), @This)
				#else
					g_signal_connect(widget, "draw", G_CALLBACK(@EditControl_OnDraw), @This)
				#endif
			#else
				g_signal_connect(widget, "expose-event", G_CALLBACK(@EditControl_OnExposeEvent), @This)
			#endif
			#ifdef __USE_GTK4__
				Dim As GtkDropTarget Ptr TextDropTarget = gtk_drop_target_new(G_TYPE_STRING, GDK_ACTION_COPY Or GDK_ACTION_MOVE)
				g_signal_connect(TextDropTarget, "drop", G_CALLBACK(@EditControl_OnGtk4Drop), @This)
				g_signal_connect(TextDropTarget, "motion", G_CALLBACK(@EditControl_OnGtk4DropMotion), @This)
				g_signal_connect(TextDropTarget, "leave", G_CALLBACK(@EditControl_OnGtk4DropLeave), @This)
				gtk_widget_add_controller(widget, GTK_EVENT_CONTROLLER(TextDropTarget))
			#else
			'The name stays: GTK keeps the pointer (the address of the temporary result of Str was freed)
			Static As ZString * 12 UTF8Target = "UTF8_STRING"
			ECDragTargets(0).target = Cast(gchar Ptr, @UTF8Target)
			ECDragTargets(0).flags  = 0
			ECDragTargets(0).info   = 0

			gtk_drag_dest_set(widget, 0, @ECDragTargets(0), 1, GDK_ACTION_COPY Or GDK_ACTION_MOVE)
			#ifdef __USE_GTK4__
				gtk4compat_signal_connect(widget, "drag-motion",       G_CALLBACK(@EditControl_OnDragMotion),      @This)
			#else
				g_signal_connect(widget, "drag-motion",       G_CALLBACK(@EditControl_OnDragMotion),      @This)
			#endif
			#ifdef __USE_GTK4__
				gtk4compat_signal_connect(widget, "drag-leave",        G_CALLBACK(@EditControl_OnDragLeave_),      @This)
			#else
				g_signal_connect(widget, "drag-leave",        G_CALLBACK(@EditControl_OnDragLeave_),      @This)
			#endif
			#ifdef __USE_GTK4__
				gtk4compat_signal_connect(widget, "drag-drop",         G_CALLBACK(@EditControl_OnDragDrop_),       @This)
			#else
				g_signal_connect(widget, "drag-drop",         G_CALLBACK(@EditControl_OnDragDrop_),       @This)
			#endif
			#ifdef __USE_GTK4__
				gtk4compat_signal_connect(widget, "drag-data-received",G_CALLBACK(@EditControl_OnDragDataReceived),@This)
			#else
				g_signal_connect(widget, "drag-data-received",G_CALLBACK(@EditControl_OnDragDataReceived),@This)
			#endif
			#ifdef __USE_GTK4__
				gtk4compat_signal_connect(widget, "drag-data-get",     G_CALLBACK(@EditControl_OnDragDataGet),     @This)
			#else
				g_signal_connect(widget, "drag-data-get",     G_CALLBACK(@EditControl_OnDragDataGet),     @This)
			#endif
			g_signal_connect(widget, "drag-data-delete",  G_CALLBACK(@EditControl_OnDragDataDelete),  @This)
			g_signal_connect(widget, "drag-end",          G_CALLBACK(@EditControl_OnDragEnd),         @This)
			#endif

			PCONTEXT = gtk_widget_create_pango_context(widget)
			layout = pango_layout_new(PCONTEXT)
			Dim As PangoFontDescription Ptr desc
			#ifdef __FB_WIN32__
				desc = pango_font_description_from_string ("Courier 11")
			#else
				desc = pango_font_description_from_string ("Noto Mono 11")
			#endif
			pango_layout_set_font_description (layout, desc)
			pango_font_description_free (desc)
			
			g_object_get(G_OBJECT(gtk_settings_get_default()), "gtk-cursor-blink-time", @BlinkTime, NULL)
			'BlinkTime = BlinkTime / 1.75
			'gdk_threads_add_timeout(BlinkTime, @Blink_cb, @This)
			adjustmentvTop = GTK_ADJUSTMENT(gtk_adjustment_new(0.0, 0.0, 201.0, 1.0, 20.0, 20.0))
			#ifndef __USE_GTK2__
				scrollbarvTop = gtk_scrollbar_new(GTK_ORIENTATION_VERTICAL, GTK_ADJUSTMENT(adjustmentvTop))
			#else
				scrollbarvTop = gtk_vscrollbar_new(GTK_ADJUSTMENT(adjustmentvTop))
			#endif
			gtk_widget_set_can_focus(scrollbarvTop, False)
			g_signal_connect(adjustmentvTop, "value_changed", G_CALLBACK(@EditControl_ScrollValueChanged), @This)
			'gtk_widget_set_parent(scrollbarv, widget)
			If GTK_IS_WIDGET(scrollbarvTop) Then gtk_layout_put(GTK_LAYOUT(widget), scrollbarvTop, 0, 0)
			'gtk_widget_show(scrollbarvTop)
			gtk_widget_set_no_show_all(scrollbarvTop, True)
			#ifdef __USE_GTK4__
				' Widgets are visible by default, the scroll bar of the divided pane is shown when the editor is divided
				gtk_widget_set_visible(scrollbarvTop, False)
			#endif
			adjustmentvBottom = GTK_ADJUSTMENT(gtk_adjustment_new(0.0, 0.0, 201.0, 1.0, 20.0, 20.0))
			#ifndef __USE_GTK2__
				scrollbarvBottom = gtk_scrollbar_new(GTK_ORIENTATION_VERTICAL, GTK_ADJUSTMENT(adjustmentvBottom))
			#else
				scrollbarvBottom = gtk_vscrollbar_new(GTK_ADJUSTMENT(adjustmentvBottom))
			#endif
			gtk_widget_set_can_focus(scrollbarvBottom, False)
			g_signal_connect(adjustmentvBottom, "value_changed", G_CALLBACK(@EditControl_ScrollValueChanged), @This)
			'gtk_widget_set_parent(scrollbarv, widget)
			If GTK_IS_WIDGET(scrollbarvBottom) Then gtk_layout_put(GTK_LAYOUT(widget), scrollbarvBottom, 0, 0)
			gtk_widget_show(scrollbarvBottom)
			adjustmenthLeft = GTK_ADJUSTMENT(gtk_adjustment_new(0.0, 0.0, 101.0, 1.0, 20.0, 20.0))
			#ifndef __USE_GTK2__
				scrollbarhLeft = gtk_scrollbar_new(GTK_ORIENTATION_HORIZONTAL, GTK_ADJUSTMENT(adjustmenthLeft))
			#else
				scrollbarhLeft = gtk_hscrollbar_new(GTK_ADJUSTMENT(adjustmenthLeft))
			#endif
			gtk_widget_set_can_focus(scrollbarhLeft, False)
			g_signal_connect(adjustmenthLeft, "value_changed", G_CALLBACK(@EditControl_ScrollValueChanged), @This)
			'gtk_widget_set_parent(scrollbarh, widget)
			If GTK_IS_WIDGET(scrollbarhLeft) Then gtk_layout_put(GTK_LAYOUT(widget), scrollbarhLeft, 0, 0)
			'gtk_widget_show(scrollbarhLeft)
			gtk_widget_set_no_show_all(scrollbarhLeft, True)
			#ifdef __USE_GTK4__
				gtk_widget_set_visible(scrollbarhLeft, False)
			#endif
			adjustmenthRight = GTK_ADJUSTMENT(gtk_adjustment_new(0.0, 0.0, 101.0, 1.0, 20.0, 20.0))
			#ifndef __USE_GTK2__
				scrollbarhRight = gtk_scrollbar_new(GTK_ORIENTATION_HORIZONTAL, GTK_ADJUSTMENT(adjustmenthRight))
			#else
				scrollbarhRight = gtk_hscrollbar_new(GTK_ADJUSTMENT(adjustmenthRight))
			#endif
			gtk_widget_set_can_focus(scrollbarhRight, False)
			g_signal_connect(adjustmenthRight, "value_changed", G_CALLBACK(@EditControl_ScrollValueChanged), @This)
			'gtk_widget_set_parent(scrollbarh, widget)
			If GTK_IS_WIDGET(scrollbarhRight) Then gtk_layout_put(GTK_LAYOUT(widget), scrollbarhRight, 0, 0)
			gtk_widget_show(scrollbarhRight)
			Dim As GtkRequisition vminimum, hminimum, vrequisition, hrequisition
			#ifndef __USE_GTK2__
				gtk_widget_get_preferred_size(scrollbarvBottom, @vminimum, @vrequisition)
				gtk_widget_get_preferred_size(scrollbarhRight, @hminimum, @hrequisition)
			#else
				gtk_widget_size_request(scrollbarvBottom, @vrequisition)
				gtk_widget_size_request(scrollbarhRight, @hrequisition)
			#endif
			Var minVScrollBarHeight = hminimum.height
			Var minHScrollBarWidth = vminimum.width
			verticalScrollBarWidth = vrequisition.width
			horizontalScrollBarHeight = hrequisition.height
			'layoutwidget = widget
			'gtk_widget_grab_focus(wText)
			
			im_context = gtk_im_multicontext_new()
			g_signal_connect(G_OBJECT(im_context), "commit", G_CALLBACK(@EditControl_Commit), @This)
		#else
			OnHandleIsAllocated = @HandleIsAllocated
			BlinkTime = GetCaretBlinkTime
			#ifdef __USE_WIN32_COMPAT__
				'The mouse, the keyboard and the focus come as CM_* messages (Win32CompatDispatch)
				FMouseEvents = True
				FKeyEvents = True
			#endif
			'sbScrollBarvTop.Style = ScrollBarControlStyle.sbVertical
			'sbScrollBarv.Style = ScrollBarControlStyle.sbVertical
			'sbScrollBarh.Style = ScrollBarControlStyle.sbHorizontal
			'sbScrollBarvTop.Visible = False
			'This.Add @sbScrollbarvTop
			'This.Add @sbScrollbarv
			'This.Add @sbScrollbarh
		#endif
		dwCharY = 5
		'MultiLine = True
		'ChildProc   = @WndProc
		#ifdef __USE_WINAPI__
			ExStyle     = WS_EX_CLIENTEDGE
			Style       = WS_CHILD Or WS_TABSTOP Or ES_WANTRETURN Or CS_DBLCLKS 'Or WS_HSCROLL Or WS_VSCROLL
		#endif
		This.Width       = 121
		Height          = 121
		#ifndef __USE_GTK__
			This.Cursor = crIBeam
		#endif
		This.BackColor       = clWhite
		This.FHoverTime       = CodeEditorHoverTime
		WLet(FClassName, "EditControl")
		#ifdef __USE_WINAPI__
			This.RegisterClass "EditControl", ""
		#endif
		This.Designer = @This
		#ifdef __USE_WINAPI__
			This.AllowDrop = True
			This.OnDragDrop     = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef DataObject As DataObject, AllowedEffect As DragDropEffects, Effect As DragDropEffects, KeyState As ULong, X As Integer, Y As Integer), @EC_OnDragDrop)
			This.OnDragEnter    = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef DataObject As DataObject, AllowedEffect As DragDropEffects, Effect As DragDropEffects, KeyState As ULong, X As Integer, Y As Integer), @EC_OnDragEnterOver)
			This.OnDragOver     = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As Control, ByRef DataObject As DataObject, AllowedEffect As DragDropEffects, Effect As DragDropEffects, KeyState As ULong, X As Integer, Y As Integer), @EC_OnDragEnterOver)
			This.OnDragLeave    = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As Control), @EC_OnDragLeave)
		#endif
		This.Canvas.Ctrl = @This
		crRArrow.LoadFromResourceName("Select")
		crHand_.LoadFromResourceName("Hand")
		crScroll.LoadFromResourceName("Scroll")
		crScrollLeft.LoadFromResourceName("ScrollLeft")
		crScrollDown.LoadFromResourceName("ScrollDown")
		crScrollRight.LoadFromResourceName("ScrollRight")
		crScrollUp.LoadFromResourceName("ScrollUp")
		crScrollLeftRight.LoadFromResourceName("ScrollLeftRight")
		crScrollUpDown.LoadFromResourceName("ScrollUpDown")
		'Text = ""
		#ifdef __USE_GTK__
			#ifdef __USE_GTK4__
				winIntellisense = gtk4compat_window_new(GTK_WINDOW_POPUP)
			#else
				winIntellisense = gtk_window_new(GTK_WINDOW_POPUP)
			#endif
			gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(lvIntellisense.scrolledwidget), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC)
			gtk_container_add(GTK_CONTAINER(winIntellisense), lvIntellisense.scrolledwidget)
			'gtk_window_set_transient_for(gtk_window(winIntellisense), gtk_window(pfrmMain->widget))
			gtk_window_resize(GTK_WINDOW(winIntellisense), 250, 7 * 22)
			lvIntellisense.Columns.Add "AutoComplete"
			lvIntellisense.ColumnHeaderHidden = True
			lvIntellisense.SingleClickActivate = True
			
			#ifdef __USE_GTK4__
				winTooltip = gtk4compat_window_new(GTK_WINDOW_POPUP)
			#else
				winTooltip = gtk_window_new(GTK_WINDOW_POPUP)
			#endif
			lblTooltip = gtk_label_new(NULL)
			#ifndef __USE_GTK2__
				gtk_widget_set_margin_left(lblTooltip, 1)
				gtk_widget_set_margin_top(lblTooltip, 1)
				gtk_widget_set_margin_right(lblTooltip, 1)
				gtk_widget_set_margin_bottom(lblTooltip, 1)
			#endif
			gtk_container_add(GTK_CONTAINER(winTooltip), lblTooltip)
			'gtk_window_set_transient_for(gtk_window(winTooltip), gtk_window(pfrmMain->widget))
			g_signal_connect(lblTooltip, "activate-link", G_CALLBACK(@ActivateLink), @This)
			'gtk_window_resize(gtk_window(winTooltip), 1000, 21)
			#ifdef __USE_GTK4__
				winDropDownTooltip = gtk4compat_window_new(GTK_WINDOW_POPUP)
			#else
				winDropDownTooltip = gtk_window_new(GTK_WINDOW_POPUP)
			#endif
			lblDropDownTooltip = gtk_label_new(NULL)
			#ifndef __USE_GTK2__
				gtk_widget_set_margin_left(lblDropDownTooltip, 1)
				gtk_widget_set_margin_top(lblDropDownTooltip, 1)
				gtk_widget_set_margin_right(lblDropDownTooltip, 1)
				gtk_widget_set_margin_bottom(lblDropDownTooltip, 1)
			#endif
			gtk_container_add(GTK_CONTAINER(winDropDownTooltip), lblDropDownTooltip)
			g_signal_connect(lblDropDownTooltip, "activate-link", G_CALLBACK(@ActivateLink), @This)
			#ifdef __USE_GTK4__
				winMouseHoverTooltip = gtk4compat_window_new(GTK_WINDOW_POPUP)
			#else
				winMouseHoverTooltip = gtk_window_new(GTK_WINDOW_POPUP)
			#endif
			lblMouseHoverTooltip = gtk_label_new(NULL)
			#ifndef __USE_GTK2__
				gtk_widget_set_margin_left(lblMouseHoverTooltip, 1)
				gtk_widget_set_margin_top(lblMouseHoverTooltip, 1)
				gtk_widget_set_margin_right(lblMouseHoverTooltip, 1)
				gtk_widget_set_margin_bottom(lblMouseHoverTooltip, 1)
			#endif
			gtk_container_add(GTK_CONTAINER(winMouseHoverTooltip), lblMouseHoverTooltip)
			g_signal_connect(lblMouseHoverTooltip, "activate-link", G_CALLBACK(@ActivateLink), @This)
			#ifdef __USE_GTK4__
				' Popups are popovers in GTK4: they need a parent instead of a transient window,
				' their positions are relative to it (gdk_window_get_origin gives 0).
				' Not in the draw function: changing the children while GTK draws crashes (gtk_snapshot_pop)
				gtk4compat_set_parent winIntellisense, widget
				gtk4compat_set_parent winTooltip, widget
				gtk4compat_set_parent winDropDownTooltip, widget
				gtk4compat_set_parent winMouseHoverTooltip, widget
			#endif
		#else
			pnlIntellisense.SetBounds 0, -50, 250, 0
			'cboIntellisense.Visible = False
			'cboIntellisense.SetBounds 0, -50, 250, 0
			cboIntellisense.Left = 0
			cboIntellisense.Top = -22
			cboIntellisense.Width = 250
			cboIntellisense.Height = 7 * 22
			#ifdef __USE_APPLE__
				cboIntellisense.UseListView
			#endif
			pnlIntellisense.Add @cboIntellisense
			This.Add @pnlIntellisense
			#ifdef __USE_WIN32_COMPAT__
				'Web and Android: the list of a ComboBox can not be opened by the program, the panel out of the editor
				'(Windows) would show the box of the ComboBox over the window
				pnlIntellisense.Visible = False
			#endif
		#endif
		Var item = _New( EditControlLine)
		If item = 0 Then Return
		WLet(item->Text, "")
		Content.Lines.Add item
		bOldCommented = True
		ChangeText "", 0, "Bo`sh"
		ShowHint = False
		ModifiedLine = False
		WithHistory = True
		VScrollMaxTop = -1
		VScrollMaxBottom = -1
		HScrollMaxLeft = -1
		HScrollMaxRight = -1
		ActiveCodePane = 1
		'ClearUndo
		'Brush.Color = clWindowColor
	End Constructor
	
	Destructor EditControl
		'If FText Then Deallocate FText
		_ClearHistory
		If CurEC = @This Then CurEC = 0
		For i As Integer = Content.Lines.Count - 1 To 0 Step -1
			_Delete( Cast(EditControlLine Ptr, Content.Lines.Items[i]))
		Next i
		#ifdef __USE_GTK__
			' Remove pending timers so their callbacks are not called with a freed EditControl
			If FBlinkTimerId <> 0 Then g_source_remove_(FBlinkTimerId): FBlinkTimerId = 0
			If FDragScrollTimerId <> 0 Then g_source_remove_(FDragScrollTimerId): FDragScrollTimerId = 0
			lvIntellisense.ListItems.Clear
		#else
			cboIntellisense.Items.Clear
			If bufDC Then DeleteDC bufDC
			If bufBMP Then DeleteObject bufBMP
			ReleaseDirect2D
		#endif
		WDeAllocate(FLine)
		WDeAllocate(FLineLeft)
		WDeAllocate(FLineRight)
		WDeAllocate(FLineTemp)
		WDeAllocate(FLineTab)
		WDeAllocate(FLineSpace)
		WDeAllocate(FHintDropDown)
		WDeAllocate(FHintMouseHover)
		WDeAllocate(FHintWord)
		WDeAllocate(CurrentFontName)
		WDeAllocate(DropDownPath)
	End Destructor
	
	Destructor TypeElement
		Elements.Clear
	End Destructor
End Namespace

Sub LoadKeyWords
	Dim b As String
	Dim As WStringOrStringList Ptr keywordlist
	Dim As Integer k = -1
	'Asm has to be the first list (the keywords outside of Asm blocks are searched from the second one), but only on Windows
	'Dir gives the files sorted
	Dim As WStringList FileNames
	FileNames.Sorted = True
	Dim As WString * MAX_PATH FileName = Dir(ExePath & "/Settings/Keywords/*")
	Do Until FileName = ""
		FileNames.Add FileName
		FileName = Dir()
	Loop
	For iFile As Integer = 0 To FileNames.Count - 1
		FileName = FileNames.Item(iFile)
		k += 1
		ReDim Preserve Keywords(k)
		keywordlist = _New(WStringOrStringList)
		keywordlist->Sorted = True
		KeywordLists.Add FileName, keywordlist
		If Trim(FileName) = "Asm" Then
			pkeywordsAsm = keywordlist
		ElseIf Trim(FileName) = "Preprocessors" Then
			pkeywords0 = keywordlist
		ElseIf Trim(FileName) = "Standard Data Types" Then
			pkeywords1 = keywordlist
		ElseIf Trim(FileName) = "Statements And Operators" Then
			pkeywords2 = keywordlist
		End If
		Dim Fn As Integer = FreeFile_
		Open ExePath & "/Settings/Keywords/" & FileName For Input As #Fn
		Do Until EOF(Fn)
			Input #Fn, b
			keywordlist->Add b
		Loop
		CloseFile_(Fn)
	Next
End Sub