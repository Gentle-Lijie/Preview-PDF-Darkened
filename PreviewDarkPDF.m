#import <Cocoa/Cocoa.h>
#import <Quartz/Quartz.h>
#import <CoreImage/CoreImage.h>
#import <objc/runtime.h>

static NSString *const kDarkPDFDefaultsKey = @"PreviewDarkPDFEnabled";
static NSString *const kFollowSystemKey    = @"PreviewDarkPDFFollowSystem";
static NSHashTable<PDFView *> *gTrackedPDFViews = nil;
static const void *kInvertOverlayKey = &kInvertOverlayKey;
static const void *kTintOverlayKey   = &kTintOverlayKey;
static const void *kOrigBgKey        = &kOrigBgKey;

@interface DarkPDFOverlayView : NSView
@property (nonatomic, strong) NSColor *fillColor;
@end

@implementation DarkPDFOverlayView
- (NSView *)hitTest:(NSPoint)point {
    return nil; // 所有鼠标点击、划词、批注、滚动事件完全穿透
}
- (BOOL)wantsUpdateLayer {
    return YES;
}
- (void)updateLayer {
    if (self.fillColor) {
        self.layer.backgroundColor = self.fillColor.CGColor;
    }
}
@end

static BOOL isFollowSystemEnabled(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:kFollowSystemKey] == nil) {
        return YES; // 默认跟随系统深浅色
    }
    return [defaults boolForKey:kFollowSystemKey];
}

static BOOL isSystemDarkMode(void) {
    NSAppearanceName match = [NSApp.effectiveAppearance bestMatchFromAppearancesWithNames:@[
        NSAppearanceNameAqua,
        NSAppearanceNameDarkAqua
    ]];
    return [match isEqualToString:NSAppearanceNameDarkAqua];
}

static BOOL isDarkPDFEnabled(void) {
    if (isFollowSystemEnabled()) {
        return isSystemDarkMode();
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:kDarkPDFDefaultsKey];
}

static void pinViewToSuperview(NSView *child, NSView *parent) {
    child.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [child.leadingAnchor constraintEqualToAnchor:parent.leadingAnchor],
        [child.trailingAnchor constraintEqualToAnchor:parent.trailingAnchor],
        [child.topAnchor constraintEqualToAnchor:parent.topAnchor],
        [child.bottomAnchor constraintEqualToAnchor:parent.bottomAnchor],
    ]];
}

static void applyFilterToPDFView(PDFView *pdfView) {
    if (!pdfView) return;

    NSColor *origBg = objc_getAssociatedObject(pdfView, kOrigBgKey);
    if (!origBg && pdfView.backgroundColor) {
        origBg = pdfView.backgroundColor;
        objc_setAssociatedObject(pdfView, kOrigBgKey, origBg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    DarkPDFOverlayView *invertOverlay = objc_getAssociatedObject(pdfView, kInvertOverlayKey);
    DarkPDFOverlayView *tintOverlay   = objc_getAssociatedObject(pdfView, kTintOverlayKey);

    if (!invertOverlay) {
        // 第 1 层：纯白差值反色（#FFFFFF -> #000000，#000000 -> #FFFFFF）
        invertOverlay = [[DarkPDFOverlayView alloc] initWithFrame:pdfView.bounds];
        invertOverlay.wantsLayer = YES;
        invertOverlay.layerUsesCoreImageFilters = YES;
        invertOverlay.fillColor = [NSColor colorWithSRGBRed:1.0 green:1.0 blue:1.0 alpha:1.0];
        invertOverlay.layer.backgroundColor = invertOverlay.fillColor.CGColor;
        invertOverlay.layer.zPosition = 100;
        invertOverlay.compositingFilter = [CIFilter filterWithName:@"CIDifferenceBlendMode"];
        [pdfView addSubview:invertOverlay positioned:NSWindowAbove relativeTo:nil];
        pinViewToSuperview(invertOverlay, pdfView);
        objc_setAssociatedObject(pdfView, kInvertOverlayKey, invertOverlay, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        // 第 2 层：#181917 滤色（#000000 -> #181917，#FFFFFF 保持纯白）
        tintOverlay = [[DarkPDFOverlayView alloc] initWithFrame:pdfView.bounds];
        tintOverlay.wantsLayer = YES;
        tintOverlay.layerUsesCoreImageFilters = YES;
        tintOverlay.fillColor = [NSColor colorWithSRGBRed:(0x18 / 255.0)
                                                    green:(0x19 / 255.0)
                                                     blue:(0x17 / 255.0)
                                                    alpha:1.0];
        tintOverlay.layer.backgroundColor = tintOverlay.fillColor.CGColor;
        tintOverlay.layer.zPosition = 101;
        tintOverlay.compositingFilter = [CIFilter filterWithName:@"CIScreenBlendMode"];
        [pdfView addSubview:tintOverlay positioned:NSWindowAbove relativeTo:invertOverlay];
        pinViewToSuperview(tintOverlay, pdfView);
        objc_setAssociatedObject(pdfView, kTintOverlayKey, tintOverlay, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    if (isDarkPDFEnabled()) {
        pdfView.backgroundColor = [NSColor colorWithSRGBRed:1.0 green:1.0 blue:1.0 alpha:1.0];
        invertOverlay.hidden = NO;
        tintOverlay.hidden   = NO;
        [invertOverlay setNeedsDisplay:YES];
        [tintOverlay setNeedsDisplay:YES];
    } else {
        if (origBg) pdfView.backgroundColor = origBg;
        invertOverlay.hidden = YES;
        tintOverlay.hidden   = YES;
    }
}

@interface DarkPDFMenuController : NSObject
@property (nonatomic, weak) NSMenuItem *toggleItem;
@property (nonatomic, weak) NSMenuItem *followItem;
@end

@implementation DarkPDFMenuController
+ (instancetype)shared {
    static DarkPDFMenuController *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (void)startObservingAppearance {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        [NSApp addObserver:self
                forKeyPath:@"effectiveAppearance"
                   options:NSKeyValueObservingOptionNew
                   context:NULL];
    });
}

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey, id> *)change
                       context:(void *)context {
    if ([keyPath isEqualToString:@"effectiveAppearance"]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (isFollowSystemEnabled()) {
                [self refreshAllViews];
            }
        });
    }
}

- (void)refreshAllViews {
    self.toggleItem.state = isDarkPDFEnabled() ? NSControlStateValueOn : NSControlStateValueOff;
    self.followItem.state = isFollowSystemEnabled() ? NSControlStateValueOn : NSControlStateValueOff;
    for (PDFView *view in gTrackedPDFViews) {
        applyFilterToPDFView(view);
    }
}

- (void)toggleDarkMode:(id)sender {
    BOOL next = !isDarkPDFEnabled();
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:NO forKey:kFollowSystemKey];
    [defaults setBool:next forKey:kDarkPDFDefaultsKey];
    [self refreshAllViews];
}

- (void)toggleFollowSystem:(id)sender {
    BOOL next = !isFollowSystemEnabled();
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:next forKey:kFollowSystemKey];
    if (!next) {
        [defaults setBool:isSystemDarkMode() forKey:kDarkPDFDefaultsKey];
    }
    [self refreshAllViews];
}

- (void)installMenuItem {
    if (self.toggleItem) return;
    NSMenu *mainMenu = NSApp.mainMenu;
    if (!mainMenu) return;

    NSMenu *viewMenu = nil;
    for (NSMenuItem *item in mainMenu.itemArray) {
        NSString *title = item.title;
        if ([title isEqualToString:@"View"] || [title isEqualToString:@"显示"]) {
            viewMenu = item.submenu;
            break;
        }
    }
    if (!viewMenu && mainMenu.numberOfItems > 3) {
        viewMenu = [mainMenu itemAtIndex:3].submenu;
    }
    if (!viewMenu) return;

    [viewMenu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *toggle = [[NSMenuItem alloc] initWithTitle:@"Dark Mode for PDF"
                                                    action:@selector(toggleDarkMode:)
                                             keyEquivalent:@"d"];
    toggle.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
    toggle.target = self;
    [viewMenu addItem:toggle];
    self.toggleItem = toggle;

    NSMenuItem *follow = [[NSMenuItem alloc] initWithTitle:@"Follow System Appearance"
                                                    action:@selector(toggleFollowSystem:)
                                             keyEquivalent:@""];
    follow.target = self;
    [viewMenu addItem:follow];
    self.followItem = follow;

    [self refreshAllViews];
}
@end

@implementation PDFView (DarkPDFSwizzle)

- (void)darkpdf_viewDidMoveToWindow {
    [self darkpdf_viewDidMoveToWindow];
    if (self.window) {
        [gTrackedPDFViews addObject:self];
        dispatch_async(dispatch_get_main_queue(), ^{
            [[DarkPDFMenuController shared] startObservingAppearance];
            [[DarkPDFMenuController shared] installMenuItem];
            applyFilterToPDFView(self);
        });
    }
}

- (void)darkpdf_setDocument:(PDFDocument *)document {
    [self darkpdf_setDocument:document];
    [gTrackedPDFViews addObject:self];
    dispatch_async(dispatch_get_main_queue(), ^{
        applyFilterToPDFView(self);
    });
}

@end

static void swizzleMethod(Class cls, SEL origSel, SEL swizzledSel) {
    Method orig = class_getInstanceMethod(cls, origSel);
    Method swizzled = class_getInstanceMethod(cls, swizzledSel);
    if (orig && swizzled) {
        method_exchangeImplementations(orig, swizzled);
    }
}

__attribute__((constructor))
static void initPreviewDarkPDF(void) {
    if (![[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.Preview"]) {
        return;
    }

    gTrackedPDFViews = [NSHashTable weakObjectsHashTable];
    Class pdfViewCls = [PDFView class];
    swizzleMethod(pdfViewCls, @selector(viewDidMoveToWindow), @selector(darkpdf_viewDidMoveToWindow));
    swizzleMethod(pdfViewCls, @selector(setDocument:), @selector(darkpdf_setDocument:));

    [[NSNotificationCenter defaultCenter] addObserverForName:NSApplicationDidFinishLaunchingNotification
                                                      object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *note) {
        [[DarkPDFMenuController shared] startObservingAppearance];
        [[DarkPDFMenuController shared] installMenuItem];
    }];
}
