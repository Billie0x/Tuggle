#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSControlTableCell.h>
#import "TGBackup.h"
#import "TGHeaderView.h"
#import "TGPickerCell.h"
#import "../src/TGPrefs.h"

@interface TGRootListController : PSListController
@end

// Symbol and tile color for each row that has an icon.
static NSDictionary<NSString *, NSArray *> *rowIcons(void) {
    return @{
        @"enabled": @[@"power", UIColor.systemGreenColor],
        @"shortAction": @[@"hand.tap.fill", UIColor.systemOrangeColor],
        @"longAction": @[@"arrow.down.to.line", UIColor.systemRedColor],
        @"doubleAction": @[@"arrow.2.squarepath", UIColor.systemPurpleColor],
        @"myLamps": @[@"photo.fill", UIColor.systemPurpleColor],
        @"presets": @[@"square.stack.fill", UIColor.systemOrangeColor],
        @"placement": @[@"iphone", UIColor.systemBlueColor],
        @"holdToMove": @[@"hand.draw.fill", UIColor.systemGreenColor],
        @"sound": @[@"speaker.wave.2.fill", UIColor.systemPinkColor],
        @"soundInSilent": @[@"bell.slash.fill", UIColor.systemRedColor],
        @"glow": @[@"lightbulb.fill", UIColor.systemYellowColor],
        @"label": @[@"text.bubble.fill", UIColor.systemBlueColor],
        @"haptics": @[@"waveform", UIColor.systemPinkColor],
        @"sway": @[@"wind", UIColor.systemTealColor],
        @"showInNC": @[@"bell.badge.fill", UIColor.systemIndigoColor],
    };
}

static UIImage *iconTile(NSString *symbol, UIColor *color) {
    CGRect r = CGRectMake(0, 0, 29, 29);
    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
    UIImage *glyph = [[UIImage systemImageNamed:symbol withConfiguration:config] imageWithTintColor:UIColor.whiteColor
        renderingMode:UIImageRenderingModeAlwaysOriginal];
    return [[[UIGraphicsImageRenderer alloc] initWithSize:r.size] imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [color setFill];
        [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:7] fill];
        CGSize s = glyph.size;
        [glyph drawAtPoint:CGPointMake((r.size.width - s.width) / 2, (r.size.height - s.height) / 2)];
    }];
}

@implementation TGRootListController {
    TGHeaderView *_header;
    TGCreditView *_credit;
}

- (UITableViewStyle)tableViewStyle {
    return UITableViewStyleInsetGrouped;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.view.tintColor = TGAccent();
    // A preset or an imported setup changes the rows here too.
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(reloadSpecifiers) name:TGSetupChanged object:nil];
    _header = [[TGHeaderView alloc] initWithFrame:CGRectMake(0, 0, 320, 244)];
    _credit = [[TGCreditView alloc] initWithFrame:CGRectMake(0, 0, 320, 96)];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    // A table only notices a header's new width when the header is set again.
    CGFloat width = self.table.bounds.size.width;
    if (self.table.tableHeaderView != _header || _header.frame.size.width != width) {
        _header.frame = CGRectMake(0, 0, width, 244);
        self.table.tableHeaderView = _header;
    }
    if (self.table.tableFooterView != _credit || _credit.frame.size.width != width) {
        _credit.frame = CGRectMake(0, 0, width, 96);
        self.table.tableFooterView = _credit;
    }
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [super tableView:table cellForRowAtIndexPath:path];
    if ([cell respondsToSelector:@selector(control)]) {
        id control = [(PSControlTableCell *)cell control];
        if ([control isKindOfClass:UISwitch.class]) [control setOnTintColor:TGAccent()];
    }
    return cell;
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
        NSDictionary *icons = rowIcons();
        for (PSSpecifier *s in _specifiers) {
            NSArray *icon = icons[[s propertyForKey:@"key"] ?: s.identifier ?: @""];
            if (icon) [s setProperty:iconTile(icon[0], icon[1]) forKey:@"iconImage"];
        }
    }
    return _specifiers;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    id value = key ? CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, TG_DOMAIN)) : nil;
    return value ?: [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return;
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, TG_DOMAIN);
    if ([key isEqual:@"style"]) TGSettingsChanged(); // the previews show the cord too
    else [self notifyTweak];
}

- (void)notifyTweak {
    CFPreferencesAppSynchronize(TG_DOMAIN);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), TG_CHANGED, NULL, NULL, YES);
}

- (void)resetSettings {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Reset Tuggle?"
        message:@"All Tuggle settings go back to how they were at first. Your own lamps and presets stay." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        for (PSSpecifier *s in self.specifiers) {
            NSString *key = [s propertyForKey:@"key"];
            if (key) CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, TG_DOMAIN);
        }
        // These are set on their own screens, not by rows here.
        for (NSString *key in @[@"design", @"color", @"cordColor", @"position", @"length", @"side"]) {
            CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, TG_DOMAIN);
        }
        [self notifyTweak];
        [self reloadSpecifiers];
        [NSNotificationCenter.defaultCenter postNotificationName:TGStyleChanged object:nil];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
