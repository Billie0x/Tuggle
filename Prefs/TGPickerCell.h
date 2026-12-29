#import <Preferences/PSTableCell.h>

// Posted when the design or color changes, so every preview can redraw.
extern NSNotificationName const TGStyleChanged;

UIColor *TGAccent(void);
NSString *TGStoredString(NSString *key, NSString *fallback);

// All the lamp designs, to tap.
@interface TGDesignCell : PSTableCell
@end

// A row of color dots to tap.
@interface TGColorCell : PSTableCell
@end
