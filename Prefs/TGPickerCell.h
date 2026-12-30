#import <Preferences/PSTableCell.h>

// Posted when the design or color changes, so every preview can redraw.
extern NSNotificationName const TGStyleChanged;

UIColor *TGAccent(void);
NSString *TGStoredString(NSString *key, NSString *fallback);
void TGChoose(NSString *key, NSString *value); // saves it and shows it everywhere
void TGSettingsChanged(void);                  // tells the Lock Screen and every preview

// All the built-in lamps in one row to swipe through, with buttons that jump to each group.
@interface TGDesignCell : PSTableCell
@end

// The cord styles in a row to swipe through.
@interface TGCordStyleCell : PSTableCell
@end

// A row of colors for the lamp. The last one opens a picker with every color.
@interface TGColorCell : PSTableCell <UIColorPickerViewControllerDelegate>
@end

// The same for the cord, starting with an automatic color.
@interface TGCordColorCell : TGColorCell
@end
