package com.visualfbeditor.ide;

// A program with forms which the IDE compiled on the device (CompileOnDevice of Main.bas). libfbform.so
// (Android/Compiler/fbrun.c) compiles the C code of the program in the memory of this process (:program in
// AndroidManifest.xml) and runs it; its forms are made by mffActivity like in an APK. A program which crashes does not
// stop the IDE. Back in the main form ends the program: its process is not used for the next one

import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.util.Log;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;

public class ProgramActivity extends mffActivity {
    // The program was compiled and started
    private static boolean started;

    // The IDE writes program.txt (the C files, a line for each) before it starts the activity: the library is loaded
    // before the intent of the activity is known. Android restores the activity in a new process: the file is not there
    // any more, the activity is closed
    @Override
    protected void loadLibrary(Context context) {
        File list = new File(context.getCacheDir(), "program.txt");
        StringBuilder files = new StringBuilder();
        try (BufferedReader reader = new BufferedReader(new InputStreamReader(new FileInputStream(list), StandardCharsets.UTF_8))) {
            String line;
            while ((line = reader.readLine()) != null) if (!line.isEmpty()) files.append(line).append('\n');
        } catch (Exception ex) {
            return;
        }
        list.delete();
        if (files.length() == 0) return;
        try {
            // the files of the program (Resources, Languages, ...) are next to its source, not in the folder of the IDE
            File folder = new File(files.substring(0, files.indexOf("\n"))).getParentFile();
            if (folder != null) android.system.Os.setenv("MFF_APPDIR", folder.getAbsolutePath(), true);
        } catch (Exception ex) {
            Log.e("mff", "setenv: " + ex);
        }
        System.loadLibrary("fbform");
        started = runProgram(files.toString(), new File(context.getCacheDir(), "program.out").getAbsolutePath());
    }

    private static native boolean runProgram(String files, String output);

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        // without the program there are no native methods: the process ends before onCreate of its forms
        if (!started) finish();
    }

    // A second form is an activity of this process too
    @Override
    public void startActivity(Intent intent) {
        ComponentName component = intent.getComponent();
        if (component != null && component.getClassName().equals(FormActivity.class.getName())) intent.setClass(this, ProgramForm.class);
        super.startActivity(intent);
    }

    public static class ProgramForm extends FormActivity {
    }

    // Back in the main form (also when it is minimized): back to the IDE
    @Override
    public boolean moveTaskToBack(boolean nonRoot) {
        finish();
        return true;
    }

    @Override
    public void restartApplication() {
        finish();
    }

    // The code of the program stays in the process until its end
    @Override
    public void finish() {
        super.finish();
        Runtime.getRuntime().exit(0);
    }
}
