#import <Preferences/PSViewController.h>
#import <UIKit/UIKit.h>

// What the My Lamps and Presets pages have in common: a list of things to use, share, rename and delete.
@interface TGTableController : PSViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong, readonly) UITableView *table;
- (void)reload;
- (UITableViewCell *)buttonCell:(NSString *)title symbol:(NSString *)symbol enabled:(BOOL)enabled;
- (UITableViewCell *)itemCell:(NSString *)name detail:(NSString *)detail marked:(BOOL)marked picture:(UIImage *)picture menu:(UIMenu *)menu;
- (UIAction *)action:(NSString *)title symbol:(NSString *)symbol handler:(void (^)(void))handler;
- (void)tell:(NSString *)title message:(NSString *)message;
- (void)confirm:(NSString *)title message:(NSString *)message button:(NSString *)button destructive:(BOOL)destructive then:(void (^)(void))then;
- (void)askName:(NSString *)title current:(NSString *)current then:(void (^)(NSString *name))then;
- (void)share:(NSURL *)file;
@end

// Trimmed, and short enough for a row. nil if nothing is left.
NSString *TGShortName(NSString *name);
