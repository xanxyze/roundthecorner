#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static char kRounded;
static char kDone;

static BOOL Wanted(id icon) {
    Class app = objc_getClass("SBApplicationIcon");
    Class mark = objc_getClass("SBBookmarkIcon");
    Class news = objc_getClass("SBNewsstandIcon");
    if (news && [icon isKindOfClass:news]) return NO;
    return (app && [icon isKindOfClass:app]) || (mark && [icon isKindOfClass:mark]);
}

static UIImage *Rounded(UIImage *src) {
    if (!src || objc_getAssociatedObject(src, &kDone)) return src;
    CGImageRef cg = src.CGImage;
    if (!cg || src.scale <= 0) return src;
    UIImage *cached = objc_getAssociatedObject(src, &kRounded);
    if (cached) return cached;
    CGSize size = CGSizeMake(CGImageGetWidth(cg) / src.scale, CGImageGetHeight(cg) / src.scale);
    if (size.width < 2 || size.height < 2) return src;
    CGRect art = CGRectInset(CGRectMake(0, 0, size.width, size.height), size.width * 0.0185f, size.height * 0.0185f);
    art.size.height -= 2.0f;
    UIGraphicsBeginImageContextWithOptions(size, NO, src.scale);
    [[UIBezierPath bezierPathWithRoundedRect:art cornerRadius:art.size.width * (10.0f / 57.0f)] addClip];
    [src drawInRect:art];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (!out) return src;
    objc_setAssociatedObject(out, &kDone, (id)kCFBooleanTrue, OBJC_ASSOCIATION_RETAIN);
    objc_setAssociatedObject(src, &kRounded, out, OBJC_ASSOCIATION_RETAIN);
    return out;
}

static void Hook(const char *name) {
    Class cls = objc_getClass(name);
    if (!cls) return;
    SEL sel = sel_registerName("getIconImage:");
    unsigned int count = 0;
    Method *list = class_copyMethodList(cls, &count);
    for (unsigned int i = 0; i < count; i++) {
        Method m = list[i];
        if (!sel_isEqual(method_getName(m), sel)) continue;
        if (method_getTypeEncoding(m)[0] != '@') break;
        IMP orig = method_getImplementation(m);
        IMP repl = imp_implementationWithBlock(^UIImage *(id self, int format) {
            UIImage *img = ((UIImage *(*)(id, SEL, int))orig)(self, sel, format);
            if (!Wanted(self) || ![NSThread isMainThread]) return img;
            return Rounded(img);
        });
        method_setImplementation(m, repl);
        break;
    }
    free(list);
}

__attribute__((constructor)) static void Init(void) {
    @autoreleasepool {
        Hook("SBIcon");
        Hook("SBLeafIcon");
        Hook("SBApplicationIcon");
        Hook("SBBookmarkIcon");
    }
}
