package com.visualfbeditor.ide;

// The console of a program which the IDE compiled on the device (CompileOnDevice of Main.bas). libfbrun.so
// (Android/Compiler/fbrun.c) compiles the C code of the program in its memory and runs it: a process of its own, a
// program which crashes or does not end does not stop the IDE. The output (Print) is shown here, a line of the text
// box is the input (Input, GetKey). Back ends the program

import android.content.res.Configuration;
import android.graphics.Typeface;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.text.InputType;
import android.view.MenuItem;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import java.io.File;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.io.Reader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;

public class ConsoleActivity extends AppCompatActivity {
    // The text of a program which prints without end: only its last part is kept
    private static final int MAX_TEXT = 30000;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final StringBuilder pending = new StringBuilder();
    private boolean flushPosted;
    private TextView output;
    private ScrollView scroll;
    private EditText input;
    private Button enter;
    private Process process;
    private OutputStream stdin;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        int padding = (int) (8 * getResources().getDisplayMetrics().density);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        scroll = new ScrollView(this);
        output = new TextView(this);
        output.setTypeface(Typeface.MONOSPACE);
        output.setTextIsSelectable(true);
        output.setPadding(padding, padding, padding, padding);
        scroll.addView(output);
        root.addView(scroll, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1));
        LinearLayout bar = new LinearLayout(this);
        input = new EditText(this);
        input.setSingleLine(true);
        input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        input.setImeOptions(EditorInfo.IME_ACTION_SEND);
        input.setOnEditorActionListener((v, actionId, event) -> {
            // a key of a keyboard comes twice: down and up
            if (event == null || event.getAction() == android.view.KeyEvent.ACTION_DOWN) sendLine();
            return true;
        });
        enter = new Button(this);
        enter.setText("Enter");
        enter.setOnClickListener(v -> sendLine());
        bar.addView(input, new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1));
        bar.addView(enter, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, LinearLayout.LayoutParams.WRAP_CONTENT));
        root.addView(bar, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT));
        setContentView(root);
        mffActivity.fitSystemBars(this);
        // the keyboard writes to the line of the input, not to the text of the output
        input.requestFocus();
        setTitle(getIntent().getStringExtra("title"));
        if (getSupportActionBar() != null) getSupportActionBar().setDisplayHomeAsUpEnabled(true);
        // Android ended the app in the background and restores the activity: the program is not run a second time
        if (savedInstanceState == null) startProgram();
        else finish();
    }

    @Override
    public void onConfigurationChanged(Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
    }

    @Override
    public boolean onOptionsItemSelected(MenuItem item) {
        if (item.getItemId() != android.R.id.home) return super.onOptionsItemSelected(item);
        finish();
        return true;
    }

    // The extras: "files" the C files of the program, "arguments" its arguments (a line for each)
    private void startProgram() {
        ArrayList<String> command = new ArrayList<>();
        command.add(new File(getApplicationInfo().nativeLibraryDir, "libfbrun.so").getAbsolutePath());
        command.add("-delete");
        String files = getIntent().getStringExtra("files"), arguments = getIntent().getStringExtra("arguments");
        if (files == null) return;
        command.addAll(Arrays.asList(files.split("\n")));
        command.add("--");
        if (arguments != null && !arguments.isEmpty()) command.addAll(Arrays.asList(arguments.split("\n")));
        try {
            ProcessBuilder builder = new ProcessBuilder(command);
            builder.directory(new File(files.split("\n")[0]).getParentFile());
            builder.environment().put("TERM", "dumb");
            builder.redirectErrorStream(true);
            process = builder.start();
            stdin = process.getOutputStream();
        } catch (Exception ex) {
            append("Unable to start the program: " + ex + "\n");
            finished();
            return;
        }
        Thread reader = new Thread(() -> {
            char[] buffer = new char[4096];
            try (Reader stdout = new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8)) {
                int count;
                while ((count = stdout.read(buffer)) > 0) append(new String(buffer, 0, count));
            } catch (Exception ex) {
                // the stream is closed when the program ends
            }
            try {
                int exitCode = process.waitFor();
                // 128 + the signal: 139 is SIGSEGV
                append("\n[" + exitCode + (exitCode == 139 ? ": Segmentation fault" : "") + "]\n");
            } catch (InterruptedException ex) {
                return;
            }
            finished();
        });
        reader.setDaemon(true);
        reader.start();
    }

    // Called by the thread of the output: the text is shown in parts, and the thread waits when the program prints
    // faster than it can be shown
    private void append(String text) {
        synchronized (pending) {
            while (pending.length() > MAX_TEXT && !isFinishing() && Looper.myLooper() != Looper.getMainLooper()) {
                try {
                    pending.wait();
                } catch (InterruptedException ex) {
                    return;
                }
            }
            pending.append(text);
            if (flushPosted) return;
            flushPosted = true;
        }
        handler.postDelayed(this::flush, 100);
    }

    // Cls (ESC[2J) clears the console, the other sequences of the terminal are not shown
    private void flush() {
        if (isFinishing()) return;
        String text;
        synchronized (pending) {
            text = pending.toString();
            pending.setLength(0);
            flushPosted = false;
            pending.notifyAll();
        }
        int clear = text.lastIndexOf("\u001B[2J");
        if (clear >= 0) {
            output.setText("");
            text = text.substring(clear + 4);
        }
        text = text.replaceAll("\u001B(\\[[0-9;?]*[A-Za-z]|%[G@])", "").replace("\r\n", "\n");
        if (output.length() + text.length() > MAX_TEXT) {
            text = output.getText() + text;
            output.setText(text.substring(text.length() - MAX_TEXT / 2));
        } else {
            output.append(text);
        }
        scroll.post(() -> scroll.scrollTo(0, output.getHeight()));
    }

    private void finished() {
        handler.post(() -> {
            input.setEnabled(false);
            enter.setEnabled(false);
        });
    }

    // The line goes to the input of the program (Enter of a keyboard) and is shown after the prompt of Input (the
    // runtime of FreeBASIC does not echo it without a real terminal)
    private void sendLine() {
        if (stdin == null || !input.isEnabled()) return;
        final String line = input.getText().toString() + "\n";
        input.setText("");
        append(line);
        try {
            stdin.write(line.getBytes(StandardCharsets.UTF_8));
            stdin.flush();
        } catch (Exception ex) {
            append("[" + ex.getMessage() + "]\n");
        }
    }

    // Back or the arrow: the program ends at once, not when Android destroys the activity later
    @Override
    public void finish() {
        if (process != null) process.destroy();
        super.finish();
    }

    @Override
    protected void onDestroy() {
        if (process != null) process.destroy();
        synchronized (pending) {
            pending.setLength(0);
            pending.notifyAll();
        }
        super.onDestroy();
    }
}
