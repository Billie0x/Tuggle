#import "TGBackup.h"
#import "TGPickerCell.h"
#import "TGPicture.h"
#import "TGTableController.h"
#import "../src/TGCordLayer.h"
#import "../src/TGLamps.h"
#import "../src/TGPrefs.h"

const NSUInteger TGMaxPresets = 30;
NSNotificationName const TGSetupChanged = @"TGSetupChanged";

static const NSInteger kVersion = 1;
static const unsigned long long kMaxFile = 20 * 1024 * 1024;

#pragma mark - Setups

// The rows of the settings page, which know each setting's default and allowed values.
// The main switch stays out: using a preset shouldn't turn Tuggle off.
static NSArray<NSDictionary *> *rows(void) {
    static NSArray *found;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *path = [[NSBundle bundleForClass:TGDesignCell.class] pathForResource:@"Root" ofType:@"plist"];
        NSMutableArray *some = [NSMutableArray new];
        for (NSDictionary *row in [NSDictionary dictionaryWithContentsOfFile:path][@"items"]) {
            if (row[@"key"] && row[@"default"] && ![row[@"key"] isEqual:@"enabled"]) [some addObject:row];
        }
        found = some;
    });
    return found;
}

static NSNumber *number(id value, double low, double high, double fallback) {
    BOOL ok = [value isKindOfClass:NSNumber.class] && isfinite([value doubleValue]);
    return @(ok ? MIN(MAX([value doubleValue], low), high) : fallback);
}

// Every setting, with the default wherever the value is missing or makes no sense.
static NSDictionary *checkedSetup(NSDictionary *from) {
    NSMutableDictionary *setup = [NSMutableDictionary new];
    for (NSDictionary *row in rows()) {
        NSString *key = row[@"key"];
        id value = from[key];
        NSArray *allowed = row[@"validValues"];
        BOOL ok = allowed ? value && [allowed containsObject:value] : [value isKindOfClass:NSNumber.class];
        setup[key] = !ok ? row[@"default"] : allowed ? value : @([value boolValue]);
    }
    NSString *design = from[@"design"];
    BOOL custom = [design isKindOfClass:NSString.class] && TGIsCustomDesign(design) && design.length <= 64;
    setup[@"design"] = custom || [TGDesigns() containsObject:design ?: @""] ? design : @"bulb";
    setup[@"color"] = TGIsColor(from[@"color"]) ? from[@"color"] : @"brass";
    setup[@"cordColor"] = TGIsColor(from[@"cordColor"]) ? from[@"cordColor"] : @"auto";
    setup[@"style"] = [TGCords() containsObject:from[@"style"] ?: @""] ? from[@"style"] : @"chain";
    setup[@"position"] = number(from[@"position"], 0, 1, TG_DEFAULT_POSITION);
    setup[@"length"] = number(from[@"length"], 40, 1000, TG_DEFAULT_LENGTH);
    return setup;
}

NSDictionary *TGCurrentSetup(void) {
    TGPrefs *prefs = [TGPrefs current];
    NSMutableDictionary *now = [NSMutableDictionary new];
    for (NSDictionary *row in rows()) {
        now[row[@"key"]] = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)row[@"key"], TG_DOMAIN));
    }
    now[@"design"] = prefs.design;
    now[@"color"] = prefs.color;
    now[@"cordColor"] = prefs.cordColor;
    now[@"style"] = prefs.style;
    now[@"position"] = @(prefs.position);
    now[@"length"] = @(prefs.length);
    return checkedSetup(now);
}

void TGUseSetup(NSDictionary *from) {
    NSMutableDictionary *setup = [checkedSetup(from) mutableCopy];
    if (TGIsCustomDesign(setup[@"design"]) && !TGLampWithID(setup[@"design"])) setup[@"design"] = @"bulb"; // deleted since
    for (NSString *key in setup) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)setup[key], TG_DOMAIN);
    }
    TGSettingsChanged();
    [NSNotificationCenter.defaultCenter postNotificationName:TGSetupChanged object:nil];
}

#pragma mark - Presets

static NSDictionary *checkedPreset(id preset) {
    if (![preset isKindOfClass:NSDictionary.class]) return nil;
    NSString *name = preset[@"name"];
    NSDictionary *setup = preset[@"setup"];
    if (![name isKindOfClass:NSString.class] || !name.length || name.length > 60) return nil;
    if (![setup isKindOfClass:NSDictionary.class]) return nil;
    return @{@"name": name, @"setup": checkedSetup(setup)};
}

static NSArray *checkedAll(id list, NSDictionary *(^check)(id)) {
    NSMutableArray *good = [NSMutableArray new];
    if ([list isKindOfClass:NSArray.class]) for (id item in list) {
        NSDictionary *checked = check(item);
        if (checked) [good addObject:checked];
    }
    return good;
}

NSArray<NSDictionary *> *TGPresets(void) {
    return checkedAll(CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("presets"), TG_DOMAIN)), ^(id p) { return checkedPreset(p); });
}

void TGStorePresets(NSArray<NSDictionary *> *presets) {
    CFPreferencesSetAppValue(CFSTR("presets"), presets.count ? (__bridge CFArrayRef)presets : NULL, TG_DOMAIN);
    CFPreferencesAppSynchronize(TG_DOMAIN);
}

#pragma mark - Export

static NSURL *writeFile(NSString *name, NSDictionary *contents) {
    NSMutableDictionary *file = [contents mutableCopy];
    file[@"format"] = @"tuggle";
    file[@"version"] = @(kVersion);
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:file format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    // Names can hold anything, file names can't.
    NSMutableCharacterSet *bad = [NSMutableCharacterSet characterSetWithCharactersInString:@"/\\:*?\"<>|"];
    [bad formUnionWithCharacterSet:NSCharacterSet.controlCharacterSet];
    [bad formUnionWithCharacterSet:NSCharacterSet.newlineCharacterSet];
    NSString *safe = [[name componentsSeparatedByCharactersInSet:bad] componentsJoinedByString:@" "];
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"Tuggle - %@.tuggle", safe]];
    return [data writeToFile:path atomically:YES] ? [NSURL fileURLWithPath:path] : nil;
}

NSURL *TGExportEverything(void) {
    NSDateFormatter *format = [NSDateFormatter new];
    format.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    format.dateFormat = @"yyyy-MM-dd";
    return writeFile([@"Backup " stringByAppendingString:[format stringFromDate:NSDate.date]],
                     @{@"setup": TGCurrentSetup(), @"presets": TGPresets(), @"lamps": TGLamps()});
}

NSURL *TGExportPreset(NSDictionary *preset) {
    NSDictionary *lamp = TGLampWithID(preset[@"setup"][@"design"]);
    return writeFile(preset[@"name"], @{@"presets": @[preset], @"lamps": lamp ? @[lamp] : @[]});
}

NSURL *TGExportLamp(NSDictionary *lamp) {
    return writeFile(lamp[@"name"], @{@"lamps": @[lamp]});
}

#pragma mark - Import

// Draws the picture again, so what gets stored was made on this phone and not by a stranger's file.
static NSDictionary *redrawnLamp(id candidate) {
    NSDictionary *lamp = TGCheckedLamp(candidate);
    UIImage *picture = lamp ? TGLoadPicture(lamp[@"png"], 240) : nil;
    if (!picture) return nil;
    CGFloat points = MAX(picture.size.width / TGLampPictureSize.width, picture.size.height / TGLampPictureSize.height) / 3;
    NSArray *frames = lamp[@"strip"] ? TGSplitStrip(lamp[@"strip"], [lamp[@"hooks"] count]) : nil;
    NSMutableDictionary *clean = [TGMakeLampPicture(frames ?: @[picture], frames ? [lamp[@"seconds"] doubleValue] : 0, 0, TGShapeOriginal, MIN(points, 1)) mutableCopy];
    clean[@"id"] = lamp[@"id"];
    clean[@"name"] = lamp[@"name"];
    return TGCheckedLamp(clean);
}

NSDictionary *TGReadFile(NSURL *url, NSString **problem) {
    NSNumber *size = nil;
    [url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
    if (size.unsignedLongLongValue > kMaxFile) {
        *problem = @"This file is too large to be a Tuggle file.";
        return nil;
    }
    NSData *data = [NSData dataWithContentsOfURL:url];
    NSDictionary *file = data ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:nil] : nil;
    if (![file isKindOfClass:NSDictionary.class] || ![file[@"format"] isEqual:@"tuggle"]) {
        *problem = @"This isn't a Tuggle file. Tuggle files end in .tuggle.";
        return nil;
    }
    if (![file[@"version"] isKindOfClass:NSNumber.class] || [file[@"version"] integerValue] > kVersion) {
        *problem = @"This file was made with a newer Tuggle. Update Tuggle, then try again.";
        return nil;
    }
    NSArray *lamps = file[@"lamps"], *presets = file[@"presets"];
    if (([lamps isKindOfClass:NSArray.class] && lamps.count > TGMaxLamps) || ([presets isKindOfClass:NSArray.class] && presets.count > TGMaxPresets)) {
        *problem = @"This file has more in it than Tuggle can hold.";
        return nil;
    }
    NSMutableDictionary *contents = [NSMutableDictionary new];
    contents[@"lamps"] = checkedAll(lamps, ^(id l) { return redrawnLamp(l); });
    contents[@"presets"] = checkedAll(presets, ^(id p) { return checkedPreset(p); });
    if ([file[@"setup"] isKindOfClass:NSDictionary.class]) contents[@"setup"] = checkedSetup(file[@"setup"]);
    if (!contents[@"setup"] && ![contents[@"lamps"] count] && ![contents[@"presets"] count]) {
        *problem = @"There is nothing in this file that Tuggle can use.";
        return nil;
    }
    return contents;
}

static NSString *full(NSString *what, NSUInteger have, NSUInteger more, NSUInteger max) {
    return [NSString stringWithFormat:@"You have %lu of %lu %@, and this file adds %lu. Delete some of yours first, then import it again.",
            (unsigned long)have, (unsigned long)max, what, (unsigned long)more];
}

NSString *TGAddFile(NSDictionary *contents) {
    NSMutableArray *lamps = [TGLamps() mutableCopy], *presets = [TGPresets() mutableCopy];
    NSUInteger lampsBefore = lamps.count, presetsBefore = presets.count, movingBefore = TGCountMoving(lamps);
    // An id is only ever given to one lamp, so the same id means it is already here.
    NSMutableSet *ids = [NSMutableSet setWithArray:[lamps valueForKey:@"id"]];
    for (NSDictionary *lamp in contents[@"lamps"]) {
        if ([ids containsObject:lamp[@"id"]]) continue;
        [ids addObject:lamp[@"id"]];
        [lamps addObject:lamp];
    }
    for (NSDictionary *preset in contents[@"presets"]) {
        if ([presets containsObject:preset]) continue;
        // Same name but different settings: keep both.
        NSString *base = TGShortName(preset[@"name"]) ?: @"Preset", *name = base;
        NSArray *names = [presets valueForKey:@"name"];
        for (int n = 2; [names containsObject:name]; n++) name = [NSString stringWithFormat:@"%@ %d", base, n];
        NSDictionary *renamed = @{@"name": name, @"setup": preset[@"setup"]};
        [presets addObject:renamed];
    }
    if (lamps.count > TGMaxLamps) return full(@"lamps", lampsBefore, lamps.count - lampsBefore, TGMaxLamps);
    if (TGCountMoving(lamps) > TGMaxMoving) return full(@"moving lamps", movingBefore, TGCountMoving(lamps) - movingBefore, TGMaxMoving);
    if (presets.count > TGMaxPresets) return full(@"presets", presetsBefore, presets.count - presetsBefore, TGMaxPresets);
    TGStoreLamps(lamps);
    TGStorePresets(presets);
    TGSettingsChanged();
    return nil;
}
