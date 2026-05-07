#import "OpenFilePlugin.h"

@interface OpenFilePlugin ()<UIDocumentInteractionControllerDelegate>
@end

static NSString *const CHANNEL_NAME = @"open_file";

@implementation OpenFilePlugin{
    FlutterResult _result;
    UIViewController *_viewController;
    UIDocumentInteractionController *_documentController;
}

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar {
    FlutterMethodChannel* channel = [FlutterMethodChannel
                                     methodChannelWithName:CHANNEL_NAME
                                     binaryMessenger:[registrar messenger]];
    UIViewController *viewController = [registrar viewController];
    OpenFilePlugin* instance = [[OpenFilePlugin alloc] initWithViewController:viewController];
    [registrar addMethodCallDelegate:instance channel:channel];
}

- (instancetype)initWithViewController:(UIViewController *)viewController {
    self = [super init];
    if (self) {
        _viewController = viewController;
    }
    return self;
}

- (void)handleMethodCall:(FlutterMethodCall*)call result:(FlutterResult)result {
    if ([@"open_file" isEqualToString:call.method]) {
        _result = result;
        NSString *msg = call.arguments[@"file_path"];
        if(msg==nil){
            result([self jsonResultWithMessage:@"the file path cannot be null" type:@-4]);
            return;
        }
        NSFileManager *fileManager=[NSFileManager defaultManager];
        BOOL fileExist=[fileManager fileExistsAtPath:msg];
        if(fileExist){
            dispatch_async(dispatch_get_main_queue(), ^{
                UIViewController *presentingViewController = [self currentViewController];
                if (presentingViewController == nil) {
                    result([self jsonResultWithMessage:@"unable to find a view controller for preview" type:@-4]);
                    return;
                }

                _viewController = presentingViewController;
                _documentController = [UIDocumentInteractionController interactionControllerWithURL:[NSURL fileURLWithPath:msg]];
                _documentController.delegate = self;

                NSString *uti = call.arguments[@"uti"];
                BOOL isBlank = [self isBlankString:uti];
                if(!isBlank){
                    _documentController.UTI = uti;
                }

                @try {
                    BOOL previewSucceeded = [_documentController presentPreviewAnimated:YES];
                    if(!previewSucceeded){
                        CGRect sourceRect = CGRectMake(CGRectGetMidX(presentingViewController.view.bounds),
                                                       CGRectGetMidY(presentingViewController.view.bounds),
                                                       1,
                                                       1);
                        BOOL menuSucceeded = [_documentController presentOptionsMenuFromRect:sourceRect
                                                                                      inView:presentingViewController.view
                                                                                    animated:YES];
                        if (!menuSucceeded) {
                            result([self jsonResultWithMessage:@"no application available to open this file" type:@-1]);
                        }
                    }
                }@catch (NSException *exception) {
                    result([self jsonResultWithMessage:@"File opened incorrectly。" type:@-4]);
                }
            });
        }else{
            result([self jsonResultWithMessage:@"the file does not exist" type:@-2]);
        }
    } else {
        result(FlutterMethodNotImplemented);
    }
}

- (void)documentInteractionControllerDidEndPreview:(UIDocumentInteractionController *)controller {
    _result([self jsonResultWithMessage:@"done" type:@0]);
}

- (void)documentInteractionControllerDidDismissOpenInMenu:(UIDocumentInteractionController *)controller {
      _result([self jsonResultWithMessage:@"done" type:@0]);
}

- (UIViewController *)documentInteractionControllerViewControllerForPreview:(UIDocumentInteractionController *)controller {
    return [self currentViewController] ?: _viewController;
}

- (UIView *)documentInteractionControllerViewForPreview:(UIDocumentInteractionController *)controller {
    UIViewController *viewController = [self currentViewController] ?: _viewController;
    return viewController.view;
}

- (CGRect)documentInteractionControllerRectForPreview:(UIDocumentInteractionController *)controller {
    UIViewController *viewController = [self currentViewController] ?: _viewController;
    return viewController.view.bounds;
}

- (NSString *)jsonResultWithMessage:(NSString *)message type:(NSNumber *)type {
    NSDictionary * dict = @{@"message":message, @"type":type};
    NSData * jsonData = [NSJSONSerialization dataWithJSONObject:dict options:NSJSONWritingPrettyPrinted error:nil];
    return [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
}

- (UIViewController *)currentViewController {
    UIViewController *viewController = [self topViewControllerFrom:_viewController];
    if (viewController != nil && viewController.view.window != nil) {
        return viewController;
    }

    UIWindow *window = [self activeWindow];
    if (window != nil) {
        viewController = [self topViewControllerFrom:window.rootViewController];
        if (viewController != nil) {
            return viewController;
        }
    }

    return viewController;
}

- (UIWindow *)activeWindow {
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (![scene isKindOfClass:[UIWindowScene class]]) {
                continue;
            }

            UIWindowScene *windowScene = (UIWindowScene *)scene;
            if (scene.activationState == UISceneActivationStateForegroundActive ||
                scene.activationState == UISceneActivationStateForegroundInactive) {
                for (UIWindow *window in windowScene.windows) {
                    if (window.isKeyWindow) {
                        return window;
                    }
                }

                for (UIWindow *window in windowScene.windows) {
                    if (!window.hidden) {
                        return window;
                    }
                }
            }
        }
    }

    for (UIWindow *window in [UIApplication sharedApplication].windows) {
        if (window.isKeyWindow) {
            return window;
        }
    }

    return [UIApplication sharedApplication].keyWindow;
}

- (UIViewController *)topViewControllerFrom:(UIViewController *)viewController {
    if (viewController == nil) {
        return nil;
    }

    if ([viewController isKindOfClass:[UINavigationController class]]) {
        UINavigationController *navigationController = (UINavigationController *)viewController;
        return [self topViewControllerFrom:navigationController.visibleViewController];
    }

    if ([viewController isKindOfClass:[UITabBarController class]]) {
        UITabBarController *tabBarController = (UITabBarController *)viewController;
        return [self topViewControllerFrom:tabBarController.selectedViewController];
    }

    if (viewController.presentedViewController != nil) {
        return [self topViewControllerFrom:viewController.presentedViewController];
    }

    return viewController;
}

- (BOOL) isBlankString:(NSString *)string {
    if (string == nil || string == NULL) {
        return YES;
    }
    if ([string isKindOfClass:[NSNull class]]) {
        return YES;
    }
    if ([[string stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] length]==0){
        return YES;
    }
    return NO;
}
@end
