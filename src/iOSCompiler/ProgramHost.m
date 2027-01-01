/*
 * ProgramHost.m - the host of the iOS IDE: mffUIKit.m (the controls) and the programs which the IDE compiles on the device.
 *
 * iOS starts no other program and runs no machine code which is not signed. The compiler (Compilers/iOS: fbc, clang and
 * wasm-ld as WebAssembly) works in a hidden WebView, the program it makes is WebAssembly too: the interpreter wasm.c runs
 * it here, in the app of the IDE, with real controls of UIKit. It has a window of its own over the one of the IDE, with a
 * bar to close it, and a console for Print and Input.
 *
 * mffUIKit.m has the state of one program (the window, the main form, the bar of the menu). Here are two: programContext
 * changes it, an event goes to the program or to the IDE by its control. A control of the program is a number of 32 bits,
 * the first 4 GB of an app of iOS have no memory, so no pointer of the IDE is so small.
 *
 * It is compiled in place of mffUIKit.m, with wasm.c, bridge.c and server.c (src/iOSCompiler/build.sh).
 */
#include "../../Controls/MyFbFramework/mff/Apple/mffApple.h"
#include <pthread.h>
#include <stdint.h>
/* mffUIKit.m does not use all of them */
#define MAYBE __attribute__((unused)) static
MAYBE void host_OnClick(void *c);
MAYBE void host_OnChange(void *c, int what);
MAYBE void host_OnDblClick(void *c);
MAYBE int host_OnExpand(void *c, int i, int k);
MAYBE void host_OnMouse(void *c, int k, int b, int x, int y, int s);
MAYBE int host_OnKey(void *c, int k, int key, int s);
MAYBE void host_OnResize(void *c, int w, int h);
MAYBE void host_OnMove(void *c, int x, int y);
MAYBE void host_OnClose(void *c);
MAYBE void host_OnTimer(void *c);
MAYBE void host_OnPaint(void *c);
MAYBE void host_OnMenu(int i);
#define mffOnClick host_OnClick
#define mffOnChange host_OnChange
#define mffOnDblClick host_OnDblClick
#define mffOnExpand host_OnExpand
#define mffOnMouse host_OnMouse
#define mffOnKey host_OnKey
#define mffOnResize host_OnResize
#define mffOnMove host_OnMove
#define mffOnClose host_OnClose
#define mffOnTimer host_OnTimer
#define mffOnPaint host_OnPaint
#define mffOnMenu host_OnMenu
#include "../../Controls/MyFbFramework/mff/UIKit/mffUIKit.m"
#undef mffOnClick
#undef mffOnChange
#undef mffOnDblClick
#undef mffOnExpand
#undef mffOnMouse
#undef mffOnKey
#undef mffOnResize
#undef mffOnMove
#undef mffOnClose
#undef mffOnTimer
#undef mffOnPaint
#undef mffOnMenu
#include "bridge.h"
#include "server.h"

/* state: 0 - no program, 1 - it runs, 2 - it is over, its console is still shown */
static int state, busy, painting; static BOOL repaint, closing;
static CFAbsoluteTime lastPump;
static NSData *compiled;
typedef void (*ProgramEnded)(const char *output, const char *error, int exitCode);
static ProgramEnded ended;

/* ---- The two states of mffUIKit.m: 0 - the IDE, 1 - the program */
static int context;
static UIWindow *otherWindow; static UIView *otherForm, *otherMenu; static NSString *otherItems; static UIUserInterfaceStyle otherStyle;
#define SWAP(T, a, b) { T t_ = a; a = b; b = t_; }
static int programContext(int n) {
	int old = context;
	if (n != old) {
		SWAP(UIWindow *, mffMainWindow, otherWindow) SWAP(UIView *, mffMainFormView, otherForm) SWAP(UIView *, mffMenuBar, otherMenu)
		SWAP(NSString *, mffMenuBarItems, otherItems) SWAP(UIUserInterfaceStyle, mffStyle, otherStyle)
		context = n;
	}
	return old;
}
@interface MffRootController (Program)
- (void)mffLayoutForms;
@end
@interface MffIdeRoot : MffRootController
@end
@implementation MffIdeRoot
- (void)mffLayoutForms { int o = programContext(0); [super mffLayoutForms]; programContext(o); }
@end
/* The root of the program has the bar with its name and the button which closes it, over the forms */
enum { BAR = 40 };
@interface MffProgramRoot : MffRootController
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) UILabel *name;
@property (nonatomic, strong) UIButton *close;
@end
static void stopProgram(void);
@implementation MffProgramRoot
- (void)mffLayoutForms {
	if (!state) return;
	int o = programContext(1); [super mffLayoutForms]; programContext(o);
	UIEdgeInsets i = self.view.safeAreaInsets; CGFloat w = self.view.bounds.size.width, y = i.top - BAR;
	self.bar.frame = CGRectMake(0, 0, w, i.top);
	self.close.frame = CGRectMake(w - i.right - 52, y, 48, BAR);
	self.name.frame = CGRectMake(i.left + 12, y, w - i.left - i.right - 72, BAR);
}
- (void)closeProgram { mffAfterEvent(^{ if (state) stopProgram(); }); }
@end

/* ---- The console: Print and the keys */
@interface MffConsole : UIView <UIKeyInput>
@property (nonatomic, strong) UITextView *text;
@property (nonatomic, strong) NSMutableArray<NSNumber *> *keys;
@end
static MffConsole *console; static NSMutableData *output; static NSUInteger shown;
static void sendKeys(void) {
	while (console.keys.count && state == 1 && !wasm_stopped) {
		int k = [console.keys[0] intValue]; [console.keys removeObjectAtIndex:0];
		program_key(k, k == 8 || k == 13);
	}
}
@implementation MffConsole
- (instancetype)initWithFrame:(CGRect)r {
	self = [super initWithFrame:r];
	self.keys = [NSMutableArray array];
	self.text = [[UITextView alloc] initWithFrame:self.bounds];
	self.text.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	self.text.editable = NO;
	self.text.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular];
	self.text.backgroundColor = [UIColor blackColor];
	self.text.textColor = [UIColor colorWithWhite:0.9 alpha:1];
	self.text.accessibilityIdentifier = @"console";
	[self addSubview:self.text];
	UITapGestureRecognizer *t = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tap)];
	t.cancelsTouchesInView = NO;
	[self addGestureRecognizer:t];
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];
	return self;
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)keyboard:(NSNotification *)n {
	CGRect r = [self convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
	CGFloat h = MAX(0, CGRectGetMaxY(self.bounds) - r.origin.y);
	self.text.contentInset = UIEdgeInsetsMake(0, 0, h, 0);
	[self toEnd];
}
- (void)toEnd { [self.text scrollRangeToVisible:NSMakeRange(self.text.textStorage.length, 0)]; }
- (void)tap { if (state == 1) [self becomeFirstResponder]; }
- (BOOL)canBecomeFirstResponder { return YES; }
- (BOOL)hasText { return YES; }
- (UITextAutocorrectionType)autocorrectionType { return UITextAutocorrectionTypeNo; }
- (UITextAutocapitalizationType)autocapitalizationType { return UITextAutocapitalizationTypeNone; }
- (void)insertText:(NSString *)t {
	for (NSUInteger i = 0; i < t.length; i++) { unichar c = [t characterAtIndex:i]; [self.keys addObject:@(c == '\n' ? 13 : c)]; }
	/* A program which calculates gets them in program_sleep or wasm_tick */
	if (!wasm_depth) sendKeys();
}
- (void)deleteBackward { [self.keys addObject:@8]; if (!wasm_depth) sendKeys(); }
@end

static UIView *programRoot(void) { int o = programContext(1); UIView *v = mffMainWindow.rootViewController.view; programContext(o); return v; }
static BOOL formShown(void) { for (UIView *v in programRoot().subviews) if (v != console && !v.hidden && [v isKindOfClass:[MffView class]] && ((MffView *)v).mffIsForm) return YES; return NO; }
static NSString *utf8(NSData *d) {
	/* Bytes which are not UTF-8 (a code page) are shown as Latin 1 */
	return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:d encoding:NSISOLatin1StringEncoding] ?: @"";
}
static void showConsole(void) {
	if (shown >= output.length || !state) return;
	NSUInteger end = output.length; const uint8_t *b = output.bytes;
	/* A character whose other bytes come with the next Print waits */
	if (state == 1) for (NSUInteger i = 1; i <= 3 && i <= end - shown; i++) { uint8_t c = b[end - i]; if ((c & 0xc0) == 0x80) continue; if (c >= 0xc0 && i < (c >= 0xf0 ? 4u : c >= 0xe0 ? 3u : 2u)) end -= i; break; }
	if (end <= shown) return;
	if (!console) {
		UIView *root = programRoot();
		console = [[MffConsole alloc] initWithFrame:root.bounds];
		[root insertSubview:console atIndex:0];
		[root setNeedsLayout];
	}
	NSTextStorage *s = console.text.textStorage;
	NSString *t = [utf8([output subdataWithRange:NSMakeRange(shown, end - shown)]) stringByReplacingOccurrencesOfString:@"\r" withString:@""];
	shown = end;
	[s beginEditing];
	[s appendAttributedString:[[NSAttributedString alloc] initWithString:t attributes:@{NSFontAttributeName: console.text.font, NSForegroundColorAttributeName: console.text.textColor}]];
	if (s.length > 100000) [s deleteCharactersInRange:NSMakeRange(0, s.length - 80000)];
	[s endEditing];
	[console toEnd];
}
void program_print(const char *t, size_t n) {
	/* A program which prints without an end must not take all the memory */
	if (output.length > 4 << 20) { [output replaceBytesInRange:NSMakeRange(0, 2 << 20) withBytes:NULL length:0]; shown = shown > 2 << 20 ? shown - (2 << 20) : 0; }
	[output appendBytes:t length:n];
}
void program_console(int clear, int *columns, int *rows) {
	if (clear) { shown = output.length; [console.text.textStorage deleteCharactersInRange:NSMakeRange(0, console.text.textStorage.length)]; return; }
	CGSize s = programRoot().bounds.size; *columns = (int)(s.width / 7.9); *rows = (int)(s.height / 15.6);
}
char *program_input(void) {
	showConsole();
	/* The question is the last line of the console */
	NSString *t = console.text.text ?: @""; NSRange r = [t rangeOfString:@"\n" options:NSBackwardsSearch];
	NSString *q = r.location == NSNotFound ? t : [t substringFromIndex:r.location + 1];
	int o = programContext(1);
	char *s = mffInputBox(NULL, q.UTF8String, "", 0);
	programContext(o);
	if (s) program_print(s, strlen(s));
	program_print("\n", 1); showConsole();
	return s;
}

/* ---- The window and the end of the program */
static void finish(void);
static void stopProgram(void) {
	closing = YES;
	if (state == 2) { finish(); return; }
	wasm_stop("");
	/* The nested loops of the modal forms return, then the calls of the program */
	for (UIView *v in programRoot().subviews) if ([v isKindOfClass:[MffView class]]) ((MffView *)v).mffModalDone = YES;
	if (!wasm_depth) finish();
}
static UIWindow *window; static MffProgramRoot *root;

static void openWindow(NSString *title) {
	UIWindow *ide = mffMainWindow;
	if (![ide.rootViewController isKindOfClass:[MffIdeRoot class]]) object_setClass(ide.rootViewController, [MffIdeRoot class]);
	window = ide.windowScene ? [[UIWindow alloc] initWithWindowScene:ide.windowScene] : [[UIWindow alloc] initWithFrame:ide.bounds];
	root = [[MffProgramRoot alloc] init];
	root.view.backgroundColor = [UIColor systemBackgroundColor];
	root.additionalSafeAreaInsets = UIEdgeInsetsMake(BAR, 0, 0, 0);
	window.overrideUserInterfaceStyle = mffStyle;
	window.rootViewController = root;
	root.bar = [[UIView alloc] init];
	root.bar.backgroundColor = [UIColor secondarySystemBackgroundColor];
	root.name = [[UILabel alloc] init];
	root.name.text = title;
	root.name.font = [UIFont boldSystemFontOfSize:15];
	root.close = [UIButton buttonWithType:UIButtonTypeSystem];
	[root.close setTitle:@"\u2715" forState:UIControlStateNormal];
	root.close.titleLabel.font = [UIFont systemFontOfSize:20];
	root.close.accessibilityLabel = @"Close the program";
	[root.close addTarget:root action:@selector(closeProgram) forControlEvents:UIControlEventTouchUpInside];
	[root.bar addSubview:root.name];
	[root.bar addSubview:root.close];
	[root.view insertSubview:root.bar atIndex:0];
	otherWindow = window; otherForm = nil; otherMenu = nil; otherItems = nil; otherStyle = mffStyle;
	[window makeKeyAndVisible];
}
static void repaintAll(UIView *v) { [v setNeedsDisplay]; for (UIView *s in v.subviews) repaintAll(s); }
/* No call of the program is running: its controls and its memory go, the IDE is shown again */
static void finish(void) {
	if (!state || wasm_depth) return;
	BOOL first = state == 1, forms = formShown();
	NSString *error = @(wasm_error); int code = program_exit_code;
	if (first) {
		if (error.length) { NSString *l = [NSString stringWithFormat:@"\n%@\n", error]; program_print(l.UTF8String, strlen(l.UTF8String)); }
		state = 2;
		showConsole();
		programContext(1); program_free(); programContext(0);
		if (ended) { NSString *t = utf8(output); ended(t.UTF8String, error.UTF8String, code); }
		/* The text of a program without forms and an error stay to be read until the window is closed */
		if (!closing && console && (!forms || error.length)) { [console resignFirstResponder]; root.name.text = [@"\u25a0 " stringByAppendingString:root.name.text ?: @""]; return; }
	}
	state = 0;
	[window.rootViewController dismissViewControllerAnimated:NO completion:nil];
	window.hidden = YES;
	if (@available(iOS 13.0, *)) window.windowScene = nil;
	window = nil; root = nil; console = nil; output = nil; shown = 0;
	otherWindow = nil; otherForm = nil; otherMenu = nil; otherItems = nil;
	[mffMainWindow makeKeyAndVisible];
}
/* After every call of the program */
static void left(int old) {
	programContext(old);
	if (wasm_depth || state != 1) return;
	showConsole();
	if (repaint) { repaint = NO; repaintAll(programRoot()); }
	if (wasm_stopped) mffAfterEvent(^{ if (state == 1 && wasm_stopped && !wasm_depth) finish(); });
}

/* ---- Waiting: UIKit works meanwhile */
void program_sleep(int ms) {
	showConsole();
	CFAbsoluteTime end = CFAbsoluteTimeGetCurrent() + MAX(ms, 0) / 1000.0;
	do {
		sendKeys();
		CFRunLoopRunInMode(kCFRunLoopDefaultMode, MAX(0, MIN(0.05, end - CFAbsoluteTimeGetCurrent())), false);
	} while (!wasm_stopped && CFAbsoluteTimeGetCurrent() < end);
	sendKeys();
	lastPump = CFAbsoluteTimeGetCurrent();
}
/* A long calculation: the events of the program do not interrupt it, but it can be closed */
void wasm_tick(void) {
	CFAbsoluteTime t = CFAbsoluteTimeGetCurrent();
	if (t - lastPump < 0.1 || busy || painting) return;
	showConsole();
	busy = 1;
	for (int i = 0; i < 20 && CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0, true) == kCFRunLoopRunHandledSource; i++);
	busy = 0;
	sendKeys();
	lastPump = CFAbsoluteTimeGetCurrent();
}

/* ---- The events */
#define MINE(c) ((uintptr_t)(c) <= UINT32_MAX)
#define CAN (state == 1 && !busy && !wasm_stopped)
#define ENTER if (!wasm_depth) lastPump = CFAbsoluteTimeGetCurrent(); int o = programContext(1);
#define EVENT(MY, IDE) { if (MINE(c)) { if (CAN) { ENTER MY; left(o); } } else { int o = programContext(0); IDE; programContext(o); } }
static void host_OnClick(void *c) EVENT(program_OnClick(c), mffOnClick(c))
static void host_OnChange(void *c, int what) EVENT(program_OnChange(c, what), mffOnChange(c, what))
static void host_OnDblClick(void *c) EVENT(program_OnDblClick(c), mffOnDblClick(c))
static int host_OnExpand(void *c, int i, int k) { int r = 0; EVENT(r = program_OnExpand(c, i, k), r = mffOnExpand(c, i, k)) return r; }
static void host_OnMouse(void *c, int k, int b, int x, int y, int s) EVENT(program_OnMouse(c, k, b, x, y, s), mffOnMouse(c, k, b, x, y, s))
static int host_OnKey(void *c, int k, int key, int s) { int r = 0; EVENT(r = program_OnKey(c, k, key, s), r = mffOnKey(c, k, key, s)) return r; }
static void host_OnResize(void *c, int w, int h) EVENT(program_OnResize(c, w, h), mffOnResize(c, w, h))
static void host_OnMove(void *c, int x, int y) EVENT(program_OnMove(c, x, y), mffOnMove(c, x, y))
static void host_OnClose(void *c) EVENT(program_OnClose(c), mffOnClose(c))
static void host_OnTimer(void *c) EVENT(program_OnTimer(c), mffOnTimer(c))
static void host_OnPaint(void *c) {
	if (MINE(c) && busy) repaint = YES;
	painting++;
	EVENT(program_OnPaint(c), mffOnPaint(c))
	painting--;
}
static void host_OnMenu(int i) { if (context == 1) { if (CAN) { ENTER program_OnMenu(i); left(o); } } else mffOnMenu(i); }

/* ---- The compiler */
@interface MffCompiler : NSObject <WKScriptMessageHandler, WKNavigationDelegate>
@end
static MffCompiler *compiler; static WKWebView *web; static int webPort, webReady, requestId, compileState; static NSString *answer, *stageText;
static void unable(NSString *reason) { if (compileState == 1) { answer = [@"result=0\nerror=" stringByAppendingString:[reason stringByReplacingOccurrencesOfString:@"\n" withString:@" "]]; compileState = 2; } }
static void closeCompiler(void) {
	[web.configuration.userContentController removeScriptMessageHandlerForName:@"compiler"];
	[web stopLoading]; [web removeFromSuperview]; web = nil; webReady = 0; webPort = 0;
}
@implementation MffCompiler
- (void)userContentController:(WKUserContentController *)u didReceiveScriptMessage:(WKScriptMessage *)m {
	NSDictionary *d = m.body;
	if (![d isKindOfClass:[NSDictionary class]]) return;
	if (d[@"ready"]) { webReady = 1; return; }
	if ([d[@"id"] intValue] != requestId || compileState != 1) return;
	if (d[@"stage"]) { stageText = d[@"stage"]; return; }
	if (d[@"unable"]) { unable(d[@"unable"]); return; }
	NSString *p = d[@"program"];
	compiled = p.length ? [[NSData alloc] initWithBase64EncodedString:p options:0] : nil;
	answer = d[@"answer"] ?: @"result=0\n";
	compileState = 2;
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { closeCompiler(); unable(@"iOS closed the compiler, there was not enough memory for it"); }
- (void)webView:(WKWebView *)w didFailProvisionalNavigation:(WKNavigation *)n withError:(NSError *)e { closeCompiler(); unable(e.localizedDescription); }
@end
static NSString *compilerFolder(void) { return [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"Compiler"]; }
static void onMain(void (^b)(void)) { if ([NSThread isMainThread]) b(); else dispatch_sync(dispatch_get_main_queue(), b); }
static void waitShort(void) { if ([NSThread isMainThread]) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.05, false); else usleep(50000); }

/* The bundle has the compiler */
int mffProgramCanCompile(void) { return [[NSFileManager defaultManager] fileExistsAtPath:[compilerFolder() stringByAppendingPathComponent:@"kit.json"]]; }
/* Waits for the answer (the format of ShowWebCompileAnswer of Main.bas, with malloc). stage gets the steps. The program
   is kept for mffProgramRun */
char *mffProgramCompile(const void *request, int length, void (*stage)(const char *)) {
	__block int started = 0;
	onMain(^{
		if (compileState == 1) return;
		compileState = 1; started = 1; answer = nil; stageText = nil; compiled = nil; requestId++;
		[UIApplication sharedApplication].idleTimerDisabled = YES;
	});
	if (!started) return strdup("result=0\nerror=The compilation is already running");
	int port = server_start(compilerFolder().fileSystemRepresentation);
	onMain(^{
		if (!port) { unable(@"The server of the compiler did not start"); return; }
		if (web && webPort != port) closeCompiler();
		if (!web) {
			if (!compiler) compiler = [[MffCompiler alloc] init];
			WKWebViewConfiguration *c = [[WKWebViewConfiguration alloc] init];
			[c.userContentController addScriptMessageHandler:compiler name:@"compiler"];
			/* Behind the forms: iOS slows down a page which is in no window */
			web = [[WKWebView alloc] initWithFrame:CGRectMake(0, 0, 10, 10) configuration:c];
			web.navigationDelegate = compiler; web.userInteractionEnabled = NO;
			int o = programContext(0); [mffMainWindow insertSubview:web atIndex:0]; programContext(o);
			webPort = port; webReady = 0;
			[web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/", port]]]];
		}
	});
	CFAbsoluteTime begin = CFAbsoluteTimeGetCurrent(); __block int state_ = 1; BOOL sent = NO;
	__block NSString *now = nil; NSString *before = nil;
	while (state_ == 1) {
		__block int ready = 0;
		onMain(^{ state_ = compileState; ready = webReady; now = stageText; });
		if (state_ != 1) break;
		if (ready && !sent) {
			sent = YES; char path[80]; server_request(request, (size_t)length, path);
			NSString *js = [NSString stringWithFormat:@"compile('%s', %d); 0", path, requestId];
			onMain(^{ [web evaluateJavaScript:js completionHandler:nil]; });
		} else if (!sent && CFAbsoluteTimeGetCurrent() - begin > 60) onMain(^{ closeCompiler(); unable(@"The page of the compiler did not open"); });
		if (stage && now && now != before) { before = now; stage(now.UTF8String); }
		waitShort();
	}
	__block char *r = NULL;
	onMain(^{ r = strdup(answer.UTF8String ?: "result=0\n"); compileState = 0; [UIApplication sharedApplication].idleTimerDisabled = NO; });
	return r;
}
/* Runs the program which was compiled last: folder - its current folder, end - called in the main thread after its end */
void mffProgramRun(const char *folder, const char *title, const char *arguments, ProgramEnded end) {
	NSString *f = mffStr(folder), *t = mffStr(title), *a = mffStr(arguments);
	CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopDefaultMode, ^{
		if (!compiled || state == 1) return;
		if (state) { closing = YES; finish(); }
		wasm_stack_end = (char *)pthread_get_stackaddr_np(pthread_self()) - pthread_get_stacksize_np(pthread_self()) + 256 * 1024;
		ended = end; closing = repaint = NO; busy = 0; output = [NSMutableData data]; shown = 0;
		[mffMainWindow endEditing:YES];
		openWindow(t);
		state = 1;
		[root.view setNeedsLayout];
		lastPump = CFAbsoluteTimeGetCurrent();
		int o = programContext(1);
		int ok = program_start(compiled.bytes, compiled.length, f.fileSystemRepresentation, a.UTF8String);
		programContext(o);
		if (!ok) wasm_stopped = 1;
		/* From now on the touches are the ones of the program */
		left(1);
		if (!wasm_stopped && console && !formShown()) [programRoot() bringSubviewToFront:console];
	});
	CFRunLoopWakeUp(CFRunLoopGetMain());
}
