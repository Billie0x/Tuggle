// Loaded into the SpringBoard of a simulated iPhone. Says which of the private methods in apis.txt exist there.
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>

static void say(NSString *line) {
    FILE *f = fopen(getenv("PROBE_OUT"), "a");
    if (!f) return;
    fprintf(f, "%s\n", line.UTF8String);
    fclose(f);
}

// Every method of a class whose name has the word in it, or all without a word.
static void listMethods(NSString *name, NSString *word) {
    Class cls = NSClassFromString(name);
    if (!cls) say([name stringByAppendingString:@" (no such class)"]);
    for (int i = 0; cls && i < 2; i++) {
        unsigned n = 0;
        Method *m = class_copyMethodList(i ? cls : object_getClass(cls), &n);
        for (unsigned j = 0; j < n; j++) {
            NSString *sel = NSStringFromSelector(method_getName(m[j]));
            if (!word || [sel localizedCaseInsensitiveContainsString:word]) say([NSString stringWithFormat:@"  %@[%@ %@] %s", i ? @"-" : @"+", name, sel, method_getTypeEncoding(m[j])]);
        }
        free(m);
    }
}

static void findClasses(NSString *word) {
    unsigned n = 0;
    Class *all = objc_copyClassList(&n);
    for (unsigned i = 0; i < n; i++) if (strcasestr(class_getName(all[i]), word.UTF8String)) say([NSString stringWithFormat:@"  class %s", class_getName(all[i])]);
    free(all);
}

// Each line: "load <framework>", "list <class> [word]", "find <word>", or "need|want <class> <method>". A + before the method means a class method.
static void probe(void) {
    say([@"iOS " stringByAppendingString:NSProcessInfo.processInfo.operatingSystemVersionString]);
    int lost = 0;
    NSString *list = [NSString stringWithContentsOfFile:@(getenv("PROBE_LIST")) encoding:NSUTF8StringEncoding error:NULL];
    for (NSString *line in [list componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *word = [line componentsSeparatedByString:@" "];
        if (word.count == 2 && [word[0] isEqual:@"load"]) {
            NSString *path = [NSString stringWithFormat:@"/System/Library/PrivateFrameworks/%@.framework/%@", word[1], word[1]];
            if (!dlopen(path.UTF8String, RTLD_NOW) &&
                !dlopen([@(getenv("SIMULATOR_ROOT") ?: "") stringByAppendingString:path].UTF8String, RTLD_NOW)) say([@"NOT HERE  framework " stringByAppendingString:word[1]]);
        }
        if ([word[0] isEqual:@"list"] && word.count > 1) listMethods(word[1], word.count > 2 ? word[2] : nil);
        if ([word[0] isEqual:@"find"] && word.count > 1) findClasses(word[1]);
        if (word.count != 3 || !([word[0] isEqual:@"need"] || [word[0] isEqual:@"want"])) continue;
        BOOL need = [word[0] isEqual:@"need"], onClass = [word[2] hasPrefix:@"+"];
        SEL sel = NSSelectorFromString(onClass ? [word[2] substringFromIndex:1] : word[2]);
        Class cls = NSClassFromString(word[1]);
        Method m = !cls ? NULL : onClass ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
        if (!m && need) lost++;
        say([NSString stringWithFormat:@"%@ %@ %@ %s", m ? @"ok       " : need ? @"MISSING  " : @"not here ", word[1], word[2],
             m ? method_getTypeEncoding(m) : cls ? "" : "(no such class)"]);
    }
    say(lost ? [NSString stringWithFormat:@"RESULT %d missing", lost] : @"RESULT all found");
}

static id sharedOf(NSString *cls) {
    Class c = NSClassFromString(cls);
    SEL sel = NSSelectorFromString(@"sharedInstance");
    return [c respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(c, sel) : nil;
}

static BOOL locked(void) {
    id m = sharedOf(@"SBLockScreenManager");
    SEL sel = NSSelectorFromString(@"isUILocked");
    return [m respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(m, sel);
}

static void lock(void) {
    id m = sharedOf(@"SBLockScreenManager");
    SEL sel = NSSelectorFromString(@"lockUIFromSource:withOptions:");
    if ([m respondsToSelector:sel]) ((void (*)(id, SEL, int, id))objc_msgSend)(m, sel, 1, nil);
    else say(@"no lockUIFromSource:withOptions:");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ say([NSString stringWithFormat:@"after locking: locked %d", locked()]); });
}

// Turns the screen on, and pulls the Lock Screen down if locking didn't.
static void wake(void) {
    id light = sharedOf(@"SBBacklightController");
    SEL on = NSSelectorFromString(@"turnOnScreenFullyWithBacklightSource:");
    if ([light respondsToSelector:on]) ((void (*)(id, SEL, long long))objc_msgSend)(light, on, 2);
    else say(@"no turnOnScreenFullyWithBacklightSource:");
    if (locked()) return;
    id cover = sharedOf(@"SBCoverSheetPresentationManager");
    SEL show = NSSelectorFromString(@"setCoverSheetPresented:animated:withCompletion:");
    if ([cover respondsToSelector:show]) ((void (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)(cover, show, YES, NO, nil);
    else say(@"no setCoverSheetPresented:animated:withCompletion:");
}

// Tuggle's own code: what each switch says, then pulls some of them and looks again.
static void actions(void) {
    void (*query)(NSString *, void (^)(NSInteger)) = dlsym(RTLD_SELF, "TGQueryState");
    void (*run)(NSString *, void (^)(NSString *)) = dlsym(RTLD_SELF, "TGRunAction");
    if (!query || !run) { say(@"no Tuggle actions here"); return; }
    NSArray<NSString *> *all = @[@"flashlight", @"dnd", @"dark", @"lowpower", @"rotation", @"silent", @"wifi", @"bluetooth", @"airplane", @"nightshift"];
    void (^states)(NSString *) = ^(NSString *when) {
        for (NSString *a in all) query(a, ^(NSInteger s) { say([NSString stringWithFormat:@"%@: %@ is %@", when, a, s < 0 ? @"UNKNOWN" : s ? @"on" : @"off"]); });
    };
    states(@"before");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        for (NSString *a in @[@"dark", @"rotation", @"silent", @"wifi", @"airplane"]) run(a, ^(NSString *label) { say([NSString stringWithFormat:@"pulled %@: %@", a, label]); });
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ states(@"after"); });
}

// What is on the cover sheet, which is also the Lock Screen.
static void look(void) {
    int lamps = 0;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            NSMutableArray<UIView *> *views = [NSMutableArray arrayWithObject:w];
            while (views.count) {
                UIView *v = views.firstObject; [views removeObjectAtIndex:0];
                if ([NSStringFromClass(v.class) isEqual:@"TGCordView"] && ++lamps) say([NSString stringWithFormat:@"lamp in %@ of %@, hidden %d, window hidden %d", NSStringFromClass(v.superview.class), NSStringFromClass(w.class), v.hidden, w.hidden]);
                [views addObjectsFromArray:v.subviews];
            }
        }
    }
    say([NSString stringWithFormat:@"%d lamps, locked %d", lamps, locked()]);
}

static void on(const char *name, void (*step)(void)) {
    int token;
    notify_register_dispatch(name, &token, dispatch_get_main_queue(), ^(int t) {
        say([NSString stringWithFormat:@"step %s", name]);
        @try { step(); } @catch (NSException *e) { say([NSString stringWithFormat:@"%s failed: %@", name, e]); }
    });
}

__attribute__((constructor)) static void start(void) {
    if (![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ probe(); });
    on("com.billie.probe.lock", lock);
    on("com.billie.probe.wake", wake);
    on("com.billie.probe.look", look);
    on("com.billie.probe.actions", actions);
}
