// Loaded into the SpringBoard of a simulated iPhone. Says which of the private methods in apis.txt exist there.
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>

static void say(NSString *line) {
    FILE *f = fopen(getenv("PROBE_OUT"), "a");
    if (!f) return;
    fprintf(f, "%s\n", line.UTF8String);
    fclose(f);
}

// Each line: "load <framework>", or "need|want <class> <method>". A + before the method means a class method.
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
        if (word.count != 3) continue;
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

static void lock(void) {
    id manager = ((id (*)(id, SEL))objc_msgSend)(NSClassFromString(@"SBLockScreenManager"), NSSelectorFromString(@"sharedInstance"));
    SEL sel = NSSelectorFromString(@"lockUIFromSource:withOptions:");
    if ([manager respondsToSelector:sel]) ((void (*)(id, SEL, int, id))objc_msgSend)(manager, sel, 1, nil);
    else say(@"can't lock the screen here");
}

__attribute__((constructor)) static void start(void) {
    if (![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ probe(); });
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL,
        (CFNotificationCallback)lock, CFSTR("com.billie.probe.lock"), NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
