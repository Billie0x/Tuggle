#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "TGBackup.h"
#import "TGPickerCell.h"
#import "TGTableController.h"
#import "../src/TGLamps.h"

// Settings > Tuggle > Presets & Backup
@interface TGPresetsController : TGTableController <UIDocumentPickerDelegate>
@end

enum { kSave, kPresets, kFiles, kSections };

static NSString *count(NSUInteger n, NSString *one) {
    return [NSString stringWithFormat:@"%lu %@%@", (unsigned long)n, one, n == 1 ? @"" : @"s"];
}

@implementation TGPresetsController {
    NSArray<NSDictionary *> *_presets;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Presets & Backup";
}

- (void)reload {
    _presets = TGPresets();
    [super reload];
}

#pragma mark - List

- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return kSections; }

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return section == kSave ? 1 : section == kPresets ? (NSInteger)_presets.count : 2;
}

- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
    if (section == kPresets) return _presets.count ? @"My Presets" : nil;
    return section == kFiles ? @"Import and Export" : nil;
}

- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    if (section == kSave) {
        if (_presets.count >= TGMaxPresets) return [NSString stringWithFormat:@"You have %lu presets, which is the most Tuggle can hold. Delete one to save another.", (unsigned long)TGMaxPresets];
        return @"A preset remembers your lamp, color, placement, pulls, sound and every other setting.";
    }
    if (section == kFiles) return @"Export Everything puts your current setup, all your presets and all your own lamps in one file. "
                                   "Import adds a file's lamps and presets to yours and never removes any.";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == kSave) return [self buttonCell:@"Save Current Setup" symbol:@"plus.circle.fill" enabled:_presets.count < TGMaxPresets];
    if (path.section == kFiles) {
        return path.row == 0 ? [self buttonCell:@"Export Everything" symbol:@"square.and.arrow.up" enabled:YES]
                             : [self buttonCell:@"Import a File" symbol:@"square.and.arrow.down" enabled:YES];
    }
    NSDictionary *preset = _presets[path.row], *setup = preset[@"setup"];
    NSString *lamp = TGDesignName(setup[@"design"]) ?: TGLampWithID(setup[@"design"])[@"name"] ?: @"Bulb";
    __weak TGPresetsController *me = self;
    UIAction *remove = [self action:@"Delete" symbol:@"trash" handler:^{ [me askToDelete:preset]; }];
    remove.attributes = UIMenuElementAttributesDestructive;
    UIMenu *menu = [UIMenu menuWithChildren:@[
        [self action:@"Rename" symbol:@"pencil" handler:^{ [me askToRename:preset]; }],
        [self action:@"Export" symbol:@"square.and.arrow.up" handler:^{ [me share:TGExportPreset(preset)]; }],
        remove,
    ]];
    return [self itemCell:preset[@"name"] detail:[NSString stringWithFormat:@"%@, %@", lamp, TGColorName(setup[@"color"])] marked:NO
                  picture:TGPendantImage(setup[@"design"], setup[@"color"], YES) menu:menu];
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (path.section == kSave) {
        if (_presets.count < TGMaxPresets) [self saveCurrent];
    } else if (path.section == kPresets) {
        NSDictionary *preset = _presets[path.row];
        [self confirm:[NSString stringWithFormat:@"Use “%@”?", preset[@"name"]]
              message:@"It replaces your current settings. To keep those, save them as a preset first." button:@"Use" destructive:NO then:^{
            TGUseSetup(preset[@"setup"]);
            [[UINotificationFeedbackGenerator new] notificationOccurred:UINotificationFeedbackTypeSuccess];
        }];
    } else if (path.row == 0) {
        [self share:TGExportEverything()];
    } else {
        // Files made by other apps are listed too: phones without Tuggle don't know what a .tuggle file is.
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeItem] asCopy:YES];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    }
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)table trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section != kPresets) return nil;
    NSDictionary *preset = _presets[path.row];
    __weak TGPresetsController *me = self;
    UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"Delete"
        handler:^(UIContextualAction *a, UIView *view, void (^finished)(BOOL)) {
            finished(NO);
            [me askToDelete:preset];
        }];
    remove.backgroundColor = UIColor.systemRedColor;
    return [UISwipeActionsConfiguration configurationWithActions:@[remove]];
}

#pragma mark - Changing

// Names are unique, so a preset can be found again by its name.
- (NSString *)freeName:(NSString *)name except:(NSString *)old {
    NSArray *names = [TGPresets() valueForKey:@"name"];
    NSString *free = name;
    for (int n = 2; [names containsObject:free] && ![free isEqual:old]; n++) free = [NSString stringWithFormat:@"%@ %d", name, n];
    return free;
}

- (void)saveCurrent {
    NSString *suggestion = [self freeName:@"My Setup" except:nil];
    [self askName:@"Save Current Setup" current:suggestion then:^(NSString *name) {
        TGStorePresets([TGPresets() arrayByAddingObject:@{@"name": [self freeName:name except:nil], @"setup": TGCurrentSetup()}]);
        [self reload];
    }];
}

- (void)askToRename:(NSDictionary *)preset {
    NSString *old = preset[@"name"];
    [self askName:@"Rename Preset" current:old then:^(NSString *name) {
        NSString *free = [self freeName:name except:old];
        NSMutableArray *presets = [NSMutableArray new];
        for (NSDictionary *p in TGPresets()) {
            [presets addObject:[p[@"name"] isEqual:old] ? @{@"name": free, @"setup": p[@"setup"]} : p];
        }
        TGStorePresets(presets);
        [self reload];
    }];
}

- (void)askToDelete:(NSDictionary *)preset {
    [self confirm:[NSString stringWithFormat:@"Delete “%@”?", preset[@"name"]] message:@"Your current settings stay as they are. This can't be undone."
           button:@"Delete" destructive:YES then:^{
        NSMutableArray *presets = [NSMutableArray new];
        for (NSDictionary *p in TGPresets()) if (![p[@"name"] isEqual:preset[@"name"]]) [presets addObject:p];
        TGStorePresets(presets);
        [self reload];
    }];
}

#pragma mark - Import

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSString *problem = nil;
    NSDictionary *contents = urls.firstObject ? TGReadFile(urls.firstObject, &problem) : nil;
    // The picker is still closing, and only one screen can open at a time.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (contents) [self offer:contents];
        else [self tell:@"Couldn't import" message:problem];
    });
}

- (void)offer:(NSDictionary *)contents {
    NSUInteger lamps = [contents[@"lamps"] count], presets = [contents[@"presets"] count];
    NSDictionary *setup = contents[@"setup"];
    NSMutableArray *parts = [NSMutableArray new];
    if (lamps) [parts addObject:count(lamps, @"lamp")];
    if (presets) [parts addObject:count(presets, @"preset")];
    if (setup) [parts addObject:@"a full setup"];
    NSString *message = [NSString stringWithFormat:@"This file has %@.", [NSListFormatter localizedStringByJoiningStrings:parts]];
    if (setup) message = [message stringByAppendingString:@" Using its setup replaces your current settings."];

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Import" message:message preferredStyle:UIAlertControllerStyleAlert];
    if (lamps || presets) {
        [alert addAction:[UIAlertAction actionWithTitle:setup ? @"Add Lamps and Presets Only" : @"Add" style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *a) { [self add:contents use:nil]; }]];
    }
    if (setup) {
        [alert addAction:[UIAlertAction actionWithTitle:lamps || presets ? @"Add All and Use Setup" : @"Use Setup" style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *a) { [self add:contents use:setup]; }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)add:(NSDictionary *)contents use:(NSDictionary *)setup {
    NSString *problem = TGAddFile(contents);
    if (problem) {
        [self tell:@"Not enough room" message:problem];
        return;
    }
    if (setup) TGUseSetup(setup);
    [self reload];
    [self tell:@"Imported" message:setup ? @"The imported setup is now in use." : @"Your lamps are in My Lamps, and your presets are on this page."];
}

@end
