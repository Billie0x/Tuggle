#import <Foundation/Foundation.h>

// Plays the pull chain's click (stage 1) or clack (stage 2).
// Normally it follows the ringer: its volume, and quiet in Silent Mode. With `evenIfSilent` it
// plays like media instead, mixed with whatever is already playing.
void TGPlayClick(int stage, BOOL evenIfSilent);
