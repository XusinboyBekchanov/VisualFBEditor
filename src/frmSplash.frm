'#########################################################
'#  frmSplash.bas                                        #
'#  This file is part of VisualFBEditor                  #
'#  Authors: Xusinboy Bekchanov (2018-2020)              #
'#########################################################

#include once "frmSplash.bi"
#include once "mff/Application.bi"

Using My.Sys.Forms

'#Region "Form"
	Constructor frmSplash
		This.Text = "Visual FB Editor"
		This.Icon = "VisualFBEditor"
		'#ifdef __USE_GTK__
		'	This.Icon.LoadFromFile(ExePath & "/Resources/VisualFBEditor.ico")
		'#else
		'	This.Icon.LoadFromResourceID(1)
		'#endif
		This.Cursor = crWait
		This.BackColor = 0
		This.SetBounds 0, 0, 412, 412
		This.BorderStyle = FormBorderStyle.None
		This.StartPosition = FormStartPosition.CenterParent
		' lblImage
		lblImage.Name = "lblImage"
		'lblImage.Graphic.Bitmap.LoadFromResourceName("Logo")
		lblImage.Graphic = "Logo"
		lblImage.SetBounds 36, 76, 343, 270
		lblImage.CenterImage = True
		lblImage.Designer = @This
		lblImage.OnClick = @lblImage_Click_
		lblImage.BackColor = 0
		lblImage.Parent = @This
		' lblSplash
		lblSplash.SetBounds 8, 14, 398, 33
		lblSplash.Text = "Visual FB Editor" & " " & pApp->GetVerInfo("ProductVersion")
		#if defined(__USE_GTK__) AndAlso defined(__FB_WIN32__)
			lblSplash.Font.Name = "Sans"
		#else
			lblSplash.Font.Name = "Times New Roman"
		#endif
		lblSplash.Font.Size = 20
		lblSplash.Font.Bold = True
		lblSplash.Font.Italic = True
		lblSplash.Alignment = AlignmentConstants.taCenter
		lblSplash.BackColor = 0
		lblSplash.Font.Color = 16777215
		lblSplash.Align = DockStyle.alNone
		lblSplash.ID = 1004
		lblSplash.Parent = @This
		lblSplash.Alignment = AlignmentConstants.taCenter
		
		'lblIcon.Graphic.Icon = 100
		' lblInfo
		lblInfo.Name = "lblInfo"
		lblInfo.Text = "2018-2027"
		lblInfo.SetBounds 18, 348, 100, 17
		lblInfo.BackColor = 0
		lblInfo.Font.Color = 16777215
		lblInfo.Font.Size = 8
		lblInfo.Parent = @This
		' lblProcess
		With lblProcess
			.Name = "lblProcess"
			.Text = ""
			.SetBounds 18, 366, 380, 42
			.BackColor = 0
			.Font.Color = 16777215
			.Font.Size = 8
			.Parent = @This
		End With
		' lblSplash1
		With lblSplash1
			.Name = "lblSplash1"
			#ifdef __FB_64BIT__
				.Text = ML("64-bit")
			#else
				.Text = ML("32-bit")
			#endif
			#ifdef __USE_GTK__
				' The version of the GTK library loaded at runtime
				#ifdef __USE_GTK2__
					.Text = .Text & ", GTK " & gtk_major_version_ & "." & gtk_minor_version_ & "." & gtk_micro_version_
				#else
					.Text = .Text & ", GTK " & gtk_get_major_version() & "." & gtk_get_minor_version() & "." & gtk_get_micro_version()
				#endif
			#endif
			.TabIndex = 3
			.Alignment = AlignmentConstants.taCenter
			.BackColor = 0
			.Font.Size = 12
			.Font.Bold = True
			#if defined(__USE_GTK__) AndAlso defined(__FB_WIN32__)
				.Font.Name = "Sans"
			#else
				.Font.Name = "Times New Roman"
			#endif
			.Font.Color = 16777215
			.SetBounds 16, 54, 382, 17
			.Parent = @This
		End With
	End Constructor
	
	Dim Shared fSplash As frmSplash
	pfSplash = @fSplash
'#End Region

#ifndef _NOT_AUTORUN_FORMS_
	fSplash.Show
	pApp->Run
#endif

Private Sub frmSplash.lblImage_Click_(ByRef Designer As My.Sys.Object, ByRef Sender As Control)
	(*Cast(frmSplash Ptr, Sender.Designer)).lblImage_Click(Sender)
End Sub
'A path has no spaces where the label could wrap it: a long one is divided after the separators of the folders
Sub frmSplash.ShowPath(ByRef Path As WString)
	Dim As UString sResult, sLine, sPart
	Dim As Integer iStart = 1, n = Len(Path)
	#ifdef __USE_WINAPI__
		Dim As HDC Dc = GetDC(lblProcess.Handle)
		Dim As HGDIOBJ OldFont = SelectObject(Dc, lblProcess.Font.Handle)
		Dim As Rect rc
		Dim As ..Size sz
		GetClientRect lblProcess.Handle, @rc
	#endif
	Dim As Boolean bFits
	For i As Integer = 1 To n
		If i < n AndAlso Path[i - 1] <> Asc("/") AndAlso Path[i - 1] <> Asc("\") Then Continue For
		sPart = Mid(Path, iStart, i - iStart + 1)
		iStart = i + 1
		#ifdef __USE_WINAPI__
			GetTextExtentPoint32W Dc, sLine & sPart, Len(sLine & sPart), @sz
			bFits = sz.cx <= rc.Right
		#else
			bFits = Len(sLine & sPart) <= 56
		#endif
		If sLine <> "" AndAlso Not bFits Then
			sResult &= sLine & WChr(13, 10)
			sLine = ""
		End If
		sLine &= sPart
	Next
	#ifdef __USE_WINAPI__
		SelectObject Dc, OldFont
		ReleaseDC lblProcess.Handle, Dc
	#endif
	lblProcess.Text = sResult & sLine
End Sub

Private Sub frmSplash.lblImage_Click(ByRef Sender As Control)
	Me.CloseForm
End Sub
 
