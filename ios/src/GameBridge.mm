#import "GameBridge.h"
#import <UIKit/UIKit.h>
#import <GameController/GameController.h>
#import <AVFAudio/AVFAudio.h>
#import <Metal/Metal.h>
#include "IOSHost.h"
#include "InputState.h"
#include "cafe/generated.h"
#include <atomic>
#include <cstdio>
#include <string>
#include <thread>

namespace {
std::atomic<bool> started{false};
NSString* log_file;
NSURL* game_source;
id connected_observer, disconnected_observer;
uint32_t button(GCControllerButtonInput* input, uint32_t mask) { return input.pressed ? mask : 0; }
void poll_controller(GCExtendedGamepad* p) {
    nfs::ios::Pad state;
    // Wii U face positions: A right, B bottom, X top, Y left.
    state.buttons = button(p.buttonB, 0x8000) | button(p.buttonA, 0x4000)
        | button(p.buttonY, 0x2000) | button(p.buttonX, 0x1000)
        | button(p.dpad.left, 0x0800) | button(p.dpad.right, 0x0400)
        | button(p.dpad.up, 0x0200) | button(p.dpad.down, 0x0100)
        | button(p.leftShoulder, 0x0020) | button(p.rightShoulder, 0x0010)
        | button(p.buttonMenu, 0x0008) | button(p.buttonOptions, 0x0004)
        | button(p.leftThumbstickButton, 0x00040000) | button(p.rightThumbstickButton, 0x00020000);
    state.lx = p.leftThumbstick.xAxis.value; state.ly = p.leftThumbstick.yAxis.value;
    state.rx = p.rightThumbstick.xAxis.value; state.ry = p.rightThumbstick.yAxis.value;
    state.brake = p.leftTrigger.value; state.throttle = p.rightTrigger.value;
    nfs::ios::input().set_controller(state);
}
void bind_controller() {
    nfs::ios::input().set_controller({});
    GCController* selected = nil;
    for (GCController* controller in GCController.controllers) {
        controller.extendedGamepad.valueChangedHandler = nil;
        if (!selected && controller.extendedGamepad) selected = controller;
    }
    if (!selected) return;
    selected.playerIndex = GCControllerPlayerIndex1;
    selected.handlerQueue = dispatch_get_main_queue();
    selected.extendedGamepad.valueChangedHandler = ^(GCExtendedGamepad* pad, GCControllerElement*) { poll_controller(pad); };
    poll_controller(selected.extendedGamepad);
}
BOOL failure(NSError** error, NSInteger code, NSString* text) {
    if (error) *error = [NSError errorWithDomain:@"NFSMW12iOS" code:code userInfo:@{NSLocalizedDescriptionKey:text}];
    return NO;
}
}
@implementation NFSGameBridge
+ (BOOL)startGameAtURL:(NSURL*)url documentsURL:(NSURL*)documents layer:(CAMetalLayer*)layer error:(NSError**)error {
    NSAssert(NSThread.isMainThread, @"The UIKit surface must be attached on the main thread");
    if (started.load()) return failure(error, 1, @"A session is already running. Close and reopen the app to start another.");
    BOOL directory = NO;
    game_source = url;
    // Hold the security scope for the complete runtime session; the game reads assets continuously.
    const BOOL scoped = [game_source startAccessingSecurityScopedResource];
    if (![NSFileManager.defaultManager fileExistsAtPath:url.path isDirectory:&directory]) {
        if (scoped) [game_source stopAccessingSecurityScopedResource];
        return failure(error, 2, @"The selected game source is not readable. Select it again in Files.");
    }
    if (directory && ![NSFileManager.defaultManager fileExistsAtPath:[url URLByAppendingPathComponent:@"code/Hawaii.rpx"].path]) {
        if (scoped) [game_source stopAccessingSecurityScopedResource];
        return failure(error, 3, @"Select the game folder containing code/Hawaii.rpx and content, or your .wua.");
    }
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device || ![device supportsFamily:MTLGPUFamilyApple7]) {
        if (scoped) [game_source stopAccessingSecurityScopedResource];
        return failure(error, 4, @"This experimental runtime currently requires an Apple7 or newer GPU (A14/M1 or newer).");
    }
    [NSFileManager.defaultManager createDirectoryAtURL:documents withIntermediateDirectories:YES attributes:nil error:nil];
    NSURL* logs = [documents URLByAppendingPathComponent:@"Logs" isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:logs withIntermediateDirectories:YES attributes:nil error:nil];
    log_file = [logs URLByAppendingPathComponent:@"boot.log"].path;
    if (!freopen(log_file.fileSystemRepresentation, "w", stderr)) {
        if (scoped) [game_source stopAccessingSecurityScopedResource];
        return failure(error, 5, @"Could not open the startup log.");
    }
    setvbuf(stderr, nullptr, _IONBF, 0);
    std::fprintf(stderr, "NFSMW12iOS: real runtime boot; compiled RPX SHA256=%s\n", cafe_program_info.rpx_sha256);
    std::fprintf(stderr, "NFSMW12iOS: BC textures: %s\n", device.supportsBCTextureCompression ? "hardware" : "software decode (A15/iPhone 13 path)");
    nfs::ios::attach_layer((__bridge void*)layer, layer.drawableSize.width, layer.drawableSize.height,
        UIScreen.mainScreen.maximumFramesPerSecond);
    [AVAudioSession.sharedInstance setCategory:AVAudioSessionCategoryPlayback error:nil];
    [AVAudioSession.sharedInstance setActive:YES error:nil];
    connected_observer = [NSNotificationCenter.defaultCenter addObserverForName:GCControllerDidConnectNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification*) { bind_controller(); }];
    disconnected_observer = [NSNotificationCenter.defaultCenter addObserverForName:GCControllerDidDisconnectNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification*) { bind_controller(); }];
    bind_controller();
    nfs::ios::set_active(true);
    started = true;
    const std::string source(url.path.UTF8String), data(documents.path.UTF8String);
    std::thread([source, data] {
        @autoreleasepool {
            const int result = nfs::ios::run_game(source.c_str(), data.c_str());
            std::fprintf(stderr, "NFSMW12iOS: guest entry returned %d. Restart the app before another session.\n", result);
        }
    }).detach();
    return YES; // Boot was scheduled; this is deliberately not a claim that a game frame was shown.
}
+ (void)resizeWidth:(uint32_t)width height:(uint32_t)height { nfs::ios::resize(width, height); }
+ (void)setActive:(BOOL)active { nfs::ios::set_active(active); }
+ (void)setTouchButtons:(uint32_t)b leftX:(float)lx leftY:(float)ly rightX:(float)rx rightY:(float)ry brake:(float)brake throttle:(float)gas {
    nfs::ios::input().set_touch({b, lx, ly, rx, ry, brake, gas});
}
+ (NSString*)logPath { return log_file ?: @""; }
@end
