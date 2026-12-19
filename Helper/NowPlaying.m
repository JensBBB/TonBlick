// Hilfsbibliothek für „Was läuft gerade“ (Titel, Cover) und die Knöpfe Zurück/Pause/Vor.
// MediaRemote antwortet seit macOS 15.4 nur noch Programmen von Apple. Darum lädt das von Apple signierte
// /usr/bin/perl diese Bibliothek (DynaLoader) und ruft sie auf; TonBlick liest die Ausgabe (eine JSON-Zeile je Sekunde).
//   tb_loop: schreibt jede Sekunde den Stand als JSON-Zeile auf stdout, bis der Elternprozess endet
//   tb_cmd:  schickt den Befehl aus der Umgebungsvariable TB_CMD (Zahl von MediaRemote) und endet
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <unistd.h>

typedef void (*GetInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*GetPlayingFn)(dispatch_queue_t, void (^)(Boolean));
typedef Boolean (*SendFn)(int, CFDictionaryRef);

static void *mr(void) {
    static void *h;
    if (!h) h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
    return h;
}

static NSString *lastArt;

static NSDictionary *snapshot(void) {
    GetInfoFn info = (GetInfoFn)dlsym(mr(), "MRMediaRemoteGetNowPlayingInfo");
    GetPlayingFn playing = (GetPlayingFn)dlsym(mr(), "MRMediaRemoteGetNowPlayingApplicationIsPlaying");
    if (!info) return @{@"error": @"MediaRemote fehlt"};
    __block NSDictionary *d = nil;
    __block BOOL isPlaying = NO;
    dispatch_semaphore_t s = dispatch_semaphore_create(0);
    info(dispatch_get_global_queue(0, 0), ^(CFDictionaryRef r) { d = [(__bridge NSDictionary *)r copy]; dispatch_semaphore_signal(s); });
    dispatch_semaphore_wait(s, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC));
    if (playing) {
        playing(dispatch_get_global_queue(0, 0), ^(Boolean p) { isPlaying = p; dispatch_semaphore_signal(s); });
        dispatch_semaphore_wait(s, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC));
    }
    NSMutableDictionary *o = [NSMutableDictionary dictionary];
    o[@"playing"] = @(isPlaying);
    if (!d) return o;
    NSDictionary *keys = @{@"title": @"kMRMediaRemoteNowPlayingInfoTitle", @"artist": @"kMRMediaRemoteNowPlayingInfoArtist",
                           @"album": @"kMRMediaRemoteNowPlayingInfoAlbum"};
    for (NSString *k in keys) { id v = d[keys[k]]; if ([v isKindOfClass:NSString.class]) o[k] = v; }
    for (NSString *k in @[@"Duration", @"ElapsedTime", @"PlaybackRate"]) {
        id v = d[[@"kMRMediaRemoteNowPlayingInfo" stringByAppendingString:k]];
        if ([v isKindOfClass:NSNumber.class]) o[k.lowercaseString] = v;
    }
    id ts = d[@"kMRMediaRemoteNowPlayingInfoTimestamp"];
    if ([ts isKindOfClass:NSDate.class]) o[@"timestamp"] = @([(NSDate *)ts timeIntervalSince1970]);
    // Cover nur mitschicken, wenn es sich geändert hat
    id art = d[@"kMRMediaRemoteNowPlayingInfoArtworkData"];
    NSString *artId = d[@"kMRMediaRemoteNowPlayingInfoArtworkIdentifier"] ?: [NSString stringWithFormat:@"%lu", (unsigned long)[art length]];
    if ([art isKindOfClass:NSData.class]) {
        o[@"artId"] = artId;
        if (![artId isEqual:lastArt]) { o[@"art"] = [(NSData *)art base64EncodedStringWithOptions:0]; lastArt = artId; }
    }
    return o;
}

void tb_loop(void *a, void *b) {
    pid_t parent = getppid();
    while (getppid() == parent) {
        @autoreleasepool {
            NSData *j = [NSJSONSerialization dataWithJSONObject:snapshot() options:0 error:nil];
            if (j) { fwrite(j.bytes, 1, j.length, stdout); fputc('\n', stdout); fflush(stdout); }
        }
        sleep(1);
    }
}

void tb_cmd(void *a, void *b) {
    SendFn send = (SendFn)dlsym(mr(), "MRMediaRemoteSendCommand");
    const char *c = getenv("TB_CMD");
    if (send && c) send(atoi(c), NULL);
    // Der Befehl geht asynchron raus: ohne kurzes Warten endet der Prozess vorher und nichts passiert
    CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.5, false);
}
