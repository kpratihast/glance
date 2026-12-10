#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>

static id attribute(AXUIElementRef element, CFStringRef name) {
    CFTypeRef value = NULL;
    if (AXUIElementCopyAttributeValue(element, name, &value) != kAXErrorSuccess) return nil;
    return CFBridgingRelease(value);
}

// Read only the current selection. Never fall back to a field's full value.
char *glance_front_app(int *pid) {
    @autoreleasepool {
        NSRunningApplication *front = NSWorkspace.sharedWorkspace.frontmostApplication;
        if (!front || front.processIdentifier == NSProcessInfo.processInfo.processIdentifier) return NULL;
        *pid = front.processIdentifier;
        return strdup(front.localizedName.UTF8String ?: front.bundleIdentifier.UTF8String ?: "Unknown");
    }
}

char *glance_selection(int pid, int *status) {
    @autoreleasepool {
        if (!AXIsProcessTrusted()) { *status = 1; return NULL; }
        NSRunningApplication *front = NSWorkspace.sharedWorkspace.frontmostApplication;
        if (!front || front.processIdentifier != pid) return NULL;
        AXUIElementRef app = AXUIElementCreateApplication(front.processIdentifier);
        AXUIElementSetMessagingTimeout(app, 0.25);
        id focused = attribute(app, kAXFocusedUIElementAttribute);
        CFRelease(app);
        if (!focused || CFGetTypeID((__bridge CFTypeRef)focused) != AXUIElementGetTypeID()) return NULL;
        AXUIElementRef element = (__bridge AXUIElementRef)focused;
        AXUIElementSetMessagingTimeout(element, 0.25);
        if ([attribute(element, kAXSubroleAttribute) isEqual:(__bridge NSString *)kAXSecureTextFieldSubrole]) return NULL;
        NSString *text = attribute(element, kAXSelectedTextAttribute);
        if (![text isKindOfClass:NSString.class] || text.length == 0) return NULL;
        if (NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier != front.processIdentifier) return NULL;
        NSString *bounded = [text substringWithRange:[text rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, MIN(text.length, 2000))]];
        return strdup(bounded.UTF8String ?: "");
    }
}

void glance_free(char *text) { free(text); }

int glance_has_access(void) { return AXIsProcessTrusted() ? 1 : 0; }

void glance_request_access(void) {
    AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES});
}
