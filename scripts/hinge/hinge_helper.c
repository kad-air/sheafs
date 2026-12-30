// Runs inside the iOS Simulator (via `xcrun simctl spawn`) and posts the same
// vendor-defined HID events that the hinge slider and the orientation picker in
// Xcode's Device Hub send. Both land in the simulator's locationd
// (CMDeviceStateRelayManager), which turns them into the device pose that
// SpringBoard rotates the interface by. `devicectl device orientation set` reports
// success on the Duo simulator but changes nothing; this does.
//
//   hinge_helper set <degrees>
//   hinge_helper sweep <from> <to> <seconds>
//   hinge_helper orient <portrait|landscape-left|landscape-right|faceup|facedown>
//   hinge_helper get
//
// `get` asks CoreMotion for the angle it measures (CMAngleManager, private): `devicectl device motion
// hinge-angle`, which read it before, is gone from Xcode 27.2.

#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <mach/mach_time.h>
#include <math.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct __IOHIDEvent *IOHIDEventRef;
typedef struct __IOHIDEventSystemClient *IOHIDEventSystemClientRef;

extern IOHIDEventRef IOHIDEventCreateVendorDefinedEvent(CFAllocatorRef allocator, uint64_t timeStamp,
    uint32_t usagePage, uint32_t usage, uint32_t version, const uint8_t *data, CFIndex length, uint32_t options);
extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreateWithType(CFAllocatorRef allocator, int type,
    CFDictionaryRef properties);
extern void IOHIDEventSystemClientDispatchEvent(IOHIDEventSystemClientRef client, IOHIDEventRef event);
extern CFDataRef IOCFSerialize(CFTypeRef object, CFOptionFlags options);

enum {
    kUsagePage = 0xFF61,
    kUsage = 0x5B,
    kClientTypeSimple = 4,
    kSerializeBinary = 1,
    kSweepHz = 60,
};

static void send_control(IOHIDEventSystemClientRef client, CFStringRef source, CFStringRef type, CFTypeRef value) {
    const void *keys[] = {CFSTR("provider"), CFSTR("source"), CFSTR("type"), CFSTR("value")};
    const void *values[] = {CFSTR("com.apple.Virtualization"), source, type, value};
    CFDictionaryRef payload = CFDictionaryCreate(NULL, keys, values, 4,
        &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFDataRef data = IOCFSerialize(payload, kSerializeBinary);

    if (data) {
        IOHIDEventRef event = IOHIDEventCreateVendorDefinedEvent(NULL, mach_absolute_time(), kUsagePage, kUsage, 0,
            CFDataGetBytePtr(data), CFDataGetLength(data), 0);
        if (event) {
            IOHIDEventSystemClientDispatchEvent(client, event);
            CFRelease(event);
        }
        CFRelease(data);
    }
    CFRelease(payload);
}

static void send_angle(IOHIDEventSystemClientRef client, double degrees) {
    if (degrees < 0) degrees = 0;
    if (degrees > 180) degrees = 180;

    CFNumberRef value = CFNumberCreate(NULL, kCFNumberDoubleType, &degrees);
    send_control(client, CFSTR("hinge-slider-control"), CFSTR("range"), value);
    CFRelease(value);
}

// locationd's names; it logs "Unknown orientation" for anything else.
static const char *kOrientations[] = {"portrait", "landscape-left", "landscape-right", "faceup", "facedown"};

static int send_orientation(IOHIDEventSystemClientRef client, const char *name) {
    for (size_t i = 0; i < sizeof(kOrientations) / sizeof(*kOrientations); i++) {
        if (strcmp(name, kOrientations[i]) != 0) continue;
        CFStringRef value = CFStringCreateWithCString(NULL, name, kCFStringEncodingUTF8);
        send_control(client, CFSTR("orientation-picker-control"), CFSTR("enum"), value);
        CFRelease(value);
        return 1;
    }
    return 0;
}

// Prints the measured angle, or fails: never the angle that was asked for.
static int print_angle(void) {
    dlopen("/System/Library/Frameworks/CoreMotion.framework/CoreMotion", RTLD_NOW);
    Class managerClass = objc_getClass("CMAngleManager"), queueClass = objc_getClass("NSOperationQueue");
    SEL start = sel_registerName("startAngleUpdatesToQueue:handler:");
    if (!managerClass || !queueClass || !class_getInstanceMethod(managerClass, start)) {
        fprintf(stderr, "hinge_helper: this runtime's CoreMotion has no CMAngleManager\n");
        return 1;
    }
    id (*make)(Class, SEL) = (id (*)(Class, SEL))objc_msgSend;
    id manager = make(managerClass, sel_registerName("new")), queue = make(queueClass, sel_registerName("new"));

    __block float degrees = -1;
    dispatch_semaphore_t read = dispatch_semaphore_create(0);
    void (^handler)(id) = ^(id angle) {
        if (!angle || !((BOOL (*)(id, SEL))objc_msgSend)(angle, sel_registerName("isAngleValid"))) return;
        // Not `angleDegrees`: that one is eased, and rests up to 4° off a half-open hinge.
        degrees = ((float (*)(id, SEL))objc_msgSend)(angle, sel_registerName("mechanicalAngleDegrees"));
        dispatch_semaphore_signal(read);
    };
    ((void (*)(id, SEL, id, id))objc_msgSend)(manager, start, queue, (id)handler);
    if (dispatch_semaphore_wait(read, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC)) != 0) {
        fprintf(stderr, "hinge_helper: no valid hinge angle within 5 s\n");
        return 1;
    }
    printf("%.2f\n", degrees);
    return 0;
}

static int usage(void) {
    fprintf(stderr, "usage: hinge_helper set <degrees>\n"
                    "       hinge_helper sweep <from> <to> <seconds>\n"
                    "       hinge_helper orient <portrait|landscape-left|landscape-right|faceup|facedown>\n"
                    "       hinge_helper get\n");
    return 64;
}

int main(int argc, char **argv) {
    if (argc == 2 && strcmp(argv[1], "get") == 0) return print_angle();
    if (argc < 3) return usage();

    IOHIDEventSystemClientRef client = IOHIDEventSystemClientCreateWithType(NULL, kClientTypeSimple, NULL);
    if (!client) {
        fprintf(stderr, "hinge_helper: failed to create HID event system client\n");
        return 1;
    }

    if (strcmp(argv[1], "set") == 0 && argc == 3) {
        send_angle(client, atof(argv[2]));
    } else if (strcmp(argv[1], "sweep") == 0 && argc == 5) {
        double from = atof(argv[2]), to = atof(argv[3]), seconds = fmax(atof(argv[4]), 0);
        int steps = (int)fmax(1, round(seconds * kSweepHz));
        for (int i = 0; i <= steps; i++) {
            send_angle(client, from + (to - from) * i / steps);
            if (i < steps) usleep((useconds_t)(seconds * 1e6 / steps));
        }
    } else if (strcmp(argv[1], "orient") == 0 && argc == 3) {
        if (!send_orientation(client, argv[2])) return usage();
    } else {
        return usage();
    }

    // Give the event system a moment to deliver before the process exits.
    usleep(100000);
    return 0;
}
