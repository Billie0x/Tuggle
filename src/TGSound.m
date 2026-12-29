#import "TGSound.h"
#import "TGPendant.h"
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>

static NSData *soundData(int stage) {
    return TGEmbedded(stage == 2 ? @"sound_2" : @"sound_1");
}

// System sounds can only be loaded from a file, so the embedded one is written out once.
static SystemSoundID systemSound(int stage) {
    static SystemSoundID ids[3];
    if (ids[stage]) return ids[stage];
    NSString *name = [NSString stringWithFormat:@"tuggle-%@-%d.wav", NSProcessInfo.processInfo.processName, stage];
    NSURL *url = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
    if (![soundData(stage) writeToURL:url atomically:YES]) return 0;
    AudioServicesCreateSystemSoundID((__bridge CFURLRef)url, &ids[stage]);
    return ids[stage];
}

static void playAsMedia(int stage) {
    static AVAudioPlayer *players[3];
    static AVAudioSessionCategory oldCategory;
    static AVAudioSessionMode oldMode;
    static AVAudioSessionCategoryOptions oldOptions;
    static NSUInteger latest;

    // Borrow the audio session for a moment, then put it back as it was.
    AVAudioSession *session = AVAudioSession.sharedInstance;
    if (!oldCategory) {
        oldCategory = session.category;
        oldMode = session.mode;
        oldOptions = session.categoryOptions;
        [session setCategory:AVAudioSessionCategoryPlayback withOptions:AVAudioSessionCategoryOptionMixWithOthers error:nil];
    }
    if (!players[stage]) players[stage] = [[AVAudioPlayer alloc] initWithData:soundData(stage) error:nil];
    players[stage].currentTime = 0;
    [players[stage] play];

    NSUInteger mine = ++latest;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (mine != latest) return;
        [session setCategory:oldCategory mode:oldMode options:oldOptions error:nil];
        oldCategory = nil;
    });
}

void TGPlayClick(int stage, BOOL evenIfSilent) {
    if (stage < 1 || stage > 2 || !soundData(stage)) return;
    if (evenIfSilent) {
        playAsMedia(stage);
    } else {
        SystemSoundID sound = systemSound(stage);
        if (sound) AudioServicesPlaySystemSound(sound);
    }
}
