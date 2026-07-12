#import <Cocoa/Cocoa.h>
#import "HaloCard.h"

static NSNumber *HaloNumber(id value) {
    if ([value isKindOfClass:NSNumber.class]) return value;
    if ([value isKindOfClass:NSString.class]) return @([(NSString *)value doubleValue]);
    return nil;
}

@interface QuotaSnapshot : NSObject
@property NSInteger primaryRemaining;
@property NSInteger secondaryRemaining;
@property(strong) NSDate *primaryReset;
@property(strong) NSDate *secondaryReset;
@property(strong) NSDate *eventDate;
@end

@implementation QuotaSnapshot
@end

@interface QuotaReader : NSObject
- (QuotaSnapshot *)latestSnapshotWithError:(NSError **)error;
@end

@implementation QuotaReader

- (NSArray<NSURL *> *)sessionFiles {
    NSFileManager *fileManager = NSFileManager.defaultManager;
    NSURL *home = fileManager.homeDirectoryForCurrentUser;
    NSArray<NSURL *> *roots = @[
        [home URLByAppendingPathComponent:@".codex/sessions" isDirectory:YES],
        [home URLByAppendingPathComponent:@".codex/archived_sessions" isDirectory:YES]
    ];
    NSMutableArray<NSURL *> *files = NSMutableArray.array;

    for (NSURL *root in roots) {
        NSDirectoryEnumerator *enumerator = [fileManager enumeratorAtURL:root
                                             includingPropertiesForKeys:@[NSURLContentModificationDateKey, NSURLIsRegularFileKey]
                                                                options:NSDirectoryEnumerationSkipsHiddenFiles | NSDirectoryEnumerationSkipsPackageDescendants
                                                           errorHandler:nil];
        for (NSURL *url in enumerator) {
            if ([url.pathExtension isEqualToString:@"jsonl"]) [files addObject:url];
        }
    }

    [files sortUsingComparator:^NSComparisonResult(NSURL *left, NSURL *right) {
        NSDate *leftDate = nil;
        NSDate *rightDate = nil;
        [left getResourceValue:&leftDate forKey:NSURLContentModificationDateKey error:nil];
        [right getResourceValue:&rightDate forKey:NSURLContentModificationDateKey error:nil];
        return [(rightDate ?: NSDate.distantPast) compare:(leftDate ?: NSDate.distantPast)];
    }];
    if (files.count > 120) return [files subarrayWithRange:NSMakeRange(0, 120)];
    return files;
}

- (QuotaSnapshot *)snapshotFromObject:(NSDictionary *)object {
    NSDictionary *payload = [object[@"payload"] isKindOfClass:NSDictionary.class] ? object[@"payload"] : nil;
    NSDictionary *limits = [payload[@"rate_limits"] isKindOfClass:NSDictionary.class] ? payload[@"rate_limits"] : nil;
    NSString *limitID = [limits[@"limit_id"] isKindOfClass:NSString.class] ? limits[@"limit_id"] : nil;
    if (limitID && ![limitID isEqualToString:@"codex"]) return nil;

    NSDictionary *primary = [limits[@"primary"] isKindOfClass:NSDictionary.class] ? limits[@"primary"] : nil;
    NSDictionary *secondary = [limits[@"secondary"] isKindOfClass:NSDictionary.class] ? limits[@"secondary"] : nil;
    NSNumber *primaryUsed = HaloNumber(primary[@"used_percent"]);
    NSNumber *secondaryUsed = HaloNumber(secondary[@"used_percent"]);
    NSNumber *primaryReset = HaloNumber(primary[@"resets_at"]);
    NSNumber *secondaryReset = HaloNumber(secondary[@"resets_at"]);
    NSString *timestamp = [object[@"timestamp"] isKindOfClass:NSString.class] ? object[@"timestamp"] : nil;
    if (!primaryUsed || !secondaryUsed || !primaryReset || !secondaryReset || !timestamp) return nil;

    NSISO8601DateFormatter *formatter = [[NSISO8601DateFormatter alloc] init];
    formatter.formatOptions = NSISO8601DateFormatWithInternetDateTime | NSISO8601DateFormatWithFractionalSeconds;
    NSDate *eventDate = [formatter dateFromString:timestamp];
    if (!eventDate) {
        formatter.formatOptions = NSISO8601DateFormatWithInternetDateTime;
        eventDate = [formatter dateFromString:timestamp];
    }
    if (!eventDate) return nil;

    QuotaSnapshot *snapshot = [[QuotaSnapshot alloc] init];
    snapshot.primaryRemaining = MAX(0, MIN(100, lround(100.0 - primaryUsed.doubleValue)));
    snapshot.secondaryRemaining = MAX(0, MIN(100, lround(100.0 - secondaryUsed.doubleValue)));
    snapshot.primaryReset = [NSDate dateWithTimeIntervalSince1970:primaryReset.doubleValue];
    snapshot.secondaryReset = [NSDate dateWithTimeIntervalSince1970:secondaryReset.doubleValue];
    snapshot.eventDate = eventDate;
    return snapshot;
}

- (QuotaSnapshot *)latestSnapshotInFile:(NSURL *)url {
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:url error:nil];
    if (!handle) return nil;
    unsigned long long size = [handle seekToEndOfFile];
    unsigned long long start = size > 1500000 ? size - 1500000 : 0;
    [handle seekToFileOffset:start];
    NSData *data = [handle readDataToEndOfFile];
    [handle closeFile];
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!text) return nil;

    for (NSString *line in [text componentsSeparatedByString:@"\n"].reverseObjectEnumerator) {
        if ([line rangeOfString:@"\"rate_limits\""].location == NSNotFound) continue;
        NSData *lineData = [line dataUsingEncoding:NSUTF8StringEncoding];
        NSDictionary *object = [NSJSONSerialization JSONObjectWithData:lineData options:0 error:nil];
        if (![object isKindOfClass:NSDictionary.class]) continue;
        QuotaSnapshot *snapshot = [self snapshotFromObject:object];
        if (snapshot) return snapshot;
    }
    return nil;
}

- (QuotaSnapshot *)latestSnapshotWithError:(NSError **)error {
    NSArray<NSURL *> *files = [self sessionFiles];
    if (files.count == 0) {
        if (error) *error = [NSError errorWithDomain:@"QuotaHalo" code:1 userInfo:@{NSLocalizedDescriptionKey: @"没有找到 Codex 会话日志"}];
        return nil;
    }

    QuotaSnapshot *newest = nil;
    for (NSURL *file in files) {
        QuotaSnapshot *snapshot = [self latestSnapshotInFile:file];
        if (snapshot && (!newest || [snapshot.eventDate compare:newest.eventDate] == NSOrderedDescending)) newest = snapshot;
    }
    if (!newest && error) {
        *error = [NSError errorWithDomain:@"QuotaHalo" code:2 userInfo:@{NSLocalizedDescriptionKey: @"打开一次 Codex 对话后再刷新"}];
    }
    return newest;
}
@end

@interface AppDelegate : NSObject <NSApplicationDelegate, HaloCardControllerDelegate>
@property(strong) HaloCardController *card;
@property(strong) QuotaReader *reader;
@property(strong) NSTimer *refreshTimer;
@property(strong) NSDateFormatter *timeFormatter;
@property(strong) NSDateFormatter *dateFormatter;
@end

@implementation AppDelegate

- (NSDateFormatter *)formatterWithPattern:(NSString *)pattern {
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"zh_CN"];
    formatter.dateFormat = pattern;
    return formatter;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    self.reader = [[QuotaReader alloc] init];
    self.timeFormatter = [self formatterWithPattern:@"HH:mm"];
    self.dateFormatter = [self formatterWithPattern:@"M月d日"];
    self.card = [[HaloCardController alloc] init];
    self.card.delegate = self;

    NSNotificationCenter *workspaceCenter = NSWorkspace.sharedWorkspace.notificationCenter;
    [workspaceCenter addObserver:self selector:@selector(refreshAfterWake:) name:NSWorkspaceDidWakeNotification object:nil];
    [workspaceCenter addObserver:self selector:@selector(refreshAfterWake:) name:NSWorkspaceScreensDidWakeNotification object:nil];
    [workspaceCenter addObserver:self selector:@selector(refreshAfterWake:) name:NSWorkspaceSessionDidBecomeActiveNotification object:nil];

    [self refresh];
    self.refreshTimer = [NSTimer scheduledTimerWithTimeInterval:30.0 target:self selector:@selector(refreshTimerFired:) userInfo:nil repeats:YES];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    [self.refreshTimer invalidate];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
}

- (void)refreshTimerFired:(NSTimer *)timer { [self refresh]; }
- (void)refreshAfterWake:(NSNotification *)notification { [self refresh]; }

- (void)refresh {
    NSError *error = nil;
    QuotaSnapshot *snapshot = [self.reader latestSnapshotWithError:&error];
    if (!snapshot) {
        [self.card showUnavailable];
        return;
    }

    [self.card updatePrimaryRemaining:snapshot.primaryRemaining
                   secondaryRemaining:snapshot.secondaryRemaining
                      primaryDeadline:[self.timeFormatter stringFromDate:snapshot.primaryReset]
                    secondaryDeadline:[self.dateFormatter stringFromDate:snapshot.secondaryReset]];
}

- (void)haloCardRequestedRefresh { [self refresh]; }
- (void)haloCardRequestedQuit { [NSApp terminate:nil]; }
@end

static int PrintSnapshot(void) {
    NSError *error = nil;
    QuotaSnapshot *snapshot = [[[QuotaReader alloc] init] latestSnapshotWithError:&error];
    if (!snapshot) {
        fprintf(stderr, "%s\n", (error.localizedDescription ?: @"读取失败").UTF8String);
        return 1;
    }

    NSISO8601DateFormatter *formatter = [[NSISO8601DateFormatter alloc] init];
    NSDictionary *output = @{
        @"primary_remaining": @(snapshot.primaryRemaining),
        @"secondary_remaining": @(snapshot.secondaryRemaining),
        @"primary_reset": [formatter stringFromDate:snapshot.primaryReset],
        @"secondary_reset": [formatter stringFromDate:snapshot.secondaryReset]
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:output options:NSJSONWritingPrettyPrinted error:nil];
    fwrite(data.bytes, 1, data.length, stdout);
    fputc('\n', stdout);
    return 0;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc > 1 && strcmp(argv[1], "--print") == 0) return PrintSnapshot();
        NSApplication *application = NSApplication.sharedApplication;
        AppDelegate *delegate = [[AppDelegate alloc] init];
        application.delegate = delegate;
        [application run];
    }
    return 0;
}
