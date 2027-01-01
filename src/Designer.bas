'#########################################################
'#  Designer.bas                                        #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (bxusinboy@mail.ru)      #
'#           Liu XiaLin (LiuZiQi.HK@hotmail.com)         #
'#           Nastase Eodor(nastasa.eodor@gmail.com)      #
'#########################################################

#include once "Designer.bi"
#include once "EditControl.bi"

#ifdef __USE_GTK__
	' GTK3 sets the cursor of the GdkWindow of the widget. GTK4 has no window per widget: the cursor of the
	' surface became the default of the whole IDE window (the designer cursors stayed), the widget gets it
	#ifdef __USE_GTK4__
		#define DesignerSetCursor(w, c) gtk_widget_set_cursor(w, c)
	#else
		#define DesignerSetCursor(w, c) gdk_window_set_cursor(gtk_widget_get_window(w), c)
	#endif
#endif

#ifdef __USE_GTK__
	#define CtrlHandle GtkWindow Ptr
#else
	#define CtrlHandle HWND
#endif

#ifdef __USE_WIN32_COMPAT__
	'Web and Android: there is no library to load, the controls of MyFbFramework are the ones of the program (DesignerStatic.bi)
	Declare Function DesignerSymbol(ByVal Handle As Any Ptr, ByRef SymbolName As String) As Any Ptr
#else
	#define DesignerSymbol(Handle, SymbolName) DyLibSymbol(Handle, SymbolName)
#endif

Namespace My.Sys.Forms
	#ifdef __USE_GTK__
		Function Designer.GetControl(ControlHandle As GtkWidget Ptr) As Any Ptr
			Return Cast(Any Ptr, g_object_get_data(G_OBJECT(ControlHandle), "@@@Control2"))
			'Return SelectedControl
		End Function
	#else
		Function Designer.GetControl(ControlHandle As HWND) As Any Ptr
			Return Cast(Any Ptr, GetProp(ControlHandle, "MFFControl"))
		End Function
	#endif
	
	'Report dizaynerida chapdagi band nomlari ustunining kengligi (DrawReport chizadi).
	Const RPT_BAND_LIST_WIDTH As Integer = 20

	'Y koordinatasi biror band chegarasining RPT_EDGE_ZONE atrofida bo'lsa, o'sha band indeksini,
	'aks holda -1 ni qaytaradi.
	Function Designer.ReportBandEdgeAt(Y As Integer) As Integer
		If Not IsReportDesigner Then Return -1
		Dim As SymbolsType Ptr st = Symbols(DesignControl)
		If st = 0 OrElse st->ReadPropertyFunc = 0 OrElse st->ReportBandByIndexFunc = 0 Then Return -1
		If WGet(st->ReadPropertyFunc(DesignControl, "ClassName")) <> "Report" Then Return -1
	
		Const EdgeZone As Integer = 4 'avval Report.bas dagi RPT_EDGE_ZONE bilan bir xil edi
		Dim As Integer BandCount = QInteger(st->ReadPropertyFunc(DesignControl, "BandCount"))
		Dim As Integer Top = 0
		For i As Integer = 0 To BandCount - 1
			Dim As Any Ptr Band = st->ReportBandByIndexFunc(DesignControl, i)
			If Band = 0 OrElse st->ReadPropertyFunc(Band, "Height") = 0 Then Continue For
			Dim As Integer h    = QInteger(st->ReadPropertyFunc(Band, "Height"))
			Dim As Integer Edge = Top + h
			If Y >= Edge - EdgeZone AndAlso Y <= Edge + EdgeZone Then Return i
			Top += h
		Next i
		Return -1
	End Function

	'Y koordinatasi tushgan bandni (ReportBand Ptr) qaytaradi, Report dizayneri bo'lmasa
	'yoki Y hech bir band ichida bo'lmasa 0.
	Function Designer.ReportBandAt(Y As Integer) As Any Ptr
		If Not IsReportDesigner Then Return 0
		Dim As SymbolsType Ptr st = Symbols(DesignControl)
		If st = 0 OrElse st->ReadPropertyFunc = 0 OrElse st->ReportBandByIndexFunc = 0 Then Return 0
		If WGet(st->ReadPropertyFunc(DesignControl, "ClassName")) <> "Report" Then Return 0

		Dim As Integer BandCount = QInteger(st->ReadPropertyFunc(DesignControl, "BandCount"))
		Dim As Integer Top = 0
		For i As Integer = 0 To BandCount - 1
			Dim As Any Ptr Band = st->ReportBandByIndexFunc(DesignControl, i)
			If Band = 0 OrElse st->ReadPropertyFunc(Band, "Height") = 0 Then Continue For
			Dim As Integer h    = QInteger(st->ReadPropertyFunc(Band, "Height"))
			If Y >= Top AndAlso Y < Top + h Then Return Band
			Top += h
		Next i
		Return 0
	End Function

	'Bandning o'z oynasi (HWND) yo'q, shuning uchun MoveDots uni tanlay olmaydi - bu yerda
	'uni to'g'ridan-to'g'ri tanlangan qilib, xossalar oynasiga uzatamiz.
	Sub Designer.SelectReportBand(Band As Any Ptr)
		If Band = 0 Then Exit Sub
		HideDots
		SelectedControls.Clear
		SelectedControls.Add Band
		SelectedControl = Band
		FSelControl     = FDialog
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(layoutwidget) Then gtk_widget_queue_draw(layoutwidget)
		#else
			RedrawWindow(FDialog, NULL, NULL, RDW_INVALIDATE)
		#endif
		If OnChangeSelection Then OnChangeSelection(This, SelectedControl)
	End Sub

	'Band balandligini sichqoncha bilan o'zgartirish boshlanganda controllarning Top/Height'ini
	'eslab qoladi - oxirida qaysilari siljiganini (ShiftControlsFrom) bilish uchun.
	Sub Designer.ReportBandDragStart()
		Dim As Integer iLeft, iTop, iWidth, iHeight
		If Objects.Count = 0 Then Erase FReportDragTops, FReportDragHeights: Exit Sub
		ReDim FReportDragTops(Objects.Count - 1)
		ReDim FReportDragHeights(Objects.Count - 1)
		For i As Integer = 0 To Objects.Count - 1
			iTop = -1: iHeight = -1
			GetControlBounds(Objects.Item(i), iLeft, iTop, iWidth, iHeight)
			FReportDragTops(i) = iTop
			FReportDragHeights(i) = iHeight
		Next
	End Sub

	'Band balandligi sichqoncha bilan o'zgartirilgach kodni yangilaydi: bandning .Height'i,
	'siljigan controllarning SetBounds'i va Report'ning o'z o'lchami (u ham o'zgaradi).
	Sub Designer.ReportBandModified(Band As Any Ptr)
		If OnModified = 0 OrElse Band = 0 Then Exit Sub
		OnModified(This, Band, "Height")
		Dim As Integer iLeft, iTop, iWidth, iHeight
		For i As Integer = 0 To UBound(FReportDragTops)
			If i >= Objects.Count Then Exit For
			Dim As Any Ptr Ctrl = Objects.Item(i)
			If Ctrl = 0 OrElse IsReportBand(Ctrl) Then Continue For
			iTop = -1: iHeight = -1
			GetControlBounds(Ctrl, iLeft, iTop, iWidth, iHeight)
			If iTop <> FReportDragTops(i) OrElse iHeight <> FReportDragHeights(i) Then OnModified(This, Ctrl)
		Next
		OnModified(This, DesignControl)
	End Sub

	Function Designer.GetParentControl(iControl As Any Ptr, ByVal toRoot As Boolean = True) As Any Ptr
		If iControl = 0 Then Return iControl
		Dim As Any Ptr iParentControl, iParentControlSave
		Dim As SymbolsType Ptr st = Symbols(iControl)
		If st AndAlso st->ReadPropertyFunc  Then
			iParentControl = st->ReadPropertyFunc(iControl, "Parent")
			Dim As Integer ii
			If toRoot Then
				Do Until iParentControl = 0
					iParentControlSave = iControl
					iControl = iParentControl
					iParentControl = st->ReadPropertyFunc(iControl, "Parent")
					ii +=1
					If ii > 10 Then Exit Do
				Loop
				iParentControl = iParentControlSave
			End If
		End If
		Return iParentControl
	End Function
	
	Sub Designer.ProcessMessage(ByRef message As Message)
		
		'message.Result = -1
		
	End Sub
	
	'Sub Designer.HandleIsAllocated(BYREF Sender As Control)
	'    With QDesigner(@Sender)
	'        .CreateDots(GetParent(Sender.Handle))
	'        .Dialog = Sender.Handle
	'            'dim as RECT R
	'            'GetClientRect(Sender.Handle, @R)
	'            'if .FShowGrid then
	'              '.DrawGrid(GetDC(Sender.Handle), R)
	'            'else
	'              'FillRect(GetDC(Sender.Handle), @R, cast(HBRUSH, 16))
	'            'end if
	'    End With
	'End Sub
	
	Sub Designer.ChangeFirstMenuItem()
		If SelectedControl = DesignControl Then
			mnuDesigner.Item("LockControls")->Visible = True
			mnuDesigner.Item("Copy")->Visible = False
			mnuDesigner.Item("Cut")->Visible = False
			mnuDesigner.Item("Delete")->Visible = False
			mnuDesigner.Item("DuplicateSeparator")->Visible = False
			mnuDesigner.Item("Duplicate")->Visible = False
			mnuDesigner.Item("OrderSeparator")->Visible = False
			mnuDesigner.Item("BringToFront")->Visible = False
			mnuDesigner.Item("SendToBack")->Visible = False
			mnuDesigner.Item(0)->Caption = ML("Default event")
			mnuDesigner.Item(0)->Image = "Code"
		Else
			mnuDesigner.Item("LockControls")->Visible = False
			mnuDesigner.Item("Copy")->Visible = True
			mnuDesigner.Item("Cut")->Visible = True
			mnuDesigner.Item("Delete")->Visible = True
			mnuDesigner.Item("DuplicateSeparator")->Visible = True
			mnuDesigner.Item("Duplicate")->Visible = True
			mnuDesigner.Item("OrderSeparator")->Visible = True
			mnuDesigner.Item("BringToFront")->Visible = True
			mnuDesigner.Item("SendToBack")->Visible = True
			Dim As SymbolsType Ptr st = Symbols(SelectedControl)
			If st AndAlso st->ReadPropertyFunc Then
				Select Case QWString(st->ReadPropertyFunc(SelectedControl, "ClassName"))
				Case "MainMenu", "PopupMenu"
					mnuDesigner.Item(0)->Caption = ML("Menu Editor")
					mnuDesigner.Item(0)->Image = ""
				Case "ToolBar"
					mnuDesigner.Item(0)->Caption = ML("ToolBar Editor")
					mnuDesigner.Item(0)->Image = ""
				Case "StatusBar"
					mnuDesigner.Item(0)->Caption = ML("StatusBar Editor")
					mnuDesigner.Item(0)->Image = ""
				Case "ImageList"
					mnuDesigner.Item(0)->Caption = ML("ImageList Editor")
					mnuDesigner.Item(0)->Image = ""
				Case Else
					mnuDesigner.Item(0)->Caption = ML("Default event")
					mnuDesigner.Item(0)->Image = "Code"
				End Select
			End If
		End If
	End Sub
	
	Sub Designer.CheckTopMenuVisible(ChangeHeight As Boolean = True, bMoveDots As Boolean = True)
		#ifndef __USE_GTK__
			If DesignControl = 0 Then Exit Sub
			Dim As SymbolsType Ptr st = Symbols(DesignControl)
			If st = 0 OrElse st->ReadPropertyFunc = 0 OrElse st->WritePropertyFunc = 0 Then Exit Sub
			Var CurrentMenu = st->ReadPropertyFunc(DesignControl, "Menu")
			If CurrentMenu <> 0 AndAlso QInteger(st->ReadPropertyFunc(CurrentMenu, "Count")) <> 0 Then
				Dim ncm As NONCLIENTMETRICS
				ncm.cbSize = SizeOf(ncm)
				SystemParametersInfo(SPI_GETNONCLIENTMETRICS, SizeOf(ncm), @ncm, 0)
				If UnScaleY(ncm.iMenuHeight) <> TopMenuHeight Then
					Dim As Integer OldHeight = QInteger(st->ReadPropertyFunc(DesignControl, "Height"))
					Dim As Integer NewHeight = OldHeight + UnScaleY(ncm.iMenuHeight) - TopMenuHeight
					TopMenuHeight = UnScaleY(ncm.iMenuHeight)
					TopMenu->Tag = @This
					'TopMenu->OnPaint = @TopMenu_Paint
					st->WritePropertyFunc(DesignControl, "Height", @NewHeight)
					If Not ChangeHeight Then st->WritePropertyFunc(DesignControl, "Height", @OldHeight)
					If bMoveDots Then MoveDots DesignControl, False
					TopMenu->Visible = True
					TopMenu->BringToFront
					TopMenu->Repaint
				End If
			ElseIf TopMenuHeight <> 0 Then
				Dim As Integer OldHeight = QInteger(st->ReadPropertyFunc(DesignControl, "Height"))
				Dim As Integer NewHeight = OldHeight - TopMenuHeight
				TopMenuHeight = 0
				TopMenu->Visible = False
				st->WritePropertyFunc(DesignControl, "Height", @NewHeight)
				If Not ChangeHeight Then st->WritePropertyFunc(DesignControl, "Height", @OldHeight)
				If bMoveDots Then MoveDots DesignControl, False
			End If
		#endif
	End Sub
	
	#ifndef __USE_GTK__
		Function Designer.EnumChildsProc(hDlg As HWND, lParam As LPARAM) As BOOL
			If lParam Then
				With *Cast(WindowList Ptr, lParam)
					.Count = .Count + 1
					.Child = _Reallocate(.Child, .Count * SizeOf(HWND))
					.Child[.Count-1] = hDlg
				End With
			End If
			Return True
		End Function
		
		Sub Designer.GetChilds(Parent As HWND = 0)
			FChilds.Count = 0
			'FChilds.Child = CAllocate_(0)
			EnumChildWindows(IIf(Parent, Parent, FDialog), Cast(WNDENUMPROC, @EnumChildsProc), CInt(@FChilds))
		End Sub
	#endif
	
	#ifndef __USE_GTK__
		Sub Designer.ClipCursor(hDlg As HWND)
			Dim As ..Rect R
			If IsWindow(hDlg) Then
				GetClientRect(hDlg, @R)
				MapWindowPoints(hDlg, 0,Cast(..Point Ptr, @R), 2)
				.ClipCursor(@R)
			Else
				.ClipCursor(0)
			End If
		End Sub
	#endif
	
	Sub Designer.DrawBox(R As My.Sys.Drawing.Rect)
		#ifndef __USE_GTK__
			FHDC = GetDCEx(FDialog, 0, DCX_PARENTCLIP Or DCX_CACHE Or DCX_CLIPSIBLINGS)
			Brush = GetStockObject(NULL_BRUSH)
			PrevBrush = SelectObject(FHDC, Brush)
			SetROP2(FHDC, R2_NOT)
			Rectangle(FHDC, ScaleX(R.Left), ScaleY(R.Top), ScaleX(R.Right), ScaleY(R.Bottom))
			SelectObject(FHDC, PrevBrush)
			ReleaseDC(FDialog, FHDC)
		#endif
	End Sub
	
	Sub Designer.DrawBoxs(R() As My.Sys.Drawing.Rect)
		'''for future implementation of multiselect suport
		For i As Integer = 0 To UBound(R)
			DrawBox(R(i))
		Next
	End Sub
	
	Function Designer.GetClassAcceptControls(AClassName As String) As Boolean
		'''for future implementation of classbag struct
		Return False
	End Function
	
	Sub Designer.Clear
		#ifndef __USE_GTK__
			GetChilds
			For i As Integer = FChilds.Count -1 To 0 Step -1
				DestroyWindow(FChilds.Child[i])
			Next
		#endif
		HideDots
	End Sub
	
	Sub Designer.SelectNextControl(Direction As Integer = 0)
		If Components.Count > 0 Then
			SelectedControls.Clear
			If Direction < 0 Then
				Var iIndex = Components.IndexOf(SelectedControl)
				If iIndex < 1 Then
					MoveDots Components.Item(Components.Count - 1)
				Else
					MoveDots Components.Item(iIndex - 1)
				End If
			Else
				Var iIndex = Components.IndexOf(SelectedControl)
				If iIndex = Components.Count - 1 Then
					MoveDots Components.Item(0)
				Else
					MoveDots Components.Item(iIndex + 1)
				End If
			End If
		End If
	End Sub
	
	Function Designer.ClassExists() As Boolean
		'FClass = SelectedClass
		#ifndef __USE_GTK__
			Dim As WNDCLASSEX wcls
			wcls.cbSize = SizeOf(wcls)
		#endif
		Return SelectedClass <> "" 'and (GetClassInfoEx(0, FClass, @wcls) or GetClassInfoEx(instance, FClass, @wcls))
	End Function
	
	'function Designer.GetClassName(hDlg as HWND) as string
	'dim as Wstring Ptr s
	'WReallocate s, 256
	'*s = space(255)
	'dim as integer L = .GetClassName(hDlg, s, Len(*s))
	'return trim(Left(*s, L))
	'end function
	'
	'#IfDef __USE_GTK__
	Function Designer.ControlAt(Parent As Any Ptr, X As Integer, Y As Integer, CtrlPressed As Any Ptr = 0) As Any Ptr
		'#Else
		'	function Designer.ControlAt(Parent as HWND,X as integer,Y as integer) as HWND
		'#EndIf
		#ifdef __USE_GTK__
			If Parent = 0 Then Return Parent
			If CtrlPressed Then Return CtrlPressed
			Dim As Integer ALeft, ATop, AWidth, AHeight
			Dim As Any Ptr Ctrl
			For i As Integer = Objects.Count - 1 To 0 Step -1
				Ctrl = Objects.Item(i)
				If Ctrl Then
					Dim As SymbolsType Ptr st = Symbols(Ctrl)
					' A ReportBand has no bounds: ReportBandAt finds it
					If IsReportBand(Ctrl) Then Continue For
					If st AndAlso st->ComponentGetBoundsSub AndAlso st->Q_ComponentFunc Then
						st->ComponentGetBoundsSub(st->Q_ComponentFunc(Ctrl), ALeft, ATop, AWidth, AHeight)
						If (X > ALeft And X < ALeft + AWidth) And (Y > ATop And Y < ATop + AHeight) Then
							'ControlAt(Ctrl, X - ALeft, Y - ATop)
							Return Ctrl
						End If
					End If
				End If
			Next i
			Return Parent
		#else
			Dim As SymbolsType Ptr st = Symbols(Parent)
			If st AndAlso st->ReadPropertyFunc Then
				Dim ParentHwndPtr As HWND Ptr = Cast(HWND Ptr, st->ReadPropertyFunc(Parent, "Handle"))
				If ParentHwndPtr = 0 Then Return Parent
				Dim ParentHwnd As HWND = *Cast(HWND Ptr, st->ReadPropertyFunc(Parent, "Handle"))
				Dim Result As HWND = ChildWindowFromPointEx(ParentHwnd, Type<..Point>(ScaleX(X), ScaleY(Y)), CWP_SKIPINVISIBLE)
				If IsWindowVisible(Result) = 0 Then Return Parent
				If GetControl(Result) = Parent Then Return Parent
				If Result = 0 OrElse Result = ParentHwnd OrElse GetControl(Result) = 0 Then
					Return Parent
				Else
					Dim As ..Rect R
					GetWindowRect Result, @R
					MapWindowPoints 0, ParentHwnd, Cast(..Point Ptr, @R), 2
					Return ControlAt(GetControl(Result), X - UnScaleX(R.Left), Y - UnScaleY(R.Top))
				End If
			End If
			'		dim as RECT R
			'		GetChilds(Parent)
			'		for i as integer = 0 to FChilds.Count -1
			'			if IsWindowVisible(FChilds.Child[i]) then
			'			   GetWindowRect(FChilds.Child[i], @R)
			'			   MapWindowPoints(0, Parent, cast(POINT ptr, @R) ,2)
			'			   if (X > R.Left and X < R.Right) and (Y > R.Top and Y < R.Bottom) then
			'				  return FChilds.Child[i]
			'			   end If
			'			end if
			'		next i
		#endif
		'    return Parent
	End Function
	
	#ifdef __USE_GTK__
		Function Dot_Draw(widget As GtkWidget Ptr, cr As cairo_t Ptr, data1 As Any Ptr) As Boolean
			Dim As Designer Ptr Des = data1
			If Des->SelectedControl AndAlso Des->SelectedControl = g_object_get_data(G_OBJECT(widget), "@@@Control2") AndAlso CInt(Not Des->LockControls) Then
				cairo_set_source_rgb(cr, 0.0, 0.0, 1.0)
			Else
				cairo_set_source_rgb(cr, 1.0, 1.0, 1.0)
			End If
			.cairo_rectangle(cr, 0, 0, Des->DotSize, Des->DotSize)
			cairo_fill_preserve(cr)
			If Des->SelectedControl AndAlso Des->SelectedControl = g_object_get_data(G_OBJECT(widget), "@@@Control2") AndAlso CInt(Not Des->LockControls) Then
				cairo_set_source_rgb(cr, 1.0, 1.0, 1.0)
			Else
				cairo_set_source_rgb(cr, 0.0, 0.0, 1.0)
			End If
			cairo_stroke(cr)
			Return False
		End Function
		
		Function Dot_ExposeEvent(widget As GtkWidget Ptr, Event As GdkEventExpose Ptr, data1 As Any Ptr) As Boolean
			#ifdef __USE_GTK4__
				Dim As cairo_t Ptr cr = gdk_cairo_create(NULL)
			#else
				Dim As cairo_t Ptr cr = gdk_cairo_create(Event->window)
			#endif
			Dot_Draw(widget, cr, data1)
			cairo_destroy(cr)
			Return False
		End Function
	#endif
	
	Sub Designer.CreateDots(ParentCtrl As Control Ptr)
		#ifdef __USE_GTK__
			Dim As GdkDisplay Ptr pdisplay
			Dim As GdkCursor Ptr gcurs
		#endif
		For i As Integer = 0 To 7
			#ifdef __USE_GTK__
				FDots(0, i) = gtk_layout_new(NULL, NULL)
				'g_object_ref(FDots(i))
				If GTK_IS_WIDGET(FDots(0, i)) Then gtk_layout_put(GTK_LAYOUT(ParentCtrl->layoutwidget), FDots(0, i), 0, 0)
				gtk_widget_set_size_request(FDots(0, i), FDotSize, FDotSize)
				#ifndef __USE_GTK2__
					#ifdef __USE_GTK4__
						gtk4compat_signal_connect(FDots(0, i), "draw", G_CALLBACK(@Dot_Draw), @This)
					#else
						g_signal_connect(FDots(0, i), "draw", G_CALLBACK(@Dot_Draw), @This)
					#endif
				#else
					g_signal_connect(FDots(0, i), "expose-event", G_CALLBACK(@Dot_ExposeEvent), @This)
				#endif
				gtk_widget_realize(FDots(0, i))
				pdisplay = gtk_widget_get_display(FDots(0, i))
				Select Case i
				Case 0, 4 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeNWSE)
				Case 1, 5 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeNS)
				Case 2, 6 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeNESW)
				Case 3, 7 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeWE)
				End Select
				DesignerSetCursor(FDots(0, i), gcurs)
			#else
				If ParentCtrl > 0 AndAlso ParentCtrl->Handle > 0 Then FDots(0, i) = CreateWindowEx(0, "DOT", "", WS_CHILD Or WS_CLIPSIBLINGS Or WS_CLIPCHILDREN, 0, 0, ScaleX(FDotSize), ScaleY(FDotSize), ParentCtrl->Handle, 0, Instance, 0)
				If IsWindow(FDots(0, i)) Then
					SetWindowLongPtr(FDots(0, i), GWLP_USERDATA, CInt(@This))
				End If
			#endif
		Next i
	End Sub
	
	Sub Designer.DestroyDots
		For j As Integer = UBound(FDots) To 0 Step -1
			For i As Integer = 7 To 0 Step -1
				#ifdef __USE_GTK__
					#ifndef __FB_WIN32__
						If GTK_IS_WIDGET(FDots(j, i)) Then gtk_widget_destroy(FDots(j, i))
					#endif
				#else
					DestroyWindow(FDots(j, i))
				#endif
			Next i
		Next j
	End Sub
	
	Sub Designer.HideDots
		For j As Integer = 0 To UBound(FDots)
			For i As Integer = 0 To 7
				#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						' GTK4 keeps the pointer grab of the pressed dot only while it is mapped
						If FDown AndAlso FDots(j, i) = FOverControl AndAlso GTK_IS_WIDGET(FDots(j, i)) Then gtk_widget_set_opacity(FDots(j, i), 0): Continue For
					#endif
					If GTK_IS_WIDGET(FDots(j, i)) Then gtk_widget_set_visible(FDots(j, i), False)
				#else
					ShowWindow(FDots(j, i), SW_HIDE)
				#endif
			Next i
		Next j
	End Sub
	
	#ifdef __USE_GTK__
		Sub ScreenToClient(widget As GtkWidget Ptr, P As Point Ptr)
			Dim As gint x, y
			gdk_window_get_origin(gtk_widget_get_window(widget), @x, @y)
			P->X = P->X - x
			P->Y = P->Y - y
		End Sub
	#endif
	
	#ifdef __USE_GTK__
		Sub GetPosToClient(widget As GtkWidget Ptr, Client As GtkWidget Ptr, x As Integer Ptr, y As Integer Ptr, x1 As Integer = -1, y1 As Integer = -1, ParentWidget As GtkWidget Ptr = 0)
			If widget = 0 Or widget = Client Then Return
			Dim allocation As GtkAllocation
			gtk_widget_get_allocation(widget, @allocation)
			*x = *x + allocation.x
			*y = *y + allocation.y
			If GTK_IS_FRAME(gtk_widget_get_parent(widget)) Then
				gtk_widget_get_allocation(gtk_widget_get_parent(widget), @allocation)
				*x = *x - allocation.x
				*y = *y - allocation.y
			End If
			If ParentWidget = gtk_widget_get_parent(widget) Then
				If x1 <> -1 Then *x = x1
				If y1 <> -1 Then *y = y1
			End If
			GetPosToClient gtk_widget_get_parent(widget), Client, x, y, x1, y1, ParentWidget
		End Sub
		
		Sub Designer.MoveDots(Control As Any Ptr, bSetFocus As Boolean = True, Left1 As Integer = -1, Top1 As Integer = -1, Width1 As Integer = -1, Height1 As Integer = -1)
	#else
		Sub Designer.MoveDots(Control As Any Ptr, bSetFocus As Boolean = True)
			Dim As ..Rect R
	#endif
		Dim As My.Sys.Drawing.Point P
		Dim As Integer iWidth, iHeight
		#ifdef __USE_GTK__
			Dim As GtkWidget Ptr ControlHandle, ControlHandle2
		#else
			Dim As HWND ControlHandle
		#endif
		ControlHandle = GetControlHandle(Control)
		Dim As Integer CountOfControls
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(ControlHandle) Then
		#else
			If IsWindow(ControlHandle) Then
		#endif
			SelectedControl = Control
			FSelControl = ControlHandle
			If SelectedControls.Count = 0 Then SelectedControls.Add SelectedControl
			#ifdef __USE_GTK__
				CountOfControls = 0
			#else
				CountOfControls = SelectedControls.Count
			#endif
			'if Control <> FDialog then
			Dim As Integer DotsCount = UBound(FDots)
			For j As Integer = DotsCount To CountOfControls Step -1
				For i As Integer = 7 To 0 Step -1
					#ifdef __USE_GTK__
						If FDots(j, i) > 0 AndAlso GTK_IS_WIDGET(FDots(j, i)) Then
							#ifndef __USE_GTK2__
								gtk_widget_destroy(FDots(j, i))
							#else
								gtk_container_remove(GTK_CONTAINER(FDialogParent), FDots(j, i))
							#endif
						End If
					#else
						If FDots(j, i) > 0 Then DestroyWindow(FDots(j, i))
					#endif
				Next
			Next
			ReDim Preserve FDots(SelectedControls.Count - 1, 7) As CtrlHandle
			#ifdef __USE_GTK__
				Dim As Integer x, y ', x1, y1
				'			gtk_widget_set_has_window(Control, True)
				'			gtk_widget_set_has_window(FDialogParent, True)
				'  	      	gtk_widget_realize(Control)
				'  	      	gtk_widget_realize(FDialogParent)
				'  	      	gdk_window_get_origin(gtk_widget_get_window(Control), @x, @y)
				'  	      	gdk_window_get_origin(gtk_widget_get_window(FDialogParent), @x1, @y1)
				For j As Integer = 0 To SelectedControls.Count - 1
					ControlHandle2 = GetControlHandle(SelectedControls.Items[j])
					gtk_widget_realize(ControlHandle2)
					#ifndef __USE_GTK2__
						iWidth = gtk_widget_get_allocated_width(ControlHandle2)
						iHeight = gtk_widget_get_allocated_height(ControlHandle2)
					#else
						iWidth = ControlHandle2->allocation.width
						iHeight = ControlHandle2->allocation.height
					#endif
					x = 0
					y = 0
					Dim As gint NewX, NewY
					If ControlHandle2 = ControlHandle Then
						If Width1 <> -1 Then iWidth = Width1
						If Height1 <> -1 Then iHeight = Height1
						'If ReadPropertyFunc(SelectedControls.Items[j], "Parent") Then
						'GetPosToClient ControlHandle2, FDialogParent, @x, @y, Left1, Top1, ReadPropertyFunc(ReadPropertyFunc(SelectedControls.Items[j], "Parent"), "layoutwidget")
						#ifdef __USE_GTK4__
							gtk4compat_translate_coordinates(ControlHandle2, FDialogParent, x, y, @NewX, @NewY)
						#else
							gtk_widget_translate_coordinates(ControlHandle2, FDialogParent, x, y, @NewX, @NewY)
						#endif
						'Else
						'	'GetPosToClient ControlHandle2, FDialogParent, @x, @y, Left1, Top1, 0
						'	gtk_widget_translate_coordinates(ControlHandle2, FDialogParent, x, y, @NewX, @NewY)
						'End If
					Else
						#ifdef __USE_GTK4__
							gtk4compat_translate_coordinates(ControlHandle2, FDialogParent, x, y, @NewX, @NewY)
						#else
							gtk_widget_translate_coordinates(ControlHandle2, FDialogParent, x, y, @NewX, @NewY)
						#endif
						'GetPosToClient ControlHandle2, FDialogParent, @x, @y
					End If
					P.X     = NewX
					P.Y     = NewY
					Dim As GdkDisplay Ptr pdisplay
					Dim As GdkCursor Ptr gcurs
					'For i As Integer = 0 To 7
					'	If GTK_IS_WIDGET(FDots(j, i)) Then
					'		#ifdef __USE_GTK3__
					'			gtk_widget_destroy(FDots(j, i))
					'			'gtk_container_remove(gtk_container(layout), FDots(j, i))
					'		#else
					'			gtk_container_remove(GTK_CONTAINER(FDialogParent), FDots(j, i))
					'		#endif
					'	End If
					'Next i
					For i As Integer = 0 To 7
						FDots(j, i) = gtk_layout_new(NULL, NULL)
						gtk_widget_set_size_request(FDots(j, i), FDotSize, FDotSize)
						gtk_widget_set_events(FDots(j, i), _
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
							gtk4compat_signal_connect(FDots(j, i), "event", G_CALLBACK(@DotWndProc), @This)
						#else
							g_signal_connect(FDots(j, i), "event", G_CALLBACK(@DotWndProc), @This)
						#endif
						#ifndef __USE_GTK2__
							#ifdef __USE_GTK4__
								gtk4compat_signal_connect(FDots(j, i), "draw", G_CALLBACK(@Dot_Draw), @This)
							#else
								g_signal_connect(FDots(j, i), "draw", G_CALLBACK(@Dot_Draw), @This)
							#endif
						#else
							g_signal_connect(FDots(j, i), "expose-event", G_CALLBACK(@Dot_ExposeEvent), @This)
						#endif
						Dim As Integer iLeft, iTop
						Select Case i
						Case 0: iLeft = P.X - FDotSize: iTop = P.Y - FDotSize
						Case 1: iLeft = P.X + iWidth / 2 - 3: iTop = P.Y - FDotSize
						Case 2: iLeft = P.X + iWidth: iTop = P.Y - FDotSize
						Case 3: iLeft = P.X + iWidth: iTop = P.Y + iHeight / 2 - 3
						Case 4: iLeft = P.X + iWidth: iTop = P.Y + iHeight
						Case 5: iLeft = P.X + iWidth / 2 - 3: iTop = P.Y + iHeight
						Case 6: iLeft = P.X - FDotSize: iTop = P.Y + iHeight
						Case 7: iLeft = P.X - FDotSize: iTop = P.Y + iHeight / 2 - 3
						End Select
						#ifndef __USE_GTK2__
							If GTK_IS_WIDGET(FDots(j, i)) Then 'gtk_layout_put(gtk_layout(layout), FDots(j, i), iLeft, iTop) Then
								g_object_set_data(G_OBJECT(FDots(j, i)), "@@@Left", Cast(gpointer, iLeft))
								g_object_set_data(G_OBJECT(FDots(j, i)), "@@@Top", Cast(gpointer, iTop))
								gtk_overlay_add_overlay(GTK_OVERLAY(overlay), FDots(j, i))
								'								If iLeft < 0 OrElse iTop < 0 OrElse iLeft > Parent->Width OrElse iTop > Parent->Height Then
								'								Else
								'									gtk_widget_set_margin_start(FDots(j, i), iLeft)
								'									gtk_widget_set_margin_top(FDots(j, i), iTop)
								'									gtk_widget_set_margin_end(FDots(j, i), Parent->Width - iLeft - FDotSize)
								'									gtk_widget_set_margin_bottom(FDots(j, i), Parent->Height - iTop - FDotSize)
								'								End If
							End If
						#else
							If GTK_IS_WIDGET(FDots(j, i)) Then gtk_layout_put(GTK_LAYOUT(FDialogParent), FDots(j, i), iLeft, iTop)
						#endif
						gtk_widget_realize(FDots(j, i))
						pdisplay = gtk_widget_get_display(FDots(j, i))
						Select Case i
						Case 0, 4 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeNWSE)
						Case 1, 5 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeNS)
						Case 2, 6 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeNESW)
						Case 3, 7 : gcurs = My.Sys.Drawing.Cursor.NewFromName(pdisplay, crSizeWE)
						End Select
						DesignerSetCursor(FDots(j, i), gcurs)
						g_object_set_data(G_OBJECT(FDots(j, i)), "@@@Control", ControlHandle2)
						g_object_set_data(G_OBJECT(FDots(j, i)), "@@@Control2", SelectedControls.Items[j])
						'SetParent(FDots(i), GetParent(Control))
						'SetProp(FDots(i),"@@@Control", Control)
						'BringWindowToTop FDots(i)
						'gdk_window_raise(gtk_widget_get_window(FDots(i)))
						#ifndef __USE_GTK2__
							If iLeft < 0 OrElse iTop < 0 OrElse iLeft > Parent->Width OrElse iTop > Parent->Height Then
								gtk_widget_hide(FDots(j, i))
							Else
								gtk_widget_show(FDots(j, i))
							End If
						#else
							gtk_widget_show(FDots(j, i))
						#endif
					Next i
				Next j
			#else
				For j As Integer = SelectedControls.Count - 1 To DotsCount + 1 Step - 1 'For Compile with FBC 1.10
					For i As Integer = 0 To 7
						FDots(j, i) = CreateWindowEx(0, "DOT", "", WS_CHILD Or WS_CLIPSIBLINGS Or WS_CLIPCHILDREN, 0, 0, ScaleX(FDotSize), ScaleY(FDotSize), GetParent(FDialog), 0, Instance, 0)
						SetWindowLongPtr(FDots(j, i), GWLP_USERDATA, CInt(@This))
					Next
				Next
				For j As Integer = 0 To SelectedControls.Count - 1
					GetWindowRect(GetControlHandle(SelectedControls.Items[j]), @R)
					iWidth  = R.Right  - R.Left
					iHeight = R.Bottom - R.Top
					P.X     = R.Left
					P.Y     = R.Top
					ScreenToClient(GetParent(FDialog), Cast(..Point Ptr, @P))
					MoveWindow FDots(j, 0), P.X - ScaleX(FDotSize), P.Y - ScaleY(FDotSize), ScaleX(FDotSize), ScaleY(FDotSize), True
					MoveWindow FDots(j, 1), P.X + iWidth / 2 - 3, P.Y - ScaleY(FDotSize), ScaleX(FDotSize), ScaleY(FDotSize), True
					MoveWindow FDots(j, 2), P.X + iWidth, P.Y - ScaleY(FDotSize), ScaleX(FDotSize), ScaleY(FDotSize), True
					MoveWindow FDots(j, 3), P.X + iWidth, P.Y + iHeight / 2 - 3, ScaleX(FDotSize), ScaleY(FDotSize), True
					MoveWindow FDots(j, 4), P.X + iWidth, P.Y + iHeight, ScaleX(FDotSize), ScaleY(FDotSize), True
					MoveWindow FDots(j, 5), P.X + iWidth / 2 - 3, P.Y + iHeight, ScaleX(FDotSize), ScaleY(FDotSize), True
					MoveWindow FDots(j, 6), P.X - ScaleX(FDotSize), P.Y + iHeight, ScaleX(FDotSize), ScaleY(FDotSize), True
					MoveWindow FDots(j, 7), P.X - ScaleX(FDotSize), P.Y + iHeight / 2 - 3, ScaleX(FDotSize), ScaleY(FDotSize), True
					For i As Integer = 0 To 7
						'SetParent(FDots(i), GetParent(Control))
						SetProp(FDots(j, i),"@@@Control", GetControlHandle(SelectedControls.Items[j]))
						SetProp(FDots(j, i),"@@@Control2", SelectedControls.Items[j])
						BringWindowToTop FDots(j, i)
						ShowWindow(FDots(j, i), SW_SHOW)
					Next i
				Next j
				FHDC = GetDC(GetParent(ControlHandle))
				'SetROP2(hdc, R2_NOTXORPEN)
				RedrawWindow(FDialog, NULL, NULL, RDW_INVALIDATE)
				'DrawFocusRect(Fhdc, @type<RECT>(R.Left, R.Top, R.Right, R.Bottom + 10))
				ReleaseDC(ControlHandle, FHDC)
			#endif
			If bSetFocus Then
				#ifdef __USE_GTK__
					gtk_widget_grab_focus(layoutwidget)
				#else
					'SetFocus(Dialog)
				#endif
				'else
				'   HideDots
				'end If
				If OnChangeSelection Then OnChangeSelection(This, SelectedControl, UnScaleX(P.X), UnScaleY(P.Y), UnScaleX(iWidth), UnScaleY(iHeight))
			End If
		Else
			HideDots
		End If
	End Sub
	
	Sub Designer.MoveControl(Control As Any Ptr, iLeft As Integer, iTop As Integer, iWidth As Integer, iHeight As Integer)
		Dim As SymbolsType Ptr st = Symbols(Control)
		If st AndAlso st->ComponentSetBoundsSub AndAlso st->Q_ComponentFunc Then
			st->ComponentSetBoundsSub(st->Q_ComponentFunc(Control), iLeft, iTop, iWidth, iHeight)
		End If
	End Sub
	
	Function Designer.IsReportBand(Ctrl As Any Ptr) As Boolean
		If Ctrl = 0 Then Return False
		Dim As SymbolsType Ptr st = Symbols(Ctrl)
		Return st <> 0 AndAlso st->ReadPropertyFunc <> 0 AndAlso WGet(st->ReadPropertyFunc(Ctrl, "ClassName")) = "ReportBand"
	End Function
	
	Sub Designer.GetControlBounds(Control As Any Ptr, ByRef iLeft As Integer, ByRef iTop As Integer, ByRef iWidth As Integer, ByRef iHeight As Integer)
		Dim As SymbolsType Ptr st = Symbols(Control)
		If IsReportBand(Control) Then Exit Sub
		If st AndAlso st->ComponentGetBoundsSub AndAlso st->Q_ComponentFunc Then
			st->ComponentGetBoundsSub(st->Q_ComponentFunc(Control), iLeft, iTop, iWidth, iHeight)
		End If
	End Sub
	
	Sub Designer.SetControlBounds(Control As Any Ptr, ByRef iLeft As Integer, ByRef iTop As Integer, ByRef iWidth As Integer, ByRef iHeight As Integer)
		Dim As SymbolsType Ptr st = Symbols(Control)
		If IsReportBand(Control) Then Exit Sub
		If st AndAlso st->ComponentSetBoundsSub AndAlso st->Q_ComponentFunc Then
			st->ComponentSetBoundsSub(st->Q_ComponentFunc(Control), iLeft, iTop, iWidth, iHeight)
		End If
	End Sub
	
	#ifdef __USE_GTK__
		Function Designer.IsDot(hDlg As GtkWidget Ptr) As Integer
			Dim As String s
			'if UCase(s) = "DOT" then
			For j As Integer = 0 To SelectedControls.Count - 1
				For i As Integer = 0 To 7
					If FDots(j, i) = hDlg Then Return i
				Next i
			Next j
			Return -1
		End Function
	#else
		Function Designer.IsDot(hDlg As HWND) As Integer
			Dim As String s
			If GetWindowLongPtr(hDlg, GWLP_USERDATA) = CInt(@This) Then
				'if UCase(s) = "DOT" then
				For j As Integer = 0 To SelectedControls.Count - 1
					For i As Integer = 0 To 7
						If FDots(j, i) = hDlg Then Return i
					Next i
				Next j
			End If
			Return -1
		End Function
	#endif
	
	Sub Designer.DblClick(X As Integer, Y As Integer, Shift As Integer, Ctrl As Any Ptr = 0)
		'#IfDef __USE_GTK__
		SelectedControl = ControlAt(DesignControl, X, Y, Ctrl)
		If FDown Then
			'GTK sends the second GDK_BUTTON_PRESS before GDK_2BUTTON_PRESS, so the drag is started again,
			'and the release goes to the code editor opened here: the control moved with the mouse after
			'returning to the designer until the next click (#887)
			FDown = False
			FCanMove = False
			FCanSize = False
			FCanInsert = False
			MoveDots(SelectedControl)
		End If
		If OnDblClickControl Then OnDblClickControl(This, SelectedControl)
		'#Else
		'    FSelControl = ControlAt(FDialog, X, Y)
		'	If OnDblClickControl Then OnDblClickControl(This, GetControl(FSelControl))
		'#EndIf
	End Sub
	
	#ifdef __USE_GTK__
		Function Designer.GetControlHandle(Control As Any Ptr) As GtkWidget Ptr
			Dim As SymbolsType Ptr st = Symbols(Control)
			If st = 0 OrElse st->ReadPropertyFunc = 0 Then Return 0
			Return st->ReadPropertyFunc(Control, "Widget")
	#else
		Function Designer.GetControlHandle(Control As Any Ptr) As HWND
			If Control = 0 Then Return 0
			Dim As SymbolsType Ptr st = Symbols(Control)
			If st = 0 OrElse st->ReadPropertyFunc = 0 Then Return 0
			Var tHandle = st->ReadPropertyFunc(Control, "Handle")
			If tHandle = 0 Then Return 0
			Return *Cast(HWND Ptr, tHandle)
	#endif
	End Function
	
	#if defined(__USE_UIKIT__) OrElse defined(__USE_JNI__)
		'The nearest dot to the finger (X, Y are in the units of the form): up to 14 from it on a free place, up to 5 over
		'a control, so that a small control can be moved, too
		Function Designer.DotNear(X As Integer, Y As Integer) As HWND
			If ClassExists OrElse SelectedControls.Count = 0 Then Return 0
			Dim As Any Ptr AtPoint = ControlAt(DesignControl, X, Y)
			Dim As Integer BestDistance = IIf(AtPoint <> DesignControl, 5, 14) + 1
			If BestDistance > 6 AndAlso SelectedControls.Contains(DesignControl) Then
				'The dots of the form are out of it: inside the form a drag selects the controls
				Dim As ..Rect RC
				GetClientRect(FDialog, @RC)
				If X >= 0 AndAlso Y >= 0 AndAlso X < UnScaleX(RC.Right) AndAlso Y < UnScaleY(RC.Bottom) Then BestDistance = 6
			End If
			Dim As HWND Best = 0
			For j As Integer = 0 To Min(SelectedControls.Count - 1, UBound(FDots))
				For i As Integer = 0 To 7
					If FDots(j, i) = 0 OrElse IsWindowVisible(FDots(j, i)) = 0 Then Continue For
					Dim As ..Rect R
					GetWindowRect(FDots(j, i), @R)
					MapWindowPoints 0, FDialog, Cast(..Point Ptr, @R), 2
					Dim As Integer dx = Max(Max(UnScaleX(R.Left) - X, X - UnScaleX(R.Right)), 0), dy = Max(Max(UnScaleY(R.Top) - Y, Y - UnScaleY(R.Bottom)), 0)
					If Max(dx, dy) < BestDistance Then BestDistance = Max(dx, dy): Best = FDots(j, i)
				Next i
			Next j
			Return Best
		End Function
	#endif
	
	Sub Designer.MouseDown(X As Integer, Y As Integer, Shift As Integer, Ctrl As Any Ptr = 0)
		#ifdef __USE_GTK__
			Dim As Boolean bCtrl = Shift And GDK_CONTROL_MASK
			Dim As Boolean bShift = Shift And GDK_SHIFT_MASK
		#else
			Dim As Boolean bCtrl = GetKeyState(VK_CONTROL) And 8000
			Dim As Boolean bShift = GetKeyState(VK_SHIFT) And 8000
		#endif
		pfrmMain->ActiveControl = GetControl(FDialogParent)
		#ifdef __USE_GTK__
			'The designer takes the mouse events itself (the hooks return True), so GTK does not move the
			'keyboard focus: it stayed in the code editor and Delete deleted a character of the code there
			'instead of the control (the control disappeared only at the next click, when the code was parsed)
			If layoutwidget AndAlso CInt(Not gtk_widget_has_focus(layoutwidget)) Then gtk_widget_grab_focus(layoutwidget)
		#else
			Dim As ..Point P
			Dim As ..Rect R
		#endif
		FDown   = True
		FStepX = GridSize
		FStepY = GridSize
		FBeginX = IIf(SnapToGridOption, (X\FStepX)*FStepX,X)
		FBeginY = IIf(SnapToGridOption, (Y\FStepY)*FStepY,Y)
		FEndX   = FBeginX
		FEndY   = FBeginY
		FNewX   = FBeginX
		FNewY   = FBeginY
		#if defined(__USE_UIKIT__) OrElse defined(__USE_JNI__)
			'A finger does not move over a dot before the press (MouseMove gave FOverControl): the dot under it is found here
			FOverControl = DotNear(X, Y)
		#endif
		HideDots
		Dim As Any Ptr SelCtrl = ControlAt(DesignControl, X, Y, Ctrl)
		FDotIndex   = IsDot(FOverControl)
		'Report dizaynerida chapdagi band nomlari ustuniga bosilsa - darhol o'sha bandni
		'tanlaymiz (aks holda tugma qo'yib yuborilguncha Report xossalari ko'rinib turadi).
		If CBool(FDotIndex = -1) AndAlso CBool(SelCtrl = DesignControl) AndAlso CBool(X < RPT_BAND_LIST_WIDTH) AndAlso CBool(Not bCtrl) AndAlso CBool(Not bShift) AndAlso CBool(Not ClassExists) Then
			Dim As Any Ptr ClickedBand = ReportBandAt(Y)
			If ClickedBand Then
				FDown = False
				SelectReportBand(ClickedBand)
				Exit Sub
			End If
		End If
		If FDotIndex = -1 Then
			If bCtrl Or bShift Then
				If SelectedControls.Contains(SelCtrl) Then
					If SelectedControls.Count > 1 Then SelectedControls.Remove SelectedControls.IndexOf(SelCtrl)
					SelectedControl = SelectedControls.Items[0]
				ElseIf SelectedControls.Count = 0 OrElse (Symbols(SelectedControls.Items[0]) AndAlso Symbols(SelectedControls.Items[0])->ReadPropertyFunc AndAlso Symbols(SelCtrl) AndAlso Symbols(SelCtrl)->ReadPropertyFunc AndAlso Symbols(SelectedControls.Items[0])->ReadPropertyFunc(SelectedControls.Items[0], "Parent") = Symbols(SelCtrl)->ReadPropertyFunc(SelCtrl, "Parent")) Then
					SelectedControls.Add SelCtrl
					SelectedControl = SelCtrl
				End If
			ElseIf Not SelectedControls.Contains(SelCtrl) Then
				SelectedControls.Clear
				SelectedControls.Add SelCtrl
				SelectedControl = SelCtrl
			Else
				SelectedControl = SelCtrl
			End If
		End If
		FSelControl = GetControlHandle(SelectedControl)
		If FDotIndex <> -1 Then
			FCanInsert  = False
			FCanMove    = False
			FCanSize    = Not FLockControls
			#ifdef __USE_UIKIT__
				mffTouchNoLongPress
			#endif
			#ifdef __USE_GTK__
				#ifndef __FB_WIN32__
					If G_IS_OBJECT(FDots(0, FDotIndex)) Then
						FSelControl = g_object_get_data(G_OBJECT(FDots(0, FDotIndex)), "@@@Control")
						SelectedControl = g_object_get_data(G_OBJECT(FDots(0, FDotIndex)), "@@@Control2")
					End If
				#endif
			#else
				'If Not IsWindow(FSelControl) Then
				FSelControl = GetProp(FDots(0, FDotIndex),"@@@Control")
				SelectedControl = GetControl(FSelControl)
				'End If
			#endif
			'BringWindowToTop(FSelControl)
			Dim As Integer iCount = SelectedControls.Count - 1
			ReDim As Integer FLeft(iCount), FTop(iCount), FWidth(iCount), FHeight(iCount)
			ReDim As Integer FLeftNew(iCount), FTopNew(iCount), FWidthNew(iCount), FHeightNew(iCount)
			For j As Integer = 0 To iCount
				#ifdef __USE_GTK__
					GetControlBounds(SelectedControls.Items[j], FLeft(j), FTop(j), FWidth(j), FHeight(j))
				#else
					GetWindowRect(GetControlHandle(SelectedControls.Items[j]), @R)
					P.X         = R.Left
					P.Y         = R.Top
					FWidth(j)   = UnScaleX(R.Right - R.Left)
					FHeight(j)  = UnScaleY(R.Bottom - R.Top)
					ScreenToClient(GetParent(FSelControl), @P)
					FLeft(j)    = UnScaleX(P.X)
					FTop(j)     = UnScaleY(P.Y)
				#endif
			Next
			#ifndef __USE_GTK__
				If FLockControls Then
					SetCursor(crArrow)
				Else
					Select Case FDotIndex
					Case 0: SetCursor(crSizeNWSE)
					Case 1: SetCursor(crSizeNS)
					Case 2: SetCursor(crSizeNESW)
					Case 3: SetCursor(crSizeWE)
					Case 4: SetCursor(crSizeNWSE)
					Case 5: SetCursor(crSizeNS)
					Case 6: SetCursor(crSizeNESW)
					Case 7: SetCursor(crSizeWE)
					End Select
					SetCapture(FDialog)
				End If
			#endif
		Else
			If FSelControl <> FDialog Then
				'BringWindowToTop(FSelControl)
				If ClassExists Then
					FCanInsert = True
					FCanMove   = False
					FCanSize   = False
					#ifdef __USE_GTK__
						DesignerSetCursor(layoutwidget, My.Sys.Drawing.Cursor.NewFromName(gtk_widget_get_display(layoutwidget), crCross))
					#else
						SetCursor(crCross)
					#endif
				Else
					FCanInsert = False
					FCanMove   = Not FLockControls
					FCanSize   = False
					' Ctrl+drag (mouse drag-and-drop copy/paste): duplicate the currently
					' selected control(s) and drag the new copy instead of moving the originals,
					' mirroring the classic VB/Delphi-style designer behavior.
					If bCtrl AndAlso FCanMove AndAlso SelectedControl <> DesignControl Then
						CopyControl
						PasteControl
						FSelControl = GetControlHandle(SelectedControl)
					End If
					#ifdef __USE_GTK__
						DesignerSetCursor(layoutwidget, My.Sys.Drawing.Cursor.NewFromName(gtk_widget_get_display(layoutwidget), crSize))
					#else
						SetCursor(crSize) :SetCapture(FDialog)
					#endif
					If OnChangeSelection Then OnChangeSelection(This, SelectedControl)
					Dim As Integer iCount = SelectedControls.Count - 1
					ReDim As Integer FLeft(iCount), FTop(iCount), FWidth(iCount), FHeight(iCount)
					ReDim As Integer FLeftNew(iCount), FTopNew(iCount), FWidthNew(iCount), FHeightNew(iCount)
					For j As Integer = 0 To iCount
						#ifdef __USE_GTK__
							GetControlBounds(SelectedControls.Items[j], FLeft(j), FTop(j), FWidth(j), FHeight(j))
						#else
							GetWindowRect(GetControlHandle(SelectedControls.Items[j]), @R)
							P.X         = R.Left
							P.Y         = R.Top
							FWidth(j)   = UnScaleX(R.Right - R.Left)
							FHeight(j)  = UnScaleY(R.Bottom - R.Top)
							ScreenToClient(GetParent(FSelControl), @P)
							FLeft(j)    = UnScaleX(P.X)
							FTop(j)     = UnScaleY(P.Y)
						#endif
					Next
				End If
			Else
				HideDots
				FCanInsert = IIf(ClassExists, True, False)
				FCanMove   = 0
				FCanSize   = False
				If FCanInsert Then
					#ifdef __USE_GTK__
						DesignerSetCursor(layoutwidget, My.Sys.Drawing.Cursor.NewFromName(gtk_widget_get_display(layoutwidget), crCross))
					#else
						SetCursor(crCross)
					#endif
				Else
					If OnChangeSelection Then OnChangeSelection(This, SelectedControl)
				End If
				If Not FCanInsert AndAlso Not FCanMove AndAlso (CBool(FSelControl = FDialog) OrElse Not FLockControls) Then
					#ifndef __USE_GTK__
						FHDC = GetDC(FDialog)
						'SetROP2(hdc, R2_NOTXORPEN)
						DrawFocusRect(FHDC, @Type<..Rect>(ScaleX(FBeginX), ScaleY(FBeginY), ScaleX(FNewX), ScaleY(FNewY)))
						FOldX = FNewX
						FOldY = FNewY
						ReleaseDC(FDialog, FHDC)
						SetCapture(FDialog)
					#endif
				End If
			End If
		End If
	End Sub
	
	Sub Designer.MouseMove(X As Integer, Y As Integer, Shift As Integer)
		#ifndef __USE_GTK__
			Dim As ..Point P
		#endif
		FStepX = GridSize
		FStepY = GridSize
		FNewX = IIf(SnapToGridOption, (X \ FStepX) * FStepX, X)
		FNewY = IIf(SnapToGridOption, (Y \ FStepY) * FStepY, Y)
		'dim hdc As HDC = GetDC(FHandle)
		If FDown Then
			If FCanInsert Then
				#ifdef __USE_GTK__
					If GTK_IS_WIDGET(layoutwidget) Then gtk_widget_queue_draw(layoutwidget)
				#else
					SetCursor(crCross)
				#endif
				DrawBox(Type<My.Sys.Drawing.Rect>(FBeginX, FBeginY, FNewX, FNewY))
				DrawBox(Type<My.Sys.Drawing.Rect>(FBeginX, FBeginY, FEndX, FEndY))
			End If
			If FCanSize Then
				For j As Integer = 0 To SelectedControls.Count - 1
					FLeftNew(j) = FLeft(j)
					FTopNew(j) = FTop(j)
					FWidthNew(j) = FWidth(j)
					FHeightNew(j) = FHeight(j)
					#ifdef __USE_GTK__
						Select Case FDotIndex
						Case 0: FLeftNew(j) = FLeft(j) + (FNewX - FBeginX): FTopNew(j) = FTop(j) + (FNewY - FBeginY): FWidthNew(j) = FWidth(j) - (FNewX - FBeginX): FHeightNew(j) = FHeight(j) - (FNewY - FBeginY)
						Case 1: FTopNew(j) = FTop(j) + (FNewY - FBeginY): FHeightNew(j) = FHeight(j) - (FNewY - FBeginY)
						Case 2: FTopNew(j) = FTop(j) + (FNewY - FBeginY): FWidthNew(j) = FWidth(j) + (FNewX - FBeginX): FHeightNew(j) = FHeight(j) - (FNewY - FBeginY)
						Case 3: FWidthNew(j) = FWidth(j) + (FNewX - FBeginX)
						Case 4: FWidthNew(j) = FWidth(j) + (FNewX - FBeginX): FHeightNew(j) = FHeight(j) + (FNewY - FBeginY)
						Case 5: FHeightNew(j) = FHeight(j) + (FNewY - FBeginY)
						Case 6: FLeftNew(j) = FLeft(j) + (FNewX - FBeginX): FWidthNew(j) = FWidth(j) - (FNewX - FBeginX): FHeightNew(j) = FHeight(j) + (FNewY - FBeginY)
						Case 7: FLeftNew(j) = FLeft(j) - (FBeginX - FNewX): FWidthNew(j) = FWidth(j) + (FBeginX - FNewX)
						End Select
						SetControlBounds(SelectedControls.Items[j], FLeftNew(j), FTopNew(j), FWidthNew(j), FHeightNew(j))
					#else
						Select Case FDotIndex
						Case 0: FLeftNew(j) = FLeft(j) + (FNewX - FBeginX): FTopNew(j) = FTop(j) + (FNewY - FBeginY): FWidthNew(j) = FWidth(j) - (FNewX - FBeginX): FHeightNew(j) = FHeight(j) - (FNewY - FBeginY)
						Case 1: FTopNew(j) = FTop(j) + (FNewY - FBeginY): FHeightNew(j) = FHeight(j) - (FNewY - FBeginY)
						Case 2: FTopNew(j) = FTop(j) + (FNewY - FBeginY): FWidthNew(j) = FWidth(j) + (FNewX - FBeginX): FHeightNew(j) = FHeight(j) - (FNewY - FBeginY)
						Case 3: FWidthNew(j) = FWidth(j) + (FNewX - FBeginX)
						Case 4: FWidthNew(j) = FWidth(j) + (FNewX - FBeginX): FHeightNew(j) = FHeight(j) + (FNewY - FBeginY)
						Case 5: FHeightNew(j) = FHeight(j) + (FNewY - FBeginY)
						Case 6: FLeftNew(j) = FLeft(j) + (FNewX - FBeginX): FWidthNew(j) = FWidth(j) - (FNewX - FBeginX): FHeightNew(j) = FHeight(j) + (FNewY - FBeginY)
						Case 7: FLeftNew(j) = FLeft(j) - (FBeginX - FNewX): FWidthNew(j) = FWidth(j) + (FBeginX - FNewX)
						End Select
						SetControlBounds(SelectedControls.Items[j], FLeftNew(j), FTopNew(j), FWidthNew(j), FHeightNew(j))
						'ComponentSetBoundsSub(Q_ComponentFunc(SelectedControl), FLeftNew, FTopNew, FWidthNew, FHeightNew)
						'MoveWindow(GetControlHandle(SelectedControls.Items[j]), ScaleX(FLeftNew(j)), ScaleY(FTopNew(j)), ScaleX(FWidthNew(j)), ScaleY(FHeightNew(j)), True)
					#endif
				Next
				#ifndef __USE_GTK__
					RedrawWindow(FDialog, NULL, NULL, RDW_INVALIDATE)
				#endif
			End If
			If FCanMove Then
				If FBeginX <> FEndX Or FBeginY <> FEndY Then
					For j As Integer = 0 To SelectedControls.Count - 1
						#ifdef __USE_GTK__
							SetControlBounds(SelectedControls.Items[j], FLeft(j) + (FNewX - FBeginX), FTop(j) + (FNewY - FBeginY), FWidth(j), FHeight(j))
						#else
							MoveWindow(GetControlHandle(SelectedControls.Items[j]), ScaleX(FLeft(j) + (FNewX - FBeginX)), ScaleY(FTop(j) + (FNewY - FBeginY)), ScaleX(FWidth(j)), ScaleY(FHeight(j)), True)
						#endif
					Next j
					#ifndef __USE_GTK__
						RedrawWindow(FDialog, NULL, NULL, RDW_INVALIDATE)
					#endif
				End If
			End If
			If Not FCanInsert AndAlso Not FCanMove AndAlso Not FCanSize AndAlso (CBool(FSelControl = FDialog) OrElse Not FLockControls) Then
				#ifdef __USE_GTK__
					If GTK_IS_WIDGET(layoutwidget) Then gtk_widget_queue_draw(layoutwidget)
				#else
					FHDC = GetDC(FDialog)
					'SetROP2(hdc, R2_NOTXORPEN)
					DrawFocusRect(FHDC, @Type<..Rect>(ScaleX(Min(FBeginX, FOldX)), ScaleY(Min(FBeginY, FOldY)), ScaleX(Max(FBeginX, FOldX)), ScaleY(Max(FBeginY, FOldY))))
					DrawFocusRect(FHDC, @Type<..Rect>(ScaleX(Min(FBeginX, FNewX)), ScaleX(Min(FBeginY, FNewY)), ScaleX(Max(FBeginX, FNewX)), ScaleY(Max(FBeginY, FNewY))))
				#endif
				FOldX = FNewX
				FOldY = FNewY
				#ifndef __USE_GTK__
					ReleaseDC(FDialog, FHDC)
				#endif
			End If
		Else
			#ifdef __USE_GTK__
				
			#else
				P = Type(ScaleX(X), ScaleY(Y))
				ClientToScreen(FDialog, @P)
				ScreenToClient(GetParent(FDialog), @P)
				FOverControl = ChildWindowFromPoint(GetParent(FDialog), P)
				If OnMouseMove Then OnMouseMove(This, X, Y, GetControl(FOverControl))
				Dim As Integer Id = IsDot(FOverControl)
				If Id <> -1 Then
					If FLockControls Then
						SetCursor(crArrow)
					Else
						Select Case Id
						Case 0 : SetCursor(crSizeNWSE)
						Case 1 : SetCursor(crSizeNS)
						Case 2 : SetCursor(crSizeNESW)
						Case 3 : SetCursor(crSizeWE)
						Case 4 : SetCursor(crSizeNWSE)
						Case 5 : SetCursor(crSizeNS)
						Case 6 : SetCursor(crSizeNESW)
						Case 7 : SetCursor(crSizeWE)
						End Select
					End If
				Else
					If GetAncestor(FOverControl,GA_ROOTOWNER) <> FDialog Then
						ReleaseCapture
					End If
					SetCursor(crArrow)
					ClipCursor(0)
				End If
			#endif
		End If
		FEndX = FNewX
		FEndY = FNewY
	End Sub
	
	Function Designer.GetContainerControl(Ctrl As Any Ptr) As Any Ptr
		Dim As SymbolsType Ptr st = Symbols(Ctrl)
		If st = 0 Then Return 0
		If st->ControlIsContainerFunc <> 0 Then
			If Ctrl Then
				If st->ControlIsContainerFunc(Ctrl) Then
					Return Ctrl
				ElseIf st->ReadPropertyFunc <> 0 AndAlso st->ReadPropertyFunc(Ctrl, "Parent") Then
					Return GetContainerControl(st->ReadPropertyFunc(Ctrl, "Parent"))
				End If
			End If
		End If
		Return Ctrl
	End Function
	
	Sub Designer.MouseUp(X As Integer, Y As Integer, Shift As Integer)
		Dim As Rect R
		If FDown Then
			'    	if (FBeginX > FEndX and FBeginY > FEndY) then
			'            swap FBeginX, FNewX
			'            swap FBeginY, FNewY
			'        end if
			'        if (FBeginX > FEndX and FBeginY < FEndY) then
			'            swap FBeginX, FNewX
			'        end if
			'        if (FBeginX < FEndX and FBeginY > FEndY) then
			'            swap FBeginY, FNewY
			'        end if
			FDown = False
			If Not FCanMove AndAlso Not FCanInsert AndAlso Not FCanSize Then
				If FBeginX > FNewX Then Swap FBeginX, FNewX
				If FBeginY > FNewY Then Swap FBeginY, FNewY
				SelectedControls.Clear
				#ifdef __USE_GTK__
					If GTK_IS_WIDGET(layoutwidget) Then gtk_widget_queue_draw(layoutwidget)
					Dim As Integer ALeft, ATop, AWidth, AHeight
					Dim As Any Ptr Ctrl
					SelectedControl = DesignControl
					FSelControl = FDialog
					For i As Integer = Objects.Count - 1 To 0 Step -1
						Ctrl = Objects.Item(i)
						Dim As SymbolsType Ptr st = Symbols(Ctrl)
						If IsReportBand(Ctrl) Then Continue For
						If Ctrl AndAlso st AndAlso st->ReadPropertyFunc <> 0 Then
							GetControlBounds(Ctrl, ALeft, ATop, AWidth, AHeight)
							If Not (ALeft + AWidth < FBeginX OrElse ALeft > FNewX OrElse ATop > FNewY OrElse ATop + AHeight < FBeginY) Then
								If SelectedControls.Count = 0 OrElse (Symbols(SelectedControls.Items[0]) AndAlso Symbols(SelectedControls.Items[0])->ReadPropertyFunc <> 0 AndAlso Symbols(SelectedControls.Items[0])->ReadPropertyFunc(SelectedControls.Items[0], "Parent") = st->ReadPropertyFunc(Ctrl, "Parent")) Then
									SelectedControls.Add Ctrl
								End If
							End If
						End If
					Next i
				#else
					If CBool(FSelControl = FDialog) OrElse Not FLockControls Then
						FHDC = GetDC(FDialog)
						DrawFocusRect(FHDC, @Type<Rect>(ScaleX(FBeginX), ScaleY(FBeginY), ScaleX(FNewX), ScaleY(FNewY)))
						ReleaseDC(FDialog, FHDC)
					End If
					SelectedControl = DesignControl
					FSelControl = FDialog
					Dim As Rect R, R1
					Dim As Any Ptr Ctrl
					For i As Integer = Objects.Count - 1 To 0 Step -1
						Ctrl = Objects.Item(i)
						Dim As SymbolsType Ptr st = Symbols(Ctrl)
						If Ctrl AndAlso st AndAlso st->ReadPropertyFunc <> 0 AndAlso st->ReadPropertyFunc(Ctrl, "Handle") AndAlso IsWindowVisible(*Cast(HWND Ptr, st->ReadPropertyFunc(Ctrl, "Handle"))) Then
							GetWindowRect(*Cast(HWND Ptr, st->ReadPropertyFunc(Ctrl, "Handle")), @R)
							MapWindowPoints(0, FDialog, Cast(Point Ptr, @R) , 2)
							R1 = Type<Rect>(UnScaleX(R.Left), UnScaleY(R.Top), UnScaleX(R.Right), UnScaleY(R.Bottom))
							If Not (R1.Right < FBeginX OrElse R1.Left > FNewX OrElse R1.Top > FNewY OrElse R1.Bottom < FBeginY) Then
								If SelectedControls.Count = 0 OrElse (Symbols(SelectedControls.Items[0]) AndAlso Symbols(SelectedControls.Items[0])->ReadPropertyFunc <> 0 AndAlso Symbols(SelectedControls.Items[0])->ReadPropertyFunc(SelectedControls.Items[0], "Parent") = st->ReadPropertyFunc(Ctrl, "Parent")) Then
									SelectedControls.Add Ctrl
								End If
							End If
						End If
					Next i
				#endif
				If SelectedControls.Count > 0 Then
					SelectedControl = SelectedControls.Items[0]
					FSelControl = GetControlHandle(SelectedControl)
				End If
				MoveDots(SelectedControl)
			End If
			If FCanInsert Then
				If FBeginX > FNewX Then Swap FBeginX, FNewX
				If FBeginY > FNewY Then Swap FBeginY, FNewY
				DrawBox(Type<My.Sys.Drawing.Rect>(FBeginX, FBeginY, FNewX, FNewY))
				#ifdef __USE_GTK__
					If GTK_IS_WIDGET(layoutwidget) Then gtk_widget_queue_draw(layoutwidget)
				#endif
				'if GetClassAcceptControls(GetClassName(FSelControl)) Then
				'R.Left   = FBeginX
				'R.Top    = FBeginY
				'R.Right  = FNewX
				'R.Bottom = FNewY
				'MapWindowPoints(FDialog, FSelControl, cast(POINT ptr, @R), 2)
				'if OnInsertingControl then
				'OnInsertingControl(this, FClass, FStyleEx, FStyle, FID)
				'end if
				'CreateControl(FClass, "", "", FSelControl, R.Left, R.Top, R.Right -R.Left, R.Bottom -R.Top)
				'else
				FClass = SelectedClass
				If OnInsertingControl Then
					FName = SelectedClass
					OnInsertingControl(This, SelectedClass, FName)
				End If
				SelectedControl = GetContainerControl(SelectedControl)
				Dim As ..Rect R
				If SelectedControl <> DesignControl Then
					#ifdef __USE_GTK__
						#ifdef __USE_GTK4__
							gtk4compat_translate_coordinates(FSelControl, layoutwidget, 0, 0, Cast(gint Ptr, @R.Left), Cast(gint Ptr, @R.Top))
						#else
							gtk_widget_translate_coordinates(FSelControl, layoutwidget, 0, 0, Cast(gint Ptr, @R.Left), Cast(gint Ptr, @R.Top))
						#endif
					#else
						GetWindowRect FSelControl, @R
						MapWindowPoints 0, FDialog, Cast(..Point Ptr, @R), 2
					#endif
				End If
				Dim ctr As Any Ptr
				'#IfDef __USE_GTK__
				ctr = SelectedControl
				'#Else
				'	ctr = Cast(Any Ptr, GetWindowLongPtr(FSelControl, GWLP_USERDATA))
				'#EndIf
				If SelectedType = 3 Or SelectedType = 4 Then
					Dim cpnt As Any Ptr = CreateComponent(SelectedClass, FName, ctr, FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top))
					If OnInsertComponent Then OnInsertComponent(This, FClass, cpnt, 0, 0, FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top))
					If FSelControl Then
						SelectedControls.Clear
					End If
					#ifdef __USE_GTK__
						MoveDots(cpnt, , FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top), 16, 16)
					#else
						MoveDots(cpnt)
						'LockWindowUpdate(0)
					#endif
				Else
					' A click without dragging: the default size of CreateControl, also for the code and the dots
					If FNewX = FBeginX Then FNewX = FBeginX + 50
					If FNewY = FBeginY Then FNewY = FBeginY + 50
					If SelectedType = 5 Then
						Dim As Any Ptr RealParent = ctr
						Dim As SymbolsType Ptr st = Symbols(SelectedClass)
						If st AndAlso st->ReadPropertyFunc AndAlso st->ReportBandByIndexFunc AndAlso _
							WGet(st->ReadPropertyFunc(ctr, "ClassName")) = "Report" Then
							Dim As Integer BandCount = QInteger(st->ReadPropertyFunc(ctr, "BandCount"))
							Dim As Integer BandTop   = 0
							Dim As Any Ptr FoundBand = 0
							For bi As Integer = 0 To BandCount - 1
								Dim As Any Ptr Band       = st->ReportBandByIndexFunc(ctr, bi)
								Dim As Integer BandHeight = QInteger(st->ReadPropertyFunc(Band, "Height"))
								If Y >= BandTop AndAlso Y < BandTop + BandHeight Then
									FoundBand = Band
									Exit For
								End If
								BandTop += BandHeight
							Next bi
							If FoundBand = 0 AndAlso BandCount > 0 Then FoundBand = st->ReportBandByIndexFunc(ctr, BandCount - 1)
							If FoundBand Then RealParent = FoundBand
						End If
						CreateReportControl(SelectedClass, FName, FName, RealParent, FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top), FNewX - FBeginX, FNewY - FBeginY)
					Else
						CreateControl(SelectedClass, FName, FName, ctr, FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top), FNewX - FBeginX, FNewY - FBeginY)
					End If
					If FSelControl Then
						SelectedControls.Clear
						#ifdef __USE_GTK__
							Dim bTrue As Boolean = True
							If Symbols(SelectedControl) Then Symbols(SelectedControl)->WritePropertyFunc(SelectedControl, "Visible", @bTrue)
						#else
							LockWindowUpdate(FSelControl)
							BringWindowToTop(FSelControl)
						#endif
						If OnInsertControl Then OnInsertControl(This, FClass, SelectedControl, 0, 0, FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top), FNewX - FBeginX, FNewY - FBeginY)
						#ifdef __USE_GTK__
							MoveDots(SelectedControl, , FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top), FNewX - FBeginX, FNewY - FBeginY)
						#else
							MoveDots(SelectedControl)
							LockWindowUpdate(0)
						#endif
					Else
						Dim cpnt As Any Ptr = CreateComponent(FClass, FName, ctr, FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top))
						If cpnt Then
							If OnInsertComponent Then OnInsertComponent(This, FClass, cpnt, 0, 0, FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top))
							If FSelControl Then
								SelectedControls.Clear
							End If
							#ifdef __USE_GTK__
								MoveDots(cpnt, , FBeginX - UnScaleX(R.Left), FBeginY - UnScaleY(R.Top), 16, 16)
							#else
								MoveDots(cpnt)
								'LockWindowUpdate(0)
							#endif
						Else
							SelectedControl = DesignControl
							MoveDots(SelectedControl)
						End If
					End If
				End If
				FCanInsert = False
			End If
			If FCanSize Then
				FCanSize = False
				If FBeginX <> FNewX OrElse FBeginY <> FNewY Then
					For j As Integer = 0 To SelectedControls.Count - 1
						If OnModified Then OnModified(This, SelectedControls.Items[j], , , , FLeftNew(j), FTopNew(j), FWidthNew(j), FHeightNew(j))
					Next j
				End If
				MoveDots(SelectedControl)
			End If
			If FCanMove Then
				FCanMove = False
				If FBeginX <> FEndX OrElse FBeginY <> FEndY Then
					For j As Integer = 0 To SelectedControls.Count - 1
						If OnModified Then OnModified(This, SelectedControls.Items[j], , , , FLeft(j) + (FEndX - FBeginX), FTop(j) + (FEndY - FBeginY), FWidth(j), FHeight(j))
					Next
				End If
				MoveDots(SelectedControl)
			End If
			FBeginX = FEndX
			FBeginY = FEndY
			FNewX   = FBeginX
			FNewY   = FBeginY
			#ifdef __USE_GTK__
				DesignerSetCursor(layoutwidget, My.Sys.Drawing.Cursor.NewFromName(gtk_widget_get_display(layoutwidget), crArrow))
			#else
				ClipCursor(0)
				ReleaseCapture
			#endif
		Else
			#ifdef __USE_GTK__
				DesignerSetCursor(layoutwidget, My.Sys.Drawing.Cursor.NewFromName(gtk_widget_get_display(layoutwidget), crArrow))
			#else
				ClipCursor(0)
			#endif
		End If
	End Sub
	
	Sub Designer.SelectAllControls()
		If DesignControl Then
			SelectedControls.Clear
			Dim As Any Ptr Ctrl
			Dim As SymbolsType Ptr st = Symbols(DesignControl)
			If st AndAlso st->ReadPropertyFunc AndAlso st->ControlByIndexFunc Then
				For i As Integer = 0 To iGet(st->ReadPropertyFunc(DesignControl, "ControlCount")) - 1
					Ctrl = st->ControlByIndexFunc(DesignControl, i)
					SelectedControls.Add Ctrl
				Next
			End If
			If Ctrl = 0 Then SelectedControl = DesignControl Else SelectedControl = Ctrl
			MoveDots SelectedControl
		End If
	End Sub
	
	Sub Designer.DeleteControls(Ctrl As Any Ptr, EventOnly As Boolean = False)
		'Remove the control from the selection before freeing it: OnDeleteControl edits the
		'source text, which triggers a synchronous WM_PAINT (TabWindow.FormDesign ->
		'RedrawWindow RDW_UPDATENOW) that calls Designer.DrawThis over SelectedControls.
		'A freed pointer left there crashes in GetControlHandle -> ReadProperty.
		If SelectedControls.Contains(Ctrl) Then SelectedControls.Remove SelectedControls.IndexOf(Ctrl)
		If SelectedControl = Ctrl Then
			SelectedControl = DesignControl
			FSelControl = FDialog
		End If
		Dim As SymbolsType Ptr st = Symbols(Ctrl)
		If Controls.Contains(Ctrl) Then
			If st AndAlso st->ReadPropertyFunc AndAlso st->ControlByIndexFunc Then
				'Children are removed from the parent while they are deleted: iterate backwards
				'so the remaining indices stay valid and no child is skipped.
				For i As Integer = iGet(st->ReadPropertyFunc(Ctrl, "ControlCount")) - 1 To 0 Step -1
					Dim As Any Ptr ChildCtrl = st->ControlByIndexFunc(Ctrl, i)
					If ChildCtrl Then DeleteControls ChildCtrl, EventOnly
				Next
			End If
		End If
		If OnDeleteControl Then OnDeleteControl(This, Ctrl)
		If EventOnly Then
			If st AndAlso CInt(st->IsControlFunc) AndAlso CInt(st->IsControlFunc(Ctrl)) Then
				If st->ControlFreeWndSub Then st->ControlFreeWndSub(Ctrl)
			ElseIf st AndAlso st->ReadPropertyFunc Then
				#ifdef __USE_GTK__
					Dim As GtkWidget Ptr widget = st->ReadPropertyFunc(Ctrl, "widget")
					If widget <> 0 Then gtk_widget_destroy(widget)
				#else
					Dim As HWND Ptr phWnd = st->ReadPropertyFunc(Ctrl, "Handle")
					If phWnd <> 0 AndAlso *phWnd <> 0 Then DestroyWindow *phWnd
				#endif
			End If
		Else
			If Controls.Contains(Ctrl) Then
				If st AndAlso st->ReadPropertyFunc Then
					Dim As Any Ptr AParent = st->ReadPropertyFunc(Ctrl, "Parent")
					If st->RemoveControlSub AndAlso AParent Then st->RemoveControlSub(AParent, Ctrl)
					If st->WritePropertyFunc Then
						If st->ReadPropertyFunc(DesignControl, "CancelButton") = Ctrl Then
							st->WritePropertyFunc(DesignControl, "CancelButton", 0)
							If OnModified Then OnModified(This, DesignControl, "CancelButton")
						End If
						If st->ReadPropertyFunc(DesignControl, "DefaultButton") = Ctrl Then
							st->WritePropertyFunc(DesignControl, "DefaultButton", 0)
							If OnModified Then OnModified(This, DesignControl, "DefaultButton")
						End If
					End If
				End If
				Controls.Remove Controls.IndexOf(Ctrl)
			ElseIf st AndAlso st->ReadPropertyFunc AndAlso st->RemoveControlSub AndAlso st->IsControlFunc AndAlso CInt(st->IsControlFunc(Ctrl)) Then
				' A control that is shown as a component (ToolTips) is not in Controls, but it is on its parent
				Dim As Any Ptr AParent = st->ReadPropertyFunc(Ctrl, "Parent")
				If AParent Then st->RemoveControlSub(AParent, Ctrl)
			End If
			If Objects.Contains(Ctrl) Then
				If st AndAlso st->ReadPropertyFunc AndAlso st->WritePropertyFunc Then
					If st->ReadPropertyFunc(DesignControl, "Menu") = Ctrl Then
						st->WritePropertyFunc(DesignControl, "Menu", 0)
						If OnModified Then OnModified(This, DesignControl, "Menu")
					End If
					For i As Integer = Objects.Count - 1 To 0 Step -1
						If Objects.Item(i) > 0 AndAlso st->ReadPropertyFunc(Objects.Item(i), "Parent") = Ctrl Then
							DeleteControls Objects.Item(i), EventOnly
						End If
						If Objects.Item(i) > 0 AndAlso st->ReadPropertyFunc(Objects.Item(i), "ParentMenu") = Ctrl Then
							DeleteControls Objects.Item(i), EventOnly
						End If
					Next
				End If
				Objects.Remove Objects.IndexOf(Ctrl)
			End If
			If st AndAlso st->DeleteComponentFunc Then
				'If ReadPropertyFunc(Ctrl, "Tag") <> 0 Then Delete_(Cast(Dictionary Ptr, ReadPropertyFunc(Ctrl, "Tag")))
				st->DeleteComponentFunc(Ctrl)
			End If
		End If
		'if OnModified then OnModified(this, Ctrl, , , , -1, -1, -1, -1)
	End Sub
	
	Sub Designer.DeleteControl()
		If SelectedControl Then
			If SelectedControl <> DesignControl Then
				Dim ToDelete As List
				For i As Integer = 0 To SelectedControls.Count - 1
					ToDelete.Add SelectedControls.Item(i)
				Next
				HideDots
				SelectedControls.Clear
				SelectedControl = DesignControl
				FSelControl = FDialog
				For i As Integer = 0 To ToDelete.Count - 1
					DeleteControls ToDelete.Item(i)
				Next
				ToDelete.Clear
				SelectedControls.Add SelectedControl
				MoveDots SelectedControl
			End If
		End If
	End Sub
	
	Sub Designer.DeleteMenuItems(pMenu As Any Ptr, mi As Any Ptr)
		Dim As SymbolsType Ptr st = Symbols(mi)
		If st AndAlso st->ReadPropertyFunc AndAlso st->MenuItemByIndexFunc Then
			For i As Integer = iGet(st->ReadPropertyFunc(mi, "Count")) - 1 To 0 Step -1
				DeleteMenuItems pMenu, st->MenuItemByIndexFunc(mi, i)
			Next
		End If
		If OnDeleteControl Then OnDeleteControl(This, mi)
		If st Then
			Dim As Any Ptr AParent = st->ReadPropertyFunc(mi, "ParentMenuItem")
			If AParent Then
				Dim As SymbolsType Ptr st = Symbols(AParent)
				If st AndAlso st->MenuItemRemoveSub Then st->MenuItemRemoveSub(AParent, mi)
			Else
				Dim As SymbolsType Ptr st = Symbols(pMenu)
				If st AndAlso st->MenuRemoveSub Then st->MenuRemoveSub(pMenu, mi)
			End If
			If st->ObjectDeleteFunc Then
				st->ObjectDeleteFunc(mi)
			End If
		End If
	End Sub
	
	'sub Designer.DeleteControl(hDlg as HWND)
	'	if IsWindow(hDlg) then
	'		if hDlg <> FDialog then
	'		   if OnDeleteControl then OnDeleteControl(this, GetControl(hDlg))
	'		   DestroyWindow(hDlg)
	'		   if OnModified then OnModified(this, GetControl(hDlg))
	'		   FSelControl = FDialog
	'		   MoveDots SelectedControl
	'	   end if
	'	end if
	'end sub
	Dim Shared CopyList As PointerList
	Sub Designer.CopyControl()
		CopyList.Clear
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(FSelControl) Then
		#else
			If IsWindow(FSelControl) Then
		#endif
			If FSelControl <> FDialog Then
				For j As Integer = 0 To SelectedControls.Count - 1
					Dim As SymbolsType Ptr st = Symbols(SelectedControls.Items[j])
					CopyList.Add SelectedControls.Items[j], st
				Next
				#ifndef __USE_GTK__
					'помещаем данные в буфер обмена Save data to system disk Clipboard
					Dim As UInteger fformat = RegisterClipboardFormat("VFEFormat") 'регистрируем наш формат данных 'Record our data format
					If (OpenClipboard(NULL)) Then 'для работы с буфером обмена его нужно открыть  To use the clipboard, you must open it.
						'заполним нашу структуру данными Fill in our data structure
						Dim As HGLOBAL hgBuffer
						EmptyClipboard()  'очищаем буфер Clear buffer
						hgBuffer = GlobalAlloc(GMEM_DDESHARE, SizeOf(UInteger)) 'выделим память Outstanding memory
						Dim As UInteger Ptr buffer = Cast(UInteger Ptr, GlobalLock(hgBuffer))
						'запишем данные в память  Write data to memory
						*buffer = Cast(UInteger, @CopyList)
						'поместим данные в буфер обмена Copy data to clipboard
						GlobalUnlock(hgBuffer)
						SetClipboardData(fformat, hgBuffer) 'помещаем данные в буфер обмена
						CloseClipboard() 'после работы с буфером, его нужно закрыть 'It must be closed with the buffer.
					End If
				#endif
			End If
		End If
	End Sub
	
	Sub Designer.CutControl()
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(FSelControl) Then
		#else
			If IsWindow(FSelControl) Then
		#endif
			If FSelControl <> FDialog Then
				CopyControl
				Dim ToDelete As List
				For j As Integer = 0 To SelectedControls.Count - 1
					ToDelete.Add SelectedControls.Items[j]
				Next
				HideDots
				SelectedControls.Clear
				SelectedControl = DesignControl
				FSelControl = FDialog
				For j As Integer = 0 To ToDelete.Count - 1
					DeleteControls ToDelete.Items[j], True
				Next
				ToDelete.Clear
				'if OnModified then OnModified(this, GetControl(FSelControl))
				SelectedControls.Add SelectedControl
				MoveDots SelectedControl
			End If
		End If
	End Sub
	
	Sub Designer.AddPasteControls(Ctrl As Any Ptr, st As SymbolsType Ptr, ByVal ParentCtrl As Any Ptr, bStart As Boolean)
		Dim As Integer iStepX, iStepY
		If st = 0 OrElse st->ReadPropertyFunc = 0 Then Exit Sub
		If bStart Then
			iStepX = GridSize
			iStepY = GridSize
			If Ctrl = ParentCtrl Then ParentCtrl = st->ReadPropertyFunc(Ctrl, "Parent")
		End If
		If OnInsertingControl Then
			FName = WGet(st->ReadPropertyFunc(Ctrl, "Name"))
			IsPasting = bStart
			OnInsertingControl(This, WGet(st->ReadPropertyFunc(Ctrl, "ClassName")), FName)
			IsPasting = False
		End If
		Dim As Integer FLeft, FTop, FWidth, FHeight
		If st->ComponentGetBoundsSub AndAlso st->Q_ComponentFunc Then st->ComponentGetBoundsSub(st->Q_ComponentFunc(Ctrl), FLeft, FTop, FWidth, FHeight)
		Dim As Any Ptr NewCtrl
		If st->IsControlFunc <> 0 AndAlso st->IsControlFunc(Ctrl) Then
			NewCtrl = This.CreateControl(WGet(st->ReadPropertyFunc(Ctrl, "ClassName")), FName, WGet(st->ReadPropertyFunc(Ctrl, "Text")), ParentCtrl, FLeft + iStepX, FTop + iStepY, FWidth, FHeight)
		ElseIf st->IsReportControlFunc <> 0 AndAlso st->IsReportControlFunc(Ctrl) Then
			NewCtrl = This.CreateReportControl(WGet(st->ReadPropertyFunc(Ctrl, "ClassName")), FName, WGet(st->ReadPropertyFunc(Ctrl, "Text")), ParentCtrl, FLeft + iStepX, FTop + iStepY, FWidth, FHeight)
		Else
			NewCtrl = This.CreateComponent(WGet(st->ReadPropertyFunc(Ctrl, "ClassName")), FName, ParentCtrl, FLeft + iStepX, FTop + iStepY)
		End If
		If FSelControl Then
			#ifndef __USE_GTK__
				LockWindowUpdate(FSelControl)
				BringWindowToTop(FSelControl)
			#endif
			Dim As String AClassName = WGet(st->ReadPropertyFunc(Ctrl, "ClassName"))
			Dim As SymbolsType Ptr st = Symbols(AClassName)
			CtrlSymbols.Add Ctrl, st
			If OnInsertControl Then OnInsertControl(This, WGet(st->ReadPropertyFunc(Ctrl, "ClassName")), NewCtrl, Ctrl, 0, FLeft + iStepX, FTop + iStepY, FWidth, FHeight)
			If bStart Then SelectedControls.Add NewCtrl
		End If
		If Controls.Contains(Ctrl) Then
			If st->ControlByIndexFunc Then
				For i As Integer = 0 To iGet(st->ReadPropertyFunc(Ctrl, "ControlCount")) - 1
					AddPasteControls st->ControlByIndexFunc(Ctrl, i), st, NewCtrl, False
				Next
			End If
		End If
	End Sub
	
	Sub Designer.PasteControl()
		#ifndef __USE_GTK__
			If IsWindow(FSelControl) Then
				'прочитаем наши данные из буфера обмена  Read our Data from the clipboard, The second call is just to get the format
				'вызываем второй раз, чтобы просто получить формат
				Dim As UInteger fformat = RegisterClipboardFormat("VFEFormat")
		#else
			If GTK_IS_WIDGET(FSelControl) Then
		#endif
			Dim ParentCtrl As Any Ptr = GetControl(FSelControl)
			Dim As SymbolsType Ptr st = Symbols(ParentCtrl)
			If st AndAlso st->ControlIsContainerFunc <> 0 AndAlso st->ReadPropertyFunc <> 0 Then
				If Not st->ControlIsContainerFunc(ParentCtrl) Then ParentCtrl = st->ReadPropertyFunc(ParentCtrl, "Parent")
			End If
			#ifdef __USE_GTK__
				Dim As PointerList Ptr Value = @CopyList
			#else
				#ifdef __USE_WIN32_COMPAT__
					'Web and Android: the copied controls stay in the clipboard of the program (Win32Compat.bi)
					If IsClipboardFormatAvailable(fformat) Then
				#else
					If Clipboard.HasFormat(fformat) Then
				#endif
					If ( OpenClipboard(NULL) ) Then
						'извлекаем данные из буфера 'Extract data from buffer
						Dim As HANDLE hData = GetClipboardData(fformat)
						Dim As UInteger Ptr buffer = Cast(UInteger Ptr, GlobalLock( hData ))
						GlobalUnlock( hData )
						CloseClipboard()
						Dim As PointerList Ptr Value = Cast(Any Ptr, *buffer)
			#endif
					'If ReadPropertyFunc <> 0 AndAlso ComponentGetBoundsSub <> 0 Then
					SelectedControls.Clear
					For j As Integer = 0 To Value->Count - 1
						If FSelControl Then AddPasteControls Value->Item(j), Value->Object(j), ParentCtrl, True
						MoveDots(SelectedControl)
						#ifndef __USE_GTK__
							LockWindowUpdate(0)
						#endif
					Next
					#ifndef __USE_GTK__
					End If
				End If
					#endif
			'if OnModified then OnModified(this, GetControl(hDlg))
			'FSelControl = FDialog
		End If
	End Sub
	
	Sub Designer.DuplicateControl()
		CopyControl
		PasteControl
	End Sub
	
	Sub Designer.InsertReportBand(BandType As Integer)
		If DesignControl = 0 Then Exit Sub
		Dim As SymbolsType Ptr st = Symbols("ReportBand")
		If st = 0 Then Exit Sub 'this build's Symbols table doesn't know ReportBand - Report.bi's
		'DLL wasn't loaded/registered, so there is nothing to insert
		
		FClass = "ReportBand"
		FName  = "ReportBand"
		If OnInsertingControl Then OnInsertingControl(This, "ReportBand", FName)
		
		'Placeholder bounds only - ReportBand.Move (see Report.bas) clamps Left/Width to the
		'surface's full width and ReportBand.RestackBands slots it into its correct Top the
		'moment SetBounds/Move runs during creation, exactly like dragging one off the toolbox.
		Dim As Any Ptr NewBand = This.CreateControl("ReportBand", FName, FName, DesignControl, 0, 0, 50, 24)
		If NewBand = 0 Then Exit Sub
		
		If st->WritePropertyFunc Then
			Dim As Integer iBandType = BandType
			st->WritePropertyFunc(NewBand, "BandType", @iBandType)
		End If
		
		SelectedControls.Clear
		#ifdef __USE_GTK__
			MoveDots(NewBand)
		#else
			MoveDots(NewBand)
		#endif
		If OnInsertControl Then OnInsertControl(This, "ReportBand", SelectedControl, 0, 0, 0, 0, 50, 24)
		If Parent Then Parent->Repaint
	End Sub
	
	#ifndef __USE_GTK__
		Sub Designer.UnHookControl(Control As HWND)
			If Control AndAlso IsWindow(Control) Then
				If GetWindowLongPtr(Control, GWLP_WNDPROC) = @HookChildProc Then
					SetWindowLongPtr(Control, GWLP_WNDPROC, CInt(GetProp(Control, "@@@Proc")))
					RemoveProp(Control, "@@@Designer")
					RemoveProp(Control, "@@@Proc")
				End If
				GetChilds(Control)
				For i As Integer = 0 To FChilds.Count - 1
					If GetWindowLongPtr(FChilds.Child[i], GWLP_WNDPROC) = @HookChildProc Then
						SetWindowLongPtr(FChilds.Child[i], GWLP_WNDPROC, CInt(GetProp(FChilds.Child[i], "@@@Proc")))
						RemoveProp(FChilds.Child[i], "@@@Designer")
						RemoveProp(FChilds.Child[i], "@@@Proc")
					End If
				Next
			End If
		End Sub
	#endif
	
	#if defined(__USE_GTK__) AndAlso Not defined(__USE_GTK4__)
		Type DesignerHookData
			Des As Designer Ptr
			Ctrl As Any Ptr
			Proc As Any Ptr
		End Type

		'GTK3/GTK2 deliver a click to the deepest widget with a window: the inner widgets of a control
		'(e.g. the toggle button of a ComboBox) handle it themselves and the designer never sees it -
		'the control could not be selected, dragged or double clicked. So they all get the hook.
		Private Sub DesignerHookInnerWidget(widget As GtkWidget Ptr, user_data As gpointer)
			Dim As DesignerHookData Ptr pData = user_data
			Dim As Any Ptr Owner = g_object_get_data(G_OBJECT(widget), "@@@Control2")
			'A control placed into a container control is hooked by itself
			If Owner <> 0 AndAlso Owner <> pData->Ctrl Then Exit Sub
			If g_object_get_data(G_OBJECT(widget), "@@@DesignerHook") = 0 Then
				g_object_set_data(G_OBJECT(widget), "@@@DesignerHook", pData->Des)
				g_signal_connect(widget, "event", G_CALLBACK(pData->Proc), pData->Des)
			End If
			If GTK_IS_CONTAINER(widget) Then gtk_container_forall(GTK_CONTAINER(widget), Cast(GtkCallback, @DesignerHookInnerWidget), pData)
		End Sub
	#endif

	#ifdef __USE_GTK__
		Sub Designer.HookControl(Control As GtkWidget Ptr)
	#else
		Sub Designer.HookControl(Control As HWND)
	#endif
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(Control) Then
				#ifdef __USE_GTK4__
					' Before the handlers of the control (e.g. the click gesture of a button), like the "event" signal of GTK3
					gtk4compat_signal_connect_capture(Control, "event", G_CALLBACK(@HookChildProc), @This)
					If GTK_IS_BIN(Control) AndAlso gtk_bin_get_child(GTK_BIN(Control)) <> 0 Then
						gtk4compat_signal_connect_capture(gtk_bin_get_child(GTK_BIN(Control)), "event", G_CALLBACK(@HookChildProc), @This)
					End If
				#else
					If g_object_get_data(G_OBJECT(Control), "@@@DesignerHook") = 0 Then
						g_object_set_data(G_OBJECT(Control), "@@@DesignerHook", @This)
						g_signal_connect(Control, "event", G_CALLBACK(@HookChildProc), @This)
					End If
					Dim As DesignerHookData HookData = Type(@This, g_object_get_data(G_OBJECT(Control), "@@@Control2"), @HookChildProc)
					If GTK_IS_BIN(Control) AndAlso gtk_bin_get_child(GTK_BIN(Control)) <> 0 Then
						Dim As GtkWidget Ptr BinChild = gtk_bin_get_child(GTK_BIN(Control))
						If HookData.Ctrl = 0 Then HookData.Ctrl = g_object_get_data(G_OBJECT(BinChild), "@@@Control2")
						If g_object_get_data(G_OBJECT(BinChild), "@@@DesignerHook") = 0 Then
							g_object_set_data(G_OBJECT(BinChild), "@@@DesignerHook", @This)
							g_signal_connect(BinChild, "event", G_CALLBACK(@HookChildProc), @This)
						End If
					End If
					If GTK_IS_CONTAINER(Control) Then gtk_container_forall(GTK_CONTAINER(Control), Cast(GtkCallback, @DesignerHookInnerWidget), @HookData)
				#endif
				#ifndef __USE_GTK2__
					#ifdef __USE_GTK4__
						gtk_widget_add_tick_callback(Control, Cast(GtkTickCallback, @HookChildTick), @This, NULL)
					#else
						g_signal_connect_after(Control, "draw", G_CALLBACK(@HookChildDraw), @This)
					#endif
				#endif
			End If
		#else
			If IsWindow(Control) Then
				SetProp(Control, "@@@Designer", @This)
				If GetWindowLongPtr(Control, GWLP_WNDPROC) <> @HookChildProc Then
					SetProp(Control, "@@@Proc", Cast(WNDPROC, SetWindowLongPtr(Control, GWLP_WNDPROC, CInt(@HookChildProc))))
				End If
			End If
			GetChilds(Control)
			For i As Integer = 0 To FChilds.Count - 1
				SetProp(FChilds.Child[i], "@@@Designer", @This)
				'SetWindowLongPtr(FChilds.Child[i], GWLP_USERDATA, CInt(GetControl(Control)))
				If GetProp(FChilds.Child[i], "MFFControl") = 0 Then SetProp(FChilds.Child[i], "MFFControl", GetControl(Control))
				If GetWindowLongPtr(FChilds.Child[i], GWLP_WNDPROC) <> @HookChildProc Then
					SetProp(FChilds.Child[i], "@@@Proc", Cast(WNDPROC, SetWindowLongPtr(FChilds.Child[i], GWLP_WNDPROC, CInt(@HookChildProc))))
				End If
			Next
		#endif
	End Sub
	
	Function Designer.CreateControl(AClassName As String, ByRef AName As WString, ByRef AText As WString, AParent As Any Ptr, x As Integer, y As Integer, cx As Integer, cy As Integer, bNotHook As Boolean = False) As Any Ptr
		#ifndef __FB_JS__ 'WebAssembly has no computed gotos (fb_ErrorSetHandler)
			On Error Goto ErrorHandler
		#endif
		If LCase(AClassName) = "report" Then
			Return This.CreateReportControl(AClassName, AName, AText, AParent, x, y, cx, cy, bNotHook)
		End If
		Dim As SymbolsType Ptr st = Symbols(AClassName)
		Ctrl = 0
		FSelControl = 0
		#ifdef __USE_GTK__
			Dim As GtkWidget Ptr EventBox
		#else
			Dim As HWND ParentHandle
		#endif
		If st Then
			If st->CreateControlFunc <> 0 Then
				ChDir GetFolderName(st->Path)
				'If AClassName = "RichTextBox" Then
				'	Ctrl = New RichTextBox
				'	With *Cast(RichTextBox Ptr, Ctrl)
				'		.Name = AName
				'		.Text = AText
				'		.Left = x
				'		.Top = y
				'		.Width = IIf(cx, cx, 50)
				'		.Height = IIf(cy, cy, 50)
				'		.Parent = AParent
				'	End With
				'Else
				Ctrl = st->CreateControlFunc(AClassName, _
				AName, _
				AText, _
				x, _
				y, _
				IIf(cx, cx, 50), _
				IIf(cy, cy, 50), _
				AParent)
				'End If
				If Ctrl Then
					Objects.Add Ctrl
					CtrlSymbols.Add Ctrl, st
					Components.Add Ctrl
					Controls.Add Ctrl
					SelectedControl = Ctrl
					If st->WritePropertyFunc Then
						Dim As Boolean bTrue = True
						st->WritePropertyFunc(Ctrl, "DesignMode", @bTrue)
						st->WritePropertyFunc(Ctrl, "ControlDesigner", @This)
						#ifdef __USE_GTK__
							
						#else
							
						#endif
					End If
					If st->ReadPropertyFunc Then
						#ifdef __USE_GTK__
							'g_signal_connect(layoutwidget, "event", G_CALLBACK(@HookChildProc), Ctrl)
							Dim As GtkWidget Ptr hHandle = st->ReadPropertyFunc(Ctrl, "Widget")
							EventBox = st->ReadPropertyFunc(Ctrl, "EventBoxWidget")
							If hHandle <> 0 Then FSelControl = hHandle
						#else
							Dim As HWND Ptr hHandle = st->ReadPropertyFunc(Ctrl, "Handle")
							If AParent <> 0 Then ParentHandle = *Cast(HWND Ptr, st->ReadPropertyFunc(AParent, "Handle"))
							If hHandle <> 0 Then FSelControl = *hHandle
						#endif
					End If
				Else
					
				End If
			End If
		End If
		SelectedClass = ""
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(FSelControl) Then
				If Not bNotHook Then
					If EventBox Then
						HookControl(EventBox)
					Else
						HookControl(FSelControl)
					End If
					'AName = iif(AName="", AName = AClassName & ...)
					'SetProp(Control, "Name", ...)
					'possibly using in propertylist inspector
				End If
			End If
		#else
			If IsWindow(FSelControl) Then
				If Not bNotHook Then
					If GetParent(FSelControl) <> ParentHandle Then
						HookControl(GetParent(FSelControl))
					Else
						HookControl(FSelControl)
					End If
					'AName = iif(AName="", AName = AClassName & ...)
					'SetProp(Control, "Name", ...)
					'possibly using in propertylist inspector
					Select Case GetClassNameOf(FSelControl)
					Case "ToolBar", "ToolPalette", "Report"
						RedrawWindow FSelControl, 0, 0, RDW_INVALIDATE
						UpdateWindow FSelControl
					End Select
				End If
			End If
		#endif
		'DyLibFree(MFF)
		Return Ctrl
		Exit Function
		ErrorHandler:
		MsgBox ErrDescription(Err) & " (" & Err & ") " & _
		"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
		"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
		"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
	End Function
	
	Function Designer.CreateReportControl(AClassName As String, ByRef AName As WString, ByRef AText As WString, AParent As Any Ptr, x As Integer, y As Integer, cx As Integer, cy As Integer, bNotHook As Boolean = False) As Any Ptr
		#ifndef __FB_JS__ 'WebAssembly has no computed gotos (fb_ErrorSetHandler)
			On Error Goto ErrorHandler
		#endif
		Dim As SymbolsType Ptr st = Symbols(AClassName)
		Ctrl = 0
		FSelControl = 0
		#ifdef __USE_GTK__
			Dim As GtkWidget Ptr EventBox
		#else
			Dim As HWND ParentHandle
		#endif
		If st Then
			If st->CreateReportControlFunc <> 0 Then
				ChDir GetFolderName(st->Path)
				'If AClassName = "RichTextBox" Then
				'	Ctrl = New RichTextBox
				'	With *Cast(RichTextBox Ptr, Ctrl)
				'		.Name = AName
				'		.Text = AText
				'		.Left = x
				'		.Top = y
				'		.Width = IIf(cx, cx, 50)
				'		.Height = IIf(cy, cy, 50)
				'		.Parent = AParent
				'	End With
				'Else
				Ctrl = st->CreateReportControlFunc(AClassName, _
				AName, _
				AText, _
				x, _
				y, _
				IIf(cx, cx, 50), _
				IIf(cy, cy, 50), _
				AParent)
				'End If
				If Ctrl Then
					Objects.Add Ctrl
					CtrlSymbols.Add Ctrl, st
					Components.Add Ctrl
					Controls.Add Ctrl
					SelectedControl = Ctrl
					If st->WritePropertyFunc Then
						Dim As Boolean bTrue = True
						If LCase(AClassName) = "report" AndAlso AParent <> 0 Then
							#ifdef __USE_GTK__
								Dim As GtkWidget Ptr hostWidget = st->ReadPropertyFunc(AParent, "Widget")
								st->WritePropertyFunc(Ctrl, "ParentWidget", hostWidget)
							#else
								Dim As HWND Ptr hostHandle = st->ReadPropertyFunc(AParent, "Handle")
								If hostHandle <> 0 Then
									ParentHandle = *hostHandle
									st->WritePropertyFunc(Ctrl, "ParentHandle", @ParentHandle)
								End If
							#endif
						End If
						st->WritePropertyFunc(Ctrl, "DesignMode", @bTrue)
						st->WritePropertyFunc(Ctrl, "ControlDesigner", @This)
						#ifdef __USE_GTK__
							
						#else
							
						#endif
					End If
					If st->ReadPropertyFunc Then
						#ifdef __USE_GTK__
							'g_signal_connect(layoutwidget, "event", G_CALLBACK(@HookChildProc), Ctrl)
							Dim As GtkWidget Ptr hHandle = st->ReadPropertyFunc(Ctrl, "Widget")
							EventBox = st->ReadPropertyFunc(Ctrl, "EventBoxWidget")
							If hHandle <> 0 Then FSelControl = hHandle
						#else
							Dim As HWND Ptr hHandle = st->ReadPropertyFunc(Ctrl, "Handle")
							Dim As Any Ptr BandParent
							If LCase(AClassName) <> "report" Then
								If AParent <> 0 Then BandParent = st->ReadPropertyFunc(AParent, "Parent")
								If BandParent <> 0 Then ParentHandle = *Cast(HWND Ptr, st->ReadPropertyFunc(BandParent, "Handle"))
							End If
							If hHandle <> 0 Then FSelControl = *hHandle
						#endif
					End If
				Else
					
				End If
			End If
		End If
		SelectedClass = ""
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(FSelControl) Then
				If Not bNotHook Then
					If EventBox Then
						HookControl(EventBox)
					Else
						HookControl(FSelControl)
					End If
					'AName = iif(AName="", AName = AClassName & ...)
					'SetProp(Control, "Name", ...)
					'possibly using in propertylist inspector
				End If
			End If
		#else
			If IsWindow(FSelControl) Then
				If Not bNotHook Then
					HookControl(FSelControl)
				End If
			End If
		#endif
		'DyLibFree(MFF)
		Return Ctrl
		Exit Function
		ErrorHandler:
		MsgBox ErrDescription(Err) & " (" & Err & ") " & _
		"in line " & Erl() & " (Handler line: " & __LINE__ & ") " & _
		"in function " & ZGet(Erfn()) & " (Handler function: " & __FUNCTION__ & ") " & _
		"in module " & ZGet(Ermn()) & " (Handler file: " & __FILE__ & ") "
	End Function
	
	#ifdef __USE_GTK__
		Function DrawComponentBorder(widget As GtkWidget Ptr, cr As cairo_t Ptr, data1 As Any Ptr) As Boolean
			#ifndef __USE_GTK2__
				Dim As Integer AllocatedWidth = gtk_widget_get_allocated_width(widget), AllocatedHeight = gtk_widget_get_allocated_height(widget)
			#else
				Dim As Integer AllocatedWidth = widget->allocation.width, AllocatedHeight = widget->allocation.height
			#endif
			.cairo_rectangle(cr, 0.0, 0.0, AllocatedWidth, AllocatedHeight)
			cairo_set_source_rgb(cr, 173 / 255.0, 173 / 255.0, 173 / 255.0)
			cairo_stroke(cr)
			Return False
		End Function
		
		Function ComponentExposeEvent(widget As GtkWidget Ptr, Event As GdkEventExpose Ptr, data1 As Any Ptr) As Boolean
			#ifdef __USE_GTK4__
				Dim As cairo_t Ptr cr = gdk_cairo_create(NULL)
			#else
				Dim As cairo_t Ptr cr = gdk_cairo_create(Event->window)
			#endif
			DrawComponentBorder(widget, cr, data1)
			cairo_destroy(cr)
			Return False
		End Function
	#endif
	
	Function Designer.Symbols(Ctrl As Any Ptr) As SymbolsType Ptr
		If Ctrl = 0 Then Return 0
		If Ctrl = OldCtrl Then Return OldCtrlSymbols
		Var Idx = 0
		If CtrlSymbols.Contains(Ctrl, Idx) Then
			OldCtrlSymbols = CtrlSymbols.Object(Idx)
			OldCtrl = Ctrl
			Return OldCtrlSymbols
		End If
		OldCtrlSymbols = 0
		OldCtrl = Ctrl
		Return 0
	End Function
	
	Function Designer.SymbolsReadProperty(Ctrl As Any Ptr) As SymbolsType Ptr
		Dim As SymbolsType Ptr st = Symbols(Ctrl)
		If st AndAlso st->ReadPropertyFunc Then Return st Else Return 0
	End Function
	
	Function Designer.SymbolsWriteProperty(Ctrl As Any Ptr) As SymbolsType Ptr
		Dim As SymbolsType Ptr st = Symbols(Ctrl)
		If st AndAlso st->WritePropertyFunc Then Return st Else Return 0
	End Function
	
	Function Designer.Symbols(AClassName As String) As SymbolsType Ptr
		If OldClassName = AClassName Then Return OldSymbols
		Var Idx = 0
		If Comps.Contains(AClassName, , , , Idx) Then
			Dim As TypeElement Ptr te = Comps.Object(Idx)
			If te <> 0 AndAlso te->Tag <> 0 Then
				If OldLibrary = te->Tag Then Return OldSymbols
				If FLibs.Contains(te->Tag, Idx) Then
					OldClassName = AClassName
					OldLibrary = te->Tag
					OldSymbols = FSymbols.Item(Idx)
					Return OldSymbols
				Else
					Dim As Library Ptr CtlLib = te->Tag
					Var st = _New(SymbolsType)
					#ifdef __USE_WIN32_COMPAT__
						'Only the controls of MyFbFramework (the ones of the program): another library has no procedures
						st->Handle = IIf(InStr(LCase(CtlLib->Path), "mff"), Cast(Any Ptr, 1), 0)
					#else
						st->Handle = DyLibLoad(GetFullPath(CtlLib->Path))
					#endif
					st->Path = GetFullPath(CtlLib->Path)
					st->CreateControlFunc = DesignerSymbol(st->Handle, "CreateControl")
					st->CreateReportControlFunc = DesignerSymbol(st->Handle, "CreateReportControl")
					st->CreateComponentFunc = DesignerSymbol(st->Handle, "CreateComponent")
					st->ReadPropertyFunc = DesignerSymbol(st->Handle, "ReadProperty")
					st->WritePropertyFunc = DesignerSymbol(st->Handle, "WriteProperty")
					st->DeleteComponentFunc = DesignerSymbol(st->Handle, "DeleteComponent")
					st->DeleteAllObjectsFunc = DesignerSymbol(st->Handle, "DeleteAllObjects")
					st->RemoveControlSub = DesignerSymbol(st->Handle, "RemoveControl")
					st->ControlByIndexFunc = DesignerSymbol(st->Handle, "ControlByIndex")
					st->Q_ComponentFunc = DesignerSymbol(st->Handle, "Q_Component")
					st->ComponentGetBoundsSub = DesignerSymbol(st->Handle, "ComponentGetBounds")
					st->ComponentSetBoundsSub = DesignerSymbol(st->Handle, "ComponentSetBounds")
					st->ControlIsContainerFunc = DesignerSymbol(st->Handle, "ControlIsContainer")
					st->IsControlFunc = DesignerSymbol(st->Handle, "IsControl")
					st->IsReportControlFunc = DesignerSymbol(st->Handle, "IsReportControl")
					st->IsComponentFunc = DesignerSymbol(st->Handle, "IsComponent")
					st->ControlSetFocusSub = DesignerSymbol(st->Handle, "ControlSetFocus")
					st->ControlFreeWndSub = DesignerSymbol(st->Handle, "ControlFreeWnd")
					st->ControlRepaintSub = DesignerSymbol(st->Handle, "ControlRepaint")
					st->ToStringFunc = DesignerSymbol(st->Handle, "ToString")
					st->CreateObjectFunc = DesignerSymbol(st->Handle, "CreateObject")
					st->ObjectDeleteFunc = DesignerSymbol(st->Handle, "ObjectDelete")
					st->MenuByIndexFunc = DesignerSymbol(st->Handle, "MenuByIndex")
					st->MenuItemByIndexFunc = DesignerSymbol(st->Handle, "MenuItemByIndex")
					st->MenuFindByCommandFunc = DesignerSymbol(st->Handle, "MenuFindByCommand")
					st->MenuRemoveSub = DesignerSymbol(st->Handle, "MenuRemove")
					st->MenuItemRemoveSub = DesignerSymbol(st->Handle, "MenuItemRemove")
					st->ToolBarButtonByIndexFunc = DesignerSymbol(st->Handle, "ToolBarButtonByIndex")
					st->ToolBarRemoveButtonSub = DesignerSymbol(st->Handle, "ToolBarRemoveButton")
					st->StatusBarPanelByIndexFunc = DesignerSymbol(st->Handle, "StatusBarPanelByIndex")
					st->StatusBarRemovePanelSub = DesignerSymbol(st->Handle, "StatusBarRemovePanel")
					st->RemoveReportBandSub = DesignerSymbol(st->Handle, "RemoveReportBand")
					st->ReportBandByIndexFunc = DesignerSymbol(st->Handle, "ReportBandByIndex")
					st->GraphicTypeLoadFromFileFunc = DesignerSymbol(st->Handle, "GraphicTypeLoadFromFile")
					st->BitmapTypeLoadFromFileFunc = DesignerSymbol(st->Handle, "BitmapTypeLoadFromFile")
					st->IconLoadFromFileFunc = DesignerSymbol(st->Handle, "IconLoadFromFile")
					st->CursorLoadFromFileFunc = DesignerSymbol(st->Handle, "CursorLoadFromFile")
					st->ImageListAddFromFileSub = DesignerSymbol(st->Handle, "ImageListAddFromFile")
					st->ImageListIndexOfFunc = DesignerSymbol(st->Handle, "ImageListIndexOf")
					st->ImageListClearSub = DesignerSymbol(st->Handle, "ImageListClear")
					FSymbols.Add st
					FLibs.Add CtlLib
					OldClassName = AClassName
					OldLibrary = CtlLib
					OldSymbols = st
					Return st
				End If
			End If
		End If
		OldClassName = AClassName
		OldLibrary = 0
		OldSymbols = 0
		Return 0
	End Function
	
	Function Designer.CreateComponent(AClassName As String, AName As String, AParent As Any Ptr, x As Integer, y As Integer, bNotHook As Boolean = False) As Any Ptr
		Dim As SymbolsType Ptr st = Symbols(AClassName)
		Dim As Any Ptr Cpnt
		#ifndef __USE_GTK__
			FSelControl = 0
		#endif
		If st Then
			If st->CreateComponentFunc <> 0 Then
				ChDir GetFolderName(st->Path)
				Cpnt = st->CreateComponentFunc(AClassName, AName, x, y, AParent)
				If Cpnt Then
					Objects.Add Cpnt
					Components.Add Cpnt
					CtrlSymbols.Add Cpnt, st
					SelectedControl = Cpnt
					If st->WritePropertyFunc Then
						Dim As Boolean bTrue = True
						st->WritePropertyFunc(Cpnt, "DesignMode", @bTrue)
						Dim As BitmapType pBitmap
						#ifdef __USE_GTK__
							'The folder of the library is current here (ChDir above): MFFPath is relative to the IDE, the
							'icons are in the resources folder next to the library
							Dim As UString IconFile = GetFolderName(st->Path) & "resources/" & AClassName & ".png"
							If Dir(IconFile) = "" Then
								IconFile = *MFFPath & "/resources/" & AClassName & ".png"
								If InStr(IconFile, ":") = 0 AndAlso Not StartsWith(IconFile, "/") Then IconFile = ExePath & "/" & IconFile
							End If
							pBitmap.LoadFromFile(IconFile)
							Dim As GtkWidget Ptr Result
							Dim As Integer FWidth = 16, FHeight = 16
							Dim As SymbolsType Ptr stParentCtrl = Symbols(AParent)
							If AParent <> 0 AndAlso stParentCtrl <> 0 Then Result = stParentCtrl->ReadPropertyFunc(AParent, "layoutwidget")
							FSelControl = gtk_image_new()
							st->WritePropertyFunc(Cpnt, "widget", FSelControl)
							gtk_image_set_from_pixbuf(GTK_IMAGE(FSelControl), pBitmap.Handle)
							gtk_widget_set_size_request(FSelControl, 16, 16)
							#ifndef __USE_GTK2__
								#ifdef __USE_GTK4__
									gtk4compat_signal_connect(FSelControl, "draw", G_CALLBACK(@DrawComponentBorder), @This)
								#else
									g_signal_connect(FSelControl, "draw", G_CALLBACK(@DrawComponentBorder), @This)
								#endif
							#else
								g_signal_connect(FSelControl, "expose-event", G_CALLBACK(@ComponentExposeEvent), @This)
							#endif
							'							ComponentSetBoundsSub()
							'							WritePropertyFunc(Cpnt, "Left", @x)
							'							WritePropertyFunc(Cpnt, "Top", @y)
							'							WritePropertyFunc(Cpnt, "Width", @FWidth)
							'							WritePropertyFunc(Cpnt, "Height", @FHeight)
							'The library sets Parent before the widget of the component is given (it was not put into the layout:
							'only the dots of the selection were seen), so the image is put into the layout of the parent here
							If GTK_IS_WIDGET(FSelControl) AndAlso gtk_widget_get_parent(FSelControl) = 0 Then
								If AParent = 0 OrElse Result = 0 Then
									Dim As SymbolsType Ptr stDesignControl = Symbols(DesignControl)
									If stDesignControl <> 0 AndAlso stDesignControl->ReadPropertyFunc <> 0 Then Result = stDesignControl->ReadPropertyFunc(DesignControl, "layoutwidget")
								End If
								If Result <> 0 AndAlso GTK_IS_LAYOUT(Result) Then gtk_layout_put(GTK_LAYOUT(Result), FSelControl, ScaleX(x), ScaleY(y))
							End If
							gtk_widget_show_all(FSelControl)
						#else
							If st->ReadPropertyFunc Then
								pBitmap.LoadFromResourceName(AClassName, st->Handle)
								Dim As HWND Ptr Result
								If AParent <> 0 Then Result = Cast(HWND Ptr, st->ReadPropertyFunc(AParent, "Handle"))
								If AParent = 0 OrElse Result = 0 OrElse *Result = 0 Then
									FSelControl = CreateWindowExW(0, "Button", @"", WS_CHILD Or BS_BITMAP, ScaleX(x), ScaleY(y), ScaleX(16), ScaleY(16), *Cast(HWND Ptr, st->ReadPropertyFunc(DesignControl, "Handle")), Cast(HMENU, 1000), Instance, Cpnt)
								Else
									FSelControl = CreateWindowExW(0, "Button", @"", WS_CHILD Or BS_BITMAP, ScaleX(x), ScaleY(y), ScaleX(16), ScaleY(16), *Result, Cast(HMENU, 1000), Instance, Cpnt)
								End If
								st->WritePropertyFunc(Cpnt, "Handle", @FSelControl)
								SetWindowLongPtr(FSelControl, GWLP_USERDATA, CInt(Cpnt))
								SetProp(FSelControl, "MFFControl", Cpnt)
								SendMessage(FSelControl, BM_SETIMAGE, 0, Cast(LPARAM, pBitmap.Handle))
								ShowWindow(FSelControl, SW_SHOWNORMAL)
							End If
						#endif
					End If
				End If
			End If
		End If
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(FSelControl) Then
				If Not bNotHook Then
					HookControl(FSelControl)
					'AName = iif(AName="", AName = AClassName & ...)
					'SetProp(Control, "Name", ...)
					'possibly using in propertylist inspector
				End If
			End If
		#else
			If IsWindow(FSelControl) Then
				If Not bNotHook Then
					HookControl(FSelControl)
					'AName = iif(AName="", AName = AClassName & ...)
					'SetProp(Control, "Name", ...)
					'possibly using in propertylist inspector
				End If
			End If
		#endif
		SelectedClass = ""
		Return Cpnt
	End Function
	
	Function Designer.CreateObject(AClassName As String) As Any Ptr
		Dim As SymbolsType Ptr st = Symbols(AClassName)
		Dim As Any Ptr Obj
		If st Then
			If st->CreateObjectFunc <> 0 Then
				ChDir GetFolderName(st->Path)
				Obj = st->CreateObjectFunc(AClassName)
				If Obj Then
					Objects.Add Obj
					CtrlSymbols.Add Obj, st
				End If
			End If
		End If
		Return Obj
	End Function
	
	Sub Designer.UpdateGrid
		#ifndef __USE_GTK__
			InvalidateRect(FDialog, 0, True)
		#endif
	End Sub
	
	Sub Designer.DrawTopMenu()
		#ifndef __USE_GTK__
			Dim As HDC FHDc
			Dim As ..Rect R
			Dim As PAINTSTRUCT Ps
			FHDc = BeginPaint(TopMenu->Handle, @Ps)
			Dim As HPEN Pen = CreatePen(PS_SOLID, 0, BGR(255, 255, 255))
			Dim As HPEN PrevPen = SelectObject(FHDc, Pen)
			Dim As HBRUSH Brush = CreateSolidBrush(BGR(255, 255, 255))
			Dim As HBRUSH PrevBrush = SelectObject(FHDc, Brush)
			Dim Sz As ..Size
			GetClientRect(TopMenu->Handle, @R)
			Dim As SymbolsType Ptr st = Symbols(DesignControl)
			If st AndAlso st->ReadPropertyFunc Then
				Dim As Any Ptr CurrentMenu = st->ReadPropertyFunc(DesignControl, "Menu")
				If CurrentMenu <> 0 Then
					RectsCount = 0
					SelectObject(FHDc, TopMenu->Font.Handle)
					Rectangle FHDc, 0, 0, ScaleX(TopMenu->Width), ScaleY(TopMenu->Height)
					DeleteObject(Pen)
					DeleteObject(Brush)
					Dim As SymbolsType Ptr st = Symbols(CurrentMenu)
					If st AndAlso st->ReadPropertyFunc AndAlso st->MenuByIndexFunc Then
						For i As Integer = 0 To QInteger(st->ReadPropertyFunc(CurrentMenu, "Count")) - 1
							RectsCount += 1
							ReDim Preserve Ctrls(RectsCount)
							ReDim Preserve Rects(RectsCount)
							Ctrls(RectsCount) = st->MenuByIndexFunc(CurrentMenu, i)
							If RectsCount = 1 Then
								Rects(RectsCount).Left = 0
							Else
								Rects(RectsCount).Left = Rects(RectsCount - 1).Right
							End If
							Rects(RectsCount).Top = 0
							GetTextExtentPoint32(FHDc, st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"), Len(QWString(st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"))), @Sz)
							Rects(RectsCount).Right = Rects(RectsCount).Left + UnScaleX(Sz.cx + 16)
							Rects(RectsCount).Bottom = Rects(RectsCount).Top + UnScaleY(Sz.cy + 6)
							If RectsCount = ActiveRect Then
								Pen = CreatePen(PS_SOLID, 0, BGR(153, 209, 255))
								Brush = CreateSolidBrush(BGR(204, 232, 255))
								SelectObject(FHDc, Pen)
								SelectObject(FHDc, Brush)
								Rectangle FHDc, ScaleX(Rects(RectsCount).Left), 0, ScaleX(Rects(RectsCount).Right), ScaleY(TopMenu->Height)
								DeleteObject(Pen)
								DeleteObject(Brush)
							ElseIf RectsCount = MouseRect Then
								Pen = CreatePen(PS_SOLID, 0, BGR(204, 232, 255))
								Brush = CreateSolidBrush(BGR(229, 243, 255))
								SelectObject(FHDc, Pen)
								SelectObject(FHDc, Brush)
								Rectangle FHDc, ScaleX(Rects(RectsCount).Left), 0, ScaleX(Rects(RectsCount).Right), ScaleY(TopMenu->Height)
								DeleteObject(Pen)
								DeleteObject(Brush)
							End If
							SetBkMode(FHDc, TRANSPARENT)
							SetTextColor(FHDc, IIf(QBoolean(st->ReadPropertyFunc(Ctrls(RectsCount), "Enabled")), BGR(0, 0, 0), BGR(109, 109, 109)))
							If QWString(st->ReadPropertyFunc(Ctrls(RectsCount), "Caption")) = "-" Then
								.TextOut(FHDc, ScaleX(Rects(RectsCount).Left) + 8, ScaleY(Rects(RectsCount).Top + 3), @"|", 1)
							Else
								.TextOut(FHDc, ScaleX(Rects(RectsCount).Left) + 8, ScaleY(Rects(RectsCount).Top + 3), st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"), Len(QWString(st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"))))
							End If
							SetBkMode(FHDc, OPAQUE)
							'.TextOut Rects(RectsCount).Left + 5, Rects(RectsCount).Top + 3, QWString(Des->ReadPropertyFunc(Ctrls(RectsCount), "Caption")), BGR(0, 0, 0), -1
						Next i
					End If
				End If
			End If
			SelectObject(FHDc, PrevPen)
			SelectObject(FHDc, PrevBrush)
			EndPaint TopMenu->Handle, @Ps
		#endif
	End Sub
	
	Sub Designer.DrawToolBar(Handle As Any Ptr)
		#ifndef __USE_GTK__
			Dim As HDC FHDc
			Dim As ..Rect R
			Dim As PAINTSTRUCT Ps
			FHDc = BeginPaint(Handle, @Ps)
			Dim As HPEN Pen = CreatePen(PS_SOLID, 0, GetSysColor(COLOR_BTNFACE))
			Dim As HPEN PrevPen = SelectObject(FHDc, Pen)
			Dim As HBRUSH Brush = CreateSolidBrush(GetSysColor(COLOR_BTNFACE))
			Dim As HBRUSH PrevBrush = SelectObject(FHDc, Brush)
			Dim Sz As ..Size
			Dim As Any Ptr ImagesList
			Dim As Any Ptr ImagesListHandle
			GetClientRect(Handle, @R)
			Dim As Any Ptr Ctrl = GetControl(Handle)
			If Ctrl <> 0 Then
				Dim Rects(Any) As ..Rect
				Dim Ctrls(Any) As Any Ptr
				Dim As Integer RectsCount, BitmapWidth, BitmapHeight
				Dim As Boolean IsToolBarList
				Dim As SymbolsType Ptr st = Symbols(Ctrl)
				If st AndAlso st->ReadPropertyFunc AndAlso st->ToolBarButtonByIndexFunc Then
					BitmapWidth = QInteger(st->ReadPropertyFunc(Ctrl, "BitmapWidth"))
					BitmapHeight = QInteger(st->ReadPropertyFunc(Ctrl, "BitmapHeight"))
					IsToolBarList = QBoolean(st->ReadPropertyFunc(Ctrl, "List"))
					ImagesList = st->ReadPropertyFunc(Ctrl, "ImagesList")
					If ImagesList <> 0 Then ImagesListHandle = st->ReadPropertyFunc(ImagesList, "ImageListHandle")
					RectsCount = 0
					SelectObject(FHDc, TopMenu->Font.Handle)
					Rectangle FHDc, 0, 0, R.Right - R.Left, R.Bottom - R.Top
					DeleteObject(Pen)
					DeleteObject(Brush)
					For i As Integer = 0 To QInteger(st->ReadPropertyFunc(Ctrl, "ButtonsCount")) - 1
						RectsCount += 1
						ReDim Preserve Rects(RectsCount)
						ReDim Preserve Ctrls(RectsCount)
						Ctrls(RectsCount) = st->ToolBarButtonByIndexFunc(Ctrl, i)
						If RectsCount = 1 Then
							Rects(RectsCount).Left = 0
						Else
							Rects(RectsCount).Left = Rects(RectsCount - 1).Right + 1
						End If
						Rects(RectsCount).Top = 0
						Rects(RectsCount).Right = Rects(RectsCount).Left + QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "Width"))
						Rects(RectsCount).Bottom = Rects(RectsCount).Top + QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "Height")) - 1
						'					If RectsCount = ActiveRect Then
						'						.Pen.Color = BGR(0, 120, 215)
						'						.Brush.Color = BGR(174, 215, 247)
						'						.Rectangle Rects(RectsCount)
						'					End If
						If ImagesListHandle <> 0 Then
							Dim As UString ImageKey = WGet(st->ReadPropertyFunc(Ctrls(RectsCount), "ImageKey"))
							Dim As Integer ImageIndex = QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "ImageIndex"))
							If ImageKey <> "" Then
								Dim As SymbolsType Ptr st = Symbols(ImagesList)
								If st AndAlso st->ImageListIndexOfFunc Then ImageIndex = st->ImageListIndexOfFunc(ImagesList, ImageKey)
							End If
							If ImageIndex > -1 Then
								#ifdef __USE_GTK__
								#else
									ImageList_Draw(ImagesListHandle, ImageIndex, FHDc, ScaleX(Rects(RectsCount).Left + IIf(IsToolBarList, 3, (Rects(RectsCount).Right - Rects(RectsCount).Left - BitmapWidth - IIf(QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "Style")) = ToolButtonStyle.tbsDropDown, 15, 0) - IIf(QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "Style")) = ToolButtonStyle.tbsWholeDropdown, 10, 0)) / 2)), ScaleY(Rects(RectsCount).Top + IIf(Rects(RectsCount).Bottom - Rects(RectsCount).Top - 6 < BitmapHeight, 3, 3)), ILD_TRANSPARENT)
								#endif
							End If
						End If
						Select Case QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "Style"))
						Case ToolButtonStyle.tbsDropDown, ToolButtonStyle.tbsWholeDropdown
							Pen = CreatePen(PS_SOLID, 0, BGR(0, 0, 0))
							SelectObject(FHDc, Pen)
							Brush = CreateSolidBrush(BGR(0, 0, 0))
							SelectObject(FHDc, Brush)
							.MoveToEx FHDc, ScaleX(Rects(RectsCount).Right - 11), ScaleY(Rects(RectsCount).Top + Fix((Rects(RectsCount).Bottom - Rects(RectsCount).Top) / 2) - 1), 0
							.LineTo FHDc, ScaleX(Rects(RectsCount).Right - 5), ScaleY(Rects(RectsCount).Top + Fix((Rects(RectsCount).Bottom - Rects(RectsCount).Top) / 2) - 1)
							.LineTo FHDc, ScaleX(Rects(RectsCount).Right - 8), ScaleY(Rects(RectsCount).Top + Fix((Rects(RectsCount).Bottom - Rects(RectsCount).Top) / 2) + 2)
							.LineTo FHDc, ScaleX(Rects(RectsCount).Right - 11), ScaleY(Rects(RectsCount).Top + Fix((Rects(RectsCount).Bottom - Rects(RectsCount).Top) / 2) - 1)
							.ExtFloodFill FHDc, ScaleX(Rects(RectsCount).Right - 8), ScaleY(Rects(RectsCount).Top + Fix((Rects(RectsCount).Bottom - Rects(RectsCount).Top) / 2)), 0, FLOODFILLBORDER
							DeleteObject(Pen)
							DeleteObject(Brush)
						End Select
						GetTextExtentPoint32(FHDc, st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"), Len(QWString(st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"))), @Sz)
						SetBkMode(FHDc, TRANSPARENT)
						SetTextColor(FHDc, IIf(QBoolean(st->ReadPropertyFunc(Ctrls(RectsCount), "Enabled")), BGR(0, 0, 0), BGR(109, 109, 109)))
						If QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "Style")) = 7 Then
							Pen = CreatePen(PS_SOLID, 0, BGR(0, 0, 0))
							SelectObject(FHDc, Pen)
							.MoveToEx FHDc, ScaleX(Rects(RectsCount).Left + (Rects(RectsCount).Right - Rects(RectsCount).Left) / 2), ScaleY(Rects(RectsCount).Top + 5), 0
							.LineTo FHDc, ScaleX(Rects(RectsCount).Left + (Rects(RectsCount).Right - Rects(RectsCount).Left) / 2), ScaleY(Rects(RectsCount).Bottom)
							DeleteObject(Pen)
							Pen = CreatePen(PS_SOLID, 0, BGR(255, 255, 255))
							SelectObject(FHDc, Pen)
							.MoveToEx FHDc, ScaleX(Rects(RectsCount).Left + (Rects(RectsCount).Right - Rects(RectsCount).Left) / 2 + 1), ScaleY(Rects(RectsCount).Top + 5), 0
							.LineTo FHDc, ScaleX(Rects(RectsCount).Left + (Rects(RectsCount).Right - Rects(RectsCount).Left) / 2 + 1), ScaleY(Rects(RectsCount).Bottom)
							DeleteObject(Pen)
						Else
							.TextOut(FHDc, ScaleX(Rects(RectsCount).Left + IIf(IsToolBarList, BitmapWidth + 7, (Rects(RectsCount).Right - Rects(RectsCount).Left - UnScaleX(Sz.cx) - IIf(QInteger(st->ReadPropertyFunc(Ctrls(RectsCount), "Style")) = ToolButtonStyle.tbsDropDown, 15, 0)) / 2)), _
							ScaleY(IIf(IsToolBarList, Rects(RectsCount).Top + (Rects(RectsCount).Bottom - Rects(RectsCount).Top - UnScaleY(Sz.cy)) / 2, Rects(RectsCount).Bottom - UnScaleY(Sz.cy) - 6)), st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"), Len(QWString(st->ReadPropertyFunc(Ctrls(RectsCount), "Caption"))))
						End If
					Next i
				End If
			End If
			SelectObject(FHDc, PrevPen)
			SelectObject(FHDc, PrevBrush)
			EndPaint Handle, @Ps
		#endif
	End Sub
	
	'Draws a Report control's design-time chrome directly onto its own DC: a left-hand
	'band-name strip (Report Header/Page Header/Group Header/Body/Group Footer/Page Footer/
	'Report Footer, Xojo/Crystal-Reports "section list" style) plus a faint tint + hairline
	'behind each band's own area to its right - exactly the same visual DrawDesignSurface
	'used to draw from inside Report itself, just now painted by Designer instead (see
	'Report.ProcessMessage's WM_PAINT case for why: this avoids a paint-order race with
	'Designer's own background/grid repaint of the surrounding design surface). Called from
	'HookChildProc's WM_PAINT case, the same way DrawToolBar is.
	#ifdef __USE_GTK__
		Declare Function DesignBackIsDark(Des As Designer Ptr) As Boolean
	#endif

	Sub Designer.DrawReport()
		#ifndef __USE_GTK__
			Dim As ..Rect R
			Dim As PAINTSTRUCT Ps
			Dim As Integer BackColor
			Dim As SymbolsType Ptr st = Symbols(DesignControl)
			BackColor = -1
			If st AndAlso st->ReadPropertyFunc Then
				Dim As Any Ptr pBackColor = st->ReadPropertyFunc(DesignControl, "BackColor")
				If pBackColor Then BackColor = QInteger(pBackColor)
			End If
			'Report.BackColor defaults to -1 (not set) - CreateSolidBrush(-1) paints
			'black and hides the grid dots, so fall back to a white "paper" background.
			If BackColor < 0 Then BackColor = BGR(255, 255, 255)
			Dim As HBRUSH Brush = CreateSolidBrush(BackColor)
			FStepX = GridSize
			FStepY = GridSize
			FHDC = BeginPaint(FDialog, @Ps)
			GetClientRect(FDialog, @R)
			If ShowAlignmentGrid AndAlso FStepX > 0 AndAlso FStepY > 0 Then
				If FGridBrush Then
					DeleteObject(FGridBrush)
				End If
				Dim As HDC mDc
				Dim As HBITMAP mBMP, pBMP
				Dim As ..Rect BrushRect = Type(0, 0, ScaleX(FStepX), ScaleY(FStepY))
				mDc   = CreateCompatibleDC(FHDC)
				mBMP  = CreateCompatibleBitmap(FHDC, ScaleX(FStepX), ScaleY(FStepY))
				pBMP  = SelectObject(mDc, mBMP)
				FillRect(mDc, @BrushRect, Brush)
				SetPixel(mDc, 0, 0, 0)
				FGridBrush = CreatePatternBrush(mBMP)
				FillRect(FHDC, @R, FGridBrush)
				SelectObject(mDc, pBMP)
				DeleteObject(mBMP)
				DeleteDC(mDc)
			Else
				FillRect(FHDC, @R, Brush)
			End If
			DeleteObject(Brush)
			Dim As Any Ptr pBandCount
			If st AndAlso st->ReadPropertyFunc AndAlso st->ReportBandByIndexFunc Then pBandCount = st->ReadPropertyFunc(DesignControl, "BandCount")
			If pBandCount Then
				Dim As Integer BandCount  = QInteger(pBandCount)
				'Faol band - tanlangan bandning o'zi yoki tanlangan control joylashgan band.
				Dim As Any Ptr ActiveBandPtr
				If SelectedControl <> 0 AndAlso SelectedControl <> DesignControl Then
					Dim As SymbolsType Ptr stSel = Symbols(SelectedControl)
					If stSel AndAlso stSel->ReadPropertyFunc Then
						If WGet(stSel->ReadPropertyFunc(SelectedControl, "ClassName")) = "ReportBand" Then
							ActiveBandPtr = SelectedControl
						Else
							ActiveBandPtr = stSel->ReadPropertyFunc(SelectedControl, "Parent")
						End If
					End If
				End If
				
				'Mirrors Report.BAND_LIST_WIDTH/BAND_LIST_ROW_H (Report.bi) - kept as plain
				'constants here rather than round-tripped through reflection, the same way
				'DrawToolBar above doesn't reflect ToolBar's own layout constants either.
				Const ListWidth As Integer = RPT_BAND_LIST_WIDTH
				Const RowH      As Integer = 24
				
				Dim As HBRUSH BrushListBg     = CreateSolidBrush(BGR(232, 234, 240))
				Dim As HBRUSH BrushActiveRow  = CreateSolidBrush(BGR(202, 214, 244))
				Dim As HPEN   PenLine         = CreatePen(PS_SOLID, 0, BGR(188, 190, 202))
				Dim As HPEN   PenListLine     = CreatePen(PS_SOLID, 0, BGR(210, 212, 222))
				Dim As HPEN   PenDivider      = CreatePen(PS_SOLID, 0, BGR(170, 172, 186))
				Dim As HPEN   PrevPen
				
				'Vertikal yozuv uchun font (90 gradus buralgan).
				Dim As LOGFONT LF
				If Parent Then GetObject(Parent->Font.Handle, SizeOf(LF), @LF)
				LF.lfEscapement  = 900
				Dim As HFONT FontVert = CreateFontIndirect(@LF)
				Dim As HFONT PrevFont
				
				'Band-name strip on the left (background).
				Dim As ..Rect ListR = Type<..Rect>(0, 0, ScaleX(ListWidth), R.Bottom)
				FillRect(FHDC, @ListR, BrushListBg)
				SetBkMode(FHDC, TRANSPARENT)
				
				Dim As Integer y = 0
				For i As Integer = 0 To BandCount - 1
					Dim As Any Ptr Band = st->ReportBandByIndexFunc(DesignControl, i)
					If Band = 0 Then Continue For
					Dim As Any Ptr pH = st->ReadPropertyFunc(Band, "Height")
					Dim As Integer h = IIf(pH, QInteger(pH), 0)

					PrevPen = SelectObject(FHDC, PenLine)
					.MoveToEx FHDC, 0, ScaleY(y + h) - 1, 0
					.LineTo FHDC, R.Right, ScaleY(y + h) - 1
					SelectObject(FHDC, PrevPen)
					
					'Active row highlight on the left strip.
					If Band = ActiveBandPtr Then
						Dim As ..Rect RowR = Type<..Rect>(0, ScaleY(y), ScaleX(ListWidth), ScaleY(y + h))
						FillRect(FHDC, @RowR, BrushActiveRow)
						'Band o'zi tanlangan bo'lsa, uning butun maydonini nuqtali ramka bilan belgilaymiz.
						If Band = SelectedControl Then
							Dim As ..Rect BandR = Type<..Rect>(ScaleX(ListWidth) + 1, ScaleY(y), R.Right, ScaleY(y + h) - 1)
							DrawFocusRect(FHDC, @BandR)
						End If
					End If
					
					Dim As Any Ptr pBT = st->ReadPropertyFunc(Band, "BandType") : Dim As Integer BandType = IIf(pBT, QInteger(pBT), -1)
					Dim As UString GroupField = WGet(st->ReadPropertyFunc(Band, "GroupField"))
					Dim As String Caption
					Select Case BandType
					Case 0: Caption = ML("Report Header")
					Case 1: Caption = ML("Page Header")
					Case 2: Caption = ML("Group Header") & IIf(Len(GroupField) > 0, " (" & GroupField & ")", "")
					Case 3: Caption = ML("Body")
					Case 4: Caption = ML("Group Footer") & IIf(Len(GroupField) > 0, " (" & GroupField & ")", "")
					Case 5: Caption = ML("Page Footer")
					Case 6: Caption = ML("Report Footer")
					End Select
					SetTextColor(FHDC, BGR(40, 44, 70))
					
					'Caption endi vertikal, band balandligi ichida O'RTAGA joylashtiriladi
					'va band chegarasidan tashqariga chiqmasligi uchun clip qilinadi.
					Dim As Integer BandTopPx    = ScaleY(y)
					Dim As Integer BandBottomPx = ScaleY(y + h)
					Dim As Integer BandHeightPx = BandBottomPx - BandTopPx
					
					Dim As Integer ClipState = SaveDC(FHDC)
					IntersectClipRect(FHDC, 0, BandTopPx, ScaleX(ListWidth), BandBottomPx)
					
					'Caption endi vertikal (pastdan yuqoriga o'sadi), qator ichida markazlashtirilgan.
					PrevFont = SelectObject(FHDC, FontVert)
					Dim As Size TextSz
					GetTextExtentPoint32(FHDC, Caption, Len(Caption), @TextSz)
					
					If TextSz.cx > BandHeightPx Then
						Dim As String Initials
						Dim As Integer p = 1
						Do While p <= Len(Caption)
							Do While p <= Len(Caption) AndAlso Mid(Caption, p, 1) = " "
								p += 1
							Loop
							If p > Len(Caption) Then Exit Do
							
							Dim As Integer WStart = p
							Do While p <= Len(Caption) AndAlso Mid(Caption, p, 1) <> " "
								p += 1
							Loop
							Dim As Integer WEnds = p - 1
							
							'Shu so'z ichidan birinchi harfni topamiz (masalan "(Name)" ichidan "N"ni).
							For k As Integer = WStart To WEnds
								Dim As String c = Mid(Caption, k, 1)
								If (c >= "A" AndAlso c <= "Z") OrElse (c >= "a" AndAlso c <= "z") Then
									Initials &= UCase(c)
									Exit For
								End If
							Next k
						Loop
						
						If Len(Initials) > 0 Then Caption = Initials
						GetTextExtentPoint32(FHDC, Caption, Len(Caption), @TextSz)
					End If
					
					Dim As Integer TextStartY = BandBottomPx - (BandHeightPx - TextSz.cx) \ 2
					
					.TextOut(FHDC, ScaleX(2), TextStartY, Caption, Len(Caption))
					SelectObject(FHDC, PrevFont)
					
					RestoreDC(FHDC, ClipState)
					
					PrevPen = SelectObject(FHDC, PenListLine)
					.MoveToEx FHDC, 0, ScaleY(y + h) - 1, 0
					.LineTo FHDC, 0, ScaleY(y + h) - 1
					SelectObject(FHDC, PrevPen)
					
					y += h
				Next i
				PrevPen = SelectObject(FHDC, PenDivider)
				.MoveToEx FHDC, ScaleX(ListWidth), 0, 0
				.LineTo FHDC, ScaleX(ListWidth), R.Bottom
				SelectObject(FHDC, PrevPen)
				
				DeleteObject(FontVert)
				DeleteObject(BrushListBg)
				DeleteObject(BrushActiveRow)
				DeleteObject(PenLine)
				DeleteObject(PenListLine)
				DeleteObject(PenDivider)
			End If
			EndPaint FDialog, @Ps
		#else
			' The band-name strip on the left and the lines between the bands (the grid and the selection are drawn by DrawThis)
			If Not IsReportDesigner Then Exit Sub
			Dim As Boolean bDark = DesignBackIsDark(@This)
			Dim As SymbolsType Ptr st = Symbols(DesignControl)
			If st = 0 OrElse st->ReadPropertyFunc = 0 OrElse st->ReportBandByIndexFunc = 0 Then Exit Sub
			Dim As Any Ptr pBandCount = st->ReadPropertyFunc(DesignControl, "BandCount")
			If pBandCount = 0 Then Exit Sub
			Dim As Integer BandCount = QInteger(pBandCount)
			Dim As Integer SurfW, SurfH
			#ifndef __USE_GTK2__
				SurfW = gtk_widget_get_allocated_width(layoutwidget): SurfH = gtk_widget_get_allocated_height(layoutwidget)
			#else
				SurfW = layoutwidget->allocation.width: SurfH = layoutwidget->allocation.height
			#endif
			'The active band - the selected band itself or the band of the selected control
			Dim As Any Ptr ActiveBandPtr
			If SelectedControl <> 0 AndAlso SelectedControl <> DesignControl Then
				Dim As SymbolsType Ptr stSel = Symbols(SelectedControl)
				If stSel AndAlso stSel->ReadPropertyFunc Then
					If WGet(stSel->ReadPropertyFunc(SelectedControl, "ClassName")) = "ReportBand" Then
						ActiveBandPtr = SelectedControl
					Else
						ActiveBandPtr = stSel->ReadPropertyFunc(SelectedControl, "Parent")
					End If
				End If
			End If
			Dim As Double ListW = ScaleX(RPT_BAND_LIST_WIDTH)
			'Band-name strip on the left (background)
			If bDark Then cairo_set_source_rgb(cr, 0.22, 0.23, 0.26) Else cairo_set_source_rgb(cr, 232 / 255.0, 234 / 255.0, 240 / 255.0)
			.cairo_rectangle(cr, 0, 0, ListW, SurfH)
			cairo_fill(cr)
			cairo_set_line_width(cr, 1)
			cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL)
			cairo_set_font_size(cr, ScaleY(12))
			Dim As cairo_font_extents_t FontExt
			cairo_font_extents(cr, @FontExt)
			Dim As Integer y = 0
			For i As Integer = 0 To BandCount - 1
				Dim As Any Ptr Band = st->ReportBandByIndexFunc(DesignControl, i)
				If Band = 0 Then Continue For
				Dim As Any Ptr pH = st->ReadPropertyFunc(Band, "Height")
				Dim As Integer h = IIf(pH, QInteger(pH), 0)
				Dim As Double BandTop = ScaleY(y), BandBottom = ScaleY(y + h), BandHeight = BandBottom - BandTop
				'Active row highlight on the left strip
				If Band = ActiveBandPtr Then
					If bDark Then cairo_set_source_rgb(cr, 0.27, 0.34, 0.52) Else cairo_set_source_rgb(cr, 202 / 255.0, 214 / 255.0, 244 / 255.0)
					.cairo_rectangle(cr, 0, BandTop, ListW, BandHeight)
					cairo_fill(cr)
					'A selected band is framed with a dotted line like DrawFocusRect
					If Band = SelectedControl Then
						Dim As Const Double dashed = 1
						If bDark Then cairo_set_source_rgb(cr, 0.85, 0.85, 0.85) Else cairo_set_source_rgb(cr, 0, 0, 0)
						cairo_set_dash(cr, @dashed, 1, 0)
						.cairo_rectangle(cr, ListW + 1.5, BandTop + 0.5, SurfW - ListW - 2, BandHeight - 2)
						cairo_stroke(cr)
						cairo_set_dash(cr, NULL, 0, 0)
					End If
				End If
				'The line below the band
				If bDark Then cairo_set_source_rgb(cr, 0.42, 0.43, 0.48) Else cairo_set_source_rgb(cr, 188 / 255.0, 190 / 255.0, 202 / 255.0)
				cairo_move_to(cr, 0, BandBottom - 0.5)
				cairo_line_to(cr, SurfW, BandBottom - 0.5)
				cairo_stroke(cr)
				'The caption is vertical (from bottom to top), centered in the band and clipped to it
				Dim As Any Ptr pBT = st->ReadPropertyFunc(Band, "BandType")
				Dim As Integer BandType = IIf(pBT, QInteger(pBT), -1)
				Dim As UString GroupField = WGet(st->ReadPropertyFunc(Band, "GroupField"))
				Dim As UString Caption
				Select Case BandType
				Case 0: Caption = ML("Report Header")
				Case 1: Caption = ML("Page Header")
				Case 2: Caption = ML("Group Header") & IIf(Len(GroupField) > 0, " (" & GroupField & ")", "")
				Case 3: Caption = ML("Body")
				Case 4: Caption = ML("Group Footer") & IIf(Len(GroupField) > 0, " (" & GroupField & ")", "")
				Case 5: Caption = ML("Page Footer")
				Case 6: Caption = ML("Report Footer")
				End Select
				Dim As cairo_text_extents_t TextExt
				Dim As String CaptionUtf8 = ToUtf8(Caption)
				cairo_text_extents(cr, StrPtr(CaptionUtf8), @TextExt)
				'Too long for the band: only the initials of the words
				If TextExt.x_advance > BandHeight Then
					Dim As String Initials
					Dim As Integer p = 1
					Do While p <= Len(Caption)
						Do While p <= Len(Caption) AndAlso Mid(Caption, p, 1) = " "
							p += 1
						Loop
						If p > Len(Caption) Then Exit Do
						Dim As Integer WStart = p
						Do While p <= Len(Caption) AndAlso Mid(Caption, p, 1) <> " "
							p += 1
						Loop
						For k As Integer = WStart To p - 1
							Dim As String c = Mid(Caption, k, 1)
							If (c >= "A" AndAlso c <= "Z") OrElse (c >= "a" AndAlso c <= "z") Then
								Initials &= UCase(c)
								Exit For
							End If
						Next k
					Loop
					If Len(Initials) > 0 Then
						CaptionUtf8 = Initials
						cairo_text_extents(cr, StrPtr(CaptionUtf8), @TextExt)
					End If
				End If
				cairo_save(cr)
				.cairo_rectangle(cr, 0, BandTop, ListW, BandHeight)
				cairo_clip(cr)
				If bDark Then cairo_set_source_rgb(cr, 0.85, 0.85, 0.88) Else cairo_set_source_rgb(cr, 40 / 255.0, 44 / 255.0, 70 / 255.0)
				cairo_translate(cr, ScaleX(2) + FontExt.ascent, BandBottom - (BandHeight - TextExt.x_advance) / 2)
				cairo_rotate(cr, -1.5707963267949)
				cairo_move_to(cr, 0, 0)
				cairo_show_text(cr, StrPtr(CaptionUtf8))
				cairo_restore(cr)
				y += h
			Next i
			'The divider between the strip and the bands
			If bDark Then cairo_set_source_rgb(cr, 0.5, 0.5, 0.56) Else cairo_set_source_rgb(cr, 170 / 255.0, 172 / 255.0, 186 / 255.0)
			cairo_move_to(cr, ListW + 0.5, 0)
			cairo_line_to(cr, ListW + 0.5, SurfH)
			cairo_stroke(cr)
		#endif
	End Sub
	
	#ifndef __USE_GTK__
		'Report yuzasining hCtl ostidagi qismiga mos mo'yqalam: to'r yoqilgan bo'lsa nuqtali
		'pattern (boshi hCtl joyiga surilgan, nuqtalar yuzadagi to'r bilan bir chiziqda),
		'aks holda Report fon rangi (-1 bo'lsa oq). Shaffof report elementlari uchun.
		Function Designer.ReportSurfaceBrush(hCtl As HWND, hdcCtl As HDC) As HBRUSH
			If ShowAlignmentGrid AndAlso FGridBrush <> 0 Then
				Dim As ..Rect RC
				GetWindowRect(hCtl, @RC)
				MapWindowPoints(0, FDialog, Cast(..Point Ptr, @RC), 2)
				Dim As Integer sx = Max(1, ScaleX(GridSize)), sy = Max(1, ScaleY(GridSize))
				SetBrushOrgEx(hdcCtl, ((-RC.Left) Mod sx + sx) Mod sx, ((-RC.Top) Mod sy + sy) Mod sy, 0)
				Return FGridBrush
			End If
			Dim As Integer RepBack = -1
			Dim As SymbolsType Ptr stRep = Symbols(DesignControl)
			If stRep AndAlso stRep->ReadPropertyFunc Then
				Dim As Any Ptr pRepBack = stRep->ReadPropertyFunc(DesignControl, "BackColor")
				If pRepBack Then RepBack = QInteger(pRepBack)
			End If
			If RepBack < 0 Then RepBack = BGR(255, 255, 255)
			SetDCBrushColor(hdcCtl, RepBack)
			Return Cast(HBRUSH, GetStockObject(DC_BRUSH))
		End Function

		'ReportLine/ReportShape'ni dizaynerda chizadi - Report.DrawReportControlContent chop
		'etishda qanday chizsa, shunday (chiziq yuqori/chap chetda LineWidth qalinlikda).
		Sub Designer.DrawReportItem(hCtl As HWND, Ctl As Any Ptr, ByRef ItemClass As String)
			Dim As SymbolsType Ptr st = Symbols(Ctl)
			If st = 0 OrElse st->ReadPropertyFunc = 0 Then Exit Sub
			Dim As PAINTSTRUCT Ps
			Dim As ..Rect R
			Dim As HDC hdcCtl = BeginPaint(hCtl, @Ps)
			GetClientRect(hCtl, @R)
			FillRect(hdcCtl, @R, ReportSurfaceBrush(hCtl, hdcCtl))

			Dim As Any Ptr p
			If ItemClass = "ReportImage" Then
				'Graphic (GraphicType) - Image (HBITMAP/HICON) va ImageType'ni ham reflection
				'orqali o'qiymiz. Chop etishdagidek butun maydonga cho'zib chiziladi.
				Dim As Any Ptr hImg
				Dim As Integer ImgType
				Dim As Any Ptr pGraphic = st->ReadPropertyFunc(Ctl, "Graphic")
				If pGraphic Then
					hImg = st->ReadPropertyFunc(pGraphic, "Image")
					p = st->ReadPropertyFunc(pGraphic, "ImageType"): If p Then ImgType = QInteger(p)
				End If
				If hImg Then
					If ImgType = 0 Then
						Dim As BITMAP bm
						GetObject(hImg, SizeOf(bm), @bm)
						Dim As HDC hdcImg = CreateCompatibleDC(hdcCtl)
						Dim As HGDIOBJ PrevBmp = SelectObject(hdcImg, hImg)
						'32 bitli rasmda alfa kanali haqiqatan ishlatilganmi (hammasi 0 bo'lsa -
						'AlphaBlend rasmni butunlay ko'rinmas qilib qo'yardi).
						Dim As Boolean HasAlpha
						If bm.bmBitsPixel = 32 AndAlso bm.bmBits <> 0 Then
							Dim As UByte Ptr px = bm.bmBits
							For k As Integer = 3 To bm.bmWidthBytes * Abs(bm.bmHeight) - 1 Step 4
								If px[k] <> 0 Then HasAlpha = True: Exit For
							Next
						End If
						If HasAlpha Then
							'PNG va boshqa alfa kanalli rasmlar - shaffof joylari fonni ko'rsatadi.
							Dim As BLENDFUNCTION bf = Type(AC_SRC_OVER, 0, 255, AC_SRC_ALPHA)
							AlphaBlend(hdcCtl, 0, 0, R.Right, R.Bottom, hdcImg, 0, 0, bm.bmWidth, bm.bmHeight, bf)
						Else
							SetStretchBltMode(hdcCtl, HALFTONE)
							SetBrushOrgEx(hdcCtl, 0, 0, 0)
							StretchBlt(hdcCtl, 0, 0, R.Right, R.Bottom, hdcImg, 0, 0, bm.bmWidth, bm.bmHeight, SRCCOPY)
						End If
						SelectObject(hdcImg, PrevBmp)
						DeleteDC(hdcImg)
					Else
						DrawIconEx(hdcCtl, 0, 0, hImg, R.Right, R.Bottom, 0, 0, DI_NORMAL)
					End If
				Else
					'Rasm yo'q - elementni ko'rinadigan qilish uchun punktir ramka va DataField nomi.
					Dim As HPEN Pen = CreatePen(PS_DOT, 1, BGR(150, 150, 160))
					Dim As HGDIOBJ PrevPen = SelectObject(hdcCtl, Pen)
					Dim As HGDIOBJ PrevBrush = SelectObject(hdcCtl, GetStockObject(NULL_BRUSH))
					.Rectangle(hdcCtl, R.Left, R.Top, R.Right, R.Bottom)
					SelectObject(hdcCtl, PrevPen)
					SelectObject(hdcCtl, PrevBrush)
					DeleteObject(Pen)
					Dim As WString * 256 Caption = "(Image)"
					p = st->ReadPropertyFunc(Ctl, "DataField")
					If p AndAlso Len(QWString(p)) > 0 Then Caption = "[" & QWString(p) & "]"
					SetBkMode(hdcCtl, TRANSPARENT)
					SetTextColor(hdcCtl, BGR(110, 110, 120))
					Dim As HGDIOBJ PrevFont
					If Parent Then PrevFont = SelectObject(hdcCtl, Parent->Font.Handle)
					DrawTextW(hdcCtl, @Caption, -1, @R, DT_CENTER Or DT_VCENTER Or DT_SINGLELINE Or DT_END_ELLIPSIS)
					If PrevFont Then SelectObject(hdcCtl, PrevFont)
				End If
			ElseIf ItemClass = "ReportLine" Then
				Dim As Integer LineColor, LineWidth = 1
				Dim As Boolean IsVertical
				p = st->ReadPropertyFunc(Ctl, "LineColor"): If p Then LineColor = QInteger(p)
				p = st->ReadPropertyFunc(Ctl, "LineWidth"): If p Then LineWidth = QInteger(p)
				p = st->ReadPropertyFunc(Ctl, "Vertical"):  If p Then IsVertical = QBoolean(p)
				If LineWidth < 1 Then LineWidth = 1
				Dim As ..Rect LR = R
				If IsVertical Then
					LR.Right = Min(R.Right, Max(1, ScaleX(LineWidth)))
				Else
					LR.Bottom = Min(R.Bottom, Max(1, ScaleY(LineWidth)))
				End If
				SetDCBrushColor(hdcCtl, LineColor)
				FillRect(hdcCtl, @LR, Cast(HBRUSH, GetStockObject(DC_BRUSH)))
			Else
				Dim As Integer ShapeKind, BorderColor, BorderWidth = 1, FillColor = BGR(255, 255, 255)
				Dim As Boolean Filled
				p = st->ReadPropertyFunc(Ctl, "ShapeKind"):   If p Then ShapeKind = QInteger(p)
				p = st->ReadPropertyFunc(Ctl, "BorderColor"): If p Then BorderColor = QInteger(p)
				p = st->ReadPropertyFunc(Ctl, "BorderWidth"): If p Then BorderWidth = QInteger(p)
				p = st->ReadPropertyFunc(Ctl, "FillColor"):   If p Then FillColor = QInteger(p)
				p = st->ReadPropertyFunc(Ctl, "Filled"):      If p Then Filled = QBoolean(p)
				If FillColor = -1 Then Filled = False 'FillColor berilmagan - ichi bo'yalmaydi
				'PS_INSIDEFRAME: qalin chegara ham control chegarasidan tashqariga chiqmaydi.
				Dim As HPEN Pen
				If BorderWidth > 0 Then
					Pen = CreatePen(PS_INSIDEFRAME, Max(1, ScaleX(BorderWidth)), BorderColor)
				Else
					Pen = CreatePen(PS_NULL, 1, BorderColor)
				End If
				Dim As HBRUSH Brush
				If Filled Then
					Brush = CreateSolidBrush(FillColor)
				Else
					Brush = Cast(HBRUSH, GetStockObject(NULL_BRUSH))
				End If
				Dim As HGDIOBJ PrevPen = SelectObject(hdcCtl, Pen)
				Dim As HGDIOBJ PrevBrush = SelectObject(hdcCtl, Brush)
				If ShapeKind = 1 Then 'rshEllipse
					.Ellipse(hdcCtl, R.Left, R.Top, R.Right, R.Bottom)
				Else
					.Rectangle(hdcCtl, R.Left, R.Top, R.Right, R.Bottom)
				End If
				SelectObject(hdcCtl, PrevPen)
				SelectObject(hdcCtl, PrevBrush)
				DeleteObject(Pen)
				If Filled Then DeleteObject(Brush)
			End If
			EndPaint(hCtl, @Ps)
		End Sub
	#endif

	#ifdef __USE_GTK__
		' The grid and the frames are drawn with a color contrasting with the background of the designed form
		Private Function DesignBackIsDark(Des As Designer Ptr) As Boolean
			Dim As Integer BackColor = -1
			Dim As SymbolsType Ptr st = Des->Symbols(Des->DesignControl)
			If st AndAlso st->ReadPropertyFunc Then
				Dim As Any Ptr pBackColor = st->ReadPropertyFunc(Des->DesignControl, "BackColor")
				If pBackColor Then BackColor = QInteger(pBackColor)
			End If
			If BackColor >= 0 Then Return GetRed(BackColor) * 299 + GetGreen(BackColor) * 587 + GetBlue(BackColor) * 114 < 128000
			#ifdef __USE_GTK2__
				Return g_darkModeEnabled
			#else
				' The background of the theme: a light text is on a dark background
				If Des->Dialog = 0 Then Return g_darkModeEnabled
				Dim As GdkRGBA FgColor
				#ifdef __USE_GTK4__
					gtk4compat_widget_get_color(Des->Dialog, @FgColor)
				#else
					'The state of the context itself: another state saves the context, sets the state and restores it, this
					'made the styles of the form again at each draw (#394)
					Dim As GtkStyleContext Ptr DialogContext = gtk_widget_get_style_context(Des->Dialog)
					gtk_style_context_get_color(DialogContext, gtk_style_context_get_state(DialogContext), @FgColor)
				#endif
				Return FgColor.red * 0.299 + FgColor.green * 0.587 + FgColor.blue * 0.114 > 0.5
			#endif
		End Function

		#ifndef __USE_GTK2__
			' The designed form is a box without a frame on the background of the panel: a frame and a darker surface
			Private Sub DesignFormInstallCss(DesignForm As GtkWidget Ptr)
				Dim As GtkWidget Ptr Surface = gtk_widget_get_parent(DesignForm)
				#ifdef __USE_GTK4__
					Dim As GdkDisplay Ptr display = gdk_display_get_default()
					If display <> 0 AndAlso g_object_get_data(G_OBJECT(display), "vfbe-design-css") = 0 Then
						g_object_set_data(G_OBJECT(display), "vfbe-design-css", Cast(gpointer, 1))
				#else
					Dim As GdkScreen Ptr DefScreen = gdk_screen_get_default()
					If DefScreen <> 0 AndAlso g_object_get_data(G_OBJECT(DefScreen), "vfbe-design-css") = 0 Then
						g_object_set_data(G_OBJECT(DefScreen), "vfbe-design-css", Cast(gpointer, 1))
				#endif
						Dim As GtkCssProvider Ptr Provider = gtk_css_provider_new()
						Dim As String Css = ".vfbe-design-surface { background-color: alpha(black, 0.18); }" & _
							".vfbe-design-form { background-color: @theme_bg_color; box-shadow: 0 0 0 1px alpha(currentColor, 0.3), 0 2px 8px alpha(black, 0.45); }"
						#ifdef __USE_GTK4__
							gtk_css_provider_load_from_data(Provider, StrPtr(Css), -1)
							gtk_style_context_add_provider_for_display(display, GTK_STYLE_PROVIDER(Provider), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION)
						#else
							gtk_css_provider_load_from_data(Provider, StrPtr(Css), -1, NULL)
							gtk_style_context_add_provider_for_screen(DefScreen, GTK_STYLE_PROVIDER(Provider), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION)
						#endif
						g_object_unref(Provider)
					End If
				#ifdef __USE_GTK4__
					gtk_widget_add_css_class(DesignForm, "vfbe-design-form")
					If Surface Then gtk_widget_add_css_class(Surface, "vfbe-design-surface")
				#else
					gtk_style_context_add_class(gtk_widget_get_style_context(DesignForm), "vfbe-design-form")
					If Surface Then gtk_style_context_add_class(gtk_widget_get_style_context(Surface), "vfbe-design-surface")
				#endif
			End Sub
		#endif
	#endif

	Sub Designer.DrawThis()
		FStepX = GridSize
		FStepY = GridSize
		#ifdef __USE_GTK__
			' The grid and the frames contrast with the form
			Dim As Double LineShade = IIf(DesignBackIsDark(@This), 0.85, 0.0)
			Dim As GtkWidget Ptr CtrlParent = gtk_widget_get_parent(layoutwidget)
			If GTK_IS_BOX(CtrlParent) = 0 Then CtrlParent = layoutwidget
			Dim As Integer iWidth, iHeight
			#ifndef __USE_GTK2__
				'The request is compared, not the allocation: a parent gives the overlay more than it asks, then the request
				'was set again at every draw, each one made a new layout, style and draw (about 50 a second while the IDE did
				'nothing) and the CSS transitions of the buttons of the form were nested in each other until drawing them hung
				'the IDE on closing (#394)
				Dim As gint iWidthOverlay, iHeightOverlay
				iWidth = gtk_widget_get_allocated_width(CtrlParent): iHeight = gtk_widget_get_allocated_height(CtrlParent)
				gtk_widget_get_size_request(overlay, @iWidthOverlay, @iHeightOverlay)
				If iWidthOverlay <> iWidth + 2 * FDotSize OrElse iHeightOverlay <> iHeight + 2 * FDotSize Then
					gtk_widget_set_size_request(overlay, iWidth + 2 * FDotSize, iHeight + 2 * FDotSize)
				End If
			#endif
			If ShowAlignmentGrid Then
				#ifndef __USE_GTK2__
					iWidth = gtk_widget_get_allocated_width(layoutwidget): iHeight = gtk_widget_get_allocated_height(layoutwidget)
				#else
					iWidth = layoutwidget->allocation.width: iHeight = layoutwidget->allocation.height
				#endif
				cairo_set_source_rgb(cr, LineShade * 0.65, LineShade * 0.65, LineShade * 0.65)
				For i As Integer = 0 To iWidth Step FStepX
					For j As Integer = 0 To iHeight Step FStepY
						.cairo_rectangle(cr, i, j, 1, 1)
						cairo_fill(cr)
					Next j
				Next i
			End If
			If IsReportDesigner Then DrawReport
			Dim As Integer FLeft, FTop, FWidth, FHeight
			' A dotted frame of 1 pixel like DrawFocusRect (the line is in the middle of the pixels)
			Dim As Const Double dashed = 1
			cairo_set_source_rgb(cr, LineShade, LineShade, LineShade)
			cairo_set_line_width (cr, 1)
			cairo_set_dash(cr, @dashed, 1, 0)
			For j As Integer = 0 To SelectedControls.Count - 1
				Dim As SymbolsType Ptr st = Symbols(SelectedControls.Items[j])
				If st AndAlso st->ReadPropertyFunc(SelectedControls.Items[j], "Parent") = DesignControl Then
					GetControlBounds(SelectedControls.Items[j], FLeft, FTop, FWidth, FHeight)
					'GetPosToClient ReadPropertyFunc(SelectedControls.Items[j], "widget"), layoutwidget, @FLeft, @FTop
					.cairo_rectangle(cr, ScaleX(FLeft - 2) + 0.5, ScaleY(FTop - 2) + 0.5, ScaleX(FWidth + 4) - 1, ScaleY(FHeight + 4) - 1)
					cairo_stroke(cr)
				End If
			Next j
			cairo_set_dash(cr, NULL, 0, 0)
		#else
			Dim As HDC mDc
			Dim As HBITMAP mBMP, pBMP
			Dim As ..Rect R, BrushRect = Type(0, 0, ScaleX(FStepX), ScaleY(FStepY))
			Dim As PAINTSTRUCT Ps
			Dim As Boolean WithGraphic
			Dim As Integer BackColor
			Dim As SymbolsType Ptr st = Symbols(DesignControl)
			If st AndAlso st->ReadPropertyFunc Then BackColor = QInteger(st->ReadPropertyFunc(DesignControl, "BackColor"))
			#ifdef __USE_APPLE__
				'A form has no color of its own on macOS (0): the color of a window
				If BackColor <= 0 Then BackColor = IIf(g_darkModeEnabled, BGR(45, 45, 48), BGR(236, 236, 236))
			#endif
			Dim As HBRUSH Brush = CreateSolidBrush(BackColor)
			#ifdef __USE_JNI__
				'Android: a dot of the density of the screen (a pixel is not seen)
				Dim As Integer GridDot = Max(1, ScaleX(1))
			#else
				Dim As Integer GridDot = 1
			#endif
			#ifdef __USE_APPLE__
				'A dot seen on the form: black ones are not seen on the dark form of the dark mode
				Dim As Boolean BackIsDark = (BackColor And &hFF) * 3 + ((BackColor Shr 8) And &hFF) * 6 + ((BackColor Shr 16) And &hFF) < 1280
				Dim As HBRUSH DotBrush = CreateSolidBrush(IIf(BackIsDark, BGR(170, 170, 170), 0))
			#else
				Dim As HBRUSH DotBrush = IIf(GridDot > 1, CreateSolidBrush(0), 0)
			#endif
			FHDC = BeginPaint(FDialog,@Ps)
			GetClientRect(FDialog, @R)
			If BitmapHandle <> 0 Then
				FillRect(FHDC, @R, Brush) 'Cast(HBRUSH, 16))
				With Parent->Canvas
					.HandleSetted = True
					.Handle = FHDC
					.Draw 0, 0, BitmapHandle
					.HandleSetted = False
					WithGraphic = True
				End With
			End If
			If ShowAlignmentGrid Then
				If WithGraphic Then
					For i As Integer = R.Left To R.Right Step ScaleX(FStepX)
						For j As Integer = R.Top To R.Bottom Step ScaleY(FStepX)
							If DotBrush Then FillRect(FHDC, @Type<..Rect>(i, j, i + GridDot, j + GridDot), DotBrush) Else SetPixel(FHDC, i, j, 0)
						Next
					Next
				Else
					If FGridBrush Then
						DeleteObject(FGridBrush)
					End If
					mDc   = CreateCompatibleDC(FHDC)
					mBMP  = CreateCompatibleBitmap(FHDC, ScaleX(FStepX), ScaleY(FStepY))
					pBMP  = SelectObject(mDc, mBMP)
					FillRect(mDc, @BrushRect, Brush) 'Cast(HBRUSH, 16))
					If DotBrush Then FillRect(mDc, @Type<..Rect>(0, 0, GridDot, GridDot), DotBrush) Else SetPixel(mDc, 0, 0, 0)
					'for lines use MoveTo and LineTo or Rectangle function or whatever...
					FGridBrush = CreatePatternBrush(mBMP)
					FillRect(FHDC, @R, FGridBrush)
				End If
			ElseIf Not WithGraphic Then
				FillRect(FHDC, @R, Brush) 'Cast(HBRUSH, 16))
			End If
			DeleteObject(Brush)
			If DotBrush Then DeleteObject(DotBrush)
			
			For j As Integer = 0 To SelectedControls.Count - 1
				Dim As HWND hSelected = GetControlHandle(SelectedControls.Items[j])
				If hSelected <> 0 AndAlso IsWindow(hSelected) Then
					GetWindowRect(hSelected, @R)
					MapWindowPoints 0, FDialog, Cast(..Point Ptr, @R), 2
					DrawFocusRect(FHDC, @Type<..Rect>(R.Left - 2, R.Top - 2, R.Right + 2, R.Bottom + 2))
				End If
			Next j
			If ShowAlignmentGrid Then
				SelectObject(mDc, pBMP)
				DeleteObject(mBMP)
				DeleteDC(mDc)
			End If
			EndPaint FDialog,@Ps
		#endif
	End Sub
	
	#ifdef __USE_GTK__
		#ifdef __USE_GTK4__
			' GTK4 has no "draw" signal for all widgets (and MoveDots must not run while GTK draws): the dots are moved
			' in the first frame in which the control has its size, like after the first drawing in GTK3
			Function Designer.HookChildTick CDecl(ByVal widget As GtkWidget Ptr, ByVal frame_clock As GdkFrameClock Ptr, ByVal user_data As gpointer) As gboolean
				If gtk_widget_get_width(widget) <= 0 AndAlso gtk_widget_get_height(widget) <= 0 Then Return G_SOURCE_CONTINUE
				If FormClosing = False Then HookChildDraw widget, NULL, user_data
				Return G_SOURCE_REMOVE
			End Function
		#endif

		Function Designer.MoveDotsIdle CDecl(ByVal user_data As gpointer) As gboolean
			Dim As My.Sys.Forms.Designer Ptr Des = user_data
			Des->FMoveDotsIdle = 0
			If Des->SelectedControl <> Des->DesignControl Then Des->MoveDots Des->SelectedControl, False
			Return False
		End Function
		
		Function Designer.HookChildDraw(widget As GtkWidget Ptr, cr As cairo_t Ptr, data1 As Any Ptr) As Boolean
			#ifdef __USE_GTK__
				Static As My.Sys.Forms.Designer Ptr Des
				Des = data1
				If Des Then
					With *Des
						If .SelectedControl = .DesignControl Then Exit Function
						If g_object_get_data(G_OBJECT(widget), "drawed") <> Des Then
							If .FSelControl = widget Then
								'Not here: MoveDots destroys and creates the dots in the overlay that is drawing this control
								'now - GTK then draws a freed dot (gtk_container_propagate_draw: GTK_IS_WIDGET (child) failed)
								'and the IDE crashed
								If .FMoveDotsIdle = 0 Then .FMoveDotsIdle = g_idle_add(Cast(GSourceFunc, @MoveDotsIdle), Des)
							End If
							g_object_set_data(G_OBJECT(widget), "drawed", Des)
						End If
					End With
				End If
				Return False
			#endif
		End Function
		
		Function Designer.HookChildProc(widget As GtkWidget Ptr, Event As GdkEvent Ptr, user_data As Any Ptr) As Boolean
	#else
		Function Designer.HookChildProc(hDlg As HWND, uMsg As UINT, wParam As WPARAM, lParam As LPARAM) As LRESULT
	#endif
		If FormClosing Then Return False
		Static As My.Sys.Forms.Designer Ptr Des
		#ifdef __USE_GTK__
			Des = user_data
		#else
			Des = GetProp(hDlg, "@@@Designer")
		#endif
		If Des Then
			#ifndef __USE_GTK__
				Dim As ..Point P
			#endif
			With *Des
				#ifdef __USE_GTK__
					Static LeavesCount As Integer
					#ifdef __USE_GTK4__
						Select Case gtk4compat_event_type(Event)
					#else
						Select Case Event->type
					#endif
					Case GDK_ENTER_NOTIFY
						If GTK_IS_EVENT_BOX(widget) Then
							LeavesCount += 1
							If LeavesCount = 2 Then
								.MouseDown(0, 0, 0, g_object_get_data(G_OBJECT(widget), "@@@Control2"))
								.MouseUp(0, 0, 0)
							End If
						End If
					Case GDK_LEAVE_NOTIFY
						LeavesCount = 0
				#else
					Select Case uMsg
					Case WM_NCHITTEST
						Dim As SymbolsType Ptr st = .Symbols(.SelectedControl)
						If st AndAlso st->IsControlFunc AndAlso CInt(Not st->IsControlFunc(.SelectedControl)) Then
							Return HTTRANSPARENT
						End If
					Case WM_GETDLGCODE: 'Return DLGC_WANTCHARS Or DLGC_WANTALLKEYS Or DLGC_WANTARROWS Or DLGC_WANTTAB
				#endif
					#ifdef __USE_GTK__
					Case GDK_EXPOSE
						Return False
						'					Case GDK_VISIBILITY_NOTIFY
						'						If Event->visibility.state = GDK_VISIBILITY_UNOBSCURED OrElse Event->visibility.state = GDK_VISIBILITY_PARTIAL Then
						'							If .FSelControl = widget Then
						'								.MoveDots .SelectedControl
						'							End If
						'						End If
					#else
					Case WM_PAINT, WM_ERASEBKGND
						Select Case GetClassNameOf(hDlg)
						Case "ToolBar", "ToolPalette"
							.DrawToolBar hDlg
							Return 1
						Case "Static", "STATIC", "static"
							'ReportLine/ReportShape oddiy STATIC oynalar - ularni o'zimiz chizamiz.
							If .IsReportDesigner Then
								Dim As Any Ptr Ctl = .GetControl(hDlg)
								Dim As SymbolsType Ptr stCtl = .Symbols(Ctl)
								If stCtl AndAlso stCtl->ReadPropertyFunc Then
									Dim As String ItemClass = WGet(stCtl->ReadPropertyFunc(Ctl, "ClassName"))
									If ItemClass = "ReportLine" OrElse ItemClass = "ReportShape" OrElse ItemClass = "ReportImage" Then
										'Fon ham WM_PAINT ichida chiziladi - alohida o'chirish shart emas.
										If uMsg = WM_PAINT Then .DrawReportItem(hDlg, Ctl, ItemClass)
										Return 1
									End If
								End If
							End If
						End Select
					#endif
					#ifdef __USE_GTK__
					Case GDK_2BUTTON_PRESS ', GDK_DOUBLE_BUTTON_PRESS
						Dim As Integer x, y
						GetPosToClient widget, .layoutwidget, @x, @y
						#ifdef __USE_GTK4__
							.DblClick(.UnScaleX(gtk4compat_event_x(Event) + x), .UnScaleY(gtk4compat_event_y(Event) + y), gdk_event_get_modifier_state(Event), g_object_get_data(G_OBJECT(widget), "@@@Control2"))
						#else
							.DblClick(.UnScaleX(Event->motion.x + x), .UnScaleY(Event->motion.y + y), Event->motion.state, g_object_get_data(G_OBJECT(widget), "@@@Control2"))
						#endif
						Return True
					#else
					Case WM_LBUTTONDBLCLK
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						.DblClick(.UnScaleX(P.X), .UnScaleY(P.Y), wParam And &HFFFF )
						'Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_PRESS
					#else
					Case WM_LBUTTONDOWN
					#endif
					#ifdef __USE_GTK__
						Dim As Integer x, y
						GetPosToClient widget, .layoutwidget, @x, @y
						#ifdef __USE_GTK4__
							.MouseDown(.UnScaleX(gtk4compat_event_x(Event) + x), .UnScaleY(gtk4compat_event_y(Event) + y), gdk_event_get_modifier_state(Event), g_object_get_data(G_OBJECT(widget), "@@@Control2"))
						#else
							.MouseDown(.UnScaleX(Event->button.x + x), .UnScaleY(Event->button.y + y), Event->button.state, g_object_get_data(G_OBJECT(widget), "@@@Control2"))
						#endif
						#ifdef __USE_GTK4__
							If GTK_IS_NOTEBOOK(widget) AndAlso gtk4compat_event_y(Event) < 20 Then
						#else
							If GTK_IS_NOTEBOOK(widget) AndAlso Event->button.y < 20 Then
						#endif
							Return False
						Else
							Return True
						End If
					#else
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						.MouseDown(.UnScaleX(P.X), .UnScaleY(P.Y), wParam And &HFFFF, GetProp(hDlg, "MFFControl"))
						'Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_RELEASE
					#else
					Case WM_LBUTTONUP
					#endif
					#ifdef __USE_GTK__
						Dim As Integer x, y
						GetPosToClient widget, .layoutwidget, @x, @y
						#ifdef __USE_GTK4__
							.MouseUp(.UnScaleX(gtk4compat_event_x(Event) + x), .UnScaleY(gtk4compat_event_y(Event) + y), gdk_event_get_modifier_state(Event))
						#else
							.MouseUp(.UnScaleX(Event->button.x + x), .UnScaleY(Event->button.y + y), Event->button.state)
						#endif
						#ifdef __USE_GTK4__
							If gtk4compat_event_button(Event) = 3 Then
						#else
							If Event->button.button = 3 Then
						#endif
							.ChangeFirstMenuItem
							#ifdef __USE_GTK4__
								' The menu belongs to the form: a popover of a control (e.g. of the label of a button)
								' blocks the events of the designer after it is closed
								mnuDesigner.Popup(.UnScaleX(gtk4compat_event_x(Event) + x), .UnScaleY(gtk4compat_event_y(Event) + y), @Type<Message>(Des, .layoutwidget, Event, False))
							#else
								mnuDesigner.Popup(.UnScaleX(Event->button.x), .UnScaleY(Event->button.y), @Type<Message>(Des, widget, Event, False))
							#endif
						End If
						#ifdef __USE_GTK4__
							If GTK_IS_NOTEBOOK(widget) AndAlso .UnScaleY(gtk4compat_event_y(Event)) < 20 Then
						#else
							If GTK_IS_NOTEBOOK(widget) AndAlso .UnScaleY(Event->button.y) < 20 Then
						#endif
							Return False
						Else
							Return True
						End If
					#else
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						.MouseUp(GetXY(.UnScaleX(P.X)), GetXY(.UnScaleY(P.Y)), wParam And &HFFFF )
						'Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_MOTION_NOTIFY
					#else
					Case WM_MOUSEMOVE
					#endif
					#ifdef __USE_GTK__
						Dim As Integer x, y
						GetPosToClient widget, .layoutwidget, @x, @y
						.FOverControl = widget
						#ifdef __USE_GTK4__
							.MouseMove(.UnScaleX(gtk4compat_event_x(Event) + x), .UnScaleY(gtk4compat_event_y(Event) + y), gdk_event_get_modifier_state(Event))
						#else
							.MouseMove(.UnScaleX(Event->button.x + x), .UnScaleY(Event->button.y + y), Event->button.state)
						#endif
						Return True
					#else
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						.MouseMove(GetXY(.UnScaleX(P.X)), GetXY(.UnScaleY(P.Y)), wParam And &HFFFF )
						'Return 0
					#endif
					#ifndef __USE_GTK__
					Case WM_RBUTTONUP
						'if .FSelControl <> .FDialog then
						Dim As ..Point P
						P.X = LoWord(lParam)
						P.Y = HiWord(lParam)
						ClientToScreen(hDlg, @P)
						'mnuDesigner.Popup(P.x, P.y)
						.ChangeFirstMenuItem
						TrackPopupMenu(mnuDesigner.Handle, 0, P.X, P.Y, 0, hDlg, 0)
						'end if
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_KEY_PRESS
					#else
					Case WM_KEYDOWN
					#endif
					#ifdef __USE_GTK__
						#ifdef __USE_GTK4__
							.KeyDown(gtk4compat_event_keyval(Event), gdk_event_get_modifier_state(Event), g_object_get_data(G_OBJECT(widget), "@@@Control2"))
						#else
							.KeyDown(Event->key.keyval, Event->key.state, g_object_get_data(G_OBJECT(widget), "@@@Control2"))
						#endif
					#else
						.KeyDown(wParam, 0)
					#endif
					#ifndef __USE_GTK__
					Case WM_COMMAND
						If IsWindow(Cast(HWND, lParam)) Then
						Else
							.GetPopupMenuItems
							Dim As MenuItem Ptr mi
							For i As Integer = 0 To .FPopupMenuItems.Count -1
								mi = .FPopupMenuItems.Items[i]
								If mi->Command = LoWord(wParam) Then
									If mi->OnClick Then mi->OnClick(*mi->Designer, *mi)
									Exit For
								End If
							Next i
							'							If HiWord(wParam) = 0 Then
							'								Select Case LoWord(wParam)
							'								Case 10: .DeleteControl()
							'								Case 11: 'MessageBox(.FDialog, "Not implemented yet.","Designer", 0)
							'								Case 12: .CopyControl()
							'								Case 13: .CutControl()
							'								Case 14: .PasteControl()
							'								Case 16: .BringToFront()
							'								Case 17: .SendToBack()
							'								Case 19: If Des->OnClickProperties Then Des->OnClickProperties(*Des, .GetControl(.FSelControl))
							'								End Select
							'							End If
						End If '
						'						''''Call and execute the based commands of dialogue.
						'						'return CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, wParam, lParam)
						'						'''if don't want to call
						'						'return 0
					#endif
					#ifndef __USE_GTK__
					Case WM_NCDESTROY
						Return 0
					#endif
				End Select
			End With
		End If
		#ifdef __USE_GTK__
			Return True
		#else
			Return CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, wParam, lParam)
		#endif
		'#Else
		'Dim As Any Ptr Ctrl = Cast(Any Ptr, GetWindowLongPtr(hDlg, GWLP_USERDATA))
		'If Ctrl <> 0 AndAlso Des <> 0 AndAlso Des->ReadPropertyFunc <> 0 AndAlso QWString(Des->ReadPropertyFunc(Ctrl, "ClassAncestor")) = "" Then
		'Select Case uMsg
		
		'case WM_MOUSEFIRST to WM_MOUSELAST
		'	return true
		'case WM_NCHITTEST
		'	return HTTRANSPARENT
		'case WM_KEYFIRST to WM_KEYLAST
		'	return 0
		'end select
		'End If
		'return CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, wParam, lParam)
		'#EndIf
	End Function
	
	Public Sub Designer.AlignLefts
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiLeft = iLeft
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.AlignCenters
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiLeft = iLeft + iWidth / 2 - iiWidth / 2
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.AlignRights
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiLeft = iLeft + iWidth - iiWidth
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.AlignTops
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiTop = iTop
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.AlignMiddles
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiTop = iTop + iHeight / 2 - iiHeight / 2
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.AlignBottoms
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiTop = iTop + iHeight - iiHeight
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.AlignToGrid
		If Components.Count > 0 Then
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiLeft = Int(iiLeft / GridSize) * GridSize
				iiTop = Int(iiTop / GridSize) * GridSize
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.MakeSameSizeWidth
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiWidth = iWidth
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.MakeSameSizeHeight
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiHeight = iHeight
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.MakeSameSizeBoth
		If Components.Count > 0 Then
			Dim As Integer iLeft, iTop, iWidth, iHeight
			GetControlBounds(SelectedControl, iLeft, iTop, iWidth, iHeight)
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiWidth = iWidth
				iiHeight = iHeight
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.SizeToGrid
		If Components.Count > 0 Then
			For i As Integer = 0 To SelectedControls.Count - 1
				Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
				GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				iiLeft = Int(iiLeft / GridSize) * GridSize
				iiTop = Int(iiTop / GridSize) * GridSize
				iiWidth = Int(iiWidth / GridSize) * GridSize
				iiHeight = Int(iiHeight / GridSize) * GridSize
				SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
				If OnModified Then OnModified(This, SelectedControls.Items[i], , , , iiLeft, iiTop, iiWidth, iiHeight)
			Next
			MoveDots SelectedControl
		End If
	End Sub
	
	Public Sub Designer.HorizontalSpacingMakeEqual
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 3 Then Exit Sub
		Dim As Integer iMin, iMax, iLefts, iWidths, iAverage, iIndex
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
			iWidths += iiWidth
		Next
		iListOfLefts.Sort
		iMin = iListOfLefts.Item(0)
		iMax = iListOfLefts.Item(iCount - 1)
		iIndex = iListOfWidths.IndexOfObject(iListOfLefts.Object(iCount - 1))
		iWidths -= iListOfWidths.Item(iIndex)
		iAverage = (iMax - iMin - iWidths) / (iCount - 1)
		iIndex = iListOfWidths.IndexOfObject(iListOfLefts.Object(0))
		iLefts = iMin + iListOfWidths.Item(iIndex)
		For i As Integer = 1 To iCount - 2
			Ctrl = iListOfLefts.Object(i)
			iIndex = iListOfTops.IndexOfObject(Ctrl)
			iLefts += iAverage
			iiLeft = iLefts
			iiTop = iListOfTops.Item(iIndex)
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
			iLefts += iiWidth
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.HorizontalSpacingIncrease
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 2 Then Exit Sub
		Dim As Integer iIndex
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
		Next
		iListOfLefts.Sort
		For i As Integer = 1 To iCount - 1
			Ctrl = iListOfLefts.Object(i)
			iIndex = iListOfTops.IndexOfObject(Ctrl)
			iiLeft = iListOfLefts.Item(i) + GridSize * i
			iiTop = iListOfTops.Item(iIndex)
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.HorizontalSpacingDecrease
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 2 Then Exit Sub
		Dim As Integer iIndex
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
		Next
		iListOfLefts.Sort
		For i As Integer = 1 To iCount - 1
			Ctrl = iListOfLefts.Object(i)
			iIndex = iListOfTops.IndexOfObject(Ctrl)
			iiLeft = iListOfLefts.Item(i) - GridSize * i
			iiTop = iListOfTops.Item(iIndex)
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.HorizontalSpacingRemove
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 2 Then Exit Sub
		Dim As Integer iIndex, iLefts
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
		Next
		iListOfLefts.Sort
		iIndex = iListOfWidths.IndexOfObject(iListOfLefts.Object(0))
		iLefts = iListOfLefts.Item(0) + iListOfWidths.Item(iIndex)
		For i As Integer = 1 To iCount - 1
			Ctrl = iListOfLefts.Object(i)
			iIndex = iListOfTops.IndexOfObject(Ctrl)
			iiLeft = iLefts
			iiTop = iListOfTops.Item(iIndex)
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
			iLefts += iiWidth
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.VerticalSpacingMakeEqual
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 3 Then Exit Sub
		Dim As Integer iMin, iMax, iTops, iHeights, iAverage, iIndex
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
			iHeights += iiHeight
		Next
		iListOfTops.Sort
		iMin = iListOfTops.Item(0)
		iMax = iListOfTops.Item(iCount - 1)
		iIndex = iListOfHeights.IndexOfObject(iListOfTops.Object(iCount - 1))
		iHeights -= iListOfHeights.Item(iIndex)
		iAverage = (iMax - iMin - iHeights) / (iCount - 1)
		iIndex = iListOfHeights.IndexOfObject(iListOfTops.Object(0))
		iTops = iMin + iListOfHeights.Item(iIndex)
		For i As Integer = 1 To iCount - 2
			Ctrl = iListOfTops.Object(i)
			iIndex = iListOfLefts.IndexOfObject(Ctrl)
			iTops += iAverage
			iiLeft = iListOfLefts.Item(iIndex)
			iiTop = iTops
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
			iTops += iiHeight
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.VerticalSpacingIncrease
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 2 Then Exit Sub
		Dim As Integer iIndex
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
		Next
		iListOfTops.Sort
		For i As Integer = 1 To iCount - 1
			Ctrl = iListOfTops.Object(i)
			iIndex = iListOfLefts.IndexOfObject(Ctrl)
			iiLeft = iListOfLefts.Item(iIndex)
			iiTop = iListOfTops.Item(i) + GridSize * i
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.VerticalSpacingDecrease
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 2 Then Exit Sub
		Dim As Integer iIndex
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
		Next
		iListOfTops.Sort
		For i As Integer = 1 To iCount - 1
			Ctrl = iListOfTops.Object(i)
			iIndex = iListOfLefts.IndexOfObject(Ctrl)
			iiLeft = iListOfLefts.Item(iIndex)
			iiTop = iListOfTops.Item(i) - GridSize * i
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.VerticalSpacingRemove
		If Components.Count = 0 Then Exit Sub
		Dim As Integer iCount = SelectedControls.Count
		If iCount < 2 Then Exit Sub
		Dim As Integer iIndex, iTops
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		Dim As IntegerList iListOfLefts, iListOfTops, iListOfWidths, iListOfHeights
		Dim As Any Ptr Ctrl
		For i As Integer = 0 To iCount - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iListOfLefts.Add iiLeft, SelectedControls.Items[i]
			iListOfTops.Add iiTop, SelectedControls.Items[i]
			iListOfWidths.Add iiWidth, SelectedControls.Items[i]
			iListOfHeights.Add iiHeight, SelectedControls.Items[i]
		Next
		iListOfTops.Sort
		iIndex = iListOfHeights.IndexOfObject(iListOfTops.Object(0))
		iTops = iListOfTops.Item(0) + iListOfHeights.Item(iIndex)
		For i As Integer = 1 To iCount - 1
			Ctrl = iListOfTops.Object(i)
			iIndex = iListOfLefts.IndexOfObject(Ctrl)
			iiLeft = iListOfLefts.Item(iIndex)
			iiTop = iTops
			iiWidth = iListOfWidths.Item(iIndex)
			iiHeight = iListOfHeights.Item(iIndex)
			SetControlBounds(Ctrl, iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
			iTops += iiHeight
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.CenterInParentHorizontally
		Dim As SymbolsType Ptr st = Symbols(SelectedControl)
		If st = 0 OrElse st->ReadPropertyFunc = 0 Then Exit Sub
		Dim As Any Ptr ParentCtrl = st->ReadPropertyFunc(SelectedControl, "Parent")
		If ParentCtrl = 0 Then Exit Sub
		Dim As Integer iLeft, iTop, iWidth, iHeight
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		GetControlBounds(ParentCtrl, iLeft, iTop, iWidth, iHeight)
		For i As Integer = 0 To SelectedControls.Count - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iiLeft = (iWidth - iiWidth) / 2
			SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Sub Designer.CenterInParentVertically
		Dim As SymbolsType Ptr st = Symbols(SelectedControl)
		If st = 0 OrElse st->ReadPropertyFunc = 0 Then Exit Sub
		Dim As Any Ptr ParentCtrl = st->ReadPropertyFunc(SelectedControl, "Parent")
		If ParentCtrl = 0 Then Exit Sub
		Dim As Integer iLeft, iTop, iWidth, iHeight
		Dim As Integer iiLeft, iiTop, iiWidth, iiHeight
		GetControlBounds(ParentCtrl, iLeft, iTop, iWidth, iHeight)
		For i As Integer = 0 To SelectedControls.Count - 1
			GetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			iiTop = (iHeight - iiHeight) / 2
			SetControlBounds(SelectedControls.Items[i], iiLeft, iiTop, iiWidth, iiHeight)
			If OnModified Then OnModified(This, Ctrl, , , , iiLeft, iiTop, iiWidth, iiHeight)
		Next
		MoveDots SelectedControl
	End Sub
	
	Public Property Designer.LockControls As Boolean
		Return FLockControls
	End Property
	
	Public Property Designer.LockControls(Value As Boolean)
		FLockControls = Value
	End Property
	
	Sub Designer.BringToFront(Ctrl As Any Ptr = 0)
		Dim As SymbolsType Ptr st = Symbols(SelectedControl)
		#ifdef __USE_GTK__
			If st <> 0 AndAlso CInt(st->ReadPropertyFunc <> 0) AndAlso CInt(st->ReadPropertyFunc(SelectedControl, "Parent")) AndAlso CInt(st->ReadPropertyFunc(st->ReadPropertyFunc(SelectedControl, "Parent"), "layoutwidget")) Then
				Dim As Integer iLeft = QInteger(st->ReadPropertyFunc(SelectedControl, "Left")), iTop = QInteger(st->ReadPropertyFunc(SelectedControl, "Top"))
				Dim As GtkWidget Ptr CtrlWidget = st->ReadPropertyFunc(SelectedControl, "widget")
				Dim As Any Ptr ParentCtrl = st->ReadPropertyFunc(SelectedControl, "Parent")
				Dim As SymbolsType Ptr stParent = Symbols(ParentCtrl)
				If stParent->ReadPropertyFunc Then
					Dim As GtkWidget Ptr LayoutWidget = stParent->ReadPropertyFunc(ParentCtrl, "layoutwidget")
					If GTK_IS_SCROLLED_WINDOW(gtk_widget_get_parent(CtrlWidget)) OrElse GTK_IS_EVENT_BOX(gtk_widget_get_parent(CtrlWidget)) Then
						CtrlWidget = gtk_widget_get_parent(CtrlWidget)
					End If
					g_object_ref(CtrlWidget)
					gtk_container_remove(GTK_CONTAINER(LayoutWidget), CtrlWidget)
					gtk_layout_put(GTK_LAYOUT(LayoutWidget), CtrlWidget, iLeft, iTop)
				End If
			End If
		#else
			If Ctrl = 0 Then
				SetWindowPos FSelControl, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE Or SWP_NOSIZE
			ElseIf Symbols(Ctrl) AndAlso Symbols(Ctrl)->ReadPropertyFunc Then
				SetWindowPos *Cast(HWND Ptr, Symbols(Ctrl)->ReadPropertyFunc(Ctrl, "Handle")), HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE Or SWP_NOSIZE
			End If
		#endif
		If Ctrl = 0 AndAlso st AndAlso st->ReadPropertyFunc AndAlso st->WritePropertyFunc AndAlso st->ReadPropertyFunc(SelectedControl, "Parent") Then
			Dim As Any Ptr ParentCtrl = st->ReadPropertyFunc(SelectedControl, "Parent"), CtrlAfter
			Dim As SymbolsType Ptr stParent = Symbols(ParentCtrl)
			If stParent->ReadPropertyFunc AndAlso stParent->ControlByIndexFunc Then
				Dim As Integer ControlCount = QInteger(stParent->ReadPropertyFunc(ParentCtrl, "ControlCount"))
				If ControlCount > 1 Then
					Dim As Integer newIndex = ControlCount - 1
					CtrlAfter = stParent->ControlByIndexFunc(ParentCtrl, newIndex)
					If SelectedControl <> CtrlAfter Then
						st->WritePropertyFunc(SelectedControl, "ControlIndex", @newIndex)
						If OnModified Then OnModified(This, SelectedControl, , , CtrlAfter)
					End If
				End If
			End If
		End If
	End Sub
	
	Sub Designer.SendToBack(Ctrl As Any Ptr = 0)
		Dim As SymbolsType Ptr st = Symbols(SelectedControl)
		#ifdef __USE_GTK__
			If st AndAlso st->ReadPropertyFunc AndAlso st->ReadPropertyFunc(SelectedControl, "Parent") Then
				Dim As Integer iLeft, iTop
				Dim As Any Ptr ParentCtrl = st->ReadPropertyFunc(SelectedControl, "Parent"), Ctrl
				Dim As SymbolsType Ptr stParent = Symbols(ParentCtrl)
				Dim As GtkWidget Ptr CtrlWidget, CurrentWidget = st->ReadPropertyFunc(SelectedControl, "widget")
				If stParent AndAlso stParent->ReadPropertyFunc AndAlso stParent->ControlByIndexFunc Then
					Dim As GtkWidget Ptr LayoutWidget = stParent->ReadPropertyFunc(ParentCtrl, "layoutwidget")
					For i As Integer = 0 To QInteger(stParent->ReadPropertyFunc(ParentCtrl, "ControlCount")) - 1
						Ctrl = stParent->ControlByIndexFunc(ParentCtrl, i)
						Dim As SymbolsType Ptr st = Symbols(Ctrl)
						If st AndAlso st->ReadPropertyFunc Then
							CtrlWidget = st->ReadPropertyFunc(Ctrl, "widget")
							If CurrentWidget <> CtrlWidget Then
								If GTK_IS_SCROLLED_WINDOW(gtk_widget_get_parent(CtrlWidget)) OrElse GTK_IS_EVENT_BOX(gtk_widget_get_parent(CtrlWidget)) Then
									CtrlWidget = gtk_widget_get_parent(CtrlWidget)
								End If
								iLeft = QInteger(st->ReadPropertyFunc(Ctrl, "Left"))
								iTop = QInteger(st->ReadPropertyFunc(Ctrl, "Top"))
								g_object_ref(CtrlWidget)
								gtk_container_remove(GTK_CONTAINER(LayoutWidget), CtrlWidget)
								gtk_layout_put(GTK_LAYOUT(LayoutWidget), CtrlWidget, iLeft, iTop)
							End If
						End If
					Next
				End If
			End If
		#else
			If Ctrl = 0 Then
				SetWindowPos FSelControl, HWND_BOTTOM, 0, 0, 0, 0, SWP_NOMOVE Or SWP_NOSIZE
			ElseIf Symbols(Ctrl) AndAlso Symbols(Ctrl)->ReadPropertyFunc Then
				SetWindowPos *Cast(HWND Ptr, Symbols(Ctrl)->ReadPropertyFunc(Ctrl, "Handle")), HWND_BOTTOM, 0, 0, 0, 0, SWP_NOMOVE Or SWP_NOSIZE
			End If
		#endif
		If st AndAlso st->ReadPropertyFunc AndAlso st->WritePropertyFunc AndAlso st->ReadPropertyFunc(SelectedControl, "Parent") Then
			Dim As Any Ptr ParentCtrl = st->ReadPropertyFunc(SelectedControl, "Parent"), Ctrl
			Dim As SymbolsType Ptr stParent = Symbols(ParentCtrl)
			If stParent AndAlso stParent->ReadPropertyFunc AndAlso stParent->ControlByIndexFunc AndAlso QInteger(stParent->ReadPropertyFunc(ParentCtrl, "ControlCount")) > 1 Then
				Dim As Integer NewIndex = 0
				Ctrl = stParent->ControlByIndexFunc(ParentCtrl, NewIndex)
				If SelectedControl <> Ctrl Then
					st->WritePropertyFunc(SelectedControl, "ControlIndex", @NewIndex)
					If OnModified Then OnModified(This, SelectedControl, , Ctrl)
				End If
			End If
		End If
	End Sub
	
	Function Designer.EnumPopupMenuItems(ByRef Item As MenuItem) As Boolean
		FPopupMenuItems.Add Item
		For i As Integer = 0 To Item.Count -1
			EnumPopupMenuItems *Item.Item(i)
		Next i
		Return True
	End Function
	
	Sub Designer.GetPopupMenuItems
		FPopupMenuItems.Clear
		If Parent AndAlso Parent->ContextMenu Then
			For i As Integer = 0 To Parent->ContextMenu->Count -1
				EnumPopupMenuItems *Parent->ContextMenu->Item(i)
			Next i
		End If
	End Sub
	
	#ifdef __USE_GTK__
		Function Designer.HookDialogProc(widget As GtkWidget Ptr, Event As GdkEvent Ptr, user_data As Any Ptr) As Boolean
	#else
		Function Designer.HookDialogProc(hDlg As HWND, uMsg As UINT, wParam As WPARAM, lParam As LPARAM) As LRESULT
	#endif
		Static As Boolean bCtrl, bShift
		Static As Any Ptr Ctrl
		Static As My.Sys.Forms.Designer Ptr Des
		#ifdef __USE_GTK__
			#ifdef __USE_GTK4__
				bShift = gdk_event_get_modifier_state(Event) And GDK_SHIFT_MASK
			#else
				bShift = Event->key.state And GDK_SHIFT_MASK
			#endif
			#ifdef __USE_GTK4__
				bCtrl = gdk_event_get_modifier_state(Event) And GDK_CONTROL_MASK
			#else
				bCtrl = Event->key.state And GDK_CONTROL_MASK
			#endif
			Des = user_data
			'If ReadPropertyFunc Then Des = ReadPropertyFunc(Ctrl, "ControlDesigner")
		#else
			bShift = GetKeyState(VK_SHIFT) And 8000
			bCtrl = GetKeyState(VK_CONTROL) And 8000
			Des = GetProp(hDlg, "@@@Designer")
		#endif
		If Des Then
			With *Des
				#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						Select Case gtk4compat_event_type(Event)
					#else
						Select Case Event->type
					#endif
				#else
					Select Case uMsg
				#endif
					#ifndef __USE_GTK__
					Case WM_ERASEBKGND
						'WM_PAINT below repaints the whole client area - erasing here too would
						'paint everything twice per update and make the surface flicker.
						Return 1
					Case WM_PAINT
						'Function = CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, wParam, lParam)
						Select Case hDlg
						Case .FDialog
							'Oddiy Form dizaynerida ham shu yerga keladi - u yerda bandlar yo'q.
							If .IsReportDesigner Then .DrawReport Else .DrawThis
							Return 1
						Case Else
							.DrawThis
							Return 1
						End Select
						'Exit Function
					Case WM_CTLCOLORSTATIC
						'ReportField/ReportLabel: Transparent = True bo'lsa fon sifatida Report yuzasining
						'o'zi (nuqtali to'r bilan) ko'rinadi, aks holda BackColor bilan bo'yaladi.
						If .IsReportDesigner Then
							Dim As HWND hCtl = Cast(HWND, lParam)
							Dim As HDC hdcCtl = Cast(HDC, wParam)
							Dim As Any Ptr Ctl = .GetControl(hCtl)
							Dim As SymbolsType Ptr stCtl = .Symbols(Ctl)
							Dim As Any Ptr pTransparent
							If stCtl AndAlso stCtl->ReadPropertyFunc Then pTransparent = stCtl->ReadPropertyFunc(Ctl, "Transparent")
							If pTransparent Then
								Dim As Integer CtlBack = -1
								Dim As Any Ptr pCtlBack = stCtl->ReadPropertyFunc(Ctl, "BackColor")
								If pCtlBack Then CtlBack = QInteger(pCtlBack)
								If QBoolean(pTransparent) OrElse CtlBack = -1 Then
									SetBkMode(hdcCtl, TRANSPARENT)
									Return Cast(LRESULT, .ReportSurfaceBrush(hCtl, hdcCtl))
								Else
									SetBkMode(hdcCtl, OPAQUE)
									SetBkColor(hdcCtl, CtlBack)
									SetDCBrushColor(hdcCtl, CtlBack)
									Return Cast(LRESULT, GetStockObject(DC_BRUSH))
								End If
							End If
						End If
					Case WM_NCHITTEST
						Return HTTRANSPARENT
					Case WM_NCCALCSIZE
						If .TopMenuHeight <> 0 Then
							Dim As LPNCCALCSIZE_PARAMS pncc = Cast(LPNCCALCSIZE_PARAMS, lParam)
							'pncc->rgrc[0] Is the New rectangle
							'pncc->rgrc[1] Is the old rectangle
							'pncc->rgrc[2] Is the client rectangle
							Des->TopMenu->SetBounds(.UnScaleX(pncc->rgrc(2).Left), .UnScaleY(pncc->rgrc(2).Top) - .TopMenuHeight, .UnScaleX(pncc->rgrc(2).Right - pncc->rgrc(2).Left), .TopMenuHeight)
							pncc->rgrc(0).Top += .ScaleY(.TopMenuHeight)
						End If
					Case WM_SIZE
						SendMessage GetParent(hDlg), WM_SIZE, 0, 0
					Case WM_SYSCOMMAND
						Return 0
					Case WM_SETCURSOR
						Return 0
					Case WM_GETDLGCODE: 'Return DLGC_WANTCHARS Or DLGC_WANTALLKEYS Or DLGC_WANTARROWS Or DLGC_WANTTAB
					#endif
					#ifdef __USE_GTK__
					Case GDK_2BUTTON_PRESS ', GDK_DOUBLE_BUTTON_PRESS
						#ifdef __USE_GTK4__
							.DblClick(.UnScaleX(gtk4compat_event_x(Event)), .UnScaleY(gtk4compat_event_y(Event)), gdk_event_get_modifier_state(Event))
						#else
							.DblClick(.UnScaleX(Event->motion.x), .UnScaleY(Event->motion.y), Event->motion.state)
						#endif
						Return True
					#else
					Case WM_LBUTTONDBLCLK
						.DblClick(.UnScaleX(LoWord(lParam)), .UnScaleY(HiWord(lParam)), wParam And &HFFFF)
						'Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_PRESS
						#ifdef __USE_GTK4__
							.MouseDown(.UnScaleX(gtk4compat_event_x(Event)), .UnScaleY(gtk4compat_event_y(Event)), gdk_event_get_modifier_state(Event))
						#else
							.MouseDown(.UnScaleX(Event->button.x), .UnScaleY(Event->button.y), Event->button.state)
						#endif
						Return True
					#else
					Case WM_LBUTTONDOWN
						.MouseDown(.UnScaleX(LoWord(lParam)), .UnScaleY(HiWord(lParam)), wParam And &HFFFF )
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_RELEASE
						#ifdef __USE_GTK4__
							.MouseUp(.UnScaleX(gtk4compat_event_x(Event)), .UnScaleY(gtk4compat_event_y(Event)), gdk_event_get_modifier_state(Event))
						#else
							.MouseUp(.UnScaleX(Event->button.x), .UnScaleY(Event->button.y), Event->button.state)
						#endif
						#ifdef __USE_GTK4__
							If gtk4compat_event_button(Event) = 3 Then
						#else
							If Event->button.button = 3 Then
						#endif
							.ChangeFirstMenuItem
							#ifdef __USE_GTK4__
								mnuDesigner.Popup(gtk4compat_event_x(Event), gtk4compat_event_y(Event), @Type<Message>(Des, widget, Event, False))
							#else
								mnuDesigner.Popup(Event->button.x, Event->button.y, @Type<Message>(Des, widget, Event, False))
							#endif
						End If
						Return True
					#else
					Case WM_LBUTTONUP
						.MouseUp(.UnScaleX(LoWord(lParam)), .UnScaleY(HiWord(lParam)), wParam And &HFFFF )
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_MOTION_NOTIFY
						.FOverControl = widget
						#ifdef __USE_GTK4__
							.MouseMove(.UnScaleX(gtk4compat_event_x(Event)), .UnScaleY(gtk4compat_event_y(Event)), gdk_event_get_modifier_state(Event))
						#else
							.MouseMove(.UnScaleX(Event->button.x), .UnScaleY(Event->button.y), Event->button.state)
						#endif
						Return True
					#else
					Case WM_MOUSEMOVE
						.MouseMove(.UnScaleX(LoWord(lParam)), .UnScaleY(HiWord(lParam)), wParam And &HFFFF )
						'Return 0
					#endif
					#ifndef __USE_GTK__
					Case WM_RBUTTONUP
						'if .FSelControl <> .FDialog then
						Dim As ..Point P
						P.X = LoWord(lParam)
						P.Y = HiWord(lParam)
						ClientToScreen(hDlg, @P)
						.ChangeFirstMenuItem
						TrackPopupMenu(mnuDesigner.Handle, 0, P.X, P.Y, 0, hDlg, 0)
						'end if
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_KEY_PRESS
						#ifdef __USE_GTK4__
							.KeyDown(gtk4compat_event_keyval(Event), gdk_event_get_modifier_state(Event))
						#else
							.KeyDown(Event->key.keyval, Event->key.state)
						#endif
						Return True
						'Select Case event->Key.keyval
					#else
					Case WM_KEYDOWN
						.KeyDown(wParam, 0)
						'Select Case wParam
					#endif
					'					Case Keys.Key_Delete
					'						If Des->FSelControl <> Des->FDialog Then Des->DeleteControl(Des->SelectedControl)
					'					Case Keys.Key_Left, Keys.Key_Right, Keys.Key_Up, Keys.Key_Down
					'						Dim As Integer FLeft, FTop, FWidth, FHeight
					'						Dim As Integer FStepX = Des->FStepX
					'						Dim As Integer FStepY = Des->FStepY
					'						If bCtrl Then FStepX = 1: FStepY = 1
					'						#IfDef __USE_GTK__
					'						#Else
					'							Dim As POINT P
					'							Dim As RECT R
					'							GetWindowRect(Des->FSelControl, @R)
					'							P.X     = R.Left
					'							P.Y     = R.Top
					'							FWidth  = R.Right - R.Left
					'							FHeight = R.Bottom - R.Top
					'							ScreenToClient(GetParent(Des->FSelControl), @P)
					'							FLeft   = P.X
					'							FTop    = P.Y
					'							If bShift Then
					'								Select Case wParam
					'								Case Keys.Key_Left: MoveWindow(Des->FSelControl, FLeft, FTop, FWidth - FStepX, FHeight, True)
					'								Case Keys.Key_Right: MoveWindow(Des->FSelControl, FLeft, FTop, FWidth + FStepX, FHeight, True)
					'								Case Keys.Key_Up: MoveWindow(Des->FSelControl, FLeft, FTop, FWidth, FHeight - FStepY, True)
					'								Case Keys.Key_Down: MoveWindow(Des->FSelControl, FLeft, FTop, FWidth, FHeight + FStepY, True)
					'								End Select
					'							ElseIf Des->FSelControl <> Des->Dialog Then
					'								Select Case wParam
					'								Case Keys.Key_Left: MoveWindow(Des->FSelControl, FLeft - FStepX, FTop, FWidth, FHeight, True)
					'								Case Keys.Key_Right: MoveWindow(Des->FSelControl, FLeft + FStepX, FTop, FWidth, FHeight, True)
					'								Case Keys.Key_Up: MoveWindow(Des->FSelControl, FLeft, FTop - FStepY, FWidth, FHeight, True)
					'								Case Keys.Key_Down: MoveWindow(Des->FSelControl, FLeft, FTop + FStepY, FWidth, FHeight, True)
					'								End Select
					'							End If
					'							Des->MoveDots(Des->FSelControl)
					'							If Des->OnModified Then Des->OnModified(*Des, GetControl(Des->FSelControl))
					'						#EndIf
					'					End Select
					#ifndef __USE_GTK__
					Case WM_COMMAND
						If IsWindow(Cast(HWND, lParam)) Then
						Else
							.GetPopupMenuItems
							Dim As MenuItem Ptr mi
							For i As Integer = 0 To .FPopupMenuItems.Count -1
								mi = .FPopupMenuItems.Items[i]
								If mi->Command = LoWord(wParam) Then
									If mi->OnClick Then mi->OnClick(*mi->Designer, *mi)
									Exit For
								End If
							Next i
							'.Parent->ProcessMessage(Type(Ctrl, FWindow, Msg, wParam, lParam, 0, LoWord(wParam), HiWord(wParam), LoWord(lParam), HiWord(lParam), False))
							'							?LoWord(wParam)
							'							If HiWord(wParam) = 0 Then
							'								Select Case LoWord(wParam)
							'								Case 10: .DeleteControl()
							'								Case 11: 'MessageBox(.FDialog, "Not implemented yet.","Designer", 0)
							'								Case 12: .CopyControl()
							'								Case 13: .CutControl()
							'								Case 14: .PasteControl()
							'								Case 16: .BringToFront()
							'								Case 17: .SendToBack()
							'								Case 19: If Des->OnClickProperties Then Des->OnClickProperties(*Des, .GetControl(.FSelControl))
							'								End Select
							'							End If
						End If '
						''''Call and execute the based commands of dialogue.
						'Return CallWindowProc(GetProp(GetParent(hDlg), "@@@Proc"), hDlg, uMsg, wParam, lParam)
						'''if don't want to call
						'return 0
					Case WM_ACTIVATE
						SendMessage frmMain.Handle, WM_NCACTIVATE, 0, 0
						Return 0
					Case WM_ACTIVATEAPP
						'SendMessage *pfrmMain->Handle, WM_NCACTIVATE, 0, 0
						Return 0
					#endif
				End Select
			End With
		End If
		#ifdef __USE_GTK__
			Return False
		#else
			Return CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, wParam, lParam)
		#endif
	End Function
	
	#ifndef __USE_GTK__
		Function Designer.HookTopMenuProc(hDlg As HWND, uMsg As UINT, WPARAM As WPARAM, LPARAM As LPARAM) As LRESULT
			Static As My.Sys.Forms.Designer Ptr Des
			Des = GetProp(hDlg, "@@@Designer")
			If Des Then
				With *Des
					Static Tracked As Boolean
					Select Case uMsg
					Case WM_PAINT, WM_ERASEBKGND
						.DrawTopMenu
						Return 1
					Case WM_LBUTTONDOWN
						Dim As Integer X = .UnScaleX(LoWord(LPARAM)), Y = .UnScaleY(HiWord(LPARAM)), i, CurRect
						For i = 1 To .RectsCount
							With .Rects(i)
								If X >= .Left And X <= .Right And Y >= .Top And Y <= .Bottom Then
									CurRect = i
									Exit For
								End If
							End With
						Next i
						Dim As SymbolsType Ptr st = 0
						If CurRect > 0 AndAlso CurRect <= .RectsCount Then st = .Symbols(.Ctrls(CurRect))
						If CurRect AndAlso .Ctrls(CurRect) AndAlso st AndAlso st->ReadPropertyFunc AndAlso QWString(st->ReadPropertyFunc(.Ctrls(CurRect), "Caption")) = "-" Then
							CurRect = 0
						ElseIf .ActiveRect <> 0 Then
							.ActiveRect = 0
							RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
							UpdateWindow hDlg
						ElseIf CurRect <> 0 Then
							Dim pCount As Any Ptr = 0
							If st AndAlso st->ReadPropertyFunc Then pCount = st->ReadPropertyFunc(.Ctrls(CurRect), "Count")
							If st AndAlso st->ReadPropertyFunc AndAlso (pCount = 0 OrElse QInteger(pCount) = 0) Then
								If .OnClickMenuItem Then .OnClickMenuItem(*Des, .Ctrls(CurRect))
							Else
								.ActiveRect = CurRect
								RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
								UpdateWindow hDlg
								If st AndAlso st->ReadPropertyFunc Then
									Dim As HMENU Ptr PHANDLE = Cast(HMENU Ptr, st->ReadPropertyFunc(.Ctrls(.ActiveRect), "Handle"))
									If PHANDLE <> 0 Then
										Dim As ..Point P
										P.X = .ScaleX(.Rects(.ActiveRect).Left)
										P.Y = .ScaleY(.Rects(.ActiveRect).Bottom)
										..ClientToScreen(hDlg, @P)
										Var b = TrackPopupMenu(*PHANDLE, TPM_RETURNCMD, P.X, P.Y, 0, hDlg, 0)
										Dim As SymbolsType Ptr stDesignControl = .Symbols(.DesignControl)
										If stDesignControl AndAlso stDesignControl->ReadPropertyFunc Then
											Dim As Any Ptr CurrentMenu = stDesignControl->ReadPropertyFunc(.DesignControl, "Menu")
											If CurrentMenu <> 0 Then
												Dim As SymbolsType Ptr st = .Symbols(CurrentMenu)
												If st AndAlso st->MenuFindByCommandFunc Then
													Dim As Any Ptr mi = st->MenuFindByCommandFunc(CurrentMenu, b)
													If mi <> 0 Then
														If .OnClickMenuItem Then .OnClickMenuItem(*Des, mi)
													End If
												End If
											End If
										End If
										.ActiveRect = 0
										RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
										UpdateWindow hDlg
									End If
								End If
							End If
						End If
					Case WM_COMMAND
					Case WM_LBUTTONUP
					Case WM_MOUSEMOVE
						Dim As Integer X = .UnScaleX(LoWord(LPARAM)), Y = .UnScaleY(HiWord(LPARAM)), i, CurRect
						For i = 1 To .RectsCount
							With .Rects(i)
								If X >= .Left And X <= .Right And Y >= .Top And Y <= .Bottom Then
									CurRect = i
									Exit For
								End If
							End With
						Next i
						Dim As SymbolsType Ptr st = 0
						If CurRect > 0 AndAlso CurRect <= .RectsCount Then st = .Symbols(.Ctrls(CurRect))
						If CurRect AndAlso .Ctrls(CurRect) AndAlso st AndAlso st->ReadPropertyFunc AndAlso QWString(st->ReadPropertyFunc(.Ctrls(CurRect), "Caption")) = "-" Then
							CurRect = 0
							.ActiveRect = 0
							.MouseRect = 0
							RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
							UpdateWindow hDlg
						ElseIf .ActiveRect <> 0 AndAlso CurRect <> 0 AndAlso CurRect <> .ActiveRect AndAlso .Ctrls(CurRect) <> 0 Then
							If st AndAlso st->ReadPropertyFunc Then
								Dim As HMENU Ptr PHANDLE = Cast(HMENU Ptr, st->ReadPropertyFunc(.Ctrls(CurRect), "Handle"))
								.ActiveRect = CurRect
								RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
								UpdateWindow hDlg
								If PHANDLE <> 0 Then
									Dim As ..Point P
									P.X = .ScaleX(.Rects(CurRect).Left)
									P.Y = .ScaleY(.Rects(CurRect).Bottom)
									..ClientToScreen(hDlg, @P)
									Var b = TrackPopupMenu(*PHANDLE, TPM_RETURNCMD, P.X, P.Y, 0, hDlg, 0)
									.ActiveRect = 0
									RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
									UpdateWindow hDlg
								End If
							End If
						ElseIf CurRect <> 0 OrElse .MouseRect <> 0 Then
							If CurRect <> .MouseRect Then
								.MouseRect = CurRect
								RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
								UpdateWindow hDlg
							End If
						End If
						If Tracked = False Then
							Dim As TRACKMOUSEEVENT event_
							event_.cbSize = SizeOf(TRACKMOUSEEVENT)
							event_.dwFlags = TME_LEAVE
							event_.hwndTrack = hDlg
							'event_.dwHoverTime = 10
							TRACKMOUSEEVENT(@event_)
							Tracked = True
						End If
					Case WM_MOUSELEAVE
						If .MouseRect <> 0 Then
							.MouseRect = 0
							RedrawWindow hDlg, 0, 0, RDW_INVALIDATE
							UpdateWindow hDlg
						End If
						Tracked = False
					End Select
				End With
			End If
			Return CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, WPARAM, LPARAM)
		End Function
	#endif
	
	#ifdef __USE_GTK__
		Function Designer.HookDialogParentProc(widget As GtkWidget Ptr, Event As GdkEvent Ptr, user_data As Any Ptr) As Boolean
	#else
		Function Designer.HookDialogParentProc(hDlg As HWND, uMsg As UINT, wParam As WPARAM, lParam As LPARAM) As LRESULT
	#endif
		Static As My.Sys.Forms.Designer Ptr Des
		#ifdef __USE_GTK__
			Des = user_data
		#else
			Des = GetProp(hDlg, "@@@Designer")
		#endif
		If Des Then
			With *Des
				#ifndef __USE_GTK__
					Dim As ..Point P
				#endif
				#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						Select Case gtk4compat_event_type(Event)
					#else
						Select Case Event->type
					#endif
				#else
					Select Case uMsg
					Case WM_NCHITTEST
					Case WM_GETDLGCODE: 'Return DLGC_WANTCHARS Or DLGC_WANTALLKEYS Or DLGC_WANTARROWS Or DLGC_WANTTAB
				#endif
					#ifdef __USE_GTK__
					Case GDK_2BUTTON_PRESS ', GDK_DOUBLE_BUTTON_PRESS
						#ifdef __USE_GTK4__
							.DblClick(.UnScaleX(gtk4compat_event_x(Event)), .UnScaleY(gtk4compat_event_y(Event)), gdk_event_get_modifier_state(Event))
						#else
							.DblClick(.UnScaleX(Event->motion.x), .UnScaleY(Event->motion.y), Event->motion.state)
						#endif
						Return True
					#else
					Case WM_LBUTTONDBLCLK
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						.DblClick(.UnScaleX(P.X), .UnScaleY(P.Y), wParam And &HFFFF)
						'Return 0
					Case WM_SETCURSOR
						Dim As DWORD dwTemp = GetMessagePos
						Dim As POINTS psPoints = MAKEPOINTS(dwTemp)
						Dim As Point poPoint
						poPoint.X = psPoints.x
						poPoint.Y = psPoints.y
						..ScreenToClient(hDlg, @poPoint)
						Dim As Integer BandIdx = .ReportBandEdgeAt(.UnScaleY(poPoint.Y))
						If BandIdx >= 0 Then
							Return Cast(LRESULT, SetCursor(LoadCursor(NULL, IDC_SIZENS)))
						End If
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_PRESS
					#else
					Case WM_LBUTTONDOWN
					#endif
					#ifdef __USE_GTK__
						Dim As Integer x, y
						GetPosToClient(.layoutwidget, widget, @x, @y)
						#ifdef __USE_GTK4__
							.MouseDown(.UnScaleX(gtk4compat_event_x(Event) - x), .UnScaleY(gtk4compat_event_y(Event) - y), gdk_event_get_modifier_state(Event))
						#else
							.MouseDown(.UnScaleX(Event->button.x - x), .UnScaleY(Event->button.y - y), Event->button.state)
						#endif
						Return True
					#else
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						Dim As Integer BandIdx = .ReportBandEdgeAt(.UnScaleY(P.Y))
						If BandIdx >= 0 Then
							Dim As SymbolsType Ptr st = .Symbols(.DesignControl)
							Dim As Any Ptr Band       = st->ReportBandByIndexFunc(.DesignControl, BandIdx)
							
							.FReportDragging      = True
							.FReportDragBandIndex = BandIdx
							.FReportDragStartY    = .UnScaleY(HiWord(lParam))
							.FReportDragStartH    = QInteger(st->ReadPropertyFunc(Band, "Height"))
							.ReportBandDragStart

							'Balandligi o'zgartirilayotgan band tanlanadi - xossalarda Height jonli ko'rinadi.
							.SelectReportBand(Band)
							SetCapture(hDlg)
							SetCursor(LoadCursor(0, IDC_SIZENS))
							Return 0
						End If
						.MouseDown(.UnScaleX(P.X), .UnScaleY(P.Y), wParam And &HFFFF )
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_RELEASE
					#else
					Case WM_LBUTTONUP
					#endif
					#ifdef __USE_GTK__
						Dim As Integer x, y
						GetPosToClient(.layoutwidget, widget, @x, @y)
						#ifdef __USE_GTK4__
							.MouseUp(.UnScaleX(gtk4compat_event_x(Event) - x), .UnScaleY(gtk4compat_event_y(Event) - y), gdk_event_get_modifier_state(Event))
						#else
							.MouseUp(.UnScaleX(Event->button.x - x), .UnScaleY(Event->button.y - y), Event->button.state)
						#endif
						Return True
					#else
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						If .FReportDragging Then
							.FReportDragging = False
							ReleaseCapture()
							Dim As SymbolsType Ptr st = .Symbols(.DesignControl)
							Dim As Any Ptr Band       = st->ReportBandByIndexFunc(.DesignControl, .FReportDragBandIndex)
							If QInteger(st->ReadPropertyFunc(Band, "Height")) <> .FReportDragStartH Then .ReportBandModified(Band)
							Return 0
						End If
						.MouseUp(.UnScaleX(P.X), .UnScaleY(P.Y), wParam And &HFFFF )
						Return 0
					#endif
					#ifndef __USE_GTK__
					Case WM_RBUTTONUP
						'if .FSelControl <> .FDialog then
						Dim As ..Point P
						P.X = LoWord(lParam)
						P.Y = HiWord(lParam)
						ClientToScreen(hDlg, @P)
						'mnuDesigner.Popup(P.x, P.y)
						.ChangeFirstMenuItem
						TrackPopupMenu(mnuDesigner.Handle, 0, P.X, P.Y, 0, hDlg, 0)
						'end if
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_MOTION_NOTIFY
						'.FOverControl = Widget
					#else
					Case WM_MOUSEMOVE
					#endif
					#ifdef __USE_GTK__
						Dim As Integer x, y
						GetPosToClient(.layoutwidget, widget, @x, @y)
						#ifdef __USE_GTK4__
							.MouseMove(.UnScaleX(gtk4compat_event_x(Event) - x), .UnScaleY(gtk4compat_event_y(Event) - y), gdk_event_get_modifier_state(Event))
						#else
							.MouseMove(.UnScaleX(Event->motion.x - x), .UnScaleY(Event->motion.y - y), Event->motion.state)
						#endif
						Return True
					#else
						P = Type<..Point>(LoWord(lParam), HiWord(lParam))
						ClientToScreen(hDlg, @P)
						ScreenToClient(.FDialog, @P)
						If .FReportDragging Then
							Dim As Integer NewY      = .UnScaleY(P.Y)
							Dim As Integer NewHeight = .FReportDragStartH + (NewY - .FReportDragStartY)
							If NewHeight < 8 Then NewHeight = 8
					
							Dim As SymbolsType Ptr st = .Symbols(.DesignControl)
							Dim As Any Ptr Band       = st->ReportBandByIndexFunc(.DesignControl, .FReportDragBandIndex)
							If NewHeight <> QInteger(st->ReadPropertyFunc(Band, "Height")) Then
								'Bandlar va ularning ichidagi controllar birin-ketin siljiydi - har bir
								'qadamda qayta chizilmasligi uchun chizishni vaqtincha to'xtatib, oxirida
								'hammasini bir marta chizamiz.
								SendMessage(.FDialog, WM_SETREDRAW, False, 0)
								st->WritePropertyFunc(Band, "height", @NewHeight) 'endi ShiftControlsFrom bilan reflow qiladi
								SendMessage(.FDialog, WM_SETREDRAW, True, 0)
								RedrawWindow(.FDialog, NULL, NULL, RDW_INVALIDATE Or RDW_ALLCHILDREN Or RDW_UPDATENOW)
							End If

							SetCursor(LoadCursor(0, IDC_SIZENS))
							Return 0
						ElseIf .ReportBandEdgeAt(.UnScaleY(P.Y)) >= 0 Then
							SetCursor(LoadCursor(0, IDC_SIZENS))
							Return 0
						End If
						.MouseMove(.UnScaleX(P.X), .UnScaleY(P.Y), wParam And &HFFFF )
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_KEY_PRESS
					#else
					Case WM_KEYDOWN
					#endif
					#ifdef __USE_GTK__
						#ifdef __USE_GTK4__
							.KeyDown(gtk4compat_event_keyval(Event), gdk_event_get_modifier_state(Event))
						#else
							.KeyDown(Event->key.keyval, Event->key.state)
						#endif
					#else
						.KeyDown(wParam, 0)
					#endif
					#ifndef __USE_GTK__
					Case WM_COMMAND
						If IsWindow(Cast(HWND, lParam)) Then
						Else
							If HiWord(wParam) = 0 Then
								Var mi = mnuDesigner.Find(LoWord(wParam))
								If mi AndAlso mi->OnClick Then mi->OnClick(*mi->Designer, *mi): Return 0
								'Select Case LoWord(wParam)
								'Case 10: .DeleteControl()
								'Case 11: 'MessageBox(.FDialog, "Not implemented yet.","Designer", 0)
								'Case 12: .CopyControl()
								'Case 13: .CutControl()
								'Case 14: .PasteControl()
								'Case 16: .BringToFront()
								'Case 17: .SendToBack()
								'Case 19: If Des->OnClickProperties Then Des->OnClickProperties(*Des, .GetControl(.FSelControl))
								'End Select
							End If
						End If '
						
						''''Call and execute the based commands of dialogue.
						Return CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, wParam, lParam)
						'''if don't want to call
						'return 0
					#endif
				End Select
			End With
		End If
		#ifdef __USE_GTK__
			Return False
		#else
			Return CallWindowProc(GetProp(hDlg, "@@@Proc"), hDlg, uMsg, wParam, lParam)
		#endif
	End Function
	
	Sub Designer.Hook
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(FDialog) Then
		#else
			If IsWindow(FDialog) Then
		#endif
			#ifdef __USE_GTK__
				#ifdef __USE_GTK4__
					gtk4compat_signal_connect_capture(layoutwidget, "event", G_CALLBACK(@HookDialogProc), @This)
				#else
					g_signal_connect(layoutwidget, "event", G_CALLBACK(@HookDialogProc), @This)
				#endif
			#else
				SetProp(FDialog, "@@@Designer", @This)
				'DrawReport paints the whole surface - clip the field controls out of it so they
				'don't flicker whenever the Report or one of its bands is resized.
				SetWindowLongPtr(FDialog, GWL_STYLE, GetWindowLongPtr(FDialog, GWL_STYLE) Or WS_CLIPCHILDREN)
				If GetWindowLongPtr(FDialog, GWLP_WNDPROC) <> @HookDialogProc Then
					SetProp(FDialog, "@@@Proc", Cast(Any Ptr, SetWindowLongPtr(FDialog, GWLP_WNDPROC, CInt(@HookDialogProc))))
				End If
			#endif
			HookParent
			'GetChilds
			'for i as integer = 0 to FChilds.Count-1
			'	HookControl(FChilds.Child[i])
			'next
		End If
	End Sub
	
	#ifndef __USE_GTK__
		'Restores the procedure of a window hooked with HookProc. When another procedure was set
		'over it, only the designer is taken away: HookProc then calls the old procedure only
		Private Sub UnHookWindow(Wnd As HWND, HookProc As Any Ptr)
			If Wnd = 0 OrElse IsWindow(Wnd) = 0 Then Exit Sub
			RemoveProp(Wnd, "@@@Designer")
			If GetWindowLongPtr(Wnd, GWLP_WNDPROC) = Cast(LONG_PTR, HookProc) Then
				SetWindowLongPtr(Wnd, GWLP_WNDPROC, Cast(LONG_PTR, GetProp(Wnd, "@@@Proc")))
				RemoveProp(Wnd, "@@@Proc")
			End If
		End Sub
	#endif
	
	Sub Designer.UnHook
		#ifndef __USE_GTK__
			If FDialog AndAlso IsWindow(FDialog) Then
				UnHookWindow FDialog, @HookDialogProc
				GetChilds
				For i As Integer = 0 To FChilds.Count-1
					UnHookControl(FChilds.Child[i])
				Next
			End If
			UnHookParent
		#endif
	End Sub
	
	Sub Designer.HookParent
		#ifdef __USE_GTK__
			If GTK_IS_WIDGET(FDialogParent) Then
				#ifdef __USE_GTK4__
					gtk4compat_signal_connect(FDialogParent, "event", G_CALLBACK(@HookDialogParentProc), @This)
				#else
					g_signal_connect(FDialogParent, "event", G_CALLBACK(@HookDialogParentProc), @This)
				#endif
				'				#ifdef __USE_GTK3__
				'					gtk_widget_set_events(layout, _
				'					GDK_EXPOSURE_MASK Or _
				'					GDK_SCROLL_MASK Or _
				'					GDK_STRUCTURE_MASK Or _
				'					GDK_KEY_PRESS_MASK Or _
				'					GDK_KEY_RELEASE_MASK Or _
				'					GDK_FOCUS_CHANGE_MASK Or _
				'					GDK_LEAVE_NOTIFY_MASK Or _
				'					GDK_BUTTON_PRESS_MASK Or _
				'					GDK_BUTTON_RELEASE_MASK Or _
				'					GDK_POINTER_MOTION_MASK Or _
				'					GDK_POINTER_MOTION_HINT_MASK)
				'					g_signal_connect(layout, "event", G_CALLBACK(@HookDialogParentProc), @This)
				'				#endif
			End If
		#else
			If IsWindow(FDialog) Then
				FHookedParent = GetParent(FDialog)
				SetProp(FHookedParent, "@@@Designer", @This)
				If GetWindowLongPtr(FHookedParent, GWLP_WNDPROC) <> @HookDialogParentProc Then
					SetProp(FHookedParent, "@@@Proc", Cast(Any Ptr, SetWindowLongPtr(FHookedParent, GWLP_WNDPROC, CInt(@HookDialogParentProc))))
				End If
				If TopMenu AndAlso TopMenu->Handle Then
					FHookedTopMenu = TopMenu->Handle
					SetProp(FHookedTopMenu, "@@@Designer", @This)
					If GetWindowLongPtr(FHookedTopMenu, GWLP_WNDPROC) <> @HookTopMenuProc Then
						SetProp(FHookedTopMenu, "@@@Proc", Cast(Any Ptr, SetWindowLongPtr(FHookedTopMenu, GWLP_WNDPROC, CInt(@HookTopMenuProc))))
					End If
				End If
			End If
		#endif
	End Sub
	
	Sub Designer.UnHookParent
		#ifndef __USE_GTK__
			'FHookedParent and FHookedTopMenu: FDialog can be destroyed already (the TabWindow deletes
			'the form before the designer), and they stayed hooked with the deleted designer
			UnHookWindow FHookedParent, @HookDialogParentProc
			FHookedParent = 0
			UnHookWindow FHookedTopMenu, @HookTopMenuProc
			FHookedTopMenu = 0
		#endif
	End Sub
	
	Sub Designer.KeyDown(KeyCode As Integer, Shift As Integer, Ctrl As Any Ptr = 0)
		Static bShift As Boolean
		Static bCtrl As Boolean
		#ifdef __USE_GTK__
			bShift = Shift And GDK_SHIFT_MASK
			bCtrl = Shift And GDK_CONTROL_MASK
		#else
			bShift = GetKeyState(VK_SHIFT) And 8000
			bCtrl = GetKeyState(VK_CONTROL) And 8000
		#endif
		Select Case KeyCode
		Case Keys.Key_Delete: DeleteControl()
		Case Keys.Key_Enter: If OnDblClickControl Then OnDblClickControl(This, SelectedControl)
		Case Keys.Key_Left, Keys.Key_Right, Keys.Key_Up, Keys.Key_Down
			FStepX = GridSize
			FStepY = GridSize
			Dim As Integer FStepX1 = FStepX
			Dim As Integer FStepY1 = FStepY
			Dim As Integer FLeft, FTop, FWidth, FHeight
			If bCtrl Then FStepX1 = 1: FStepY1 = 1
			#ifdef __USE_GTK__
				If SelectedControl <> 0 Then
					For j As Integer = 0 To SelectedControls.Count - 1
						Dim As SymbolsType Ptr st = Symbols(SelectedControls.Items[j])
						GetControlBounds(SelectedControls.Items[j], FLeft, FTop, FWidth, FHeight)
						If bShift Then
							Select Case KeyCode
							Case Keys.Key_Left: FWidth = FWidth - FStepX1
							Case Keys.Key_Right: FWidth = FWidth + FStepX1
							Case Keys.Key_Up: FHeight = FHeight - FStepY1
							Case Keys.Key_Down: FHeight = FHeight + FStepY1
							End Select
						ElseIf SelectedControl <> DesignControl Then
							Select Case KeyCode
							Case Keys.Key_Left: FLeft = FLeft - FStepX1
							Case Keys.Key_Right: FLeft = FLeft + FStepX1
							Case Keys.Key_Up: FTop = FTop - FStepY1
							Case Keys.Key_Down: FTop = FTop + FStepY1
							End Select
						End If
						If st Then st->ComponentSetBoundsSub(SelectedControls.Items[j], FLeft, FTop, FWidth, FHeight)
						Dim As Integer FrameTop
						Dim As Any Ptr ParentCtrl
						If st AndAlso st->ReadPropertyFunc Then ParentCtrl = st->ReadPropertyFunc(SelectedControls.Items[j], "Parent")
						Dim As SymbolsType Ptr stParentCtrl = Symbols(ParentCtrl)
						If CInt(ParentCtrl) AndAlso stParentCtrl AndAlso stParentCtrl->ReadPropertyFunc AndAlso CInt(QWString(stParentCtrl->ReadPropertyFunc(ParentCtrl, "ClassName")) = "GroupBox") Then FrameTop = 20
						pApp->DoEvents
						MoveDots(SelectedControls.Items[j], , FLeft, FTop - FrameTop, FWidth, FHeight)
						If OnModified Then OnModified(This, SelectedControls.Items[j], , , , FLeft, FTop, FWidth, FHeight)
					Next
				End If
			#else
				Dim As ..Point P
				Dim As ..Rect R
				Dim As HWND ControlHandle
				For j As Integer = 0 To SelectedControls.Count - 1
					ControlHandle = GetControlHandle(SelectedControls.Items[j])
					GetWindowRect(ControlHandle, @R)
					P.X     = R.Left
					P.Y     = R.Top
					FWidth  = UnScaleX(R.Right - R.Left)
					FHeight = UnScaleY(R.Bottom - R.Top)
					ScreenToClient(GetParent(ControlHandle), @P)
					FLeft   = UnScaleX(P.X)
					FTop    = UnScaleY(P.Y)
					If bShift Then
						Select Case KeyCode
						Case Keys.Key_Left: FWidth = FWidth - FStepX1
						Case Keys.Key_Right: FWidth = FWidth + FStepX1
						Case Keys.Key_Up: FHeight = FHeight - FStepY1
						Case Keys.Key_Down: FHeight = FHeight + FStepY1
						End Select
					ElseIf ControlHandle <> Dialog Then
						Select Case KeyCode
						Case Keys.Key_Left: FLeft = FLeft - FStepX1
						Case Keys.Key_Right: FLeft = FLeft + FStepX1
						Case Keys.Key_Up: FTop = FTop - FStepY1
						Case Keys.Key_Down: FTop = FTop + FStepY1
						End Select
					End If
					MoveWindow(ControlHandle, ScaleX(FLeft), ScaleY(FTop), ScaleX(FWidth), ScaleY(FHeight), True)
					If OnModified Then OnModified(This, SelectedControls.Items[j], , , , FLeft, FTop, FWidth, FHeight)
				Next
				MoveDots(SelectedControl)
			#endif
		End Select
	End Sub
	
	#ifdef __USE_GTK__
		Function Designer.DotWndProc(widget As GtkWidget Ptr, Event As GdkEvent Ptr, user_data As Any Ptr) As Boolean
	#else
		Function Designer.DotWndProc(hDlg As HWND, uMsg As UINT, wParam As WPARAM, lParam As LPARAM) As LRESULT
	#endif
		Dim As My.Sys.Forms.Designer Ptr Des
		#ifdef __USE_GTK__
			Des = user_data
		#else
			Des = Cast(My.Sys.Forms.Designer Ptr, GetWindowLongPtr(hDlg, GWLP_USERDATA))
		#endif
		If Des Then
			With *Des
				#ifdef __USE_GTK__
					#ifdef __USE_GTK4__
						Select Case gtk4compat_event_type(Event)
					#else
						Select Case Event->type
					#endif
				#else
					Select Case uMsg
					Case WM_PAINT
						Dim As PAINTSTRUCT Ps
						Dim As HDC FHDc = BeginPaint(hDlg, @Ps)
						Dim As HPEN Pen = CreatePen(PS_SOLID, 0, IIf(GetProp(hDlg, "@@@Control2") = .SelectedControl AndAlso Not .FLockControls, GetSysColor(COLOR_HIGHLIGHTTEXT), GetSysColor(COLOR_HIGHLIGHT)))
						Dim As HPEN PrevPen = SelectObject(FHDc, Pen)
						Dim As HBRUSH Brush = CreateSolidBrush(IIf(GetProp(hDlg, "@@@Control2") = .SelectedControl AndAlso Not .FLockControls, GetSysColor(COLOR_HIGHLIGHT), GetSysColor(COLOR_HIGHLIGHTTEXT)))
						Dim As HBRUSH PrevBrush = SelectObject(FHDc, Brush)
						Rectangle(FHDc, Ps.rcPaint.Left, Ps.rcPaint.Top, Ps.rcPaint.Right, Ps.rcPaint.Bottom)
						SelectObject(FHDc, PrevBrush)
						SelectObject(FHDc, PrevPen)
						EndPaint(hDlg, @Ps)
						DeleteObject(Pen)
						DeleteObject(Brush)
						Return 0
						'or use WM_ERASEBKGND message
				#endif
					#ifdef __USE_GTK__
					Case GDK_MOTION_NOTIFY
						.FOverControl = widget
						#ifdef __USE_GTK4__
							' The pressed dot keeps the pointer during the sizing (HideDots)
							If .FDown Then
								Dim As gint x1, y1
								gtk4compat_translate_coordinates(widget, .layoutwidget, gtk4compat_event_x(Event), gtk4compat_event_y(Event), @x1, @y1)
								.MouseMove(x1, y1, gdk_event_get_modifier_state(Event))
								Return True
							End If
						#endif
					#else
					Case WM_MOUSEMOVE
						'.MouseMove(loWord(lParam), hiWord(lParam),wParam and &HFFFF )
						Select Case .IsDot(hDlg)
						Case 0 : SetCursor(crSizeNWSE)
						Case 1 : SetCursor(crSizeNS)
						Case 2 : SetCursor(crSizeNESW)
						Case 3 : SetCursor(crSizeWE)
						Case 4 : SetCursor(crSizeNWSE)
						Case 5 : SetCursor(crSizeNS)
						Case 6 : SetCursor(crSizeNESW)
						Case 7 : SetCursor(crSizeWE)
						End Select
						.FOverControl = hDlg
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_PRESS
					#else
					Case WM_LBUTTONDOWN
					#endif
					#ifdef __USE_GTK__
						#ifndef __USE_GTK2__
							Dim As gint x1, y1
							#ifdef __USE_GTK4__
								gtk4compat_translate_coordinates(widget, .layoutwidget, gtk4compat_event_x(Event), gtk4compat_event_y(Event), @x1, @y1)
							#else
								gtk_widget_translate_coordinates(widget, .layoutwidget, Event->button.x, Event->button.y, @x1, @y1)
							#endif
							#ifdef __USE_GTK4__
								.MouseDown(x1, y1, gdk_event_get_modifier_state(Event), g_object_get_data(G_OBJECT(widget), "@@@Control2"))
							#else
								.MouseDown(x1, y1, Event->button.state, g_object_get_data(G_OBJECT(widget), "@@@Control2"))
							#endif
						#else
							Dim As Integer x, y, x1, y1
							GetPosToClient(widget, .FDialogParent, @x, @y)
							GetPosToClient(.layoutwidget, .FDialogParent, @x1, @y1)
							#ifdef __USE_GTK4__
								.MouseDown(gtk4compat_event_x(Event) + x - x1, gtk4compat_event_y(Event) + y - y1, gdk_event_get_modifier_state(Event), g_object_get_data(G_OBJECT(widget), "@@@Control2"))
							#else
								.MouseDown(Event->button.x + x - x1, Event->button.y + y - y1, Event->button.state, g_object_get_data(G_OBJECT(widget), "@@@Control2"))
							#endif
						#endif
						Return True
					#else
						Dim P As ..Point
						P.X = LoWord(lParam)
						P.Y = HiWord(lParam)
						ScreenToClient .FDialog, @P
						.MouseDown(.UnScaleX(P.X), .UnScaleY(P.Y), wParam And &HFFFF )
						Return 0
					#endif
					#ifdef __USE_GTK__
					Case GDK_BUTTON_RELEASE
					#else
					Case WM_LBUTTONUP
					#endif
					#ifdef __USE_GTK__
						#ifndef __USE_GTK2__
							Dim As gint x1, y1
							#ifdef __USE_GTK4__
								gtk4compat_translate_coordinates(widget, .layoutwidget, gtk4compat_event_x(Event), gtk4compat_event_y(Event), @x1, @y1)
							#else
								gtk_widget_translate_coordinates(widget, .layoutwidget, Event->button.x, Event->button.y, @x1, @y1)
							#endif
							#ifdef __USE_GTK4__
								.MouseUp(x1, y1, gdk_event_get_modifier_state(Event))
							#else
								.MouseUp(x1, y1, Event->button.state)
							#endif
						#else
							Dim As Integer x, y, x1, y1
							GetPosToClient(widget, .FDialogParent, @x, @y)
							GetPosToClient(.layoutwidget, .FDialogParent, @x1, @y1)
							#ifdef __USE_GTK4__
								.MouseUp(gtk4compat_event_x(Event) + x - x1, gtk4compat_event_y(Event) + y - y1, gdk_event_get_modifier_state(Event))
							#else
								.MouseUp(Event->button.x + x - x1, Event->button.y + y - y1, Event->button.state)
							#endif
						#endif
						Return True
					#else
						.MouseUp(.UnScaleX(LoWord(lParam)), .UnScaleY(HiWord(lParam)), wParam And &HFFFF )
						Return 0
						
					Case WM_NCHITTEST
						Return HTTRANSPARENT
					Case WM_KEYUP
					#endif
					#ifdef __USE_GTK__
					Case GDK_KEY_PRESS
					#else
					Case WM_KEYDOWN
					#endif
					#ifdef __USE_GTK__
						#ifdef __USE_GTK4__
							.KeyDown(gtk4compat_event_keyval(Event), gdk_event_get_modifier_state(Event))
						#else
							.KeyDown(Event->key.keyval, Event->key.state)
						#endif
					#else
						.KeyDown(wParam, wParam And &HFFFF)
					#endif
					#ifndef __USE_GTK__
					Case WM_DESTROY
						RemoveProp(hDlg,"@@@Control")
						Return 0
					#endif
				End Select
			End With
		End If
		#ifndef __USE_GTK__
			Return DefWindowProc(hDlg, uMsg, wParam, lParam)
		#endif
	End Function
	
	Sub Designer.RegisterDotClass(ByRef clsName As WString)
		#ifndef __USE_GTK__
			Dim As WNDCLASSEX wcls
			wcls.cbSize        = SizeOf(wcls)
			wcls.lpszClassName = @clsName
			wcls.lpfnWndProc   = @DotWndProc
			wcls.cbWndExtra   += 4
			wcls.hInstance     = Instance
			RegisterClassEx(@wcls)
		#endif
	End Sub
	
	#ifdef __USE_GTK__
		Property Designer.Dialog As GtkWidget Ptr
			Return FDialog
		End Property
	#else
		Property Designer.Dialog As HWND
			Return FDialog
		End Property
	#endif
	
	Sub Designer.PaintControl()
		If FDown AndAlso ((FCanInsert) OrElse (FCanMove = False AndAlso FCanSize = False)) Then
			#ifdef __USE_GTK__
				Dim As Double LineShade = IIf(DesignBackIsDark(@This), 0.85, 0.0)
				cairo_set_source_rgb(cr, LineShade, LineShade, LineShade)
				cairo_set_line_width(cr, 1)
				cairo_set_dash(cr, NULL, 0, 0)
				.cairo_rectangle(cr, Min(FBeginX, FNewX) + 0.5, Min(FBeginY, FNewY) + 0.5, Abs(FNewX - FBeginX), Abs(FNewY - FBeginY))
				cairo_stroke(cr)
			#endif
		End If
		'cairo_fill(cr)
	End Sub
	
	#ifdef __USE_GTK__
		Function Dialog_Draw(widget As GtkWidget Ptr, cr As cairo_t Ptr, data1 As Any Ptr) As Boolean
			Dim As Designer Ptr Des = data1
			Des->cr = cr
			Des->DrawThis
			Des->PaintControl
			Return False
		End Function
		
		Function Dialog_ExposeEvent(widget As GtkWidget Ptr, Event As GdkEventExpose Ptr, data1 As Any Ptr) As Boolean
			#ifdef __USE_GTK4__
				Dim As cairo_t Ptr cr = gdk_cairo_create(NULL)
			#else
				Dim As cairo_t Ptr cr = gdk_cairo_create(Event->window)
			#endif
			Dialog_Draw(widget, cr, data1)
			cairo_destroy(cr)
			Return False
		End Function
		
		Property Designer.Dialog(value As GtkWidget Ptr)
			If value <> FDialog Then
				UnHook
				FDialog = value
				If value <> 0 Then
					#ifndef __USE_GTK2__
						DesignFormInstallCss(value)
					#endif
					gtk_widget_set_can_focus(layoutwidget, True)
					'CreateDots(gtk_widget_get_parent(FDialog))
					If layoutwidget Then
						#ifndef __USE_GTK2__
							#ifdef __USE_GTK4__
								gtk4compat_signal_connect(layoutwidget, "draw", G_CALLBACK(@Dialog_Draw), @This)
							#else
								g_signal_connect(layoutwidget, "draw", G_CALLBACK(@Dialog_Draw), @This)
							#endif
						#else
							g_signal_connect(layoutwidget, "expose-event", G_CALLBACK(@Dialog_ExposeEvent), @This)
						#endif
						'				Dim As GdkDisplay Ptr display = gdk_display_get_default ()
						'				Dim As GdkDeviceManager Ptr device_manager = gdk_display_get_device_manager (display)
						'				Dim As GdkDevice Ptr device = gdk_device_manager_get_client_pointer (device_manager)
						'				gtk_widget_set_device_enabled(layoutwidget, device, false)
						If FActive Then Hook
						'InvalidateRect(FDialog, 0, true)
					End If
				End If
			End If
		End Property
	#else
		Property Designer.Dialog(value As HWND)
			If value <> FDialog Then
				UnHook
				FDialog = value
				If value <> 0 Then
					'CreateDots(GetParent(FDialog))
					If FActive Then Hook
					InvalidateRect(FDialog, 0, True)
				End If
			End If
		End Property
		
		Property Designer.TopMenuHeight As Integer
			Return FTopMenuHeight
		End Property
		
		Property Designer.TopMenuHeight(Value As Integer)
			FTopMenuHeight = Value
		End Property
	#endif
	
	Property Designer.Active As Boolean
		Return FActive
	End Property
	
	Property Designer.Active(value As Boolean)
		If value <> FActive Then
			FActive = value
			If value Then
				Hook
			Else
				UnHook
				HideDots
			End If
			#ifndef __USE_GTK__
				InvalidateRect(FDialog, 0, True)
			#endif
		End If
	End Property
	
	Property Designer.ChildCount As Integer
		#ifndef __USE_GTK__
			GetChilds
		#endif
		Return FChilds.Count
	End Property
	
	Property Designer.ChildCount(value As Integer)
	End Property
	
	#ifndef __USE_GTK__
		Property Designer.Child(index As Integer) As HWND
			If index > -1 And index < FChilds.Count Then
				Return FChilds.Child[index]
			End If
			Return 0
		End Property
	#endif
	
	#ifndef __USE_GTK__
		Property Designer.Child(index As Integer,value As HWND)
		End Property
	#endif
	
	Property Designer.StepX As Integer
		Return FStepX
	End Property
	
	Property Designer.StepX(value As Integer)
		If value <> FStepX Then
			FStepX = value
			UpdateGrid
		End If
	End Property
	
	Property Designer.StepY As Integer
		Return FStepY
	End Property
	
	Property Designer.StepY(value As Integer)
		If value <> FStepY Then
			FStepY = value
			UpdateGrid
		End If
	End Property
	
	Property Designer.DotColor As Integer
		#ifndef __USE_GTK__
			Dim As LOGBRUSH LB
			If GetObject(FDotBrush, SizeOf(LB), @LB) Then
				FDotColor = LB.lbColor
			End If
		#endif
		Return FDotColor
	End Property
	
	Property Designer.DotColor(value As Integer)
		If value <> FDotColor Then
			FDotColor = value
			#ifndef __USE_GTK__
				If FDotBrush Then DeleteObject(FDotBrush)
				FDotBrush = CreateSolidBrush(FDotColor)
				For i As Integer = 0 To 7
					InvalidateRect(FDots(0, i), 0, True)
				Next
			#endif
		End If
	End Property
	
	Property Designer.DotSize As Integer
		Return FDotSize
	End Property
	
	Property Designer.DotSize(value As Integer)
		FDotSize = value
	End Property
	
	Property Designer.SnapToGrid As Boolean
		Return FSnapToGrid
	End Property
	
	Property Designer.SnapToGrid(value As Boolean)
		FSnapToGrid = value
	End Property
	
	Property Designer.ShowGrid As Boolean
		Return FShowGrid
	End Property
	
	Property Designer.ShowGrid(value As Boolean)
		FShowGrid = value
		#ifndef __USE_GTK__
			If IsWindow(FDialog) Then InvalidateRect(FDialog, 0, True)
		#endif
	End Property
	
	Property Designer.ClassName As String
		Return FClass
	End Property
	
	Property Designer.ClassName(value As String)
		FClass = value
	End Property
	
	Operator Designer.cast As Any Ptr
		Return @This
	End Operator
	
	Constructor Designer(ParentControl As Control Ptr)
		FStepX      = 10
		FStepY      = 10
		FShowGrid   = True
		FActive     = True
		FSnapToGrid = 1
		FDotSize 	= 7
		FDotColor 	= clBlack
		FSelDotColor = clBlue
		Parent = ParentControl
		xdpi = Parent->xdpi
		ydpi = Parent->ydpi
		#ifdef __USE_GTK__
			FDialogParent = ParentControl->Handle
		#else
			FDialogParent = ParentControl->Handle
			FDotBrush   = CreateSolidBrush(FDotColor)
			FSelDotBrush   = CreateSolidBrush(FSelDotColor)
		#endif
		'FIsChild = True
		RegisterDotClass "DOT"
		WLet(FClassName, "Designer")
		'OnHandleIsAllocated = @HandleIsAllocated
		'ChangeStyle WS_CHILD, True
		'FDesignMode = True
		'Base.Child             = Cast(Control Ptr, @This)
		CreateDots(ParentControl)
		
		'mnuDesigner.ImagesList = @imgList '<m>
		ParentControl->ContextMenu = @mnuDesigner
		'		#ifdef __USE_GTK__
		'
		'		#else
		'			FPopupMenu  = CreatePopupMenu
		'			AppendMenu(FPopupMenu, MF_STRING, 10, @"Delete")
		'			AppendMenu(FPopupMenu, MF_SEPARATOR, -1, @"-")
		'			AppendMenu(FPopupMenu, MF_STRING, 12, @"Copy")
		'			AppendMenu(FPopupMenu, MF_STRING, 13, @"Cut")
		'			AppendMenu(FPopupMenu, MF_STRING, 14, @"Paste")
		'			AppendMenu(FPopupMenu, MF_SEPARATOR, -1, @"-")
		'			AppendMenu(FPopupMenu, MF_STRING, 16, @"Bring to Front")
		'			AppendMenu(FPopupMenu, MF_STRING, 17, @"Send to Back")
		'			AppendMenu(FPopupMenu, MF_SEPARATOR, -1, @"-")
		'			AppendMenu(FPopupMenu, MF_STRING, 19, @"Properties")
		'		#endif
	End Constructor
	
	Destructor Designer
		#ifdef __USE_GTK__
			If FMoveDotsIdle Then g_source_remove_(FMoveDotsIdle): FMoveDotsIdle = 0
		#endif
		UnHook
		#ifndef __USE_GTK__
			DeleteObject(FDotBrush)
			DeleteObject(FSelDotBrush)
			DeleteObject(FGridBrush)
			'DestroyMenu(FPopupMenu)
			If FChilds.Child Then _Deallocate( FChilds.Child)
		#endif
		DestroyDots
		#ifndef __USE_GTK__
			UnregisterClass("DOT", Instance)
		#endif
		'If DeleteAllObjectsFunc <> 0 Then DeleteAllObjectsFunc()
		For i As Integer = 0 To FSymbols.Count - 1
			Dim As SymbolsType Ptr st = FSymbols.Item(i)
			If st Then
				If st->Handle Then DyLibFree(st->Handle)
				_Delete(st)
			End If
		Next
		FSymbols.Clear
		FLibs.Clear
		If pApp = 0 Then pApp = @VisualFBEditorApp
		WDeAllocate(FClassName)
		WDeAllocate(FTemp)
	End Destructor
End Namespace

mnuDesigner.Add(ML("Default event"), "Code", "Default", @PopupClick)
mnuDesigner.Add("-")
mnuDesigner.Add(ML("Lock Controls"), "LockControls", "LockControls", @PopupClick)
mnuDesigner.Add(ML("Copy") & !"\t Ctrl+C", "Copy", "Copy", @PopupClick)
mnuDesigner.Add(ML("Cut") & !"\t Ctrl+X", "Cut", "Cut", @PopupClick)
mnuDesigner.Add(ML("Paste") & !"\t Ctrl+V", "Paste", "Paste", @PopupClick)
mnuDesigner.Add(ML("Delete"), "", "Delete", @PopupClick)
mnuDesigner.Add("-", "", "DuplicateSeparator")
mnuDesigner.Add(ML("Duplicate") & !"\t Ctrl+D", "", "Duplicate", @mClick)
mnuDesigner.Add("-", "", "OrderSeparator")
mnuDesigner.Add(ML("Bring to Front"), "BringToFront", "BringToFront", @PopupClick)
mnuDesigner.Add(ML("Send to Back"), "SendToBack", "SendToBack", @PopupClick)
mnuDesigner.Add("-", "", "InsertBandSeparator")
Dim As MenuItem Ptr miInsertBand = mnuDesigner.Add(ML("Insert Band"), "", "InsertBand")
miInsertBand->Add(ML("Report Header"), "", "InsertBand_0", @PopupClick)
miInsertBand->Add(ML("Page Header"),   "", "InsertBand_1", @PopupClick)
miInsertBand->Add(ML("Group Header"),  "", "InsertBand_2", @PopupClick)
miInsertBand->Add(ML("Detail"),        "", "InsertBand_3", @PopupClick)
miInsertBand->Add(ML("Group Footer"),  "", "InsertBand_4", @PopupClick)
miInsertBand->Add(ML("Page Footer"),   "", "InsertBand_5", @PopupClick)
miInsertBand->Add(ML("Report Footer"), "", "InsertBand_6", @PopupClick)
mnuDesigner.Add("-")
mnuDesigner.Add(ML("Properties"), "Property", "Properties", @PopupClick)
