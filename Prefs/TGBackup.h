#import <Foundation/Foundation.h>

// Presets, and the files that carry them and custom lamps to other phones.
//
// A setup is a dictionary of settings. A preset is {name, setup}. A .tuggle file is a property
// list: format "tuggle", version, and any of setup, presets and lamps. Everything read from a
// file is checked, and lamp pictures are drawn again from scratch, before any of it is stored.

extern const NSUInteger TGMaxPresets;
extern NSNotificationName const TGSetupChanged; // posted when a whole setup was put to use

NSDictionary *TGCurrentSetup(void);
void TGUseSetup(NSDictionary *setup);

NSArray<NSDictionary *> *TGPresets(void);
void TGStorePresets(NSArray<NSDictionary *> *presets);

// Each writes a file to share and returns where it is, or nil if that failed.
NSURL *TGExportEverything(void);
NSURL *TGExportPreset(NSDictionary *preset); // with the custom lamp it uses, if any
NSURL *TGExportLamp(NSDictionary *lamp);

// {setup (may be missing), presets, lamps}, or nil and a message to show.
NSDictionary *TGReadFile(NSURL *file, NSString **problem);
// Adds a file's lamps and presets to the ones already here. Returns a message if they don't fit,
// and then nothing has changed. Never replaces or removes anything.
NSString *TGAddFile(NSDictionary *contents);
