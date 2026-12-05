#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#include <stdio.h>
#include <stdlib.h>

@interface BlackWindow : NSWindow
@end

@implementation BlackWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return YES; }

- (void)sendEvent:(NSEvent *)event {
    switch (event.type) {
        case NSEventTypeKeyDown:
        case NSEventTypeLeftMouseDown:
        case NSEventTypeRightMouseDown:
        case NSEventTypeOtherMouseDown:
            [NSApp terminate:nil];
            return;
        default:
            [super sendEvent:event];
    }
}
@end

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end

@implementation AppDelegate {
    NSMutableArray<BlackWindow *> *_windows;
    IOPMAssertionID _systemAssertion;
    IOPMAssertionID _displayAssertion;
    BOOL _cursorHidden;
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    NSArray<NSScreen *> *screens = NSScreen.screens;
    if (screens.count == 0) {
        fputs("blackout: no displays in this graphical session\n", stderr);
        exit(EXIT_FAILURE);
    }

    IOReturn result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep,
        kIOPMAssertionLevelOn, CFSTR("Keep the system awake during blackout"), &_systemAssertion);
    if (result != kIOReturnSuccess) {
        fprintf(stderr, "blackout: system idle sleep assertion failed (0x%x)\n", (unsigned)result);
        exit(EXIT_FAILURE);
    }
    result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep,
        kIOPMAssertionLevelOn, CFSTR("Keep black windows visible"), &_displayAssertion);
    if (result != kIOReturnSuccess) {
        fprintf(stderr, "blackout: display idle sleep assertion failed (0x%x)\n", (unsigned)result);
        IOPMAssertionRelease(_systemAssertion);
        exit(EXIT_FAILURE);
    }

    _windows = [NSMutableArray array];
    for (NSScreen *screen in screens) {
        BlackWindow *window = [[BlackWindow alloc] initWithContentRect:screen.frame
            styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        [window setFrame:screen.frame display:NO];
        window.backgroundColor = NSColor.blackColor;
        window.opaque = YES;
        window.hasShadow = NO;
        window.level = CGShieldingWindowLevel();
        window.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
                                    NSWindowCollectionBehaviorFullScreenAuxiliary |
                                    NSWindowCollectionBehaviorStationary |
                                    NSWindowCollectionBehaviorIgnoresCycle;
        [window orderFrontRegardless];
        [_windows addObject:window];
    }
    [NSCursor hide];
    _cursorHidden = YES;
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000
    if (@available(macOS 14.0, *)) {
        [NSApp activate];
    } else
#endif
    {
        [NSApp activateIgnoringOtherApps:YES];
    }
    [_windows.firstObject makeKeyWindow];
}

- (void)applicationWillTerminate:(NSNotification *)note {
    if (_cursorHidden) [NSCursor unhide];
    if (_displayAssertion != kIOPMNullAssertionID) IOPMAssertionRelease(_displayAssertion);
    if (_systemAssertion != kIOPMNullAssertionID) IOPMAssertionRelease(_systemAssertion);
}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        // NSApplication holds its delegate weakly.
        __attribute__((objc_precise_lifetime)) AppDelegate *delegate = [AppDelegate new];
        app.delegate = delegate;
        [app run];
    }
    return EXIT_SUCCESS;
}
