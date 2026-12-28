#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import "../TGPrefs.h"

@interface TGRootListController : PSListController
@end

@implementation TGRootListController

- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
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
    [self notifyTweak];
}

- (void)notifyTweak {
    CFPreferencesAppSynchronize(TG_DOMAIN);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), TG_CHANGED, NULL, NULL, YES);
}

- (void)resetSettings {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Reset Tuggle?"
        message:@"All Tuggle settings go back to how they were at first." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        for (PSSpecifier *s in self.specifiers) {
            NSString *key = [s propertyForKey:@"key"];
            if (key) CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, TG_DOMAIN);
        }
        [self notifyTweak];
        [self reloadSpecifiers];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
