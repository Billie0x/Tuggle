#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "TGBackup.h"
#import "TGLampEditor.h"
#import "TGPickerCell.h"
#import "TGPicture.h"
#import "TGTableController.h"
#import "../src/TGLamps.h"

// Settings > Tuggle > My Lamps
@interface TGLampsController : TGTableController <PHPickerViewControllerDelegate, UIDocumentPickerDelegate>
@end

@implementation TGLampsController {
    NSArray<NSDictionary *> *_lamps;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"My Lamps";
}

- (void)reload {
    _lamps = TGLamps();
    [super reload];
}

#pragma mark - List

- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return _lamps.count ? 2 : 1; }

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 2 : (NSInteger)_lamps.count;
}

- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"Add a Lamp" : @"My Lamps";
}

- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    if (section == 1) return @"Tap a lamp to hang it up. Lamp Color sets the color of its ring.";
    if (_lamps.count >= TGMaxLamps) return [NSString stringWithFormat:@"You have %lu lamps, which is the most Tuggle can hold. Delete one to add another.", (unsigned long)TGMaxLamps];
    return [NSString stringWithFormat:@"Use any picture. GIFs keep moving while they hang, and you can have %lu of those. A clear background looks best, and a plain one can be removed in the next step.", (unsigned long)TGMaxMoving];
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 0) {
        return [self buttonCell:path.row == 0 ? @"Choose from Photos" : @"Choose from Files"
                         symbol:path.row == 0 ? @"photo.on.rectangle" : @"folder" enabled:_lamps.count < TGMaxLamps];
    }
    NSDictionary *lamp = _lamps[path.row];
    BOOL used = [TGStoredString(@"design", @"bulb") isEqual:lamp[@"id"]];
    __weak TGLampsController *me = self;
    UIAction *remove = [self action:@"Delete" symbol:@"trash" handler:^{ [me askToDelete:lamp]; }];
    remove.attributes = UIMenuElementAttributesDestructive;
    UIMenu *menu = [UIMenu menuWithChildren:@[
        [self action:@"Rename" symbol:@"pencil" handler:^{ [me askToRename:lamp]; }],
        [self action:@"Export" symbol:@"square.and.arrow.up" handler:^{ [me share:TGExportLamp(lamp)]; }],
        remove,
    ]];
    return [self itemCell:lamp[@"name"] detail:used && lamp[@"strip"] ? @"In use, moving" : used ? @"In use" : lamp[@"strip"] ? @"Moving" : nil marked:used
                  picture:TGLampImage(lamp, TGStoredString(@"color", @"brass"), YES) menu:menu];
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (path.section == 1) {
        TGChoose(@"design", _lamps[path.row][@"id"]);
        [self reload];
    } else if (_lamps.count < TGMaxLamps) {
        if (path.row == 0) [self openPhotos];
        else [self openFiles];
    }
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)table trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 0) return nil;
    NSDictionary *lamp = _lamps[path.row];
    __weak TGLampsController *me = self;
    UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"Delete"
        handler:^(UIContextualAction *a, UIView *view, void (^finished)(BOOL)) {
            finished(NO);
            [me askToDelete:lamp];
        }];
    remove.backgroundColor = UIColor.systemRedColor;
    return [UISwipeActionsConfiguration configurationWithActions:@[remove]];
}

#pragma mark - Changing

- (void)askToRename:(NSDictionary *)lamp {
    [self askName:@"Rename Lamp" current:lamp[@"name"] then:^(NSString *name) {
        NSMutableArray *lamps = [NSMutableArray new];
        for (NSDictionary *l in TGLamps()) {
            NSMutableDictionary *copy = [l mutableCopy];
            if ([l[@"id"] isEqual:lamp[@"id"]]) copy[@"name"] = name;
            [lamps addObject:copy];
        }
        TGStoreLamps(lamps);
        [self reload];
    }];
}

- (void)askToDelete:(NSDictionary *)lamp {
    BOOL used = [TGStoredString(@"design", @"bulb") isEqual:lamp[@"id"]];
    NSUInteger presets = 0;
    for (NSDictionary *p in TGPresets()) presets += [p[@"setup"][@"design"] isEqual:lamp[@"id"]];
    NSString *message = used || presets ? @"Wherever it is used, now or in your presets, you get the Bulb instead. This can't be undone."
                                        : @"This can't be undone.";
    [self confirm:[NSString stringWithFormat:@"Delete “%@”?", lamp[@"name"]] message:message button:@"Delete" destructive:YES then:^{
        NSMutableArray *lamps = [NSMutableArray new];
        for (NSDictionary *l in TGLamps()) if (![l[@"id"] isEqual:lamp[@"id"]]) [lamps addObject:l];
        TGStoreLamps(lamps);
        if ([TGStoredString(@"design", @"bulb") isEqual:lamp[@"id"]]) TGChoose(@"design", @"bulb");
        [self reload];
    }];
}

#pragma mark - Adding

- (void)openPhotos {
    // Runs outside of Settings and only hands over what is picked, so it needs no permission.
    PHPickerConfiguration *config = [PHPickerConfiguration new];
    config.filter = PHPickerFilter.imagesFilter;
    config.preferredAssetRepresentationMode = PHPickerConfigurationAssetRepresentationModeCurrent; // a converted GIF would stand still
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    NSItemProvider *item = results.firstObject.itemProvider;
    [picker dismissViewControllerAnimated:YES completion:^{
        if (!item) return; // cancelled
        NSString *gif = UTTypeGIF.identifier;
        [item loadDataRepresentationForTypeIdentifier:[item hasItemConformingToTypeIdentifier:gif] ? gif : UTTypeImage.identifier completionHandler:^(NSData *data, NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self edit:data]; });
        }];
    }];
}

- (void)openFiles {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeImage] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSData *data = [NSData dataWithContentsOfURL:urls.firstObject options:NSDataReadingMappedIfSafe error:nil];
    // The picker is still closing, and only one screen can open at a time.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self edit:data]; });
}

- (void)edit:(NSData *)data {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        double seconds = 0;
        NSArray *frames = TGLoadFrames(data, &seconds);
        dispatch_async(dispatch_get_main_queue(), ^{ [self editFrames:frames seconds:seconds]; });
    });
}

- (void)editFrames:(NSArray<UIImage *> *)frames seconds:(double)seconds {
    if (!frames) {
        [self tell:@"Couldn't open that picture" message:@"Try another one, or save it as a PNG or JPEG first."];
        return;
    }
    if (frames.count > 1 && TGCountMoving(TGLamps()) >= TGMaxMoving) {
        [self tell:@"No room for another moving lamp" message:[NSString stringWithFormat:@"You have %lu, which is the most Tuggle can hold. Delete one to add another.", (unsigned long)TGMaxMoving]];
        return;
    }
    TGLampEditor *editor = [[TGLampEditor alloc] initWithFrames:frames seconds:seconds done:^(NSDictionary *lamp) {
        NSArray *lamps = TGLamps();
        if (lamps.count >= TGMaxLamps) return;
        TGStoreLamps([lamps arrayByAddingObject:lamp]);
        TGChoose(@"design", lamp[@"id"]);
        [self reload];
    }];
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:editor] animated:YES completion:nil];
}

@end
