#import "TGTableController.h"
#import "TGPickerCell.h"

NSString *TGShortName(NSString *name) {
    name = [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (name.length > 40) name = [name substringWithRange:[name rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, 40)]];
    return name.length && name.length <= 60 ? name : nil;
}

@implementation TGTableController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.tintColor = TGAccent();
    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.rowHeight = UITableViewAutomaticDimension;
    _table.dataSource = self;
    _table.delegate = self;
    [self.view addSubview:_table];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reload];
}

- (void)reload { [_table reloadData]; }

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return 0; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path { return [UITableViewCell new]; }

#pragma mark - Cells

- (UITableViewCell *)buttonCell:(NSString *)title symbol:(NSString *)symbol enabled:(BOOL)enabled {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
    content.text = title;
    content.image = [UIImage systemImageNamed:symbol];
    content.textProperties.color = enabled ? TGAccent() : UIColor.tertiaryLabelColor;
    content.imageProperties.tintColor = content.textProperties.color;
    cell.contentConfiguration = content;
    cell.accessibilityTraits = UIAccessibilityTraitButton | (enabled ? 0 : UIAccessibilityTraitNotEnabled);
    return cell;
}

- (UITableViewCell *)itemCell:(NSString *)name detail:(NSString *)detail marked:(BOOL)marked picture:(UIImage *)picture menu:(UIMenu *)menu {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = name;
    content.secondaryText = detail;
    content.secondaryTextProperties.color = marked ? TGAccent() : UIColor.secondaryLabelColor;
    content.image = picture;
    content.imageProperties.maximumSize = CGSizeMake(40, 60);
    cell.contentConfiguration = content;
    UIButton *more = [UIButton buttonWithType:UIButtonTypeSystem];
    more.frame = CGRectMake(0, 0, 44, 44);
    [more setImage:[UIImage systemImageNamed:@"ellipsis.circle"] forState:UIControlStateNormal];
    more.accessibilityLabel = [@"Options for " stringByAppendingString:name];
    more.menu = menu;
    more.showsMenuAsPrimaryAction = YES;
    cell.accessoryView = more;
    return cell;
}

- (UIAction *)action:(NSString *)title symbol:(NSString *)symbol handler:(void (^)(void))handler {
    return [UIAction actionWithTitle:title image:[UIImage systemImageNamed:symbol] identifier:nil handler:^(UIAction *a) { handler(); }];
}

#pragma mark - Asking and telling

- (void)tell:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)confirm:(NSString *)title message:(NSString *)message button:(NSString *)button destructive:(BOOL)destructive then:(void (^)(void))then {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    UIAlertActionStyle style = destructive ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault;
    [alert addAction:[UIAlertAction actionWithTitle:button style:style handler:^(UIAlertAction *a) { then(); }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)askName:(NSString *)title current:(NSString *)current then:(void (^)(NSString *))then {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = current;
        field.placeholder = @"Name";
        field.autocapitalizationType = UITextAutocapitalizationTypeWords;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        then(TGShortName(weakAlert.textFields.firstObject.text) ?: current);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)share:(NSURL *)file {
    if (!file) {
        [self tell:@"Couldn't make the file" message:@"Your phone may be out of space."];
        return;
    }
    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
    // On an iPad the sheet needs somewhere to point at.
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    sheet.popoverPresentationController.permittedArrowDirections = 0;
    [self presentViewController:sheet animated:YES completion:nil];
}

@end
