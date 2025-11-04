#import <Foundation/Foundation.h>
#import <React/RCTBridgeDelegate.h>
#import <UIKit/UIKit.h>
#import <UMCore/UMAppDelegateWrapper.h>

// ❌ REMOVE THIS LINE:
// #import <EXUpdates/EXUpdatesAppController.h>

// ✅ CHANGE THIS:
@interface AppDelegate : UMAppDelegateWrapper <RCTBridgeDelegate>
// ❌ OLD: @interface AppDelegate : UMAppDelegateWrapper <RCTBridgeDelegate, EXUpdatesAppControllerDelegate>

@end